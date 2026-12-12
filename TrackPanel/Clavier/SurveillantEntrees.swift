import AppKit
import Carbon.HIToolbox

/// Surveille la touche d'activation, et bloque la souris tant que le panneau est actif.
/// Utilise un « event tap », ce qui demande la permission Accessibilité.
final class SurveillantEntrees {
    var surActivation: (() -> Void)?
    var surDesactivation: (() -> Void)?

    var touche: ToucheActivation = .fn {
        didSet { if touche != oldValue { relacher() } }
    }

    /// Permet de refuser l'ouverture (capot fermé par exemple).
    var peutOuvrir: () -> Bool = { true }
    /// État réel du Mac. Remplacé dans les tests, pour qu'un clic pendant les essais ne les fausse pas.
    var boutonEnfonce: () -> Bool = {
        [CGMouseButton.left, .right].contains { CGEventSource.buttonState(.combinedSessionState, button: $0) }
    }
    var saisieSecurisee: () -> Bool = { IsSecureEventInputEnabled() }
    var drapeauxMateriels: () -> CGEventFlags = { CGEventSource.flagsState(.hidSystemState) }

    private(set) var panneauActif = false
    /// Vrai si le panneau reste ouvert sans maintenir la touche (après un double appui).
    private(set) var verrouille = false
    /// Vrai = la souris est figée quand le panneau est ouvert. Faux en mode souris.
    var bloquerSouris = true
    private var sourisBloquee: Bool { panneauActif && bloquerSouris }
    /// Secondes sans activité avant de fermer le panneau verrouillé (0 = jamais).
    var fermetureAuto = 30.0
    private var derniereActivite = 0.0
    private var dernierDoigt = 0.0          // dernier contact sur le trackpad
    /// Avec « toucher pour cliquer », macOS peut envoyer le clic d'un tap juste après la fermeture
    /// du panneau. On bloque donc encore les clics pendant ce court délai.
    private static let delaiClicTardif = 0.3
    private var finBlocageClics = 0.0
    /// Fermeture de secours si on ne peut pas vérifier que la touche est encore enfoncée.
    private static let delaiSansTouche = 5.0
    private var detecteur = DetecteurAppuis()
    private var tap: CFMachPort?
    private var sourceBoucle: CFRunLoopSource?
    private var attente: DispatchWorkItem?      // maintien en cours, pas encore validé
    private var securite: Timer?
    private var positionSouris = CGPoint.zero
    private var echapAvale = false              // Échap bloqué jusqu'à son relâchement
    private var boutonsAvales: Set<Int64> = []  // clics bloqués dont le relâchement doit l'être aussi

    /// Gestes système sans nom public : rotation, début/fin de geste, geste, Dock, zoom, balayage, etc.
    private static let typesGestes: Set<UInt32> = [18, 19, 20, 29, 30, 31, 32, 34]

    /// Code de la touche spéciale « 🌐 » (sans nom officiel).
    private static let codeGlobe: Int64 = 179

    // MARK: Démarrage / arrêt

