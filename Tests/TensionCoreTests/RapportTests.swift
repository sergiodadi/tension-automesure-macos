// RapportTests.swift : rapport PDF d'une série (texte extrait par PDFKit).
import XCTest
import PDFKit
@testable import TensionCore

final class RapportTests: XCTestCase {
    let exemples = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("exemples")
    let pied = PiedDePage(machine: "essai", le: Instant(iso: "2026-03-09T20:30")!)

    func lire(_ nom: String) throws -> Serie {
        try JSONDecoder().decode(Serie.self, from: Data(contentsOf: exemples.appendingPathComponent(nom)))
    }

    func archive(_ prefixe: String) throws -> Serie {
        let d = exemples.appendingPathComponent("archives")
        let nom = try XCTUnwrap(FileManager.default.contentsOfDirectory(atPath: d.path).first { $0.hasPrefix(prefixe) })
        return try lire("archives/" + nom)
    }

    var identite: Identite { Stockage(racine: exemples).lireIdentite()! }

    /// Texte du PDF, espaces normalisés (et copie dans $TENSION_PDF_SORTIE pour l'examiner).
    func texte(_ data: Data, _ nom: String) throws -> (String, PDFDocument) {
        if let dir = ProcessInfo.processInfo.environment["TENSION_PDF_SORTIE"] {
            try data.write(to: URL(fileURLWithPath: dir).appendingPathComponent(nom))
        }
        let doc = try XCTUnwrap(PDFDocument(data: data))
        let t = (doc.string ?? "").replacingOccurrences(of: "\u{00a0}", with: " ")
        return (t.split(whereSeparator: \.isWhitespace).joined(separator: " "), doc)
    }

    func testRapportSerieComplete() throws {
        let s = try archive("serie-2026-02-09-terminee")
        let (t, doc) = try texte(RapportPDF.serie(s, identite: identite, pied: pied), "serie.pdf")
        XCTAssertEqual(doc.pageCount, 1)
        XCTAssertEqual(doc.documentAttributes?[PDFDocumentAttribute.titleAttribute] as? String, "Automesure de la tension")
        for attendu in [
            "Automesure de la tension",
            "Du 09/02/2026 au 11/02/2026 · règle des 3 : 3 mesures matin et soir pendant 3 jours · 18/18 mesures",
            "Nom : DUPONT JEAN", "Date de naissance : 21/03/1958 · Âge : 67 ans",
            "Moyenne totale : 129,9 / 81,3 mmHg", "Moyenne proche du seuil de 135/85 mmHg · pouls moyen 67,6 /min",
            "Jour 1 (lun 09/02) 138,7 / 86,3 126,3 / 79 132,5 / 82,7 68,2",
            "3 jours 135,1 / 84,9 124,7 / 77,8 129,9 / 81,3 67,6",
            "Jour Séance N° Heure Sys / Dia Pouls",
            "■ sous 130/80", "Ce relevé n'est pas un diagnostic",
            "Tension (macOS) \(Tension.version) · essai · 09/03/2026 20:30", "page 1",
        ] {
            XCTAssertTrue(t.contains(attendu), "absent : \(attendu)\n\(t)")
        }
        XCTAssertFalse(t.contains("non faite"))
        XCTAssertEqual(RapportPDF.nomFichierSerie(s), "tension-serie-2026-02-09.pdf")
        XCTAssertEqual(RapportPDF.nomFichierSerie(s, mode: .simulation), "simulation-tension-serie-2026-02-09.pdf")
    }

    func testRapportSerieIncompleteSansIdentite() throws {
        let s = try lire("serie-en-cours.json")
        let (t, _) = try texte(RapportPDF.serie(s, identite: nil, mode: .demonstration, pied: pied), "incomplete.pdf")
        XCTAssertTrue(t.contains("Automesure de la tension — DÉMONSTRATION"))
        XCTAssertTrue(t.contains("5/18 mesures"))
        XCTAssertTrue(t.contains("Nom : (non renseigné)"))
        XCTAssertFalse(t.contains("Date de naissance"))
        XCTAssertTrue(t.contains("Démonstration : valeurs inventées, jamais enregistrées."))
        XCTAssertTrue(t.contains("1 soir 3 non faite"))
        XCTAssertTrue(t.contains("3 soir 3 non faite"))
    }

