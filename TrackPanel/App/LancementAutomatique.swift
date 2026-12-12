import AppKit
import ServiceManagement

/// Ouvre TrackPanel automatiquement à l'ouverture de session.
enum LancementAutomatique {
    static var actif: Bool { SMAppService.mainApp.status == .enabled }

    static func basculer() {
        do {
            if actif {
                try SMAppService.mainApp.unregister()
                return
            }
            try SMAppService.mainApp.register()
        } catch {
            // Si l'utilisateur doit seulement donner son accord, on l'envoie dans les Réglages.
            if SMAppService.mainApp.status != .requiresApproval {
                let alerte = NSAlert()
                alerte.messageText = "Impossible de modifier le lancement au démarrage"
                alerte.informativeText = error.localizedDescription
                NSApp.activate(ignoringOtherApps: true)
                alerte.runModal()
                return
            }
        }
        if SMAppService.mainApp.status == .requiresApproval {
            SMAppService.openSystemSettingsLoginItems()
        }
    }
}
