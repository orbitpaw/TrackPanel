import XCTest
@testable import TrackPanel

/// Calcul des zones, seuils du tap, valeurs des curseurs et lissage.
final class TestsZonesEtLissage: XCTestCase {
    private var moteur: MoteurGestes!
    private var taps: [Zone] = []
    private var valeurs: [Double] = []

    override func setUp() {
        Disposition.frontieres = .standard
        Disposition.page = .pave
        taps = []; valeurs = []
        moteur = MoteurGestes()
        moteur.surTap = { self.taps.append($0) }
        moteur.surValeurCurseur = { self.valeurs.append($1) }
        moteur.demarrer(contactsDejaPoses: [])
    }

    private func image(_ t: Double, _ x: Double? = nil, _ y: Double = 0.5) {
        moteur.traiter(ImageTrackpad(temps: t, contacts: x.map { [Contact(id: 1, x: $0, y: y)] } ?? []))
    }

    // MARK: Zones

    /// Chaque point du trackpad, bords compris, doit tomber dans la zone dessinée à cet endroit.
    func testToutLeTrackpadEstCouvert() {
        for page in [PagePanneau.pave, .calculatrice] {
            Disposition.page = page
            for i in 0...200 {
                for j in 0...100 {
                    let x = Double(i) / 200, y = Double(j) / 100
                    guard case .touche(let touche) = Disposition.zone(x: x, y: y) else {
                        XCTFail("\(x) \(y)"); continue
                    }
                    let r = Disposition.cases(de: touche).insetBy(dx: -0.001, dy: -0.001)
                    XCTAssertTrue(r.contains(CGPoint(x: x * 4, y: (1 - y) * 5)), "\(x) \(y)")
                }
            }
        }
    }

    func testPositionsHorsLimites() {
        XCTAssertEqual(Disposition.zone(x: -0.1, y: -0.1), .touche(.zero))
        XCTAssertEqual(Disposition.zone(x: 1.2, y: 1.2), .touche(.effacer))
        Disposition.page = .raccourcis
        XCTAssertEqual(Disposition.zone(x: 1.2, y: -0.2), .raccourci(8))
        XCTAssertEqual(Disposition.zone(x: -0.1, y: -0.1), .curseur(.luminosite))
    }

    func testLimitesAdaptees() {
        XCTAssertEqual(Disposition.zone(x: 0.27, y: 0.5), .touche(.cinq))
        XCTAssertEqual(Disposition.zone(x: 0.6, y: 0.81), .touche(.moins))
        let decalees = Frontieres(x: [0.32, 0.55, 0.77], y: [0.82, 0.63, 0.43, 0.22])
        XCTAssertTrue(decalees.valides)
        Disposition.frontieres = decalees
        defer { Disposition.frontieres = .standard }
        XCTAssertEqual(Disposition.zone(x: 0.27, y: 0.5), .touche(.quatre))
        XCTAssertEqual(Disposition.zone(x: 0.6, y: 0.81), .touche(.neuf))
        XCTAssertEqual(Disposition.zone(x: 0, y: 0), .touche(.zero))
        XCTAssertEqual(Disposition.zone(x: 1, y: 1), .touche(.effacer))
    }

    func testLimitesAbimeesRefusees() throws {
        for json in [#"{"frontieres":{"x":[0.1],"y":[]}}"#, #"{"frontieres":{"x":[0.9,0.5,0.75],"y":[0.8,0.6,0.4,0.2]}}"#] {
            XCTAssertNil(try JSONDecoder().decode(Reglages.self, from: Data(json.utf8)).frontieres)
        }
        var r = Reglages()
        r.frontieres = .standard
        XCTAssertEqual(try JSONDecoder().decode(Reglages.self, from: JSONEncoder().encode(r)), r)
    }

    func testLesCasesRemplissentLaGrille() {
        let surface = TouchePave.allCases.map { Disposition.cases(de: $0) }.reduce(0) { $0 + $1.width * $1.height }
        XCTAssertEqual(surface, 20)
    }

    // MARK: Tap ou glissement

    private func essayerTap(dx: Double = 0, dy: Double = 0, duree: Double = 0.1) -> Bool {
        taps = []
        image(0, 0.7); image(duree / 2, 0.7 + dx, 0.5 + dy); image(duree, 0.7 + dx, 0.5 + dy); image(duree + 0.001)
        return !taps.isEmpty
    }

    func testSeuilsDuTap() {
        XCTAssertTrue(essayerTap())
        XCTAssertTrue(essayerTap(dx: 0.035)); XCTAssertFalse(essayerTap(dx: 0.045))
        // Le trackpad est plus large que haut : la même distance en mm donne un y plus grand.
        XCTAssertTrue(essayerTap(dy: 0.06)); XCTAssertFalse(essayerTap(dy: 0.07))
        XCTAssertTrue(essayerTap(duree: 0.39)); XCTAssertFalse(essayerTap(duree: 0.45))
        moteur.dureeMaxTap = 0.8
        XCTAssertTrue(essayerTap(duree: 0.7))
    }

    func testAllerRetourNEstPasUnTap() {
        image(0, 0.6); image(0.05, 0.75); image(0.1, 0.6); image(0.15)
        XCTAssertTrue(taps.isEmpty)
    }

    // MARK: Curseurs et lissage

    func testValeurSuitLaHauteur() {
        XCTAssertEqual(Disposition.valeurCurseur(y: 0.5), 0.5, accuracy: 1e-9)
        XCTAssertEqual(Disposition.valeurCurseur(y: 0.08), 0, accuracy: 1e-9)
        XCTAssertEqual(Disposition.valeurCurseur(y: 0.92), 1, accuracy: 1e-9)
        let suite = stride(from: 0.0, through: 1.0, by: 0.01).map { Disposition.valeurCurseur(y: $0) }
        XCTAssertEqual(suite, suite.sorted())
    }

    /// Saut instantané du doigt de 0 à 100 % : valeur obtenue après `duree`.
    private func reponse(pas: Double, duree: Double) -> Double {
        setUp()
        Disposition.page = .raccourcis
        moteur.valeurActuelle = { _ in 0 }
        image(0, 0.2, 0.08); image(pas, 0.2, 0.92)
        for i in 1...Int((duree / pas).rounded()) { image(pas + Double(i) * pas, 0.2, 0.92) }
        return valeurs.last ?? 0
    }

    func testLissageIndependantDeLaCadence() {
        XCTAssertEqual(reponse(pas: 0.005, duree: 0.04), 1 - exp(-0.045 / 0.045), accuracy: 0.01)
        XCTAssertEqual(reponse(pas: 0.004, duree: 0.096), reponse(pas: 0.010, duree: 0.09), accuracy: 0.001)
        XCTAssertEqual(reponse(pas: 0.008, duree: 0.6), 1)
    }

    func testLissageReduitLesTremblements() {
        Disposition.page = .raccourcis
        moteur.valeurActuelle = { _ in 0.5 }
        for i in 0...200 { image(Double(i) * 0.008, 0.2, 0.5 + (i % 2 == 0 ? 0.01 : -0.01)) }
        let fin = valeurs.suffix(100)
        let brut = 0.02 / 0.84     // amplitude du tremblement sans lissage
        XCTAssertLessThan(fin.max()! - fin.min()!, brut / 4)
    }
}
