// Tests de l'étape 1 : données FICTIVES uniquement (exemples/ de la spécification, DUPONT JEAN).
// Résultats attendus : spécification § 7 (vérifiés avec tension.py 1.6.0).
import XCTest
import PDFKit
import Foundation
@testable import TensionCore

final class TensionCoreTests: XCTestCase {
    let exemples = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("exemples")

    /// Copie neuve de exemples/ dans un dossier temporaire.
    func copieExemples(sansSerie: Bool = false) throws -> URL {
        let d = FileManager.default.temporaryDirectory.appendingPathComponent("tension-essai-\(UUID().uuidString)")
        try FileManager.default.copyItem(at: exemples, to: d)
        if sansSerie { try FileManager.default.removeItem(at: d.appendingPathComponent("serie-en-cours.json")) }
        addTeardownBlock { try? FileManager.default.removeItem(at: d) }
        return d
    }

    func t(_ s: String) -> Instant { Instant(iso: s)! }
    func j(_ s: String) -> Jour { Jour(iso: s)! }

    func serieArchivee(_ prefixe: String) throws -> Serie {
        let st = Stockage(racine: exemples)
        return try XCTUnwrap(st.archives().first { $0.fichier.lastPathComponent.hasPrefix(prefixe) }).serie
    }

    func noms(_ dossier: URL) -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: dossier.path)) ?? []).sorted()
    }

    // MARK: dates et formats

    func testDates() {
        XCTAssertEqual(j("2026-02-09").jourSemaine, 0)          // lundi
        XCTAssertEqual(Formats.jourSemaine(j("2026-02-09")), "lun 09/02")
        XCTAssertEqual(Formats.jourSemaine(j("2026-03-15")), "dim 15/03")
        XCTAssertEqual(Formats.jourSemaineLong(j("2026-03-09")), "lundi 09/03/2026")
        XCTAssertEqual(Formats.cmHg(130, 80), "13/8")
        XCTAssertEqual(Formats.cmHg(135, 85), "13,5/8,5")
        XCTAssertEqual(Formats.cmHg(129.9, 81.3), "13/8,1")
        XCTAssertEqual(Formats.cmHg(nil, 80), "")
        XCTAssertEqual(j("2026-02-27").ajoutant(jours: 2), j("2026-03-01"))
        XCTAssertEqual(j("2028-02-28").ajoutant(jours: 1), j("2028-02-29"))
        XCTAssertEqual(j("1958-03-21").ajoutant(jours: 0).iso, "1958-03-21")
        XCTAssertEqual(Jour(joursDepuis1970: 0).iso, "1970-01-01")
        XCTAssertNil(Jour(iso: "2026-02-30"))
        XCTAssertNil(Jour(iso: "2026-2-03"))
        XCTAssertNil(Jour(iso: "2026-02-03T07:00"))
        XCTAssertEqual(t("2026-02-09T07:10").iso, "2026-02-09T07:10:00")
        XCTAssertEqual(t("2026-02-09T07:10:05").iso, "2026-02-09T07:10:05")
        XCTAssertEqual(t("2026-02-09 07:10:05.123456").iso, "2026-02-09T07:10:05")
        XCTAssertNil(Instant(iso: "2026-02-09T24:00"))
        XCTAssertNil(Instant(iso: "2026-02-09T7:10"))
        XCTAssertNil(Instant(iso: "2026-02-09T07:10.5"))
        XCTAssertNil(Instant(iso: "2026-02-09T07:10:00+01:00"))
        XCTAssertEqual(t("2026-03-09T20:12:00") - t("2026-03-09T20:11:30"), 30)
        XCTAssertEqual(t("2026-03-10T00:00") - t("2026-03-09T23:59"), 60)
        XCTAssertTrue(t("2026-03-09T21:59:59") < t("2026-03-09T22:00"))
    }

    func testFormats() {
        XCTAssertEqual(Formats.nombre(129.9), "129,9")
        XCTAssertEqual(Formats.nombre(79.0), "79")
        XCTAssertEqual(Formats.nombre(nil as Double?), "—")
        XCTAssertEqual(Formats.nombre(-3.0), "-3")
        XCTAssertEqual(Formats.ecart(1.5), "+1,5")
        XCTAssertEqual(Formats.ecart(0), "+0")
        XCTAssertEqual(Formats.ecart(-4.6), "-4,6")
        XCTAssertEqual(Formats.tension(129.9, 81.3), "129,9 / 81,3")
        XCTAssertEqual(Formats.date(j("2026-02-09")), "09/02/2026")
        XCTAssertEqual(Formats.moisAnnee(MoisAnnee(annee: 2026, mois: 2)), "Février 2026")
        XCTAssertEqual(Formats.moisAnnee(MoisAnnee(annee: 2026, mois: 8)), "Août 2026")
        XCTAssertEqual(Formats.moisCourt(j("2026-02-09")), "02/26")
        XCTAssertEqual(Formats.fenetre(.matin), "entre 06h00 et 09h59")
        XCTAssertEqual(Formats.fenetre(.soir), "entre 19h00 et 22h59")
        XCTAssertEqual(Creneau(jour: 2, seance: .soir, n: 1).libelle, "jour 2, soir, mesure 1/3")
        XCTAssertEqual(Formats.age(0), "0 an")
        XCTAssertEqual(Formats.age(1), "1 an")
        XCTAssertEqual(Formats.age(2), "2 ans")
    }

    func testArrondiCommePython() {
        // round(x, 1) de Python, y compris les cas « ,x5 » qui dépendent de la valeur binaire.
        XCTAssertEqual(arrondi1(0.25), 0.2)
        XCTAssertEqual(arrondi1(0.35), 0.3)       // 0.35 vaut 0.34999… en binaire
        XCTAssertEqual(arrondi1(2.675), 2.7)
        XCTAssertEqual(arrondi1(1214.0 / 9.0), 134.9)
        XCTAssertEqual(moyenne([]), nil)
        XCTAssertEqual(moyenne([130, 131]), 130.5)
    }

    func testNiveaux() {
        XCTAssertEqual(Niveau(sys: 135, dia: 70), .rouge)
        XCTAssertEqual(Niveau(sys: 120, dia: 85), .rouge)
        XCTAssertEqual(Niveau(sys: 134.9, dia: 84.9), .jaune)
        XCTAssertEqual(Niveau(sys: 130, dia: 70), .jaune)
        XCTAssertEqual(Niveau(sys: 120, dia: 80), .jaune)
        XCTAssertEqual(Niveau(sys: 129.9, dia: 79.9), .vert)
        XCTAssertEqual(Niveau(sys: nil, dia: 70), .gris)
    }

    // MARK: lecture des exemples

    func testLectureExemples() throws {
        let st = Stockage(racine: exemples)
        let id = try XCTUnwrap(st.lireIdentite())
        XCTAssertEqual(id.nomAffiche, "DUPONT JEAN")
        XCTAssertEqual(id.naissance, j("1958-03-21"))
        XCTAssertTrue(id.complete)
        let arch = try st.archives()
        XCTAssertEqual(arch.count, 3)
        XCTAssertEqual(arch.map(\.serie.etat), [.terminee, .abandonnee, .terminee])
        let s = try XCTUnwrap(st.lireSerie())
        XCTAssertEqual(s.debut, j("2026-03-09"))
        XCTAssertEqual(s.etat, .enCours)
        XCTAssertEqual(s.mesures.count, 5)
        XCTAssertNil(s.mesures[2].pouls)
        XCTAssertEqual(s.prochain, Creneau(jour: 1, seance: .soir, n: 3))
        XCTAssertEqual(s.prochain?.libelle, "jour 1, soir, mesure 3/3")
        XCTAssertEqual(Formats.reste(s), "Reste 13 mesure(s) : jour 1 soir (09/03, 1 mesure(s)), jour 2 matin (10/03, 3 mesure(s)), "
                       + "jour 2 soir (10/03, 3 mesure(s)), jour 3 matin (11/03, 3 mesure(s)), jour 3 soir (11/03, 3 mesure(s)).")
        XCTAssertNil(try st.derniereComplete(), "série en cours incomplète : pas de rapport")
    }

    // MARK: calculs (§ 7)

    func testMoyennesSerieDu0902() throws {
        let m = MoyennesSerie(try serieArchivee("serie-2026-02-09-terminee"))
        func verifier(_ x: Moyenne, _ s: Double, _ d: Double, _ p: Double, _ n: Niveau, _ msg: String) {
            XCTAssertEqual(x.sys, s, msg); XCTAssertEqual(x.dia, d, msg); XCTAssertEqual(x.pouls, p, msg)
            XCTAssertEqual(x.niveau, n, msg)
        }
        verifier(m.seance(jour: 1, .matin), 138.7, 86.3, 71, .rouge, "jour 1 matin")
        verifier(m.seance(jour: 1, .soir), 126.3, 79, 66.3, .vert, "jour 1 soir")
        verifier(m.jour(1), 132.5, 82.7, 68.2, .jaune, "jour 1")
        verifier(m.jour(2), 127, 79.7, 66.5, .vert, "jour 2")
        verifier(m.jour(3), 130.2, 81.7, 68.3, .jaune, "jour 3")
        verifier(m.matin, 135.1, 84.9, 70.9, .rouge, "matin")
        verifier(m.soir, 124.7, 77.8, 64.8, .vert, "soir")
        verifier(m.total, 129.9, 81.3, 67.6, .jaune, "total")
        XCTAssertEqual(m.matin.n, 9); XCTAssertEqual(m.soir.n, 9); XCTAssertEqual(m.total.n, 18)
        XCTAssertEqual(Formats.tension(m.total.sys, m.total.dia), "129,9 / 81,3")
        XCTAssertEqual(Formats.nombre(m.seance(jour: 1, .soir).dia), "79")
    }

    func testMoyennesSerieDu1201() throws {
        let m = MoyennesSerie(try serieArchivee("serie-2026-01-12-terminee"))
        XCTAssertEqual(m.total.sys, 133.9); XCTAssertEqual(m.total.dia, 83.3); XCTAssertEqual(m.total.pouls, 67.6)
        XCTAssertEqual(m.total.niveau, .jaune)
    }

    func testStatistiques() throws {
        let st = Stockage(racine: exemples)
        let series = try st.seriesCompletes()
        XCTAssertEqual(series.map(\.debut.iso), ["2026-01-12", "2026-02-09"])   // ni l'abandonnée, ni la série en cours
        let s = Statistiques(series)
        XCTAssertEqual(s.global.sys, 131.9); XCTAssertEqual(s.global.dia, 82.3); XCTAssertEqual(s.global.pouls, 67.6)
        XCTAssertEqual(s.global.matin.sys, 137.1); XCTAssertEqual(s.global.matin.dia, 85.9)
        XCTAssertEqual(s.global.soir.sys, 126.7); XCTAssertEqual(s.global.soir.dia, 78.8)
        XCTAssertEqual(s.global.min?.sys, 121); XCTAssertEqual(s.global.max?.sys, 146)
        XCTAssertEqual(s.auDessus, 0)
        XCTAssertEqual(s.nombreMesures, 36)
        XCTAssertEqual(s.parAn.map(\.cle), [2026]); XCTAssertEqual(s.parAn[0].nombreSeries, 2)
        XCTAssertEqual(s.parMois.map { Formats.moisAnnee($0.cle) }, ["Janvier 2026", "Février 2026"])
        XCTAssertEqual(s.parMois[0].agregat.sys, 133.9); XCTAssertEqual(s.parMois[0].agregat.dia, 83.3)
        XCTAssertEqual(s.parMois[1].agregat.sys, 129.9); XCTAssertEqual(s.parMois[1].agregat.dia, 81.3)
        XCTAssertNil(s.parSerie[0].ecartSys)
        XCTAssertEqual(s.parSerie[1].ecartSys, -4)
        XCTAssertEqual(Formats.ecart(s.parSerie[1].ecartSys), "-4")
    }

    func testAge() {
        let n = j("1958-03-21")
        XCTAssertEqual(age(naissance: n, le: j("2026-02-09")), 67)
        XCTAssertEqual(age(naissance: n, le: j("2026-03-20")), 67)
        XCTAssertEqual(age(naissance: n, le: j("2026-03-21")), 68)
        let id = Identite(nom: "Dupont", prenom: "Jean", naissance: n, date: nil)
        XCTAssertEqual(id.nomAffiche, "DUPONT JEAN")
        XCTAssertEqual(Formats.naissance(id, le: j("2026-02-09")), "Date de naissance : 21/03/1958 · Âge : 67 ans")
    }

    // MARK: saisie et identité

    func testSaisie() {
        XCTAssertEqual(try Saisie.analyser(sys: "128", dia: " 82 ", pouls: "").get(), Saisie(sys: 128, dia: 82, pouls: nil))
        XCTAssertEqual(try Saisie.analyser(sys: "128", dia: "82", pouls: "70").get(), Saisie(sys: 128, dia: 82, pouls: 70))
        func fautes(_ s: String, _ d: String, _ p: String) -> [String] {
            if case .failure(let f) = Saisie.analyser(sys: s, dia: d, pouls: p) { return f.fautes }
            return []
        }
        XCTAssertEqual(fautes("300", "170", "10"), ["systolique hors de 60-260", "diastolique hors de 30-160", "pouls hors de 30-220"])
        XCTAssertEqual(fautes("120", "120", ""), ["la diastolique doit être inférieure à la systolique"])
        XCTAssertEqual(fautes("", "abc", "7,5"), ["systolique obligatoire", "diastolique : nombre entier attendu",
                                                  "pouls : nombre entier attendu"])
        XCTAssertEqual(FautesSaisie(fautes: ["a", "b"]).description, "Saisie refusée : a ; b")
    }

    func testIdentite() throws {
        let auj = j("2026-12-07")
        XCTAssertEqual(try Formats.lireNaissance("21/03/1958", aujourdhui: auj).get(), j("1958-03-21"))
        XCTAssertEqual(try Formats.lireNaissance(" 21-03-1958 ", aujourdhui: auj).get(), j("1958-03-21"))
        XCTAssertEqual(try Formats.lireNaissance("1.2.1960", aujourdhui: auj).get(), j("1960-02-01"))
        func erreur(_ s: String) -> String? {
            if case .failure(let e) = Formats.lireNaissance(s, aujourdhui: auj) { return e.message }
            return nil
        }
        XCTAssertEqual(erreur("21/03/58"), "format attendu JJ/MM/AAAA, par exemple 14/07/1960")
        XCTAssertEqual(erreur("31/02/1960"), "cette date n'existe pas")
        XCTAssertEqual(erreur("08/12/2026"), "la date est dans le futur")
        XCTAssertNil(erreur("07/12/1906"))
        XCTAssertEqual(erreur("06/12/1905"), "plus de 120 ans : date à vérifier")
        switch Regles.validerIdentite(nom: " dupont ", prenom: "jérôme", naissance: "21/03/1958", aujourdhui: auj) {
        case .success(let v): XCTAssertEqual(v.nom, "DUPONT"); XCTAssertEqual(v.prenom, "JÉRÔME")
        case .failure(let f): XCTFail(f.description)
        }
        if case .failure(let f) = Regles.validerIdentite(nom: "", prenom: "", naissance: "", aujourdhui: auj) {
            XCTAssertEqual(f.fautes, ["nom obligatoire", "prénom obligatoire", "date de naissance obligatoire"])
        } else { XCTFail() }
    }

    // MARK: scénarios horaires (§ 7), chacun sur une copie neuve de exemples/

    func testScenarioAccepte2030() throws {
        let st = Stockage(racine: try copieExemples())
        guard case .enregistre(let e) = try Regles.enregistrer(st, maintenant: t("2026-03-09T20:30"), sys: "125", dia: "78", pouls: "66")
        else { return XCTFail() }
        XCTAssertEqual(e.mesure.creneau, Creneau(jour: 1, seance: .soir, n: 3))
        XCTAssertTrue(e.archives.isEmpty)
        let s = try XCTUnwrap(st.lireSerie())
        XCTAssertEqual(s.mesures.count, 6)
        XCTAssertEqual(s.mesures.last?.date.iso, "2026-03-09T20:30:00")
        XCTAssertEqual(s.prochain, Creneau(jour: 2, seance: .matin, n: 1))
        XCTAssertEqual(noms(st.dossierArchives).count, 3)
    }

    func testScenarioTropTot() throws {
        let st = Stockage(racine: try copieExemples())
        let avant = try Data(contentsOf: st.fichierSerie)
        guard case .refus(let r) = try Regles.enregistrer(st, maintenant: t("2026-03-09T18:59"), sys: "125", dia: "78", pouls: "")
        else { return XCTFail() }
        XCTAssertEqual(r.motif, .tropTot)
        XCTAssertEqual(r.messages, ["La prochaine mesure (jour 1, soir, mesure 3/3) doit se faire ce soir entre 19h00 et 22h59.",
                                    "Il est 18:59."])
        XCTAssertEqual(try Data(contentsOf: st.fichierSerie), avant)
        XCTAssertEqual(noms(st.dossierArchives).count, 3)
    }

    /// Prochaine séance un autre jour : date et heure complètes.
    func testProchaineMesureLendemain() throws {
        let st = Stockage(racine: try copieExemples())
        guard case .enregistre = try Regles.enregistrer(st, maintenant: t("2026-03-09T20:12:00"), sys: "125", dia: "78", pouls: "")
        else { return XCTFail() }
        guard case .refus(let r) = try Regles.enregistrer(st, maintenant: t("2026-03-09T23:30"), sys: "125", dia: "78", pouls: "")
        else { return XCTFail() }
        XCTAssertEqual(r.motif, .tropTot)
        XCTAssertEqual(r.messages, ["La prochaine mesure (jour 2, matin, mesure 1/3) doit se faire le 10/03 entre 06h00 et 09h59.",
                                    "Il est 09/03 23:30."])
    }

    func testScenarioSeanceManqueeLeSoir() throws {
        let st = Stockage(racine: try copieExemples())
        let avant = try Data(contentsOf: st.fichierSerie)
        guard case .refus(let r) = try Regles.enregistrer(st, maintenant: t("2026-03-09T23:00"), sys: "125", dia: "78", pouls: "")
        else { return XCTFail() }
        XCTAssertEqual(r.motif, .seanceManquee)
        // Écart voulu avec tension.py : pas d'archivage automatique, seulement après confirmation.
        XCTAssertEqual(try Data(contentsOf: st.fichierSerie), avant)
        XCTAssertEqual(noms(st.dossierArchives).count, 3)
        let u = try Regles.abandonner(st, try XCTUnwrap(r.aAbandonner), maintenant: t("2026-03-09T23:00"))
        XCTAssertEqual(u.lastPathComponent, "serie-2026-03-09-abandonnee-20260309-230000.json")
        XCTAssertFalse(FileManager.default.fileExists(atPath: st.fichierSerie.path))
        let a = try st.archives().first { $0.fichier.lastPathComponent.hasPrefix("serie-2026-03-09") }
        XCTAssertEqual(a?.serie.etat, .abandonnee)
        XCTAssertEqual(a?.serie.mesures.count, 5)
    }

    func testScenarioSeanceManqueeLeMatin() throws {
        let st = Stockage(racine: try copieExemples())
        let avant = try Data(contentsOf: st.fichierSerie)
        // Saisie refusée (= annulée) : rien n'est archivé ni modifié.
        guard case .saisieRefusee(let plan, _) = try Regles.enregistrer(st, maintenant: t("2026-03-10T07:30"), sys: "", dia: "", pouls: "")
        else { return XCTFail() }
        XCTAssertTrue(plan.messages.contains { $0.hasPrefix("Séance manquée : jour 1, soir, mesure 3/3 devait être faite le 09/03") })
        XCTAssertEqual(try Data(contentsOf: st.fichierSerie), avant)
        XCTAssertEqual(noms(st.dossierArchives).count, 3)
        // Saisie valide : archivage « abandonnee » puis nouvelle série avec cette mesure.
        guard case .enregistre(let e) = try Regles.enregistrer(st, maintenant: t("2026-03-10T07:30"), sys: "131", dia: "84", pouls: "70")
        else { return XCTFail() }
        XCTAssertEqual(e.archives.map(\.lastPathComponent), ["serie-2026-03-09-abandonnee-20260310-073000.json"])
        XCTAssertTrue(e.plan.nouvelleSerie)
        let s = try XCTUnwrap(st.lireSerie())
        XCTAssertEqual(s.debut, j("2026-03-10"))
        XCTAssertEqual(s.mesures.map(\.creneau), [Creneau(jour: 1, seance: .matin, n: 1)])
        XCTAssertEqual(s.version, Tension.version)
        XCTAssertFalse(s.simulation)
    }

    func testScenarioSansSerieLeSoir() throws {
        let st = Stockage(racine: try copieExemples(sansSerie: true))
        guard case .refus(let r) = try Regles.enregistrer(st, maintenant: t("2026-03-10T20:00"), sys: "125", dia: "78", pouls: "")
        else { return XCTFail() }
        XCTAssertEqual(r.motif, .pasLeMatin)
        XCTAssertEqual(r.messages[0], "La première mesure de la série doit être faite le matin, entre 06h00 et 09h59.")
        XCTAssertFalse(FileManager.default.fileExists(atPath: st.fichierSerie.path))
    }

    /// 30 s après la mesure précédente (3 mesures prises, puis saisies à la suite) : enregistrée sans avertissement.
    func testScenarioSaisie30sApres() throws {
        let st = Stockage(racine: try copieExemples())
        guard case .enregistre(let e) = try Regles.enregistrer(st, maintenant: t("2026-03-09T20:12:00"), sys: "125", dia: "78", pouls: "")
        else { return XCTFail() }
        XCTAssertEqual(e.mesure.creneau, Creneau(jour: 1, seance: .soir, n: 3))
        XCTAssertEqual(try st.lireSerie()?.mesures.count, 6)
    }

    /// Série complète laissée par une version précédente (archivage à la mesure suivante) : archivée au lancement.
    func testArchiverSiComplete() throws {
        let racine = try copieExemples()
        let sim = Stockage(racine: racine, simulation: true)
        var s = Serie(debut: j("2026-03-10"), simulation: true)
        for cr in s.restants { s.mesures.append(Mesure(creneau: cr, date: t("2026-03-10T15:00"), sys: 120, dia: 80, pouls: nil)) }
        try sim.ecrireSerie(s)
        XCTAssertNotNil(try Regles.archiverSiComplete(sim, maintenant: t("2026-03-12T21:00")))
        XCTAssertNil(try sim.lireSerie())
        XCTAssertEqual(try sim.seriesCompletes().count, 1)
        XCTAssertNil(try Regles.archiverSiComplete(sim, maintenant: t("2026-03-12T21:00")))
        // Série incomplète : rien ne bouge.
        let st = Stockage(racine: racine)
        XCTAssertNil(try Regles.archiverSiComplete(st, maintenant: t("2026-03-09T20:30")))
        XCTAssertEqual(try st.lireSerie()?.mesures.count, 5)
    }

    func testSansSerieLeMatinNouvelleSerie() throws {
        let st = Stockage(racine: try copieExemples(sansSerie: true))
        guard case .enregistre(let e) = try Regles.enregistrer(st, maintenant: t("2026-03-10T07:00"), sys: "125", dia: "78", pouls: "")
        else { return XCTFail() }
        XCTAssertEqual(e.plan.messages, ["Nouvelle série : jour 1 = 10/03/2026"])
        XCTAssertEqual(try st.lireSerie()?.debut, j("2026-03-10"))
    }

    /// Simulation : pas de contrôle horaire ; série complète archivée « terminee » dès la 18e mesure.
    func testSimulationEtSerieComplete() throws {
        let racine = try copieExemples()
        let st = Stockage(racine: racine, simulation: true)
        XCTAssertEqual(st.dossier.lastPathComponent, "simulation")
        let now = t("2026-03-10T15:00")       // hors des fenêtres
        for k in 0..<18 {
            guard case .enregistre(let e) = try Regles.enregistrer(st, maintenant: now, sys: "\(120 + k)", dia: "80", pouls: "")
            else { return XCTFail("mesure \(k + 1)") }
            XCTAssertEqual(e.complete, k == 17)
            XCTAssertEqual(e.archives.map(\.lastPathComponent),
                           k == 17 ? ["serie-2026-03-10-terminee-20260310-150000.json"] : [])
        }
        XCTAssertNil(try st.lireSerie())
        XCTAssertEqual(try st.derniereComplete()?.mesures.count, 18)
        XCTAssertEqual(try st.derniereComplete()?.simulation, true)
        XCTAssertEqual(try st.seriesCompletes().count, 1)
        guard case .enregistre(let e) = try Regles.enregistrer(st, maintenant: now, sys: "130", dia: "80", pouls: "")
        else { return XCTFail() }
        XCTAssertTrue(e.plan.nouvelleSerie)
        XCTAssertTrue(e.archives.isEmpty)
        XCTAssertEqual(try st.lireSerie()?.mesures.count, 1)
        XCTAssertEqual(try st.seriesCompletes().count, 1)
        // La vraie série n'a pas bougé.
        XCTAssertEqual(try Stockage(racine: racine).lireSerie()?.mesures.count, 5)
    }

    // MARK: format écrit (§ 4), droits, remise à zéro

    func testFormatEcrit() throws {
        let racine = try copieExemples()
        let st = Stockage(racine: racine)
        _ = try Regles.enregistrer(st, maintenant: t("2026-03-09T20:30"), sys: "125", dia: "78", pouls: "")
        try st.ecrireIdentite(nom: "dupont", prenom: "jérôme", naissance: j("1958-03-21"), le: t("2026-03-09T20:31"))
        let brut = try Data(contentsOf: st.fichierSerie)
        let o = try XCTUnwrap(JSONSerialization.jsonObject(with: brut) as? [String: Any])
        XCTAssertEqual(Set(o.keys), ["version", "debut", "simulation", "etat", "mesures"])
        XCTAssertEqual(o["etat"] as? String, "en cours")
        XCTAssertEqual(o["debut"] as? String, "2026-03-09")
        XCTAssertTrue((o["simulation"] as? NSNumber).map { CFGetTypeID($0) == CFBooleanGetTypeID() } ?? false)
        let ms = try XCTUnwrap(o["mesures"] as? [[String: Any]])
        let dateISO = try NSRegularExpression(pattern: #"^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}$"#)
        for m in ms {
            XCTAssertEqual(Set(m.keys), ["jour", "seance", "n", "date", "sys", "dia", "pouls"])
            let d = try XCTUnwrap(m["date"] as? String)
            XCTAssertNotNil(dateISO.firstMatch(in: d, range: NSRange(d.startIndex..., in: d)), d)
            XCTAssertTrue(m["sys"] is Int && m["dia"] is Int && m["jour"] is Int && m["n"] is Int)
        }
        XCTAssertTrue(ms.last?["pouls"] is NSNull, "pouls absent écrit à null")
        let texte = String(decoding: brut, as: UTF8.self)
        XCTAssertTrue(texte.contains("\"pouls\" : null"))
        XCTAssertFalse(texte.contains("\\/"))
        let ident = String(decoding: try Data(contentsOf: st.fichierIdentite), as: UTF8.self)
        XCTAssertTrue(ident.contains("\"JÉRÔME\""), "accents non échappés")
        let oi = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(ident.utf8)) as? [String: Any])
        XCTAssertEqual(Set(oi.keys), ["nom", "prenom", "naissance", "date"])
        XCTAssertEqual(oi["date"] as? String, "2026-03-09T20:31:00")
        // Droits
        func droits(_ u: URL) throws -> Int {
            (try FileManager.default.attributesOfItem(atPath: u.path)[.posixPermissions] as! NSNumber).intValue
        }
        XCTAssertEqual(try droits(st.fichierSerie), 0o600)
        XCTAssertEqual(try droits(st.fichierIdentite), 0o600)
        XCTAssertEqual(try droits(racine), 0o700)
        XCTAssertEqual(try droits(st.dossierArchives), 0o700)
        XCTAssertFalse(noms(racine).contains { $0.hasSuffix(".tmp") })
        // Relecture identique
        XCTAssertEqual(try st.lireSerie()?.mesures.count, 6)
        let arch = try st.archiver(try XCTUnwrap(st.lireSerie()), etat: .abandonnee, le: t("2026-03-10T22:00"))
        XCTAssertEqual(try droits(arch), 0o600)
        XCTAssertThrowsError(try Stockage(racine: racine).archiver(Serie(debut: j("2026-03-09")), etat: .abandonnee,
                                                                  le: t("2026-03-10T22:00")), "jamais d'écrasement d'archive")
    }

    func testRemiseAZero() throws {
        let racine = try copieExemples()
        let st = Stockage(racine: racine)
        let effacee = try st.effacerSerieEnCours()
        XCTAssertEqual(effacee?.mesures.count, 5)
        XCTAssertNil(try st.lireSerie())
        XCTAssertEqual(noms(st.dossierArchives).count, 3, "archives jamais touchées")
        XCTAssertNil(try st.effacerSerieEnCours())
        // Sans série en cours : le rapport porte sur la dernière série terminée.
        XCTAssertEqual(try st.derniereComplete()?.debut, j("2026-02-09"))
    }

    func testErreurLisible() throws {
        let racine = try copieExemples()
        try Data(#"{"version":"1.6.0","debut":"2026-13-01","simulation":false,"etat":"en cours","mesures":[]}"#.utf8)
            .write(to: racine.appendingPathComponent("serie-en-cours.json"))
        XCTAssertThrowsError(try Stockage(racine: racine).lireSerie()) { e in
            XCTAssertTrue((e as? LocalizedError)?.errorDescription?.contains("serie-en-cours.json") ?? false)
            XCTAssertTrue((e as? LocalizedError)?.errorDescription?.contains("2026-13-01") ?? false)
        }
    }

    // MARK: arguments

    func testArguments() {
        let a = ArgumentsLancement.analyser(["-NSDocumentRevisionsDebugMode", "YES", "--dossier", "/tmp/essai",
                                             "--maintenant", "2026-02-09T07:10"])
        XCTAssertEqual(a.dossier?.path, "/tmp/essai")
        XCTAssertEqual(a.maintenant, t("2026-02-09T07:10"))
        XCTAssertTrue(a.erreurs.isEmpty)
        let b = ArgumentsLancement.analyser(["--maintenant=2026-03-09T20:12:00", "--dossier=~/x"])
        XCTAssertEqual(b.maintenant?.iso, "2026-03-09T20:12:00")
        XCTAssertEqual(b.dossier?.path, NSHomeDirectory() + "/x")
        let c = ArgumentsLancement.analyser(["--maintenant", "demain", "--dossier"])
        XCTAssertEqual(c.erreurs.count, 2)
        XCTAssertEqual(Horloge(simulee: t("2026-02-09T07:10")).maintenant(), t("2026-02-09T07:10"))
    }

    /// Créneaux élargis (07/12/2026) : matin [06:00, 10:00[, soir [19:00, 23:00[.
    func testCreneauxElargis() throws {
        XCTAssertEqual(Seance.de(t("2026-03-10T05:59")), nil)
        XCTAssertEqual(Seance.de(t("2026-03-10T06:00")), .matin)
        XCTAssertEqual(Seance.de(t("2026-03-10T09:59")), .matin)
        XCTAssertEqual(Seance.de(t("2026-03-10T10:00")), nil)
        XCTAssertEqual(Seance.de(t("2026-03-10T18:59")), nil)
        XCTAssertEqual(Seance.de(t("2026-03-10T22:59")), .soir)
        XCTAssertEqual(Seance.de(t("2026-03-10T23:00")), nil)
        // 22:30 : la 3e mesure du soir du jour 1 est acceptée.
        let st = Stockage(racine: try copieExemples())
        guard case .enregistre(let e) = try Regles.enregistrer(st, maintenant: t("2026-03-09T22:30"), sys: "125", dia: "78", pouls: "")
        else { return XCTFail() }
        XCTAssertEqual(e.mesure.creneau, Creneau(jour: 1, seance: .soir, n: 3))
        // Sans série, 06:15 : nouvelle série.
        let st2 = Stockage(racine: try copieExemples(sansSerie: true))
        guard case .enregistre = try Regles.enregistrer(st2, maintenant: t("2026-03-10T06:15"), sys: "125", dia: "78", pouls: "")
        else { return XCTFail() }
    }

    /// Tensiomètre facultatif : fichier à part (600), recopié dans chaque nouvelle série, absent du JSON sinon.
    func testTensiometre() throws {
        let st = Stockage(racine: try copieExemples(sansSerie: true))
        XCTAssertNil(st.lireTensiometre())
        // Série commencée sans tensiomètre : pas de clé « tensiometre ».
        guard case .enregistre = try Regles.enregistrer(st, maintenant: t("2026-03-10T07:00"), sys: "125", dia: "78", pouls: "")
        else { return XCTFail() }
        XCTAssertFalse(String(decoding: try Data(contentsOf: st.fichierSerie), as: UTF8.self).contains("tensiometre"))
        // Renseigné ensuite : recopié dans la série en cours à la mesure suivante.
        let tm = Tensiometre(marque: " OMRON ", modele: "M3 Comfort", emplacement: .bras, cote: .gauche)
        XCTAssertEqual(tm.libelle, "OMRON M3 Comfort · appareil de bras · bras gauche")
        try st.ecrireTensiometre(tm)
        let attrs = try FileManager.default.attributesOfItem(atPath: st.fichierTensiometre.path)
        XCTAssertEqual((attrs[.posixPermissions] as? NSNumber)?.intValue, 0o600)
        XCTAssertEqual(st.lireTensiometre()?.marque, "OMRON")
        guard case .enregistre(let e) = try Regles.enregistrer(st, maintenant: t("2026-03-10T07:02"), sys: "126", dia: "79", pouls: "")
        else { return XCTFail() }
        XCTAssertEqual(e.serie.tensiometre, tm.nettoye)
        XCTAssertEqual(try st.lireSerie()?.tensiometre?.modele, "M3 Comfort")
        // Changement d'appareil : la série en cours garde le sien (mis à jour seulement par l'application).
        try st.ecrireTensiometre(Tensiometre(marque: "Withings", emplacement: .poignet, cote: .droit))
        XCTAssertEqual(st.lireTensiometre()?.libelle, "Withings · appareil de poignet · poignet droit")
        guard case .enregistre(let e2) = try Regles.enregistrer(st, maintenant: t("2026-03-10T07:04"), sys: "126", dia: "79", pouls: "")
        else { return XCTFail() }
        XCTAssertEqual(e2.serie.tensiometre?.marque, "OMRON")
        // Effacé : fichier supprimé.
        try st.ecrireTensiometre(Tensiometre())
        XCTAssertFalse(FileManager.default.fileExists(atPath: st.fichierTensiometre.path))
        // PDF : ligne sous le nom.
        var s = try XCTUnwrap(st.lireSerie())
        s.tensiometre = tm
        let pdf = RapportPDF.serie(s, identite: st.lireIdentite(), pied: PiedDePage(machine: "essai", le: t("2026-03-10T08:00")))
        let texte = try XCTUnwrap(PDFDocument(data: pdf)?.string).replacingOccurrences(of: "\u{00a0}", with: " ")
        XCTAssertTrue(texte.contains("Tensiomètre : OMRON M3 Comfort · appareil de bras · bras gauche"), texte)
    }

    func testCatalogueTensiometres() {
        XCTAssertEqual(Tensiometre.catalogue.map(\.nom), ["Omron", "Microlife", "Withings", "Hartmann", "Beurer"])
        for m in Tensiometre.catalogue {
            XCTAssertTrue((1...11).contains(m.modeles.count), m.nom)
            XCTAssertEqual(Set(m.modeles.map(\.nom)).count, m.modeles.count, m.nom)
        }
        XCTAssertEqual(Tensiometre.marqueConnue(" omron ")?.nom, "Omron")
        XCTAssertNil(Tensiometre.marqueConnue("Terraillon"))
        XCTAssertEqual(Tensiometre.marqueConnue("Omron")?.modeles.first { $0.nom == "RS4" }?.emplacement, .poignet)
        XCTAssertEqual(Tensiometre.marqueConnue("Omron")?.modeles.first { $0.nom == "X7 Smart" }?.emplacement, .bras)
    }
}
