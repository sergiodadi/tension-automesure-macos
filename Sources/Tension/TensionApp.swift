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
            CommandGroup(replacing: .help) {
                Button("Bien mesurer sa tension") { modele.feuille = .conseils }
                    .keyboardShortcut("?", modifiers: .command)
            }
        }
        Settings {
            ReglagesVue()
                .environment(modele)
                .environment(\.locale, Locale(identifier: "fr_FR"))
        }
    }
}
