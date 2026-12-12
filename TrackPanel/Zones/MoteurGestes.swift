import Foundation

/// Résistance de la luminosité sous 5 %, pour ne pas éteindre l'écran par accident.
enum Resistance: Equatable {
    case aucune
    /// Le doigt tire vers le bas : progression de 0 à 1 avant que ça cède.
    case enCours(Double)
    /// L'utilisateur a forcé : la luminosité peut descendre jusqu'à 0 %.
    case forcee
}

/// Transforme les positions des doigts en actions : « curseur à 42 % » ou « touche 7 validée ».
/// Cette classe ne dépend ni du matériel ni de l'écran, elle est donc facile à tester.
final class MoteurGestes {

    // MARK: Réglages

    /// Durée maximale d'un tap, en secondes (modifiable dans les réglages).
    var dureeMaxTap = 0.40
    /// Temps entre deux effacements quand ⌫ reste appuyée (modifiable dans les réglages).
    var intervalleRepetition = 1.0 / 12

    /// Mode souris : un clic lent compte quand même (seule ⌫ garde la limite, pour se répéter).
    var tapSansLimite = false

    /// Distance maximale d'un tap, en fraction de la largeur du trackpad (environ 5 mm).
    static let distanceMaxTap = 0.04
    /// Force du lissage, en secondes : plus grand = plus doux, mais moins réactif.
    static let lissage = 0.045
    /// Deux doigts posés à moins de ce temps l'un de l'autre = un geste, pas deux touches.
    static let delaiDeuxDoigts = 0.05
    /// Attente avant d'allumer une touche et de vibrer, pour être sûr que ce n'est pas un balayage.
    static let delaiAllumage = 0.07
    /// Attente plus longue si un autre doigt est déjà sur le pavé.
    static let delaiAllumageDeuxDoigts = 0.12
    /// Deux doigts qui partent ensemble sur cette distance = un geste aussi.
    static let debutBalayage = 0.02
    /// Un balayage horizontal à deux doigts de cette longueur (environ 1,8 cm) change de page...
    static let distanceBalayage = 0.15
    /// ...s'il est fait en moins de ce temps.
    static let dureeMaxBalayage = 0.8
    /// La luminosité se bloque à cette valeur...
    static let plancherLuminosite = 0.05
    /// ...sauf si on tire vers le bas pendant ce temps, en secondes.
    static let dureeForcage = 1.5

    /// Un curseur démarre après un petit mouvement, ou si le doigt reste posé un instant.
    /// Le volume attend un peu plus, car un tap bref sur sa colonne coupe le son.
    static func demarrage(_ type: TypeCurseur) -> (mouvement: Double, delai: Double) {
        type == .volume ? (0.025, 0.25) : (0.015, 0.08)
    }

    // MARK: Sorties

    var surValeurCurseur: ((TypeCurseur, Double) -> Void)?
    /// Tap bref sur la colonne d'un curseur.
    var surTapCurseur: ((TypeCurseur) -> Void)?
    /// Tap validé sur une touche ou un raccourci.
    var surTap: ((Zone) -> Void)?
    /// Un doigt seul est posé sur une touche ou un raccourci. Appelé une seule fois par touche,
    /// toujours avant `surTap`, même si le doigt repart très vite : c'est le signal pour vibrer.
    var surPose: ((Zone) -> Void)?
    /// La touche ⌫ reste appuyée : un appel par effacement.
    var surRepetition: ((TouchePave) -> Void)?
    /// Balayage horizontal à deux doigts sur le pavé : +1 = page suivante, -1 = page précédente.
    var surBalayage: ((Int) -> Void)?
    /// Donne la valeur actuelle d'un curseur, pour partir d'elle sans à-coup.
    var valeurActuelle: ((TypeCurseur) -> Double?)?

    var surResistance: ((Resistance) -> Void)?
    private(set) var resistance = Resistance.aucune {
        didSet { if resistance != oldValue { surResistance?(resistance) } }
    }

