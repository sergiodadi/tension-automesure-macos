// ArchivesVue.swift : fenêtre « Archives » : séries terminées et abandonnées (de la simulation en mode simulation),
// rapport PDF d'une série terminée.
import SwiftUI
import TensionCore

struct ArchivesVue: View {
    @Environment(AppModele.self) private var modele
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow
    @State private var liste: [SerieArchivee] = []
    @State private var erreur: String?
    @State private var choix: SerieArchivee.ID?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let erreur {
                Message(texte: erreur, niveau: .rouge).padding(12)
            }
            if liste.isEmpty && erreur == nil {
                ContentUnavailableView("Aucune série archivée", systemImage: "archivebox",
                                       description: Text("Les séries terminées et abandonnées apparaîtront ici."))
            } else {
                Table(liste, selection: $choix) {
                    TableColumn("Début") { a in Text(Formats.date(a.serie.debut)).monospacedDigit() }
                        .width(min: 90, ideal: 95)
                    TableColumn("État") { a in
                        Text(a.serie.etat == .terminee ? "terminée" : (a.serie.etat == .abandonnee ? "abandonnée" : "en cours"))
                            .foregroundStyle(a.serie.etat == .terminee ? Color.primary : Color.secondary)
                    }
                    .width(min: 80, ideal: 90)
                    TableColumn("Mesures") { a in Text("\(a.serie.mesures.count)/18").monospacedDigit() }
                        .width(min: 60, ideal: 65)
                    TableColumn("Moyenne") { a in
                        let t = MoyennesSerie(a.serie).total
                        Text(Formats.tension(t.sys, t.dia)).monospacedDigit().foregroundStyle(t.niveau.texte)
                    }
                    .width(min: 100, ideal: 110)
                    TableColumn("Pouls") { a in Text(Formats.nombre(MoyennesSerie(a.serie).total.pouls)).monospacedDigit() }
                        .width(min: 50, ideal: 55)
                    TableColumn("Fichier") { a in
                        Text(a.fichier.lastPathComponent).font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                    }
                }
                .contextMenu(forSelectionType: SerieArchivee.ID.self) { _ in } primaryAction: { ids in
                    if let id = ids.first { choix = id; rapport() }
                }
            }
            Divider()
            HStack {
                Text("Une série abandonnée (séance manquée) ne compte pas dans les statistiques. Double-clic : rapport PDF.")
                    .font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("Rapport PDF…", action: rapport)
                    .disabled(selection.map { modele.rapportArchiveIndisponible($0) != nil } ?? true)
                    .help(selection.flatMap { modele.rapportArchiveIndisponible($0) } ?? "Rapport PDF de la série choisie")
                Button("Fermer") { dismissWindow(id: "archives") }
                    .keyboardShortcut(.cancelAction)
                    .help("Fermer les archives (⌘W ou Échap)")
            }
            .padding(12)
        }
        .textSelection(.enabled)
        .navigationTitle(modele.simulation ? "Archives (simulation)" : "Archives")
        .frame(minWidth: 680, minHeight: 360)
        .onAppear(perform: charger)
        .onChange(of: modele.simulation) { charger() }
        .onChange(of: modele.serie) { charger() }
    }

    private var selection: SerieArchivee? { liste.first { $0.id == choix } }

    private func charger() {
        let r = modele.archives()
        liste = r.liste
        erreur = r.erreur
        if !liste.contains(where: { $0.id == choix }) { choix = nil }
    }

    private func rapport() {
        guard let a = selection, modele.preparerRapport(archive: a) else { return }
        openWindow(id: "rapport")
    }
}

extension SerieArchivee: Identifiable {
    public var id: String { fichier.lastPathComponent }
}
