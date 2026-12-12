import AppKit
import SwiftUI

/// Fenêtre de la page de configuration.
final class FenetreReglages: NSObject, NSWindowDelegate {
    private let configuration: Configuration
    private let apercu: (Bool) -> Void
    private var fenetre: NSWindow?
    private var apercuActif = false

    init(configuration: Configuration, apercu: @escaping (Bool) -> Void) {
        self.configuration = configuration
        self.apercu = apercu
    }

    func ouvrir() {
        if fenetre == nil {
            fenetre = creer()
            ajusterNiveau()
        }
        NSApp.activate(ignoringOtherApps: true)
        fenetre?.makeKeyAndOrderFront(nil)
    }

    func creer() -> NSWindow {
        let vue = NSHostingController(rootView: VueReglages(configuration: configuration) { [weak self] in
            self?.montrerApercu($0)
        })
        vue.sizingOptions = []      // sinon macOS ajoute la hauteur de la barre de titre
        let nouvelle = NSWindow(contentViewController: vue)
        nouvelle.title = "Réglages de TrackPanel"
        nouvelle.styleMask = [.titled, .closable, .fullSizeContentView]
        nouvelle.titlebarAppearsTransparent = true
        nouvelle.titleVisibility = .hidden
        nouvelle.isReleasedWhenClosed = false
        nouvelle.delegate = self
        nouvelle.setContentSize(VueReglages.taille)
        nouvelle.center()
        // En haut de l'écran, pour laisser voir le panneau, qui s'affiche en bas par défaut.
        if let zone = NSScreen.main?.visibleFrame {
            nouvelle.setFrameOrigin(NSPoint(x: zone.midX - nouvelle.frame.width / 2,
                                            y: max(zone.maxY - nouvelle.frame.height - 12, zone.minY)))
        }
        return nouvelle
    }

    private func montrerApercu(_ actif: Bool) {
        apercuActif = actif
        ajusterNiveau()
        apercu(actif)
    }

    /// Pendant l'aperçu, les réglages passent devant le panneau : il ne cache ainsi aucun bouton.
    private func ajusterNiveau() {
        fenetre?.level = apercuActif ? NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1) : .normal
    }

    func windowWillClose(_ notification: Notification) {
        apercu(false)
        // Recréée à la prochaine ouverture (après la fin de la fermeture en cours).
        DispatchQueue.main.async { self.fenetre = nil }
    }
}
