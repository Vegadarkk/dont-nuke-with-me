# Forks GitHub (Vegadarkk) utiles à Don't Nuke With Me

Note du 13/12/2026, rédigée par la session « hub » de Claude à la demande d'Adark, pour la session Unity Spark.
Source : liste live des 103 forks du compte Vegadarkk (API GitHub). Rien n'est cloné ni installé : à tirer seulement si le besoin se présente.
Contexte lu dans le repo : portage Spark (Luau) vers Unity C#, vraie carte de Tacoma via OSM (tools/osm_extract.py, osm_to_unity.py), pipeline d'assets Poly Haven / ambientCG / Asset Store.

## Priorité haute
- **unity-agent-plugin** (licence non déclarée) : plugin Unity pour agents tiers. À comparer au MCP officiel Unity (com.unity.ai.assistant) déjà actif sur le PC (bridge « Running », intégration Claude Desktop configurée, connexion à approuver dans Project Settings > AI > Unity MCP Server).
- **glTF-Transform** (MIT) et **meshoptimizer** (MIT) : compresser et alléger les ~6 600 bâtiments et les tuiles de décor (draw calls, poids). Utile avec docs/optimisation.md.
- **MapsModelsImporter** (GPL-3.0, add-on Blender) et **blosm** (add-on Blender : villes 3D Google, OSM, terrain) : alternative ou complément à l'extraction OSM actuelle, pour des bâtiments plus fidèles. GPL : outils de production seulement, rien dans le code du jeu. Vérifier les conditions d'utilisation de Google avant de livrer ces modèles dans un jeu publié.
- **blender-mcp-bridge** (MIT, 93 outils), **MifBlender** (737 outils), **rust-blender-mcp**, **blender-skills**, **arjun-blender-skills** : piloter Blender par agent (retopo, export FBX/glTF vers Unity).

## Priorité moyenne
- **building_tools** (MIT) : générer des bâtiments et intérieurs (abri, bunker, stations) dans Blender.
- **infinigen** (BSD-3) : végétation, rochers, terrains procéduraux (Kitsap, route).
- **material-maker** (MIT) : textures PBR procédurales ; **material-combiner-addon** et **ucupaint** : atlas de matériaux et couches de texture.
- **autoremesher** (MIT), **PyMeshLab** (GPL-3.0), **xatlas** (MIT), **UVgami** : retopologie, nettoyage, UV des modèles importés.
- **UniRig** (MIT), **Motion2MixamoRig** (Apache-2.0), **3d-animator-skill** (MIT) : rig et animation des PNJ de CrowdManager et de la police.
- **kokoro** (Apache-2.0) : voix locale pour NewsManager (bulletins radio/TV) et dialogues ; **VoiceStudio** (AGPL-3.0, usage personnel seulement) : clonage de voix.
- **tripo-python-sdk** (MIT) : objets 3D à partir de texte ou d'image (accessoires de l'abri) ; **anyscene** et **anymachine** : props et mécanismes.
- **claude-mem**, **skills** (mattpocock), **andrej-karpathy-skills**, **ponytail**, **TokenEconomizer** : méthode et économie de tokens sur un portage de 125 scripts.
- **spell-vfx-pack** (Three.js/WebGPU) : référence d'effets temps réel à porter en VFX Graph (frappe, retombées).

## À lire, pas encore évalués
- **manifest** : skill « une entrée, toutes les pièces listées et branchées » (ville, donjon) : à lire pour voir s'il aide à structurer les scènes.
- **manhattan-free-roam** (licence non déclarée) : ville OSM jouable en Three.js, référence de streaming de ville.

## Hors sujet pour ce jeu
Trading, candidatures, ESP32, LiDAR, RuView, CAO (build123d), vidéo (remotion, hyperframes, OpenMontage) sauf pour une bande-annonce.

## Rappels de licence
GPL/AGPL (MapsModelsImporter, PyMeshLab, UVgami, VoiceStudio, OpenMontage) : outils de production ou usage personnel, jamais dans le code livré sans l'accord d'Adark.
