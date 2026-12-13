// RapportSerie.swift : rapport PDF d'une série (pdf_serie de tension.py 1.6.0, spécification § 5).
import Foundation
import CoreGraphics

/// Rapport normal, en simulation ou de démonstration (suffixe du titre, préfixe du nom de fichier).
public enum ModeRapport: Sendable {
    case normal, simulation, demonstration

    var suffixe: String {
        switch self {
        case .normal: return ""
        case .simulation: return " — SIMULATION"
        case .demonstration: return " — DÉMONSTRATION"
        }
    }
    var prefixe: String {
        switch self {
        case .normal: return ""
        case .simulation: return "simulation-"
        case .demonstration: return "demo-"
        }
    }
}

/// Pied de page : « Tension (macOS) 1.0.0 · mini · 07/12/2026 13:20 ».
public struct PiedDePage: Sendable {
    public let machine: String
    public let le: Instant
    public init(machine: String, le: Instant) { self.machine = machine; self.le = le }
    public var texte: String { "Tension (macOS) \(Tension.version) · \(machine) · \(Formats.date(le.jour)) \(Formats.heure(le))" }

    /// Nom court de la machine (comme os.uname().nodename.split(".")[0]).
    public static var machineLocale: String {
        ProcessInfo.processInfo.hostName.split(separator: ".").first.map(String.init) ?? "Mac"
    }
}

public enum RapportPDF {
    public static let titreDocument = "Automesure de la tension"

    static func nouveauDocument(_ pied: PiedDePage) -> MiseEnPage {
        MiseEnPage(titre: titreDocument, createur: "Tension (macOS) \(Tension.version)", pied: pied.texte)
    }

    /// PDF d'une série. `identite` nil : « Nom : (non renseigné) » ; simulation et démonstrations : Identite.fictive.
    public static func serie(_ s: Serie, identite: Identite?, mode: ModeRapport = .normal, pied: PiedDePage) -> Data {
        let mp = nouveauDocument(pied)
        dessinerSerie(mp, s, identite: identite, mode: mode)
        return mp.terminer()
    }

    /// `tension-serie-2026-02-09.pdf` (préfixe simulation- ou demo-).
    public static func nomFichierSerie(_ s: Serie, mode: ModeRapport = .normal) -> String {
        "\(mode.prefixe)tension-serie-\(s.debut.iso).pdf"
    }

    static func nomAffiche(_ i: Identite?) -> String { i?.nomAffiche ?? "(non renseigné)" }

    /// Contenu du rapport d'une série, à partir de la position courante.
    public static func dessinerSerie(_ mp: MiseEnPage, _ s: Serie, identite: Identite?, mode: ModeRapport) {
        let mo = MoyennesSerie(s)
        let fin = s.date(jour: Tension.joursParSerie)
        let t = mo.total
        mp.bandeau("Automesure de la tension\(mode.suffixe)",
                   "Du \(Formats.date(s.debut)) au \(Formats.date(fin)) · règle des 3 : 3 mesures matin et soir pendant "
                   + "3 jours · \(t.n)/\(Tension.mesuresParSerie) mesures")
        mp.espace(8)
        mp.encadreNom(nomAffiche(identite), naissance: Formats.naissance(identite, le: s.debut),
                      tensiometre: s.tensiometre?.libelle ?? "")
        mp.espace(8)
        if mode == .demonstration {
            let c = Palette.texte(.jaune)
            mp.texte([Morceau("Démonstration :", gras: true, taille: 9, couleur: c),
                      Morceau(" valeurs inventées, jamais enregistrées.", taille: 9, couleur: c)])
            mp.espace(6)
        }
        let verdict = t.niveau == .gris ? "Pas de mesure" : "Moyenne \(t.niveau.verdict) de 135/85 mmHg"
        mp.encadreNiveau(t.niveau, titre: "Moyenne totale : \(Formats.tension(t.sys, t.dia)) mmHg", lignes: [
            [Morceau(verdict, gras: true, taille: 9), Morceau(" · pouls moyen \(Formats.nombre(t.pouls)) /min", taille: 9)]])

        mp.titreSection("Moyennes")
        var lignes: [[String]] = [], couleurs: [MiseEnPage.Couleur] = []
        for j in 1...Tension.joursParSerie {
            let a = mo.seance(jour: j, .matin), b = mo.seance(jour: j, .soir), c = mo.jour(j)
            let i = lignes.count
            lignes.append(["Jour \(j) (\(Formats.jourSemaine(s.date(jour: j))))", Formats.tension(a.sys, a.dia),
                           Formats.tension(b.sys, b.dia), Formats.tension(c.sys, c.dia), Formats.nombre(c.pouls)])
            couleurs += [.init(i, 1, a.niveau), .init(i, 2, b.niveau), .init(i, 3, c.niveau)]
        }
        let i = lignes.count
        lignes.append(["3 jours", Formats.tension(mo.matin.sys, mo.matin.dia), Formats.tension(mo.soir.sys, mo.soir.dia),
                       Formats.tension(t.sys, t.dia), Formats.nombre(t.pouls)])
        couleurs += [.init(i, 1, mo.matin.niveau), .init(i, 2, mo.soir.niveau), .init(i, 3, t.niveau)]
        mp.tableau(entete: ["", "Matin", "Soir", "Journée", "Pouls"], lignes: lignes, largeursMM: [44, 34, 34, 34, 24],
                   couleurs: couleurs, grasDerniere: true)

        mp.titreSection("Toutes les mesures")
        lignes = []; couleurs = []
        for cr in Creneau.tous {
            if let m = s.mesure(cr) {
                couleurs.append(.init(lignes.count, 4, Niveau(sys: m.sys, dia: m.dia)))
                lignes.append(["\(cr.jour)", cr.seance.rawValue, "\(cr.n)", Formats.jourMoisHeure(m.date),
                               "\(m.sys) / \(m.dia)", Formats.nombre(m.pouls)])
            } else {
                lignes.append(["\(cr.jour)", cr.seance.rawValue, "\(cr.n)", "non faite", "", ""])
            }
        }
        mp.tableau(entete: ["Jour", "Séance", "N°", "Heure", "Sys / Dia", "Pouls"], lignes: lignes,
                   largeursMM: [18, 24, 14, 40, 40, 24], couleurs: couleurs)
        mp.espace(8)
        legende(mp, mode: mode)
    }

    /// Légende des niveaux et rappel du seuil.
    static func legende(_ mp: MiseEnPage, mode: ModeRapport = .normal) {
        let fin: String
        switch mode {
        case .normal: fin = "Ce relevé n'est pas un diagnostic : à montrer au médecin, avec toutes les mesures."
        case .simulation: fin = "Ceci est une SIMULATION : série d'essai, à ne pas montrer au médecin."
        case .demonstration: fin = "Démonstration : valeurs inventées, à ne pas montrer au médecin."
        }
        func carre(_ n: Niveau) -> Morceau { Morceau("■", taille: 9, couleur: Palette.texte(n), police: "Menlo-Regular") }
        mp.texte([carre(.vert), Morceau(" sous 130/80\u{00a0} ", taille: 9, couleur: Palette.texte(.vert)),
                  carre(.jaune), Morceau(" 130-134 / 80-84\u{00a0} ", taille: 9, couleur: Palette.texte(.jaune)),
                  carre(.rouge), Morceau(" 135/85 et plus", taille: 9, couleur: Palette.texte(.rouge)),
                  Morceau("\nSeuil de l'automesure (HAS, SFHTA) : moyenne ≥ 135/85 mmHg. " + fin, taille: 9)])
    }
}
