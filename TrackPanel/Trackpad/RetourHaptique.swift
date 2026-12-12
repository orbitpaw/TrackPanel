import AppKit

/// Petite vibration du trackpad quand une touche du pavé est validée.
final class RetourHaptique {
    private typealias FnCreer = @convention(c) (UInt64) -> Unmanaged<CFTypeRef>?
    private typealias FnOuvrir = @convention(c) (CFTypeRef) -> Int32
    private typealias FnActionner = @convention(c) (CFTypeRef, Int32, UInt32, Float, Float) -> Int32

    private let bibliotheque = BibliothequePrivee(
        chemin: "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport")
    private var actionneur: CFTypeRef?
    private var actionner: FnActionner?

    func preparer(identifiantAppareil: UInt64?) {
        fermer()
        guard let identifiantAppareil,
              let creer: FnCreer = bibliotheque.fonction("MTActuatorCreateFromDeviceID"),
              let ouvrir: FnOuvrir = bibliotheque.fonction("MTActuatorOpen"),
              let nouveau = creer(identifiantAppareil)?.takeRetainedValue(),
              ouvrir(nouveau) == 0
        else { return }
        actionneur = nouveau
        actionner = bibliotheque.fonction("MTActuatorActuate")
    }

    func fermer() {
        if let actionneur, let fermer: FnOuvrir = bibliotheque.fonction("MTActuatorClose") {
            _ = fermer(actionneur)
        }
        actionneur = nil
    }

    func vibrer() {
        // 4 = intensité moyenne. En cas d'échec, on utilise la méthode officielle d'Apple.
        if let actionneur, let actionner, actionner(actionneur, 4, 0, 0, 0) == 0 { return }
        NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
    }
}
