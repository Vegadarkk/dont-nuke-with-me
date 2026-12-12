# Paquet de transfert Spark → Unity (Don't Nuke With Me)

Spark n'exporte pas de projet. Ce dossier rassemble ce qu'il faut pour reconstruire le jeu dans Unity Editor sur le PC fixe.

| Dossier | Contenu | Source | État |
|---|---|---|---|
| scripts/ | 125 scripts du draft (Luau), un fichier par script | Onglet Editor de Spark, lu dans le navigateur | Extrait le 12/12 (vérifié : longueur et empreinte identiques à Spark) |
| spec/ | GAME_SPEC.md (spec complète, 4 188 lignes), GameConfig.lua (toutes les valeurs). Textes EN/FR : scripts/Localization.lua | Fichiers du draft | Extrait le 12/12 |
| scene/ | Points d'interaction par carte, liste des scènes et des assets générés. Coordonnées : à venir (script SCENE_LAYOUT demandé à Spark) | GAME_SPEC + projet Spark | Partiel |
| PORTAGE.md | Guide Luau → C# : correspondances d'API, ordre de portage, pièges (à la racine du repo) | Rédigé par Claude | Fait |

Docs déjà prêts dans le dossier parent : brief-vs-built.md (concept vs construit), audit-concept.md, optimisation.md (refactors prévus au portage).

Spark continue d'évoluer : extraction finale juste avant la bascule.
