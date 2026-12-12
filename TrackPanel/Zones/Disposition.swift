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

/// Taille des touches du pavé. Plus elles sont larges, plus les curseurs sont étroits.
enum TailleTouches: String, CaseIterable {
    case normale, grande, tresGrande

    var nom: String {
        switch self {
        case .normale: return "Normales"
        case .grande: return "Grandes"
        case .tresGrande: return "Très grandes"
        }
    }

    /// Part de la largeur du trackpad laissée aux curseurs.
    var largeurCurseurs: Double {
        switch self {
        case .normale: return 0.30
        case .grande: return 0.22
        case .tresGrande: return 0.16
        }
    }
}

/// Découpage du trackpad. L'overlay utilise les mêmes valeurs : ce qu'on voit = ce qu'on touche.
enum Disposition {
    /// Part de la largeur réservée aux curseurs.
    static var largeurCurseurs: Double { taille.largeurCurseurs }

    /// Taille choisie dans le menu (à modifier sur le fil principal).
    static var taille = TailleTouches.grande

    /// Page affichée (à modifier sur le fil principal).
    static var page = PagePanneau.pave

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
        if x < largeurCurseurs {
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
        let colonne = Int(xPave * Double(colonnes))
        let ligne = Int((1 - y) * Double(lignes))
        return .touche(grille[min(max(ligne, 0), lignes - 1)][min(max(colonne, 0), colonnes - 1)])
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
