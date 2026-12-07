# Changelog

## 1.0.0 — 2026-12-07

Première version : portage macOS (SwiftUI) de `tension.sh` / `tension.py` 1.6.0.

- Saisie guidée de la mesure suivante (systolique, diastolique, pouls facultatif), mêmes règles que
  tension.py : créneaux 07h00–08h59 et 19h00–21h59, série commencée un matin, ordre des séances, séance
  manquée, avertissement sous une minute.
- Écart voulu : une séance manquée hors du matin n'archive la série comme abandonnée qu'après confirmation.
- Grille de la série en cours, moyennes par séance, par jour et totale, niveaux en couleur (seuil 135/85).
- Rapport PDF d'une série et PDF des statistiques (A4, mise en page des PDF de tension.py), aperçu,
  enregistrement, impression.
- Fenêtre Statistiques : séries complètes par année, par mois, par série, graphique d'évolution.
- Archives : séries terminées et abandonnées, rapport de n'importe quelle série terminée.
- Mode simulation, remise à zéro de la série en cours, démonstration et démonstration complète.
- Fenêtre « Bien mesurer sa tension » (conseils de l'Assurance maladie) au premier lancement.
- Données locales au format de tension.sh (dossiers 700, fichiers 600, écriture atomique).
