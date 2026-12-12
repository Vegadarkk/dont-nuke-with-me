# Don't Nuke With Me : backlog "Optimisation"

Phase menée par Claude une fois le gros des mécaniques fini dans Spark (décision d'Adark, 11/12/2026).

## Scripts (coût principal : Luau sur le thread principal)
- Profilage de tous les scripts, dans toutes les scènes : ms/frame, fréquence, nombre d'instances, classement.
- Fréquence de mise à jour selon la distance à Aaron (proche 10 Hz, moyen 2 Hz, loin ou hors écran : gelé).
- Une boucle centrale unique au lieu d'un Update par objet (PNJ, étiquettes, lampadaires, pool de lumières, portes, trafic).
- Cache des composants et des objets : pas de Find/GetComponent ni d'allocation dans les boucles.
- Grille spatiale pour les requêtes de proximité.
- Raycasts groupés et étalés sur plusieurs frames.
- Étiquettes UI reconstruites seulement quand leur texte change.
- Suppression des scripts morts ou en double.

## Scène et rendu
- Fusion des meshes statiques. Elle échoue dans Spark : à faire dans Unity.
- Objectif : moins de 2 000 objets dans la ville (6 680 aujourd'hui).
- Intérieurs chargés à la demande.
- Mode test F9 (décor masqué) : 15,4 → 16,5 FPS seulement.

## Mesures de référence (rue de nuit)
- 11/12 : 16,5 FPS, 3 235 objets actifs, 15 lumières, 2,47 Go de mémoire de page.

## Passe d'optimisation Spark du 11/12 (p32)
| Scène | Avant | Après |
|---|---|---|
| Rue de nuit | 22,7 FPS, Lua 17,5 ms | 24,2 FPS, Lua 12,2 ms |
| Supermarché | 21,6 FPS, Lua 22,9 ms | 42,1 FPS, Lua 2,7 ms |
| Map 1, salle de contrôle | non mesuré | 49,4 FPS, Lua 2,6 ms |
| Abri | non mesuré | 63,3 FPS, Lua 2,0 ms |

Ce qui a été corrigé :
- la foule de la rue est mise en pause quand Aaron est à l'intérieur ;
- l'overlay de paroles passe de 4,7 à 0,9 ms ;
- les postes de garde se mettent à jour selon la distance.

Pas construit : la boucle centrale, la grille spatiale et les raycasts étalés. Spark les juge inutiles au vu du profil.

Reste à faire : en rue, environ 29 ms par frame hors Lua (rendu, physique, navigation). À profiler côté moteur dans Unity.
