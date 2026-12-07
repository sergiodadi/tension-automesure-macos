// AppModele.swift : état de l'application autour de TensionCore (thread principal uniquement).
import SwiftUI
import TensionCore

/// Message affiché après une action (enregistrement, refus…).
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
    /// Mode simulation (bascule visible à l'étape 5).
    var simulation = false { didSet { retour = nil; rafraichir() } }

    private(set) var stockage: Stockage
    private(set) var identite: Identite?
    private(set) var reglages = Reglages()
    private(set) var serie: Serie?
    private(set) var preparation: Preparation?
    /// Heure réelle (ou simulée par --maintenant) au dernier rafraîchissement.
    private(set) var maintenant: Instant
    /// Heure de la mesure saisie : suit l'heure actuelle tant qu'elle n'a pas été modifiée.
    private(set) var heureMesure: Instant
    private(set) var heureSuitMaintenant = true
    var retour: Retour?
    var erreur: String?
    /// Fiche d'identité demandée (premier lancement).
    var demandeIdentite = false

    init(arguments a: ArgumentsLancement) {
        racine = a.dossier ?? Stockage.racineParDefaut
        horloge = Horloge(simulee: a.maintenant)
        dossierEssai = a.dossier != nil
        erreursArguments = a.erreurs
        stockage = Stockage(racine: racine)
        let now = horloge.maintenant()
        maintenant = now
        heureMesure = AppModele.alaMinute(now)
        rafraichir()
        demandeIdentite = !(identite?.complete ?? false)
    }

    var heureSimulee: Bool { horloge.simulee != nil }
    var fenetres: Fenetres { reglages.fenetres }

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

    static func alaMinute(_ t: Instant) -> Instant { t.ajoutant(secondes: -t.seconde) }

    /// Relit les fichiers et recalcule la prochaine mesure pour l'heure de la mesure.
    func rafraichir() {
        maintenant = horloge.maintenant()
        if heureSuitMaintenant { heureMesure = AppModele.alaMinute(maintenant) }
        stockage = Stockage(racine: racine, simulation: simulation)
        identite = stockage.lireIdentite()
        do {
            reglages = try stockage.lireReglages()
            serie = try stockage.lireSerie()
            erreur = nil
        } catch {
            serie = nil; preparation = nil
            erreur = message(error)
            return
        }
        preparation = Regles.preparer(serie: serie, heure: heureMesure, maintenant: maintenant,
                                      fenetres: fenetres, simulation: simulation)
    }

    /// Heure de la mesure modifiée par l'utilisateur (nil : revenir à l'heure actuelle).
    func choisirHeure(_ t: Instant?) {
        if let t {
            heureMesure = AppModele.alaMinute(t)
            heureSuitMaintenant = false
        } else {
            heureSuitMaintenant = true
        }
        rafraichir()
    }

    /// Enregistre la mesure saisie. Renvoie true si elle a été enregistrée (champs à vider).
    func enregistrer(sys: String, dia: String, pouls: String) -> Bool {
        guard !identiteManquante else { return false }
        rafraichir()
        var ok = false
        do {
            switch try Regles.enregistrer(stockage, heure: heureMesure, maintenant: maintenant, fenetres: fenetres,
                                          sys: sys, dia: dia, pouls: pouls) {
            case .refus(let r):
                retour = Retour(ton: r.motif == .tropTot ? .attention : .erreur, lignes: r.messages)
            case .saisieRefusee(_, let f):
                retour = Retour(ton: .erreur, lignes: [f.description])
            case .enregistre(let e):
                ok = true
                retour = retourEnregistrement(e)
                // Mesures recopiées d'un papier : la suivante est proposée une minute plus tard.
                if !heureSuitMaintenant {
                    heureMesure = min(heureMesure.ajoutant(secondes: 60), AppModele.alaMinute(maintenant))
                }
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
                                                      "La nouvelle série commencera par une mesure du matin, \(Formats.fenetre(.matin, fenetres))."])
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
            l.append("Série terminée. Moyenne totale \(Formats.tension(t.sys, t.dia, separateur: "/")) : "
                     + "\(t.niveau.verdict) de 135/85. À montrer au médecin avec le relevé complet.")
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

    /// Enregistre les créneaux ; renvoie les fautes, nil si enregistrés.
    func enregistrerFenetres(_ f: Fenetres) -> FautesSaisie? {
        if !f.fautes.isEmpty { return FautesSaisie(fautes: f.fautes) }
        do {
            var r = reglages
            r.fenetres = f
            try stockage.ecrireReglages(r)
        } catch {
            return FautesSaisie(fautes: [message(error)])
        }
        rafraichir()
        return nil
    }

    /// « Date de naissance : 21/03/1958 · Âge : 67 ans » (âge à aujourd'hui).
    var naissanceTexte: String { Formats.naissance(identite, le: maintenant.jour) }

    private func message(_ e: Error) -> String { (e as? LocalizedError)?.errorDescription ?? e.localizedDescription }
}

/// Conversion entre Instant (heure locale naïve) et Date pour les sélecteurs SwiftUI.
extension Instant {
    var date: Date {
        Calendar.current.date(from: DateComponents(year: jour.annee, month: jour.mois, day: jour.jour,
                                                   hour: heure, minute: minute, second: seconde)) ?? Date()
    }
    init(date: Date) { self = Instant.maintenant(date) }
}
