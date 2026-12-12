# Guide de portage Spark (Luau) → Unity (C#)

## Principe
- Un script Spark = un MonoBehaviour C# du même nom. Chaque script commence par un bloc **PORT NOTES** : système, propriétés
  d'inspecteur, API appelée par les autres, scripts avec qui il parle, clés de config, clés de session. C'est la fiche de portage.
- Toutes les valeurs d'équilibrage sont dans `spark/spec/GameConfig.lua` (ITEMS, STORES, NUM, CLOTHES, TUNE) → un ScriptableObject
  `GameConfig` (ou JSON chargé au démarrage). La section 16 du GAME_SPEC liste les nombres encore codés en dur dans les scripts.
- `GAME_SPEC.md` est la référence fonctionnelle : flux de jeu, machines à états, quêtes, fins, objets, détail par système, sauvegarde,
  clés de session, décisions d'Adark, simplifications connues, perf.

## Correspondances d'API
| Spark (Luau) | Unity (C#) |
|---|---|
| `properties = { x = { type = float, default = 1 } }` | `[SerializeField] float x = 1f;` |
| `function awake/start/update/lateUpdate/onEnable()` | `Awake/Start/Update/LateUpdate/OnEnable()` |
| `go` / `self.x` | `gameObject` / champ `x` |
| `go.Find("Name")` (332 appels) | référence en inspecteur ou registre de services ; `GameObject.Find` à éviter en Update |
| `s:GetComponent("Inventory")` puis `inv.count(...)` | `GetComponent<Inventory>()` puis `inv.Count(...)` |
| `go.IsAlive(obj)` | `obj != null` |
| `go.GetGameObjectWithTagCount/At` | liste tenue par un manager (enregistrement en OnEnable) |
| `Input.GetKeyDown("e")` | Input System, actions rebindables (AZERTY ZQSD par défaut, QWERTY en option) |
| `Save.Read/Write/Exists/Delete` | fichier JSON dans `Application.persistentDataPath` |
| `SessionState.get/set` (clés texte) | classe `SessionState` typée (dictionnaire au début, puis champs) ; index des clés : section 13 |
| `Navigation.SamplePosition/CalculatePath/RandomPoint` | `NavMesh.SamplePosition/CalculatePath` |
| `Physics.Raycast/CheckSphere/OverlapCapsule/Linecast` | mêmes fonctions `Physics.*` |
| `Environment.fogDensity` | `RenderSettings.fogDensity` |
| `mr:SetOverrideFloat/SetTint/ClearTint` | `MaterialPropertyBlock` |
| `WorldText`, `Shape`, `Text`, `Button` | TextMeshPro, Image, TMP_Text, Button (uGUI) ou UI Toolkit |
| `loc.t(key)` / `loc.f(key, ...)` | table de localisation EN/FR (Unity Localization ou dictionnaire maison) |
| `x += 1`, `if a then b else c` (expression) | `x += 1`, `a ? b : c` |
| tables Lua `{}` | `Dictionary`, `List`, classes ou structs |

## Ordre de portage conseillé
1. Socle : GameConfig, SessionState, SaveSlot, SceneLoader, SessionBootstrap, TimeManager, Localization, Hud, Inventory, MoneyManager.
2. Joueur et caméra : PlayerController, IsoCamera / FollowCamera, CutawayController, InteractionManager, Interactable, InspectionView.
3. Prologue (Map1_Station) : PrologueDirector, ClueManager, vues d'inspection (PC, tiroir, cadenas, casiers).
4. Ville : StoreManager, ShopUI, BankManager, TensionManager/Director, NewsManager, WeatherManager, DayNightCycle, CrowdManager, TrafficManager, PersuasionManager, police.
5. Frappe : StrikeDirector, FalloutWind, GridPower, HospitalPower.
6. Abri : ShelterManager, ShelterSim (770 lignes, le cœur), ShelterScreen, BunkerPrep, OutingDirector, SiegeDirector, LooterJobs, SewerSim.
7. Route et fins : RoadTrip, RoadSegment, EndingUI, Debrief.
8. Puis seulement : visuels, audio, assets définitifs, optimisation (voir docs/optimisation.md).

## Pièges connus
- Beaucoup de `go.Find` + `GetComponent` à chaque frame : en C#, mettre en cache dès Start.
- Plusieurs scripts se cadencent à la main (`thrT`, ticks à 10 Hz) : garder ce découpage ou passer par une boucle centrale.
- Les clés de session sont des chaînes libres (`"door." .. id`, `"picked." .. id`) : garder une classe d'accès unique pour éviter les fautes de frappe.
- Le script `Pedestrian` cité dans le GAME_SPEC n'existe plus dans le draft : la logique piétons est dans CrowdManager.
- Les `GAME_SPEC.lua` et tests (GroundAudit, NpcWallAudit, PathBudget, TestMode) sont des outils de test : à garder hors build.
