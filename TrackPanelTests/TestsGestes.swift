import XCTest
@testable import TrackPanel

/// Simule des doigts sur le trackpad pour vérifier les zones et les gestes.
final class TestsGestes: XCTestCase {
    private var moteur: MoteurGestes!
    private var touches: [TouchePave] = []
    private var taps: [Zone] = []
    private var pages: [Int] = []
    private var sourdine = 0
    private var poses: [Zone] = []
    private var valeurs: [(TypeCurseur, Double)] = []

    override func setUp() {
        Disposition.page = .pave
        taps = []
        pages = []
        sourdine = 0
        poses = []
        moteur = MoteurGestes()
        touches = []
        valeurs = []
        moteur.surTap = { zone in
            self.taps.append(zone)
            if case .touche(let touche) = zone { self.touches.append(touche) }
        }
        moteur.surPose = { self.poses.append($0) }
        moteur.surBalayage = { self.pages.append($0) }
        moteur.surTapCurseur = { if $0 == .volume { self.sourdine += 1 } }
        moteur.surRepetition = { touche in self.touches.append(touche) }
        moteur.surValeurCurseur = { self.valeurs.append(($0, $1)) }
        moteur.valeurActuelle = { _ in 0.5 }
        moteur.demarrer(contactsDejaPoses: [])
    }

    private func image(_ t: Double, _ contacts: (Int, Double, Double)...) {
        moteur.traiter(ImageTrackpad(temps: t, contacts: contacts.map { Contact(id: $0.0, x: $0.1, y: $0.2) }))
    }

    /// Centre d'une case du pavé (ligne 0 = en haut).
    private func centre(_ colonne: Int, _ ligne: Int) -> (Double, Double) {
        let bord = Disposition.largeurCurseurs(Disposition.page)
        return (bord + (Double(colonne) + 0.5) * (1 - bord) / 4, 1 - (Double(ligne) + 0.5) * 0.2)
    }

    func testChaqueCaseDuPave() {
        for page in [PagePanneau.pave, .calculatrice] {
            Disposition.page = page
            for l in 0..<5 {
                for c in 0..<4 {
                    let (x, y) = centre(c, l)
                    XCTAssertEqual(Disposition.zone(x: x, y: y), .touche(Disposition.grille[l][c]))
                }
            }
        }
        XCTAssertEqual(Disposition.cases(de: .zero), CGRect(x: 0, y: 4, width: 2, height: 1))
        XCTAssertEqual(Disposition.cases(de: .plus), CGRect(x: 3, y: 1, width: 1, height: 2))
        XCTAssertEqual(Disposition.cases(de: .entree), CGRect(x: 3, y: 3, width: 1, height: 2))
    }

    func testColonnesEtBords() {
        // Pas de curseurs sur le pavé : il commence tout à gauche.
        XCTAssertEqual(Disposition.zone(x: 0, y: 0), .touche(.zero))
        XCTAssertEqual(Disposition.zone(x: 0, y: 1), .touche(.divise))
        XCTAssertEqual(Disposition.zone(x: 1, y: 1), .touche(.effacer))
        XCTAssertEqual(Disposition.zone(x: 1, y: 0), .touche(.entree))
        Disposition.page = .raccourcis
        XCTAssertEqual(Disposition.zone(x: 0, y: 0), .curseur(.luminosite))
        XCTAssertEqual(Disposition.zone(x: 0.2, y: 0.5), .curseur(.volume))
        XCTAssertEqual(Disposition.zone(x: 0.29, y: 1), .curseur(.volume))
        XCTAssertEqual(Disposition.zone(x: 0.31, y: 1), .raccourci(0))
        XCTAssertEqual(Disposition.valeurCurseur(y: 0), 0)
        XCTAssertEqual(Disposition.valeurCurseur(y: 1), 1)
    }

    func testTapCourtValideUneSeuleFois() {
        let (x, y) = centre(0, 1)
        image(0, (1, x, y)); image(0.1, (1, x, y))
        XCTAssertEqual(moteur.zonesActives, [.touche(.sept)])
        image(0.15); image(0.2)
        XCTAssertEqual(touches, [.sept])
        XCTAssertTrue(moteur.zonesActives.isEmpty)
    }

    func testAppuiLongOuGlisseNeTapeRien() {
        let (x, y) = centre(1, 2)
        image(0, (1, x, y)); image(0.6, (1, x, y)); image(0.7)
        image(1, (2, x, y)); image(1.05, (2, x + 0.1, y)); image(1.1)
        XCTAssertEqual(touches, [])
    }

