// FenetrePrincipale.swift : nom et âge, prochaine mesure, saisie, messages, grille de la série.
import SwiftUI
import AppKit
import TensionCore

struct FenetrePrincipale: View {
    @Environment(AppModele.self) private var modele
    @State private var alerteArguments = false

    var body: some View {
        @Bindable var modele = modele
        VStack(spacing: 0) {
            EnTete()
            if modele.simulation { BandeauSimulation() }
            Divider()
            HStack(alignment: .top, spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        ProchaineMesure()
                        FormulaireMesure()
                        if let r = modele.retour { BlocRetour(retour: r) }
                    }
                    .padding(20)
                }
                .frame(width: 400)
                Divider()
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        GrilleSerie(serie: modele.serie, derniere: modele.serieRapport, prochain: prochainCreneau)
                        Consignes()
                    }
                    .padding(20)
                }
                .frame(maxWidth: .infinity)
            }
            if modele.dossierEssai || modele.heureSimulee {
                Divider()
                PiedEssai()
            }
        }
        .frame(minWidth: 1180, minHeight: 640)
        .textSelection(.enabled)            // textes sélectionnables et copiables (⌘C)
        .navigationTitle(titreFenetre)
        // Titre dessiné dans la barre, suivi du lien vers le dépôt (le titre système se placerait après le lien).
        .toolbar(removing: .title)
        .toolbar {
            ToolbarItem(placement: .navigation) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(titreFenetre).font(.title3.weight(.semibold)).foregroundStyle(.secondary)
                    Link(Tension.depotCourt, destination: Tension.depot).font(.callout).help("Page de l'application sur GitHub")
                }
                .padding(.horizontal, 6)
            }
            .sharedBackgroundVisibility(.hidden)
        }
        .alert(modele.demandeRAZ.map(titreRAZ) ?? "", isPresented: Binding(get: { modele.demandeRAZ != nil },
                                                                           set: { if !$0 { modele.demandeRAZ = nil } }),
               presenting: modele.demandeRAZ) { d in
            Button("Effacer définitivement", role: .destructive) { modele.remettreAZero(d) }
            Button("Annuler", role: .cancel) { modele.demandeRAZ = nil }
        } message: { d in Text(messageRAZ(d)) }
        .sheet(item: $modele.feuille, onDismiss: { modele.feuilleFermee() }) { f in
            switch f {
            case .conseils:
                ConseilsVue().environment(modele)
            case .identite:
                IdentiteVue(mode: .premierLancement).environment(modele).padding(24).frame(width: 480)
            }
        }
        .alert("Arguments de lancement ignorés", isPresented: $alerteArguments) {
            Button("OK") {}
        } message: { Text(modele.erreursArguments.joined(separator: "\n")) }
        .onAppear { alerteArguments = !modele.erreursArguments.isEmpty }
        // Heure réelle : la prochaine mesure est recalculée régulièrement et au retour dans l'application.
        .task {
            guard !modele.heureSimulee else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(20))
                modele.rafraichir()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            modele.rafraichir()
        }
    }

    private func titreRAZ(_ d: AppModele.DemandeRAZ) -> String {
        d.simulation ? "Remettre à zéro la série de simulation ?" : "Remettre à zéro la série en cours (vraies mesures) ?"
    }

    private func messageRAZ(_ d: AppModele.DemandeRAZ) -> String {
        let s = d.serie
        var t = "Série \(d.simulation ? "de simulation " : "")commencée le \(Formats.date(s.debut)) : "
            + "\(s.mesures.count) mesure(s) seront effacées définitivement."
        if s.complete { t += "\n\nAttention : cette série est COMPLÈTE (18 mesures) ; effacée, elle ne comptera pas dans les statistiques." }
        return t + "\n\nLes séries déjà archivées ne sont pas touchées."
    }

    private var titreFenetre: String { "Tension \(Tension.version)" + (modele.simulation ? " — SIMULATION" : "") }

    private var prochainCreneau: Creneau? {
        if case .pret(let p) = modele.preparation, p.serie.debut == modele.serie?.debut, !p.nouvelleSerie { return p.creneau }
        return nil
    }
}

