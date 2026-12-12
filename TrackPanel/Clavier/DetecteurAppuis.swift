/// Distingue un appui maintenu d'un double appui sur la touche d'activation.
/// Ne dépend pas du clavier réel : facile à tester. Les temps sont en secondes.
struct DetecteurAppuis {
    enum Decision { case rien, attendre, verrouiller, fermer }

    /// Durée maximale d'un appui « bref ».
    static let dureeBreve = 0.30
    /// Temps maximal entre les deux appuis.
    static let ecartMax = 0.35

    private var debut: Double?          // début de l'appui en cours
    private var finAppuiBref: Double?   // fin du dernier appui bref

    mutating func appuyer(_ temps: Double, verrouille: Bool) -> Decision {
        let precedent = finAppuiBref
        interrompre()
        // Panneau verrouillé : un seul appui suffit pour fermer. Cet appui n'est pas mémorisé,
        // donc fermer avec un double appui ne reverrouille pas le panneau.
        if verrouille { return .fermer }
        if let precedent, temps - precedent <= Self.ecartMax { return .verrouiller }
        debut = temps
        return .attendre
    }

    mutating func relacher(_ temps: Double, verrouille: Bool) -> Decision {
        let bref = debut.map { temps - $0 <= Self.dureeBreve } ?? false
        interrompre()
        if bref { finAppuiBref = temps }
        return verrouille ? .rien : .fermer
    }

    /// Une autre touche a été utilisée : c'était un raccourci, pas un double appui.
    mutating func interrompre() {
        debut = nil
        finAppuiBref = nil
    }
}
