# Cartes et assets du draft Spark

## Scènes (13)
MainMenu, Map1_Station (prologue), Scene (ville de Tacoma, semaine du 14 au 21 sept.), Shelter, Sewers, Outing, Siege,
Road1_SouthTacoma, Road2_I5, Road2_Lakewood, Road_Bivouac, Road3_Detour, Road4_Checkpoint.

## Ce qui est déjà là
- `locations-par-carte.md` : tous les points d'interaction de chaque carte (type, id, nom, clue/flag/scène liés), tirés du GAME_SPEC.
- La logique de placement dynamique (piétons, trafic, pillards, sorties) est dans les scripts (CrowdManager, CityGraph, TrafficManager, OutingDirector, SiegeDirector, RoadSegment).

## À faire (au retour des crédits Spark)
Les positions exactes des objets (bâtiments, routes, points d'interaction, spawns) ne sont pas lisibles proprement depuis le navigateur
(≈6 000 objets dans la ville). Plan : demander à Spark un script-note SCENE_LAYOUT (comme GAME_SPEC) qui liste, pour chaque scène,
les objets racines et les points clés avec position / rotation / échelle / taille, puis l'extraire ici.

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
