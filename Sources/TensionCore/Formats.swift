// Formats.swift : textes affichés (nombres, dates, libellés), comme tension.py.
import Foundation

public enum Formats {
    static let joursFR = ["lun", "mar", "mer", "jeu", "ven", "sam", "dim"]
    static let moisFR = ["janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août", "septembre",
                         "octobre", "novembre", "décembre"]

    /// 129,9 · 79 · « — » si absent (fmt de tension.py).
    public static func nombre(_ v: Double?) -> String {
        guard let v else { return "—" }
        if v == v.rounded() { return String(Int(v)) }
        return String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",")
    }

    public static func nombre(_ v: Int?) -> String { v.map(String.init) ?? "—" }

    /// « 129,9 / 81,3 »
    public static func tension(_ s: Double?, _ d: Double?, separateur: String = " / ") -> String {
        "\(nombre(s))\(separateur)\(nombre(d))"
    }

    /// Équivalent courant en centimètres de mercure (« 13/8 » pour 130/80 mmHg), arrondi à 0,1 :
    /// « 13/8,1 » pour 129,9 / 81,3 ; vide si une valeur manque.
    public static func cmHg(_ s: Double?, _ d: Double?) -> String {
        guard let s, let d else { return "" }
        return "\(nombre(arrondi1(s / 10)))/\(nombre(arrondi1(d / 10)))"
    }

    /// Écart signé : « +1,5 », « -3 », « +0 ».
    public static func ecart(_ v: Double?) -> String {
        guard let v else { return "—" }
        return (v >= 0 ? "+" : "") + nombre(v)
    }

    /// JJ/MM/AAAA
    public static func date(_ j: Jour) -> String { String(format: "%02d/%02d/%04d", j.jour, j.mois, j.annee) }

    /// JJ/MM
    public static func jourMois(_ j: Jour) -> String { String(format: "%02d/%02d", j.jour, j.mois) }

    /// HH:MM
    public static func heure(_ t: Instant) -> String { String(format: "%02d:%02d", t.heure, t.minute) }

    /// JJ/MM HH:MM
    public static func jourMoisHeure(_ t: Instant) -> String { "\(jourMois(t.jour)) \(heure(t))" }

    /// « lun 09/02 »
    public static func jourSemaine(_ j: Jour) -> String { "\(joursFR[j.jourSemaine]) \(jourMois(j))" }

    static let joursLongs = ["lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi", "dimanche"]

    /// « lundi 09/03/2026 »
    public static func jourSemaineLong(_ j: Jour) -> String { "\(joursLongs[j.jourSemaine]) \(date(j))" }

    /// « Février 2026 »
    public static func moisAnnee(_ m: MoisAnnee) -> String {
        let nom = moisFR[m.mois - 1]
        return nom.prefix(1).uppercased() + nom.dropFirst() + " \(m.annee)"
    }

    /// MM/AA (axe du graphique d'évolution)
    public static func moisCourt(_ j: Jour) -> String { String(format: "%02d/%02d", j.mois, j.annee % 100) }

    /// « entre 06h00 et 09h59 »
    public static func fenetre(_ s: Seance) -> String {
        let (a, b) = s.fenetre
        return String(format: "entre %02dh00 et %02dh59", a, b - 1)
    }

    /// « 67 ans », « 1 an », « 0 an »
    public static func age(_ a: Int) -> String { "\(a) an\(a > 1 ? "s" : "")" }

    /// « Date de naissance : 21/03/1958 · Âge : 67 ans » (âge à la date `ref`), vide sans date de naissance.
    public static func naissance(_ i: Identite?, le ref: Jour) -> String {
        guard let n = i?.naissance else { return "" }
        return "Date de naissance : \(date(n)) · Âge : \(age(TensionCore.age(naissance: n, le: ref)))"
    }

    /// « Reste 13 mesure(s) : jour 1 soir (09/03, 1 mesure(s)), jour 2 matin (10/03, 3 mesure(s)), … » (rappel_restant)
    public static func reste(_ serie: Serie) -> String {
        let reste = serie.restants
        if reste.isEmpty { return "Série complète : les 18 mesures sont faites." }
        var seances: [Creneau] = []
        for cr in reste where !seances.contains(where: { $0.jour == cr.jour && $0.seance == cr.seance }) {
            seances.append(cr)
        }
        let txt = seances.map { s in
            let n = reste.filter { $0.jour == s.jour && $0.seance == s.seance }.count
            return "jour \(s.jour) \(s.seance.rawValue) (\(jourMois(serie.date(jour: s.jour))), \(n) mesure(s))"
        }.joined(separator: ", ")
        return "Reste \(reste.count) mesure(s) : \(txt)."
    }

    /// Lecture d'une date de naissance JJ/MM/AAAA (ou - ou .) : date ou message d'erreur (lire_naissance).
    public static func lireNaissance(_ txt: String, aujourdhui: Jour) -> Result<Jour, ErreurSaisie> {
        let t = txt.trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: "-", with: "/").replacingOccurrences(of: ".", with: "/")
        let p = t.split(separator: "/", omittingEmptySubsequences: false)
        guard p.count == 3, p.allSatisfy({ !$0.isEmpty && $0.allSatisfy { $0.isASCII && $0.isNumber } }), p[2].count == 4,
              let j = Int(p[0]), let m = Int(p[1]), let a = Int(p[2]) else {
            return .failure(ErreurSaisie("format attendu JJ/MM/AAAA, par exemple 14/07/1960"))
        }
        guard let d = Jour(annee: a, mois: m, jour: j) else { return .failure(ErreurSaisie("cette date n'existe pas")) }
        if d > aujourdhui { return .failure(ErreurSaisie("la date est dans le futur")) }
        if TensionCore.age(naissance: d, le: aujourdhui) > 120 { return .failure(ErreurSaisie("plus de 120 ans : date à vérifier")) }
        return .success(d)
    }
}

/// Message d'erreur de saisie (affiché tel quel).
public struct ErreurSaisie: Error, Equatable, Sendable, CustomStringConvertible {
    public let message: String
    public init(_ message: String) { self.message = message }
    public var description: String { message }
}
