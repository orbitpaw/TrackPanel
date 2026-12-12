import Foundation

/// Charge un framework privé d'Apple pendant l'exécution.
/// Si Apple supprime une fonction un jour, l'app perd cette option mais ne plante pas au démarrage.
final class BibliothequePrivee {
    private let poignee: UnsafeMutableRawPointer?

    init(chemin: String) {
        poignee = dlopen(chemin, RTLD_LAZY)
    }

    /// Cherche une fonction par son nom. `T` doit être un type @convention(c).
    func fonction<T>(_ nom: String) -> T? {
        guard let poignee, let symbole = dlsym(poignee, nom) else { return nil }
        return unsafeBitCast(symbole, to: T.self)
    }
}
