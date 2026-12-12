import SwiftUI
import UniformTypeIdentifiers

/// La page de configuration.
struct VueReglages: View {
    @ObservedObject var configuration: Configuration
    /// Montre le panneau à l'écran pendant qu'on règle son apparence.
    let apercu: (Bool) -> Void

    @State var onglet = 0

    var body: some View {
        TabView(selection: $onglet) {
            apparence.tabItem { Label("Apparence", systemImage: "paintpalette") }.tag(0)
            raccourcis.tabItem { Label("Pages et raccourcis", systemImage: "square.grid.3x3") }.tag(1)
            gestes.tabItem { Label("Contrôle", systemImage: "hand.tap") }.tag(2)
        }
        .padding(12)
        .frame(width: 520, height: 540)
        .onAppear { apercu(onglet == 0) }
        .onChange(of: onglet) { _, nouveau in apercu(nouveau == 0) }
    }

    private var r: Binding<Reglages> { $configuration.reglages }

    // MARK: Apparence

    private var apparence: some View {
        Form {
            Section {
                Picker("Style", selection: r.style) {
                    ForEach(StylePanneau.disponibles) { Text($0.nom).tag($0) }
                }
                Picker("Couleur", selection: r.couleur) {
                    ForEach(CouleurPanneau.allCases) { Text($0.nom).tag($0) }
                }
                Picker("Position", selection: r.position) {
                    ForEach(PositionPanneau.allCases) { Text($0.nom).tag($0) }
                }
                curseur("Taille du panneau", r.echelle, 0.7...1.5, pas: 0.05) { "\(Int(($0 * 100).rounded())) %" }
            } footer: {
                Text("Le panneau s'affiche à l'écran pour voir les changements en direct.")
            }
            Button("Rétablir l'apparence d'origine") {
                let origine = Reglages()
                configuration.reglages.style = origine.style
                configuration.reglages.couleur = origine.couleur
                configuration.reglages.position = origine.position
                configuration.reglages.echelle = origine.echelle
            }
        }
        .formStyle(.grouped)
    }

    // MARK: Pages et raccourcis

    private var raccourcis: some View {
        Form {
            Section {
                Toggle("Page Calculatrice", isOn: r.pageCalculatrice)
                Toggle("Page Raccourcis, avec luminosité et volume", isOn: r.pageRaccourcis)
            } footer: {
                Text("Pour changer de page, balaie le pavé vers la gauche ou la droite avec deux doigts.")
            }
            Section("Clique sur une case pour choisir son action") {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                    ForEach(configuration.reglages.raccourcis.indices, id: \.self) { i in
                        caseRaccourci(i)
                    }
                }
                .disabled(!configuration.reglages.pageRaccourcis)
            }
        }
        .formStyle(.grouped)
    }

    private func caseRaccourci(_ i: Int) -> some View {
        let raccourci = configuration.reglages.raccourcis[i]
        return Menu {
            Button("Choisir une app…") { choisirApp(i) }
            Divider()
            ForEach([Raccourci.captureEcran, .verrouiller, .missionControl], id: \.nom) { action in
                Button { configuration.reglages.raccourcis[i] = action } label: {
                    Label(action.nom, systemImage: action.symbole)
                }
            }
            Divider()
            Button("Vider la case") { configuration.reglages.raccourcis[i] = .aucun }
        } label: {
            VStack(spacing: 4) {
                IconeRaccourci(raccourci: raccourci, taille: 28)
                Text(raccourci.nom).font(.caption).lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: 62)
            .background(.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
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

    private var gestes: some View {
        Form {
            Section {
                Picker("Utiliser le panneau", selection: r.pilotage) {
                    ForEach(Pilotage.allCases) { Text($0.nom).tag($0) }
                }
                .pickerStyle(.segmented)
            } footer: {
                Text(configuration.reglages.pilotage == .trackpad
                     ? "Le trackpad devient le panneau, et le pointeur est figé."
                     : "Le trackpad reste normal. Clique sur les touches et fais glisser les jauges avec le pointeur.")
            }
            Section {
                curseur("Vitesse d'effacement", r.effacementsParSeconde, 4...25, pas: 1) { "\(Int($0)) par seconde" }
                curseur("Durée maximale d'un tap", r.dureeTap, 0.2...0.8, pas: 0.05) {
                    String(format: "%.2f s", locale: Locale(identifier: "fr_FR"), $0)
                }
            } footer: {
                Text("Si des taps ne sont pas reconnus, augmente la durée. ⌫ commence à effacer en continu après cette durée.")
            }
            if configuration.reglages.frontieres != nil {
                Section {
                    Button("Revenir aux touches standard") { configuration.reglages.frontieres = nil }
                } footer: {
                    Text("Les limites des touches sont adaptées à ta façon de viser.")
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
        .formStyle(.grouped)
    }

    /// Curseur avec son titre et sa valeur.
    private func curseur(_ titre: String, _ valeur: Binding<Double>, _ bornes: ClosedRange<Double>,
                         pas: Double, texte: (Double) -> String) -> some View {
        LabeledContent(titre) {
            HStack {
                // Arrondi au pas, sans afficher de graduations.
                Slider(value: Binding(get: { valeur.wrappedValue },
                                      set: { valeur.wrappedValue = ($0 / pas).rounded() * pas }), in: bornes)
                    .frame(width: 150)
                Text(texte(valeur.wrappedValue)).monospacedDigit().frame(width: 95, alignment: .trailing)
            }
        }
    }
}
