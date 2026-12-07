// IdentiteVue.swift : nom, prénom, date de naissance, et tensiomètre (facultatif). Au premier lancement (feuille)
// et dans Réglages.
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
    @State private var tm = Tensiometre()
    /// « Autre… » choisi pour la marque ou le modèle : saisie libre.
    @State private var marqueAutre = false
    @State private var modeleAutre = false
    @State private var fautes: [String] = []
    @State private var enregistre = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Personne mesurée").font(.title2.bold()).foregroundStyle(Color.titreSection)
            if mode == .premierLancement {
                Text("Le nom, le prénom et la date de naissance figurent sur les rapports. Ils sont obligatoires pour "
                     + "enregistrer des mesures et restent sur ce Mac. Le tensiomètre est facultatif.")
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
            Divider()
            Text("Tensiomètre (facultatif)").font(.headline).foregroundStyle(Color.titreSection)
            Form {
                Picker("Marque", selection: choixMarque) {
                    Text("Non précisée").tag("")
                    ForEach(Tensiometre.catalogue) { Text($0.nom).tag($0.nom) }
                    Divider()
                    Text("Autre…").tag(IdentiteVue.autre)
                }
                if marqueAutre {
                    TextField("Autre marque", text: $tm.marque, prompt: Text("nom de la marque"))
                    TextField("Modèle", text: $tm.modele)
                } else if let mc = Tensiometre.marqueConnue(tm.marque) {
                    Picker("Modèle", selection: choixModele) {
                        Text("Non précisé").tag("")
                        ForEach(mc.modeles) { Text($0.nom + ($0.emplacement == .poignet ? " (poignet)" : "")).tag($0.nom) }
                        Divider()
                        Text("Autre…").tag(IdentiteVue.autre)
                    }
                    if modeleAutre {
                        TextField("Autre modèle", text: $tm.modele, prompt: Text("nom du modèle"))
                    }
                }
                Picker("Appareil", selection: $tm.emplacement) {
                    Text("Non précisé").tag(Tensiometre.Emplacement?.none)
                    Text("Bras").tag(Tensiometre.Emplacement?.some(.bras))
                    Text("Poignet").tag(Tensiometre.Emplacement?.some(.poignet))
                }
                .pickerStyle(.segmented)
                Picker("Côté des mesures", selection: $tm.cote) {
                    Text("Non précisé").tag(Tensiometre.Cote?.none)
                    Text("Gauche").tag(Tensiometre.Cote?.some(.gauche))
                    Text("Droit").tag(Tensiometre.Cote?.some(.droit))
                }
                .pickerStyle(.segmented)
            }
            .formStyle(.columns)
            if tm.emplacement == .poignet {
                Text("L'Assurance maladie recommande plutôt un tensiomètre de bras (moins d'erreurs de position).")
                    .font(.caption).foregroundStyle(Niveau.jaune.texte).fixedSize(horizontal: false, vertical: true)
            }
            Text("Toujours mesurer du même côté. Le tensiomètre figure sur les rapports ; chaque série garde le sien. "
                 + "Modèles proposés : \(Tensiometre.source).")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            if !fautes.isEmpty {
                Message(texte: "Saisie refusée : " + fautes.joined(separator: " ; "), niveau: .rouge)
            } else if enregistre {
                Message(texte: "Enregistré : \(modele.identite?.nomAffiche ?? "") · \(modele.naissanceTexte)"
                        + (modele.tensiometre.map { "\nTensiomètre : \($0.libelle)" } ?? ""), niveau: .vert)
            }
            HStack {
                Spacer()
                if mode == .premierLancement {
                    Button("Plus tard") { dismiss() }.keyboardShortcut(.cancelAction)
                } else {
                    Button("Fermer", action: fermer).keyboardShortcut(.cancelAction)
                }
                Button("Enregistrer", action: enregistrer)
                .keyboardShortcut(.defaultAction)
                .disabled(!modifie)
            }
        }
        .onAppear(perform: charger)
    }

    static let autre = "\u{1}autre"

    private var choixMarque: Binding<String> {
        Binding(get: { marqueAutre ? IdentiteVue.autre : tm.marque },
                set: { v in
                    marqueAutre = v == IdentiteVue.autre
                    tm.marque = marqueAutre ? "" : v
                    tm.modele = ""; modeleAutre = false
                })
    }

    private var choixModele: Binding<String> {
        Binding(get: { modeleAutre ? IdentiteVue.autre : tm.modele },
                set: { v in
                    modeleAutre = v == IdentiteVue.autre
                    tm.modele = modeleAutre ? "" : v
                    // Le modèle connu fixe l'appareil (bras ou poignet).
                    if let m = Tensiometre.marqueConnue(tm.marque)?.modeles.first(where: { $0.nom == v }) { tm.emplacement = m.emplacement }
                })
    }

    private func enregistrer() {
        if identiteModifiee, let f = modele.enregistrerIdentite(nom: nom, prenom: prenom, naissance: naissance) {
            fautes = f.fautes; enregistre = false
            return
        }
        if tensiometreModifie, let e = modele.enregistrerTensiometre(tm) {
            fautes = [e]; enregistre = false
            return
        }
        fautes = []; enregistre = true
        if mode == .premierLancement && (modele.identite?.complete ?? false) { dismiss() }
    }

    private var modifie: Bool { identiteModifiee || tensiometreModifie }

    private var tensiometreModifie: Bool {
        let a = tm.vide ? nil : tm.nettoye, b = modele.tensiometre
        guard var a, var b else { return (a == nil) != (b == nil) }
        a.marque = a.marque.lowercased(); b.marque = b.marque.lowercased()     // « OMRON » = « Omron »
        return a != b
    }

    /// Vrai si la saisie diffère de l'identité enregistrée (majuscules et espaces ignorés ; date comparée une fois lue,
    /// quel que soit le séparateur).
    private var identiteModifiee: Bool {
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
        tm = modele.tensiometre ?? Tensiometre()
        if let mc = Tensiometre.marqueConnue(tm.marque) {
            tm.marque = mc.nom
            marqueAutre = false
            modeleAutre = !tm.modele.isEmpty && !mc.modeles.contains { $0.nom == tm.modele }
        } else {
            marqueAutre = !tm.marque.isEmpty
            modeleAutre = false
        }
        fautes = []; enregistre = false
    }
}
