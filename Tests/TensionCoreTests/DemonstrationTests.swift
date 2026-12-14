// DemonstrationTests.swift : séries inventées (rien n'est enregistré).
import XCTest
@testable import TensionCore

final class DemonstrationTests: XCTestCase {
    let aujourdhui = Jour(iso: "2026-12-07")!

    func verifier(_ s: Serie, _ msg: String = "") {
        XCTAssertTrue(s.complete, msg)
        XCTAssertEqual(s.mesures.count, 18, msg)
        XCTAssertTrue(s.simulation, msg)
        var prec: Instant? = nil
        for m in s.mesures {
            let (a, b) = s.bornes(m.creneau)
            XCTAssertTrue(a <= m.date && m.date < b, "\(msg) \(m.creneau) \(m.date)")
            if let prec { XCTAssertTrue(m.date > prec, msg) }
            prec = m.date
            XCTAssertTrue(Saisie.fautes(sys: m.sys, dia: m.dia, pouls: m.pouls).isEmpty, msg)
        }
    }

    func testSerie() {
        for graine in 0..<200 as Range<UInt64> {
            var g = GenerateurFixe(graine: graine)
            let s = Demonstration.serie(aujourdhui: aujourdhui, using: &g)
            XCTAssertEqual(s.debut, Jour(iso: "2026-12-05"))
            verifier(s, "graine \(graine)")
        }
    }

    func testComplete() throws {
        for graine in 0..<50 as Range<UInt64> {
            var g = GenerateurFixe(graine: graine)
            let ss = Demonstration.complete(aujourdhui: aujourdhui, using: &g)
            XCTAssertTrue((1...37).contains(ss.count))
            XCTAssertEqual(ss.last?.debut, Jour(iso: "2026-12-05"))
            XCTAssertEqual(ss.map(\.debut), ss.map(\.debut).sorted())
            XCTAssertGreaterThanOrEqual(ss.first!.debut, Jour(iso: "2025-05-01")!)
            ss.forEach { verifier($0, "graine \(graine)") }
        }
        // Sans graine : PDF de la démonstration complète (statistiques puis dernière série).
        let ss = Demonstration.complete(aujourdhui: aujourdhui)
        let pdf = RapportPDF.statistiques(ss, identite: nil, mode: .demonstration,
                                          pied: PiedDePage(machine: "essai", le: Instant(jour: aujourdhui, heure: 10)!),
                                          puisSerie: ss.last)
        XCTAssertGreaterThan(pdf.count, 1000)
    }

    func testIdentiteDeTest() {
        let i = Identite.fictive
        XCTAssertEqual(i.nomAffiche, "DUPONT JEAN")
        XCTAssertTrue(i.complete)
    }

    func testExempleSimulationSiVide() throws {
        let racine = FileManager.default.temporaryDirectory.appendingPathComponent("tension-essai-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: racine) }
        // Jamais hors simulation.
        XCTAssertNil(try Regles.exempleSimulationSiVide(Stockage(racine: racine), aujourdhui: aujourdhui))
        XCTAssertFalse(FileManager.default.fileExists(atPath: racine.appendingPathComponent("archives").path))
        // Simulation vide : une seule archive, série complète terminée hier, rien en cours.
        let st = Stockage(racine: racine, simulation: true)
        let u = try XCTUnwrap(try Regles.exempleSimulationSiVide(st, aujourdhui: aujourdhui))
        XCTAssertTrue(u.lastPathComponent.contains("-terminee-"))
        let a = try st.archives()
        XCTAssertEqual(a.count, 1)
        verifier(a[0].serie)
        XCTAssertEqual(a[0].serie.etat, .terminee)
        XCTAssertEqual(a[0].serie.date(jour: Tension.joursParSerie), aujourdhui.ajoutant(jours: -1))
        XCTAssertNil(try st.lireSerie())
        XCTAssertEqual(try st.seriesCompletes().count, 1)
        // Déjà rempli : rien de plus.
        XCTAssertNil(try Regles.exempleSimulationSiVide(st, aujourdhui: aujourdhui))
        XCTAssertEqual(try st.archives().count, 1)
        // Vraies données jamais touchées.
        XCTAssertTrue(try Stockage(racine: racine).archives().isEmpty)
    }
}
