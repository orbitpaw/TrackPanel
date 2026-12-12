import SwiftUI

/// Icône blanche sur un carré coloré, comme dans les Réglages du Mac.
struct IconeSection: View {
    let symbole: String
    let couleur: Color

    var body: some View {
        Image(systemName: symbole)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 22, height: 22)
            .background(couleur.gradient, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
    }
}

/// Carte cliquable : une image, un nom, et un cadre coloré si elle est choisie.
struct CarteChoix<Image: View>: View {
    let nom: String
    let choisie: Bool
    let action: () -> Void
    @ViewBuilder let image: Image

    var body: some View {
        Button(action: action) {
            VStack(spacing: 7) {
                image
                    .frame(maxWidth: .infinity)
                    .frame(height: 84)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .padding(3)
                    .overlay {
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .strokeBorder(choisie ? Color.accentColor : .clear, lineWidth: 2.5)
                    }
                Text(nom)
                    .font(.callout.weight(choisie ? .semibold : .regular))
                    .foregroundStyle(choisie ? .primary : .secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(nom)
        .accessibilityAddTraits(choisie ? .isSelected : [])
    }
}

/// Petit dessin d'une page du panneau.
struct MiniPage: View {
    let page: PagePanneau
    let teinte: Color

    private let espace: CGFloat = 2.5

    private func touche(_ couleur: Color = .primary.opacity(0.16)) -> some View {
        RoundedRectangle(cornerRadius: 2.5, style: .continuous).fill(couleur)
    }

    private func grille(lignes: Int, colonnes: Int, active: Int) -> some View {
        VStack(spacing: espace) {
            ForEach(0..<lignes, id: \.self) { l in
                HStack(spacing: espace) {
                    ForEach(0..<colonnes, id: \.self) { c in
                        if l * colonnes + c == active { touche(teinte) } else { touche() }
                    }
                }
            }
        }
    }

    private func jauge(_ part: CGFloat) -> some View {
        touche().overlay(alignment: .bottom) {
            GeometryReader { g in
                touche(teinte).frame(height: g.size.height * part).frame(maxHeight: .infinity, alignment: .bottom)
            }
        }
        .frame(width: 7)
    }

    var body: some View {
        VStack(spacing: espace) {
            switch page {
            case .pave:
                grille(lignes: 4, colonnes: 4, active: 5)
            case .calculatrice:
                touche(teinte.opacity(0.55)).frame(height: 9)
                grille(lignes: 3, colonnes: 4, active: -1)
            case .raccourcis:
                HStack(spacing: 4) {
                    jauge(0.7)
                    jauge(0.4)
                    grille(lignes: 3, colonnes: 3, active: -1)
                }
            }
        }
        .padding(5)
        .accessibilityHidden(true)
    }
}

/// Aperçu d'un style : le panneau devant un fond d'écran coloré.
struct MiniStyle: View {
    let style: StylePanneau
    let teinte: Color

    private var forme: RoundedRectangle { RoundedRectangle(cornerRadius: 8, style: .continuous) }

    private let largeur: CGFloat = 96, hauteur: CGFloat = 62

    var body: some View {
        ZStack {
            fondEcran
            // Le même fond d'écran, flouté à l'endroit du panneau. Chaque style a son flou et son voile.
            fondEcran
                .blur(radius: flou)
                .overlay { Color(nsColor: .windowBackgroundColor).opacity(voile) }
                .mask { forme.frame(width: largeur, height: hauteur) }
            MiniPage(page: .pave, teinte: teinte)
                .frame(width: largeur, height: hauteur)
                .overlay { if style != .flou { reflet(0.9) } }
                .shadow(color: .black.opacity(0.15), radius: 3, y: 1)
        }
    }

    private var flou: CGFloat {
        switch style {
        case .flou: return 12
        case .liquidGlass: return 5
        case .liquidGlassClair: return 0.8
        }
    }

    private var voile: Double {
        switch style {
        case .flou: return 0.72
        case .liquidGlass: return 0.35
        case .liquidGlassClair: return 0.06
        }
    }

    private var fondEcran: some View {
        ZStack {
            LinearGradient(colors: [.indigo, .purple, .orange], startPoint: .topLeading, endPoint: .bottomTrailing)
            Circle().fill(.yellow.opacity(0.85)).frame(width: 34).offset(x: 34, y: -16)
            Circle().fill(.cyan.opacity(0.8)).frame(width: 42).offset(x: -38, y: 20)
        }
    }

    /// Bord lumineux du verre.
    private func reflet(_ force: Double) -> some View {
        forme.strokeBorder(LinearGradient(colors: [.white.opacity(force), .white.opacity(0.15), .white.opacity(force * 0.6)],
                                          startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
    }
}

/// Pastilles de couleur.
struct ChoixCouleur: View {
    @Binding var couleur: CouleurPanneau

    var body: some View {
        HStack(spacing: 9) {
            ForEach(CouleurPanneau.allCases) { c in
                Button { couleur = c } label: {
                    ZStack {
                        Circle().fill(c.couleur.gradient).frame(width: 22, height: 22)
                        // La couleur du Mac peut ressembler à une autre : on la reconnaît à son symbole.
                        if c == couleur {
                            Image(systemName: "checkmark").font(.system(size: 10, weight: .bold)).foregroundStyle(.white)
                        } else if c == .systeme {
                            Image(systemName: "apple.logo").font(.system(size: 10)).foregroundStyle(.white)
                        }
                    }
                    .padding(3)
                    .overlay { Circle().strokeBorder(c == couleur ? c.couleur : .clear, lineWidth: 2) }
                    .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .help(c.nom)
                .accessibilityLabel(c.nom)
                .accessibilityAddTraits(c == couleur ? .isSelected : [])
            }
        }
    }
}

/// Mini-écran : on clique à l'endroit où le panneau doit apparaître.
struct ChoixPosition: View {
    @Binding var position: PositionPanneau
    let teinte: Color

    static let lignes: [[PositionPanneau?]] = [
        [.hautGauche, .haut, .hautDroite],
        [nil, .centre, nil],
        [.basGauche, .bas, .basDroite],
    ]

    var body: some View {
        VStack(spacing: 5) {
            ForEach(0..<3, id: \.self) { l in
                HStack(spacing: 5) {
                    ForEach(0..<3, id: \.self) { c in
                        if let choix = Self.lignes[l][c] { emplacement(choix) } else { Color.clear }
                    }
                }
            }
        }
        .padding(7)
        .frame(width: 168, height: 104)
        .background(LinearGradient(colors: [.indigo.opacity(0.55), .purple.opacity(0.4)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(.primary.opacity(0.25), lineWidth: 2) }
    }

    private func emplacement(_ choix: PositionPanneau) -> some View {
        Button { position = choix } label: {
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .fill(choix == position ? AnyShapeStyle(teinte) : AnyShapeStyle(.white.opacity(0.22)))
                .overlay {
                    if choix == position {
                        RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(.white.opacity(0.85), lineWidth: 1.5)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(choix.nom)
        .accessibilityLabel(choix.nom)
        .accessibilityAddTraits(choix == position ? .isSelected : [])
    }
}

/// Curseur avec son titre, sa valeur et un symbole à chaque bout.
struct LigneCurseur: View {
    let titre: String
    @Binding var valeur: Double
    let bornes: ClosedRange<Double>
    let pas: Double
    let symboles: (String, String)
    let texte: (Double) -> String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(titre)
                Spacer()
                Text(texte(valeur)).monospacedDigit().foregroundStyle(.secondary)
            }
            HStack(spacing: 8) {
                Image(systemName: symboles.0).foregroundStyle(.secondary).frame(width: 18)
                // Arrondi au pas, sans afficher de graduations.
                Slider(value: Binding(get: { valeur }, set: { valeur = ($0 / pas).rounded() * pas }), in: bornes)
                    .labelsHidden()
                    .accessibilityLabel(titre)
                    .accessibilityValue(texte(valeur))
                Image(systemName: symboles.1).foregroundStyle(.secondary).frame(width: 18)
            }
        }
        .padding(.vertical, 2)
    }
}
