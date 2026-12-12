import SwiftUI
import XCTest
@testable import TrackPanel

/// Vérifie que le contenu remplit bien le panneau, quel que soit le style choisi.
final class TestsFenetre: XCTestCase {
    private func verifier(_ styles: [StylePanneau], affiche: Bool) {
        let avant = Set(NSApp.windows.map(ObjectIdentifier.init))
        let fenetre = FenetreOverlay(etat: EtatPanneau())
        guard let panneau = NSApp.windows.first(where: { !avant.contains(ObjectIdentifier($0)) }) else {
            return XCTFail("Panneau introuvable")
        }
        defer { panneau.orderOut(nil) }
        for (n, style) in styles.enumerated() {
            for page in [PagePanneau.pave, .calculatrice, .raccourcis] {
                var reglages = Reglages()
                reglages.style = style
                fenetre.disposer(reglages: reglages, page: page)
                if affiche { fenetre.afficher() }
                RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))
                panneau.contentView?.layoutSubtreeIfNeeded()
                let attendue = CGRect(origin: .zero, size: Mesures(echelle: reglages.echelle).taille(page: page))
                let vues = contenus(de: panneau.contentView)
                XCTAssertEqual(vues.count, 2)
                for vue in vues {
                    XCTAssertEqual(vue.convert(vue.bounds, to: nil), attendue,
                                   "\(type(of: vue)), étape \(n), style \(style), page \(page), affiché \(affiche)")
                }
            }
        }
    }

    /// Le dessin et la vue qui reçoit les clics.
    private func contenus(de vue: NSView?) -> [NSView] {
        guard let vue else { return [] }
        if vue is NSHostingView<VueOverlay> || vue is CaptureSouris { return [vue] }
        return vue.subviews.flatMap { contenus(de: $0) }
    }

    func testChaqueStyleAuDemarrage() {
        for style in StylePanneau.allCases {
            verifier([style], affiche: false)
            verifier([style], affiche: true)
        }
    }

    func testChangementsDeStyle() {
        for affiche in [false, true] {
            verifier([.flou, .liquidGlass, .flou, .liquidGlassClair, .flou, .liquidGlass], affiche: affiche)
        }
    }

    func testLesPagesTournentEnBoucle() {
        let etat = EtatPanneau()
        XCTAssertEqual(etat.reglages.pages, [.pave, .calculatrice, .raccourcis])
        etat.tourner(-1)      // du pavé, vers la droite : les raccourcis, en glissant d'un seul cran
        XCTAssertEqual(etat.page, .raccourcis); XCTAssertEqual(etat.rang, -1)
        for attendue in [PagePanneau.pave, .calculatrice, .raccourcis, .pave] {
            etat.tourner(1)
            XCTAssertEqual(etat.page, attendue)
            XCTAssertEqual(etat.page(au: etat.rang), attendue)
        }
    }

    func testPageDesactivee() {
        let etat = EtatPanneau()
        etat.tourner(1); etat.tourner(1)
        etat.reglages.pageCalculatrice = false
        etat.recaler()
        XCTAssertEqual(etat.page, .raccourcis)      // toujours disponible : on y reste
        etat.reglages.pageRaccourcis = false
        etat.recaler()
        XCTAssertEqual(etat.page, .pave)
        etat.tourner(1)
        XCTAssertEqual(etat.page, .pave); XCTAssertEqual(etat.rangsVisibles, [0])
    }

    /// La fenêtre arrive à la bonne taille, même si on la redispose en plein glissement.
    func testTailleApresGlissement() {
        let avant = Set(NSApp.windows.map(ObjectIdentifier.init))
        let fenetre = FenetreOverlay(etat: EtatPanneau()), reglages = Reglages()
        let panneau = NSApp.windows.first { !avant.contains(ObjectIdentifier($0)) }!
        defer { panneau.orderOut(nil) }
        let m = Mesures(echelle: reglages.echelle)
        fenetre.disposer(reglages: reglages, page: .pave); fenetre.afficher()
        fenetre.disposer(reglages: reglages, page: .calculatrice, glisser: true)
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.5))
        XCTAssertEqual(panneau.frame.size, m.taille(page: .calculatrice))
        fenetre.disposer(reglages: reglages, page: .raccourcis, glisser: true)
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))
        fenetre.disposer(reglages: reglages, page: .calculatrice)
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.5))
        XCTAssertEqual(panneau.frame.size, m.taille(page: .calculatrice))
    }

    /// Ce qu'on voit doit correspondre aux zones sous les doigts, sur chaque page.
    func testDessinAligneAvecLesZones() throws {
        let etat = EtatPanneau(), m = Mesures(echelle: 1)
        let bas = m(Mesures.marge) + m(Mesures.hauteurAide) + m(Mesures.espace)
        for _ in 0..<2 {        // pavé, puis calculatrice
            let taille = m.taille(page: etat.page)
            let vue = NSHostingView(rootView: VueOverlay(etat: etat))
            vue.sizingOptions = []
            vue.frame = CGRect(origin: .zero, size: taille)
            func image() throws -> NSBitmapImageRep {
                RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
                let image = try XCTUnwrap(vue.bitmapImageRepForCachingDisplay(in: vue.bounds))
                vue.cacheDisplay(in: vue.bounds, to: image)
                return image
            }
            etat.zonesActives = []
            let eteinte = try image()
            etat.zonesActives = [.touche(.cinq)]
            let allumee = try image()
            // Lignes modifiées quand le 5 s'allume, au quart gauche de la touche.
            let echelle = CGFloat(allumee.pixelsHigh) / taille.height
            let x = Int((m(Mesures.marge) + m.largeur * 0.30) * echelle)
            let lignes = (0..<allumee.pixelsHigh).filter { eteinte.colorAt(x: x, y: $0) != allumee.colorAt(x: x, y: $0) }
            let haut = taille.height - CGFloat(try XCTUnwrap(lignes.first)) / echelle
            let fond = taille.height - CGFloat(try XCTUnwrap(lignes.last)) / echelle
            XCTAssertEqual(haut, bas + m.hauteur * 0.6, accuracy: 6, "\(etat.page)")
            XCTAssertEqual(fond, bas + m.hauteur * 0.4, accuracy: 6, "\(etat.page)")
            etat.tourner(1)
        }
    }

    func testFenetreDesReglages() {
        let fenetre = FenetreReglages(configuration: Configuration()) { _ in }.creer()
        fenetre.contentView?.layoutSubtreeIfNeeded()
        XCTAssertEqual(fenetre.frame.size, VueReglages.taille)
        XCTAssertTrue(fenetre.styleMask.contains(.closable))
    }

    /// Chaque position du panneau doit avoir sa case sur le mini-écran.
    func testToutesLesPositionsSontProposees() {
        let cases = ChoixPosition.lignes.flatMap { $0 }.compactMap { $0 }
        XCTAssertEqual(cases.count, PositionPanneau.allCases.count)
        XCTAssertEqual(Set(cases), Set(PositionPanneau.allCases))
    }
}