    /// Âge au début de la série (67 ans le 09/02/2026, 68 ans après le 21/03).
    func testAgeAuDebutDeLaSerie() throws {
        var s = try archive("serie-2026-02-09-terminee")
        s.debut = Jour(iso: "2026-03-21")!
        let (t, _) = try texte(RapportPDF.serie(s, identite: identite, pied: pied), "age.pdf")
        XCTAssertTrue(t.contains("Âge : 68 ans"))
    }

    func testRapportStatistiquesExemples() throws {
        let series = try Stockage(racine: exemples).seriesCompletes()
        let (t, doc) = try texte(RapportPDF.statistiques(series, identite: identite, pied: pied), "stats.pdf")
        XCTAssertEqual(doc.pageCount, 1)
        for attendu in [
            "Tension : statistiques",
            "2 série(s) complète(s) de 18 mesures · 36 mesures · du 12/01/2026 au 09/02/2026",
            "Date de naissance : 21/03/1958 · Âge : 67 ans",
            "Moyenne générale : 131,9 / 82,3 mmHg",
            "Dernière série 129,9/81,3 · séries ≥ 135/85 : 0/2 · pouls moyen 67,6 · matins 137,1/85,9 · soirs 126,7/78,8",
            "Évolution", "Systolique (foncé) et diastolique (clair) moyennes par série — seuils en rouge", "01/26", "02/26",
            "Par année", "Séries Matin Soir Moyenne Pouls Min – max sys", "2026 2 137,1 / 85,9 126,7 / 78,8 131,9 / 82,3 67,6 121 – 146",
            "Par mois", "Janvier 2026 1", "133,9 / 83,3", "Février 2026 1", "129,9 / 81,3",
            "Par série", "Début Matin Soir Moyenne Pouls", "12/01/2026", "09/02/2026",
        ] {
            XCTAssertTrue(t.contains(attendu), "absent : \(attendu)\n\(t)")
        }
        XCTAssertEqual(RapportPDF.nomFichierStatistiques(le: Jour(iso: "2026-12-07")!), "tension-statistiques-2026-12-07.pdf")
    }

    /// 14 séries fictives (générateur déterministe) : deux pages, en-tête de tableau répété si coupé.
    func testRapportStatistiquesLong() throws {
        var etat: UInt64 = 42
        func alea(_ a: Int, _ b: Int) -> Int {
            etat = etat &* 6364136223846793005 &+ 1442695040888963407
            return a + Int((etat >> 33) % UInt64(b - a + 1))
        }
        var series: [Serie] = []
        var debut = Jour(iso: "2025-10-03")!
        for _ in 0..<14 {
            var s = Serie(debut: debut)
            s.etat = .terminee
            for cr in Creneau.tous {
                let h = cr.seance == .matin ? 7 : 19
                let t = Instant(jour: s.date(jour: cr.jour), heure: h, minute: 10 + cr.n)!
                s.mesures.append(Mesure(creneau: cr, date: t, sys: alea(129, 151), dia: alea(84, 95), pouls: alea(60, 78)))
            }
            series.append(s)
            debut = debut.ajoutant(jours: 30)
        }
        // Exemple public (docs/exemple-statistiques.pdf) : mode normal, données inventées.
        _ = try texte(RapportPDF.statistiques(series, identite: identite, pied: pied), "exemple-statistiques.pdf")
        let (t, doc) = try texte(RapportPDF.statistiques(series, identite: identite, mode: .demonstration, pied: pied,
                                                         puisSerie: series.last), "stats-long.pdf")
        XCTAssertEqual(doc.pageCount, 3)
        XCTAssertTrue(t.contains("Tension : statistiques — DÉMONSTRATION"))
        XCTAssertTrue(t.contains("Démonstration : séries et mesures inventées, jamais enregistrées."))
        XCTAssertTrue(t.contains("14 série(s) complète(s) de 18 mesures · 252 mesures"))
        XCTAssertTrue(doc.page(at: 2)?.string?.contains("Automesure de la tension — DÉMONSTRATION") ?? false)
        XCTAssertTrue(doc.page(at: 1)?.string?.contains("page 2") ?? false)
    }

    func testGraduations() {
        XCTAssertEqual(RapportPDF.graduations(70, 148), [80, 100, 120, 140])
        XCTAssertEqual(RapportPDF.graduations(70, 145), [80, 100, 120, 140])
    }
}
