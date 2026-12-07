// Regles.swift : contrôle de la saisie et enregistrement d'une mesure (valider, saisir, enregistrer de
// tension.py 1.6.0), en deux temps pour l'interface :
//   1. `preparer` (pur, sans écriture) : refus ou plan (créneau, archivages prévus, messages) ; sert aussi à
//      afficher la prochaine mesure ;
//   2. `enregistrer` : contrôle la saisie, puis SEULEMENT si elle est valide, fait les archivages prévus et ajoute
//      la mesure. Une saisie refusée ou annulée ne perd rien.
// Écarts voulus avec tension.py :
//   - les contrôles portent sur l'HEURE DE LA MESURE, saisie (préremplie avec l'heure actuelle), et non sur l'heure
//     de l'enregistrement : on peut noter les mesures sur papier et les saisir plus tard. Refus si cette heure est
//     dans le futur ou avant la mesure précédente ;
//   - plus d'avertissement « moins de 60 s depuis la mesure précédente » (consigne affichée à la place) ;
//   - séance manquée hors du matin : pas d'archivage automatique ; `abandonner` après confirmation ;
//   - créneaux du matin et du soir réglables (Fenetres).
import Foundation
public struct Saisie: Equatable, Sendable {
    public let sys: Int
    public let dia: Int
    public let pouls: Int?

    /// Contrôles de valider() : renvoie toutes les fautes (vide si correct).
    public static func fautes(sys: Int, dia: Int, pouls: Int?) -> [String] {
        var err: [String] = []
        if !(60...260).contains(sys) { err.append("systolique hors de 60-260") }
        if !(30...160).contains(dia) { err.append("diastolique hors de 30-160") }
        if dia >= sys { err.append("la diastolique doit être inférieure à la systolique") }
        if let pouls, !(30...220).contains(pouls) { err.append("pouls hors de 30-220") }
        return err
    }

    /// Lecture des trois champs (pouls facultatif). Échec : liste de toutes les fautes.
    public static func analyser(sys: String, dia: String, pouls: String) -> Result<Saisie, FautesSaisie> {
        func entier(_ t: String, _ nom: String, obligatoire: Bool, _ err: inout [String]) -> Int? {
            let t = t.trimmingCharacters(in: .whitespaces)
            if t.isEmpty {
                if obligatoire { err.append("\(nom) obligatoire") }
                return nil
            }
            guard let v = Int(t) else { err.append("\(nom) : nombre entier attendu"); return nil }
            return v
        }
        var err: [String] = []
        let s = entier(sys, "systolique", obligatoire: true, &err)
        let d = entier(dia, "diastolique", obligatoire: true, &err)
        let p = entier(pouls, "pouls", obligatoire: false, &err)
        if err.isEmpty, let s, let d {
            err = fautes(sys: s, dia: d, pouls: p)
            if err.isEmpty { return .success(Saisie(sys: s, dia: d, pouls: p)) }
        }
        return .failure(FautesSaisie(fautes: err))
    }
}

public struct FautesSaisie: Error, Equatable, Sendable, CustomStringConvertible {
    public let fautes: [String]
    public init(fautes: [String]) { self.fautes = fautes }
    /// « Saisie refusée : systolique hors de 60-260 ; … »
    public var description: String { "Saisie refusée : " + fautes.joined(separator: " ; ") }
}

/// Archivage à faire après une saisie valide.
public struct ArchivagePrevu: Sendable {
    public let serie: Serie
    public let etat: Etat
}

/// Mesure possible à l'heure donnée.
public struct Plan: Sendable {
    /// Série qui recevra la mesure (éventuellement nouvelle, pas encore écrite).
    public let serie: Serie
    public let creneau: Creneau
    public let aArchiver: [ArchivagePrevu]
    /// Informations à afficher (série complète archivée, séance manquée, nouvelle série…).
    public let messages: [String]
    public let nouvelleSerie: Bool
}

public struct Refus: Sendable {
    public enum Motif: Sendable { case futur, anterieure, pasLeMatin, tropTot, seanceManquee }
    public let motif: Motif
    public let messages: [String]
    /// Séance manquée hors du matin : série qui ne peut plus être terminée, à archiver « abandonnee » après
    /// confirmation (`Regles.abandonner`).
    public let aAbandonner: Serie?
}

public enum Preparation: Sendable {
    case pret(Plan)
    case refus(Refus)
}

public enum Resultat: Sendable {
    /// Refus (heure de la mesure) : rien n'a été écrit.
    case refus(Refus)
    /// Saisie invalide : rien n'a été écrit.
    case saisieRefusee(Plan, FautesSaisie)
    case enregistre(Enregistrement)
}

public struct Enregistrement: Sendable {
    public let plan: Plan
    public let mesure: Mesure
    /// Série telle qu'écrite.
    public let serie: Serie
    public let archives: [URL]
    public var complete: Bool { serie.complete }
}

