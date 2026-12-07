// Stockage.swift : dossier de données (JSON).
//   identite.json, serie-en-cours.json, archives/serie-<début>-<etat>-<AAAAMMJJ-HHMMSS>.json,
//   simulation/serie-en-cours.json, simulation/archives/…
// Répertoires en 700, fichiers en 600, écriture atomique (fichier .tmp puis renommage).
import Foundation

public enum ErreurStockage: Error, LocalizedError, Equatable {
    case lecture(String, String)
    case ecriture(String, String)

    public var errorDescription: String? {
        switch self {
        case .lecture(let f, let e): return "Lecture impossible de \(f) : \(e)"
        case .ecriture(let f, let e): return "Écriture impossible de \(f) : \(e)"
        }
    }
}

/// Une série archivée, avec son fichier.
public struct SerieArchivee: Sendable {
    public let fichier: URL
    public let serie: Serie
}

public final class Stockage: @unchecked Sendable {
    /// Racine des données (identite.json y reste, même en simulation).
    public let racine: URL
    public let simulation: Bool
    /// Dossier de la série : racine, ou racine/simulation.
    public let dossier: URL

    public var fichierSerie: URL { dossier.appendingPathComponent("serie-en-cours.json") }
    public var dossierArchives: URL { dossier.appendingPathComponent("archives", isDirectory: true) }
    public var fichierIdentite: URL { racine.appendingPathComponent("identite.json") }
    /// Tensiomètre (facultatif) ; toujours à la racine, même en simulation.
    public var fichierTensiometre: URL { racine.appendingPathComponent("tensiometre.json") }

