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

**Bien mesurer sa tension** : conseils affichés au premier lancement (et par Aide › ⌘?)

![Bien mesurer sa tension](docs/bien-mesurer.png)

## Fonctionnement

- Saisir chaque mesure **juste après l'avoir prise** : l'heure de la saisie est l'heure de la mesure.
- Séance du **matin entre 06h00 et 09h59**, du **soir entre 19h00 et 22h59**.
- Une série commence toujours par un matin ; les séances se suivent (jour 1 matin, jour 1 soir, jour 2 matin…).
- **Séance manquée = la série recommence** : l'ancienne est archivée comme « abandonnée » et n'entre pas dans
  les statistiques (le matin, à l'enregistrement de la mesure suivante ; le reste du temps, après confirmation).
- Moins d'une minute entre deux mesures d'une même séance : simple avertissement (il est conseillé d'attendre
  1 à 2 minutes).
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
| Mode simulation : série séparée, sans contrôle des heures, pour essayer | Fichier, ⇧⌘S |
| Remettre à zéro la série en cours (effacement définitif, après confirmation) | Fichier |
| Bien mesurer sa tension ; Aide de Tension | Aide, ⌘? |
| Démonstration ; Démonstration complète (valeurs inventées, jamais enregistrées) | Aide |

Dans l'aperçu d'un rapport : Enregistrer sous (⌘S), Imprimer (⌘P).

## Données

Tout reste **sur le Mac**, dans `~/Library/Application Support/Tension/` (dossier en 700, fichiers en 600) :
`identite.json`, `tensiometre.json`, `serie-en-cours.json`, `archives/serie-<début>-<état>-<horodatage>.json`, et `simulation/`
pour le mode simulation (JSON lisible). Pas de réseau, pas de compte, pas de mail.

## Installation (depuis les sources)

Prérequis : macOS 26 (Apple Silicon), Xcode ou les outils en ligne de commande avec Swift 6.2 ou plus récent.
Aucune dépendance externe.

```bash
git clone https://github.com/sergiodadi/tension-automesure-macos.git
cd tension-automesure-macos
swift test                    # tests (règles, calculs, format, rapports PDF)
scripts/build-app.sh          # construit et installe /Applications/Tension.app (signature ad hoc)
```

L'application est signée « ad hoc », sans certificat de développeur Apple ni notarisation.

- **Construite depuis les sources** (ci-dessus), elle s'ouvre normalement : elle n'a jamais été téléchargée.
- **Copie téléchargée** (fichier .zip d'une release, AirDrop, messagerie) : macOS la met en quarantaine et
  refuse de l'ouvrir (« Tension est endommagé » ou « ne peut pas être vérifié »). Le clic droit › Ouvrir ne
  suffit plus sur les versions récentes de macOS. Après l'avoir copiée dans Applications, au choix :
  - Réglages Système › Confidentialité et sécurité › « Ouvrir quand même », après une première tentative ;
  - ou dans le Terminal : `xattr -dr com.apple.quarantine /Applications/Tension.app`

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

## Licence

[MIT](LICENSE) — voir aussi [CHANGELOG.md](CHANGELOG.md).
