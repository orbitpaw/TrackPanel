import XCTest
@testable import TrackPanel

final class TestsCalculatrice: XCTestCase {
    private func taper(_ texte: String, dans c: inout Calculatrice) {
        for lettre in texte { c.ajouter(TouchePave(rawValue: String(lettre))!) }
    }

    private func calcul(_ texte: String) -> String? {
        var c = Calculatrice()
        taper(texte, dans: &c)
        return c.resultat
    }

    func testCalculs() {
        XCTAssertEqual(calcul("12*3"), "36")
        XCTAssertEqual(calcul("2+3*4"), "14")
        XCTAssertEqual(calcul("10-4/2-3"), "5")
        XCTAssertEqual(calcul("0,1+0,2"), "0,3")
        XCTAssertEqual(calcul("1/3"), "0,3333333333")
        XCTAssertEqual(calcul("1000000*1000000"), "1000000000000")
        XCTAssertEqual(calcul("5*-2"), "-10")
        XCTAssertEqual(calcul("-5+2"), "-3")
        XCTAssertEqual(calcul("2-3*4"), "-10")
    }

    func testSaisiesBizarres() {
        XCTAssertEqual(calcul("12*3+"), "36")        // calcul pas fini
        XCTAssertEqual(calcul("5+*2"), "10")         // le dernier opérateur gagne
        XCTAssertEqual(calcul("1,2,5"), "1,25")      // une seule virgule
        XCTAssertEqual(calcul(",5*2"), "1")
        XCTAssertNil(calcul("5/0"))
        XCTAssertNil(calcul("*"))
        XCTAssertNil(calcul(""))
        XCTAssertEqual(calcul("12⌫3"), "13")
    }

    func testValiderPuisContinuer() {
        var c = Calculatrice()
        taper("12*3", dans: &c)
        XCTAssertEqual(c.valider(), "36")
        XCTAssertEqual(c.expression, "")
        XCTAssertNil(c.valider())
        taper("+4", dans: &c)                        // continue avec 36
        XCTAssertEqual(c.resultat, "40")
    }
}

final class TestsReglages: XCTestCase {
    func testEnregistrementEtRelecture() throws {
        var r = Reglages()
        r.style = .liquidGlass
        r.raccourcis[8] = .application(chemin: "/Applications/Safari.app")
        XCTAssertEqual(try JSONDecoder().decode(Reglages.self, from: JSONEncoder().encode(r)), r)
    }

    func testValeursExtremesSontBornees() throws {
        let json = #"{"echelle":1e300,"dureeTap":-5,"effacementsParSeconde":0,"fermetureAuto":-1}"#
        let r = try JSONDecoder().decode(Reglages.self, from: Data(json.utf8))
        XCTAssertEqual(r.echelle, 1.5)
        XCTAssertEqual(r.dureeTap, 0.2)
        XCTAssertEqual(r.effacementsParSeconde, 4)
        XCTAssertEqual(r.fermetureAuto, 0)
    }

    func testRaccourciInconnuDevientVide() throws {
        var objet = try JSONSerialization.jsonObject(with: JSONEncoder().encode(Reglages())) as! [String: Any]
        var cases = objet["raccourcis"] as! [Any]
        cases[0] = ["actionDuFutur": [String: String]()]
        objet["raccourcis"] = cases
        let r = try JSONDecoder().decode(Reglages.self, from: JSONSerialization.data(withJSONObject: objet))
        XCTAssertEqual(r.raccourcis[0], .aucun)
        XCTAssertEqual(Array(r.raccourcis.dropFirst()), Array(Raccourci.parDefaut.dropFirst()))
    }

    func testSeparateurDecimalSelonLaRegion() {
        XCTAssertEqual(SeparateurDecimal.pour(region: "fr_FR"), ",")
        XCTAssertEqual(SeparateurDecimal.pour(region: "en_US"), ".")
        XCTAssertEqual(SeparateurDecimal.pour(region: "fr_CH"), Locale(identifier: "fr_CH").decimalSeparator)
    }

    func testReglageIllisibleGardeLesAutres() throws {
        let json = #"{"couleur":"rose","style":"inconnu","echelle":1.2}"#
        let r = try JSONDecoder().decode(Reglages.self, from: Data(json.utf8))
        XCTAssertEqual(r.couleur, .rose)
        XCTAssertEqual(r.echelle, 1.2)
        XCTAssertEqual(r.style, .flou)
        XCTAssertEqual(r.raccourcis.count, 9)
    }
}
