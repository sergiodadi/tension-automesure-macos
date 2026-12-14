# Changelog

## 1.0.2 — 2026-12-14

- Mode simulation : la première fois qu'on l'active (simulation vide, par exemple sur un nouveau compte),
  une série d'exemple complète (18 mesures inventées) y est archivée, pour que la fenêtre principale,
  les statistiques, les archives et les PDF montrent tout de suite des données.

## 1.0.1 — 2026-12-13

- Mode simulation et démonstrations : nom d'une personne de test (DUPONT JEAN) dans la fenêtre,
  les statistiques et les PDF, au lieu du nom réel de l'utilisateur.

## 1.0.0 — 2026-12-10

Première version (SwiftUI).

- Saisie guidée de la mesure suivante (systolique, diastolique, pouls facultatif) : créneaux 06h00–09h59
  et 19h00–22h59, série commencée un matin, ordre des séances, séance manquée.
- Une séance manquée hors du matin n'archive la série comme abandonnée qu'après confirmation.
- Série complète archivée automatiquement dès la 18e mesure ; elle reste affichée jusqu'au début de la suivante.
- Grille de la série en cours, moyennes par séance, par jour et totale, niveaux en couleur (seuil 135/85).
- Rapport PDF d'une série et PDF des statistiques (A4), aperçu, enregistrement, impression.
- Fenêtre Statistiques : séries complètes par année, par mois, par série, graphique d'évolution.
- Archives : séries terminées et abandonnées, rapport de n'importe quelle série terminée.
- Mode simulation, remise à zéro de la série en cours, démonstration et démonstration complète.
- Fenêtre « Bien mesurer sa tension » (conseils de l'Assurance maladie) au premier lancement, avec ses sources
  (ameli, HAS, SFHTA).
- Lien vers la page GitHub de l'application dans la fenêtre principale et en pied des rapports PDF.
- Tensiomètre facultatif (marque, modèle, bras ou poignet, côté des mesures), recopié dans chaque série et
  imprimé sur les rapports ; choix parmi Omron, Microlife, Withings, Hartmann et Beurer et leurs modèles validés
  (liste STRIDE BP publiée par ameli le 21/03/2025), ou « Autre » en saisie libre.
- Valeurs en mmHg avec l'équivalent courant en centimètres de mercure (« 13/8 »).
- Bulles d'aide sur les boutons de la fenêtre principale ; bouton « Fermer » en bas à droite des fenêtres.
- Mode simulation clairement signalé (« à ne pas montrer au médecin ») jusque dans les PDF.
- Données locales en JSON (dossiers 700, fichiers 600, écriture atomique).
