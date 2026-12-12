import SwiftUI

/// Couleur des touches et jauges actives.
enum CouleurPanneau: String, Codable, CaseIterable, Identifiable {
    case systeme, bleu, violet, rose, rouge, orange, vert, gris
    var id: String { rawValue }

    var nom: String { self == .systeme ? "Couleur du Mac" : rawValue.capitalized }

    var couleur: Color {
        switch self {
        case .systeme: return .accentColor
        case .bleu: return .blue
        case .violet: return .purple
        case .rose: return .pink
        case .rouge: return .red
        case .orange: return .orange
        case .vert: return .green
        case .gris: return .gray
        }
    }
}

/// Fond du panneau.
enum StylePanneau: String, Codable, CaseIterable, Identifiable {
    case flou, liquidGlass, liquidGlassClair
    var id: String { rawValue }

    var nom: String {
        switch self {
        case .flou: return "Flou classique"
        case .liquidGlass: return "Liquid Glass"
        case .liquidGlassClair: return "Liquid Glass transparent"
        }
    }

    /// Liquid Glass existe depuis macOS 26.
    static var disponibles: [StylePanneau] {
        if #available(macOS 26.0, *) { return allCases }
        return [.flou]
    }
}

/// Endroit de l'écran où s'affiche le panneau.
enum PositionPanneau: String, Codable, CaseIterable, Identifiable {
    case hautGauche, haut, hautDroite, centre, basGauche, bas, basDroite
    var id: String { rawValue }

    var nom: String {
        switch self {
        case .hautGauche: return "En haut à gauche"
        case .haut: return "En haut"
        case .hautDroite: return "En haut à droite"
        case .centre: return "Au centre"
        case .basGauche: return "En bas à gauche"
        case .bas: return "En bas"
        case .basDroite: return "En bas à droite"
        }
    }

    /// Coin bas gauche du panneau dans la zone utile de l'écran.
    func origine(taille: CGSize, ecran: CGRect) -> CGPoint {
        let marge: CGFloat = 24
        let x: CGFloat
        switch self {
        case .hautGauche, .basGauche: x = ecran.minX + marge
        case .hautDroite, .basDroite: x = ecran.maxX - taille.width - marge
        default: x = ecran.midX - taille.width / 2
        }
        let y: CGFloat
        switch self {
        case .hautGauche, .haut, .hautDroite: y = ecran.maxY - taille.height - marge
        case .centre: y = ecran.midY - taille.height / 2
        default: y = ecran.minY + marge
        }
        return CGPoint(x: x, y: y)
    }
}

/// Avec quoi on utilise le panneau.
enum Pilotage: String, Codable, CaseIterable, Identifiable {
    case trackpad, souris
    var id: String { rawValue }
    var nom: String { self == .trackpad ? "Avec le trackpad" : "Avec la souris" }
}

/// Tout ce qui se règle dans la page de configuration.
struct Reglages: Codable, Equatable {
    // Apparence
    var style = StylePanneau.flou
    var couleur = CouleurPanneau.systeme
    var echelle = 1.0
    var position = PositionPanneau.bas
    // Contrôle
    var pilotage = Pilotage.trackpad
    /// Limites des touches adaptées à l'utilisateur (nil = standard).
    var frontieres: Frontieres?
    var effacementsParSeconde = 12.0
    var dureeTap = 0.40
    var vibrations = true
    /// Secondes sans activité avant de fermer le panneau verrouillé (0 = jamais).
    var fermetureAuto = 30.0
    // Pages
    var pageCalculatrice = true
    var pageRaccourcis = true
    var raccourcis = Raccourci.parDefaut

    /// Pages accessibles en balayant le pavé.
    var pages: [PagePanneau] {
        [.pave] + (pageCalculatrice ? [.calculatrice] : []) + (pageRaccourcis ? [.raccourcis] : [])
    }

    init() {}

    /// Un réglage absent ou illisible reprend sa valeur d'origine, sans perdre les autres.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func lire<T: Decodable>(_ cle: CodingKeys, _ defaut: T) -> T {
            (try? c.decodeIfPresent(T.self, forKey: cle)) ?? defaut
        }
        style = lire(.style, style)
        couleur = lire(.couleur, couleur)
        // Valeurs bornées : un fichier de réglages abîmé ne doit pas empêcher l'app de démarrer.
        echelle = min(max(lire(.echelle, echelle), 0.7), 1.5)
        position = lire(.position, position)
        pilotage = lire(.pilotage, pilotage)
        if let lues = try? c.decodeIfPresent(Frontieres.self, forKey: .frontieres), lues.valides { frontieres = lues }
        effacementsParSeconde = min(max(lire(.effacementsParSeconde, effacementsParSeconde), 4), 25)
        dureeTap = min(max(lire(.dureeTap, dureeTap), 0.2), 0.8)
        vibrations = lire(.vibrations, vibrations)
        fermetureAuto = max(lire(.fermetureAuto, fermetureAuto), 0)
        pageCalculatrice = lire(.pageCalculatrice, pageCalculatrice)
        pageRaccourcis = lire(.pageRaccourcis, pageRaccourcis)
        // Case par case : un raccourci illisible devient vide, les autres sont gardés.
        let lus = lire(.raccourcis, [RaccourciSouple]())
        if lus.count == raccourcis.count { raccourcis = lus.map(\.raccourci) }
    }

    private struct RaccourciSouple: Decodable {
        let raccourci: Raccourci
        init(from decoder: Decoder) { raccourci = (try? Raccourci(from: decoder)) ?? .aucun }
    }
}

/// Garde les réglages en mémoire et les enregistre à chaque changement.
final class Configuration: ObservableObject {
    private static let cle = "reglages"

    @Published var reglages: Reglages {
        didSet {
            guard reglages != oldValue, let donnees = try? JSONEncoder().encode(reglages) else { return }
            UserDefaults.standard.set(donnees, forKey: Self.cle)
        }
    }

    init() {
        let donnees = UserDefaults.standard.data(forKey: Self.cle)
        reglages = donnees.flatMap { try? JSONDecoder().decode(Reglages.self, from: $0) } ?? Reglages()
    }
}
