import AppKit

/// L'icône dans la barre de menus et son menu.
final class BarreMenus: NSObject, NSMenuDelegate {
    private let coordinateur: Coordinateur
    private let element = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

    init(coordinateur: Coordinateur) {
        self.coordinateur = coordinateur
        super.init()
        element.button?.image = NSImage(systemSymbolName: "slider.vertical.3",
                                        accessibilityDescription: "TrackPanel")
        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        element.menu = menu
        coordinateur.surStatut = { [weak self] in self?.actualiserIcone() }
        actualiserIcone()
    }

    private func actualiserIcone() {
        // Icône grisée quand l'app ne fonctionne pas.
        element.button?.appearsDisabled = coordinateur.statut != .pret
    }

    /// Le menu est reconstruit à chaque ouverture : il est donc toujours à jour.
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        let titre: String
        switch coordinateur.statut {
        case .pret: titre = "Prêt : maintenez \(Preferences.touche.nom)"
        case .desactive: titre = "Désactivé"
        case .permissionManquante: titre = "⚠️ Permission Accessibilité manquante"
        case .trackpadIntrouvable: titre = "⚠️ Trackpad introuvable"
        }
        ajouter(titre, a: menu).isEnabled = false
        if coordinateur.statut == .permissionManquante {
            ajouter("Autoriser TrackPanel…", a: menu, action: #selector(autoriser))
        }
        menu.addItem(.separator())

        ajouter(Preferences.active ? "Désactiver" : "Activer", a: menu, action: #selector(basculerActivation))

        let sousMenu = NSMenu()
        for touche in ToucheActivation.allCases {
            let ligne = ajouter(touche.nom, a: sousMenu, action: #selector(choisirTouche(_:)))
            ligne.representedObject = touche.rawValue
            ligne.state = touche == Preferences.touche ? .on : .off
        }
        ajouter("Touche d'activation", a: menu).submenu = sousMenu

        let menuPilotage = NSMenu()
        for pilotage in Pilotage.allCases {
            let ligne = ajouter(pilotage.nom, a: menuPilotage, action: #selector(choisirPilotage(_:)))
            ligne.representedObject = pilotage.rawValue
            ligne.state = pilotage == coordinateur.pilotage ? .on : .off
        }
        ajouter("Utiliser le panneau", a: menu).submenu = menuPilotage

        let menuTaille = NSMenu()
        for taille in TailleTouches.allCases {
            let ligne = ajouter(taille.nom, a: menuTaille, action: #selector(choisirTaille(_:)))
            ligne.representedObject = taille.rawValue
            ligne.state = taille == Preferences.tailleTouches ? .on : .off
        }
        ajouter("Taille des touches", a: menu).submenu = menuTaille

        ajouter(Preferences.overlayVisible ? "Masquer l'overlay" : "Afficher l'overlay",
                a: menu, action: #selector(basculerOverlay))
        ajouter("Réglages…", a: menu, action: #selector(ouvrirReglages), raccourci: ",")
        menu.addItem(.separator())
        ajouter("Lancer au démarrage du Mac", a: menu, action: #selector(basculerLancement))
            .state = LancementAutomatique.actif ? .on : .off
        ajouter("Réglages de la touche 🌐…", a: menu, action: #selector(reglagesClavier))
        menu.addItem(.separator())
        ajouter("Quitter TrackPanel", a: menu, action: #selector(quitter), raccourci: "q")
    }

    @discardableResult
    private func ajouter(_ titre: String, a menu: NSMenu, action: Selector? = nil,
                         raccourci: String = "") -> NSMenuItem {
        let ligne = NSMenuItem(title: titre, action: action, keyEquivalent: raccourci)
        ligne.target = self
        menu.addItem(ligne)
        return ligne
    }

    // MARK: Actions

    @objc private func basculerActivation() {
        Preferences.active.toggle()
        coordinateur.actualiser()
    }

    @objc private func basculerOverlay() { Preferences.overlayVisible.toggle() }

    @objc private func choisirTouche(_ ligne: NSMenuItem) {
        guard let brut = ligne.representedObject as? String,
              let touche = ToucheActivation(rawValue: brut) else { return }
        coordinateur.changerTouche(touche)
    }

    @objc private func basculerLancement() { LancementAutomatique.basculer() }

    @objc private func choisirPilotage(_ ligne: NSMenuItem) {
        guard let brut = ligne.representedObject as? String,
              let pilotage = Pilotage(rawValue: brut) else { return }
        coordinateur.pilotage = pilotage
    }

    @objc private func choisirTaille(_ ligne: NSMenuItem) {
        guard let brut = ligne.representedObject as? String,
              let taille = TailleTouches(rawValue: brut) else { return }
        coordinateur.changerTaille(taille)
    }

    @objc private func ouvrirReglages() { coordinateur.ouvrirReglages() }
    @objc private func autoriser() { PermissionAccessibilite.expliquer() }
    @objc private func reglagesClavier() { PermissionAccessibilite.ouvrirReglagesClavier() }
    @objc private func quitter() { NSApp.terminate(nil) }
}