    func testEffacerSeRepete() {
        let (x, y) = centre(3, 0)
        // Tap court : une seule fois.
        image(0, (1, x, y)); image(0.1, (1, x, y)); image(0.15)
        XCTAssertEqual(touches, [.effacer])

        // Doigt maintenu 1,4 s : environ 12 effacements, puis plus rien une fois levé.
        touches = []
        for i in 0...140 { image(1 + Double(i) * 0.01, (2, x, y)) }
        XCTAssertEqual(moteur.zonesActives, [.touche(.effacer)])
        XCTAssertTrue(touches.allSatisfy { $0 == .effacer })
        XCTAssertTrue((11...14).contains(touches.count), "\(touches.count)")
        let total = touches.count
        image(2.45); image(2.6)
        XCTAssertEqual(touches.count, total)
    }

    func testEffacerSArreteSiLeDoigtSort() {
        let (x, y) = centre(3, 0), (x2, y2) = centre(3, 2)
        for i in 0...60 { image(Double(i) * 0.01, (1, x, y)) }
        let total = touches.count
        XCTAssertGreaterThan(total, 0)
        for i in 61...120 { image(Double(i) * 0.01, (1, x2, y2)) }
        image(1.3)
        XCTAssertEqual(touches.count, total)
    }

    func testDeuxTapsQuiSeChevauchent() {
        let (x1, y1) = centre(0, 3), (x2, y2) = centre(1, 3)
        image(0, (1, x1, y1)); image(0.08, (1, x1, y1), (2, x2, y2))
        image(0.12, (2, x2, y2)); image(0.17)
        XCTAssertEqual(touches, [.un, .deux])
    }

    func testDoigtDejaPoseNeTapeRien() {
        moteur.demarrer(contactsDejaPoses: [1])
        let (x, y) = centre(0, 1)
        image(0, (1, x, y)); image(0.1)
        XCTAssertEqual(touches, [])
    }

    func testCurseurProgressifEtPrecis() {
        Disposition.page = .raccourcis
        // Le doigt se pose au milieu, puis monte tout en haut.
        for i in 0...100 {
            image(Double(i) * 0.01, (1, 0.2, 0.5 + Double(min(i, 50)) * 0.01))
        }
        XCTAssertTrue(valeurs.allSatisfy { $0.0 == .volume })
        XCTAssertEqual(valeurs.last!.1, 1)
        // Jamais de saut brusque ni de retour en arrière.
        for (a, b) in zip(valeurs, valeurs.dropFirst()) {
            XCTAssertGreaterThanOrEqual(b.1, a.1)
            XCTAssertLessThan(b.1 - a.1, 0.05)
        }
    }

    func testCurseurGardeSaColonne() {
        Disposition.page = .raccourcis
        // Le doigt dérive dans la colonne voisine et jusque dans le pavé.
        image(0, (1, 0.05, 0.5)); image(0.05, (1, 0.2, 0.7)); image(0.1, (1, 0.6, 0.92)); image(0.15)
        XCTAssertTrue(valeurs.allSatisfy { $0.0 == .luminosite })
        XCTAssertEqual(valeurs.last!.1, 1, accuracy: 0.0001)
        XCTAssertEqual(touches, [])
    }

    /// Fait glisser un doigt de mi-hauteur jusqu'en bas, puis l'y laisse jusqu'à `fin`.
    private func descendre(x: Double, jusqua fin: Double) {
        for i in 0...Int(fin * 100) {
            let t = Double(i) * 0.01
            image(t, (1, x, max(0.5 - t * 2, 0.02)))
        }
    }

    func testLuminositeBloqueeA5Pourcent() {
        Disposition.page = .raccourcis
        descendre(x: 0.05, jusqua: 1.2)
        XCTAssertNotEqual(moteur.resistance, .aucune)
        image(1.21)   // on lève le doigt avant d'avoir forcé
        XCTAssertEqual(valeurs.last!.1, 0.05, accuracy: 0.0001)
        XCTAssertGreaterThanOrEqual(valeurs.map(\.1).min()!, 0.05 - 0.0001)
        XCTAssertEqual(moteur.resistance, .aucune)
    }

