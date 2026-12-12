import XCTest
@testable import TrackPanel

/// Vérifie la différence entre maintien et double appui.
final class TestsAppuis: XCTestCase {
    private var d = DetecteurAppuis()

    func testMaintien() {
        XCTAssertEqual(d.appuyer(0, verrouille: false), .attendre)
        XCTAssertEqual(d.relacher(2, verrouille: false), .fermer)
        // Un appui juste après un long maintien n'est pas un double appui.
        XCTAssertEqual(d.appuyer(2.1, verrouille: false), .attendre)
    }

    func testDoubleAppuiVerrouille() {
        _ = d.appuyer(0, verrouille: false); _ = d.relacher(0.1, verrouille: false)
        XCTAssertEqual(d.appuyer(0.25, verrouille: false), .verrouiller)
        XCTAssertEqual(d.relacher(0.35, verrouille: true), .rien)   // reste ouvert
    }

    func testFermerAvecUnOuDeuxAppuis() {
        XCTAssertEqual(d.appuyer(5, verrouille: true), .fermer)
        XCTAssertEqual(d.relacher(5.1, verrouille: false), .fermer)
        XCTAssertEqual(d.appuyer(5.2, verrouille: false), .attendre) // ne reverrouille pas
    }

    func testAppuisTropEspaces() {
        _ = d.appuyer(0, verrouille: false); _ = d.relacher(0.1, verrouille: false)
        XCTAssertEqual(d.appuyer(0.8, verrouille: false), .attendre)
    }

    func testRaccourciClavierNeComptePas() {
        _ = d.appuyer(0, verrouille: false); d.interrompre(); _ = d.relacher(0.1, verrouille: false)
        XCTAssertEqual(d.appuyer(0.2, verrouille: false), .attendre)
    }
}
