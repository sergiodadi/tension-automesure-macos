// ConseilsVue.swift : « Bien mesurer sa tension », affiché au premier lancement et par Aide (⌘?).
// Règle des 3, préparation, position et appareil : Assurance maladie, ameli.fr, « Comment prendre sa tension
// artérielle à domicile ? » (11/05/2026) et « Symptômes et diagnostic de l'hypertension artérielle » (28/09/2026).
// « Avec l'application » et « Prudence » : propres à l'application (non tirés d'ameli.fr).
import SwiftUI
import TensionCore

struct ConseilsVue: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(AppModele.cleConseils) private var auDemarrage = true

    /// Sources officielles (les mêmes que dans le README).
    static let sources: [(organisme: String, titre: String, url: URL)] = [
        ("Assurance maladie (ameli.fr)", "Comment prendre sa tension artérielle à domicile ?",
         URL(string: "https://www.ameli.fr/assure/sante/bons-gestes/soins/prendre-tension-arterielle-domicile")!),
        ("Haute Autorité de santé (HAS)", "Automesure tensionnelle",
         URL(string: "https://www.has-sante.fr/jcms/c_2059286/fr/automesure-tensionnelle")!),
        ("Société française d'hypertension artérielle", "Recommandation 2018 sur la mesure de la pression artérielle",
         URL(string: "https://www.portailvasculaire.fr/sites/default/files/docs/2018_sfhta_mesure_pa.pdf")!),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Bien mesurer sa tension").font(.title.bold())
                Text("Automesure tensionnelle : la « règle des 3 »").font(.title3)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 24).padding(.vertical, 16)
            .background(Color.bandeau)

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    section("La règle des 3", "calendar", [
                        "**3 mesures le matin**, avant le petit-déjeuner et avant de prendre ses médicaments.",
                        "**3 mesures le soir**, avant le coucher.",
                        "**À 1 à 2 minutes d'intervalle**, pendant **3 jours de suite** : 18 mesures en tout.",
                        "En automesure, la tension est normale si la moyenne est **inférieure à 135/85 mmHg** (13,5/8,5).",
                        "En France, on dit souvent « 13/8 » pour 130/80 : ce sont des centimètres de mercure. Le tensiomètre "
                            + "et l'application utilisent les millimètres de mercure (mmHg) : saisir les valeurs telles "
                            + "qu'elles s'affichent (par exemple 132 et 84).",
                    ])
                    section("Avant de mesurer", "cup.and.saucer", [
                        "Pendant les 30 minutes qui précèdent : pas d'exercice physique, pas de tabac, pas de repas, "
                            + "pas de café ni d'autre boisson contenant de la caféine.",
                        "S'installer dans une pièce calme, à température confortable, et rester assis 3 à 5 minutes au repos.",
                    ])
                    section("Pendant la mesure", "figure.seated.side.left", [
                        "Assis sur une chaise, le dos appuyé contre le dossier, les jambes non croisées, les pieds à plat.",
                        "Le bras nu posé sur la table ; le brassard, mis dans le sens indiqué sur l'appareil, à hauteur du cœur.",
                        "Ne pas parler ni bouger, pendant les mesures et entre elles : parler augmente les valeurs.",
                        "Toujours le même bras. Si la tension diffère d'un bras à l'autre, le bras où elle est la plus élevée ; "
                            + "en cas d'écart important, en parler rapidement à son médecin traitant.",
                        "Un tensiomètre électronique de bras, validé, avec un brassard adapté au bras (éviter les appareils "
                            + "de poignet). En cas de doute sur l'appareil, demander conseil au pharmacien.",
                    ])
                    section("Avec l'application Tension", "macwindow", [
                        "**Saisir les mesures juste après la séance**, une à la suite de l'autre : l'heure de la saisie compte comme heure de la mesure.",
                        "Créneaux : le matin \(Formats.fenetre(.matin)), le soir \(Formats.fenetre(.soir)). "
                            + "En dehors, la mesure est refusée.",
                        "Une série commence toujours un matin. Une séance manquée fait recommencer la série.",
                        "En fin de série, montrer le relevé complet au médecin : c'est lui qui interprète la moyenne.",
                    ])
                    section("Prudence", "exclamationmark.triangle", [
                        "L'application aide à tenir le relevé : elle ne pose pas de diagnostic et n'est pas un dispositif médical.",
                        "Une valeur isolée ne suffit pas : c'est la moyenne de la série qui compte.",
                        "Ne pas modifier son traitement sans avis médical.",
                        "Valeurs très élevées répétées, ou malaise : contacter son médecin.",
                        "**Douleur dans la poitrine, essoufflement, faiblesse ou engourdissement d'un côté du corps, "
                            + "trouble de la parole ou de la vue : appeler le 15.**",
                    ], couleur: Niveau.rouge.texte)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Sources").font(.headline)
                        ForEach(ConseilsVue.sources, id: \.titre) { s in
                            HStack(spacing: 4) {
                                Text("\(s.organisme) :").foregroundStyle(.secondary)
                                Link(s.titre, destination: s.url)
                            }
                        }
                    }
                    .font(.callout)
                }
                .padding(24)
                .textSelection(.enabled)
            }

            Divider()
            HStack {
                Toggle("Afficher au démarrage", isOn: $auDemarrage)
                Spacer()
                Button("Fermer") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, 24).padding(.vertical, 12)
        }
        .frame(width: 640, height: 680)
    }

    private func section(_ titre: String, _ icone: String, _ points: [String], couleur: Color = .titreSection) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(titre, systemImage: icone).font(.headline).foregroundStyle(couleur)
            ForEach(points, id: \.self) { p in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("•")
                    Text(LocalizedStringKey(p)).fixedSize(horizontal: false, vertical: true)
                }
            }
            .font(.callout)
        }
    }
}
