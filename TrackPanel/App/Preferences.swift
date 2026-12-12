import Foundation

/// Réglages conservés entre deux lancements.
enum Preferences {
    private static let stockage = UserDefaults.standard

    static var active: Bool {
        get { stockage.object(forKey: "active") as? Bool ?? true }
        set { stockage.set(newValue, forKey: "active") }
    }
    static var overlayVisible: Bool {
        get { stockage.object(forKey: "overlayVisible") as? Bool ?? true }
        set { stockage.set(newValue, forKey: "overlayVisible") }
    }
    static var touche: ToucheActivation {
        get { stockage.string(forKey: "touche").flatMap(ToucheActivation.init) ?? .fn }
        set { stockage.set(newValue.rawValue, forKey: "touche") }
    }
}