    /// Zones sous les doigts (pour la surbrillance).
    private(set) var zonesActives: Set<Zone> = []

    // MARK: Suivi interne

    private struct Suivi {
        let zone: Zone
        let x0, y0, t0: Double
        var dx = 0.0, dy = 0.0             // déplacement depuis le début
        let dejaPose: Bool                 // le doigt était là avant l'activation
        var dernierTemps: Double
        var tapPossible: Bool
        var geste = false                  // fait partie d'un geste à deux doigts : n'appuie sur rien
        var poseConfirmee = false          // un seul doigt : on peut allumer la zone
        var balaye = false                 // ce doigt a déjà changé de page
        var prochaineRepetition: Double?   // non nil = ⌫ est en train de se répéter
        var debutForcage: Double?          // moment où le doigt est passé sous 5 %
        var enCours = false                // curseur réellement démarré
        var valeur = 0.0                   // valeur lissée
        var cible = 0.0                    // valeur exacte du doigt

        var estCurseur: Bool {
            if case .curseur = zone { return true }
            return false
        }
    }
    private var suivis: [Int: Suivi] = [:]
    private var idsDejaPoses: Set<Int> = []

    func demarrer(contactsDejaPoses: Set<Int>) {
        suivis = [:]
        zonesActives = []
        idsDejaPoses = contactsDejaPoses
    }

    /// Touche d'activation relâchée : on termine les curseurs et on oublie les taps en cours.
    func arreter() {
        for suivi in suivis.values { terminerCurseur(suivi) }
        suivis = [:]
        zonesActives = []
    }

    func traiter(_ image: ImageTrackpad) {
        let presents = Set(image.contacts.map(\.id))

        // 1. Doigts qui viennent de se lever.
        // Dans l'ordre où ils s'étaient posés, pour écrire les chiffres dans le bon ordre.
        let leves = suivis.filter { !presents.contains($0.key) }.sorted { $0.value.t0 < $1.value.t0 }
        for (id, suivi) in leves {
            suivis[id] = nil
            terminerCurseur(suivi)
            lever(suivi, temps: image.temps)
        }
        idsDejaPoses.formIntersection(presents)

        // 2. Doigts posés.
        for contact in image.contacts {
            if suivis[contact.id] != nil {
                mettreAJour(contact, temps: image.temps)
            } else {
                commencer(contact, temps: image.temps)
            }
        }

        detecterBalayage(temps: image.temps)

        zonesActives = Set(suivis.values.compactMap { suivi in
            guard suivi.poseConfirmee, !suivi.geste else { return nil }
            return suivi.estCurseur || suivi.tapPossible || suivi.prochaineRepetition != nil ? suivi.zone : nil
        })
    }

    private func commencer(_ contact: Contact, temps: Double) {
        let zone = Disposition.zone(x: contact.x, y: contact.y)
        // Un seul doigt à la fois par curseur.
        if case .curseur = zone, suivis.values.contains(where: { $0.zone == zone }) { return }
        let dejaPose = idsDejaPoses.contains(contact.id)
        let suivi = Suivi(zone: zone, x0: contact.x, y0: contact.y, t0: temps,
                          dejaPose: dejaPose, dernierTemps: temps, tapPossible: !dejaPose)
        suivis[contact.id] = suivi
        guard !dejaPose else { return }

        // Un autre doigt vient-il de se poser presque en même temps ? Alors c'est un geste.
        // Exception : un doigt sur chaque curseur, pour régler les deux à la fois.
        let ensemble = suivis.filter {
            !$0.value.dejaPose && !$0.value.enCours && temps - $0.value.t0 <= Self.delaiDeuxDoigts
        }
        if ensemble.count >= 2, ensemble.values.contains(where: { !$0.estCurseur }) {
            marquerGeste(ensemble.keys)
        }
    }

    /// Ces doigts font un geste : ils n'appuient plus sur rien jusqu'à ce qu'ils se lèvent.
    private func marquerGeste(_ ids: some Sequence<Int>) {
        for id in ids {
            suivis[id]?.geste = true
            suivis[id]?.tapPossible = false
        }
    }

