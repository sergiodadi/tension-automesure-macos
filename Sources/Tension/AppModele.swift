// AppModele.swift : état de l'application autour de TensionCore (thread principal uniquement).
import SwiftUI
import TensionCore

/// Message affiché après une action (enregistrement, refus…).
/// Rapport PDF prêt à afficher, enregistrer ou imprimer.
struct Rapport: Identifiable {
    let id = UUID()
    let titre: String
    let nomFichier: String
    let donnees: Data
}

struct Retour: Equatable {
    enum Ton { case succes, info, attention, erreur }
    var ton: Ton
    var lignes: [String]
    /// Niveau de la mesure enregistrée (couleur de la ligne « Enregistré »).
    var niveau: Niveau? = nil
}

@MainActor @Observable
final class AppModele {
    let racine: URL
    let horloge: Horloge
    /// --dossier donné (essais) : affiché dans la fenêtre.
    let dossierEssai: Bool
    /// Erreurs des arguments de lancement.
    let erreursArguments: [String]
    /// Mode simulation : dossier simulation/, sans contrôle des heures ni identité obligatoire.
    /// Jamais conservé d'un lancement à l'autre.
    /// (Bascules désactivées pendant une demande de remise à zéro ; la remise à zéro vérifie de toute façon le mode.)
    /// Première activation sur une simulation vide : une série d'exemple complète y est archivée.
    var simulation = false {
        didSet {
            retour = nil
            if simulation {
                let st = Stockage(racine: racine, simulation: true)
                do { try Regles.exempleSimulationSiVide(st, aujourdhui: horloge.aujourdhui()) }
                catch { retour = Retour(ton: .erreur, lignes: ["Série d'exemple non créée : \(message(error))"]) }
            }
            rafraichir()
        }
    }
    /// Remise à zéro demandée (menu Fichier) : mode et série visés, figés jusqu'à la confirmation.
    var demandeRAZ: DemandeRAZ?

    struct DemandeRAZ: Equatable {
        let simulation: Bool
        let serie: Serie
    }

    private(set) var stockage: Stockage
    private(set) var identite: Identite?
    /// Identité affichée (en-tête, statistiques, PDF) : identité de test en simulation, jamais la vraie.
    var identiteAffichee: Identite? { simulation ? .fictive : identite }
    /// Tensiomètre renseigné (facultatif).
    private(set) var tensiometre: Tensiometre?
    private(set) var serie: Serie?
    private(set) var preparation: Preparation?
    /// Série du rapport PDF (série en cours complète, sinon dernière terminée), nil s'il n'y en a pas.
    private(set) var serieRapport: Serie?
    /// Statistiques des séries complètes (nil s'il n'y en a pas) ; erreur de lecture des archives.
    private(set) var statistiques: Statistiques?
    private(set) var erreurStatistiques: String?
    /// Dernier rapport produit (fenêtre « Rapport »).
    var rapport: Rapport?
    /// Heure réelle (ou simulée par --maintenant) au dernier rafraîchissement.
    private(set) var maintenant: Instant
    var retour: Retour?
    var erreur: String?
    /// Feuille affichée sur la fenêtre principale (conseils, identité).
    var feuille: Feuille?
    /// Identité à demander après les conseils du démarrage.
    private var identiteApres = false

    enum Feuille: String, Identifiable {
        case conseils, identite
        var id: String { rawValue }
    }

    /// Clé UserDefaults : afficher « Bien mesurer sa tension » au démarrage (vrai par défaut).
    static let cleConseils = "conseilsAuDemarrage"

    init(arguments a: ArgumentsLancement) {
        racine = a.dossier ?? Stockage.racineParDefaut
        horloge = Horloge(simulee: a.maintenant)
        dossierEssai = a.dossier != nil
        erreursArguments = a.erreurs
        stockage = Stockage(racine: racine)
        maintenant = horloge.maintenant()
        rafraichir()
        UserDefaults.standard.register(defaults: [AppModele.cleConseils: true])
        let conseils = UserDefaults.standard.bool(forKey: AppModele.cleConseils)
        let identite = !(identite?.complete ?? false)
        feuille = conseils ? .conseils : (identite ? .identite : nil)
        identiteApres = conseils && identite
    }

