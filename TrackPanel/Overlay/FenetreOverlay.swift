import AppKit
import SwiftUI

/// Fenêtre flottante semi-transparente.
/// Elle ne prend jamais le focus. Elle laisse passer les clics, sauf en mode souris.
final class FenetreOverlay {
    /// Durée du glissement d'une page à l'autre, en secondes.
    static let dureeGlissement = 0.25

    private let panneau: NSPanel
    private let contenu = NSView()
    private let capture = CaptureSouris()
    private(set) var visible = false
    /// Zone où l'on écrit, et place prise pour ne pas la cacher (nil = place choisie dans les réglages).
    private var texte: CGRect?
    private var placeLibre: PositionPanneau?
    private var placeChoisie: PositionPanneau?
    private var fondActuel: (style: StylePanneau, rayon: CGFloat)?

    init(etat: EtatPanneau) {
        let vue = NSHostingView(rootView: VueOverlay(etat: etat))
        vue.sizingOptions = []      // c'est nous qui fixons la taille de la fenêtre
        vue.autoresizingMask = [.width, .height]
        capture.autoresizingMask = [.width, .height]
        contenu.addSubview(vue)
        contenu.addSubview(capture)     // au-dessus de la vue, pour recevoir les clics

        panneau = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 100, height: 100),
                          styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panneau.isOpaque = false
        panneau.backgroundColor = .clear
        panneau.hasShadow = true
        panneau.level = .statusBar
        panneau.ignoresMouseEvents = true
        panneau.hidesOnDeactivate = false
        panneau.animationBehavior = .none
        // Visible sur tous les bureaux, et au-dessus des apps en plein écran.
        panneau.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
    }

    /// Mode souris : le panneau reçoit les clics, toujours sans prendre le focus.
    func rendreCliquable(_ oui: Bool) {
        panneau.ignoresMouseEvents = !oui
        if !oui { capture.annuler() }
    }

    func ecouterSouris(contact: @escaping (Contact?) -> Void, page: @escaping (Int) -> Void) {
        capture.surContact = contact
        capture.surPage = page
    }

    /// Applique le fond, la taille et la position choisis.
    /// `glisser` : la fenêtre change de taille en douceur, en même temps que les pages.
    func disposer(reglages: Reglages, page: PagePanneau, glisser: Bool = false) {
        let m = Mesures(echelle: reglages.echelle)
        let rayon = m(24)
        capture.echelle = reglages.echelle
        if fondActuel?.style != reglages.style || fondActuel?.rayon != rayon {
            installerFond(reglages.style, rayon: rayon)
            fondActuel = (reglages.style, rayon)
        }
        // En déplacement, on garde l'écran où le panneau est déjà affiché.
        let ecran = (visible ? panneau.screen : nil) ?? NSScreen.main
        guard let zone = ecran?.visibleFrame else { return }
        let taille = m.taille(page: page)
        // On oublie le texte à chaque ouverture, ou si on choisit une autre place dans les réglages.
        if !visible || !reglages.eviterTexte || placeChoisie != reglages.position { (texte, placeLibre) = (nil, nil) }
        placeChoisie = reglages.position
        if let texte {
            // On part de la place actuelle : le panneau ne bouge que s'il cache encore le texte.
            placeLibre = (placeLibre ?? reglages.position).evitant(texte, taille: taille, ecran: zone)
        }
        let place = placeLibre ?? reglages.position
        let cadre = NSRect(origin: place.origine(taille: taille, ecran: zone), size: taille)
        // Passer par l'animation, même de durée nulle, arrête un glissement encore en cours.
        NSAnimationContext.runAnimationGroup({ contexte in
            contexte.duration = glisser && visible ? Self.dureeGlissement : 0
            contexte.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panneau.animator().setFrame(cadre, display: true)
        }, completionHandler: { [weak self] in self?.panneau.invalidateShadow() })
    }

    /// Déplace le panneau s'il cache la zone où l'on écrit (en coordonnées AppKit).
    func eviter(_ zone: CGRect, reglages: Reglages, page: PagePanneau, glisser: Bool) {
        guard visible, reglages.eviterTexte else { return }
        texte = zone
        disposer(reglages: reglages, page: page, glisser: glisser)
    }

    private func installerFond(_ style: StylePanneau, rayon: CGFloat) {

        if #available(macOS 26.0, *), style != .flou {
            let verre = NSGlassEffectView()
            verre.style = style == .liquidGlassClair ? .clear : .regular
            verre.cornerRadius = rayon
            contenu.removeFromSuperview()
            verre.contentView = contenu
            panneau.contentView = verre
            return
        }
        // Fond flouté aux coins arrondis, comme les bulles de macOS.
        let fond = NSVisualEffectView()
        fond.material = .hudWindow
        fond.blendingMode = .behindWindow
        fond.state = .active
        fond.maskImage = Self.masqueArrondi(rayon: rayon)
        panneau.contentView = fond
        // NSGlassEffectView place son contenu avec des contraintes et désactive le réglage automatique.
        // Sans le réactiver, le contenu garderait une taille nulle en revenant de Liquid Glass.
        contenu.removeFromSuperview()
        contenu.translatesAutoresizingMaskIntoConstraints = true
        contenu.autoresizingMask = [.width, .height]
        contenu.frame = fond.bounds
        fond.addSubview(contenu)
    }

    func afficher() {
        guard !visible else { return }
        visible = true
        panneau.alphaValue = 0
        panneau.orderFrontRegardless()
        animer(opacite: 1)
    }

    func masquer() {
        guard visible else { return }
        visible = false
        animer(opacite: 0) { [weak self] in
            // Si le panneau a été réaffiché entre-temps, on ne le cache pas.
            guard let self, !self.visible else { return }
            self.panneau.orderOut(nil)
        }
    }

    private func animer(opacite: CGFloat, fin: (() -> Void)? = nil) {
        NSAnimationContext.runAnimationGroup({ contexte in
            contexte.duration = 0.12
            panneau.animator().alphaValue = opacite
        }, completionHandler: fin)
    }

    /// Image extensible qui découpe le fond flouté en rectangle arrondi.
    private static func masqueArrondi(rayon: CGFloat) -> NSImage {
        let cote = rayon * 2 + 1
        let image = NSImage(size: NSSize(width: cote, height: cote), flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: rayon, yRadius: rayon).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: rayon, left: rayon, bottom: rayon, right: rayon)
        image.resizingMode = .stretch
        return image
    }
}
