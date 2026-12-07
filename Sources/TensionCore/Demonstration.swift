// Demonstration.swift : séries inventées (serie_inventee, demo et demo_all de tension.py 1.6.0).
// Rien n'est jamais enregistré : les séries restent en mémoire. Aléatoire sans graine ;
// le générateur est injectable pour les tests.
import Foundation

public enum Demonstration {
    /// Série complète inventée commençant le `debut` (heures dans les créneaux, 70 à 150 s entre deux mesures).
    public static func serieInventee<G: RandomNumberGenerator>(debut: Jour, baseSys: Int, baseDia: Int,
                                                               using g: inout G) -> Serie {
        var serie = Serie(debut: debut, simulation: true)
        var t: Instant? = nil
        for cr in Creneau.tous {
            let (a, _) = serie.bornes(cr)
            if cr.n == 1 {
                t = a.ajoutant(secondes: Int.random(in: 5...30, using: &g) * 60 + Int.random(in: 0...59, using: &g))
            } else {
                t = t!.ajoutant(secondes: Int.random(in: 70...150, using: &g))
            }
            let sys = baseSys + Int.random(in: -7...7, using: &g) + (cr.seance == .matin ? 3 : 0) - (cr.n > 1 ? 2 : 0)
            let dia = baseDia + Int.random(in: -5...5, using: &g)
            serie.mesures.append(Mesure(creneau: cr, date: t!, sys: sys, dia: dia, pouls: Int.random(in: 58...80, using: &g)))
        }
        serie.etat = .terminee
        return serie
    }

    /// Démonstration (tension.sh -d) : une série de 18 mesures commencée avant-hier.
    public static func serie<G: RandomNumberGenerator>(aujourdhui: Jour, using g: inout G) -> Serie {
        let s = Int.random(in: 120...138, using: &g), d = Int.random(in: 74...88, using: &g)
        return serieInventee(debut: aujourdhui.ajoutant(jours: -2), baseSys: s, baseDia: d, using: &g)
    }

    /// Démonstration complète (tension.sh -d -all) : environ une série par mois sur 18 mois (parfois deux, parfois
    /// aucune), lente amélioration, puis une série commencée avant-hier. Triées par début.
    public static func complete<G: RandomNumberGenerator>(aujourdhui: Jour, using g: inout G) -> [Serie] {
        var series: [Serie] = []
        var bs = Int.random(in: 128...140, using: &g), bd = Int.random(in: 80...88, using: &g)
        let premierDuMois = Jour(annee: aujourdhui.annee, mois: aujourdhui.mois, jour: 1)!
        for k in stride(from: 18, through: 1, by: -1) {
            let mois = premierDuMois.ajoutant(jours: -30 * k)
            let nb = [0, 1, 1, 1, 2].randomElement(using: &g)!
            for i in 0..<nb {
                let d = Jour(annee: mois.annee, mois: mois.mois, jour: min(25, 3 + i * 12 + Int.random(in: 0...6, using: &g)))!
                bs += Int.random(in: -2...1, using: &g)
                bd += [-1, 0, 0, 1].randomElement(using: &g)!
                series.append(serieInventee(debut: d, baseSys: bs, baseDia: bd, using: &g))
            }
        }
        series.append(serieInventee(debut: aujourdhui.ajoutant(jours: -2), baseSys: bs, baseDia: bd, using: &g))
        return series
    }

    public static func serie(aujourdhui: Jour) -> Serie {
        var g = SystemRandomNumberGenerator()
        return serie(aujourdhui: aujourdhui, using: &g)
    }

    public static func complete(aujourdhui: Jour) -> [Serie] {
        var g = SystemRandomNumberGenerator()
        return complete(aujourdhui: aujourdhui, using: &g)
    }
}

/// Générateur déterministe (tests) : SplitMix64.
public struct GenerateurFixe: RandomNumberGenerator {
    var etat: UInt64
    public init(graine: UInt64) { etat = graine }
    public mutating func next() -> UInt64 {
        etat &+= 0x9E3779B97F4A7C15
        var z = etat
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}
