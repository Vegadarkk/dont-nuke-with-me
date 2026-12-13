# Cartes et assets du draft Spark

## Scènes (13)
MainMenu, Map1_Station (prologue), Scene (ville de Tacoma, semaine du 14 au 21 sept.), Shelter, Sewers, Outing, Siege,
Road1_SouthTacoma, Road2_I5, Road2_Lakewood, Road_Bivouac, Road3_Detour, Road4_Checkpoint.

## Ce qui est déjà là
- `locations-par-carte.md` : tous les points d'interaction de chaque carte (type, id, nom, clue/flag/scène liés), tirés du GAME_SPEC.
- La logique de placement dynamique (piétons, trafic, pillards, sorties) est dans les scripts (CrowdManager, CityGraph, TrafficManager, OutingDirector, SiegeDirector, RoadSegment).

## Coordonnées des scènes : `SCENE_LAYOUT.lua`
Écrit par Spark le 13 déc. 2026 et extrait tel quel (174 994 caractères, 1 867 lignes, vérifié octet par octet).
Pour chacune des 13 scènes : objets racines, structures (bâtiments, intérieurs, zones), routes, points d'interaction
(kind, locationId, rayon) et spawns/sorties, avec position, rotation (euler), échelle et taille (bornes de rendu) en
coordonnées monde Unity (mètres, +y haut, +z nord, +x est). Les objets créés à l'exécution (foule, trafic, combattants)
n'y sont pas : leurs scripts les créent. Les groupes de décor (Deco_*, lampadaires, Ambient Life) ne sont listés qu'en racines.

## Assets générés dans Spark (dossier Assets/Spark)
Modèles .glb (personnages, rigs, tenues A/B, chien), concepts .png, sons .mp3. À télécharger si Spark le permet, sinon à refaire
(bibliothèques Unity ou Tripo, comme prévu par Adark). Les visuels ne sont pas prioritaires.

- Aaron : Aaron Cole.glb, Aaron crouch idle.glb, Aaron crouch walk.glb, concepts v3/v4/v5 (.png) — choix d'Adark : v3 option 2 (barbe plus fournie)
- Personnages (modèle + rig + 2 tenues) : Child boy, Child girl, Elderly man, Firefighter, Jogger man, Jogger woman, Mail carrier,
  Man business casual, Man flannel heavyset, Young man hoodie, Paramedic, Police officer, Soldier, Store clerk, Teen boy, Teen girl,
  Woman cardigan 50s, Woman denim jacket, Woman trench coat, Pedestrian Commuter / Dock Worker / Retiree / Student
- Chien : Dog.glb, dog-walk-1.glb, dog-walk-2.glb
- Sons : Bus air brakes, Car horn, Crowd murmur loop, Harbor gulls loop, Helicopter flyby, Rain loop, Shop music loop, Traffic loop
- Animations de base (StarterAssetsThirdPerson) : idle, walk, run, jump start / in air / land
