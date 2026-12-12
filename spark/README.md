# Paquet de transfert Spark → Unity (Don't Nuke With Me)

Spark n'exporte pas de projet. Ce dossier rassemble ce qu'il faut pour reconstruire le jeu dans Unity Editor sur le PC fixe.

| Dossier | Contenu | Source | État |
|---|---|---|---|
| scripts/ | Tous les scripts du draft (Luau), un fichier par script, arborescence Spark conservée | Onglet Editor de Spark, lu dans le navigateur | À extraire (quand Spark est au repos) |
| spec/ | GAME_SPEC (règles, constantes, bugs corrigés), GameConfig / TUNE (toutes les valeurs), textes EN/FR | Fichiers du draft | À extraire |
| scene/ | Liste des objets par scène : nom, parent, position, rotation, taille, composants | Hiérarchie Spark | À extraire |
| PORTAGE.md | Guide Luau → C# : correspondances d'API, ordre de portage, pièges | Rédigé par Claude | À écrire |

Docs déjà prêts dans le dossier parent : brief-vs-built.md (concept vs construit), audit-concept.md, optimisation.md (refactors prévus au portage).

Spark continue d'évoluer : extraction finale juste avant la bascule.
