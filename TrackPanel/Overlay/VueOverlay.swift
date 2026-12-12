import SwiftUI

/// Dimensions du panneau, multipliées par l'échelle choisie dans les réglages.
struct Mesures {
    let echelle: CGFloat

    static let largeurBase: CGFloat = 560
    static let marge: CGFloat = 10
    static let hauteurAide: CGFloat = 14
    static let hauteurEcran: CGFloat = 46     // écran de la calculatrice
    static let espace: CGFloat = 4

    /// Agrandit une mesure selon l'échelle.
    func callAsFunction(_ valeur: CGFloat) -> CGFloat { (valeur * echelle).rounded() }

    var largeur: CGFloat { self(Self.largeurBase) }
    var hauteur: CGFloat { self(Self.largeurBase / Disposition.proportions) }

    /// Taille totale de la fenêtre.
    func taille(page: PagePanneau) -> CGSize {
        var h = hauteur + self(Self.espace) + self(Self.hauteurAide) + 2 * self(Self.marge)
        if page == .calculatrice { h += self(Self.hauteurEcran) + self(Self.espace) }
        return CGSize(width: largeur + 2 * self(Self.marge), height: h)
    }
}

/// Reproduit la disposition du trackpad : le pavé en entier, ou les jauges et les raccourcis.
struct VueOverlay: View {
    @ObservedObject var etat: EtatPanneau

    private var m: Mesures { Mesures(echelle: etat.reglages.echelle) }
    private var teinte: Color { etat.reglages.couleur.couleur }

    var body: some View {
        let largeur = m.taille(page: etat.page).width
        VStack(spacing: m(Mesures.espace)) {
            // Les pages sont côte à côte, comme une bande qui glisse sous le panneau.
            ZStack(alignment: .bottom) {
                ForEach(etat.rangsVisibles, id: \.self) { rang in
                    contenu(etat.page(au: rang), affichee: rang == etat.rang)
                        .offset(x: CGFloat(rang - etat.rang) * largeur)
                        .transition(.identity)
                }
            }
            pied
        }
        .padding(.bottom, m(Mesures.marge))
        // Calé en bas : le pavé ne bouge pas quand la fenêtre grandit pour la calculatrice.
        // Minimum 0 : une page voisine plus haute ne doit pas décaler la page affichée.
        .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .bottom)
        .clipShape(RoundedRectangle(cornerRadius: m(24)))
    }

    /// Une page entière. Seule la page affichée réagit aux doigts.
    private func contenu(_ page: PagePanneau, affichee: Bool) -> some View {
        VStack(spacing: m(Mesures.espace)) {
            if page == .calculatrice {
                VueEcranCalculatrice(calculatrice: etat.calculatrice, m: m, teinte: teinte)
                    .frame(width: m.largeur, height: m(Mesures.hauteurEcran))
            }
            panneau(page, zones: affichee ? etat.zonesActives : [],
                    resistance: affichee ? etat.resistance : .aucune)
        }
    }

    private func panneau(_ page: PagePanneau, zones: Set<Zone>, resistance: Resistance) -> some View {
        let largeurCurseurs = m.largeur * Disposition.largeurCurseurs(page)
        return HStack(spacing: 0) {
            if largeurCurseurs > 0 {
                HStack(spacing: 0) {
                    ForEach(TypeCurseur.allCases) { type in
                        VueJauge(type: type, valeur: etat.valeurs[type],
                                 muet: type == .volume && etat.muet,
                                 active: zones.contains(.curseur(type)),
                                 resistance: type == .luminosite ? resistance : .aucune,
                                 m: m, teinte: teinte)
                            .frame(width: largeurCurseurs / CGFloat(TypeCurseur.allCases.count))
                    }
                }
                .frame(width: largeurCurseurs)
            }

            ZStack {
                if page == .raccourcis {
                    VueRaccourcis(raccourcis: etat.reglages.raccourcis,
                                  zonesActives: zones, m: m, teinte: teinte)
                } else {
                    VuePave(zonesActives: zones, m: m, teinte: teinte)
                }
            }
            .opacity(resistance == .aucune ? 1 : 0.15)
            .overlay {
                if resistance != .aucune {
                    VueAvertissement(resistance: resistance, m: m)
                        .transition(.scale(scale: 0.9).combined(with: .opacity))
                }
            }
            .animation(.easeOut(duration: 0.2), value: resistance == .aucune)
        }
        .frame(width: m.largeur, height: m.hauteur)
    }

    /// Ligne du bas : aide au centre, points des pages à droite.
    private var pied: some View {
        ZStack {
            HStack(spacing: m(4)) {
                if etat.verrouille { Image(systemName: "lock.fill") }
                Text(etat.aide)
            }
            .foregroundStyle(etat.verrouille ? teinte : Color.secondary)

            if etat.reglages.pages.count > 1 {
                HStack(spacing: m(5)) {
                    Spacer()
                    Text(etat.page.nom).foregroundStyle(.secondary)
                        .transaction { $0.animation = nil }     // le nom change d'un coup
                    ForEach(etat.reglages.pages) { page in
                        Circle()
                            .fill(page == etat.page ? teinte : Color.primary.opacity(0.25))
                            .frame(width: m(6), height: m(6))
                    }
                }
                .padding(.trailing, m(6))
            }
        }
        .font(.system(size: m(11), weight: .medium))
        .lineLimit(1)
        .frame(width: m.largeur, height: m(Mesures.hauteurAide))
    }
}