    private func lever(_ suivi: Suivi, temps: Double) {
        guard suivi.tapPossible else { return }
        let duree = temps - suivi.t0
        if case .curseur(let type) = suivi.zone {
            if !suivi.enCours, duree <= Self.demarrage(type).delai { surTapCurseur?(type) }
        } else if duree <= dureeMaxTap || (tapSansLimite && suivi.zone != .touche(.effacer)) {
            validerPrecedents(avant: suivi.t0, temps: temps)
            valider(suivi)
        }
    }

    private func valider(_ suivi: Suivi) {
        if !suivi.poseConfirmee { surPose?(suivi.zone) }
        surTap?(suivi.zone)
    }

    /// Frappe très rapide : le 2e doigt peut se lever avant le 1er. On valide alors d'abord
    /// la touche posée en premier, sinon « 12 » s'écrirait « 21 ».
    private func validerPrecedents(avant t0: Double, temps: Double) {
        let attente = suivis.filter { _, s in
            !s.estCurseur && s.tapPossible && s.t0 < t0 && temps - s.t0 <= dureeMaxTap
        }.sorted { $0.value.t0 < $1.value.t0 }
        for (id, suivi) in attente {
            suivis[id]?.tapPossible = false
            suivis[id]?.poseConfirmee = true
            valider(suivi)
        }
    }

    private func mettreAJour(_ contact: Contact, temps: Double) {
        guard var suivi = suivis[contact.id] else { return }
        let dx = contact.x - suivi.x0
        // y est ramené à la même échelle que x, car le trackpad est plus large que haut.
        let dy = (contact.y - suivi.y0) / Disposition.proportions
        suivi.dx = dx
        suivi.dy = dy
        if (dx * dx + dy * dy).squareRoot() > Self.distanceMaxTap { suivi.tapPossible = false }

        let accompagne = suivis.contains { $0.key != contact.id && !$0.value.estCurseur }
        let delai = accompagne ? Self.delaiAllumageDeuxDoigts : Self.delaiAllumage
        if !suivi.geste, !suivi.poseConfirmee, temps - suivi.t0 > delai {
            suivi.poseConfirmee = true
            if !suivi.estCurseur, suivi.tapPossible { surPose?(suivi.zone) }
        }

        if suivi.geste {
            // Rien à faire ici : voir `detecterBalayage`.
        } else if case .curseur(let type) = suivi.zone {
            suivreCurseur(type, &suivi, contact, temps)
        } else {
            suivreTouche(&suivi, contact, temps)
        }
        suivi.dernierTemps = temps
        suivis[contact.id] = suivi
    }

    // MARK: Touches et raccourcis

    private func suivreTouche(_ suivi: inout Suivi, _ contact: Contact, _ temps: Double) {
        let duree = temps - suivi.t0

        if let prochaine = suivi.prochaineRepetition {
            // Répétition en cours : elle s'arrête si le doigt quitte la touche.
            if Disposition.zone(x: contact.x, y: contact.y) != suivi.zone {
                suivi.prochaineRepetition = nil
            } else if temps >= prochaine {
                surRepetition?(.effacer)
                suivi.prochaineRepetition = temps + intervalleRepetition
            }
            return
        }

        // Le doigt reste posé : seule ⌫ se répète.
        let effacer = suivi.zone == .touche(.effacer)
        if suivi.tapPossible, duree > dureeMaxTap, effacer || !tapSansLimite {
            suivi.tapPossible = false   // lever le doigt n'effacera pas une fois de plus
            if effacer {
                surRepetition?(.effacer)
                suivi.prochaineRepetition = temps + intervalleRepetition
            }
        }
    }

