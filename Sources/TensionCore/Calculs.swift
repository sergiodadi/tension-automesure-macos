// Calculs.swift : moyennes, niveaux, statistiques, âge (fonctions moyenne, moyennes, niveau, agreger,
// statistiques, age de tension.py). Moyennes toujours calculées sur les mesures, jamais sur des moyennes.
import Foundation

/// round(x, 1) de Python : « %.1f » arrondit la valeur binaire exacte de la même façon (au pair si égalité exacte).
public func arrondi1(_ x: Double) -> Double { Double(String(format: "%.1f", x))! }

/// Moyenne arrondie à 0,1, nil si aucune valeur.
public func moyenne(_ v: [Int]) -> Double? {
    v.isEmpty ? nil : arrondi1(Double(v.reduce(0, +)) / Double(v.count))
}

public enum Niveau: String, Sendable {
    case vert, jaune, rouge, gris

    /// rouge : s ≥ 135 ou d ≥ 85 ; jaune : s ≥ 130 ou d ≥ 80 ; vert sinon ; gris sans valeur.
    public init(sys s: Double?, dia d: Double?) {
        guard let s, let d else { self = .gris; return }
        if s >= Double(Tension.seuilSys) || d >= Double(Tension.seuilDia) { self = .rouge }
        else if s >= Double(Tension.seuilSys - 5) || d >= Double(Tension.seuilDia - 5) { self = .jaune }
        else { self = .vert }
    }

    public init(sys: Int, dia: Int) { self.init(sys: Double(sys), dia: Double(dia)) }

    /// « sous le seuil de 135/85 » …
    public var verdict: String {
        switch self {
        case .vert: return "sous le seuil"
        case .jaune: return "proche du seuil"
        case .rouge: return "au-dessus du seuil"
        case .gris: return ""
        }
    }
}

/// Moyenne d'un groupe de mesures (sys, dia, pouls ; pouls absent exclu).
public struct Moyenne: Equatable, Sendable {
    public let sys: Double?
    public let dia: Double?
    public let pouls: Double?
    public let n: Int

    public init(_ ms: [Mesure]) {
        sys = moyenne(ms.map(\.sys))
        dia = moyenne(ms.map(\.dia))
        pouls = moyenne(ms.compactMap(\.pouls))
        n = ms.count
    }

    public var niveau: Niveau { Niveau(sys: sys, dia: dia) }
}

/// Moyennes d'une série : par séance, par jour, matin, soir, total.
public struct MoyennesSerie: Sendable {
    public let total: Moyenne
    public let matin: Moyenne
    public let soir: Moyenne
    private let jours: [Int: Moyenne]
    private let seances: [Creneau: Moyenne]     // clé : créneau n = 0

    public init(_ serie: Serie) {
        let ms = serie.mesures
        total = Moyenne(ms)
        matin = Moyenne(ms.filter { $0.seance == .matin })
        soir = Moyenne(ms.filter { $0.seance == .soir })
        var j: [Int: Moyenne] = [:], s: [Creneau: Moyenne] = [:]
        for jour in 1...Tension.joursParSerie {
            j[jour] = Moyenne(ms.filter { $0.jour == jour })
            for se in Seance.allCases {
                s[Creneau(jour: jour, seance: se, n: 0)] = Moyenne(ms.filter { $0.jour == jour && $0.seance == se })
            }
        }
        jours = j; seances = s
    }

    public func jour(_ j: Int) -> Moyenne { jours[j]! }
    public func seance(jour j: Int, _ s: Seance) -> Moyenne { seances[Creneau(jour: j, seance: s, n: 0)]! }
}

/// Agrégat statistique d'un ensemble de mesures (agreger de tension.py).
public struct Agregat: Equatable, Sendable {
    public let n: Int
    public let sys: Double?
    public let dia: Double?
    public let pouls: Double?
    public let matin: (sys: Double?, dia: Double?)
    public let soir: (sys: Double?, dia: Double?)
    public let min: (sys: Int, dia: Int)?
    public let max: (sys: Int, dia: Int)?