/// Calcul en cours et résultat en direct.
private struct VueEcranCalculatrice: View {
    let calculatrice: Calculatrice
    let m: Mesures
    let teinte: Color

    /// Affiche de vrais signes × et ÷.
    private func joli(_ texte: String) -> String {
        SeparateurDecimal.afficher(texte).replacingOccurrences(of: "*", with: " × ").replacingOccurrences(of: "/", with: " ÷ ")
            .replacingOccurrences(of: "+", with: " + ")
    }

    var body: some View {
        let vide = calculatrice.expression.isEmpty
        HStack(spacing: m(10)) {
            Text(vide ? "Tape un calcul, puis ⏎ pour écrire le résultat" : joli(calculatrice.expression))
                .font(.system(size: m(vide ? 13 : 20), design: .rounded))
                .foregroundStyle(.secondary)
                .truncationMode(.head)
            Spacer(minLength: 0)
            Text(vide ? SeparateurDecimal.afficher(calculatrice.dernierResultat ?? "0")
                 : "= " + SeparateurDecimal.afficher(calculatrice.resultat ?? "…"))
                .font(.system(size: m(26), weight: .semibold, design: .rounded))
                .foregroundStyle(vide ? Color.secondary : teinte)
                .minimumScaleFactor(0.5)
                .layoutPriority(1)
        }
        .monospacedDigit()
        .lineLimit(1)
        .padding(.horizontal, m(14))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: m(12), style: .continuous))
        .padding(.horizontal, m(3))
    }
}

/// Message affiché quand on essaie de passer sous 5 % de luminosité.
private struct VueAvertissement: View {
    let resistance: Resistance
    let m: Mesures

    private var progression: Double {
        switch resistance {
        case .aucune: return 0
        case .enCours(let p): return p
        case .forcee: return 1
        }
    }

    var body: some View {
        VStack(spacing: m(10)) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: m(34)))
                .foregroundStyle(.orange)
                .scaleEffect(1 + 0.25 * progression)
            Text(resistance == .forcee ? "Écran très sombre" : "Attention")
                .font(.system(size: m(20), weight: .bold))
            Text(resistance == .forcee
                 ? "Remonte le doigt pour rallumer l'écran."
                 : "Sous 5 %, l'écran peut devenir noir.\nContinue de tirer vers le bas pour forcer.")
                .font(.system(size: m(14)))
                .multilineTextAlignment(.center)
            // Barre qui se remplit pendant qu'on force.
            ZStack(alignment: .leading) {
                Capsule().fill(.primary.opacity(0.15))
                Capsule().fill(.orange).frame(width: m(220) * progression)
            }
            .frame(width: m(220), height: m(8))
        }
        .padding(m(20))
    }
}

/// Une jauge verticale, avec son icône et son pourcentage au-dessus.
private struct VueJauge: View {
    let type: TypeCurseur
    let valeur: Double?
    let muet: Bool
    let active: Bool
    let resistance: Resistance
    let m: Mesures
    let teinte: Color

    /// 0 = au repos, 1 = tirée au maximum.
    private var tension: Double {
        if case .enCours(let p) = resistance { return p }
        return 0
    }

    private var couleur: Color {
        if resistance != .aucune { return .orange }
        return active ? teinte : .primary
    }

    private var icone: String {
        switch type {
        case .luminosite: return "sun.max.fill"
        case .volume: return !muet && (valeur ?? 0) > 0 ? "speaker.wave.2.fill" : "speaker.slash.fill"
        }
    }

    private var texte: String {
        guard let valeur else { return "—" }
        return muet ? "Muet" : "\(Int((valeur * 100).rounded())) %"
    }

