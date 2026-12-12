import Carbon.HIToolbox
import CoreGraphics

/// Tape les caractères du pavé dans l'app active, comme un vrai clavier.
final class EnvoiTouches {
    /// Marque glissée dans nos événements, pour les reconnaître et ne pas les traiter nous-mêmes.
    static let signature: Int64 = 0x54524B50   // « TRKP »

    private let source: CGEventSource?

    init() {
        source = CGEventSource(stateID: .privateState)
        source?.userData = Self.signature
    }

    func taper(_ touche: TouchePave) {
        let code = CGKeyCode(Self.codeClavier(touche))
        for enfoncee in [true, false] {
            guard let evenement = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: enfoncee)
            else { continue }

            switch touche {
            case .effacer, .entree:
                evenement.flags = []
            default:
                // On remplace tous les modificateurs : Fn ou Option, encore enfoncée, ne doit pas
                // changer le caractère.
                evenement.flags = .maskNumericPad
                // On impose le caractère : le résultat ne dépend pas de la langue du clavier.
                let texte = Array((touche == .virgule ? SeparateurDecimal.actuel : touche.rawValue).utf16)
                evenement.keyboardSetUnicodeString(stringLength: texte.count, unicodeString: texte)
            }
            evenement.post(tap: .cgSessionEventTap)
        }
    }

    /// Écrit un nombre, par exemple le résultat de la calculatrice.
    func ecrire(_ nombre: String) {
        for caractere in nombre {
            if let touche = TouchePave(rawValue: String(caractere)) { taper(touche) }
        }
    }

    private static func codeClavier(_ touche: TouchePave) -> Int {
        switch touche {
        case .zero: return kVK_ANSI_Keypad0
        case .un: return kVK_ANSI_Keypad1
        case .deux: return kVK_ANSI_Keypad2
        case .trois: return kVK_ANSI_Keypad3
        case .quatre: return kVK_ANSI_Keypad4
        case .cinq: return kVK_ANSI_Keypad5
        case .six: return kVK_ANSI_Keypad6
        case .sept: return kVK_ANSI_Keypad7
        case .huit: return kVK_ANSI_Keypad8
        case .neuf: return kVK_ANSI_Keypad9
        case .virgule: return kVK_ANSI_KeypadDecimal
        case .plus: return kVK_ANSI_KeypadPlus
        case .moins: return kVK_ANSI_KeypadMinus
        case .multiplie: return kVK_ANSI_KeypadMultiply
        case .divise: return kVK_ANSI_KeypadDivide
        case .effacer: return kVK_Delete
        case .entree: return kVK_Return
        }
    }
}
