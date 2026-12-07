// Arguments.swift : arguments de lancement pour les essais (équivalents de TENSION_DIR et TENSION_MAINTENANT).
//   --dossier <rép>               autre dossier de données
//   --maintenant AAAA-MM-JJTHH:MM  heure simulée (secondes facultatives), fixe pendant la session
// Formes « --option valeur » et « --option=valeur ». Les autres arguments (ceux que macOS ajoute) sont ignorés.
import Foundation

public struct ArgumentsLancement: Sendable {
    public var dossier: URL?
    public var maintenant: Instant?
    public var erreurs: [String] = []

    public static func analyser(_ args: [String]) -> ArgumentsLancement {
        var r = ArgumentsLancement()
        var i = 0
        func valeur(_ nom: String) -> String? {
            let a = args[i]
            if a.hasPrefix(nom + "=") { return String(a.dropFirst(nom.count + 1)) }
            guard a == nom else { return nil }
            if i + 1 < args.count { i += 1; return args[i] }
            r.erreurs.append("\(nom) : valeur manquante")
            return nil
        }
        while i < args.count {
            if let v = valeur("--dossier") {
                let chemin = (v as NSString).expandingTildeInPath
                r.dossier = URL(fileURLWithPath: chemin, isDirectory: true).standardizedFileURL
            } else if let v = valeur("--maintenant") {
                if let t = Instant(iso: v) { r.maintenant = t }
                else { r.erreurs.append("--maintenant : « \(v) » invalide (AAAA-MM-JJTHH:MM attendu)") }
            }
            i += 1
        }
        return r
    }
}
