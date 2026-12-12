import Combine

/// Ce que l'overlay affiche. SwiftUI redessine la vue dès qu'une valeur change.
final class EtatPanneau: ObservableObject {
    /// Valeur de chaque curseur, de 0 à 1. Absente = réglage indisponible.
    @Published var valeurs: [TypeCurseur: Double] = [:]
    /// Le son est coupé.
    @Published var muet = false
    /// Couleur, échelle, raccourcis...
    @Published var reglages = Reglages()
    @Published private(set) var page = PagePanneau.pave
    /// Place de la page dans une bande sans fin : +1 vers la droite, -1 vers la gauche.
    /// Ainsi, passer de la dernière page à la première glisse dans le bon sens.
    @Published private(set) var rang = 0
    @Published var calculatrice = Calculatrice()
    /// Petite aide en bas de l'overlay.
    @Published var aide = ""
    @Published var verrouille = false
    /// Résistance de la luminosité sous 5 %.
    @Published var resistance = Resistance.aucune
    /// Zones sous les doigts.
    @Published var zonesActives: Set<Zone> = []

    /// Page qui se trouve à cette place dans la bande.
    func page(au rang: Int) -> PagePanneau {
        let pages = reglages.pages, n = pages.count
        return pages[(rang % n + n) % n]
    }

    /// Places à dessiner : la page affichée et ses deux voisines, prêtes à glisser.
    var rangsVisibles: [Int] {
        reglages.pages.count > 1 ? [rang - 1, rang, rang + 1] : [rang]
    }

    /// +1 = page suivante, -1 = précédente. Après la dernière, on revient à la première.
    func tourner(_ sens: Int) {
        guard reglages.pages.count > 1 else { return }
        rang += sens
        page = page(au: rang)
    }

    /// Après un changement des pages choisies : garde la page affichée, ou revient au pavé.
    func recaler() {
        rang = reglages.pages.firstIndex(of: page) ?? 0
        page = page(au: rang)
    }
}
