// RapportStatistiques.swift : PDF des statistiques (pdf_stats et _pdf_graphique de tension.py 1.6.0, § 5).
import Foundation
import CoreGraphics

extension RapportPDF {
    /// PDF des statistiques des séries complètes (`series` non vide, triées par début). Âge à `pied.le`.
    /// `derniere` : série ajoutée sur une nouvelle page (démonstration complète).
    public static func statistiques(_ series: [Serie], identite: Identite?, mode: ModeRapport = .normal, pied: PiedDePage,
                                    puisSerie derniere: Serie? = nil) -> Data {
        let mp = nouveauDocument(pied)
        dessinerStatistiques(mp, Statistiques(series), identite: identite, mode: mode, aujourdhui: pied.le.jour)
        if let derniere {
            mp.nouvellePage()
            dessinerSerie(mp, derniere, identite: identite, mode: mode)
        }
        return mp.terminer()
    }

    /// `tension-statistiques-2026-12-07.pdf` (préfixe simulation- ou demo-).
    public static func nomFichierStatistiques(le jour: Jour, mode: ModeRapport = .normal) -> String {
        "\(mode.prefixe)tension-statistiques-\(jour.iso).pdf"
    }

    static func tension(_ t: (sys: Double?, dia: Double?)) -> String { Formats.tension(t.sys, t.dia) }

    public static func dessinerStatistiques(_ mp: MiseEnPage, _ st: Statistiques, identite: Identite?, mode: ModeRapport,
                                            aujourdhui: Jour) {
        guard let premiere = st.series.first, let derniere = st.derniere else { return }
        let g = st.global
        let n = st.series.count
        mp.bandeau("Tension : statistiques\(mode.suffixe)",
                   "\(n) série(s) complète(s) de 18 mesures · \(g.n) mesures · du \(Formats.date(premiere.debut)) "
                   + "au \(Formats.date(derniere.serie.date(jour: Tension.joursParSerie)))")   // dernier jour de la dernière série
        mp.espace(8)
        // Tensiomètre de la dernière série.
        mp.encadreNom(nomAffiche(identite), naissance: Formats.naissance(identite, le: aujourdhui),
                      tensiometre: derniere.serie.tensiometre?.libelle ?? "")
        mp.espace(8)
        if mode == .demonstration {
            let c = Palette.texte(.jaune)
            mp.texte([Morceau("Démonstration :", gras: true, taille: 9, couleur: c),
                      Morceau(" séries et mesures inventées, jamais enregistrées.", taille: 9, couleur: c)])
            mp.espace(6)
        }
        let d = derniere.agregat
        mp.encadreNiveau(g.niveau, titre: "Moyenne générale : \(Formats.tension(g.sys, g.dia)) mmHg", lignes: [[Morceau(
            "Dernière série \(Formats.tension(d.sys, d.dia, separateur: "/")) · séries ≥ 135/85 : \(st.auDessus)/\(n) · "
            + "pouls moyen \(Formats.nombre(g.pouls)) · matins \(Formats.tension(g.matin.sys, g.matin.dia, separateur: "/")) · "
            + "soirs \(Formats.tension(g.soir.sys, g.soir.dia, separateur: "/"))", taille: 9)]])
        if n > 1 {
            mp.titreSection("Évolution")
            graphique(mp, st.parSerie)
        }

        func tableau<K>(_ titre: String, _ lignes: [Statistiques.Ligne<K>], _ libelle: (K) -> String) {
            var L: [[String]] = [], C: [MiseEnPage.Couleur] = []
            for l in lignes {
                let a = l.agregat, i = L.count
                L.append([libelle(l.cle), "\(l.nombreSeries)", tension(a.matin), tension(a.soir), Formats.tension(a.sys, a.dia),
                          Formats.nombre(a.pouls), "\(a.min?.sys ?? 0) – \(a.max?.sys ?? 0)"])
                C += [.init(i, 2, Niveau(sys: a.matin.sys, dia: a.matin.dia)), .init(i, 3, Niveau(sys: a.soir.sys, dia: a.soir.dia)),
                      .init(i, 4, a.niveau)]
            }
            mp.titreSection(titre)
            mp.tableau(entete: ["", "Séries", "Matin", "Soir", "Moyenne", "Pouls", "Min – max sys"], lignes: L,
                       largeursMM: [34, 14, 28, 28, 28, 16, 28], couleurs: C)
        }
        tableau("Par année", st.parAn) { "\($0)" }
        tableau("Par mois", st.parMois) { Formats.moisAnnee($0) }

        var L: [[String]] = [], C: [MiseEnPage.Couleur] = []
        for p in st.parSerie {
            let a = p.agregat, i = L.count
            L.append([Formats.date(p.serie.debut), tension(a.matin), tension(a.soir), Formats.tension(a.sys, a.dia), Formats.nombre(a.pouls)])
            C += [.init(i, 1, Niveau(sys: a.matin.sys, dia: a.matin.dia)), .init(i, 2, Niveau(sys: a.soir.sys, dia: a.soir.dia)),
                  .init(i, 3, a.niveau)]
        }
        mp.titreSection("Par série")
        mp.tableau(entete: ["Début", "Matin", "Soir", "Moyenne", "Pouls"], lignes: L, largeursMM: [34, 34, 34, 34, 24], couleurs: C)
        mp.espace(8)
        legende(mp, mode: mode)
    }

