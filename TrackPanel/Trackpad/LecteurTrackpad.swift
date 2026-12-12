import Foundation

/// Un doigt posé sur le trackpad. x et y vont de 0 à 1, origine en bas à gauche.
struct Contact: Equatable {
    let id: Int
    let x: Double
    let y: Double
}

/// Une « photo » du trackpad à un instant donné.
struct ImageTrackpad {
    let temps: Double
    let contacts: [Contact]
}

/// Types des fonctions privées de MultitouchSupport.
private typealias RappelMT = @convention(c) (
    UnsafeMutableRawPointer?, UnsafeMutablePointer<MTContact>?, Int32, Double, Int32) -> Int32
private typealias FnListe = @convention(c) () -> Unmanaged<CFArray>?
private typealias FnRappel = @convention(c) (UnsafeMutableRawPointer, RappelMT) -> Void
private typealias FnDemarrer = @convention(c) (UnsafeMutableRawPointer, Int32) -> Int32
private typealias FnArreter = @convention(c) (UnsafeMutableRawPointer) -> Int32
private typealias FnEstIntegre = @convention(c) (UnsafeMutableRawPointer) -> Bool
private typealias FnIdentifiant = @convention(c) (UnsafeMutableRawPointer, UnsafeMutablePointer<UInt64>) -> Int32

/// Lit les doigts posés sur le trackpad intégré, quelle que soit l'app au premier plan.
final class LecteurTrackpad {

    /// Le rappel C ne peut pas transporter d'objet : on passe donc par une instance unique.
    static let partage = LecteurTrackpad()

    /// Appelé sur le fil principal, uniquement quand `transmettre` est vrai.
    var surImage: ((ImageTrackpad) -> Void)?

    /// Identifiant matériel du trackpad (utile pour le retour haptique).
    private(set) var identifiantAppareil: UInt64?

    private let bibliotheque = BibliothequePrivee(
        chemin: "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport")
    private var listeAppareils: CFArray?          // à conserver : elle garde l'appareil en vie
    private var appareil: UnsafeMutableRawPointer?

    // Ces deux valeurs sont partagées entre le fil du trackpad et le fil principal.
    private let verrou = NSLock()
    private var idsPoses: Set<Int> = []
    private var transmission = false

    private init() {}

    /// Doigts actuellement posés.
    var contactsPoses: Set<Int> {
        verrou.lock(); defer { verrou.unlock() }
        return idsPoses
    }

    /// Les images ne sont envoyées au reste de l'app que pendant l'activation du panneau.
    func transmettre(_ actif: Bool) {
        verrou.lock(); defer { verrou.unlock() }
        transmission = actif
    }

    /// Démarre la lecture. Renvoie faux si aucun trackpad intégré n'est utilisable.
    @discardableResult
    func demarrer() -> Bool {
        if appareil != nil { return true }
        guard let creerListe: FnListe = bibliotheque.fonction("MTDeviceCreateList"),
              let enregistrer: FnRappel = bibliotheque.fonction("MTRegisterContactFrameCallback"),
              let lancer: FnDemarrer = bibliotheque.fonction("MTDeviceStart"),
              let estIntegre: FnEstIntegre = bibliotheque.fonction("MTDeviceIsBuiltIn"),
              let liste = creerListe()?.takeRetainedValue()
        else { return false }

        // On ne garde que le trackpad du MacBook (pas un Magic Trackpad externe).
        for i in 0..<CFArrayGetCount(liste) {
            guard let brut = CFArrayGetValueAtIndex(liste, i) else { continue }
            let candidat = UnsafeMutableRawPointer(mutating: brut)
            guard estIntegre(candidat) else { continue }

            enregistrer(candidat, rappelTrackpad)
            guard lancer(candidat, 0) == 0 else {
                // Sans cela, le rappel resterait branché sur un appareil libéré.
                if let retirer: FnRappel = bibliotheque.fonction("MTUnregisterContactFrameCallback") {
                    retirer(candidat, rappelTrackpad)
                }
                return false
            }
            listeAppareils = liste
            appareil = candidat

            if let lireID: FnIdentifiant = bibliotheque.fonction("MTDeviceGetDeviceID") {
                var id: UInt64 = 0
                if lireID(candidat, &id) == 0 { identifiantAppareil = id }
            }
            return true
        }
        return false
    }

    func arreter() {
        guard let appareil else { return }
        if let retirer: FnRappel = bibliotheque.fonction("MTUnregisterContactFrameCallback") {
            retirer(appareil, rappelTrackpad)
        }
        if let stopper: FnArreter = bibliotheque.fonction("MTDeviceStop") {
            _ = stopper(appareil)
        }
        self.appareil = nil
        listeAppareils = nil
        verrou.lock(); idsPoses = []; verrou.unlock()
    }

    /// Reçoit chaque image brute, sur le fil du trackpad.
    fileprivate func recevoir(_ contacts: UnsafeMutablePointer<MTContact>?, nombre: Int, temps: Double) {
        var poses: [Contact] = []
        if let contacts {
            for i in 0..<nombre {
                let c = contacts[i]
                // 4 = vient de se poser, 5 = posé. Les autres états = doigt en survol ou qui se lève.
                guard c.etat == 4 || c.etat == 5 else { continue }
                poses.append(Contact(id: Int(c.identifiant),
                                     x: Double(c.normalise.position.x),
                                     y: Double(c.normalise.position.y)))
            }
        }

        verrou.lock()
        idsPoses = Set(poses.map(\.id))
        let envoyer = transmission
        verrou.unlock()

        guard envoyer else { return }
        let image = ImageTrackpad(temps: temps, contacts: poses)
        DispatchQueue.main.async { self.surImage?(image) }
    }
}

/// Fonction C appelée par macOS à chaque nouvelle image du trackpad.
private let rappelTrackpad: RappelMT = { _, contacts, nombre, temps, _ in
    LecteurTrackpad.partage.recevoir(contacts, nombre: Int(nombre), temps: temps)
    return 0
}