    /// ~/Library/Application Support/Tension
    public static var racineParDefaut: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Tension", isDirectory: true)
    }

    public init(racine: URL = Stockage.racineParDefaut, simulation: Bool = false) {
        self.racine = racine
        self.simulation = simulation
        self.dossier = simulation ? racine.appendingPathComponent("simulation", isDirectory: true) : racine
    }

    // MARK: JSON

    static let encodeur: JSONEncoder = {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return e
    }()

    func decoder<T: Decodable>(_ t: T.Type, _ url: URL) throws -> T {
        let data: Data
        do { data = try Data(contentsOf: url) } catch {
            throw ErreurStockage.lecture(url.lastPathComponent, error.localizedDescription)
        }
        do { return try JSONDecoder().decode(t, from: data) } catch {
            throw ErreurStockage.lecture(url.lastPathComponent, Stockage.texte(error))
        }
    }

    static func texte(_ e: Error) -> String {
        switch e {
        case DecodingError.dataCorrupted(let c), DecodingError.typeMismatch(_, let c), DecodingError.valueNotFound(_, let c):
            let chemin = c.codingPath.map { $0.intValue.map(String.init) ?? $0.stringValue }.joined(separator: ".")
            return chemin.isEmpty ? c.debugDescription : "\(chemin) : \(c.debugDescription)"
        case DecodingError.keyNotFound(let k, let c):
            let chemin = (c.codingPath + [k]).map { $0.intValue.map(String.init) ?? $0.stringValue }.joined(separator: ".")
            return "clé manquante \(chemin)"
        default:
            return e.localizedDescription
        }
    }

    // MARK: répertoires et écriture

    /// Crée les répertoires (700) et remet la racine et le dossier en 700.
    func preparer() throws {
        let fm = FileManager.default
        do {
            for d in [racine, dossier, dossierArchives] {
                try fm.createDirectory(at: d, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
                try fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: d.path)
            }
        } catch {
            throw ErreurStockage.ecriture(dossier.path, error.localizedDescription)
        }
    }

    /// Écrit `data` dans `url` avec les droits 600. `exclusif` : refuse un fichier existant (archives).
    static func ecrireFichier(_ data: Data, _ url: URL, exclusif: Bool = false) throws {
        let fd = open(url.path, O_WRONLY | O_CREAT | (exclusif ? O_EXCL : O_TRUNC), 0o600)
        guard fd >= 0 else { throw ErreurStockage.ecriture(url.lastPathComponent, String(cString: strerror(errno))) }
        let h = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        do {
            try h.write(contentsOf: data)
            try h.synchronize()
            try h.close()
        } catch {
            throw ErreurStockage.ecriture(url.lastPathComponent, error.localizedDescription)
        }
    }

    /// Écriture atomique : <fichier>.tmp (600) puis renommage.
    static func ecrireAtomique<T: Encodable>(_ valeur: T, _ url: URL) throws {
        var data = try encodeur.encode(valeur)
        data.append(0x0A)
        let tmp = url.appendingPathExtension("tmp")
        try ecrireFichier(data, tmp)
        guard rename(tmp.path, url.path) == 0 else {
            let e = String(cString: strerror(errno))
            unlink(tmp.path)
            throw ErreurStockage.ecriture(url.lastPathComponent, e)
        }
    }

    // MARK: série en cours

    public func lireSerie() throws -> Serie? {
        guard FileManager.default.fileExists(atPath: fichierSerie.path) else { return nil }
        return try decoder(Serie.self, fichierSerie)
    }

    public func ecrireSerie(_ serie: Serie) throws {
        try preparer()
        try Stockage.ecrireAtomique(serie, fichierSerie)
    }

    /// Archive la série avec cet état et supprime serie-en-cours.json (archiver de tension.py).
    @discardableResult
    public func archiver(_ serie: Serie, etat: Etat, le maintenant: Instant) throws -> URL {
        try preparer()
        var s = serie
        s.etat = etat
        let horo = String(format: "%04d%02d%02d-%02d%02d%02d", maintenant.jour.annee, maintenant.jour.mois,
                          maintenant.jour.jour, maintenant.heure, maintenant.minute, maintenant.seconde)
        let dest = dossierArchives.appendingPathComponent("serie-\(s.debut.iso)-\(etat.rawValue)-\(horo).json")
        var data = try Stockage.encodeur.encode(s)
        data.append(0x0A)
        try Stockage.ecrireFichier(data, dest, exclusif: true)
        try? FileManager.default.removeItem(at: fichierSerie)
        return dest
    }

    /// Remise à zéro : efface définitivement la série en cours (ni archive, ni statistiques).
    /// Renvoie la série effacée, nil s'il n'y en avait pas.
    @discardableResult
    public func effacerSerieEnCours() throws -> Serie? {
        guard let s = try lireSerie() else { return nil }
        do { try FileManager.default.removeItem(at: fichierSerie) } catch {
            throw ErreurStockage.ecriture(fichierSerie.lastPathComponent, error.localizedDescription)
        }
        return s
    }

    // MARK: archives

    /// Noms des fichiers d'archive (.json), triés.
    func nomsArchives() -> [String] {
        let noms = (try? FileManager.default.contentsOfDirectory(atPath: dossierArchives.path)) ?? []
        return noms.filter { $0.hasSuffix(".json") }.sorted()
    }

    /// Toutes les séries archivées (terminées et abandonnées), triées par nom de fichier.
    public func archives() throws -> [SerieArchivee] {
        try nomsArchives().map {
            let u = dossierArchives.appendingPathComponent($0)
            return SerieArchivee(fichier: u, serie: try decoder(Serie.self, u))
        }
    }

    /// Séries complètes pour les statistiques : archives « -terminee- » complètes + série en cours si complète,
    /// triées par début puis nom de fichier (charger_series).
    public func seriesCompletes() throws -> [Serie] {
        var liste: [(cle: String, serie: Serie)] = []
        for nom in nomsArchives() where nom.contains("-terminee-") {
            let s = try decoder(Serie.self, dossierArchives.appendingPathComponent(nom))
            if s.complete { liste.append((s.debut.iso + "\u{0}" + nom, s)) }
        }
        if let c = try lireSerie(), c.complete { liste.append((c.debut.iso + "\u{0}~en-cours", c)) }
        return liste.sorted { $0.cle < $1.cle }.map(\.serie)
    }

    /// Série du rapport PDF (derniere_complete) : la série en cours si elle est complète ; s'il n'y a pas de série
    /// en cours, la dernière archive « -terminee- » ; sinon nil.
    public func derniereComplete() throws -> Serie? {
        if let s = try lireSerie() { return s.complete ? s : nil }
        guard let nom = nomsArchives().last(where: { $0.contains("-terminee-") }) else { return nil }
        return try decoder(Serie.self, dossierArchives.appendingPathComponent(nom))
    }

    // MARK: tensiomètre

    /// Tensiomètre renseigné, ou nil (fichier absent, illisible ou vide).
    public func lireTensiometre() -> Tensiometre? {
        guard let t = try? decoder(Tensiometre.self, fichierTensiometre), !t.vide else { return nil }
        return t.nettoye
    }

    /// Enregistre le tensiomètre (supprime le fichier s'il est vide).
    public func ecrireTensiometre(_ t: Tensiometre) throws {
        if t.vide {
            if FileManager.default.fileExists(atPath: fichierTensiometre.path) {
                do { try FileManager.default.removeItem(at: fichierTensiometre) } catch {
                    throw ErreurStockage.ecriture(fichierTensiometre.lastPathComponent, error.localizedDescription)
                }
            }
            return
        }
        try preparer()
        try Stockage.ecrireAtomique(t.nettoye, fichierTensiometre)
    }

    // MARK: identité

    /// Identité, ou nil si absente, illisible ou sans nom/prénom (lire_identite).
    public func lireIdentite() -> Identite? {
        guard let i = try? decoder(Identite.self, fichierIdentite), !i.nom.isEmpty, !i.prenom.isEmpty else { return nil }
        return i
    }

    /// Enregistre l'identité en majuscules, avec la date d'enregistrement.
    @discardableResult
    public func ecrireIdentite(nom: String, prenom: String, naissance: Jour, le maintenant: Instant) throws -> Identite {
        let i = Identite(nom: nom.trimmingCharacters(in: .whitespaces).uppercased(),
                         prenom: prenom.trimmingCharacters(in: .whitespaces).uppercased(),
                         naissance: naissance, date: maintenant)
        try preparer()
        try Stockage.ecrireAtomique(i, fichierIdentite)
        return i
    }
}
