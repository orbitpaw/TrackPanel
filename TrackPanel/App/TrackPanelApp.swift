import AppKit

/// Point d'entrée de l'app.
@main
enum TrackPanelApp {
    @MainActor
    static func main() {
        let app = NSApplication.shared
        let delegue = DelegueApp()
        app.delegate = delegue
        app.setActivationPolicy(.accessory)   // pas d'icône dans le Dock
        withExtendedLifetime(delegue) { app.run() }
    }
}

final class DelegueApp: NSObject, NSApplicationDelegate {
    private var coordinateur: Coordinateur?
    private var barreMenus: BarreMenus?
    private var signalArret: DispatchSourceSignal?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Pendant les tests automatiques, on ne touche ni au trackpad ni aux permissions.
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil { return }

        let coordinateur = Coordinateur()
        self.coordinateur = coordinateur
        barreMenus = BarreMenus(coordinateur: coordinateur)
        coordinateur.lancer()

        // Arrêt demandé par le système ou par installer.sh : quitter proprement, en rendant la souris.
        signal(SIGTERM, SIG_IGN)
        let arret = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        arret.setEventHandler { NSApp.terminate(nil) }
        arret.resume()
        signalArret = arret

        if !PermissionAccessibilite.accordee {
            PermissionAccessibilite.inscrire()
            // Par un minuteur, et non par DispatchQueue.main : un message ouvert depuis cette file la
            // bloquerait, et le panneau ne marcherait pas tant que le message reste affiché.
            Timer.scheduledTimer(withTimeInterval: 0, repeats: false) { _ in PermissionAccessibilite.expliquer() }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        coordinateur?.arreter()   // rend toujours la souris avant de quitter
    }
}
