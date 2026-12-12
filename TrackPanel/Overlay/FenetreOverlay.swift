import AppKit
import SwiftUI

/// Fenêtre flottante semi-transparente.
/// Elle ne prend jamais le focus. Elle laisse passer les clics, sauf en mode souris.
final class FenetreOverlay {
    private let panneau: NSPanel
    private let contenu = NSView()
    private let capture = CaptureSouris()
    private var visible = false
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
    func disposer(reglages: Reglages, page: PagePanneau) {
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
        let origine = reglages.position.origine(taille: taille, ecran: zone)
        panneau.setFrame(NSRect(origin: origine, size: taille), display: true)
        panneau.invalidateShadow()
    }

    private func installerFond(_ style: StylePanneau, rayon: CGFloat) {
        contenu.removeFromSuperview()
        contenu.autoresizingMask = [.width, .height]

        if #available(macOS 26.0, *), style != .flou {
            let verre = NSGlassEffectView()
            verre.style = style == .liquidGlassClair ? .clear : .regular
            verre.cornerRadius = rayon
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
        contenu.frame = fond.bounds
        fond.addSubview(contenu)
        panneau.contentView = fond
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
