import Carbon.HIToolbox
import XCTest
@testable import TrackPanel

/// Envoie de faux événements clavier et souris au surveillant, sans passer par macOS.
/// Le pointeur est réellement figé quelques instants pendant ces tests.
final class TestsEntrees: XCTestCase {
    private var s: SurveillantEntrees!
    private var ouvertures = 0
    private var fermetures = 0

    override func setUp() {
        s = SurveillantEntrees()
        s.boutonEnfonce = { false }
        s.saisieSecurisee = { false }
        s.drapeauxMateriels = { [] }
        ouvertures = 0; fermetures = 0
        s.surActivation = { self.ouvertures += 1 }
        s.surDesactivation = { self.fermetures += 1 }
    }

    override func tearDown() { s.arreter() }   // rend toujours la souris

    private func attendre(_ duree: Double) { RunLoop.main.run(until: Date(timeIntervalSinceNow: duree)) }

    @discardableResult
    private func modificateur(_ code: Int, _ drapeaux: CGEventFlags) -> Bool {
        let e = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(code), keyDown: true)!
        e.type = .flagsChanged
        e.flags = drapeaux
        return s.filtrer(.flagsChanged, e)
    }
    private func fn(_ enfoncee: Bool) { modificateur(kVK_Function, enfoncee ? .maskSecondaryFn : []) }

    private func touche(_ code: Int) -> Bool {
        s.filtrer(.keyDown, CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(code), keyDown: true)!)
    }
    private func souris(_ type: CGEventType, commeType: CGEventType? = nil) -> Bool {
        let position = CGEvent(source: nil)!.location   // position actuelle : le pointeur ne saute pas
        return s.filtrer(type, CGEvent(mouseEventSource: nil, mouseType: commeType ?? type, mouseCursorPosition: position, mouseButton: .left)!)
    }

    func testMaintienOuvreBloqueEtRend() {
        XCTAssertTrue(souris(.mouseMoved))
        fn(true); XCTAssertFalse(s.panneauActif)
        attendre(0.2); XCTAssertTrue(s.panneauActif)
        XCTAssertFalse(souris(.mouseMoved)); XCTAssertFalse(souris(.leftMouseDown))
        fn(false); XCTAssertFalse(s.panneauActif)
        XCTAssertFalse(souris(.leftMouseUp))     // fin du clic bloqué
        XCTAssertTrue(souris(.leftMouseDown)); XCTAssertTrue(souris(.leftMouseUp))
        XCTAssertEqual([ouvertures, fermetures], [1, 1])
    }

    func testClicTardifApresUnTapEstBloque() {
        fn(true); attendre(0.2)
        s.signalerActivite()      // un doigt vient de taper sur un raccourci
        s.fermer()
        XCTAssertFalse(souris(.leftMouseDown)); XCTAssertFalse(souris(.leftMouseUp))
        XCTAssertTrue(souris(.mouseMoved))
        attendre(0.35)
        XCTAssertTrue(souris(.leftMouseDown)); XCTAssertTrue(souris(.leftMouseUp))
    }

    func testRaccourciFnNOuvrePas() {
        fn(true); XCTAssertTrue(touche(kVK_F5)); attendre(0.2)
        XCTAssertFalse(s.panneauActif)
        fn(false); XCTAssertEqual(ouvertures, 0)
    }

    func testDoubleAppuiPuisFn() {
        fn(true); attendre(0.05); fn(false); attendre(0.05); fn(true); fn(false)
        XCTAssertTrue(s.verrouille); XCTAssertTrue(s.panneauActif)
        attendre(0.3); XCTAssertTrue(s.panneauActif)
        fn(true); fn(false); XCTAssertFalse(s.panneauActif)
        attendre(0.2); XCTAssertEqual([ouvertures, fermetures], [1, 1])
    }

    func testEchapFermeSeulementSiVerrouille() {
        XCTAssertTrue(touche(kVK_Escape))
        fn(true); attendre(0.05); fn(false); fn(true); fn(false)
        XCTAssertTrue(s.verrouille)
        XCTAssertFalse(touche(kVK_Escape)); XCTAssertFalse(s.panneauActif)
        XCTAssertTrue(souris(.mouseMoved))
    }

    func testEchapFermeAussiPendantLeMaintienEtNeSeRepetePas() {
        fn(true); attendre(0.2); XCTAssertTrue(s.panneauActif)
        XCTAssertFalse(touche(kVK_Escape)); XCTAssertFalse(s.panneauActif)
        let repetition = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_Escape), keyDown: true)!
        repetition.setIntegerValueField(.keyboardEventAutorepeat, value: 1)
        XCTAssertFalse(s.filtrer(.keyDown, repetition))
        let haut = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_Escape), keyDown: false)!
        XCTAssertFalse(s.filtrer(.keyUp, haut))
        XCTAssertTrue(touche(kVK_Escape))     // l'appui suivant est normal
    }

    func testClicNormalApresUneCoupureDeLaSurveillance() {
        fn(true); attendre(0.2)
        XCTAssertFalse(souris(.leftMouseDown))
        XCTAssertTrue(souris(.tapDisabledByTimeout, commeType: .leftMouseDown))
        XCTAssertFalse(s.panneauActif)
        XCTAssertTrue(souris(.leftMouseDown)); XCTAssertTrue(souris(.leftMouseUp))
    }

    func testFermetureDeSecoursSiLeRelachementEstPerdu() {
        fn(true); attendre(0.2); XCTAssertTrue(s.panneauActif)
        attendre(5.5); XCTAssertFalse(s.panneauActif)
    }

    func testFermetureSiLaToucheNEstPlusEnfoncee() {
        var drapeaux: CGEventFlags = .maskSecondaryFn
        s.drapeauxMateriels = { drapeaux }
        fn(true); attendre(0.7); XCTAssertTrue(s.panneauActif)
        drapeaux = []                  // relâchement jamais reçu
        attendre(0.4); XCTAssertFalse(s.panneauActif)
    }

    func testFermetureDansUnChampDeMotDePasse() {
        fn(true); fn(false); fn(true); fn(false); XCTAssertTrue(s.verrouille)
        s.saisieSecurisee = { true }
        attendre(0.4); XCTAssertFalse(s.panneauActif)
    }

    func testCapotFermePendantLeVerrouillage() {
        s.fermetureAuto = 0
        fn(true); fn(false); fn(true); fn(false); XCTAssertTrue(s.verrouille)
        s.peutOuvrir = { false }
        attendre(0.4); XCTAssertFalse(s.panneauActif)
        XCTAssertTrue(souris(.mouseMoved))
    }

    func testPasDOuverturePendantUnGlisserDeposer() {
        s.boutonEnfonce = { true }
        fn(true); attendre(0.2); XCTAssertFalse(s.panneauActif)
    }

    func testOuvertureRefusee() {
        s.peutOuvrir = { false }
        fn(true); attendre(0.2); XCTAssertFalse(s.panneauActif)
        XCTAssertTrue(souris(.mouseMoved))
    }

    func testToucheEmojiBloqueeSansGenerLeDoubleAppui() {
        fn(true); attendre(0.05); fn(false)
        XCTAssertFalse(touche(179))
        fn(true); fn(false); XCTAssertTrue(s.verrouille)
        s.fermer()
        s.touche = .optionDroite
        XCTAssertTrue(touche(179))   // avec Option droite, la touche 🌐 reste normale
    }

    func testFermetureAutomatique() {
        s.fermetureAuto = 0.6
        fn(true); fn(false); fn(true); fn(false); XCTAssertTrue(s.verrouille)
        attendre(0.4); s.signalerActivite(); attendre(0.4); XCTAssertTrue(s.panneauActif)
        attendre(0.6); XCTAssertFalse(s.panneauActif)
    }

    func testModeSourisNeBloqueRien() {
        s.bloquerSouris = false
        fn(true); attendre(0.2); XCTAssertTrue(s.panneauActif)
        for type in [CGEventType.mouseMoved, .leftMouseDown, .leftMouseDragged, .leftMouseUp] { XCTAssertTrue(souris(type)) }
        fn(false); XCTAssertFalse(s.panneauActif)
    }

    func testOptionDroite() {
        s.touche = .optionDroite
        let droite = CGEventFlags(rawValue: CGEventFlags.maskAlternate.rawValue | 0x40)
        modificateur(kVK_Option, .maskAlternate); attendre(0.5); XCTAssertFalse(s.panneauActif)   // Option gauche
        modificateur(kVK_Option, [])
        modificateur(kVK_RightOption, droite); attendre(0.2); XCTAssertFalse(s.panneauActif)
        attendre(0.3); XCTAssertTrue(s.panneauActif)
        modificateur(kVK_RightOption, []); XCTAssertFalse(s.panneauActif)
    }

    func testCinqCentsAppuisAuHasard() {
        for _ in 0..<500 {
            switch Int.random(in: 0..<6) {
            case 0, 1: fn(true)
            case 2, 3: fn(false)
            case 4: _ = touche([kVK_ANSI_A, kVK_Escape, 179].randomElement()!)
            default: attendre(Double.random(in: 0...0.02))
            }
        }
        if s.verrouille { fn(true) }
        fn(false); attendre(0.2)
        XCTAssertFalse(s.panneauActif)
        XCTAssertEqual(ouvertures, fermetures)
        XCTAssertTrue(souris(.mouseMoved))     // la souris n'est jamais restée bloquée
    }
}
