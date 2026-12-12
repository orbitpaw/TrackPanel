import AppKit
import SwiftUI
import Combine

/// Chef d'orchestre : relie le trackpad, les gestes, les curseurs, le clavier et l'overlay.
/// Tout se passe ici sur le fil principal.
final class Coordinateur {
    enum Statut { case desactive, permissionManquante, trackpadIntrouvable, pret }

    private(set) var statut: Statut = .desactive {
        didSet { if statut != oldValue { surStatut?() } }
    }
    var surStatut: (() -> Void)?

    private let trackpad = LecteurTrackpad.partage
    private let gestes = MoteurGestes()
    private let entrees = SurveillantEntrees()
    private let clavier = EnvoiTouches()
    private let haptique = RetourHaptique()
    private let etat = EtatPanneau()
    private lazy var overlay = FenetreOverlay(etat: etat)
    private let volume = CurseurVolume()
    private lazy var curseurs: [TypeCurseur: Curseur] = [
        .luminosite: CurseurLuminosite(), .volume: volume,
    ]
    private let configuration = Configuration()
    private lazy var fenetreReglages = FenetreReglages(configuration: configuration) { [weak self] in
        self?.montrerApercu($0)
    }
    private var abonnement: AnyCancellable?
    private var apercu = false
    /// Touches validées à garder allumées, avec l'heure d'extinction.
    private var eclairs: [Zone: Double] = [:]
    private static let dureeEclair = 0.12
    private var derniereVibration = 0.0
    private let zoneTexte = ZoneTexte()
    private var ouverture = 0.0
    private var rechercheTexte: DispatchWorkItem?
    private var verification: Timer?