    /// Feuille fermée : après les conseils du démarrage, la fiche d'identité si elle manque.
    func feuilleFermee() {
        guard identiteApres else { return }
        identiteApres = false
        if !(identite?.complete ?? false) { feuille = .identite }
    }

    var heureSimulee: Bool { horloge.simulee != nil }

    /// Nom, prénom et date de naissance obligatoires pour mesurer (hors simulation).
    var identiteManquante: Bool { !simulation && !(identite?.complete ?? false) }

    var peutMesurer: Bool {
        guard !identiteManquante, erreur == nil, case .pret = preparation else { return false }
        return true
    }

    /// Série à archiver comme abandonnée (séance manquée hors du matin), si c'est le cas.
    var serieAAbandonner: Serie? {
        if identiteManquante { return nil }
        if case .refus(let r) = preparation { return r.aAbandonner }
        return nil
    }

    /// Relit les fichiers et recalcule la prochaine mesure pour l'heure actuelle.
    func rafraichir() {
        maintenant = horloge.maintenant()
        stockage = Stockage(racine: racine, simulation: simulation)
        identite = stockage.lireIdentite()
        tensiometre = stockage.lireTensiometre()
        do {
            try Regles.archiverSiComplete(stockage, maintenant: maintenant)
            serie = try stockage.lireSerie()
            erreur = nil
            serieRapport = try? stockage.derniereComplete()
            do {
                let ss = try stockage.seriesCompletes()
                statistiques = ss.isEmpty ? nil : Statistiques(ss)
                erreurStatistiques = nil
            } catch {
                statistiques = nil
                erreurStatistiques = message(error)
            }
        } catch {
            serie = nil; preparation = nil
            erreur = message(error)
            return
        }
        preparation = Regles.preparer(serie: serie, maintenant: maintenant, simulation: simulation)
    }

    /// Pourquoi le rapport PDF n'est pas disponible (nil s'il l'est).
    var rapportIndisponible: String? {
        if serieRapport == nil {
            return serie == nil ? "Aucune série terminée : le rapport sera disponible à la fin d'une série."
                                : "Le rapport sera disponible quand la série en cours sera complète (18 mesures)."
        }
        if identiteManquante { return "Nom, prénom et date de naissance nécessaires pour le rapport (Réglages)." }
        return nil
    }

    /// Produit le rapport PDF de la série (série en cours complète, sinon dernière série terminée).
    @discardableResult
    func preparerRapport() -> Bool {
        rafraichir()
        guard rapportIndisponible == nil, let s = serieRapport else { return false }
        rapportSerie(s)
        return true
    }

    private var pied: PiedDePage { PiedDePage(machine: PiedDePage.machineLocale, le: horloge.maintenant()) }

    private func rapportSerie(_ s: Serie) {
        let mode: ModeRapport = simulation ? .simulation : .normal
        rapport = Rapport(titre: "Série du \(Formats.date(s.debut))\(simulation ? " (simulation)" : "")",
                          nomFichier: RapportPDF.nomFichierSerie(s, mode: mode),
                          donnees: RapportPDF.serie(s, identite: identiteAffichee, mode: mode, pied: pied))
    }

    // MARK: archives

    /// Séries archivées (terminées et abandonnées), la plus récente en premier.
    func archives() -> (liste: [SerieArchivee], erreur: String?) {
        do { return (try stockage.archives().reversed(), nil) } catch { return ([], message(error)) }
    }

    /// Pourquoi le rapport d'une archive n'est pas disponible (nil s'il l'est).
    func rapportArchiveIndisponible(_ a: SerieArchivee) -> String? {
        if a.serie.etat != .terminee || !a.serie.complete { return "Rapport PDF seulement pour une série terminée (18 mesures)." }
        if identiteManquante { return "Nom, prénom et date de naissance nécessaires pour le rapport (Réglages)." }
        return nil
    }

    @discardableResult
    func preparerRapport(archive a: SerieArchivee) -> Bool {
        guard rapportArchiveIndisponible(a) == nil else { return false }
        rapportSerie(a.serie)
        return true
    }

    // MARK: démonstrations (rien n'est enregistré)

