import AppKit
import ApplicationServices

/// Gère la permission Accessibilité, indispensable pour bloquer la souris et taper des touches.
enum PermissionAccessibilite {
    static var accordee: Bool { AXIsProcessTrusted() }

    /// Inscrit TrackPanel dans la liste des Réglages (interrupteur éteint).
    /// Sans cet appel, l'app n'y apparaît pas du tout. macOS affiche aussi son propre message.
    static func inscrire() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
        _ = AXIsProcessTrustedWithOptions(options as CFDictionary)
    }

    /// Explique la démarche, puis ouvre la bonne page des Réglages.
    static func expliquer() {
        let alerte = NSAlert()
        alerte.messageText = "TrackPanel a besoin de votre autorisation"
        alerte.informativeText = """
            Pour lire la touche Fn, bloquer la souris et taper des chiffres, TrackPanel doit être \
            autorisé dans :

            Réglages Système → Confidentialité et sécurité → Accessibilité

            1. Cliquez sur « Ouvrir les Réglages ».
            2. Activez l'interrupteur à côté de TrackPanel.
            3. C'est tout : l'app démarre automatiquement.

            Si macOS affiche aussi son propre message, vous pouvez le fermer.
            Si TrackPanel n'est pas dans la liste, quittez les Réglages et rouvrez-les, ou cliquez sur « + » \
            et choisissez-le dans Applications.
            """
        alerte.addButton(withTitle: "Ouvrir les Réglages")
        alerte.addButton(withTitle: "Plus tard")
        alerte.window.level = .floating     // reste visible devant les autres fenêtres
        NSApp.activate(ignoringOtherApps: true)
        if alerte.runModal() == .alertFirstButtonReturn { ouvrirReglages() }
    }

    static func ouvrirReglages() {
        inscrire()
        ouvrir("x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
    }

    static func ouvrirReglagesClavier() {
        ouvrir("x-apple.systempreferences:com.apple.Keyboard-Settings.extension")
    }

    private static func ouvrir(_ adresse: String) {
        if let url = URL(string: adresse) { NSWorkspace.shared.open(url) }
    }
}
