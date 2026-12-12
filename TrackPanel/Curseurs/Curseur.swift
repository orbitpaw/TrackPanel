import Foundation

/// Ce que chaque curseur (luminosité, volume) doit savoir faire.
/// Les valeurs vont toujours de 0 (en bas) à 1 (en haut).
protocol Curseur: AnyObject {
    /// Lit la valeur actuelle. Le résultat arrive sur le fil principal (nil = indisponible).
    func lire(_ resultat: @escaping (Double?) -> Void)
    /// Nouvelle valeur à appliquer.
    func appliquer(_ valeur: Double)
}

/// File de travail qui ne garde que la dernière valeur demandée.
/// Si macOS est lent à appliquer un réglage, on saute les étapes intermédiaires au lieu d'accumuler du retard.
final class FileDerniereValeur {
    let file: DispatchQueue
    private let verrou = NSLock()
    private var enAttente: Double?

    init(nom: String) {
        file = DispatchQueue(label: "TrackPanel." + nom, qos: .userInteractive)
    }

    func envoyer(_ valeur: Double, action: @escaping (Double) -> Void) {
        verrou.lock()
        let dejaPlanifie = enAttente != nil
        enAttente = valeur
        verrou.unlock()
        guard !dejaPlanifie else { return }

        file.async {
            self.verrou.lock()
            let derniere = self.enAttente
            self.enAttente = nil
            self.verrou.unlock()
            if let derniere { action(derniere) }
        }
    }
}
