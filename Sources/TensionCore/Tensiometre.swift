// Tensiometre.swift : appareil de mesure (encadré « Autotensiomètre » du relevé de l'Assurance maladie),
// facultatif : marque, modèle, appareil de bras ou de poignet, côté de la mesure.
// Enregistré dans <données>/tensiometre.json et recopié dans chaque série (le rapport d'une série archivée garde
// l'appareil réellement utilisé).
import Foundation

public struct Tensiometre: Codable, Equatable, Sendable {
    public enum Emplacement: String, Codable, Sendable, CaseIterable { case bras, poignet }
    public enum Cote: String, Codable, Sendable, CaseIterable { case gauche, droit }

    public var marque: String
    public var modele: String
    public var emplacement: Emplacement?
    /// Bras (ou poignet) sur lequel se font les mesures : toujours le même.
    public var cote: Cote?

    public init(marque: String = "", modele: String = "", emplacement: Emplacement? = nil, cote: Cote? = nil) {
        self.marque = marque; self.modele = modele; self.emplacement = emplacement; self.cote = cote
    }

    enum CodingKeys: String, CodingKey { case marque, modele, emplacement, cote }

    /// Lecture tolérante : clés absentes = non renseigné.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        marque = try c.decodeIfPresent(String.self, forKey: .marque) ?? ""
        modele = try c.decodeIfPresent(String.self, forKey: .modele) ?? ""
        emplacement = try c.decodeIfPresent(Emplacement.self, forKey: .emplacement)
        cote = try c.decodeIfPresent(Cote.self, forKey: .cote)
    }

    /// Espaces de début et de fin retirés.
    public var nettoye: Tensiometre {
        Tensiometre(marque: marque.trimmingCharacters(in: .whitespaces), modele: modele.trimmingCharacters(in: .whitespaces),
                    emplacement: emplacement, cote: cote)
    }

    public var vide: Bool {
        let t = nettoye
        return t.marque.isEmpty && t.modele.isEmpty && emplacement == nil && cote == nil
    }

    /// « OMRON M3 Comfort · appareil de bras · bras gauche » (seulement ce qui est renseigné).
    public var libelle: String {
        let t = nettoye
        var parties: [String] = []
        let nom = [t.marque, t.modele].filter { !$0.isEmpty }.joined(separator: " ")
        if !nom.isEmpty { parties.append(nom) }
        if let e = emplacement { parties.append("appareil de \(e.rawValue)") }
        if let c = cote { parties.append("\(emplacement == .poignet ? "poignet" : "bras") \(c.rawValue)") }
        return parties.joined(separator: " · ")
    }
}
