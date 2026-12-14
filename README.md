# Tension pour macOS — automesure de la tension artérielle (règle des 3)

Application macOS pour suivre l'**automesure tensionnelle à domicile** selon la « règle des 3 »
recommandée en France (HAS, Société française d'hypertension artérielle, Assurance maladie) :

- **3 mesures le matin** (avant le petit-déjeuner et les médicaments),
- **3 mesures le soir** (avant le coucher),
- **pendant 3 jours de suite**, soit **18 mesures**.

L'application guide chaque mesure, contrôle les horaires et l'ordre des séances, calcule les moyennes
(matin, soir, par jour, totale), les compare au seuil de l'automesure (**135/85 mmHg**) et produit un
**rapport PDF** à montrer au médecin. Les séries complètes sont archivées pour des **statistiques** par
mois, par année et par série, avec un graphique d'évolution.

> ⚠️ **Ce n'est pas un dispositif médical.** Le relevé aide à préparer une consultation ; il ne remplace
> ni l'avis d'un médecin ni un diagnostic. Ne modifiez pas votre traitement sans avis médical.

Toutes les copies d'écran et les exemples utilisent des **données inventées**.

**Fenêtre principale** : prochaine mesure, saisie, grille de la série en cours

![Fenêtre principale](docs/fenetre-principale.png)

**Statistiques** : toutes les séries complètes, graphique d'évolution, par année, par mois, par série

![Statistiques](docs/fenetre-statistiques.png)

**Rapports PDF** (A4, à enregistrer ou imprimer) : [exemple de série](docs/exemple-serie.pdf),
[exemple de statistiques](docs/exemple-statistiques.pdf)

| Rapport d'une série | Statistiques |
|---|---|
| ![Rapport d'une série](docs/apercu-serie.png) | ![Statistiques PDF](docs/apercu-statistiques.png) |

**Bien mesurer sa tension** : conseils officiels et leurs sources, affichés au premier lancement (et par Aide › ⌘?)

![Bien mesurer sa tension](docs/bien-mesurer.png)

## Fonctionnement

- Saisir les mesures **juste après la séance**, une à la suite de l'autre : l'heure de la saisie compte comme heure de la mesure.
- Séance du **matin entre 06h00 et 09h59**, du **soir entre 19h00 et 22h59**.
- Une série commence toujours par un matin ; les séances se suivent (jour 1 matin, jour 1 soir, jour 2 matin…).
- **Séance manquée = la série recommence** : l'ancienne est archivée comme « abandonnée » et n'entre pas dans
  les statistiques (le matin, à l'enregistrement de la mesure suivante ; le reste du temps, après confirmation).
- **Série complète = archivée automatiquement** dès la 18e mesure. Elle reste affichée dans la fenêtre principale
  (« Dernière série, terminée le … ») jusqu'à la première mesure de la série suivante, même des mois plus tard.
- Code couleur : vert sous 130/80, jaune de 130/80 à 134/84, rouge à partir de 135/85.
- Valeurs en **mmHg**, comme sur le tensiomètre. Dans l'usage courant on dit « 13/8 » (centimètres de mercure)
  pour 130/80 mmHg : l'application rappelle cet équivalent (seuil 135/85 = 13,5/8,5).
- Nom, prénom et date de naissance (Réglages, ⌘,) sont demandés au premier lancement : ils figurent sur les
  rapports et sont obligatoires pour mesurer.
- **Tensiomètre** (facultatif, dans la même fiche) : marque, modèle, appareil de bras ou de poignet, côté des
  mesures. Il figure sur les rapports ; chaque série garde l'appareil avec lequel elle a été faite. Menus des
  marques courantes et de leurs modèles **validés** (liste STRIDE BP publiée par ameli, mars 2025), ou saisie libre.

## Menus et raccourcis

| Fonction | Où |
|---|---|
| Rapport PDF de la série (série en cours complète, sinon dernière série terminée) | Fichier, ⌘R |
| Statistiques ; PDF des statistiques | Fichier, ⌘T ; ⇧⌘T |
| Archives (séries terminées et abandonnées, rapport d'une série terminée) | Fichier, ⇧⌘A |
| Mode simulation : série séparée, sans contrôle des heures, pour essayer (une série d'exemple complète au départ) | Fichier, ⇧⌘S |
| Remettre à zéro la série en cours (effacement définitif, après confirmation) | Fichier |
| Bien mesurer sa tension ; Aide de Tension | Aide, ⌘? |
| Démonstration ; Démonstration complète (valeurs inventées, jamais enregistrées) | Aide |

Dans l'aperçu d'un rapport : Enregistrer sous (⌘S), Imprimer (⌘P).

## Données

Tout reste **sur le Mac**, dans `~/Library/Application Support/Tension/` (dossier en 700, fichiers en 600) :
`identite.json`, `tensiometre.json`, `serie-en-cours.json`, `archives/serie-<début>-<état>-<horodatage>.json`, et `simulation/`
pour le mode simulation (JSON lisible). Pas de réseau, pas de compte, pas de mail.

## Installation

Configuration requise : **macOS 26 (Tahoe)**, Mac **Apple Silicon** (M1 ou plus récent).

### Télécharger l'application

1. Dans [Releases](https://github.com/sergiodadi/tension-automesure-macos/releases), télécharger le fichier
   **Tension-<version>.zip**.
2. Double-cliquer sur le .zip (dossier Téléchargements) : l'application **Tension** apparaît.
3. La glisser dans le dossier **Applications**.
4. Au premier lancement, macOS la bloque (« Apple n'a pas pu confirmer… » ou « Tension est endommagé ») :
   l'application est signée « ad hoc », sans certificat de développeur Apple ni notarisation. Cliquer sur
   **Terminé** ou **Annuler** (pas « Placer dans la corbeille »).
5. Ouvrir **Réglages Système › Confidentialité et sécurité**, puis cliquer sur **« Ouvrir quand même »** à la
   ligne concernant Tension et confirmer. C'est à faire une seule fois.

Si le bouton n'apparaît pas, retirer la quarantaine dans le Terminal :
`xattr -dr com.apple.quarantine /Applications/Tension.app`

### Depuis les sources

Prérequis : Xcode ou les outils en ligne de commande avec Swift 6.2 ou plus récent. Aucune dépendance externe.

```bash
git clone https://github.com/sergiodadi/tension-automesure-macos.git
cd tension-automesure-macos
swift test                    # tests (règles, calculs, format, rapports PDF)
scripts/build-app.sh          # construit et installe /Applications/Tension.app (signature ad hoc)
```

Construite sur le Mac, l'application s'ouvre normalement (elle n'a pas été téléchargée, donc pas de quarantaine).

### Essais sans toucher aux vraies données

```bash
cp -R Tests/TensionCoreTests/exemples /tmp/essai-tension
open /Applications/Tension.app --args --dossier /tmp/essai-tension --maintenant 2026-03-09T20:30
```

`--dossier` choisit un autre dossier de données, `--maintenant` fixe l'heure (format `AAAA-MM-JJTHH:MM`).

## Sources des conseils

- Assurance maladie (ameli.fr) : [Comment prendre sa tension artérielle à domicile ?](https://www.ameli.fr/assure/sante/bons-gestes/soins/prendre-tension-arterielle-domicile)
- HAS : [Automesure tensionnelle](https://www.has-sante.fr/jcms/c_2059286/fr/automesure-tensionnelle)
- SFHTA : [Recommandation 2018 sur la mesure de la pression artérielle](https://www.portailvasculaire.fr/sites/default/files/docs/2018_sfhta_mesure_pa.pdf)

## Bugs, suggestions, questions

Dans l'onglet [Issues](https://github.com/sergiodadi/tension-automesure-macos/issues) (bouton « New issue »).
**Ne jamais y publier de vraies mesures** ni d'information personnelle de santé.

## Licence

[MIT](LICENSE) — voir aussi [CHANGELOG.md](CHANGELOG.md).

---

Cette application a été conçue, testée et publiée avec l'aide de Claude, l'assistant IA d'Anthropic.

Les noms de tensiomètres cités sont des marques de leurs propriétaires respectifs. Tension est un projet indépendant, non affilié à ces fabricants.
