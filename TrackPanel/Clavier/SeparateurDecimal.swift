import Foundation

/// « , » ou « . » selon la région choisie sur le Mac.
/// Dans le code, la touche s'appelle toujours « virgule » ; seuls l'affichage et la frappe changent.
enum SeparateurDecimal {
    /// On lit le réglage du Mac, car `Locale.current` dépend aussi de la langue de l'app (le français).
    static var actuel: String {
        pour(region: UserDefaults.standard.string(forKey: "AppleLocale") ?? Locale.current.identifier)
    }

    static func pour(region: String) -> String {
        Locale(identifier: region).decimalSeparator == "." ? "." : ","
    }

    /// Prépare un nombre de la calculatrice pour l'affichage.
    static func afficher(_ texte: String) -> String {
        texte.replacingOccurrences(of: ",", with: actuel)
    }
}
