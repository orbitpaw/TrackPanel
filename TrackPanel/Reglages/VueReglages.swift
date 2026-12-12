import SwiftUI
import UniformTypeIdentifiers

/// Rubriques de la page de configuration.
enum RubriqueReglages: String, CaseIterable, Identifiable {
    case apparence, pages, controle
    var id: String { rawValue }

    var nom: String {
        switch self {
        case .apparence: return "Apparence"
        case .pages: return "Pages et raccourcis"
        case .controle: return "Contrôle"
        }
    }

    var symbole: String {
        switch self {
        case .apparence: return "paintpalette.fill"
        case .pages: return "square.grid.3x3.fill"
        case .controle: return "hand.tap.fill"
        }
    }

    var couleur: Color {
        switch self {
        case .apparence: return .purple
        case .pages: return .blue
        case .controle: return .orange
        }
    }
}

/// La page de configuration : rubriques à gauche, réglages à droite.
struct VueReglages: View {
    @ObservedObject var configuration: Configuration
    /// Montre le panneau à l'écran pendant qu'on règle son apparence.
    let apercu: (Bool) -> Void

    @State var rubrique = RubriqueReglages.apparence

    static let taille = CGSize(width: 730, height: 600)

    private var r: Binding<Reglages> { $configuration.reglages }
    private var reglages: Reglages { configuration.reglages }
    private var teinte: Color { reglages.couleur.couleur }

