// AideVue.swift : fenêtre « Aide de Tension » (principe, utilisation, règles, données).
import SwiftUI
import TensionCore

struct AideVue: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Tension \(Tension.version) — automesure de la tension artérielle (règle des 3)").font(.title2.bold())
                    .foregroundStyle(Color.titreSection)
                bloc("Principe", [
                    "3 mesures le matin (\(Formats.fenetre(.matin))) et 3 le soir (\(Formats.fenetre(.soir))), pendant 3 jours de suite : 18 mesures.",
                    "Assis, au calme depuis 5 minutes, 1 à 2 minutes entre deux mesures. Conseils détaillés : Aide › Bien mesurer sa tension (⌘?).",
                    "Saisir les mesures juste après la séance, une à la suite de l'autre : l'heure de la saisie compte comme heure de la mesure.",
                ])
                bloc("Utilisation", [
                    "**Fenêtre principale** : prochaine mesure, saisie (Entrée passe au champ suivant ; dans Pouls, Entrée enregistre), grille de la série et moyennes.",
                    "**Rapport PDF de la série** (⌘R) : série en cours si elle est complète, sinon dernière série terminée. Aperçu, Enregistrer sous (⌘S), Imprimer (⌘P).",
                    "**Statistiques** (⌘T) : toutes les séries complètes, par année, par mois, par série, avec le graphique d'évolution ; PDF (⇧⌘T).",
                    "**Archives** (⇧⌘A) : séries terminées et abandonnées ; rapport PDF d'une série terminée.",
                    "**Mode simulation** (⇧⌘S) : série séparée, sans contrôle des heures, au nom d'une personne de test (DUPONT JEAN), pour essayer l'application. La première fois, une série d'exemple complète y est archivée. La vraie série n'est pas touchée.",
                    "**Remettre à zéro la série en cours…** (menu Fichier) : efface définitivement la série en cours, après confirmation. Les archives ne sont jamais touchées.",
                    "**Démonstration** et **Démonstration complète** (menu Aide) : valeurs inventées, jamais enregistrées.",
                    "**Réglages** (⌘,) : nom, prénom et date de naissance (obligatoires pour mesurer et pour les rapports, sauf en simulation).",
                ])
                bloc("Règles", [
                    "La série commence par une mesure du matin ; les séances se suivent (jour 1 matin, jour 1 soir, jour 2 matin…).",
                    "Une séance manquée fait recommencer la série : la série est archivée comme abandonnée (le matin, à l'enregistrement de la mesure suivante ; sinon après confirmation).",
                    "Seuil de l'automesure : moyenne ≥ 135/85 mmHg, soit 13,5/8,5 dans l'usage courant (à montrer au médecin).",
                    "Valeurs en mmHg, comme sur le tensiomètre : « 13/8 » dans l'usage courant correspond à 130/80 mmHg.",
                ])
                bloc("Données", [
                    "Sur ce Mac seulement : ~/Library/Application Support/Tension (fichiers JSON). Dossier « simulation » pour le mode simulation.",
                    "Chaque série complète est archivée pour les statistiques ; une série abandonnée est archivée à part et n'est pas comptée.",
                ])
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
            .textSelection(.enabled)
        }
        .frame(minWidth: 620, minHeight: 520)
    }

    private func bloc(_ titre: String, _ points: [String]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(titre).font(.headline).foregroundStyle(Color.titreSection)
            ForEach(points, id: \.self) { p in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("•")
                    Text(LocalizedStringKey(p)).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .font(.callout)
    }
}