    func testForcerPermetDeDescendre() {
        Disposition.page = .raccourcis
        descendre(x: 0.05, jusqua: 2.5)
        XCTAssertEqual(moteur.resistance, .forcee)
        XCTAssertEqual(valeurs.last!.1, 0)
        // On remonte puis on redescend : la protection est revenue.
        for i in 0...50 { image(2.6 + Double(i) * 0.01, (1, 0.05, 0.5)) }
        XCTAssertEqual(moteur.resistance, .aucune)
        for i in 0...50 { image(3.2 + Double(i) * 0.01, (1, 0.05, 0.02)) }
        XCTAssertEqual(valeurs.last!.1, 0.05, accuracy: 0.0001)
    }

    func testVolumeDescendToujoursAZero() {
        Disposition.page = .raccourcis
        descendre(x: 0.2, jusqua: 0.8)
        XCTAssertEqual(valeurs.last!.1, 0)
        XCTAssertEqual(moteur.resistance, .aucune)
    }

    func testTapSurVolumeCoupeLeSon() {
        Disposition.page = .raccourcis
        image(0, (1, 0.2, 0.9)); image(0.12, (1, 0.201, 0.905)); image(0.13)
        XCTAssertEqual(sourdine, 1)
        XCTAssertTrue(valeurs.isEmpty)   // le volume ne saute pas
        // Glisser le volume ne coupe pas le son.
        image(1, (2, 0.2, 0.5)); image(1.05, (2, 0.2, 0.6)); image(1.1)
        XCTAssertEqual(sourdine, 1)
        XCTAssertFalse(valeurs.isEmpty)
    }

    /// Fait glisser des doigts ensemble à l'horizontale en 0,2 s.
    private func balayer(_ t: Double, depuis xs: [Double], de distance: Double) {
        for i in 0...20 {
            let contacts = xs.enumerated().map { n, x in
                Contact(id: Int(t) * 10 + n, x: x + distance * Double(i) / 20, y: 0.5 + Double(n) * 0.1)
            }
            moteur.traiter(ImageTrackpad(temps: t + Double(i) * 0.01, contacts: contacts))
        }
        image(t + 0.25)
    }

    func testBalayageADeuxDoigts() {
        balayer(0, depuis: [0.7, 0.9], de: -0.3)
        balayer(1, depuis: [0.4, 0.6], de: 0.3)
        XCTAssertEqual(pages, [1, -1])
        XCTAssertTrue(taps.isEmpty)
    }

    func testDeuxDoigtsNAppuientSurRien() {
        moteur.surRepetition = { touche in XCTFail("\(touche) répétée") }
        // Deux doigts posés ensemble sans bouger, dont un sur ⌫, puis levés.
        let (x, y) = centre(3, 0), (x2, y2) = centre(2, 0)
        image(0, (1, x, y)); image(0.02, (1, x, y), (2, x2, y2))
        for i in 3...80 {
            image(Double(i) * 0.01, (1, x, y), (2, x2, y2))
            XCTAssertTrue(moteur.zonesActives.isEmpty)
        }
        image(0.82, (2, x2, y2)); image(0.9)
        // Deux doigts levés très vite.
        image(2, (3, x, y), (4, x2, y2)); image(2.05, (3, x, y)); image(2.08)
        // Balayage dont un doigt part de la colonne du volume.
        Disposition.page = .raccourcis
        for i in 0...20 { image(3 + Double(i) * 0.01, (5, 0.2 + Double(i) * 0.015, 0.5), (6, 0.4 + Double(i) * 0.015, 0.5)) }
        image(3.25)
        XCTAssertTrue(taps.isEmpty); XCTAssertTrue(poses.isEmpty); XCTAssertTrue(valeurs.isEmpty)
        XCTAssertEqual(sourdine, 0)
        XCTAssertEqual(pages, [-1])
    }

    func testDoigtsPosesLUnApresLAutrePuisBalayes() {
        for i in 0...9 { image(Double(i) * 0.01, (1, 0.8, 0.5)) }
        for i in 0...20 {
            let d = Double(i) * 0.012
            image(0.1 + Double(i) * 0.01, (1, 0.8 - d, 0.5), (2, 0.95 - d, 0.5))
        }
        XCTAssertTrue(moteur.zonesActives.isEmpty)
        image(0.35)
        XCTAssertTrue(taps.isEmpty)
        XCTAssertEqual(pages, [1])
    }