    var body: some View {
        HStack(spacing: 0) {
            barreLaterale
            Divider()
            VStack(alignment: .leading, spacing: 0) {
                Text(rubrique.nom)
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                    .padding(.horizontal, 22)
                    .padding(.top, 18)
                Form {
                    switch rubrique {
                    case .apparence: apparence
                    case .pages: pages
                    case .controle: controle
                    }
                }
                .formStyle(.grouped)
                .id(rubrique)       // chaque rubrique s'ouvre en haut
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(width: Self.taille.width, height: Self.taille.height)
        .background(Color(nsColor: .windowBackgroundColor))
        .ignoresSafeArea()      // sous la barre de titre, qui est transparente
        .onAppear { apercu(rubrique == .apparence) }
        .onChange(of: rubrique) { _, nouvelle in apercu(nouvelle == .apparence) }
    }

    private var barreLaterale: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(RubriqueReglages.allCases) { choix in
                Button { rubrique = choix } label: {
                    HStack(spacing: 9) {
                        IconeSection(symbole: choix.symbole, couleur: choix.couleur)
                        Text(choix.nom).fontWeight(choix == rubrique ? .semibold : .regular).lineLimit(1).fixedSize()
                        Spacer(minLength: 0)
                    }
                    .padding(6)
                    .background(.primary.opacity(choix == rubrique ? 0.1 : 0),
                                in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(choix == rubrique ? .isSelected : [])
            }
            Spacer()
        }
        .padding(10)
        .padding(.top, 42)      // place des boutons de la fenêtre
        .frame(width: 208)
        .background(.primary.opacity(0.04))
    }

    // MARK: Apparence

    @ViewBuilder private var apparence: some View {
        Section {
            HStack(spacing: 10) {
                ForEach(StylePanneau.disponibles) { style in
                    CarteChoix(nom: style.nomCourt, choisie: style == reglages.style) {
                        configuration.reglages.style = style
                    } image: {
                        MiniStyle(style: style, teinte: teinte)
                    }
                    .help(style.nom)
                    .frame(maxWidth: 170)
                }
            }
            .frame(maxWidth: .infinity)
        } header: {
            Text("Style")
        } footer: {
            Text("Le vrai panneau s'affiche à l'écran pour voir les changements en direct.")
        }
        Section {
            LabeledContent("Couleur") { ChoixCouleur(couleur: r.couleur) }
            LabeledContent {
                ChoixPosition(position: r.position, teinte: teinte)
            } label: {
                Text("Position")
                Text(reglages.position.nom)
            }
            Toggle(isOn: r.eviterTexte) {
                Text("Ne pas cacher le texte")
                Text("Le panneau change de place s'il couvre l'endroit où tu écris.")
            }
            LigneCurseur(titre: "Taille du panneau", valeur: r.echelle, bornes: 0.7...1.5, pas: 0.05,
                         symboles: ("minus.magnifyingglass", "plus.magnifyingglass")) {
                "\(Int(($0 * 100).rounded())) %"
            }
        }
        Section {
            Button("Rétablir l'apparence d'origine", systemImage: "arrow.counterclockwise") {
                let origine = Reglages()
                configuration.reglages.style = origine.style
                configuration.reglages.couleur = origine.couleur
                configuration.reglages.position = origine.position
                configuration.reglages.eviterTexte = origine.eviterTexte
                configuration.reglages.echelle = origine.echelle
            }
        }
    }

    // MARK: Pages et raccourcis

    @ViewBuilder private var pages: some View {
        Section {
            HStack(alignment: .top, spacing: 10) {
                cartePage(.pave, active: nil, detail: "Toujours active")
                cartePage(.calculatrice, active: r.pageCalculatrice)
                cartePage(.raccourcis, active: r.pageRaccourcis)
            }
        } footer: {
            Text("Balaie à deux doigts pour passer d'une page à l'autre. La luminosité et le volume sont sur la page Raccourcis.")
        }
        Section {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                ForEach(reglages.raccourcis.indices, id: \.self) { caseRaccourci($0) }
            }
            .disabled(!reglages.pageRaccourcis)
            .opacity(reglages.pageRaccourcis ? 1 : 0.4)
        } header: {
            Text("Raccourcis")
        } footer: {
            Text(reglages.pageRaccourcis ? "Clique sur une case pour choisir son action."
                 : "Active la page Raccourcis pour modifier les cases.")
        }
    }

    private func cartePage(_ page: PagePanneau, active: Binding<Bool>?, detail: String = "") -> some View {
        VStack(spacing: 7) {
            MiniPage(page: page, teinte: teinte)
                .frame(width: 104, height: 68)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .opacity(active?.wrappedValue == false ? 0.4 : 1)
            Text(page.nom).font(.callout.weight(.medium))
            if let active {
                Toggle(page.nom, isOn: active).labelsHidden().toggleStyle(.switch).controlSize(.small)
            } else {
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func caseRaccourci(_ i: Int) -> some View {
        let raccourci = reglages.raccourcis[i]
        let vide = raccourci == .aucun
        return Menu {
            Button("Choisir une app…", systemImage: "app.badge") { choisirApp(i) }
            Divider()
            ForEach([Raccourci.captureEcran, .verrouiller, .missionControl], id: \.nom) { action in
                Button(action.nom, systemImage: action.symbole) { configuration.reglages.raccourcis[i] = action }
            }
            if !vide {
                Divider()
                Button("Vider la case", systemImage: "trash") { configuration.reglages.raccourcis[i] = .aucun }
            }
        } label: {
            VStack(spacing: 5) {
                IconeRaccourci(raccourci: raccourci, taille: 30)
                Text(vide ? "Ajouter" : raccourci.nom).font(.caption).lineLimit(1)
            }
            .foregroundStyle(vide ? .secondary : .primary)
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity, minHeight: 70)
            .background(.primary.opacity(vide ? 0 : 0.07), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay {
                if vide {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(.primary.opacity(0.2), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
    }

    private func choisirApp(_ i: Int) {
        let choix = NSOpenPanel()
        choix.allowedContentTypes = [.application]
        choix.directoryURL = URL(fileURLWithPath: "/Applications")
        choix.prompt = "Choisir"
        if choix.runModal() == .OK, let url = choix.url {
            configuration.reglages.raccourcis[i] = .application(chemin: url.path)
        }
    }

    // MARK: Contrôle

    @ViewBuilder private var controle: some View {
        Section {
            HStack(spacing: 10) {
                ForEach(Pilotage.allCases) { choix in
                    CarteChoix(nom: choix.nom, choisie: choix == reglages.pilotage) {
                        configuration.reglages.pilotage = choix
                    } image: {
                        Image(systemName: choix == .trackpad ? "hand.point.up.left.fill" : "computermouse.fill")
                            .font(.system(size: 32))
                            .foregroundStyle(choix == reglages.pilotage ? AnyShapeStyle(Color.accentColor.gradient)
                                             : AnyShapeStyle(.secondary))
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(.primary.opacity(0.06))
                    }
                }
            }
        } header: {
            Text("Utiliser le panneau")
        } footer: {
            Text(reglages.pilotage == .trackpad
                 ? "Le trackpad devient le panneau, et le pointeur est figé."
                 : "Le trackpad reste normal. Clique sur les touches et fais glisser les jauges avec le pointeur.")
        }
        Section {
            LigneCurseur(titre: "Vitesse d'effacement", valeur: r.effacementsParSeconde, bornes: 4...25, pas: 1,
                         symboles: ("tortoise.fill", "hare.fill")) { "\(Int($0)) par seconde" }
            LigneCurseur(titre: "Durée maximale d'un tap", valeur: r.dureeTap, bornes: 0.2...0.8, pas: 0.05,
                         symboles: ("timer", "clock")) {
                String(format: "%.2f s", locale: Locale(identifier: "fr_FR"), $0)
            }
        } header: {
            Text("Touches")
        } footer: {
            Text("Si des taps ne sont pas reconnus, augmente la durée. ⌫ commence à effacer en continu après cette durée.")
        }
        if reglages.frontieres != nil {
            Section {
                LabeledContent {
                    Button("Revenir aux touches standard") { configuration.reglages.frontieres = nil }
                } label: {
                    Text("Visée ajustée")
                    Text("Les touches suivent ta façon de viser.")
                }
            }
        }
        Section {
            Toggle("Vibrations du trackpad", isOn: r.vibrations)
            Picker("Fermer le panneau verrouillé", selection: r.fermetureAuto) {
                Text("Après 15 secondes").tag(15.0)
                Text("Après 30 secondes").tag(30.0)
                Text("Après 1 minute").tag(60.0)
                Text("Après 5 minutes").tag(300.0)
                Text("Jamais").tag(0.0)
            }
        } footer: {
            Text("Le temps est compté depuis la dernière utilisation du trackpad ou du clavier.")
        }
    }
}