    var body: some View {
        VStack(spacing: m(5)) {
            Image(systemName: icone)
                .font(.system(size: m(15), weight: .semibold))
                .frame(height: m(18))
            Text(texte)
                .font(.system(size: m(12), weight: .medium))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            GeometryReader { geo in
                ZStack(alignment: .bottom) {
                    Rectangle().fill(.primary.opacity(0.12))
                    Rectangle()
                        .fill(active ? couleur : Color.primary.opacity(muet ? 0.2 : 0.55))
                        .frame(height: geo.size.height * (valeur ?? 0))
                }
                .clipShape(RoundedRectangle(cornerRadius: m(12), style: .continuous))
            }
            .frame(maxWidth: m(40))
            .padding(.horizontal, m(5))
        }
        .foregroundStyle(couleur)
        // La jauge tremble et s'étire vers le bas, de plus en plus fort, puis revient comme un ressort.
        .scaleEffect(x: 1 - 0.08 * tension, y: 1 + 0.04 * tension, anchor: .top)
        .offset(x: sin(tension * 90) * 4 * tension)
        .animation(.spring(response: 0.3, dampingFraction: 0.4), value: tension == 0)
        .opacity(valeur == nil ? 0.4 : 1)
        .padding(.vertical, m(4))
    }
}

/// Le pavé numérique (aussi utilisé par la calculatrice).
private struct VuePave: View {
    let zonesActives: Set<Zone>
    let m: Mesures
    let teinte: Color

    var body: some View {
        GeometryReader { geo in
            let l = geo.size.width / CGFloat(Disposition.colonnes)
            let h = geo.size.height / CGFloat(Disposition.lignes)
            ForEach(TouchePave.allCases) { touche in
                let r = Disposition.cases(de: touche)
                let active = zonesActives.contains(.touche(touche))
                ZStack {
                    RoundedRectangle(cornerRadius: m(10), style: .continuous)
                        .fill(active ? teinte : Color.primary.opacity(0.12))
                    symbole(touche)
                        .font(.system(size: m(24), weight: .medium, design: .rounded))
                        .foregroundStyle(active ? Color.white : Color.primary)
                }
                .padding(m(3))
                .frame(width: r.width * l, height: r.height * h)
                .position(x: r.midX * l, y: r.midY * h)
            }
        }
    }

    @ViewBuilder
    private func symbole(_ touche: TouchePave) -> some View {
        switch touche {
        case .divise: Image(systemName: "divide")
        case .multiplie: Image(systemName: "multiply")
        case .moins: Image(systemName: "minus")
        case .plus: Image(systemName: "plus")
        case .effacer: Image(systemName: "delete.left")
        case .entree: Image(systemName: "return")
        case .virgule: Text(SeparateurDecimal.actuel)
        default: Text(touche.rawValue)
        }
    }
}

/// La page des raccourcis : 9 grandes cases.
private struct VueRaccourcis: View {
    let raccourcis: [Raccourci]
    let zonesActives: Set<Zone>
    let m: Mesures
    let teinte: Color

    var body: some View {
        GeometryReader { geo in
            let n = Disposition.coteRaccourcis
            let l = geo.size.width / CGFloat(n), h = geo.size.height / CGFloat(n)
            ForEach(raccourcis.indices, id: \.self) { i in
                let raccourci = raccourcis[i]
                let active = raccourci != .aucun && zonesActives.contains(.raccourci(i))
                ZStack {
                    RoundedRectangle(cornerRadius: m(14), style: .continuous)
                        .fill(active ? teinte : Color.primary.opacity(raccourci == .aucun ? 0.04 : 0.12))
                    if raccourci != .aucun {
                        VStack(spacing: m(5)) {
                            IconeRaccourci(raccourci: raccourci, taille: m(38))
                            Text(raccourci.nom)
                                .font(.system(size: m(12), weight: .medium))
                                .lineLimit(1)
                        }
                        .foregroundStyle(active ? Color.white : Color.primary)
                        .padding(.horizontal, m(6))
                    }
                }
                .padding(m(3))
                .frame(width: l, height: h)
                .position(x: (CGFloat(i % n) + 0.5) * l, y: (CGFloat(i / n) + 0.5) * h)
            }
        }
    }
}

/// Icône d'un raccourci : celle de l'app, ou un symbole.
struct IconeRaccourci: View {
    let raccourci: Raccourci
    let taille: CGFloat

    var body: some View {
        if let chemin = raccourci.cheminApp {
            // On suit les alias, sinon macOS ajoute une petite flèche sur l'icône.
            let reel = URL(fileURLWithPath: chemin).resolvingSymlinksInPath().path
            Image(nsImage: NSWorkspace.shared.icon(forFile: reel))
                .resizable()
                .frame(width: taille, height: taille)
        } else {
            Image(systemName: raccourci.symbole)
                .font(.system(size: taille * 0.7, weight: .medium))
                .frame(width: taille, height: taille)
        }
    }
}
