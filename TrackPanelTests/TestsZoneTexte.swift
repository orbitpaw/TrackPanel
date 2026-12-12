import AppKit
import XCTest
@testable import TrackPanel

/// Le panneau ne doit pas cacher l'endroit où l'on écrit.
final class TestsZoneTexte: XCTestCase {
    private let ecran = CGRect(x: 0, y: 60, width: 1470, height: 860)
    private let taille = CGSize(width: 580, height: 378)

    private func cadre(_ p: PositionPanneau) -> CGRect {
        CGRect(origin: p.origine(taille: taille, ecran: ecran), size: taille)
    }

    func testResteEnPlaceSiLeTexteEstVisible() {
        let texte = CGRect(x: 500, y: 700, width: 300, height: 20)
        XCTAssertEqual(PositionPanneau.bas.evitant(texte, taille: taille, ecran: ecran), .bas)
    }

    func testNeCacheJamaisUnChampDUneLigne() {
        for place in PositionPanneau.allCases {
            for x in stride(from: 0.0, through: 1070, by: 107) {
                for y in stride(from: 60.0, through: 890, by: 41) {
                    let texte = CGRect(x: x, y: y, width: 400, height: 24)
                    let choix = place.evitant(texte, taille: taille, ecran: ecran)
                    XCTAssertFalse(cadre(choix).intersects(texte), "\(place) \(texte) → \(choix)")
                }
            }
        }
    }

    func testTexteTropGrandGardeLaPlace() {
        XCTAssertEqual(PositionPanneau.bas.evitant(ecran, taille: taille, ecran: ecran), .bas)
    }

    func testZoneUtile() {
        let curseur = CGRect(x: 500, y: 300, width: 0, height: 18)
        let page = CGRect(x: 100, y: 100, width: 900, height: 700)
        // Champ d'une ligne : en entier, même sans curseur.
        let champ = CGRect(x: 10, y: 20, width: 200, height: 30)
        XCTAssertEqual(ZoneTexte.zoneUtile(curseur: nil, champ: champ, estChamp: true), champ)
        // Grand document : la ligne autour du curseur.
        XCTAssertEqual(ZoneTexte.zoneUtile(curseur: curseur, champ: page, estChamp: true),
                       CGRect(x: 200, y: 300, width: 400, height: 18))
        // Rien de sûr : on ne déplace rien.
        XCTAssertNil(ZoneTexte.zoneUtile(curseur: nil, champ: page, estChamp: true))
        XCTAssertNil(ZoneTexte.zoneUtile(curseur: nil, champ: champ, estChamp: false))
        XCTAssertNil(ZoneTexte.zoneUtile(curseur: .zero, champ: page, estChamp: true))
    }

    func testRetournement() {
        XCTAssertEqual(ZoneTexte.retourner(CGRect(x: 5, y: 10, width: 20, height: 30), hauteurEcran: 900),
                       CGRect(x: 5, y: 860, width: 20, height: 30))
    }

    func testLePanneauSeDeplacePuisNeBougePlus() {
        let avant = Set(NSApp.windows.map(ObjectIdentifier.init))
        let fenetre = FenetreOverlay(etat: EtatPanneau())
        let panneau = NSApp.windows.first { !avant.contains(ObjectIdentifier($0)) }!
        defer { panneau.orderOut(nil) }
        var reglages = Reglages()
        func pause() { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.4)) }
        fenetre.disposer(reglages: reglages, page: .pave); fenetre.afficher(); pause()
        let depart = panneau.frame
        let texte = CGRect(x: depart.midX - 100, y: depart.midY, width: 200, height: 20)
        fenetre.eviter(texte, reglages: reglages, page: .pave, glisser: true); pause()
        let libre = panneau.frame
        XCTAssertFalse(libre.intersects(texte))
        // Même texte, autre redessin : il ne revient pas se mettre devant.
        fenetre.disposer(reglages: reglages, page: .pave); pause()
        XCTAssertEqual(panneau.frame, libre)
        // À l'ouverture suivante, il reprend la place choisie.
        fenetre.masquer(); pause()
        fenetre.disposer(reglages: reglages, page: .pave); fenetre.afficher(); pause()
        XCTAssertEqual(panneau.frame, depart)
        // Option désactivée : il ne bouge pas.
        reglages.eviterTexte = false
        fenetre.eviter(texte, reglages: reglages, page: .pave, glisser: true); pause()
        XCTAssertEqual(panneau.frame, depart)
    }
}
