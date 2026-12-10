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

/// Marques et modèles proposés : appareils VALIDÉS de la liste STRIDE BP publiée par l'Assurance maladie (ameli,
/// « Appareils validés pour l'automesure tensionnelle », liste du 21/03/2025), pour les marques les plus courantes en
/// France (une dizaine de modèles par marque) ; « Autre » permet toujours une saisie libre.
public struct MarqueConnue: Sendable, Identifiable {
    public let nom: String
    public let modeles: [ModeleConnu]
    public var id: String { nom }
}

public struct ModeleConnu: Sendable, Identifiable {
    public let nom: String
    public let emplacement: Tensiometre.Emplacement
    public var id: String { nom }
}

extension Tensiometre {
    public static let source = "liste des appareils validés STRIDE BP publiée par ameli (21/03/2025)"

    public static let catalogue: [MarqueConnue] = {
        func m(_ nom: String, _ e: Emplacement = .bras) -> ModeleConnu { ModeleConnu(nom: nom, emplacement: e) }
        return [
            MarqueConnue(nom: "Omron", modeles: [
                m("M2 Basic"), m("M2"), m("M3"), m("M3 Comfort"), m("M4 Intelli IT"), m("M6 Comfort"),
                m("M7 Intelli IT"), m("X4 Smart"), m("X7 Smart"), m("Evolv"), m("RS4", .poignet)]),
            MarqueConnue(nom: "Microlife", modeles: [
                m("BP A2 Basic"), m("BP A2 Classic"), m("BP A3L Comfort"), m("BP A6 BT"), m("BP A7 Touch"),
                m("BP B2 Basic"), m("BP B3 AFIB"), m("BP B6 Connect"), m("WatchBP Home A"), m("BP W3 Comfort", .poignet)]),
            MarqueConnue(nom: "Withings", modeles: [m("BPM Connect"), m("BPM Connect Pro"), m("BPM Core")]),
            MarqueConnue(nom: "Hartmann", modeles: [
                m("Veroval compact BPU 22"), m("Veroval compact+ BPU 26"), m("Veroval duo control"),
                m("Veroval ECG and BP Monitor"), m("Tensoval duo control II")]),
            MarqueConnue(nom: "Beurer", modeles: [m("BM 27"), m("BM 28"), m("BM 44"), m("BM 53")]),
        ]
    }()

    /// Marque connue correspondant au texte (sans tenir compte des majuscules), ou nil.
    public static func marqueConnue(_ nom: String) -> MarqueConnue? {
        let n = nom.trimmingCharacters(in: .whitespaces).lowercased()
        return catalogue.first { $0.nom.lowercased() == n }
    }
}
