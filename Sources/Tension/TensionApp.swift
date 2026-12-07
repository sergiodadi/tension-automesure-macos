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
            CommandGroup(replacing: .appInfo) {
                Button("À propos de Tension") { APropos.afficher() }
            }
            CommandGroup(replacing: .newItem) {}
            CommandGroup(after: .newItem) { CommandesFichier(modele: modele) }
            CommandGroup(replacing: .help) { CommandesAide(modele: modele) }
        }
        Window("Statistiques", id: "statistiques") {
            StatistiquesVue()
                .environment(modele)
                .environment(\.locale, Locale(identifier: "fr_FR"))
        }
        .defaultSize(width: 860, height: 820)
        Window("Archives", id: "archives") {
            ArchivesVue()
                .environment(modele)
                .environment(\.locale, Locale(identifier: "fr_FR"))
        }
        .defaultSize(width: 760, height: 460)
        Window("Aide de Tension", id: "aide") {
            AideVue()
                .environment(\.locale, Locale(identifier: "fr_FR"))
        }
        .defaultSize(width: 700, height: 720)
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

/// Menu Fichier : rapports, statistiques, archives, simulation, remise à zéro.
struct CommandesFichier: View {
    @Bindable var modele: AppModele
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
        Button("Archives") { openWindow(id: "archives") }
            .keyboardShortcut("a", modifiers: [.command, .shift])
        Divider()
        Toggle("Mode simulation", isOn: $modele.simulation)
            .keyboardShortcut("s", modifiers: [.command, .shift])
            .disabled(modele.demandeRAZ != nil)
        Button(modele.simulation ? "Remettre à zéro la série de simulation…" : "Remettre à zéro la série en cours…") {
            openWindow(id: "principale")
            modele.demanderRAZ()
        }
        .disabled(modele.serie == nil || modele.demandeRAZ != nil)
    }
}

/// Menu Aide : aide, conseils, démonstrations.
struct CommandesAide: View {
    let modele: AppModele
    @Environment(\.openWindow) private var openWindow
    var body: some View {
        Button("Aide de Tension") { openWindow(id: "aide") }
        Button("Bien mesurer sa tension") {
            openWindow(id: "principale")
            modele.feuille = .conseils
        }
        .keyboardShortcut("?", modifiers: .command)
        Divider()
        Button("Démonstration") {
            modele.demonstration()
            openWindow(id: "rapport")
        }
        Button("Démonstration complète") {
            modele.demonstrationComplete()
            openWindow(id: "rapport")
        }
    }
}

/// Fenêtre « À propos » standard, avec un court texte.
enum APropos {
    @MainActor static func afficher() {
        let texte = "Automesure de la tension artérielle selon la règle des 3 (3 mesures matin et soir pendant 3 jours).\n"
            + "Version macOS de tension.sh ; données gardées sur ce Mac.\n"
            + "Ce relevé n'est pas un diagnostic : à montrer au médecin."
        let p = NSMutableParagraphStyle()
        p.alignment = .center
        let credits = NSAttributedString(string: texte, attributes: [
            .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize), .foregroundColor: NSColor.secondaryLabelColor,
            .paragraphStyle: p])
        NSApp.orderFrontStandardAboutPanel(options: [.credits: credits])
        NSApp.activate()
    }
}