    /// Démonstration : 18 mesures inventées, rapport PDF.
    func demonstration() {
        let s = Demonstration.serie(aujourdhui: horloge.aujourdhui())
        rapport = Rapport(titre: "Démonstration (valeurs inventées)", nomFichier: RapportPDF.nomFichierSerie(s, mode: .demonstration),
                          donnees: RapportPDF.serie(s, identite: .fictive, mode: .demonstration, pied: pied))
    }

    /// Démonstration complète : 18 mois de séries inventées, statistiques puis dernière série.
    func demonstrationComplete() {
        let ss = Demonstration.complete(aujourdhui: horloge.aujourdhui())
        rapport = Rapport(titre: "Démonstration complète (\(ss.count) séries inventées)",
                          nomFichier: RapportPDF.nomFichierStatistiques(le: horloge.aujourdhui(), mode: .demonstration),
                          donnees: RapportPDF.statistiques(ss, identite: .fictive, mode: .demonstration, pied: pied,
                                                           puisSerie: ss.last))
    }

    // MARK: remise à zéro

    /// Demande de remise à zéro de la série en cours du mode actuel (confirmation dans la fenêtre principale).
    func demanderRAZ() {
        rafraichir()
        guard let s = serie else {
            retour = Retour(ton: .info, lignes: ["Pas de série \(simulation ? "de simulation " : "")en cours : rien à effacer."])
            return
        }
        demandeRAZ = DemandeRAZ(simulation: simulation, serie: s)
    }

    /// Remise à zéro confirmée : efface définitivement la série visée par la demande, seulement si
    /// c'est toujours la série en cours de ce mode (sinon rien n'est effacé).
    func remettreAZero(_ d: DemandeRAZ) {
        demandeRAZ = nil
        let nom = d.simulation ? "de simulation " : ""
        let st = Stockage(racine: racine, simulation: d.simulation)
        do {
            guard try st.lireSerie() == d.serie else {
                retour = Retour(ton: .erreur, lignes: ["Remise à zéro annulée : la série \(nom)a changé depuis la demande. Rien n'a été effacé."])
                rafraichir()
                return
            }
            if let s = try st.effacerSerieEnCours() {
                retour = Retour(ton: .attention, lignes: [
                    "Série \(nom)du \(Formats.date(s.debut)) effacée (\(s.mesures.count) mesure(s)). "
                    + "La prochaine mesure commencera une nouvelle série le matin."])
            } else {
                retour = Retour(ton: .info, lignes: ["Pas de série \(nom)en cours : rien à effacer (les séries archivées ne sont jamais touchées)."])
            }
        } catch {
            retour = Retour(ton: .erreur, lignes: [message(error)])
        }
        rafraichir()
    }

    /// Pourquoi le PDF des statistiques n'est pas disponible (nil s'il l'est).
    var statistiquesIndisponibles: String? {
        if let e = erreurStatistiques { return e }
        if statistiques == nil { return "Aucune série complète : les statistiques portent sur les séries de 18 mesures." }
        if identiteManquante { return "Nom, prénom et date de naissance nécessaires pour le rapport (Réglages)." }
        return nil
    }

    /// Produit le PDF des statistiques (âge à aujourd'hui).
    @discardableResult
    func preparerRapportStatistiques() -> Bool {
        rafraichir()
        guard statistiquesIndisponibles == nil, let st = statistiques else { return false }
        let mode: ModeRapport = simulation ? .simulation : .normal
        let now = horloge.maintenant()
        rapport = Rapport(titre: "Statistiques\(simulation ? " (simulation)" : "")",
                          nomFichier: RapportPDF.nomFichierStatistiques(le: now.jour, mode: mode),
                          donnees: RapportPDF.statistiques(st.series, identite: identiteAffichee, mode: mode,
                                                           pied: PiedDePage(machine: PiedDePage.machineLocale, le: now)))
        return true
    }

