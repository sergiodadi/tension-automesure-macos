// TensionApp.swift : point d'entrée de l'application.
// Données : ~/Library/Application Support/Tension, ou --dossier <rép> ; heure simulée : --maintenant AAAA-MM-JJTHH:MM.
import SwiftUI
import AppKit
import TensionCore

/// Quitter l'application quand la fenêtre est fermée.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

@main
struct TensionApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegue
    @State private var modele = AppModele(arguments: ArgumentsLancement.analyser(Array(CommandLine.arguments.dropFirst())))

    var body: some Scene {
        Window("Tension", id: "principale") {
            FenetrePrincipale()
                .environment(modele)
                .environment(\.locale, Locale(identifier: "fr_FR"))
        }
        .defaultSize(width: 1180, height: 680)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandGroup(after: .newItem) { CommandeRapport(modele: modele) }
            CommandGroup(replacing: .help) {
                Button("Bien mesurer sa tension") { modele.feuille = .conseils }
                    .keyboardShortcut("?", modifiers: .command)
            }
        }
        Window("Statistiques", id: "statistiques") {
            StatistiquesVue()
                .environment(modele)
                .environment(\.locale, Locale(identifier: "fr_FR"))
        }
        .defaultSize(width: 860, height: 820)
        Window("Rapport PDF", id: "rapport") {
            RapportVue()
                .environment(modele)
                .environment(\.locale, Locale(identifier: "fr_FR"))
        }
        .defaultSize(width: 700, height: 860)
        .restorationBehavior(.disabled)
        Settings {
            ReglagesVue()
                .environment(modele)
                .environment(\.locale, Locale(identifier: "fr_FR"))
        }
    }
}

/// Fichier > Rapport PDF de la série (⌘R).
struct CommandeRapport: View {
    let modele: AppModele
    @Environment(\.openWindow) private var openWindow
    var body: some View {
        Button("Rapport PDF de la série…") {
            if modele.preparerRapport() { openWindow(id: "rapport") }
        }
        .keyboardShortcut("r")
        .disabled(modele.rapportIndisponible != nil)
        Button("Statistiques") { openWindow(id: "statistiques") }
            .keyboardShortcut("t")
        Button("PDF des statistiques…") {
            if modele.preparerRapportStatistiques() { openWindow(id: "rapport") }
        }
        .keyboardShortcut("t", modifiers: [.command, .shift])
        .disabled(modele.statistiquesIndisponibles != nil)
    }
}
