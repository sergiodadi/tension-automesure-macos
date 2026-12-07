// Dates.swift : dates et heures locales « naïves » (sans fuseau), comme datetime.date / datetime.datetime
// de tension.py. Les fichiers stockent l'heure locale sans fuseau ; les calculs se font sur ces valeurs,
// sans passer par Date/TimeZone (pas d'effet du changement d'heure).
import Foundation

/// Date civile (calendrier grégorien proleptique), format ISO « AAAA-MM-JJ ».
public struct Jour: Hashable, Comparable, Sendable, CustomStringConvertible {
    public let annee: Int
    public let mois: Int
    public let jour: Int

    public init?(annee: Int, mois: Int, jour: Int) {
        guard (1...9999).contains(annee), (1...12).contains(mois),
              jour >= 1, jour <= Jour.joursDansMois(annee, mois) else { return nil }
        self.annee = annee; self.mois = mois; self.jour = jour
    }

    /// « AAAA-MM-JJ » strict (comme date.fromisoformat).
    public init?(iso: String) {
        let p = iso.split(separator: "-", omittingEmptySubsequences: false)
        guard p.count == 3, p[0].count == 4, p[1].count == 2, p[2].count == 2,
              let a = Int(p[0]), let m = Int(p[1]), let j = Int(p[2]),
              p.allSatisfy({ $0.allSatisfy(\.isASCII) && $0.allSatisfy(\.isNumber) }) else { return nil }
        self.init(annee: a, mois: m, jour: j)
    }

    public var iso: String { String(format: "%04d-%02d-%02d", annee, mois, jour) }
    public var description: String { iso }

    static func bissextile(_ a: Int) -> Bool { (a % 4 == 0 && a % 100 != 0) || a % 400 == 0 }
    static func joursDansMois(_ a: Int, _ m: Int) -> Int {
        [31, bissextile(a) ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][m - 1]
    }

    /// Jours depuis le 01/01/1970 (algorithme « days from civil » de H. Hinnant).
    public var joursDepuis1970: Int {
        let y = mois <= 2 ? annee - 1 : annee
        let era = (y >= 0 ? y : y - 399) / 400
        let yoe = y - era * 400
        let mp = (mois + 9) % 12
        let doy = (153 * mp + 2) / 5 + jour - 1
        let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        return era * 146097 + doe - 719468
    }

    public init(joursDepuis1970 z0: Int) {
        let z = z0 + 719468
        let era = (z >= 0 ? z : z - 146096) / 146097
        let doe = z - era * 146097
        let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
        let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
        let mp = (5 * doy + 2) / 153
        let j = doy - (153 * mp + 2) / 5 + 1
        let m = mp < 10 ? mp + 3 : mp - 9
        self.annee = yoe + era * 400 + (m <= 2 ? 1 : 0)
        self.mois = m
        self.jour = j
    }

    public func ajoutant(jours n: Int) -> Jour { Jour(joursDepuis1970: joursDepuis1970 + n) }

    /// 0 = lundi … 6 = dimanche (comme date.weekday()).
    public var jourSemaine: Int { ((joursDepuis1970 % 7) + 7 + 3) % 7 }

    public static func < (a: Jour, b: Jour) -> Bool { a.joursDepuis1970 < b.joursDepuis1970 }
}

/// Date et heure locales à la seconde, format ISO « AAAA-MM-JJTHH:MM:SS ».
public struct Instant: Hashable, Comparable, Sendable, CustomStringConvertible {
    public let jour: Jour
    public let heure: Int
    public let minute: Int
    public let seconde: Int

    public init?(jour: Jour, heure: Int, minute: Int = 0, seconde: Int = 0) {
        guard (0...23).contains(heure), (0...59).contains(minute), (0...59).contains(seconde) else { return nil }
        self.jour = jour; self.heure = heure; self.minute = minute; self.seconde = seconde
    }