    /// Enregistre la mesure saisie, datée de l'heure actuelle. Renvoie true si elle a été enregistrée (champs à vider).
    func enregistrer(sys: String, dia: String, pouls: String) -> Bool {
        guard !identiteManquante else { return false }
        rafraichir()
        var ok = false
        do {
            switch try Regles.enregistrer(stockage, maintenant: maintenant, sys: sys, dia: dia, pouls: pouls) {
            case .refus(let r):
                retour = Retour(ton: r.motif == .seanceManquee ? .erreur : .info, lignes: r.messages)
            case .saisieRefusee(_, let f):
                retour = Retour(ton: .erreur, lignes: [f.description])
            case .enregistre(let e):
                ok = true
                retour = retourEnregistrement(e)
            }
        } catch {
            retour = Retour(ton: .erreur, lignes: [message(error)])
        }
        rafraichir()
        return ok
    }

    /// Séance manquée hors du matin : archive la série « abandonnee » (après confirmation).
    func abandonnerSerie() {
        guard let s = serieAAbandonner else { return }
        do {
            let u = try Regles.abandonner(stockage, s, maintenant: horloge.maintenant())
            retour = Retour(ton: .attention, lignes: ["Série du \(Formats.date(s.debut)) archivée comme abandonnée : \(u.lastPathComponent)",
                                                      "La nouvelle série commencera par une mesure du matin, \(Formats.fenetre(.matin))."])
        } catch {
            retour = Retour(ton: .erreur, lignes: [message(error)])
        }
        rafraichir()
    }

    private func retourEnregistrement(_ e: Enregistrement) -> Retour {
        let m = e.mesure
        var l = e.plan.messages
        l += e.archives.map { "Archivée : \($0.lastPathComponent)" }
        l.append("Enregistré : \(m.sys)/\(m.dia)" + (m.pouls.map { ", pouls \($0)" } ?? "")
                 + " (\(m.creneau.libelle), \(Formats.jourMoisHeure(m.date))).")
        l.append(Formats.reste(e.serie))
        if e.complete {
            let t = MoyennesSerie(e.serie).total
            l.append("Série terminée. Moyenne totale \(Formats.tension(t.sys, t.dia, separateur: "/")) (≈ \(Formats.cmHg(t.sys, t.dia))) : "
                     + "\(t.niveau.verdict) de 135/85. "
                     + (e.serie.simulation ? "Ceci est une SIMULATION : série d'essai, à ne pas montrer au médecin."
                                           : "À montrer au médecin avec le relevé complet."))
        }
        let attention = e.plan.aArchiver.contains { $0.etat == .abandonnee }
        return Retour(ton: attention ? .attention : .succes, lignes: l, niveau: Niveau(sys: m.sys, dia: m.dia))
    }

    /// Enregistre l'identité ; renvoie les fautes, nil si enregistrée.
    func enregistrerIdentite(nom: String, prenom: String, naissance: String) -> FautesSaisie? {
        switch Regles.validerIdentite(nom: nom, prenom: prenom, naissance: naissance, aujourdhui: horloge.aujourdhui()) {
        case .failure(let f): return f
        case .success(let v):
            do {
                try stockage.ecrireIdentite(nom: v.nom, prenom: v.prenom, naissance: v.naissance, le: horloge.maintenant())
            } catch {
                return FautesSaisie(fautes: [message(error)])
            }
            rafraichir()
            return nil
        }
    }

    /// Enregistre le tensiomètre et le recopie dans les séries en cours (vraie et simulation) ; les séries archivées
    /// gardent le leur. Renvoie une erreur, nil si enregistré.
    func enregistrerTensiometre(_ t: Tensiometre) -> String? {
        do {
            try stockage.ecrireTensiometre(t)
            let nouveau = stockage.lireTensiometre()
            for sim in [false, true] {
                let st = Stockage(racine: racine, simulation: sim)
                if var s = try st.lireSerie() {
                    s.tensiometre = nouveau
                    try st.ecrireSerie(s)
                }
            }
        } catch {
            rafraichir()
            return message(error)
        }
        rafraichir()
        return nil
    }

    /// « Date de naissance : 21/03/1958 · Âge : 67 ans » (âge à aujourd'hui).
    var naissanceTexte: String { Formats.naissance(identite, le: maintenant.jour) }
    /// Même chose pour l'identité affichée (identité de test en simulation).
    var naissanceAffichee: String { Formats.naissance(identiteAffichee, le: maintenant.jour) }

    private func message(_ e: Error) -> String { (e as? LocalizedError)?.errorDescription ?? e.localizedDescription }
}
