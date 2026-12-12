import AudioToolbox
import CoreAudio
import Foundation

/// Volume de la sortie audio par défaut (haut-parleurs, AirPods...), via CoreAudio.
final class CurseurVolume: Curseur {
    private let file = FileDerniereValeur(nom: "volume")

    func lire(_ resultat: @escaping (Double?) -> Void) {
        file.file.async {
            let valeur = self.lireVolume()
            DispatchQueue.main.async { resultat(valeur) }
        }
    }

    func appliquer(_ valeur: Double) {
        file.envoyer(valeur) { self.ecrireVolume($0) }
    }

    // MARK: CoreAudio

    private func sortieParDefaut() -> AudioObjectID? {
        var adresse = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        var appareil = AudioObjectID(kAudioObjectUnknown)
        var taille = UInt32(MemoryLayout<AudioObjectID>.size)
        let statut = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject), &adresse, 0, nil, &taille, &appareil)
        return statut == noErr && appareil != kAudioObjectUnknown ? appareil : nil
    }

    /// Volume principal « virtuel » : c'est celui que macOS affiche, il gère la balance gauche/droite.
    private func adresseVolume() -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain)
    }

    private func lireVolume() -> Double? {
        guard let appareil = sortieParDefaut() else { return nil }
        var adresse = adresseVolume()
        // Certaines sorties (écran HDMI par exemple) n'ont pas de volume réglable.
        var modifiable: DarwinBoolean = false
        guard AudioObjectHasProperty(appareil, &adresse),
              AudioObjectIsPropertySettable(appareil, &adresse, &modifiable) == noErr,
              modifiable.boolValue else { return nil }
        var volume: Float32 = 0
        var taille = UInt32(MemoryLayout<Float32>.size)
        guard AudioObjectGetPropertyData(appareil, &adresse, 0, nil, &taille, &volume) == noErr
        else { return nil }
        return Double(volume)
    }

    private func ecrireVolume(_ valeur: Double) {
        guard let appareil = sortieParDefaut() else { return }
        var adresse = adresseVolume()
        var volume = Float32(valeur)
        AudioObjectSetPropertyData(
            appareil, &adresse, 0, nil, UInt32(MemoryLayout<Float32>.size), &volume)
        if valeur > 0 { retirerSourdine(appareil) }
    }

    // MARK: Sourdine

    /// Volume à remettre, pour les sorties qui n'ont pas de vraie fonction « muet ».
    /// On retient aussi la sortie : le volume des enceintes ne doit jamais partir dans un casque.
    private var volumeMemorise: (appareil: AudioObjectID, volume: Double)?   // utilisé uniquement sur `file`

    /// Le son est-il coupé ? La réponse arrive sur le fil principal.
    func lireSourdine(_ resultat: @escaping (Bool) -> Void) {
        file.file.async {
            let muet = self.sortieParDefaut().map { self.lireMuet($0) ?? self.estCoupeAZero($0) } ?? false
            DispatchQueue.main.async { resultat(muet) }
        }
    }

    /// Coupe ou remet le son. Renvoie le nouvel état sur le fil principal.
    func basculerSourdine(_ resultat: @escaping (Bool) -> Void) {
        file.file.async {
            guard let appareil = self.sortieParDefaut() else { return }
            let muet: Bool
            if let actuel = self.lireMuet(appareil), self.ecrireMuet(!actuel, appareil) {
                muet = !actuel
            } else if self.estCoupeAZero(appareil), let memorise = self.volumeMemorise {
                self.volumeMemorise = nil
                self.ecrireVolume(memorise.volume)
                muet = false
            } else {
                guard let volume = self.lireVolume(), volume > 0 else { return }
                self.ecrireVolume(0)
                self.volumeMemorise = (appareil, volume)
                muet = true
            }
            DispatchQueue.main.async { resultat(muet) }
        }
    }

    /// Vrai si c'est nous qui avons mis cette sortie à zéro, et qu'elle y est toujours.
    private func estCoupeAZero(_ appareil: AudioObjectID) -> Bool {
        volumeMemorise?.appareil == appareil && lireVolume() == 0
    }

    /// Si le son était coupé, monter le curseur doit le réactiver.
    private func retirerSourdine(_ appareil: AudioObjectID) {
        volumeMemorise = nil
        if lireMuet(appareil) == true { _ = ecrireMuet(false, appareil) }
    }

    private var adresseMuet: AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain)
    }

    private func lireMuet(_ appareil: AudioObjectID) -> Bool? {
        var adresse = adresseMuet
        guard AudioObjectHasProperty(appareil, &adresse) else { return nil }
        var muet: UInt32 = 0
        var taille = UInt32(MemoryLayout<UInt32>.size)
        guard AudioObjectGetPropertyData(appareil, &adresse, 0, nil, &taille, &muet) == noErr else { return nil }
        return muet != 0
    }

    private func ecrireMuet(_ muet: Bool, _ appareil: AudioObjectID) -> Bool {
        var adresse = adresseMuet
        var valeur: UInt32 = muet ? 1 : 0
        return AudioObjectSetPropertyData(
            appareil, &adresse, 0, nil, UInt32(MemoryLayout<UInt32>.size), &valeur) == noErr
    }
}
