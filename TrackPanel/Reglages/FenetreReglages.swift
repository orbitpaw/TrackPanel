import AppKit
import SwiftUI

/// Fenêtre de la page de configuration.
final class FenetreReglages: NSObject, NSWindowDelegate {
    private let configuration: Configuration
    private let apercu: (Bool) -> Void
    private var fenetre: NSWindow?

    init(configuration: Configuration, apercu: @escaping (Bool) -> Void) {
        self.configuration = configuration
        self.apercu = apercu
    }

    func ouvrir() {
        if fenetre == nil {
            let vue = NSHostingController(rootView: VueReglages(configuration: configuration, apercu: apercu))
            let nouvelle = NSWindow(contentViewController: vue)
            nouvelle.title = "Réglages de TrackPanel"
            nouvelle.styleMask = [.titled, .closable]
            nouvelle.isReleasedWhenClosed = false
            nouvelle.delegate = self
            nouvelle.center()
            fenetre = nouvelle
        }
        NSApp.activate(ignoringOtherApps: true)
        fenetre?.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        apercu(false)
        // Recréée à la prochaine ouverture (après la fin de la fermeture en cours).
        DispatchQueue.main.async { self.fenetre = nil }
    }
}
