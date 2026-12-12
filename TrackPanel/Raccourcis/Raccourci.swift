import AppKit

/// Ce que fait une case de la page « Raccourcis ».
enum Raccourci: Codable, Equatable {
    case aucun
    case application(chemin: String)
    case captureEcran
    case verrouiller
    case missionControl

    var nom: String {
        switch self {
        case .aucun: return "Vide"
        case .application(let chemin):
            return FileManager.default.displayName(atPath: chemin)
                .replacingOccurrences(of: ".app", with: "")
        case .captureEcran: return "Capture d'écran"
        case .verrouiller: return "Verrouiller"
        case .missionControl: return "Mission Control"
        }
    }

    /// Symbole à afficher (les apps utilisent leur propre icône).
    var symbole: String {
        switch self {
        case .aucun: return "plus"
        case .application: return "app"
        case .captureEcran: return "camera.viewfinder"
        case .verrouiller: return "lock"
        case .missionControl: return "rectangle.3.group"
        }
    }

    var cheminApp: String? {
        if case .application(let chemin) = self { return chemin }
        return nil
    }

    /// Les 9 cases proposées au départ.
    static let parDefaut: [Raccourci] = [
        .captureEcran, .verrouiller, .missionControl,
        .application(chemin: "/System/Library/CoreServices/Finder.app"),
        .application(chemin: "/Applications/Safari.app"),
        .application(chemin: "/System/Applications/Notes.app"),
        .aucun, .aucun, .aucun,
    ]

    // MARK: Exécution

    func executer() {
        switch self {
        case .aucun: break
        case .application(let chemin): Self.ouvrir(chemin)
        // L'outil de capture d'Apple : on choisit ensuite une zone, une fenêtre ou tout l'écran.
        case .captureEcran: Self.ouvrir("/System/Applications/Utilities/Screenshot.app")
        case .missionControl: Self.ouvrir("/System/Applications/Mission Control.app")
        case .verrouiller: Self.verrouillerEcran()
        }
    }

    private static func ouvrir(_ chemin: String) {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: chemin), configuration: configuration) { _, erreur in
            if erreur != nil { DispatchQueue.main.async { NSSound.beep() } }
        }
    }

    /// Verrouille l'écran, comme Ctrl + Cmd + Q.
    private static func verrouillerEcran() {
        typealias FnVerrouiller = @convention(c) () -> Int32
        let bibliotheque = BibliothequePrivee(
            chemin: "/System/Library/PrivateFrameworks/login.framework/login")
        if let verrouiller: FnVerrouiller = bibliotheque.fonction("SACLockScreenImmediate") {
            _ = verrouiller()
        } else {
            NSSound.beep()
        }
    }
}
