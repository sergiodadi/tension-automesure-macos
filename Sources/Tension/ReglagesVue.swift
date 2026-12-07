// ReglagesVue.swift : fenêtre Réglages (⌘,) : identité et créneaux horaires du matin et du soir.
import SwiftUI
import TensionCore

struct ReglagesVue: View {
    var body: some View {
        TabView {
            Tab("Identité", systemImage: "person.text.rectangle") {
                IdentiteVue(mode: .reglages).padding(20)
            }
            Tab("Créneaux", systemImage: "clock") {
                CreneauxVue().padding(20)
            }
        }
        .frame(width: 500)
    }
}

/// Créneaux du matin et du soir (fin exclue : « de 07:00 à 09:00 » = mesures de 07h00 à 08h59).
struct CreneauxVue: View {
    @Environment(AppModele.self) private var modele
    @State private var f = Fenetres.standard
    @State private var fautes: [String] = []
    @State private var enregistre = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Créneaux des mesures").font(.title2.bold()).foregroundStyle(Color.titreSection)
            Text("Les mesures d'une séance doivent être faites dans son créneau. Une séance manquée fait recommencer la série.")
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 10) {
                ligne("Matin", $f.matin)
                ligne("Soir", $f.soir)
            }
            Text("Par défaut (comme tension.sh) : matin de 07:00 à 09:00, soir de 19:00 à 22:00. "
                 + "Le changement vaut pour les mesures suivantes, y compris dans la série en cours.")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            if !fautes.isEmpty {
                Message(texte: "Réglage refusé : " + fautes.joined(separator: " ; "), niveau: .rouge)
            } else if enregistre {
                Message(texte: "Enregistré : matin \(Formats.fenetre(modele.fenetres.matin)), soir \(Formats.fenetre(modele.fenetres.soir)).",
                        niveau: .vert)
            }
            HStack {
                Button("Valeurs par défaut") { f = .standard; fautes = []; enregistre = false }
                Spacer()
                Button("Enregistrer") {
                    if let e = modele.enregistrerFenetres(f) { fautes = e.fautes; enregistre = false }
                    else { fautes = []; enregistre = true }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(f == modele.fenetres && fautes.isEmpty)
            }
        }
        .onAppear { f = modele.fenetres; fautes = []; enregistre = false }
    }

    @ViewBuilder
    private func ligne(_ titre: String, _ p: Binding<Plage>) -> some View {
        GridRow {
            Text(titre).font(.headline)
            Text("de")
            ChampHeure(minutes: p.debut)
            Text("à")
            ChampHeure(minutes: p.fin)
            Text("(dernière mesure à \(Formats.fenetre(p.wrappedValue).components(separatedBy: " et ").last ?? ""))")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}

/// Heure HH:MM (minutes depuis minuit) avec le sélecteur d'heure du système.
private struct ChampHeure: View {
    @Binding var minutes: Int
    var body: some View {
        DatePicker("", selection: Binding(
            get: { Calendar.current.date(bySettingHour: minutes / 60 % 24, minute: minutes % 60, second: 0, of: Date()) ?? Date() },
            set: { let c = Calendar.current.dateComponents([.hour, .minute], from: $0); minutes = c.hour! * 60 + c.minute! }),
                   displayedComponents: .hourAndMinute)
            .labelsHidden()
            .datePickerStyle(.field)
    }
}