    func testBalayageDecaleDepuisLaColonneDuVolume() {
        Disposition.page = .raccourcis
        for ecart in [4, 7, 12] {
            valeurs = []; pages = []; taps = []
            for i in 0...45 {
                let d = Double(i) * 0.01, t = Double(ecart) + Double(i) * 0.01
                let d2 = Double(max(i - ecart, 0)) * 0.01
                if i < ecart { image(t, (1, 0.2 + d, 0.8)) } else { image(t, (1, 0.2 + d, 0.8), (2, 0.45 + d2, 0.6)) }
            }
            image(Double(ecart) + 0.5)
            XCTAssertEqual(pages, [-1], "\(ecart)")
            XCTAssertTrue(valeurs.isEmpty, "\(ecart)"); XCTAssertTrue(taps.isEmpty, "\(ecart)")
        }
        XCTAssertEqual(sourdine, 0)
    }

    func testDeuxCurseursEnMemeTemps() {
        Disposition.page = .raccourcis
        for i in 0...30 { image(Double(i) * 0.01, (1, 0.05, 0.5 + Double(i) * 0.01), (2, 0.2, 0.5 + Double(i) * 0.01)) }
        XCTAssertEqual(Set(valeurs.map(\.0)), [.luminosite, .volume])
    }

    func testOrdreGardeSiLeSecondDoigtSeLeveEnPremier() {
        let (x1, y1) = centre(0, 3), (x2, y2) = centre(1, 3)
        image(0, (1, x1, y1)); image(0.08, (1, x1, y1), (2, x2, y2))
        image(0.13, (1, x1, y1)); image(0.16)
        XCTAssertEqual(touches, [.un, .deux])
    }

    /// Une vibration par touche, ni plus ni moins, quelle que soit la vitesse de frappe.
    func testUnSeulSignalParTouche() {
        for (n, duree) in [0.02, 0.05, 0.08, 0.15, 0.30].enumerated() {
            poses = []; touches = []
            let (x, y) = centre(n % 4, 1), t = Double(n)
            for i in 0..<Int(duree * 100) { image(t + Double(i) * 0.01, (n, x, y)) }
            image(t + duree)
            XCTAssertEqual(touches.count, 1, "\(duree)")
            XCTAssertEqual(poses.count, 1, "\(duree)")
        }
        // Deux doigts qui se chevauchent, le second levé en premier.
        poses = []
        let (x1, y1) = centre(0, 3), (x2, y2) = centre(1, 3)
        image(10, (20, x1, y1)); image(10.06, (20, x1, y1), (21, x2, y2))
        image(10.10, (20, x1, y1)); image(10.15, (20, x1, y1)); image(10.2)
        XCTAssertEqual(poses, [.touche(.un), .touche(.deux)])
    }

    func testUnSeulDoigtNeChangePasDePage() {
        balayer(0, depuis: [0.9], de: -0.4)
        XCTAssertEqual(pages, [])
        XCTAssertTrue(taps.isEmpty)
    }

    func testClicLentEnModeSouris() {
        moteur.tapSansLimite = true
        let (x, y) = centre(0, 1)
        for i in 0...90 { image(Double(i) * 0.01, (1, x, y)) }
        image(0.91)
        XCTAssertEqual(touches, [.sept])
    }

    func testPositionDuClicSurLePanneau() {
        // Panneau de 580 × 378 à 100 % : marges de 10, plus 18 pour la ligne d'aide.
        let coin = CaptureSouris.position(CGPoint(x: 10, y: 28), echelle: 1)
        XCTAssertEqual(coin.x, 0, accuracy: 0.001); XCTAssertEqual(coin.y, 0, accuracy: 0.001)
        let haut = CaptureSouris.position(CGPoint(x: 570, y: 368), echelle: 1)
        XCTAssertEqual(haut.x, 1, accuracy: 0.001); XCTAssertEqual(haut.y, 1, accuracy: 0.001)
    }

    func testPageRaccourcis() {
        Disposition.page = .raccourcis
        for i in 0..<9 {
            let x = 0.30 + (Double(i % 3) + 0.5) * 0.70 / 3, y = 1 - (Double(i / 3) + 0.5) / 3
            image(Double(i), (i, x, y)); image(Double(i) + 0.1)
        }
        XCTAssertEqual(taps, (0..<9).map { .raccourci($0) })
    }

    func testFrolementDuCurseurNeChangeRien() {
        Disposition.page = .raccourcis
        image(0, (1, 0.2, 0.9)); image(0.03, (1, 0.2, 0.9)); image(0.05)
        XCTAssertTrue(valeurs.isEmpty)
    }
}
