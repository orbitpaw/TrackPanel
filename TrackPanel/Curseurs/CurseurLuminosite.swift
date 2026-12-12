import CoreGraphics
import Foundation

/// Luminosité de l'écran intégré, via le framework privé DisplayServices.
final class CurseurLuminosite: Curseur {
    private typealias FnLire = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private typealias FnEcrire = @convention(c) (CGDirectDisplayID, Float) -> Int32

    private let file = FileDerniereValeur(nom: "luminosite")
    private let lireValeur: FnLire?
    private let ecrireValeur: FnEcrire?

    init() {
        let bibliotheque = BibliothequePrivee(
            chemin: "/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices")
        lireValeur = bibliotheque.fonction("DisplayServicesGetBrightness")
        ecrireValeur = bibliotheque.fonction("DisplayServicesSetBrightness")
    }

    /// Cherche l'écran du MacBook parmi les écrans allumés (aucun si le capot est fermé).
    static func ecranIntegre() -> CGDirectDisplayID? {
        var ecrans = [CGDirectDisplayID](repeating: 0, count: 16)
        var nombre: UInt32 = 0
        guard CGGetOnlineDisplayList(16, &ecrans, &nombre) == .success else { return nil }
        return ecrans.prefix(Int(nombre)).first { CGDisplayIsBuiltin($0) != 0 }
    }

    func lire(_ resultat: @escaping (Double?) -> Void) {
        file.file.async {
            var valeur: Float = 0
            var reponse: Double?
            if let ecran = Self.ecranIntegre(), let lireValeur = self.lireValeur,
               lireValeur(ecran, &valeur) == 0 {
                reponse = Double(min(max(valeur, 0), 1))
            }
            DispatchQueue.main.async { resultat(reponse) }
        }
    }

    func appliquer(_ valeur: Double) {
        file.envoyer(valeur) { v in
            guard let ecran = Self.ecranIntegre() else { return }
            _ = self.ecrireValeur?(ecran, Float(v))
        }
    }
}