/// Nom, date de naissance et âge ; identité manquante.
private struct EnTete: View {
    @Environment(AppModele.self) private var modele
    @Environment(\.openSettings) private var openSettings
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        HStack(spacing: 12) {
            if let i = modele.identiteAffichee {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Nom : \(i.nomAffiche)").font(.headline)
                    if !modele.naissanceAffichee.isEmpty { Text(modele.naissanceAffichee).font(.callout) }
                    if let t = modele.tensiometre { Text("Tensiomètre : \(t.libelle)").font(.caption) }
                }
                .foregroundStyle(Color.nomTexte)
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(Color.nomFond, in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.nomTexte, lineWidth: 1))
            }
            if modele.identiteManquante {
                Label(modele.identite == nil ? "Nom, prénom et date de naissance non renseignés"
                                             : "Date de naissance non renseignée", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(Niveau.rouge.texte)
                Button("Renseigner…") { modele.feuille = .identite }
                    .help("Obligatoires pour enregistrer des mesures et pour les rapports")
            }
            Spacer()
            Toggle("Simulation", isOn: Bindable(modele).simulation)
                .toggleStyle(.switch)
                .disabled(modele.demandeRAZ != nil)
                .help("Série d'essai séparée, sans contrôle des heures : vos vraies mesures ne sont pas touchées (⇧⌘S)")
                .padding(.trailing, 8)
            Button {
                if modele.preparerRapport() { openWindow(id: "rapport") }
            } label: { Label("Rapport PDF", systemImage: "doc.richtext") }
                .disabled(modele.rapportIndisponible != nil)
                .help(modele.rapportIndisponible ?? "Rapport PDF de la dernière série terminée, à montrer au médecin : aperçu, enregistrement, impression (⌘R)")
            Button { openWindow(id: "statistiques") } label: { Label("Statistiques", systemImage: "chart.xyaxis.line") }
                .help("Moyennes de toutes les séries terminées, par année, par mois et par série, avec graphique d'évolution (⌘T)")
            Button { openWindow(id: "archives") } label: { Label("Archives", systemImage: "archivebox") }
                .help("Séries terminées et abandonnées ; rapport PDF de n'importe quelle série terminée (⇧⌘A)")
            Button { modele.feuille = .conseils } label: { Label("Bien mesurer", systemImage: "heart.text.clipboard") }
                .help("Conseils officiels : règle des 3, avant et pendant la mesure, choix de l'appareil (⌘?)")
            Button { openSettings() } label: { Label("Identité", systemImage: "person.text.rectangle") }
                .help("Nom, prénom, date de naissance et tensiomètre, imprimés sur les rapports (⌘,)")
        }
        .padding(.horizontal, 20).padding(.vertical, 12)
    }
}

/// Bandeau du mode simulation.
private struct BandeauSimulation: View {
    var body: some View {
        Label("SIMULATION : série séparée (dossier « simulation »), sans contrôle des heures ni identité obligatoire. "
              + "La vraie série n'est pas touchée.", systemImage: "testtube.2")
            .font(.callout.weight(.semibold))
            .foregroundStyle(Color(hex: "#8a3c00"))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20).padding(.vertical, 8)
            .background(Color(hex: "#ffe0b2"))
    }
}

/// Prochaine mesure, ou motif du refus.
private struct ProchaineMesure: View {
    @Environment(AppModele.self) private var modele
    @State private var confirmerAbandon = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Prochaine mesure").font(.title3.bold()).foregroundStyle(Color.titreSection)
            switch modele.preparation {
            case .pret(let p):
                let (a, _) = p.serie.bornes(p.creneau)
                Text(p.creneau.libelle.prefix(1).uppercased() + p.creneau.libelle.dropFirst())
                    .font(.title2.weight(.semibold))
                Text(modele.simulation ? "Simulation : mesure acceptée à toute heure."
                                       : "\(Formats.jourSemaineLong(a.jour)), \(Formats.fenetre(p.creneau.seance))")
                    .foregroundStyle(.secondary)
                if !p.aArchiver.isEmpty {
                    // Série complète ou séance manquée : l'archivage ne se fera qu'à l'enregistrement de la mesure.
                    Message(texte: (p.messages + ["L'archivage se fera à l'enregistrement de cette mesure."]).joined(separator: "\n"),
                            niveau: p.aArchiver.contains { $0.etat == .abandonnee } ? .jaune : .gris)
                } else {
                        ForEach(p.messages, id: \.self) { Text($0).font(.callout) }
                }
            case .refus(let r):
                Message(texte: r.messages.joined(separator: "\n"), niveau: r.motif == .seanceManquee ? .rouge : .gris)
                if let s = modele.serieAAbandonner {
                    Button("Archiver la série comme abandonnée…") { confirmerAbandon = true }
                        .confirmationDialog("Archiver la série du \(Formats.date(s.debut)) comme abandonnée ?",
                                            isPresented: $confirmerAbandon, titleVisibility: .visible) {
                            Button("Archiver comme abandonnée", role: .destructive) { modele.abandonnerSerie() }
                            Button("Annuler", role: .cancel) {}
                        } message: {
                            Text("\(s.mesures.count) mesure(s). Une série abandonnée reste dans les archives mais ne compte pas "
                                 + "dans les statistiques. Une nouvelle série pourra commencer le matin.")
                        }
                }
            case nil:
                if let e = modele.erreur { Message(texte: e, niveau: .rouge) }
            }
        }
    }
}