public enum Regles {
    /// Étapes 1 à 3 de enregistrer() pour une mesure faite à `heure` (saisie), `maintenant` étant l'heure réelle.
    /// Aucune écriture. En simulation, aucun contrôle horaire.
    public static func preparer(serie courante: Serie?, heure: Instant, maintenant: Instant,
                                fenetres f: Fenetres, simulation: Bool) -> Preparation {
        var serie = courante
        var aArchiver: [ArchivagePrevu] = []
        var messages: [String] = []
        var nouvelle = false
        let sim = simulation ? " (SIMULATION)" : ""

        if !simulation {
            if heure > maintenant {
                return .refus(Refus(motif: .futur, messages: [
                    "L'heure de la mesure (\(Formats.jourMoisHeure(heure))) est dans le futur : il est \(Formats.jourMoisHeure(maintenant))."],
                    aAbandonner: nil))
            }
            if let prec = courante?.mesures.map(\.date).max(), heure < prec {
                return .refus(Refus(motif: .anterieure, messages: [
                    "L'heure de la mesure (\(Formats.jourMoisHeure(heure))) est avant la mesure précédente (\(Formats.jourMoisHeure(prec)))."],
                    aAbandonner: nil))
            }
        }
        if let s = serie, s.complete {
            messages.append("La série précédente est complète : elle sera archivée et une nouvelle série commence.")
            aArchiver.append(ArchivagePrevu(serie: s, etat: .terminee))
            serie = nil
        }
        if serie == nil {
            if !simulation && f.seance(de: heure) != .matin {
                return .refus(Refus(motif: .pasLeMatin, messages: [
                    "La première mesure de la série doit être faite le matin, \(Formats.fenetre(.matin, f)).",
                    "Mesure de \(Formats.heure(heure)) : la série commencera un matin."], aAbandonner: nil))
            }
            serie = Serie(debut: heure.jour, simulation: simulation)
            nouvelle = true
            messages.append("Nouvelle série : jour 1 = \(Formats.date(heure.jour))\(sim)")
        }
        var s = serie!
        var cr = s.prochain!
        if !simulation {
            let (a, b) = s.bornes(cr, f)
            if heure >= b {
                let manquee = "Séance manquée : \(cr.libelle) devait être faite le \(Formats.jourMois(a.jour)) \(Formats.fenetre(cr.seance, f))."
                if f.seance(de: heure) == .matin {
                    messages.append(manquee)
                    messages.append("La série est abandonnée (archivée) et recommence.")
                    aArchiver.append(ArchivagePrevu(serie: s, etat: .abandonnee))
                    s = Serie(debut: heure.jour)
                    cr = s.prochain!
                    nouvelle = true
                    messages.append("Nouvelle série : jour 1 = \(Formats.date(heure.jour))")
                } else {
                    return .refus(Refus(motif: .seanceManquee, messages: [
                        manquee, "La série ne peut plus être terminée : elle doit être archivée comme abandonnée.",
                        "La nouvelle série commencera par une mesure du matin, \(Formats.fenetre(.matin, f))."],
                        aAbandonner: s))
                }
            } else if heure < a {
                return .refus(Refus(motif: .tropTot, messages: [
                    "Trop tôt : la prochaine mesure (\(cr.libelle)) se fait le \(Formats.jourMois(a.jour)) \(Formats.fenetre(cr.seance, f)).",
                    "Heure de la mesure : \(Formats.jourMoisHeure(heure))."], aAbandonner: nil))
            }
        }
        return .pret(Plan(serie: s, creneau: cr, aArchiver: aArchiver, messages: messages, nouvelleSerie: nouvelle))
    }

    /// Enregistre une mesure saisie (champs texte) faite à `heure` ; `maintenant` : heure réelle (contrôle du futur,
    /// horodatage des archives), par défaut `heure`.
    public static func enregistrer(_ st: Stockage, heure: Instant, maintenant: Instant? = nil, fenetres: Fenetres = .standard,
                                   sys: String, dia: String, pouls: String) throws -> Resultat {
        let now = maintenant ?? heure
        switch preparer(serie: try st.lireSerie(), heure: heure, maintenant: now, fenetres: fenetres, simulation: st.simulation) {
        case .refus(let r):
            return .refus(r)
        case .pret(let plan):
            let saisie: Saisie
            switch Saisie.analyser(sys: sys, dia: dia, pouls: pouls) {
            case .failure(let f): return .saisieRefusee(plan, f)
            case .success(let v): saisie = v
            }
            var archives: [URL] = []
            for a in plan.aArchiver { archives.append(try st.archiver(a.serie, etat: a.etat, le: now)) }
            var serie = plan.serie
            let m = Mesure(creneau: plan.creneau, date: heure, sys: saisie.sys, dia: saisie.dia, pouls: saisie.pouls)
            serie.mesures.append(m)
            try st.ecrireSerie(serie)
            return .enregistre(Enregistrement(plan: plan, mesure: m, serie: serie, archives: archives))
        }
    }

    /// Séance manquée hors du matin, après confirmation : archive la série « abandonnee ».
    @discardableResult
    public static func abandonner(_ st: Stockage, _ serie: Serie, maintenant: Instant) throws -> URL {
        try st.archiver(serie, etat: .abandonnee, le: maintenant)
    }

    /// Contrôle de l'identité saisie (nom, prénom, date de naissance obligatoires).
    public static func validerIdentite(nom: String, prenom: String, naissance: String,
                                       aujourdhui: Jour) -> Result<(nom: String, prenom: String, naissance: Jour), FautesSaisie> {
        var err: [String] = []
        let n = nom.trimmingCharacters(in: .whitespaces), p = prenom.trimmingCharacters(in: .whitespaces)
        if n.isEmpty { err.append("nom obligatoire") }
        if p.isEmpty { err.append("prénom obligatoire") }
        var d: Jour? = nil
        if naissance.trimmingCharacters(in: .whitespaces).isEmpty {
            err.append("date de naissance obligatoire")
        } else {
            switch Formats.lireNaissance(naissance, aujourdhui: aujourdhui) {
            case .success(let j): d = j
            case .failure(let e): err.append("date de naissance : \(e.message)")
            }
        }
        if let d, err.isEmpty { return .success((n.uppercased(), p.uppercased(), d)) }
        return .failure(FautesSaisie(fautes: err))
    }
}
