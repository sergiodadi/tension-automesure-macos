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
}