/// Champs systolique, diastolique, pouls et bouton Enregistrer.
private struct FormulaireMesure: View {
    @Environment(AppModele.self) private var modele
    @State private var sys = ""
    @State private var dia = ""
    @State private var pouls = ""
    @FocusState private var champ: Champ?
    enum Champ { case sys, dia, pouls }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 8) {
                GridRow {
                    Text("Systolique"); champTexte($sys, .sys); Text("mmHg").foregroundStyle(.secondary)
                }
                GridRow {
                    Text("Diastolique"); champTexte($dia, .dia); Text("mmHg").foregroundStyle(.secondary)
                }
                GridRow {
                    Text("Pouls"); champTexte($pouls, .pouls); Text("/min (facultatif)").foregroundStyle(.secondary)
                }
            }
            Button(action: valider) {
                Text("Enregistrer").frame(maxWidth: .infinity)
            }
            .keyboardShortcut(.defaultAction)
            .controlSize(.large)
            .disabled(!modele.peutMesurer)
        }
        .padding(14)
        .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 10))
        .onAppear { champ = .sys }
    }

    private func valider() {
        guard modele.peutMesurer else { return }
        if modele.enregistrer(sys: sys, dia: dia, pouls: pouls) {
            sys = ""; dia = ""; pouls = ""
        }
        champ = .sys
    }

    private func champTexte(_ t: Binding<String>, _ c: Champ) -> some View {
        TextField("", text: t)
            .textFieldStyle(.roundedBorder)
            .font(.title3.monospacedDigit())
            .frame(width: 90)
            .focused($champ, equals: c)
            .disabled(!modele.peutMesurer)
            .onSubmit {
                switch c {
                case .sys: champ = .dia
                case .dia: champ = .pouls
                case .pouls: valider()     // Entrée dans le dernier champ = Enregistrer
                }
            }
    }
}

/// Rappel de la règle des 3 (Assurance maladie) ; détail dans « Bien mesurer sa tension ».
private struct Consignes: View {
    @Environment(AppModele.self) private var modele
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Comment mesurer").font(.headline).foregroundStyle(Color.titreSection)
            Group {
                Text("• Assis, au calme depuis 5 minutes, sans parler, le bras posé sur la table, brassard à hauteur du cœur.")
                Text("• Matin : avant le petit-déjeuner et avant les médicaments. Soir : avant le coucher.")
                Text("• 3 mesures espacées de 1 à 2 minutes, matin et soir, 3 jours de suite.")
                Text("• Saisir les mesures juste après la séance, une à la suite de l'autre : l'heure de la saisie compte comme heure de la mesure.")
            }
            .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Button("Tous les conseils…") { modele.feuille = .conseils }
                .buttonStyle(.link).font(.callout)
        }
    }
}

/// Message coloré selon le niveau.
struct Message: View {
    let texte: String
    let niveau: Niveau
    var body: some View {
        Text(texte)
            .font(.callout)
            .foregroundStyle(niveau.texte)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(8)
            .background(niveau.fond, in: RoundedRectangle(cornerRadius: 6))
    }
}

/// Résultat de la dernière action.
private struct BlocRetour: View {
    let retour: Retour
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(retour.lignes.enumerated()), id: \.offset) { _, l in
                Text(l)
                    .fontWeight(l.hasPrefix("Enregistré") || l.hasPrefix("Série terminée") ? .semibold : .regular)
                    .foregroundStyle(l.hasPrefix("Enregistré") ? (retour.niveau ?? retour.ton.niveau).texte : retour.ton.niveau.texte)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .font(.callout)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(retour.ton.niveau.fond, in: RoundedRectangle(cornerRadius: 8))
        .textSelection(.enabled)
    }
}

/// Bandeau des essais : dossier de données et heure simulée.
private struct PiedEssai: View {
    @Environment(AppModele.self) private var modele
    var body: some View {
        HStack(spacing: 16) {
            if modele.heureSimulee {
                Label("Heure simulée : \(Formats.date(modele.maintenant.jour)) \(Formats.heure(modele.maintenant))",
                      systemImage: "clock.badge.exclamationmark")
            }
            if modele.dossierEssai {
                Label("Données : \(modele.racine.path)", systemImage: "folder").lineLimit(1).truncationMode(.middle)
            }
            Spacer()
        }
        .font(.caption)
        .foregroundStyle(Niveau.jaune.texte)
        .padding(.horizontal, 20).padding(.vertical, 6)
        .background(Niveau.jaune.fond)
    }
}
