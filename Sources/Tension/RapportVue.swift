// RapportVue.swift : fenêtre « Rapport » : aperçu du PDF, Enregistrer sous… (⌘S), Imprimer… (⌘P).
import SwiftUI
import PDFKit
import UniformTypeIdentifiers
import TensionCore

struct RapportVue: View {
    @Environment(AppModele.self) private var modele
    @Environment(\.dismissWindow) private var dismissWindow
    @State private var erreur: String?

    var body: some View {
        Group {
            if let r = modele.rapport {
                ApercuPDF(donnees: r.donnees)
                    .navigationTitle("Rapport PDF — \(r.titre)")
                    .toolbar {
                        ToolbarItemGroup {
                            Button { enregistrer(r) } label: { Label("Enregistrer sous…", systemImage: "square.and.arrow.down") }
                                .keyboardShortcut("s")
                                .help("Enregistrer le PDF (⌘S)")
                            Button { imprimer(r) } label: { Label("Imprimer…", systemImage: "printer") }
                                .keyboardShortcut("p")
                                .help("Imprimer (⌘P)")
                            Button("Fermer") { dismissWindow(id: "rapport") }
                                .help("Fermer l'aperçu (⌘W)")
                        }
                    }
            } else {
                ContentUnavailableView("Aucun rapport", systemImage: "doc.richtext",
                                       description: Text("Rapport PDF de la série depuis la fenêtre principale (⌘R)."))
            }
        }
        .frame(minWidth: 640, minHeight: 700)
        // Fenêtre rouverte par macOS au lancement (état restauré) sans rapport : la refermer.
        .onAppear { if modele.rapport == nil { dismissWindow(id: "rapport") } }
        .alert("Enregistrement impossible", isPresented: Binding(get: { erreur != nil }, set: { if !$0 { erreur = nil } })) {
            Button("OK") {}
        } message: { Text(erreur ?? "") }
    }

    private func enregistrer(_ r: Rapport) {
        let p = NSSavePanel()
        p.nameFieldStringValue = r.nomFichier
        p.allowedContentTypes = [.pdf]
        p.canCreateDirectories = true
        guard p.runModal() == .OK, let url = p.url else { return }
        do {
            try r.donnees.write(to: url, options: .atomic)
            // Données de santé : lisible par le seul utilisateur.
            try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        } catch {
            erreur = error.localizedDescription
        }
    }

    private func imprimer(_ r: Rapport) {
        guard let doc = PDFDocument(data: r.donnees) else { return }
        let info = NSPrintInfo.shared.copy() as! NSPrintInfo
        info.jobDisposition = .spool
        info.topMargin = 0; info.bottomMargin = 0; info.leftMargin = 0; info.rightMargin = 0
        info.paperSize = NSSize(width: 595.28, height: 841.89)
        guard let op = doc.printOperation(for: info, scalingMode: .pageScaleToFit, autoRotate: true) else { return }
        op.jobTitle = (r.nomFichier as NSString).deletingPathExtension
        if let w = NSApp.keyWindow { op.runModal(for: w, delegate: nil, didRun: nil, contextInfo: nil) } else { op.run() }
    }
}

/// PDFView (PDFKit) : page entière, défilement continu.
struct ApercuPDF: NSViewRepresentable {
    let donnees: Data

    func makeNSView(context: Context) -> PDFView {
        let v = PDFView()
        v.autoScales = true
        v.displayMode = .singlePageContinuous
        v.backgroundColor = .underPageBackgroundColor
        v.document = PDFDocument(data: donnees)
        return v
    }

    func updateNSView(_ v: PDFView, context: Context) {
        if v.document?.dataRepresentation() != donnees { v.document = PDFDocument(data: donnees) }
    }
}