    init() {
        entrees.touche = Preferences.touche
        // Capot fermé, le trackpad est inaccessible : ne pas figer une souris externe.
        entrees.peutOuvrir = { [weak self] in
            self?.modeSouris == true || CurseurLuminosite.ecranIntegre() != nil
        }
        entrees.surActivation = { [weak self] in self?.ouvrirPanneau() }
        entrees.surDesactivation = { [weak self] in self?.fermerPanneau() }

        trackpad.surImage = { [weak self] image in
            guard let self, !self.modeSouris else { return }
            self.traiter(image)
        }
        // En mode souris, un clic sur le panneau remplace le doigt.
        overlay.ecouterSouris(contact: { [weak self] contact in
            guard let self, self.modeSouris else { return }
            self.traiter(ImageTrackpad(temps: ProcessInfo.processInfo.systemUptime,
                                       contacts: contact.map { [$0] } ?? []))
        }, page: { [weak self] sens in
            self?.entrees.signalerActivite()
            self?.tournerPage(sens)
        })

        gestes.valeurActuelle = { [weak self] in self?.etat.valeurs[$0] }
        gestes.surValeurCurseur = { [weak self] type, valeur in
            // Pas de valeur lue = réglage indisponible (sortie HDMI, capot fermé...).
            guard let self, self.etat.valeurs[type] != nil else { return }
            self.etat.valeurs[type] = valeur
            self.curseurs[type]?.appliquer(valeur)
            if type == .volume, valeur > 0, self.etat.muet { self.etat.muet = false }
        }
        // Un tap sur la colonne du volume coupe ou remet le son.
        gestes.surTapCurseur = { [weak self] type in
            guard let self, type == .volume else { return }
            self.volume.basculerSourdine { self.etat.muet = $0 }
            self.vibrer()
        }
        gestes.surResistance = { [weak self] in self?.montrerResistance($0) }
        // Une seule vibration par touche.
        gestes.surPose = { [weak self] zone in
            guard let self else { return }
            if case .raccourci(let i) = zone, self.etat.reglages.raccourcis[i] == .aucun { return }
            self.vibrer()
        }
        gestes.surTap = { [weak self] in self?.valider($0) }
        gestes.surBalayage = { [weak self] in self?.tournerPage($0) }
        gestes.surRepetition = { [weak self] touche in
            self?.appuyer(touche)
        }

        // Applique les réglages au lancement, puis à chaque changement.
        abonnement = configuration.$reglages.sink { [weak self] in self?.appliquer($0) }

        // Le trackpad s'endort avec le Mac : on relance la lecture au réveil.
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
                guard let self, self.statut == .pret else { return }
                self.arreter()
                self.statut = .desactive
                self.actualiser()
            }
    }

    // MARK: Démarrage

    func lancer() {
        actualiser()
        // Vérifie régulièrement la permission : démarrage automatique dès qu'elle est accordée,
        // arrêt propre si elle est retirée.
        let minuteur = Timer(timeInterval: 1.5, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.actualiser()
            // Panneau ouvert : suivre les changements faits ailleurs (casque branché, touches du clavier).
            if self.entrees.panneauActif, self.gestes.zonesActives.isEmpty { self.lireValeurs() }
        }
        RunLoop.main.add(minuteur, forMode: .common)
        verification = minuteur
    }

    /// Met l'app dans l'état voulu selon les réglages et la permission.
    func actualiser() {
        guard Preferences.active else { arreter(); statut = .desactive; return }
        guard PermissionAccessibilite.accordee else { arreter(); statut = .permissionManquante; return }
        if statut == .pret { return }
        // En mode souris, le trackpad n'est pas nécessaire (capot fermé par exemple).
        guard modeSouris || trackpad.demarrer() else { statut = .trackpadIntrouvable; return }
        guard entrees.demarrer() else { arreter(); statut = .permissionManquante; return }
        haptique.preparer(identifiantAppareil: trackpad.identifiantAppareil)
        statut = .pret
    }

    /// Coupe tout et rend la souris. Sans effet si tout est déjà arrêté.
    func arreter() {
        entrees.arreter()
        trackpad.arreter()
        haptique.fermer()
    }

    func ouvrirReglages() { fenetreReglages.ouvrir() }

    func changerTouche(_ touche: ToucheActivation) {
        Preferences.touche = touche
        entrees.touche = touche
    }

    // MARK: Réglages

    var pilotage: Pilotage {
        get { configuration.reglages.pilotage }
        set { configuration.reglages.pilotage = newValue }
    }
    private var modeSouris: Bool { etat.reglages.pilotage == .souris }

    private func appliquer(_ reglages: Reglages) {
        let pilotageChange = reglages.pilotage != etat.reglages.pilotage
        if pilotageChange { entrees.fermer() }
        etat.reglages = reglages
        entrees.bloquerSouris = !modeSouris
        gestes.tapSansLimite = modeSouris
        // À la souris, on clique exactement sur ce qu'on voit : limites standard.
        Disposition.frontieres = modeSouris ? .standard : reglages.frontieres ?? .standard
        if pilotageChange, verification != nil {
            // On repart de zéro : le trackpad est lu ou laissé tranquille selon le mode.
            arreter()
            statut = .desactive
            actualiser()
        }
        gestes.dureeMaxTap = reglages.dureeTap
        gestes.intervalleRepetition = 1 / reglages.effacementsParSeconde
        entrees.fermetureAuto = reglages.fermetureAuto
        etat.recaler()
        Disposition.page = etat.page
        overlay.disposer(reglages: reglages, page: etat.page)
    }

    /// Montre le panneau pendant qu'on règle son apparence.
    func montrerApercu(_ actif: Bool) {
        apercu = actif
        if actif, !entrees.panneauActif {
            etat.aide = "Aperçu"
            lireValeurs()
        }
        actualiserOverlay()
    }

    // MARK: Ouverture et fermeture du panneau

    private func ouvrirPanneau() {
        lireValeurs()
        let touche = Preferences.touche.nomCourt
        etat.verrouille = entrees.verrouille
        etat.aide = entrees.verrouille
            ? "Verrouillé : \(touche) ou Échap pour fermer"
            : "Double appui sur \(touche) pour verrouiller"
        // Sans cette indication, on croit que le trackpad ne marche pas.
        if modeSouris { etat.aide = "Mode souris : clique sur les touches avec le pointeur" }
        gestes.demarrer(contactsDejaPoses: modeSouris ? [] : trackpad.contactsPoses)
        trackpad.transmettre(!modeSouris)
        overlay.rendreCliquable(modeSouris)
        actualiserOverlay()
        ouverture = ProcessInfo.processInfo.systemUptime
        degagerTexte(apres: 0)
    }

    private func fermerPanneau() {
        overlay.rendreCliquable(false)
        etat.verrouille = false
        trackpad.transmettre(false)
        gestes.arreter()
        actualiserZones()
        actualiserOverlay()
    }

    private func lireValeurs() {
        for (type, curseur) in curseurs {
            curseur.lire { [weak self] valeur in
                // Ne pas écraser la valeur si le doigt a déjà commencé à glisser.
                guard let self, !self.gestes.zonesActives.contains(.curseur(type))
                        || self.etat.valeurs[type] == nil else { return }
                if self.etat.valeurs[type] != valeur { self.etat.valeurs[type] = valeur }
            }
        }
        volume.lireSourdine { [weak self] muet in
            if let self, self.etat.muet != muet { self.etat.muet = muet }
        }
    }

    /// Affiche ou masque l'overlay selon la situation.
    private func actualiserOverlay() {
        // L'avertissement de luminosité se voit même si l'overlay est masqué dans le menu.
        // En mode souris, il faut bien voir ce sur quoi on clique.
        let panneau = entrees.panneauActif && (Preferences.overlayVisible || modeSouris || etat.resistance != .aucune)
        if panneau || apercu {
            overlay.disposer(reglages: etat.reglages, page: etat.page)
            overlay.afficher()
        } else {
            overlay.masquer()
        }
    }

    private func traiter(_ image: ImageTrackpad) {
        guard entrees.panneauActif else { return }
        if !image.contacts.isEmpty { entrees.signalerActivite() }
        gestes.traiter(image)
        actualiserZones()
    }

    private func actualiserZones() {
        let maintenant = ProcessInfo.processInfo.systemUptime
        eclairs = eclairs.filter { $0.value > maintenant }
        let zones = gestes.zonesActives.union(eclairs.keys)
        if etat.zonesActives != zones { etat.zonesActives = zones }
    }

    private func vibrer() {
        // Pas de vibration à la souris : le doigt n'est pas forcément sur le trackpad.
        guard etat.reglages.vibrations, !modeSouris else { return }
        // Deux vibrations trop proches se mélangent et donnent une sensation bizarre.
        let maintenant = ProcessInfo.processInfo.systemUptime
        guard maintenant - derniereVibration > 0.04 else { return }
        derniereVibration = maintenant
        haptique.vibrer()
    }

    // MARK: Actions des gestes

    private func valider(_ zone: Zone) {
        switch zone {
        case .touche(let touche):
            appuyer(touche)
        case .raccourci(let i):
            let raccourci = etat.reglages.raccourcis[i]
            guard raccourci != .aucun else { return }
            // On rend d'abord la souris, puis on lance l'action, une fois l'image du trackpad traitée.
            DispatchQueue.main.async {
                self.entrees.fermer()
                raccourci.executer()
            }
        case .curseur:
            return
        }
        allumer(zone)
    }

    /// Garde la touche allumée un court instant après le tap. Sans cela, en tapant vite,
    /// le doigt est déjà reparti avant qu'on ait vu la touche changer de couleur.
    private func allumer(_ zone: Zone) {
        eclairs[zone] = ProcessInfo.processInfo.systemUptime + Self.dureeEclair
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.dureeEclair + 0.01) { [weak self] in
            self?.actualiserZones()
        }
    }

    /// Dans la calculatrice, les touches restent dans le panneau. Seul le résultat est écrit.
    private func appuyer(_ touche: TouchePave) {
        // Le texte avance pendant qu'on tape. À la souris, le panneau ne doit pas fuir sous le pointeur.
        if !modeSouris { degagerTexte(apres: 0.15) }
        guard etat.page == .calculatrice else { clavier.taper(touche); return }
        if touche == .entree {
            if let resultat = etat.calculatrice.valider() {
                clavier.ecrire(resultat)
            } else if etat.calculatrice.expression.isEmpty {
                clavier.taper(.entree)   // rien à calculer : Entrée normale
            }
        } else {
            etat.calculatrice.ajouter(touche)
        }
    }

    /// Déplace le panneau s'il cache l'endroit où l'on écrit.
    private func degagerTexte(apres delai: Double) {
        guard etat.reglages.eviterTexte else { return }
        rechercheTexte?.cancel()
        let recherche = DispatchWorkItem { [weak self] in
            guard let self, self.entrees.panneauActif, self.overlay.visible else { return }
            self.zoneTexte.chercher { [weak self] zone in
                guard let self, self.entrees.panneauActif else { return }
                // Juste après l'ouverture, on le place d'un coup : on ne le voit pas bouger.
                let vientDOuvrir = ProcessInfo.processInfo.systemUptime - self.ouverture < 0.15
                self.overlay.eviter(zone, reglages: self.etat.reglages, page: self.etat.page,
                                    glisser: !vientDOuvrir && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
            }
        }
        rechercheTexte = recherche
        DispatchQueue.main.asyncAfter(deadline: .now() + delai, execute: recherche)
    }

    /// +1 = page suivante, -1 = précédente. Après la dernière, on revient à la première.
    private func tournerPage(_ sens: Int) {
        guard etat.reglages.pages.count > 1 else { return }
        // Pas de glissement si « Réduire les animations » est activé sur le Mac.
        let glisser = !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        withAnimation(glisser ? .easeOut(duration: FenetreOverlay.dureeGlissement) : nil) { etat.tourner(sens) }
        Disposition.page = etat.page      // les doigts agissent tout de suite sur la nouvelle page
        overlay.disposer(reglages: etat.reglages, page: etat.page, glisser: glisser)
        vibrer()
    }

    /// Avertit avant de passer sous 5 % de luminosité.
    private func montrerResistance(_ nouvelle: Resistance) {
        // Pas d'avertissement si la luminosité n'est pas réglable (capot fermé).
        guard etat.valeurs[.luminosite] != nil || nouvelle == .aucune else { return }
        let ancienne = etat.resistance
        etat.resistance = nouvelle
        if (ancienne == .aucune) != (nouvelle == .aucune) { actualiserOverlay() }

        // Le trackpad vibre par crans, comme un ressort qu'on tire, puis quand ça cède.
        func cran(_ r: Resistance) -> Int {
            switch r {
            case .aucune: return -1
            case .enCours(let p): return Int(p * 6)
            case .forcee: return 6
            }
        }
        if cran(nouvelle) > cran(ancienne) { vibrer() }
    }
}
