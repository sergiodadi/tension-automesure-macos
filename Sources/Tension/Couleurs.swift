// Couleurs.swift : palette des rapports (spécification § 5), reprise dans l'interface.
import SwiftUI
import TensionCore

extension Color {
    init(hex: String) {
        let h = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        let v = UInt64(h, radix: 16) ?? 0xFFFFFF
        self.init(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }
    static let bandeau = Color(hex: "#2f5d8a")
    static let titreSection = Color(hex: "#1f3a5f")
    static let nomFond = Color(hex: "#e8f0fe")
    static let nomTexte = Color(hex: "#1a56b0")
}

extension Niveau {
    var fond: Color {
        switch self {
        case .vert: return Color(hex: "#e6f4ea")
        case .jaune: return Color(hex: "#fff8e1")
        case .rouge: return Color(hex: "#fdecea")
        case .gris: return Color(hex: "#f1f3f4")
        }
    }
    var texte: Color {
        switch self {
        case .vert: return Color(hex: "#1e7e34")
        case .jaune: return Color(hex: "#8a6d00")
        case .rouge: return Color(hex: "#b3261e")
        case .gris: return Color(hex: "#5f6368")
        }
    }
}

extension Retour.Ton {
    var niveau: Niveau {
        switch self {
        case .succes: return .vert
        case .info: return .gris
        case .attention: return .jaune
        case .erreur: return .rouge
        }
    }
}

/// Cellule de tension colorée selon le niveau (« 129,9 / 81,3 »).
struct CelluleTension: View {
    let sys: Double?
    let dia: Double?
    var gras = false
    var body: some View {
        let n = Niveau(sys: sys, dia: dia)
        Text(Formats.tension(sys, dia))
            .font(.callout.monospacedDigit().weight(gras ? .bold : .regular))
            .foregroundStyle(n.texte)
            .padding(.horizontal, 6).padding(.vertical, 2)
            .frame(maxWidth: .infinity)
            .background(n.fond, in: RoundedRectangle(cornerRadius: 4))
    }
}
