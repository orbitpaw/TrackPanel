import AppKit

/// Couche transparente posée sur le panneau en mode « souris ».
/// Elle transforme un clic en « doigt » : les mêmes règles que sur le trackpad s'appliquent ensuite.
final class CaptureSouris: NSView {
    /// Position du clic (nil = bouton relâché). Appelé en continu tant que le bouton est enfoncé.
    var surContact: ((Contact?) -> Void)?
    /// +1 = page suivante, -1 = page précédente.
    var surPage: ((Int) -> Void)?
    var echelle: CGFloat = 1

    private var contact: Contact?
    private var numero = 0
    private var minuteur: Timer?
    private var defilement: CGFloat = 0
    private var pageTournee = false
    private var dernierCran = 0.0

    // Un clic agit tout de suite, sans devoir d'abord activer la fenêtre.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    /// Position dans la partie « trackpad » du panneau, de 0 à 1 (origine en bas à gauche).
    static func position(_ p: CGPoint, echelle: CGFloat) -> (x: Double, y: Double) {
        let m = Mesures(echelle: echelle)
        let bas = m(Mesures.marge) + m(Mesures.hauteurAide) + m(Mesures.espace)
        return (Double((p.x - m(Mesures.marge)) / m.largeur), Double((p.y - bas) / m.hauteur))
    }

    private func position(_ evenement: NSEvent) -> (x: Double, y: Double) {
        Self.position(convert(evenement.locationInWindow, from: nil), echelle: echelle)
    }

    // MARK: Clics

    override func mouseDown(with evenement: NSEvent) {
        let p = position(evenement)
        if p.y < 0 {
            // Clic sur les points des pages, en bas à droite.
            if p.x > 0.7 { surPage?(1) }
            return
        }
        guard p.y <= 1 else { return }   // écran de la calculatrice
        numero += 1
        deplacer(p)
        // Le lissage et la répétition de ⌫ ont besoin d'images régulières, même souris immobile.
        let nouveau = Timer(timeInterval: 1.0 / 120, repeats: true) { [weak self] _ in
            guard let self, let contact = self.contact else { return }
            self.surContact?(contact)
        }
        RunLoop.main.add(nouveau, forMode: .common)
        minuteur = nouveau
        surContact?(contact)
    }

    override func mouseDragged(with evenement: NSEvent) {
        if contact != nil { deplacer(position(evenement)) }
    }

    override func mouseUp(with evenement: NSEvent) {
        guard contact != nil else { return }
        annuler()
        surContact?(nil)
    }

    private func deplacer(_ p: (x: Double, y: Double)) {
        contact = Contact(id: numero, x: min(max(p.x, 0), 1), y: min(max(p.y, 0), 1))
    }

    /// Oublie le clic en cours (le panneau se ferme).
    func annuler() {
        minuteur?.invalidate()
        minuteur = nil
        contact = nil
    }

    // MARK: Défilement = changement de page

    override func scrollWheel(with evenement: NSEvent) {
        guard evenement.momentumPhase.isEmpty else { return }   // élan après le geste

        if evenement.phase.isEmpty {
            // Molette classique : un cran = une page, sans s'emballer.
            let delta = evenement.scrollingDeltaX != 0 ? evenement.scrollingDeltaX : evenement.scrollingDeltaY
            guard delta != 0, evenement.timestamp - dernierCran > 0.3 else { return }
            dernierCran = evenement.timestamp
            surPage?(delta < 0 ? 1 : -1)
            return
        }
        // Trackpad ou Magic Mouse : un balayage horizontal = une page.
        if evenement.phase.contains(.began) { defilement = 0; pageTournee = false }
        // On veut le sens réel des doigts, quel que soit le réglage « défilement naturel ».
        let sens: CGFloat = evenement.isDirectionInvertedFromDevice ? 1 : -1
        if abs(evenement.scrollingDeltaX) > abs(evenement.scrollingDeltaY) {
            defilement += evenement.scrollingDeltaX * sens
        }
        if !pageTournee, abs(defilement) > 50 {
            pageTournee = true
            surPage?(defilement < 0 ? 1 : -1)
        }
    }
}
