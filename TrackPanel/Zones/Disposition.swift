import CoreGraphics

/// Les deux curseurs, de gauche à droite.
enum TypeCurseur: Int, CaseIterable, Identifiable {
    case luminosite, volume
    var id: Int { rawValue }
}

/// Les touches du pavé numérique.
enum TouchePave: String, CaseIterable, Identifiable {
    case divise = "/", multiplie = "*", moins = "-", effacer = "⌫"
    case sept = "7", huit = "8", neuf = "9", plus = "+"
    case quatre = "4", cinq = "5", six = "6"
    case un = "1", deux = "2", trois = "3", entree = "⏎"
    case zero = "0", virgule = ","
    var id: String { rawValue }
}

/// Une zone du trackpad.
enum Zone: Hashable {
    case curseur(TypeCurseur)
    case touche(TouchePave)
    case raccourci(Int)          // numéro de la case, de 0 à 8
}

/// Ce qu'affiche la partie droite du trackpad. On change de page en balayant.
enum PagePanneau: Int, CaseIterable, Identifiable {
    case pave, calculatrice, raccourcis
    var id: Int { rawValue }

    var nom: String {
        switch self {
        case .pave: return "Pavé"
        case .calculatrice: return "Calculatrice"
        case .raccourcis: return "Raccourcis"
        }
    }
}

/// Limites entre les touches du pavé, de 0 à 1.
/// Sans regarder ses doigts, on vise souvent un peu à côté, toujours dans le même sens.
/// On déplace alors ces limites invisibles ; le dessin du panneau, lui, ne change pas.
struct Frontieres: Codable, Equatable {
    /// Entre les 4 colonnes, de gauche à droite.
    var x: [Double]
    /// Entre les 5 lignes, de haut en bas (y = 0 en bas du trackpad).
    var y: [Double]

    static let standard = Frontieres(x: [0.25, 0.50, 0.75], y: [0.8, 0.6, 0.4, 0.2])

    /// Refuse des limites abîmées ou trop éloignées : chaque touche doit rester utilisable.
    var valides: Bool {
        func proches(_ a: [Double], _ b: [Double]) -> Bool {
            a.count == b.count && zip(a, b).allSatisfy { abs($0 - $1) <= 0.09 }
        }
        return proches(x, Self.standard.x) && proches(y, Self.standard.y)
    }
}

/// Découpage du trackpad. L'overlay utilise les mêmes valeurs : ce qu'on voit = ce qu'on touche.
enum Disposition {
    /// Part de la largeur réservée aux curseurs, sur la page Raccourcis.
    static let largeurCurseurs = 0.30

    /// Le pavé et la calculatrice occupent tout le trackpad : pas de curseurs sur ces pages.
    static func largeurCurseurs(_ page: PagePanneau) -> Double { page == .raccourcis ? largeurCurseurs : 0 }

    /// Page affichée (à modifier sur le fil principal).
    static var page = PagePanneau.pave

    /// Limites utilisées pour le pavé et la calculatrice (à modifier sur le fil principal).
    static var frontieres = Frontieres.standard

    /// Les raccourcis forment une grille de 3 × 3 grandes cases.
    static let coteRaccourcis = 3

    /// Proportions du trackpad du MacBook Air (largeur / hauteur).
    static let proportions = 12194.0 / 7408.0

    /// Le pavé, ligne par ligne, de haut en bas. Une touche répétée occupe plusieurs cases.
    static let grille: [[TouchePave]] = [
        [.divise, .multiplie, .moins,   .effacer],
        [.sept,   .huit,      .neuf,    .plus],
        [.quatre, .cinq,      .six,     .plus],
        [.un,     .deux,      .trois,   .entree],
        [.zero,   .zero,      .virgule, .entree],
    ]
    static let colonnes = 4
    static let lignes = 5

    /// Quelle zone se trouve sous ce point ? (x, y de 0 à 1, y = 0 en bas)
    static func zone(x: Double, y: Double) -> Zone {
        let largeurCurseurs = largeurCurseurs(page)
        if largeurCurseurs > 0, x < largeurCurseurs {
            let nombre = TypeCurseur.allCases.count
            let colonne = Int(x / largeurCurseurs * Double(nombre))
            return .curseur(TypeCurseur.allCases[min(max(colonne, 0), nombre - 1)])
        }
        let xPave = (x - largeurCurseurs) / (1 - largeurCurseurs)
        if page == .raccourcis {
            let n = coteRaccourcis
            let colonne = min(max(Int(xPave * Double(n)), 0), n - 1)
            let ligne = min(max(Int((1 - y) * Double(n)), 0), n - 1)
            return .raccourci(ligne * n + colonne)
        }
        // On compte les limites dépassées : le résultat reste toujours dans la grille.
        let colonne = frontieres.x.filter { x >= $0 }.count
        let ligne = frontieres.y.filter { y <= $0 }.count
        return .touche(grille[min(ligne, lignes - 1)][min(colonne, colonnes - 1)])
    }

    /// Rectangle d'une touche, en nombre de cases (origine en haut à gauche du pavé).
    static func cases(de touche: TouchePave) -> CGRect {
        var rectangle = CGRect.null
        for (l, ligne) in grille.enumerated() {
            for (c, t) in ligne.enumerated() where t == touche {
                rectangle = rectangle.union(CGRect(x: c, y: l, width: 1, height: 1))
            }
        }
        return rectangle
    }

    /// Transforme la hauteur du doigt en valeur de 0 à 1.
    /// Une petite marge en haut et en bas permet d'atteindre facilement 0 % et 100 %.
    static func valeurCurseur(y: Double) -> Double {
        let marge = 0.08
        return min(max((y - marge) / (1 - 2 * marge), 0), 1)
    }
}