    /// Instant à `minutes` après minuit (1440 = minuit du lendemain).
    public init(jour: Jour, minutes: Int) {
        self.init(secondes: jour.joursDepuis1970 * 86400 + minutes * 60)
    }

    /// Depuis les secondes « naïves » depuis le 01/01/1970.
    public init(secondes s: Int) {
        let j = Int((Double(s) / 86400).rounded(.down))
        let r = s - j * 86400
        self.jour = Jour(joursDepuis1970: j)
        self.heure = r / 3600; self.minute = (r % 3600) / 60; self.seconde = r % 60
    }

    public func ajoutant(secondes n: Int) -> Instant { Instant(secondes: secondes + n) }

    /// « AAAA-MM-JJTHH:MM », « …:SS » ou « …:SS.ffffff » (fraction ignorée) ; « T » ou espace.
    public init?(iso: String) {
        guard iso.count >= 16 else { return nil }
        let i = iso.index(iso.startIndex, offsetBy: 10)
        guard iso[i] == "T" || iso[i] == " ", let j = Jour(iso: String(iso[..<i])) else { return nil }
        var reste = String(iso[iso.index(after: i)...])
        let chiffres = { (s: Substring) in !s.isEmpty && s.allSatisfy { $0.isASCII && $0.isNumber } }
        if let point = reste.firstIndex(of: ".") {        // fraction de seconde : seulement après HH:MM:SS
            guard chiffres(reste[reste.index(after: point)...]) else { return nil }
            reste = String(reste[..<point])
            guard reste.count == 8 else { return nil }
        }
        let p = reste.split(separator: ":", omittingEmptySubsequences: false)
        guard p.count == 2 || p.count == 3, p.allSatisfy({ $0.count == 2 && chiffres($0) }),
              let h = Int(p[0]), let m = Int(p[1]) else { return nil }
        self.init(jour: j, heure: h, minute: m, seconde: p.count == 3 ? Int(p[2])! : 0)
    }

    public var iso: String { jour.iso + String(format: "T%02d:%02d:%02d", heure, minute, seconde) }
    public var description: String { iso }

    /// Secondes depuis le 01/01/1970 00:00:00 « naïf ».
    public var secondes: Int { jour.joursDepuis1970 * 86400 + heure * 3600 + minute * 60 + seconde }

    public static func - (a: Instant, b: Instant) -> Int { a.secondes - b.secondes }
    public static func < (a: Instant, b: Instant) -> Bool { a.secondes < b.secondes }

    /// Heure locale actuelle, à la seconde.
    public static func maintenant(_ date: Date = Date(), calendrier: Calendar = .current) -> Instant {
        let c = calendrier.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        return Instant(jour: Jour(annee: c.year!, mois: c.month!, jour: c.day!)!,
                       heure: c.hour!, minute: c.minute!, seconde: c.second!)!
    }
}

/// Encodage JSON en chaînes ISO, comme tension.py.
extension Jour: Codable {
    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        let s = try c.decode(String.self)
        guard let j = Jour(iso: s) else {
            throw DecodingError.dataCorruptedError(in: c, debugDescription: "date invalide « \(s) » (AAAA-MM-JJ attendu)")
        }
        self = j
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(iso)
    }
}

extension Instant: Codable {
    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        let s = try c.decode(String.self)
        guard let t = Instant(iso: s) else {
            throw DecodingError.dataCorruptedError(in: c, debugDescription: "date-heure invalide « \(s) » (AAAA-MM-JJTHH:MM:SS attendu)")
        }
        self = t
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(iso)
    }
}

/// Heure de l'application : réelle, ou simulée par --maintenant (fixe pendant toute la session).
public struct Horloge: Sendable {
    public let simulee: Instant?
    public init(simulee: Instant? = nil) { self.simulee = simulee }
    public func maintenant() -> Instant { simulee ?? Instant.maintenant() }
    public func aujourdhui() -> Jour { maintenant().jour }
}
