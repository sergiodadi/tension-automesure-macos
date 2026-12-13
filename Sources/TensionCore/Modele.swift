// Modele.swift : série, mesures, identité. Même format JSON que tension.py 1.6.0 (spécification § 4).
import Foundation

public enum Tension {
    /// Version de l'application (écrite dans le champ « version » des séries qu'elle crée).
    public static let version = "1.0.1"
    /// Dépôt public de l'application (fenêtre principale, pied des rapports PDF).
    public static let depot = URL(string: "https://github.com/sergiodadi/tension-automesure-macos")!
    /// « github.com/sergiodadi/tension-automesure-macos »
    public static var depotCourt: String { depot.host()! + depot.path() }
    public static let joursParSerie = 3
    public static let mesuresParSeance = 3
    public static let mesuresParSerie = 18
    public static let seuilSys = 135
    public static let seuilDia = 85
}

public enum Seance: String, Codable, Sendable, CaseIterable {
    case matin, soir

    /// Fenêtre horaire [début, fin[ en heures locales.
    /// Matin de 06:00 à 10:00, soir de 19:00 à 23:00 (élargis le 07/12/2026 ; l'heure de fin est exclue).
    public var fenetre: (debut: Int, fin: Int) { self == .matin ? (6, 10) : (19, 23) }

    /// Séance dont la fenêtre contient cette heure, ou nil.
    public static func de(_ t: Instant) -> Seance? {
        allCases.first { $0.fenetre.debut <= t.heure && t.heure < $0.fenetre.fin }
    }
}

/// Un des 18 créneaux d'une série.
public struct Creneau: Hashable, Sendable, CustomStringConvertible {
    public let jour: Int
    public let seance: Seance
    public let n: Int

    public init(jour: Int, seance: Seance, n: Int) { self.jour = jour; self.seance = seance; self.n = n }

    /// Les 18 créneaux dans l'ordre : jour 1 matin 1, 2, 3 ; jour 1 soir 1, 2, 3 ; jour 2 matin…
    public static let tous: [Creneau] = (1...Tension.joursParSerie).flatMap { j in
        Seance.allCases.flatMap { s in (1...Tension.mesuresParSeance).map { Creneau(jour: j, seance: s, n: $0) } }
    }

    /// « jour 2, soir, mesure 1/3 »
    public var libelle: String { "jour \(jour), \(seance.rawValue), mesure \(n)/3" }
    public var description: String { libelle }
}

public enum Etat: String, Codable, Sendable {
    case enCours = "en cours"
    case terminee
    case abandonnee
}

public struct Mesure: Codable, Equatable, Sendable {
    public var jour: Int
    public var seance: Seance
    public var n: Int
    public var date: Instant
    public var sys: Int
    public var dia: Int
    public var pouls: Int?

    public init(creneau: Creneau, date: Instant, sys: Int, dia: Int, pouls: Int?) {
        self.jour = creneau.jour; self.seance = creneau.seance; self.n = creneau.n
        self.date = date; self.sys = sys; self.dia = dia; self.pouls = pouls
    }

    public var creneau: Creneau { Creneau(jour: jour, seance: seance, n: n) }

    enum CodingKeys: String, CodingKey { case jour, seance, n, date, sys, dia, pouls }

    /// « pouls » toujours présent, à null s'il est absent (comme tension.py).
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(jour, forKey: .jour)
        try c.encode(seance, forKey: .seance)
        try c.encode(n, forKey: .n)
        try c.encode(date, forKey: .date)
        try c.encode(sys, forKey: .sys)
        try c.encode(dia, forKey: .dia)
        if let pouls { try c.encode(pouls, forKey: .pouls) } else { try c.encodeNil(forKey: .pouls) }
    }
}

public struct Serie: Codable, Equatable, Sendable {
    public var version: String
    public var debut: Jour
    public var simulation: Bool
    public var etat: Etat
    public var mesures: [Mesure]
    /// Appareil utilisé pour cette série (absent si non renseigné ; clé omise dans le fichier).
    public var tensiometre: Tensiometre?

    public init(debut: Jour, simulation: Bool = false) {
        self.version = Tension.version
        self.debut = debut
        self.simulation = simulation
        self.etat = .enCours
        self.mesures = []
    }

    enum CodingKeys: String, CodingKey { case version, debut, simulation, etat, mesures, tensiometre }

    /// Lecture tolérante pour « version » et « simulation » (tension.py ne lit pas « version »).
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = try c.decodeIfPresent(String.self, forKey: .version) ?? ""
        debut = try c.decode(Jour.self, forKey: .debut)
        simulation = try c.decodeIfPresent(Bool.self, forKey: .simulation) ?? false
        etat = try c.decode(Etat.self, forKey: .etat)
        mesures = try c.decode([Mesure].self, forKey: .mesures)
        tensiometre = try c.decodeIfPresent(Tensiometre.self, forKey: .tensiometre)
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(version, forKey: .version)
        try c.encode(debut, forKey: .debut)
        try c.encode(simulation, forKey: .simulation)
        try c.encode(etat, forKey: .etat)
        try c.encode(mesures, forKey: .mesures)
        try c.encodeIfPresent(tensiometre, forKey: .tensiometre)
    }

    public var faits: Set<Creneau> { Set(mesures.map(\.creneau)) }

    /// Prochain créneau libre, ou nil si la série est complète.
    public var prochain: Creneau? {
        let f = faits
        return Creneau.tous.first { !f.contains($0) }
    }

    public var complete: Bool { prochain == nil }

    public func mesure(_ cr: Creneau) -> Mesure? { mesures.first { $0.creneau == cr } }

    /// Date du jour J de la série (début + J − 1 jours).
    public func date(jour j: Int) -> Jour { debut.ajoutant(jours: j - 1) }

    /// Fenêtre [a, b[ du créneau à sa date.
    public func bornes(_ cr: Creneau) -> (debut: Instant, fin: Instant) {
        let d = date(jour: cr.jour)
        let (a, b) = cr.seance.fenetre
        return (Instant(jour: d, heure: a)!, Instant(jour: d, heure: b)!)
    }

    /// Créneaux restants, dans l'ordre.
    public var restants: [Creneau] {
        let f = faits
        return Creneau.tous.filter { !f.contains($0) }
    }
}

public struct Identite: Codable, Equatable, Sendable {
    public var nom: String
    public var prenom: String
    public var naissance: Jour?
    /// Date d'enregistrement.
    public var date: Instant?

    public init(nom: String, prenom: String, naissance: Jour?, date: Instant?) {
        self.nom = nom; self.prenom = prenom; self.naissance = naissance; self.date = date
    }

    /// « DUPONT JEAN » (majuscules, même pour un fichier plus ancien).
    public var nomAffiche: String { "\(nom.uppercased()) \(prenom.uppercased())" }

    /// Nom, prénom et date de naissance renseignés (obligatoires pour mesurer et pour un PDF, hors simulation/démo).
    public var complete: Bool { !nom.isEmpty && !prenom.isEmpty && naissance != nil }

    /// Identité de test, affichée en simulation et dans les démonstrations (jamais l'identité réelle).
    public static let fictive = Identite(nom: "DUPONT", prenom: "Jean", naissance: Jour(iso: "1958-03-21"), date: nil)
}
