import Carbon.HIToolbox
import CoreGraphics

/// La touche à maintenir pour transformer le trackpad en panneau.
enum ToucheActivation: String, CaseIterable {
    case fn, optionDroite

    var nom: String {
        switch self {
        case .fn: return "Fn (🌐)"
        case .optionDroite: return "Option droite ⌥ (appui long)"
        }
    }

    /// Nom court, pour l'aide affichée dans l'overlay.
    var nomCourt: String { self == .fn ? "Fn" : "⌥ droite" }

    var codeClavier: Int64 {
        switch self {
        case .fn: return Int64(kVK_Function)
        case .optionDroite: return Int64(kVK_RightOption)
        }
    }

    /// Temps de maintien avant l'activation. Très court pour Fn : juste assez pour que
    /// les raccourcis comme Fn + F5 ne fassent pas apparaître le panneau.
    var delai: Double {
        switch self {
        case .fn: return 0.12
        case .optionDroite: return 0.40
        }
    }

    /// La touche est-elle enfoncée, d'après les modificateurs de l'événement ?
    func estEnfoncee(_ drapeaux: CGEventFlags) -> Bool {
        switch self {
        case .fn: return drapeaux.contains(.maskSecondaryFn)
        case .optionDroite: return drapeaux.rawValue & 0x40 != 0   // bit propre à l'Option de droite
        }
    }

    /// Version générale (Option gauche ou droite), pour le contrôle de sécurité.
    var drapeauGeneral: CGEventFlags {
        self == .fn ? .maskSecondaryFn : .maskAlternate
    }
}
