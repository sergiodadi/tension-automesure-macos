// Fenetres.swift : créneaux horaires du matin et du soir, réglables (07:00–09:00 et 19:00–22:00 par défaut,
// comme tension.py). Enregistrés dans <données>/reglages.json (fichier propre à l'application, ignoré par tension.sh).
import Foundation

/// Plage horaire [début, fin[ en minutes depuis minuit.
public struct Plage: Equatable, Sendable {
    public var debut: Int
    public var fin: Int

    public init(debut: Int, fin: Int) { self.debut = debut; self.fin = fin }
    public init(_ h1: Int, _ m1: Int, _ h2: Int, _ m2: Int) { self.init(debut: h1 * 60 + m1, fin: h2 * 60 + m2) }

    public func contient(_ t: Instant) -> Bool {
        let m = t.heure * 60 + t.minute
        return debut <= m && m < fin
    }

    /// « HH:MM » ; 24:00 accepté pour une fin à minuit.
    static func texte(_ m: Int) -> String { String(format: "%02d:%02d", m / 60, m % 60) }
    static func minutes(_ s: String) -> Int? {
        let p = s.split(separator: ":")
        guard p.count == 2, p[0].count == 2, p[1].count == 2, let h = Int(p[0]), let m = Int(p[1]),
              (0...24).contains(h), (0...59).contains(m), h * 60 + m <= 1440 else { return nil }
        return h * 60 + m
    }
}

extension Plage: Codable {
    enum CodingKeys: String, CodingKey { case debut, fin }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let a = try c.decode(String.self, forKey: .debut), b = try c.decode(String.self, forKey: .fin)
        guard let d = Plage.minutes(a), let f = Plage.minutes(b) else {
            throw DecodingError.dataCorruptedError(forKey: .debut, in: c, debugDescription: "heure invalide « \(a) » ou « \(b) » (HH:MM attendu)")
        }
        self.init(debut: d, fin: f)
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(Plage.texte(debut), forKey: .debut)
        try c.encode(Plage.texte(fin), forKey: .fin)
    }
}

public struct Fenetres: Codable, Equatable, Sendable {
    public var matin: Plage
    public var soir: Plage

    public init(matin: Plage, soir: Plage) { self.matin = matin; self.soir = soir }

    /// Valeurs de tension.py : matin [07:00, 09:00[, soir [19:00, 22:00[.
    public static let standard = Fenetres(matin: Plage(7, 0, 9, 0), soir: Plage(19, 0, 22, 0))

    public func plage(_ s: Seance) -> Plage { s == .matin ? matin : soir }

    /// Séance dont la plage contient cette heure, ou nil.
    public func seance(de t: Instant) -> Seance? { Seance.allCases.first { plage($0).contient(t) } }

    /// Contrôles : chaque plage non vide, le matin avant le soir (le même jour, sans chevauchement).
    public var fautes: [String] {
        var e: [String] = []
        for (s, p) in [(Seance.matin, matin), (.soir, soir)] {
            if !(0...1440).contains(p.debut) || !(0...1440).contains(p.fin) { e.append("\(s.rawValue) : heure hors de 00:00-24:00") }
            if p.fin <= p.debut { e.append("\(s.rawValue) : la fin doit être après le début") }
        }
        if soir.debut < matin.fin { e.append("le soir doit commencer après la fin du matin") }
        return e
    }
}

/// Réglages de l'application (<données>/reglages.json).
public struct Reglages: Codable, Equatable, Sendable {
    public var fenetres: Fenetres
    public init(fenetres: Fenetres = .standard) { self.fenetres = fenetres }
}
