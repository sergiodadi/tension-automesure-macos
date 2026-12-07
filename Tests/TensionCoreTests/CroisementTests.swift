// Contrôle croisé avec tension.py 1.6.0 : croisement.json contient 120 séries aléatoires FICTIVES (dont des
// incomplètes et des pouls absents) et les résultats calculés par tension.py lui-même
// (scripts/croisement-tension-py.py). L'application doit trouver exactement les mêmes valeurs.
import XCTest
import Foundation
@testable import TensionCore

final class CroisementTests: XCTestCase {
    func donnees() throws -> [String: Any] {
        let u = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("croisement.json")
        return try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: u)) as? [String: Any])
    }

    func serie(_ o: Any) throws -> Serie {
        try JSONDecoder().decode(Serie.self, from: JSONSerialization.data(withJSONObject: o))
    }

    func d(_ v: Any?) -> Double? { (v as? NSNumber)?.doubleValue }

    func testMoyennesIdentiquesATensionPy() throws {
        let cas = try XCTUnwrap(donnees()["cas"] as? [[String: Any]])
        XCTAssertEqual(cas.count, 120)
        for (i, c) in cas.enumerated() {
            let s = try serie(c["serie"]!)
            let m = MoyennesSerie(s)
            let attendu = try XCTUnwrap(c["moyennes"] as? [String: [String: Any]])
            for (cle, a) in attendu {
                let x: Moyenne
                switch cle {
                case "total": x = m.total
                case "matin": x = m.matin
                case "soir": x = m.soir
                default:
                    let p = cle.dropFirst(4).split(separator: "-")      // « jour2 » ou « jour2-soir »
                    let jr = Int(p[0])!
                    x = p.count == 1 ? m.jour(jr) : m.seance(jour: jr, Seance(rawValue: String(p[1]))!)
                }
                let msg = "cas \(i) \(cle)"
                XCTAssertEqual(x.sys, d(a["sys"]), msg)
                XCTAssertEqual(x.dia, d(a["dia"]), msg)
                XCTAssertEqual(x.pouls, d(a["pouls"]), msg)
                XCTAssertEqual(x.n, a["n"] as? Int, msg)
                XCTAssertEqual(x.niveau.rawValue, a["niveau"] as? String, msg)
                XCTAssertEqual(Formats.tension(x.sys, x.dia), a["texte"] as? String, msg)
            }
        }
    }

    func testStatistiquesIdentiquesATensionPy() throws {
        let o = try donnees()
        let cas = try XCTUnwrap(o["cas"] as? [[String: Any]])
        let completes = try cas.map { try serie($0["serie"]!) }.filter(\.complete)
        let st = Statistiques(completes)
        let a = try XCTUnwrap(o["statistiques"] as? [String: Any])
        func comparer(_ x: Agregat, _ e: Any?, _ msg: String) {
            guard let e = e as? [String: Any] else { return XCTFail(msg) }
            XCTAssertEqual(x.n, e["n"] as? Int, msg)
            XCTAssertEqual(x.sys, d(e["sys"]), msg)
            XCTAssertEqual(x.dia, d(e["dia"]), msg)
            XCTAssertEqual(x.pouls, d(e["pouls"]), msg)
            let mat = e["matin"] as! [Any], soi = e["soir"] as! [Any], mi = e["min"] as! [Any], ma = e["max"] as! [Any]
            XCTAssertEqual(x.matin.sys, d(mat[0]), msg); XCTAssertEqual(x.matin.dia, d(mat[1]), msg)
            XCTAssertEqual(x.soir.sys, d(soi[0]), msg); XCTAssertEqual(x.soir.dia, d(soi[1]), msg)
            XCTAssertEqual(x.min?.sys, mi[0] as? Int, msg); XCTAssertEqual(x.min?.dia, mi[1] as? Int, msg)
            XCTAssertEqual(x.max?.sys, ma[0] as? Int, msg); XCTAssertEqual(x.max?.dia, ma[1] as? Int, msg)
        }
        comparer(st.global, a["global"], "global")
        XCTAssertEqual(st.auDessus, a["au_dessus"] as? Int)
        let an = try XCTUnwrap(a["an"] as? [[Any]])
        XCTAssertEqual(st.parAn.count, an.count)
        for (x, e) in zip(st.parAn, an) {
            XCTAssertEqual(x.cle, e[0] as? Int); XCTAssertEqual(x.nombreSeries, e[1] as? Int)
            comparer(x.agregat, e[2], "an \(x.cle)")
        }
        let mois = try XCTUnwrap(a["mois"] as? [[Any]])
        XCTAssertEqual(st.parMois.count, mois.count)
        for (x, e) in zip(st.parMois, mois) {
            XCTAssertEqual(x.cle, MoisAnnee(annee: e[0] as! Int, mois: e[1] as! Int)); XCTAssertEqual(x.nombreSeries, e[2] as? Int)
            comparer(x.agregat, e[3], "mois \(x.cle)")
        }
        let ps = try XCTUnwrap(a["series"] as? [Any])
        let evol = try XCTUnwrap(a["evolution"] as? [Any])
        XCTAssertEqual(st.parSerie.count, ps.count)
        for (k, x) in st.parSerie.enumerated() {
            comparer(x.agregat, ps[k], "série \(k)")
            XCTAssertEqual(x.ecartSys.map { Formats.nombre($0) }, evol[k] as? String, "évolution \(k)")
        }
    }
}