    /// Graduations « rondes » (pas de 1, 2 ou 5 × 10^k, environ 5 intervalles), comme reportlab.
    static func graduations(_ lo: Double, _ hi: Double) -> [Double] {
        let brut = (hi - lo) / 5
        let p = pow(10, floor(log10(brut)))
        let pas = [1.0, 2, 5, 10].map { $0 * p }.first { $0 >= brut } ?? 10 * p
        var v = ceil(lo / pas) * pas, res: [Double] = []
        while v <= hi + 1e-9 { res.append(v); v += pas }
        return res
    }

    /// Courbes systolique et diastolique moyennes par série (180 × 62 mm), seuils 135 et 85 en pointillés rouges.
    static func graphique(_ mp: MiseEnPage, _ ps: [Statistiques.ParSerie]) {
        let mm = MiseEnPage.mm
        let W = 180 * mm, H = 62 * mm
        mp.reserver(H)
        let ox = mp.gauche + mp.retrait, haut = mp.y
        // Zone du tracé (reportlab : x = 30, y = 20, largeur W − 45, hauteur H − 35, depuis le bas du dessin).
        let px = ox + 30, pw = W - 45, ph = H - 35
        let bas = haut + H - 20
        let sys = ps.map { $0.agregat.sys ?? 0 }, dia = ps.map { $0.agregat.dia ?? 0 }
        let lo = min((dia.min() ?? 70) - 5, 70), hi = max((sys.max() ?? 145) + 5, 145)
        func Y(_ v: Double) -> CGFloat { bas - CGFloat((v - lo) / (hi - lo)) * ph }
        let n = ps.count
        func X(_ i: Int) -> CGFloat { px + CGFloat((Double(i) + 0.5) / Double(n)) * pw }
        let noir = Palette.couleur("#000000")

        mp.ligne([Morceau("Systolique (foncé) et diastolique (clair) moyennes par série — seuils en rouge", taille: 7.5,
                          couleur: Palette.legendeGraphique)], x: px, base: haut + 10)
        // Axes
        mp.chemin([CGPoint(x: px, y: bas - ph), CGPoint(x: px, y: bas)], noir, epaisseur: 1)
        mp.chemin([CGPoint(x: px, y: bas), CGPoint(x: px + pw, y: bas)], noir, epaisseur: 1)
        for v in graduations(lo, hi) {
            let y = Y(v)
            mp.chemin([CGPoint(x: px - 5, y: y), CGPoint(x: px, y: y)], noir, epaisseur: 1)
            mp.ligne([Morceau(Formats.nombre(v), taille: 7, couleur: noir)], x: px - 7, base: y + 2.5, alignement: .droite)
        }
        for (i, p) in ps.enumerated() {
            let x = X(i)
            mp.chemin([CGPoint(x: x, y: bas), CGPoint(x: x, y: bas + 5)], noir, epaisseur: 1)
            mp.ligne([Morceau(Formats.moisCourt(p.serie.debut), taille: 7, couleur: noir)], x: x, base: bas + 13, alignement: .centre)
        }
        // Seuils
        let rouge = Palette.texte(.rouge)
        for (seuil, lab) in [(Double(Tension.seuilSys), "135"), (Double(Tension.seuilDia), "85")] {
            let y = Y(seuil)
            mp.chemin([CGPoint(x: px, y: y), CGPoint(x: px + pw, y: y)], rouge, epaisseur: 0.8, pointilles: [3, 2])
            mp.ligne([Morceau(lab, taille: 7, couleur: rouge)], x: px + pw + 2, base: y + 3)
        }
        // Courbes
        for (valeurs, c) in [(sys, Palette.couleur("#2f5d8a")), (dia, Palette.couleur("#7a9cc6"))] {
            let pts = valeurs.enumerated().map { CGPoint(x: X($0.offset), y: Y($0.element)) }
            mp.chemin(pts, c, epaisseur: 1.5)
            for p in pts { mp.disque(p, rayon: 1.5, c) }
        }
        mp.y += H
    }
}
