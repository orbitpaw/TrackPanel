import Combine

/// Ce que l'overlay affiche. SwiftUI redessine la vue dès qu'une valeur change.
final class EtatPanneau: ObservableObject {
    /// Valeur de chaque curseur, de 0 à 1. Absente = réglage indisponible.
    @Published var valeurs: [TypeCurseur: Double] = [:]
    /// Le son est coupé.
    @Published var muet = false
    /// Taille des touches, pour redessiner l'overlay quand elle change.
    @Published var taille = TailleTouches.grande
    /// Couleur, échelle, raccourcis...
    @Published var reglages = Reglages()
    @Published var page = PagePanneau.pave
    @Published var calculatrice = Calculatrice()
    /// Petite aide en bas de l'overlay.
    @Published var aide = ""
    @Published var verrouille = false
    /// Résistance de la luminosité sous 5 %.
    @Published var resistance = Resistance.aucune
    /// Zones sous les doigts.
    @Published var zonesActives: Set<Zone> = []
}