    public init(_ ms: [Mesure]) {
        let mat = ms.filter { $0.seance == .matin }, soi = ms.filter { $0.seance == .soir }
        n = ms.count
        sys = moyenne(ms.map(\.sys))
        dia = moyenne(ms.map(\.dia))
        pouls = moyenne(ms.compactMap(\.pouls))
        matin = (moyenne(mat.map(\.sys)), moyenne(mat.map(\.dia)))
        soir = (moyenne(soi.map(\.sys)), moyenne(soi.map(\.dia)))
        // Comme tension.py : min et max pris séparément sur sys et sur dia.
        min = ms.isEmpty ? nil : (ms.map(\.sys).min()!, ms.map(\.dia).min()!)
        max = ms.isEmpty ? nil : (ms.map(\.sys).max()!, ms.map(\.dia).max()!)
    }

    public var niveau: Niveau { Niveau(sys: sys, dia: dia) }

    public static func == (a: Agregat, b: Agregat) -> Bool {
        a.n == b.n && a.sys == b.sys && a.dia == b.dia && a.pouls == b.pouls
            && a.matin == b.matin && a.soir == b.soir
            && a.min?.sys == b.min?.sys && a.min?.dia == b.min?.dia && a.max?.sys == b.max?.sys && a.max?.dia == b.max?.dia
    }
}

/// Statistiques des séries complètes (statistiques de tension.py). `series` : triées par début.
public struct Statistiques: Sendable {
    public struct Ligne<Cle: Sendable>: Sendable {
        public let cle: Cle
        public let nombreSeries: Int
        public let agregat: Agregat
    }
    public struct ParSerie: Sendable {
        public let serie: Serie
        public let agregat: Agregat
        /// Écart de systolique moyenne avec la série précédente (arrondi à 0,1), nil pour la première.
        public let ecartSys: Double?
        public let ecartDia: Double?
    }

    public let series: [Serie]
    public let global: Agregat
    public let parAn: [Ligne<Int>]
    /// Clé : (année, mois).
    public let parMois: [Ligne<MoisAnnee>]
    public let parSerie: [ParSerie]
    /// Nombre de séries dont la moyenne est rouge (≥ 135/85).
    public let auDessus: Int

    public init(_ series: [Serie]) {
        self.series = series
        global = Agregat(series.flatMap(\.mesures))
        func grouper<K: Hashable & Sendable>(_ cle: (Serie) -> K) -> [Ligne<K>] {
            var ordre: [K] = [], groupes: [K: [Serie]] = [:]
            for s in series {
                let k = cle(s)
                if groupes[k] == nil { ordre.append(k) }
                groupes[k, default: []].append(s)
            }
            return ordre.map { Ligne(cle: $0, nombreSeries: groupes[$0]!.count, agregat: Agregat(groupes[$0]!.flatMap(\.mesures))) }
        }
        parAn = grouper { $0.debut.annee }
        parMois = grouper { MoisAnnee(annee: $0.debut.annee, mois: $0.debut.mois) }
        var ps: [ParSerie] = []
        for s in series {
            let a = Agregat(s.mesures)
            let prec = ps.last?.agregat
            var es: Double? = nil, ed: Double? = nil
            if let prec, let s1 = a.sys, let s0 = prec.sys { es = arrondi1(s1 - s0) }
            if let prec, let d1 = a.dia, let d0 = prec.dia { ed = arrondi1(d1 - d0) }
            ps.append(ParSerie(serie: s, agregat: a, ecartSys: es, ecartDia: ed))
        }
        parSerie = ps
        auDessus = ps.filter { $0.agregat.niveau == .rouge }.count
    }

    public var nombreMesures: Int { global.n }
    public var derniere: ParSerie? { parSerie.last }
}

public struct MoisAnnee: Hashable, Sendable {
    public let annee: Int
    public let mois: Int
}

/// Âge en années révolues à la date `ref`.
public func age(naissance: Jour, le ref: Jour) -> Int {
    ref.annee - naissance.annee - ((ref.mois, ref.jour) < (naissance.mois, naissance.jour) ? 1 : 0)
}
