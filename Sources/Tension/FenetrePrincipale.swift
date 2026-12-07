// FenetrePrincipale.swift : nom et âge, prochaine mesure, saisie, messages, grille de la série (tension.sh et -l).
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
            Divider()
            HStack(alignment: .top, spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        HeureMesure()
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
                        GrilleSerie(serie: modele.serie, fenetres: modele.fenetres, prochain: prochainCreneau)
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
        .sheet(isPresented: $modele.demandeIdentite) {
            IdentiteVue(mode: .premierLancement).environment(modele).padding(24).frame(width: 480)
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

    private var prochainCreneau: Creneau? {
        if case .pret(let p) = modele.preparation, p.serie.debut == modele.serie?.debut, !p.nouvelleSerie { return p.creneau }
        return nil
    }
}

/// Nom, date de naissance et âge ; identité manquante.
private struct EnTete: View {
    @Environment(AppModele.self) private var modele
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        HStack(spacing: 12) {
            if let i = modele.identite {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Nom : \(i.nomAffiche)").font(.headline)
                    if !modele.naissanceTexte.isEmpty { Text(modele.naissanceTexte).font(.callout) }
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
                Button("Renseigner…") { modele.demandeIdentite = true }
            }
            Spacer()
            Button { openSettings() } label: { Label("Identité", systemImage: "person.text.rectangle") }
                .help("Nom, prénom, date de naissance (Réglages)")
        }
        .padding(.horizontal, 20).padding(.vertical, 12)
    }
}

/// Heure à laquelle la mesure a été faite (préremplie avec l'heure actuelle ; à changer pour une mesure notée sur papier).
private struct HeureMesure: View {
    @Environment(AppModele.self) private var modele
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text("Mesure faite le").font(.headline)
                DatePicker("", selection: Binding(get: { modele.heureMesure.date },
                                                  set: { modele.choisirHeure(Instant(date: $0)) }),
                           displayedComponents: [.date, .hourAndMinute])
                    .labelsHidden()
                    .datePickerStyle(.field)
                    .fixedSize()
                Button("Maintenant") { modele.choisirHeure(nil) }
                    .disabled(modele.heureSuitMaintenant)
                    .help("Revenir à l'heure actuelle")
                    .fixedSize()
            }
            Text(modele.heureSuitMaintenant ? "Heure actuelle. Pour une mesure notée sur papier, indiquer l'heure où elle a été faite."
                                            : "Heure saisie : la mesure suivante sera proposée une minute plus tard.")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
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
                let (a, _) = p.serie.bornes(p.creneau, modele.fenetres)
                Text(p.creneau.libelle.prefix(1).uppercased() + p.creneau.libelle.dropFirst())
                    .font(.title2.weight(.semibold))
                Text("\(Formats.jourSemaineLong(a.jour)), \(Formats.fenetre(p.creneau.seance, modele.fenetres))")
                    .foregroundStyle(.secondary)
                if !p.aArchiver.isEmpty {
                    // Série complète ou séance manquée : l'archivage ne se fera qu'à l'enregistrement de la mesure.
                    Message(texte: (p.messages + ["L'archivage se fera à l'enregistrement de cette mesure."]).joined(separator: "\n"),
                            niveau: p.aArchiver.contains { $0.etat == .abandonnee } ? .jaune : .gris)
                } else {
                    ForEach(p.messages, id: \.self) { Text($0).font(.callout) }
                }
            case .refus(let r):
                Message(texte: r.messages.joined(separator: "\n"), niveau: r.motif == .tropTot ? .jaune : .rouge)
                if let s = modele.serieAAbandonner {
                    Button("Archiver la série comme abandonnée…") { confirmerAbandon = true }
                        .confirmationDialog("Archiver la série du \(Formats.date(s.debut)) comme abandonnée ?",
                                            isPresented: $confirmerAbandon, titleVisibility: .visible) {
                            Button("Archiver comme abandonnée", role: .destructive) { modele.abandonnerSerie() }
                            Button("Annuler (corriger l'heure de la mesure)", role: .cancel) {}
                        } message: {
                            Text("\(s.mesures.count) mesure(s). Une série abandonnée reste dans les archives mais ne compte pas "
                                 + "dans les statistiques. Si l'heure de la mesure est fausse, annule et corrige-la.")
                        }
                }
            case nil:
                if let e = modele.erreur { Message(texte: e, niveau: .rouge) }
            }
        }
    }
}

/// Heure de la mesure, champs systolique, diastolique, pouls et bouton Enregistrer.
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

/// Consignes de la règle des 3 (HAS, SFHTA, Académie de médecine, Assurance maladie).
private struct Consignes: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Comment mesurer").font(.headline).foregroundStyle(Color.titreSection)
            Group {
                Text("• Assis, au calme depuis 5 minutes, sans parler, l'avant-bras posé sur la table.")
                Text("• Matin : avant le petit-déjeuner et avant les médicaments. Soir : avant le coucher.")
                Text("• 3 mesures de suite, espacées de 1 à 2 minutes ; 3 jours de suite.")
                Text("• Noter chaque mesure (et son heure) ; la saisie peut se faire plus tard.")
            }
            .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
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
