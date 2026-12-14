// Regles.swift : contrôle de la saisie et enregistrement d'une mesure (valider, saisir, enregistrer de
// tension.py 1.6.0), en deux temps pour l'interface :
//   1. `preparer` (pur, sans écriture) : refus ou plan (créneau, archivages prévus, messages) ;
//      sert aussi à afficher la prochaine mesure ;
//   2. `enregistrer` : prépare au moment du clic, contrôle la saisie, puis SEULEMENT si elle est valide,
//      fait les archivages prévus et ajoute la mesure. Une saisie refusée ou annulée ne perd rien.
// Les contrôles portent sur l'heure de la saisie (comme tension.py) : la mesure se saisit juste après avoir été prise.
// Seul écart voulu : séance manquée hors du matin → refus, et la série n'est
// archivée « abandonnee » qu'après confirmation (`abandonner`), pas automatiquement.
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

/// Mesure possible maintenant.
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
    public enum Motif: Sendable { case pasLeMatin, tropTot, seanceManquee }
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
    /// Refus horaire : rien n'a été écrit.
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
    /// Étapes 1 à 4 de enregistrer() : décision pour une mesure à l'instant `maintenant`. Aucune écriture.
    public static func preparer(serie courante: Serie?, maintenant now: Instant, simulation: Bool) -> Preparation {
        var serie = courante
        var aArchiver: [ArchivagePrevu] = []
        var messages: [String] = []
        var nouvelle = false
        let sim = simulation ? " (SIMULATION)" : ""

        if let s = serie, s.complete {
            messages.append("La série précédente est complète : elle sera archivée et une nouvelle série commence.")
            aArchiver.append(ArchivagePrevu(serie: s, etat: .terminee))
            serie = nil
        }
        if serie == nil {
            if !simulation && Seance.de(now) != .matin {
                return .refus(Refus(motif: .pasLeMatin, messages: [
                    "La première mesure de la série doit être faite le matin, \(Formats.fenetre(.matin)).",
                    "Il est \(Formats.heure(now)) : la série commencera demain matin."], aAbandonner: nil))
            }
            serie = Serie(debut: now.jour, simulation: simulation)
            nouvelle = true
            messages.append("Nouvelle série : jour 1 = \(Formats.date(now.jour))\(sim)")
        }
        var s = serie!
        var cr = s.prochain!
        if !simulation {
            let (a, b) = s.bornes(cr)
            if now >= b {
                let manquee = "Séance manquée : \(cr.libelle) devait être faite le \(Formats.jourMois(a.jour)) \(Formats.fenetre(cr.seance))."
                if Seance.de(now) == .matin {
                    messages.append(manquee)
                    messages.append("La série est abandonnée (archivée) et recommence.")
                    aArchiver.append(ArchivagePrevu(serie: s, etat: .abandonnee))
                    s = Serie(debut: now.jour)
                    cr = s.prochain!
                    nouvelle = true
                    messages.append("Nouvelle série : jour 1 = \(Formats.date(now.jour))")
                } else {
                    return .refus(Refus(motif: .seanceManquee, messages: [
                        manquee, "La série ne peut plus être terminée : elle doit être archivée comme abandonnée.",
                        "La nouvelle série commencera par une mesure du matin, \(Formats.fenetre(.matin))."],
                        aAbandonner: s))
                }
            } else if now < a {
                // Attente normale entre deux séances : simple information (« ce soir » le jour même).
                let memeJour = a.jour == now.jour
                let quand = memeJour ? (cr.seance == .matin ? "ce matin" : "ce soir") : "le \(Formats.jourMois(a.jour))"
                return .refus(Refus(motif: .tropTot, messages: [
                    "La prochaine mesure (\(cr.libelle)) doit se faire \(quand) \(Formats.fenetre(cr.seance)).",
                    "Il est \(memeJour ? Formats.heure(now) : Formats.jourMoisHeure(now))."], aAbandonner: nil))
            }
        }
        return .pret(Plan(serie: s, creneau: cr, aArchiver: aArchiver, messages: messages, nouvelleSerie: nouvelle))
    }

    /// Enregistre une mesure saisie (champs texte) à l'instant `maintenant`.
    public static func enregistrer(_ st: Stockage, maintenant now: Instant,
                                   sys: String, dia: String, pouls: String) throws -> Resultat {
        switch preparer(serie: try st.lireSerie(), maintenant: now, simulation: st.simulation) {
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
            // Tensiomètre recopié dans la série (nouvelle série, ou série commencée avant qu'il soit renseigné).
            if plan.nouvelleSerie || serie.tensiometre == nil { serie.tensiometre = st.lireTensiometre() }
            let m = Mesure(creneau: plan.creneau, date: now, sys: saisie.sys, dia: saisie.dia, pouls: saisie.pouls)
            serie.mesures.append(m)
            try st.ecrireSerie(serie)
            // Série complète : archivée « terminee » tout de suite (la suivante peut commencer des mois plus tard).
            if serie.complete { archives.append(try st.archiver(serie, etat: .terminee, le: now)) }
            return .enregistre(Enregistrement(plan: plan, mesure: m, serie: serie, archives: archives))
        }
    }

    /// Série en cours déjà complète (version précédente, qui archivait à la mesure suivante) : l'archive « terminee ».
    @discardableResult
    public static func archiverSiComplete(_ st: Stockage, maintenant: Instant) throws -> URL? {
        guard let s = try st.lireSerie(), s.complete else { return nil }
        return try st.archiver(s, etat: .terminee, le: maintenant)
    }

    /// Simulation vide (ni série en cours ni archive) : y archive UNE série d'exemple complète (18 mesures
    /// inventées, terminée hier), pour que les fenêtres montrent des données. Jamais hors simulation.
    /// Renvoie l'archive écrite, nil si rien n'a été fait.
    @discardableResult
    public static func exempleSimulationSiVide<G: RandomNumberGenerator>(_ st: Stockage, aujourdhui: Jour,
                                                                         using g: inout G) throws -> URL? {
        guard st.simulation, try st.lireSerie() == nil, st.nomsArchives().isEmpty else { return nil }
        let s = Demonstration.serie(aujourdhui: aujourdhui.ajoutant(jours: -1), using: &g)
        return try st.archiver(s, etat: .terminee, le: s.mesures.last!.date)
    }

    @discardableResult
    public static func exempleSimulationSiVide(_ st: Stockage, aujourdhui: Jour) throws -> URL? {
        var g = SystemRandomNumberGenerator()
        return try exempleSimulationSiVide(st, aujourdhui: aujourdhui, using: &g)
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