    /// Renvoie faux si la permission Accessibilité manque.
    func demarrer() -> Bool {
        if tap != nil { return true }

        let types: [CGEventType] = [
            .flagsChanged, .keyDown, .keyUp, .mouseMoved, .scrollWheel,
            .leftMouseDown, .leftMouseUp, .leftMouseDragged,
            .rightMouseDown, .rightMouseUp, .rightMouseDragged,
            .otherMouseDown, .otherMouseUp, .otherMouseDragged,
        ]
        var masque: CGEventMask = 0
        for type in types { masque |= 1 << CGEventMask(type.rawValue) }
        for type in Self.typesGestes { masque |= 1 << CGEventMask(type) }

        guard let nouveau = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
            eventsOfInterest: masque,
            callback: { _, type, evenement, moi in
                let surveillant = Unmanaged<SurveillantEntrees>.fromOpaque(moi!).takeUnretainedValue()
                return surveillant.filtrer(type, evenement) ? Unmanaged.passUnretained(evenement) : nil
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque())
        else { return false }

        tap = nouveau
        sourceBoucle = CFMachPortCreateRunLoopSource(nil, nouveau, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), sourceBoucle, .commonModes)
        CGEvent.tapEnable(tap: nouveau, enable: true)
        return true
    }

    /// À appeler dès qu'un doigt touche le trackpad, pour repousser la fermeture automatique.
    func signalerActivite() {
        repousserFermeture()
        dernierDoigt = derniereActivite
    }

    private func repousserFermeture() { derniereActivite = ProcessInfo.processInfo.systemUptime }

    /// Ferme le panneau, même si la touche d'activation est encore enfoncée.
    func fermer() { relacher() }

    func arreter() {
        relacher()
        boutonsAvales = []
        echapAvale = false
        guard let tap else { return }
        CGEvent.tapEnable(tap: tap, enable: false)
        CFRunLoopRemoveSource(CFRunLoopGetMain(), sourceBoucle, .commonModes)
        CFMachPortInvalidate(tap)
        self.tap = nil
        sourceBoucle = nil
    }

    // MARK: Filtrage des événements

    /// Renvoie vrai pour laisser passer l'événement, faux pour le bloquer.
    func filtrer(_ type: CGEventType, _ evenement: CGEvent) -> Bool {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            // macOS a coupé la surveillance (Mac très occupé) : on relâche tout et on la relance.
            relacher()
            // On a pu manquer des relâchements : on oublie ce qu'on attendait.
            boutonsAvales = []
            echapAvale = false
            if PermissionAccessibilite.accordee {
                if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            } else {
                // Permission retirée : insister bloquerait le clavier et la souris.
                DispatchQueue.main.async { self.arreter() }
            }
            return true

        case .flagsChanged:
            if evenement.getIntegerValueField(.keyboardEventKeycode) == touche.codeClavier {
                let temps = ProcessInfo.processInfo.systemUptime
                let decision = touche.estEnfoncee(evenement.flags)
                    ? detecteur.appuyer(temps, verrouille: verrouille)
                    : detecteur.relacher(temps, verrouille: verrouille)
                switch decision {
                case .rien: break
                case .attendre: appuyer()
                case .verrouiller: activer(verrouiller: true)
                case .fermer: relacher()
                }
            } else {
                detecteur.interrompre()
                annulerAttente()    // autre modificateur : c'est un raccourci clavier
            }
            return true

        case .keyDown:
            // Une vraie touche pendant l'attente = raccourci (Fn + F5...), pas une activation.
            guard evenement.getIntegerValueField(.eventSourceUserData) != EnvoiTouches.signature
            else { return true }
            // Après un appui bref sur Fn, macOS envoie une touche spéciale « 🌐 » (emojis, langue...).
            // On la bloque si Fn sert à ouvrir le panneau ; elle ne compte pas comme un raccourci.
            if evenement.getIntegerValueField(.keyboardEventKeycode) == Self.codeGlobe {
                return touche != .fn
            }
            repousserFermeture()
            detecteur.interrompre()
            annulerAttente()
            // Échap ferme toujours le panneau. On le bloque ensuite jusqu'à son relâchement, sinon
            // sa répétition automatique atteindrait l'app active.
            if evenement.getIntegerValueField(.keyboardEventKeycode) == Int64(kVK_Escape) {
                if panneauActif {
                    relacher()
                    echapAvale = true
                    return false
                }
                if echapAvale, evenement.getIntegerValueField(.keyboardEventAutorepeat) != 0 { return false }
                echapAvale = false
            }
            return true

        case .keyUp:
            if echapAvale, evenement.getIntegerValueField(.keyboardEventKeycode) == Int64(kVK_Escape) {
                echapAvale = false
                return false
            }
            return touche != .fn
                || evenement.getIntegerValueField(.keyboardEventKeycode) != Self.codeGlobe

        case .leftMouseDown, .rightMouseDown, .otherMouseDown:
            let bouton = evenement.getIntegerValueField(.mouseEventButtonNumber)
            guard sourisBloquee || ProcessInfo.processInfo.systemUptime < finBlocageClics else {
                boutonsAvales.remove(bouton)    // ce clic passe : son relâchement doit passer aussi
                return true
            }
            boutonsAvales.insert(bouton)
            return false

        case .leftMouseUp, .rightMouseUp, .otherMouseUp:
            let bouton = evenement.getIntegerValueField(.mouseEventButtonNumber)
            return boutonsAvales.remove(bouton) == nil

        case .mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged:
            guard sourisBloquee else { return true }
            // Le pointeur devrait déjà être figé. S'il a bougé quand même, on le remet en place.
            let p = evenement.location
            if abs(p.x - positionSouris.x) > 1 || abs(p.y - positionSouris.y) > 1 {
                CGWarpMouseCursorPosition(positionSouris)
            }
            return false

        default:
            return !sourisBloquee   // défilement et gestes
        }
    }

    // MARK: Activation

    private func appuyer() {
        guard !panneauActif, attente == nil else { return }
        let travail = DispatchWorkItem { [weak self] in
            self?.attente = nil
            self?.activer(verrouiller: false)
        }
        attente = travail
        DispatchQueue.main.asyncAfter(deadline: .now() + touche.delai, execute: travail)
    }

    private func annulerAttente() {
        attente?.cancel()
        attente = nil
    }

    private func relacher() {
        annulerAttente()
        guard panneauActif else { return }
        let maintenant = ProcessInfo.processInfo.systemUptime
        if bloquerSouris, maintenant - dernierDoigt < Self.delaiClicTardif {
            finBlocageClics = maintenant + Self.delaiClicTardif
        }
        panneauActif = false
        verrouille = false
        securite?.invalidate()
        securite = nil
        CGAssociateMouseAndMouseCursorPosition(1)
        surDesactivation?()
    }

    private func activer(verrouiller: Bool) {
        annulerAttente()
        guard !panneauActif, peutOuvrir() else { return }
        // Si un clic est en cours (glisser-déposer), on n'interrompt pas l'utilisateur.
        guard !boutonEnfonce() else { return }

        panneauActif = true
        verrouille = verrouiller
        positionSouris = CGEvent(source: nil)?.location ?? .zero
        if bloquerSouris { CGAssociateMouseAndMouseCursorPosition(0) }   // fige le pointeur
        lancerSecurite()
        surActivation?()
    }

    /// Filet de sécurité : dans un champ de mot de passe, macOS peut nous cacher le relâchement
    /// de la touche. On vérifie donc régulièrement son état, pour ne jamais laisser la souris bloquée.
    private func lancerSecurite() {
        if verrouille {
            // Dans un champ de mot de passe, on ne verrait plus Fn ni Échap : on ferme le panneau.
            // On le ferme aussi s'il a été oublié, pour ne pas laisser la souris bloquée.
            repousserFermeture()
            programmerSecurite { [weak self] in
                guard let self else { return true }
                let inactif = ProcessInfo.processInfo.systemUptime - self.derniereActivite
                // `peutOuvrir` devient faux si on ferme le capot : le trackpad n'est plus accessible.
                return self.saisieSecurisee() || !self.peutOuvrir()
                    || (self.fermetureAuto > 0 && inactif >= self.fermetureAuto)
            }
            return
        }
        let drapeau = touche.drapeauGeneral
        guard drapeauxMateriels().contains(drapeau) else {
            // L'état réel de la touche est inconnu (clavier virtuel, relâchement masqué) :
            // on ferme dans un champ de mot de passe, ou après quelques secondes sans activité.
            repousserFermeture()
            programmerSecurite { [weak self] in
                guard let self else { return true }
                let inactif = ProcessInfo.processInfo.systemUptime - self.derniereActivite
                return self.saisieSecurisee() || inactif >= Self.delaiSansTouche
            }
            return
        }
        programmerSecurite { [weak self] in self?.drapeauxMateriels().contains(drapeau) != true }
    }

    /// Ferme le panneau dès que la condition devient vraie.
    private func programmerSecurite(fermerSi condition: @escaping () -> Bool) {
        let minuteur = Timer(timeInterval: 0.2, repeats: true) { [weak self] _ in
            if condition() { self?.relacher() }
        }
        RunLoop.main.add(minuteur, forMode: .common)
        securite = minuteur
    }
}
