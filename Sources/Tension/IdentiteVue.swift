// IdentiteVue.swift : nom, prénom, date de naissance. Au premier lancement (feuille) et dans Réglages.
import SwiftUI
import AppKit
import TensionCore

struct IdentiteVue: View {
    enum Mode { case premierLancement, reglages }
    let mode: Mode

    @Environment(AppModele.self) private var modele
    @Environment(\.dismiss) private var dismiss
    @State private var nom = ""
    @State private var prenom = ""
    @State private var naissance = ""
    @State private var calendrier = false
    @State private var dateChoisie = Date()
    @State private var fautes: [String] = []
    @State private var enregistre = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Personne mesurée").font(.title2.bold()).foregroundStyle(Color.titreSection)
            if mode == .premierLancement {
                Text("Le nom, le prénom et la date de naissance figurent sur les rapports. Ils sont obligatoires pour "
                     + "enregistrer des mesures et restent sur ce Mac.")
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Form {
                TextField("Nom", text: $nom)
                TextField("Prénom", text: $prenom)
                HStack {
                    TextField("Date de naissance", text: $naissance, prompt: Text("JJ/MM/AAAA"))
                    Button { calendrier.toggle() } label: { Image(systemName: "calendar") }
                        .help("Choisir dans un calendrier")
                        .popover(isPresented: $calendrier) {
                            VStack {
                                DatePicker("", selection: $dateChoisie, in: ...Date(), displayedComponents: .date)
                                    .datePickerStyle(.graphical).labelsHidden()
                                Button("Choisir") {
                                    let c = Calendar.current.dateComponents([.year, .month, .day], from: dateChoisie)
                                    naissance = String(format: "%02d/%02d/%04d", c.day!, c.month!, c.year!)
                                    calendrier = false
                                }
                                .keyboardShortcut(.defaultAction)
                            }
                            .padding()
                        }
                }
            }
            .formStyle(.columns)
            Text("Enregistrés en majuscules. Date : JJ/MM/AAAA (ou avec - ou .).").font(.caption).foregroundStyle(.secondary)
            if !fautes.isEmpty {
                Message(texte: "Saisie refusée : " + fautes.joined(separator: " ; "), niveau: .rouge)
            } else if enregistre {
                Message(texte: "Enregistré : \(modele.identite?.nomAffiche ?? "") · \(modele.naissanceTexte)", niveau: .vert)
            }
            HStack {
                Spacer()
                if mode == .premierLancement {
                    Button("Plus tard") { dismiss() }.keyboardShortcut(.cancelAction)
                } else {
                    Button("Fermer", action: fermer).keyboardShortcut(.cancelAction)
                }
                Button("Enregistrer") {
                    if let f = modele.enregistrerIdentite(nom: nom, prenom: prenom, naissance: naissance) {
                        fautes = f.fautes; enregistre = false
                    } else {
                        fautes = []; enregistre = true
                        if mode == .premierLancement { dismiss() }
                    }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(!modifie)
            }
        }
        .onAppear(perform: charger)
    }

    /// Vrai si la saisie diffère de l'identité enregistrée (majuscules et espaces ignorés ; date comparée une fois lue,
    /// quel que soit le séparateur).
    private var modifie: Bool {
        let i = modele.identite
        let norme = { (t: String) in t.trimmingCharacters(in: .whitespaces).uppercased() }
        if norme(nom) != (i?.nom ?? "").uppercased() || norme(prenom) != (i?.prenom ?? "").uppercased() { return true }
        let t = naissance.trimmingCharacters(in: .whitespaces)
        if t.isEmpty { return i?.naissance != nil }
        if case .success(let j) = Formats.lireNaissance(t, aujourdhui: modele.maintenant.jour) { return j != i?.naissance }
        return true      // date illisible : Enregistrer reste actif pour afficher la faute
    }

    /// Ferme la fenêtre Réglages.
    private func fermer() {
        NSApp.keyWindow?.performClose(nil)
    }

    private func charger() {
        let i = modele.identite
        nom = i?.nom ?? ""
        prenom = i?.prenom ?? ""
        naissance = i?.naissance.map { Formats.date($0) } ?? ""
        if let n = i?.naissance, let d = Calendar.current.date(from: DateComponents(year: n.annee, month: n.mois, day: n.jour)) {
            dateChoisie = d
        }
        fautes = []; enregistre = false
    }
}
