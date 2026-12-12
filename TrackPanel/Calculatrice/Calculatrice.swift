import Foundation

/// Mini-calculatrice : retient ce qui est tapé et calcule en direct.
/// Respecte les priorités : 2+3*4 = 14.
struct Calculatrice: Equatable {
    /// Ce que l'utilisateur a tapé, par exemple « 12*3 ».
    private(set) var expression = ""
    /// Dernier résultat envoyé, affiché en gris tant qu'on ne tape rien d'autre.
    private(set) var dernierResultat: String?

    private static let operateurs: Set<Character> = ["+", "-", "*", "/"]
    private static let longueurMax = 40

    /// Résultat en direct (nil si le calcul est vide ou impossible).
    var resultat: String? {
        Self.evaluer(expression).map(Self.formater)
    }

    mutating func ajouter(_ touche: TouchePave) {
        switch touche {
        case .effacer:
            if !expression.isEmpty { expression.removeLast() }
        case .entree:
            break   // géré par `valider`
        default:
            ajouterCaractere(Character(touche.rawValue))
        }
    }

    private mutating func ajouterCaractere(_ c: Character) {
        guard expression.count < Self.longueurMax else { return }

        if Self.operateurs.contains(c) {
            // Un opérateur juste après un résultat : on continue le calcul avec ce résultat.
            if expression.isEmpty, let dernierResultat { expression = dernierResultat }
            if expression.isEmpty {
                if c == "-" { expression = "-" }      // nombre négatif
                return
            }
            if let fin = expression.last, Self.operateurs.contains(fin) {
                // « 5*- » est permis (5 × -2). Sinon, le nouvel opérateur remplace l'ancien.
                if c == "-", fin == "*" || fin == "/" { expression.append(c); return }
                while let f = expression.last, Self.operateurs.contains(f) { expression.removeLast() }
                if expression.isEmpty { if c == "-" { expression = "-" }; return }
            }
            expression.append(c)
            return
        }

        if c == "," {
            // Une seule virgule par nombre, et « , » tout seul devient « 0, ».
            let nombre = expression.reversed().prefix { !Self.operateurs.contains($0) }
            if nombre.contains(",") { return }
            if nombre.isEmpty { expression.append("0") }
        }
        expression.append(c)
    }

    /// Touche ⏎ : renvoie le résultat à écrire et vide le calcul.
    mutating func valider() -> String? {
        guard let resultat else { return nil }
        dernierResultat = resultat
        expression = ""
        return resultat
    }

    // MARK: Calcul

    static func evaluer(_ texte: String) -> Decimal? {
        // On ignore un opérateur en attente : « 12*3+ » affiche déjà 36.
        var caracteres = Array(texte)
        while let fin = caracteres.last, operateurs.contains(fin) { caracteres.removeLast() }
        guard !caracteres.isEmpty else { return nil }

        var i = 0
        func nombre() -> Decimal? {
            var chiffres = ""
            if i < caracteres.count, caracteres[i] == "-" { chiffres = "-"; i += 1 }
            while i < caracteres.count, !operateurs.contains(caracteres[i]) {
                chiffres.append(caracteres[i] == "," ? "." : caracteres[i])
                i += 1
            }
            return Decimal(string: chiffres, locale: Locale(identifier: "en_US_POSIX"))
        }

        // `total` garde les additions, `terme` la multiplication en cours.
        guard var terme = nombre() else { return nil }
        var total = Decimal(0)
        while i < caracteres.count {
            let operateur = caracteres[i]
            i += 1
            guard let suivant = nombre() else { return nil }
            switch operateur {
            case "*": terme *= suivant
            case "/":
                guard suivant != 0 else { return nil }   // division par zéro
                terme /= suivant
            case "+": total += terme; terme = suivant
            default: total += terme; terme = -suivant
            }
        }
        let resultat = total + terme
        return resultat.isNaN ? nil : resultat
    }

    /// Écrit le nombre à la française, avec 10 décimales au maximum.
    static func formater(_ valeur: Decimal) -> String {
        var source = valeur, arrondi = Decimal()
        NSDecimalRound(&arrondi, &source, 10, .plain)
        return NSDecimalNumber(decimal: arrondi)
            .description(withLocale: Locale(identifier: "en_US_POSIX"))
            .replacingOccurrences(of: ".", with: ",")
    }
}
