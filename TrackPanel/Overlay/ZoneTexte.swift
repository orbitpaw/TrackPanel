import AppKit
import ApplicationServices

/// Cherche où l'on est en train d'écrire, pour que le panneau ne cache pas le texte.
/// On demande seulement des positions à macOS, jamais le contenu du texte.
final class ZoneTexte {
    /// Les questions à l'app active se posent hors du fil principal : si elle est lente, rien ne se bloque.
    private let file = DispatchQueue(label: "TrackPanel.ZoneTexte", qos: .userInitiated)
    private var enCours = false

    /// Au-delà, ce n'est plus un champ d'une ligne : il faut connaître la place exacte du curseur.
    private static let hauteurUneLigne: CGFloat = 90

    init() {
        // Réponse abandonnée après ce délai, en secondes.
        AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), 0.25)
    }

    /// Appelle `fin` sur le fil principal, seulement si la zone a été trouvée.
    func chercher(_ fin: @escaping (CGRect) -> Void) {
        guard !enCours, let hauteurEcran = NSScreen.screens.first?.frame.maxY else { return }
        enCours = true
        let app = NSWorkspace.shared.frontmostApplication?.processIdentifier
        file.async { [weak self] in
            // La question générale échoue dans certaines apps : on la pose alors à l'app active elle-même.
            let zone = Self.zone(dans: AXUIElementCreateSystemWide())
                ?? app.flatMap { Self.zone(dans: AXUIElementCreateApplication($0)) }
            DispatchQueue.main.async {
                self?.enCours = false
                if let zone { fin(Self.retourner(zone, hauteurEcran: hauteurEcran)) }
            }
        }
    }

    /// Accessibilité compte depuis le haut de l'écran principal, AppKit depuis le bas.
    static func retourner(_ r: CGRect, hauteurEcran: CGFloat) -> CGRect {
        CGRect(x: r.minX, y: hauteurEcran - r.maxY, width: r.width, height: r.height)
    }

    /// Zone où l'on écrit, en coordonnées Accessibilité. `racine` : tout le système, ou une app.
    static func zone(dans racine: AXUIElement) -> CGRect? {
        guard let brut = attribut(racine, kAXFocusedUIElementAttribute),
              CFGetTypeID(brut) == AXUIElementGetTypeID() else { return nil }
        let element = brut as! AXUIElement
        let role = attribut(element, kAXRoleAttribute) as? String
        let champ = cadre(element)
        return zoneUtile(curseur: curseur(element), champ: champ,
                         estChamp: [kAXTextFieldRole, kAXTextAreaRole, kAXComboBoxRole].contains(role))
    }

    /// Partie à garder visible : le champ entier s'il tient sur une ligne, sinon le texte autour du curseur.
    static func zoneUtile(curseur: CGRect?, champ: CGRect?, estChamp: Bool) -> CGRect? {
        if estChamp, let champ, champ.width > 1, champ.height > 1, champ.height <= hauteurUneLigne { return champ }
        guard let curseur, curseur.height > 1, curseur.height < 300 else { return nil }
        // Ce qu'on vient d'écrire est surtout à gauche du curseur.
        let ligne = CGRect(x: curseur.minX - 300, y: curseur.minY, width: curseur.width + 400, height: curseur.height)
        guard let champ, champ.width > 1, champ.height > 1 else { return ligne }
        let visible = ligne.intersection(champ)
        return visible.isNull ? nil : visible       // curseur hors de la partie visible du champ
    }

    // MARK: Questions à l'app active

    private static func attribut(_ element: AXUIElement, _ nom: String) -> CFTypeRef? {
        var valeur: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, nom as CFString, &valeur) == .success ? valeur : nil
    }

    private static func cadre(_ element: AXUIElement) -> CGRect? {
        var origine = CGPoint.zero, taille = CGSize.zero
        guard let p = attribut(element, kAXPositionAttribute), CFGetTypeID(p) == AXValueGetTypeID(),
              let t = attribut(element, kAXSizeAttribute), CFGetTypeID(t) == AXValueGetTypeID(),
              AXValueGetValue(p as! AXValue, .cgPoint, &origine),
              AXValueGetValue(t as! AXValue, .cgSize, &taille) else { return nil }
        return CGRect(origin: origine, size: taille)
    }

    private static func curseur(_ element: AXUIElement) -> CGRect? {
        guard let selection = attribut(element, kAXSelectedTextRangeAttribute),
              CFGetTypeID(selection) == AXValueGetTypeID() else { return nil }
        if let r = bornes(element, selection), r.height > 1 { return r }
        // Certaines apps ne savent pas situer une sélection vide : on essaie le caractère d'avant.
        var plage = CFRange()
        guard AXValueGetValue(selection as! AXValue, .cfRange, &plage), plage.location > 0 else { return nil }
        var avant = CFRange(location: plage.location - 1, length: 1)
        guard let valeur = AXValueCreate(.cfRange, &avant) else { return nil }
        return bornes(element, valeur)
    }

    private static func bornes(_ element: AXUIElement, _ plage: CFTypeRef) -> CGRect? {
        var valeur: CFTypeRef?, r = CGRect.zero
        guard AXUIElementCopyParameterizedAttributeValue(
                element, kAXBoundsForRangeParameterizedAttribute as CFString, plage, &valeur) == .success,
              let valeur, CFGetTypeID(valeur) == AXValueGetTypeID(),
              AXValueGetValue(valeur as! AXValue, .cgRect, &r) else { return nil }
        return r
    }
}