    /// Deux doigts qui glissent ensemble, franchement à l'horizontale : on change de page.
    private func detecterBalayage(temps: Double) {
        // Un doigt posé sur un curseur compte aussi, tant que ce curseur n'a pas démarré.
        let doigts = suivis.filter { $0.value.geste || !$0.value.enCours }

        // Doigts posés l'un après l'autre, mais qui partent dans le même sens : c'est aussi un geste.
        if doigts.count == 2, doigts.values.allSatisfy({
            !$0.dejaPose && $0.prochaineRepetition == nil
                && abs($0.dx) >= Self.debutBalayage && abs($0.dx) > 2 * abs($0.dy)
        }) {
            let sens = doigts.values.map(\.dx)
            if sens[0] * sens[1] > 0 { marquerGeste(doigts.keys) }
        }

        guard doigts.count == 2, doigts.values.allSatisfy({ doigt in
            !doigt.balaye && !doigt.dejaPose && doigt.prochaineRepetition == nil
                && temps - doigt.t0 <= Self.dureeMaxBalayage
                && abs(doigt.dx) >= Self.distanceBalayage / 2 && abs(doigt.dx) > 2 * abs(doigt.dy)
        }) else { return }

        let dx = doigts.values.map(\.dx)
        // Même sens pour les deux doigts, et assez loin en moyenne.
        guard dx[0] * dx[1] > 0, abs(dx[0] + dx[1]) / 2 >= Self.distanceBalayage else { return }
        for id in doigts.keys { suivis[id]?.balaye = true }   // une seule page par geste
        surBalayage?(dx[0] < 0 ? 1 : -1)
    }

    // MARK: Curseurs

    private func suivreCurseur(_ type: TypeCurseur, _ suivi: inout Suivi, _ contact: Contact, _ temps: Double) {
        suivi.cible = Disposition.valeurCurseur(y: contact.y)
        if type == .luminosite { appliquerPlancher(&suivi, temps: temps) }

        if !suivi.enCours {
            let seuil = Self.demarrage(type)
            let attenteFinie = !suivi.dejaPose && temps - suivi.t0 > seuil.delai
            // Un mouvement surtout horizontal est sans doute le début d'un balayage.
            let horizontal = abs(suivi.dx) >= Self.debutBalayage && abs(suivi.dx) > 2 * abs(suivi.dy)
            if !horizontal, abs(contact.y - suivi.y0) >= seuil.mouvement || attenteFinie {
                suivi.enCours = true
                suivi.valeur = valeurActuelle?(type) ?? suivi.cible
            }
        }
        guard suivi.enCours else { return }

        // Lissage exponentiel : on se rapproche de la cible à chaque image.
        let dt = min(max(temps - suivi.dernierTemps, 0), 0.1)
        let precedente = suivi.valeur
        suivi.valeur += (suivi.cible - suivi.valeur) * (1 - exp(-dt / Self.lissage))
        if abs(suivi.cible - suivi.valeur) < 0.002 { suivi.valeur = suivi.cible }
        if suivi.valeur != precedente { surValeurCurseur?(type, suivi.valeur) }
    }

    /// Retient la luminosité à 5 % tant que l'utilisateur n'a pas forcé assez longtemps.
    private func appliquerPlancher(_ suivi: inout Suivi, temps: Double) {
        guard suivi.cible < Self.plancherLuminosite else {
            // Le doigt est remonté : la protection est de nouveau active.
            suivi.debutForcage = nil
            resistance = .aucune
            return
        }
        if suivi.enCours, resistance != .forcee {
            let debut = suivi.debutForcage ?? temps
            suivi.debutForcage = debut
            let progression = (temps - debut) / Self.dureeForcage
            resistance = progression >= 1 ? .forcee : .enCours(max(progression, 0))
        }
        if resistance != .forcee { suivi.cible = Self.plancherLuminosite }
    }

    private func terminerCurseur(_ suivi: Suivi) {
        guard case .curseur(let type) = suivi.zone, suivi.enCours else { return }
        // Le lissage a un léger retard : on termine exactement là où était le doigt.
        if suivi.valeur != suivi.cible { surValeurCurseur?(type, suivi.cible) }
        if type == .luminosite { resistance = .aucune }
    }
}
