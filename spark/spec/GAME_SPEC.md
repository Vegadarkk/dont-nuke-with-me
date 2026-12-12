<!-- Extrait tel quel du script-note GAME_SPEC du draft Spark (12/12/2026). Texte brut, en anglais. -->
```text
GAME SPEC - Don't Nuke With Me: Seven Days Before Kitsap
Generated 2026-12-10 from the Unity Spark draft (pre-production). This note script runs nothing: it is the
porting reference for the desktop Unity (C#) rebuild. Regenerate it at the end of every step.
Sections: 1 Porting rules | 2 Overview | 3 Game flow & scenes | 4 Systems index | 5 State machines |
6 Quests, puzzles & loot chains | 7 Endings | 8 Items | 9 Config (GameConfig, verbatim) |
10 Systems in detail (per script: purpose, port notes, named constants) | 11 Locations & interactions per map |
12 Save data | 13 Session keys index | 14 Design decisions log (owner) | 15 Known simplifications |
16 Config debt (numbers still inside scripts)

1. PORTING RULES (owner, from now on)
=====================================

1. Modular scripts: one system per script. Every script starts with a header comment (purpose) followed by a
   generated PORT NOTES block: system, inspector inputs, API other scripts call, events/hooks, systems it
   talks to, config keys read, session keys used.
2. Tuning numbers (doses, timers, probabilities, prices, damage, stock quantities, karma, morale, day
   thresholds) live in a few clearly named config tables (GameConfig first) instead of magic numbers.
   New code reads them through GameConfig; section 16 lists the numbers still to migrate.
3. This GAME SPEC is updated at the end of every step.

2. OVERVIEW
===========

Title: Don't Nuke With Me - Seven Days Before Kitsap
Genre: Realistic survival / preparation sim, isometric 3D
Pitch: Night-shift worker Aaron Cole learns a nuclear strike on Kitsap will hit on Sept 21 at 03:07. He has 7 days in Tacoma to gather proof, money, supplies and people, pick a shelter, survive up to 60 days underground, then reach a triage center.
Win: Reach the triage center alive; score = lives saved, with a debrief comparing choices to FEMA/Ready.gov/CDC/Kearny advice.
Lose: Outside a shelter at strike time, death by radiation/illness/attacks, or all group dead.
Pillars: Mechanics first, visuals last (owner priority, Sep 2025),Realistic, grounded preparation and survival,Data-driven, tunable numbers (one GameConfig table),Playable end to end at each stage,60 fps on the web, light imports

Design doc (owner brief):
MVP STAGES (each playable, keep going without waiting, short report per stage):
S1 Economy+inventory: GameConfig data table; inventory with weight/volume, Aaron carry limit, car trunk; money, bank revolving credit $5,000 (repaid 24 game-h later), car pawn; stores with stock that empties as panic rises (day 7 looting); store UI with cart; pharmacy prescription 14 doses, restock 3 days later (Diana asthmatic, 1 dose/day); gun shop; hardware camping stove/propane. Placeholder UI text.
S2 Map 1 prologue: night-shift round as control tutorial with objectives; clues: SCADA (Kitsap branch valve isolation Sep 21 02:45), confidential work order signed M. Lindqvist, pipeline map, Mikko leaving with 2 agents (placeholder figures), note in cigarette pack, unplugged monitor -> bunker coordinates + door code (exists). Clues -> phone Notes.
S3 City 7 days: gas cut Sep 20 ~03:00 (exists), persuasion of relatives/strangers with evidence (convinced/skeptic/hostile), suspicion gauge, arrest = 24 h in cell; Ray met only by helping him at the supermarket checkout; shelter choice (Ray's bunker, house basement, dug garden bunker, cave, secret valve vault); karma hidden (exists, badge).
S4 Strike night 21 Sep 03:07: outside shelter = death; inside = flash + shockwave -> shelter phase.
S5 Shelter phase up to 60 days, real time + acceleration: per-person water ~4 L/day, food, cooking/generator fuel, batteries, filters, hygiene, meds; perfect prep = 60 days for base group with zero margin; random events; per-member morale; chronic illness (morale>=90 no meds that day, 50-90 normal, <50 double); task assignment; simple crafting; outings with radiation dose by date/time/weather; refugees accept/refuse; looter attacks (prob up with bad karma); death choices for a body.
S6 Map 4 journey to triage center (departure timing = dose vs safety) + endings: lives saved + debrief vs real advice, flag game simplifications. Saves: one save-and-quit slot, deleted on load.
POLISH BACKLOG (do NOT do now): remaining 14 outfit variants (retexture runs finishing), traffic polish, ambient life, audio, guard cone styled like an editor frustum gizmo (soft gradient, glowing edges, 2D on ground).
OPEN AUDIT ITEMS (owner list, Dec 2026; built in this order, one at a time; [x] = done, with its GAME SPEC section):
[x] Raid cooldowns for every repelled attack (section 45)
[x] Hospital backup generator (section 45)
[x] Gas cut: stove rush, dead home appliances, shelter meals need a heat source (section 46)
[x] No gas gossip before the cut; indoor fire and carbon monoxide; vest as torso equipment, companion vests (section 47)
[x] 1. (section 48) Lives-saved score: count every convinced contact who prepares alone or survives (radio contact, safe house, helper), not only group members, shown in the debrief
[x] 2. (section 49) Second arrest: test the special ending (jailed through the strike) end to end
[x] 3. (section 50) Cigarette packs as the reference barter currency post-strike: every trade shows prices in packs
[x] 4. (section 51) Body dragging: drag a body out of sight (slow, noisy); a visible body alerts others; replace the 10-minute vanish
[ ] 5. West wind: a "drop grass/dust" action showing drift direction, a flag object outside the shelter, and fix the door cue that is wrong 30% of the time (it should only be imprecise, not wrong)
[ ] 6. Vests for followers outside the shelter (city, outings, sewers)
[ ] 7. Test pass on untested features: armor bar, sewer flooding/pallets/rats, chronic illness x morale, Map 4 odds, trap-stop branch
(This replaces the Sep 2025 mechanics gap list. Its five open entries now have systems: Combat, OutingDirector,
SiegeDirector, CrowdPersuasion, StoreManager prescription; they were not re-audited when the list was replaced.)

3. GAME FLOW & SCENES
=====================

Scenes: MainMenu, Map1_Station (prologue), Scene (South Tacoma city), Shelter, Outing, Siege, Sewers,
Road1_SouthTacoma, Road2_I5, Road2_Lakewood, Road_Bivouac, Road3_Detour, Road4_Checkpoint.
One persistent Game Session (prefab copy in every scene; SessionBootstrap keeps one) holds all run state.
1. MainMenu: New game resets the run; Continue loads the single save-and-quit slot (deleted on load).
2. Prologue (Map1_Station): night-shift round at the NW Gas compressor station = control tutorial; Mikko's office
   (cork board, PC) reveals the coming strike on Kitsap. Leads to the city.
3. City week (Scene), Sept 14 to strike night Sept 21: gather proof, money (cash, bank credit, pawn shop), supplies
   (stores with growing shortages, riot looting), people (relatives, friends, strangers, police suspicion),
   pick one of the shelters and move in. Strike minute is rolled per run (02:45-03:21, 1/3 before 03:00).
4. Strike (Kitsap ~30 km, ~500 kt airburst): flash -> flash blindness if facing NW outdoors -> 88 s shockwave
   countdown -> glass injuries / knockdown -> fallout arrives 30-90 game minutes later (wind) -> be sealed in a
   shelter or underground, or die outside.
5. Shelter phase (Shelter scene; Valve Vault 9 shows Mikko's bunker): day-by-day sim up to 60 days; outings
   (Outing scene) and looter sieges (Siege scene); radio messages; leaving allowed from day 14.
   Alternative last resort: the Sewers (own daily sim).
6. Road trip to the JBLM triage center: South Tacoma -> I-5 or Lakewood -> night bivouac -> detour -> checkpoint.
7. Endings (section 7) with a debrief comparing choices to real advice.

4. SYSTEMS INDEX
================

 1. Session, saving & scenes: SessionBootstrap (51 lines), SessionState (51 lines), SaveSlot (76 lines), SceneLoader (105 lines), SettingsManager (58 lines), MainMenu (48 lines), PauseMenu (145 lines)
 2. Localization: Localization (1684 lines), LocalizedText (43 lines)
 3. Time & calendar: TimeManager (94 lines)
 4. Config & test mode: GroundAudit (375 lines; sections 40-42), GameConfig (183 lines), TestMode (131 lines)
 5. Player control & cameras: PlayerController (235 lines), IsoCamera (79 lines), FollowCamera (152 lines), CutawayController (94 lines), CutawayBuilding (119 lines), FloorCutaway (55 lines), TouchControls (297 lines)
 6. Interaction & close-ups: Interactable (361 lines), InteractionManager (189 lines), InspectSpot (23 lines), InspectionView (130 lines), ListPanel (225 lines)
 7. HUD, phone & status: Hud (381 lines), StatusRing (101 lines), KarmaFx (61 lines), Phone (266 lines), PhoneManager (94 lines)
 8. Map & minimap: MapSystem (657 lines)
 9. Inventory & economy: Inventory (77 lines), MoneyManager (44 lines), BankManager (61 lines), StoreManager (94 lines), ShopUI (221 lines), ShelfView (58 lines), BarterUI (125 lines), CarView (97 lines)
10. Clues & puzzles: ClueManager (27 lines), CorkBoardView (35 lines), PcTerminal (77 lines), PcScreenView (75 lines), PcDesktopUI (240 lines), PadlockView (58 lines), DrawerView (53 lines), KeyDoorView (42 lines), LockersView (42 lines), PumpView (60 lines)
11. Karma & factions: KarmaManager (33 lines), FactionManager (75 lines)
12. Persuasion, police & arrest: PersuasionManager (115 lines), CrowdPersuasion (378 lines), TalkUI (218 lines), PoliceForce (142 lines), PrecinctBooking (64 lines)
13. City life: crowd, traffic, ambience: CrowdManager (763 lines), Pedestrian (183 lines), TrafficManager (245 lines), CityGraph (110 lines), AmbientLife (149 lines), AmbientAudio (60 lines), LightCuller (51 lines), NpcPhone (161 lines; section 39)
14. Week tension & news: TensionManager (49 lines), TensionDirector (111 lines), NewsManager (71 lines), NewsTV (46 lines)
15. Weather & daylight: WeatherManager (124 lines), WeatherFx (87 lines), DayNightCycle (113 lines), GutterRain (204 lines; section 39)
16. Stealth: StealthManager (67 lines), StealthGuard (322 lines), TakedownUI (106 lines), Thrown (49 lines), SurfaceNoise (15 lines)
17. Combat & danger zones: Combat (316 lines), Looter (272 lines), HotZones (68 lines)
18. Prologue: PrologueDirector (151 lines)
19. Strike & fallout: StrikeDirector (262 lines), FalloutWind (158 lines), GridPower (59 lines; section 44), HospitalPower (233 lines; section 45)
20. Shelter choice & move-in: ShelterManager (97 lines), ShelterUI (72 lines), DevonPickup (78 lines)
21. Shelter simulation: ShelterSim (770 lines), ShelterScreen (304 lines), ShelterPanels (69 lines)
22. Mikko's bunker (Valve Vault 9): BunkerPrep (61 lines), VaultTaskView (53 lines), BunkerSite (36 lines), MikkoRoom (86 lines), BunkerRooms (98 lines)
23. Outings, looter jobs & sieges: OutingDirector (294 lines), LooterJobs (150 lines), SiegeDirector (227 lines)
24. Sewers: SewerSim (594 lines)
25. Road trip to JBLM: RoadTrip (254 lines), RoadSegment (251 lines)
26. Health conditions: AsthmaManager (91 lines)
27. Character look & gear: Equipment (114 lines), WardrobeUI (180 lines), AaronLook (49 lines)
28. Endings & debrief: EndingUI (60 lines), Debrief (105 lines)
Total: 28 systems, 103 scripts.

5. STATE MACHINES
=================

Strike (StrikeDirector): 0 waiting (clock normal; strike minute from TimeManager.strikeMin, never shown) ->
  1 countdown: flash; anyone outdoors or by a NW window facing it is blinded 10-60 s by how directly they faced it
    (shadow/indoors/underground = safe); rumble a few s later; 88 s shockwave countdown in real time ->
  shockwave: within 3.5 m of a window = glass 20-35 health + bleeding; outdoors in the open 20-35 + 2.5 s knockdown;
    crouched in shadow 5; under a roof / underground / shelter = safe ->
  2 fallout window: clock at normal speed; delay = clamp(30 km / night wind km/h * 60, 30, 90) game minutes;
    radio cue; dust cue at arrival; still outside and unsealed falloutGraceMin (10) later = ending dead_outside ->
  3 done (sealed in a shelter or underground).
Arrest (PrecinctBooking): suspicion 100 -> arrest; 2nd arrest = ending jailed. Phases: 1 sally port (2.5 s) ->
  2 booking: belongings into property bag (3 s) -> 3 holding cell, 24 game hours skipped (3 s) -> release in the
  lobby, property bag returned.
Door (Interactable kind door): locked -> open during its hours | picked (pick gun, 5-8 s, quiet, stopped if seen) |
  forced (crowbar, 4 s, noise rings 15 then 20 m). Key doors (keyItem set): no pick/force, only the key (section 37).
Police wanted levels, stealth guard alertness, looter AI, siege phases, outing timer, sewer daily tick, shelter
  daily tick, status ring levels: see each script's header in section 10 (rules are written there in full).

6. QUESTS, PUZZLES & LOOT CHAINS
================================

Mikko chain: Hal's message -> Mikko's office at the station -> cork board yellow post-it = PC password -> PC desktop
  (memo on the strike, bunker coordinates = clue bunker_location, vault code, bunker_prep note) -> Valve Vault 9.
Valve Vault 9 prep (BunkerPrep, before the strike only): farm (seedlings, seeds, 2 potting soil), cistern (chlorine
  tabs), infirmary (sort), garage (engine oil, gasoline, car battery), armory (gun oil), power (2 diesel). Undone
  stations stay broken in the shelter (no water bonus, meds, weapons, generator days, hydroponics, vehicle).
Mikko's sealed room: blueprint title block "CIRC. 1-3-4" -> switchboard breakers 1, 3, 4 -> inner door opens ->
  safe once: $800, 2 antibiotics, 14 KI, clue mikko_safe.
Police precinct: evidence logbook hint -> evidence key in the sergeant's desk -> key-only evidence cage -> seized
  $1200, pistol, 2 ammo, 6 painkillers, gas mask. Armory: vest + ammo. Locker rooms (M/W): vests. Patrol car
  trunks (lot x2, sally port, checkpoints): vest / random gun / ammo. Secure and armory doors: pick or force.
Pharmacy: back stockroom combination padlock, manager's desk drawer (crowbar = loud, key = quiet).
Fire Station 8: lockers (captain's holds the office key) -> office upstairs (key door) -> engine pump: ~2,000 L
  clean untreated water.
Evidence & persuasion: each person needs enough evidence points; confidential documents count more but raise
  police suspicion; strangers can be warned in the street (crowd persuasion).
Diana (Hannah's daughter): asthma, 14-day inhaler supply plus two 14-day prescription refills; attacks outside.
Devon: if allied, comes with his pickup on the night of Sept 20-21 to move supplies.
Looter jobs (looter path): the boss waits near the airlock on outings (J to talk); see LooterJobs header.
Factions: standing -100..100 drives prices, aggression and help (FactionManager, BarterUI).

7. ENDINGS
==========

dead_outside: Too late
   On September 21, around 3 a.m., Aaron survived the flash and the blast, but he was still outside when the fallout arrived. He needed to reach a shelter or get underground within minutes.
dead_shelter: Nobody survived
   Supplies, illness or fallout overcame the group in the shelter.
arrived: Triage center reached
   The group is taken in: decontamination, checks, clean water. Here is what your choices led to.
dead_road: Died on the road
   The dose on the road was too high. Leaving later would have changed everything.
dead_combat: Killed in a fight
   Aaron went down. In a collapsing world, a fight avoided beats a fight won: run, negotiate, hide.
looter_prison: Arrested on arrival
   The group made it. But survivors recognized Aaron: he guided the looters. Military police arrest him at the triage center. He ends up in prison.
looter_alone: Arrived… and alone
   Aaron narrowly escapes charges. But the group cuts ties with him. His ex wants nothing more to do with him.
jailed: Behind bars
   Arrested a second time, Aaron is held in custody. On September 21 around 3 a.m. he is in a cell at the Tacoma station when white light fills the small window.
custody: In custody
   For attacking the police, Aaron is held in custody. On September 21 around 3 a.m. he is in a cell at the Tacoma station when white light fills the small window.
custody_army: Arrested at the checkpoint
   At the JBLM checkpoint his name comes up on the wanted list for an officer's death. The soldiers take him away; the group goes in without him.
dead_sewers: Died beneath the city
   Cold, dirty water and infections got the better of Aaron in the sewers. He needed to reach a proper shelter as soon as the outside dose allowed.

8. ITEMS (from GameConfig)
==========================

water_pack       Water, 24 x 0.5 L              w = 12.5, v = 15, price = 6, cat = "water", water = 12
water_jug        Water jug, 20 L                w = 20.5, v = 22, price = 14, cat = "water", water = 20
canned_case      Canned food, case of 12        w = 5.2, v = 6, price = 26, cat = "food", food = 4
rice_bag         Rice, 20 kg bag                w = 20, v = 25, price = 34, cat = "food", food = 30, needsCooking = true
beans_case       Dried beans, 10 kg             w = 10, v = 12, price = 22, cat = "food", food = 15, needsCooking = true
fustella         Fustella spread jar            w = 0.9, v = 1, price = 5, cat = "food", food = 2
motus_tp         Motus toilet paper, 24 rolls   w = 2.5, v = 30, price = 11, cat = "hygiene", hygiene = 20
hygiene_kit      Hygiene kit (soap, wipes)      w = 2, v = 4, price = 18, cat = "hygiene", hygiene = 15
bleach           Bleach, 4 L                    w = 4.3, v = 4.5, price = 7, cat = "water", purify = 400
batteries        Batteries, AA x24              w = 0.6, v = 0.5, price = 22, cat = "power", power = 10
stove            Camping stove                  w = 2.2, v = 6, price = 49, cat = "cooking", tool = true
vest             Bulletproof vest               w = 3.5, v = 8, price = 0, cat = "gear"
manhole_hook     Manhole hook                   w = 2.5, v = 3, price = 24, cat = "tool", tool = true
rat_trap         Rat traps (pack)               w = 0.8, v = 2, price = 9, cat = "gear"
antibiotics      Antibiotics (course)           w = 0.1, v = 0.1, price = 18, cat = "meds"
blanket          Wool blanket                   w = 1.8, v = 6, price = 22, cat = "gear"
tarp             Tarp                           w = 1.5, v = 3, price = 15, cat = "gear"
rope             Rope, 15 m                     w = 1.2, v = 2, price = 12, cat = "gear"
waders           Fishing waders                 w = 2.5, v = 6, price = 70, cat = "equip", equip = "legs", repair = true
rubber_boots     High rubber boots              w = 1.6, v = 4, price = 35, cat = "equip", equip = "feet", repair = true
oilskin          Fishing oilskin (raincoat)     w = 1.4, v = 4, price = 55, cat = "equip", equip = "coat", repair = true
work_gloves      Work gloves                    w = 0.3, v = 0.5, price = 14, cat = "equip", equip = "hands", repair = true
gas_mask         Gas / dust mask                w = 0.8, v = 2, price = 120, cat = "equip", equip = "face", repair = false
helmet           Ballistic helmet               w = 1.4, v = 4, price = 160, cat = "equip", equip = "head", repair = false
repair_kit       Repair kit (patches, tape, thread) w = 0.5, v = 1, price = 16, cat = "tool"
weather_kit      Weather kit (wind vane, anemometer, barometer) w = 1.5, v = 4, price = 89, cat = "tool", tool = true
propane          Propane canister, 1 lb         w = 0.8, v = 1.5, price = 7, cat = "cooking", fuel = 3
charcoal         Charcoal, 7 kg                 w = 7, v = 15, price = 15, cat = "cooking", fuel = 6
generator        Portable generator             w = 45, v = 120, price = 899, cat = "power", tool = true
gasoline         Gasoline, 20 L jerrycan        w = 16, v = 22, price = 32, cat = "power", gen = 2
flashlight       LED flashlight                 w = 0.3, v = 0.4, price = 19, cat = "power", tool = true
crank_radio      Hand-crank radio               w = 0.7, v = 1.2, price = 45, cat = "power", tool = true
water_filter     Water filter                   w = 0.5, v = 1, price = 39, cat = "water", filter = 1000
plastic_tape     Plastic sheeting + duct tape   w = 3, v = 6, price = 28, cat = "shelter", tool = true
shovel           Shovel                         w = 2.4, v = 8, price = 32, cat = "shelter", tool = true
lumber           Lumber bundle                  w = 40, v = 90, price = 120, cat = "shelter", build = 1
first_aid        First aid kit                  w = 1.2, v = 3, price = 34, cat = "meds", meds = 10
painkillers      Painkillers                    w = 0.1, v = 0.2, price = 9, cat = "meds", meds = 4
ki_pills         Potassium iodide (KI) pills    w = 0.05, v = 0.1, price = 15, cat = "meds", ki = 14
n95              N95 masks, box of 10           w = 0.3, v = 2, price = 25, cat = "meds", masks = 10
inhaler          Asthma inhaler dose (Diana)    w = 0.02, v = 0.05, price = 4, cat = "meds", rx = true, dose = 1
pistol           Pistol, 9 mm                   w = 0.9, v = 1.5, price = 549, cat = "weapon", tool = true
shotgun          Pump shotgun                   w = 3.3, v = 6, price = 429, cat = "weapon", tool = true
ammo             Ammunition box                 w = 0.7, v = 0.5, price = 29, cat = "weapon", ammo = 50
evidence_key     Evidence room key              w = 0.05, v = 0.05, price = 0, cat = "tools"
seedlings        Vegetable seedlings, tray      w = 3, v = 12, price = 24, cat = "farm"
seeds            Seed packets (lettuce, beans, radish) w = 0.2, v = 0.3, price = 12, cat = "farm"
potting_soil     Potting soil, 25 L             w = 12, v = 25, price = 9, cat = "farm"
chlorine_tabs    Chlorine tablets (water)       w = 0.3, v = 0.3, price = 14, cat = "water"
engine_oil       Engine oil, 5 L                w = 4.5, v = 5, price = 32, cat = "vehicle"
car_battery      Car battery                    w = 18, v = 9, price = 159, cat = "vehicle"
diesel           Diesel, 20 L jerrycan          w = 17, v = 22, price = 36, cat = "power"
prescription     Diana's prescription           w = 0.01, v = 0.01, price = 0, cat = "doc"
rescue_inhaler   Rescue inhaler (200 puffs)     w = 0.05, v = 0.1, price = 35, cat = "meds", rx = true
flyers           Flyer                          w = 0.005, v = 0.005, price = 0.25, cat = "misc"
poncho           Rain poncho                    w = 0.3, v = 0.5, price = 6, cat = "protection"
alcohol          Bottle of whiskey              w = 1.2, v = 1, price = 22, cat = "barter", disinfect = 4, morale = 3
cigarettes       Pack of cigarettes             w = 0.1, v = 0.1, price = 9, cat = "barter", smoke = 2
lighter          Lighter                        w = 0.05, v = 0.05, price = 3, cat = "barter"
matches          Box of matches                 w = 0.05, v = 0.1, price = 1, cat = "barter"
lottery          Lottery ticket                 w = 0.01, v = 0.01, price = 2, cat = "junk"
ethanol          Homemade ethanol, 10 L         w = 8, v = 11, price = 30, cat = "power", gen = 1
empty_container  Empty water container, 20 L    w = 1, v = 22, price = 9, cat = "water"
raw_water        Untreated water, 20 L          w = 20.5, v = 22, price = 0, cat = "water", dirty = 20
protein_bars     Protein bars, box              w = 0.6, v = 0.8, price = 8, cat = "food", food = 1
gun_oil          Gun oil                        w = 0.2, v = 0.2, price = 11, cat = "weapon"

9. CONFIG - GameConfig (verbatim)
=================================
-- GameConfig: every tunable number of the game in one place (items, stores, economy, survival).
-- Other scripts read it through item(), store*() and num(); change values here to rebalance.
-- Item units: weight kg, volume L, price USD. "days" = person-days of that need covered.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Config & test mode
-- Inputs (inspector properties): none
-- API (functions other scripts call): clothSlot, clothPrice, clothColor, clothIds, clothDefaultOwned,
--   clothDefault, equipSlot, repairable, item, itemIds, storeItems, isSurvival, avail, num
-- Events / hooks: none
-- Talks to: none
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
local ITEMS = {
  water_pack   = { name = "Water, 24 x 0.5 L", w = 12.5, v = 15, price = 6, cat = "water", water = 12 },
  water_jug    = { name = "Water jug, 20 L", w = 20.5, v = 22, price = 14, cat = "water", water = 20 },
  canned_case  = { name = "Canned food, case of 12", w = 5.2, v = 6, price = 26, cat = "food", food = 4 },
  rice_bag     = { name = "Rice, 20 kg bag", w = 20, v = 25, price = 34, cat = "food", food = 30, needsCooking = true },
  beans_case   = { name = "Dried beans, 10 kg", w = 10, v = 12, price = 22, cat = "food", food = 15, needsCooking = true },
  fustella     = { name = "Fustella spread jar", w = 0.9, v = 1, price = 5, cat = "food", food = 2 },
  motus_tp     = { name = "Motus toilet paper, 24 rolls", w = 2.5, v = 30, price = 11, cat = "hygiene", hygiene = 20 },
  hygiene_kit  = { name = "Hygiene kit (soap, wipes)", w = 2, v = 4, price = 18, cat = "hygiene", hygiene = 15 },
  bleach       = { name = "Bleach, 4 L", w = 4.3, v = 4.5, price = 7, cat = "water", purify = 400 },
  batteries    = { name = "Batteries, AA x24", w = 0.6, v = 0.5, price = 22, cat = "power", power = 10 },
  stove        = { name = "Camping stove", w = 2.2, v = 6, price = 49, cat = "cooking", tool = true },
  vest         = { name = "Bulletproof vest", w = 3.5, v = 8, price = 0, cat = "gear", equip = "torso", repair = false },
  manhole_hook = { name = "Manhole hook", w = 2.5, v = 3, price = 24, cat = "tool", tool = true },
  rat_trap     = { name = "Rat traps (pack)", w = 0.8, v = 2, price = 9, cat = "gear" },
  antibiotics  = { name = "Antibiotics (course)", w = 0.1, v = 0.1, price = 18, cat = "meds" },
  blanket      = { name = "Wool blanket", w = 1.8, v = 6, price = 22, cat = "gear" },
  tarp         = { name = "Tarp", w = 1.5, v = 3, price = 15, cat = "gear" },
  rope         = { name = "Rope, 15 m", w = 1.2, v = 2, price = 12, cat = "gear" },
  -- equipment: functional, durability 0-100, drawn over the clothes while worn
  waders       = { name = "Fishing waders", w = 2.5, v = 6, price = 70, cat = "equip", equip = "legs", repair = true },
  rubber_boots = { name = "High rubber boots", w = 1.6, v = 4, price = 35, cat = "equip", equip = "feet", repair = true },
  oilskin      = { name = "Fishing oilskin (raincoat)", w = 1.4, v = 4, price = 55, cat = "equip", equip = "coat", repair = true },
  work_gloves  = { name = "Work gloves", w = 0.3, v = 0.5, price = 14, cat = "equip", equip = "hands", repair = true },
  gas_mask     = { name = "Gas / dust mask", w = 0.8, v = 2, price = 120, cat = "equip", equip = "face", repair = false },
  helmet       = { name = "Ballistic helmet", w = 1.4, v = 4, price = 160, cat = "equip", equip = "head", repair = false },
  repair_kit   = { name = "Repair kit (patches, tape, thread)", w = 0.5, v = 1, price = 16, cat = "tool" },
  weather_kit  = { name = "Weather kit (wind vane, anemometer, barometer)", w = 1.5, v = 4, price = 89, cat = "tool", tool = true },
  propane      = { name = "Propane canister, 1 lb", w = 0.8, v = 1.5, price = 7, cat = "cooking", fuel = 3 },
  charcoal     = { name = "Charcoal, 7 kg", w = 7, v = 15, price = 15, cat = "cooking", fuel = 6 },
  firewood     = { name = "Firewood bundle", w = 9, v = 20, price = 9, cat = "cooking", fuel = 5 },
  generator    = { name = "Portable generator", w = 45, v = 120, price = 899, cat = "power", tool = true },
  gasoline     = { name = "Gasoline, 20 L jerrycan", w = 16, v = 22, price = 32, cat = "power", gen = 2 },
  flashlight   = { name = "LED flashlight", w = 0.3, v = 0.4, price = 19, cat = "power", tool = true },
  crank_radio  = { name = "Hand-crank radio", w = 0.7, v = 1.2, price = 45, cat = "power", tool = true },
  solar_charger = { name = "Solar charger", w = 0.5, v = 1.0, price = 59, cat = "power", tool = true },
  water_filter = { name = "Water filter", w = 0.5, v = 1, price = 39, cat = "water", filter = 1000 },
  plastic_tape = { name = "Plastic sheeting + duct tape", w = 3, v = 6, price = 28, cat = "shelter", tool = true },
  shovel       = { name = "Shovel", w = 2.4, v = 8, price = 32, cat = "shelter", tool = true },
  lumber       = { name = "Lumber bundle", w = 40, v = 90, price = 120, cat = "shelter", build = 1 },
  first_aid    = { name = "First aid kit", w = 1.2, v = 3, price = 34, cat = "meds", meds = 10 },
  painkillers  = { name = "Painkillers", w = 0.1, v = 0.2, price = 9, cat = "meds", meds = 4 },
  ki_pills     = { name = "Potassium iodide (KI) pills", w = 0.05, v = 0.1, price = 15, cat = "meds", ki = 14 },
  n95          = { name = "N95 masks, box of 10", w = 0.3, v = 2, price = 25, cat = "meds", masks = 10 },
  inhaler      = { name = "Asthma inhaler dose (Diana)", w = 0.02, v = 0.05, price = 4, cat = "meds", rx = true, dose = 1 },
  pistol       = { name = "Pistol, 9 mm", w = 0.9, v = 1.5, price = 549, cat = "weapon", tool = true },
  shotgun      = { name = "Pump shotgun", w = 3.3, v = 6, price = 429, cat = "weapon", tool = true },
  ammo         = { name = "Ammunition box", w = 0.7, v = 0.5, price = 29, cat = "weapon", ammo = 50 },
  evidence_key = { name = "Evidence room key", w = 0.05, v = 0.05, price = 0, cat = "tools" },
  -- secret bunker preparation
  seedlings    = { name = "Vegetable seedlings, tray", w = 3, v = 12, price = 24, cat = "farm" },
  seeds        = { name = "Seed packets (lettuce, beans, radish)", w = 0.2, v = 0.3, price = 12, cat = "farm" },
  potting_soil = { name = "Potting soil, 25 L", w = 12, v = 25, price = 9, cat = "farm" },
  chlorine_tabs = { name = "Chlorine tablets (water)", w = 0.3, v = 0.3, price = 14, cat = "water" },
  engine_oil   = { name = "Engine oil, 5 L", w = 4.5, v = 5, price = 32, cat = "vehicle" },
  car_battery  = { name = "Car battery", w = 18, v = 9, price = 159, cat = "vehicle" },
  diesel       = { name = "Diesel, 20 L jerrycan", w = 17, v = 22, price = 36, cat = "power" },
  prescription = { name = "Diana's prescription", w = 0.01, v = 0.01, price = 0, cat = "doc" },
  rescue_inhaler = { name = "Rescue inhaler (200 puffs)", w = 0.05, v = 0.1, price = 35, cat = "meds", rx = true },
  flyers       = { name = "Flyer", w = 0.005, v = 0.005, price = 0.25, cat = "misc" },
  poncho       = { name = "Rain poncho", w = 0.3, v = 0.5, price = 6, cat = "protection" },
  alcohol      = { name = "Bottle of whiskey", w = 1.2, v = 1, price = 22, cat = "barter", disinfect = 4, morale = 3 },
  cigarettes   = { name = "Pack of cigarettes", w = 0.1, v = 0.1, price = 9, cat = "barter", smoke = 2 },
  lighter      = { name = "Lighter", w = 0.05, v = 0.05, price = 3, cat = "barter" },
  matches      = { name = "Box of matches", w = 0.05, v = 0.1, price = 1, cat = "barter" },
  lottery      = { name = "Lottery ticket", w = 0.01, v = 0.01, price = 2, cat = "junk" },
  ethanol      = { name = "Homemade ethanol, 10 L", w = 8, v = 11, price = 30, cat = "power", gen = 1 },
  empty_container = { name = "Empty water container, 20 L", w = 1, v = 22, price = 9, cat = "water" },
  raw_water    = { name = "Untreated water, 20 L", w = 20.5, v = 22, price = 0, cat = "water", dirty = 20 },
  protein_bars = { name = "Protein bars, box", w = 0.6, v = 0.8, price = 8, cat = "food", food = 1 },
  gun_oil      = { name = "Gun oil", w = 0.2, v = 0.2, price = 11, cat = "weapon" },
}
-- store id -> items and base stock (before panic). "survival" goods empty fastest.
local STORES = {
  supermarket   = { "water_pack:40", "water_jug:10", "canned_case:30", "rice_bag:12", "beans_case:12", "fustella:40", "motus_tp:30", "hygiene_kit:20", "bleach:15", "batteries:25", "stove:3", "propane:18", "charcoal:16" },
  freshway      = { "water_pack:80", "water_jug:20", "canned_case:60", "rice_bag:25", "beans_case:20", "fustella:80", "motus_tp:60", "hygiene_kit:30", "bleach:25", "batteries:40", "propane:30", "charcoal:30" },
  quickstop     = { "water_pack:8", "canned_case:4", "fustella:6", "batteries:10", "propane:6" },
  asian_market  = { "rice_bag:20", "canned_case:10", "water_pack:10" },
  latino_market = { "beans_case:16", "rice_bag:10", "canned_case:10", "water_jug:6" },
  pharmacy      = { "first_aid:10", "antibiotics:6", "painkillers:30", "ki_pills:8", "n95:15", "inhaler:28", "hygiene_kit:10", "poncho:12", "rescue_inhaler:4" },
  hardware_store= { "weather_kit:4", "waders:3", "rubber_boots:5", "oilskin:4", "work_gloves:8", "gas_mask:2", "repair_kit:6", "manhole_hook:4", "rat_trap:8", "blanket:10", "tarp:10", "rope:10", "empty_container:20", "seedlings:6", "seeds:20", "potting_soil:15", "chlorine_tabs:10", "stove:8", "propane:40", "charcoal:20", "firewood:20", "flashlight:15", "crank_radio:10", "water_filter:10", "plastic_tape:20", "shovel:10", "lumber:12", "generator:3", "batteries:20" },
  gas_station   = { "gasoline:30", "diesel:20", "engine_oil:10", "car_battery:3", "propane:20", "charcoal:12", "firewood:12", "water_pack:10" },
  gun_shop      = { "helmet:3", "pistol:6", "shotgun:4", "ammo:40", "gun_oil:10" },
  biker_bar     = { "alcohol:30" },
  smoke_shop    = { "cigarettes:80", "lighter:25", "matches:40", "lottery:60", "flyers:400" },
  -- back rooms behind locked doors (crowbar or pick gun): free, but karma and noise
  pharmacy_back = { "first_aid:6", "painkillers:20", "ki_pills:6", "n95:10" },
  hardware_back = { "propane:20", "stove:4", "plastic_tape:10", "shovel:4", "lumber:6", "generator:1" },
  gun_back      = { "pistol:2", "shotgun:1", "ammo:20" },
  pawn_back     = { "crank_radio:3", "flashlight:6", "batteries:10" },
  summit_back   = { "water_pack:20", "canned_case:15", "fustella:20" },
}
local SURVIVAL = { water = true, food = true, cooking = true, power = true, meds = true, hygiene = true }
-- availability of survival goods by shortage level 0..3 (TensionManager)
local AVAIL = { [0] = 1.0, 0.6, 0.3, 0.08 }
local NUM = {
  -- combat (Combat.lua): helmet, enemy fire, cover, SEAL training, shotgun spread, damage falloff
  helmetDamageFactor = 0.8, helmetWearPerHit = 5, sealBleedBlockChance = 0.5, enemyHitChance = 0.55, coverHitFactor = 0.35,
  enemyShotBleedChance = 0.6, shotgunSpread = 0.25, gunFalloffRangeMul = 1.6,
  carryWeight = 25, carryVolume = 60, trunkWeight = 350, trunkVolume = 450,
  creditAmount = 5000, creditHours = 24, carPawnValue = 6000,
  rxDosesPerFill = 14, rxRestockDays = 3, priceGougePerPanic = 0.006,
  dianaStartDoses = 14,      -- Hannah's backpack: days of asthma doses at game start
  rxRefills = 2,             -- pharmacy refills on the paper prescription (14 days each)
  sealFistDmg = 16, sealKickDmg = 24,   -- Aaron, ex-Navy SEAL: bare-hand damage
  sealMeleeTaken = 0.6,      -- share of an unarmed or improvised blow Aaron actually takes (trained)
  vestRunFactor = 0.9, vestCrouchNoise = 1.5, companionVestShare = 0.6,   -- worn vest: run speed, crouched noise; companion vest share (section 47)
  armorBulletShare = 0.75, armorMeleeShare = 0.3,   -- share of a bullet / a blow a vest takes (and loses from its 0-100 armor)
  -- the strike: Kitsap ~30 km from Tacoma, ~500 kt airburst. Time rolled each run, never shown:
  -- 1/3 uniform 02:45-02:59, 2/3 uniform 03:00-03:21 (minutes of the day: 165, 180, 202)
  strikeWindowStart = 165, strikeSplit = 180, strikeWindowEnd = 202, strikeEarlyChance = 0.3333,
  strikeDistanceKm = 30, strikeYieldKt = 500, shockSpeed = 340,   -- 30 km / 340 m/s = ~88 s from flash to shockwave
  kitsapAzimuth = 315, kitsapElevation = 4,                          -- direction of the fireball from Tacoma (degrees)
  flashBlindMin = 10, flashBlindMax = 60,                            -- seconds of flash blindness (night, pupils dilated)
  blastDmgMin = 20, blastDmgMax = 35, glassDmgMin = 20, glassDmgMax = 35, coverDmg = 5,
  weaLeadMin = 7, weaLeadMax = 14, weaClockFactor = 10,   -- after the WEA, 1 game minute lasts 6 real seconds                                  -- the WEA missile alert reaches phones this many game minutes before the strike
nightWindMin = 20, nightWindMax = 60,                              -- strike-night wind toward Tacoma (km/h), rolled per run
falloutDelayMin = 30, falloutDelayMax = 90,                        -- fallout arrival = 30 km / wind, clamped (game minutes)
falloutGraceMin = 10,                                              -- game minutes outside under falling dust before it is fatal
  roadDeposition = 4.3,      -- trip dose = outside rate x this x hours outside x route exposure (half a day on foot = 5 h)
  roadShortMult = 2.25,      -- not enough water/food/fuel for the trip: detours and stops in hot zones
  roadEarlyHot = 3,          -- leaving before day 14: uncleared hot zones (x1 + 3 x (14-day)/10)
  empRun = 0.60, empRestart = 0.25, empRepair = 0.10, empDead = 0.05,   -- a modern car after the strike's pulse (old/carbureted, the 1994 van, the vault vehicle and Faraday-caged vehicles always run)
  empNorthwestShift = 0.25, -- up to this share of "runs" moves to worse states for a car parked toward the northwest (Kitsap)
  waterPerPersonDay = 4, foodPerPersonDay = 1, hygienePerPersonDay = 1, shelterDays = 60,
  lootKarma = -2,
  gasCutPanic = 10, lootingPanic = 6,   -- panic gauge: jump at the residential gas cut, and the day-7 looting on top of it
  testMode = 1,   -- 1 = mechanics test mode (light stand-ins, no decor/fx); 0 = full visuals. F9 toggles in play strikeDay = 8, strikeHour = 3.1167,
}

-- clothes: cosmetic only, kept in the wardrobe (no weight, no space). color = tint of the stand-in part
local CLOTHES = {
  none = { slot = "head", price = 0, color = "0,0,0" },
  cap = { slot = "head", price = 15, color = "0.2,0.25,0.45" },
  beanie = { slot = "head", price = 12, color = "0.5,0.12,0.12" },
  tshirt = { slot = "top", price = 12, color = "0.86,0.86,0.82" },
  hoodie = { slot = "top", price = 35, color = "0.45,0.47,0.5" },
  flannel = { slot = "top", price = 28, color = "0.62,0.16,0.14" },
  canvas_jacket = { slot = "top", price = 60, color = "0.45,0.3,0.16" },
  jeans = { slot = "bottom", price = 45, color = "0.2,0.3,0.5" },
  cargo = { slot = "bottom", price = 40, color = "0.5,0.47,0.32" },
  work_pants = { slot = "bottom", price = 38, color = "0.25,0.25,0.27" },
  sneakers = { slot = "shoes", price = 55, color = "0.9,0.9,0.9" },
  work_boots = { slot = "shoes", price = 90, color = "0.42,0.28,0.15" },
  short = { slot = "hair", price = 0, color = "" }, buzz = { slot = "hair", price = 0, color = "" }, long = { slot = "hair", price = 0, color = "" },
  stubble = { slot = "beard", price = 0, color = "" }, full = { slot = "beard", price = 0, color = "" }, shaved = { slot = "beard", price = 0, color = "" },
  brown = { slot = "hairColor", price = 0, color = "0.3,0.2,0.12" }, black = { slot = "hairColor", price = 0, color = "0.08,0.07,0.06" },
  blond = { slot = "hairColor", price = 0, color = "0.78,0.65,0.38" }, gray = { slot = "hairColor", price = 0, color = "0.6,0.6,0.6" },
}
local CLOTH_ORDER = { "none", "cap", "beanie", "tshirt", "hoodie", "flannel", "canvas_jacket", "jeans", "cargo", "work_pants", "sneakers", "work_boots", "short", "buzz", "long", "shaved", "stubble", "full", "brown", "black", "blond", "gray" }
CLOTH_DEFAULT_OWNED = "none,tshirt,canvas_jacket,jeans,work_boots,short,buzz,long,shaved,stubble,full,brown,black,blond,gray"
CLOTH_DEFAULT_OUTFIT = { head = "none", top = "canvas_jacket", bottom = "jeans", shoes = "work_boots", hair = "short", beard = "stubble", hairColor = "brown" }
function clothSlot(id) return CLOTHES[id] and CLOTHES[id].slot or "" end
function clothPrice(id) return CLOTHES[id] and CLOTHES[id].price or 0 end
function clothColor(id) return CLOTHES[id] and CLOTHES[id].color or "1,1,1" end
function clothIds(slot) local o = {}; for _, id in ipairs(CLOTH_ORDER) do if CLOTHES[id].slot == slot then table.insert(o, id) end end; return table.concat(o, ",") end
function clothDefaultOwned() return CLOTH_DEFAULT_OWNED end
function clothDefault(slot) return CLOTH_DEFAULT_OUTFIT[slot] or "" end
function equipSlot(id) local it = ITEMS[id]; return it and it.equip or "" end
function repairable(id) local it = ITEMS[id]; return it ~= nil and it.repair == true end
function item(id, field)
  local it = ITEMS[id]
  if not it then return nil end
  if field == nil then return it.name end
  return it[field]
end
function itemIds()
  local ids = {}
  for k in pairs(ITEMS) do table.insert(ids, k) end
  table.sort(ids)
  return table.concat(ids, ",")
end
function storeItems(storeId) return table.concat(STORES[storeId] or {}, ",") end
function isSurvival(id) local it = ITEMS[id]; return it ~= nil and SURVIVAL[it.cat] == true end
function avail(level) return AVAIL[math.clamp(level, 0, 3)] end
-- TUNE: whole tuning tables per system (read with tune("<system>")). Moved here from the scripts.
local TUNE = {
  -- shelter phase (ShelterSim): daily rates, traps, scavenging spots, item units
  shelter = {
    RATES = {
      water = 4, food = 1, hygiene = 1, power = 1, genFuel = 0.5,
      r1 = 1000,               -- outside dose rate at H+1 (mSv/h), falls as t^-1.2
      rainBoost = 1.6,         -- first-day rain brings more fallout
      refugeeChance = 0.06, looterChance = 0.025, sicknessDose = 1000, lethalDose = 4000,
      -- quiet days after an attack: raidQuietRepelled when it was repelled (siege won, a defence choice that worked, the
      -- traps, or an armed guard on duty), raidQuietRobbed after a robbery or a breach
      raidQuietRepelled = 7, raidQuietRobbed = 4,
      -- meals (section 46): electric cooking, warming fuel, morale lost per person on a cold-food day
      warmFuel = 0.2, cookElectric = 0.1, coldFoodMorale = 2,
      -- unvented charcoal / wood fire (section 47)
      fireAir = 10, coHeadacheMorale = 2, coCollapseDays = 3, coCollapseHp = 20,
      maxDays = 60,
    },
    TRAPS = {
      spike_pit   = { needs = { "shovel", "lumber", "plastic_tape" }, keep = { shovel = true }, hours = 6, dmg = 40, infect = true, power = 0.25 },
      nail_board  = { needs = { "lumber" }, hours = 1, dmg = 20, infect = true, power = 0.1 },
      spring_pole = { needs = { "lumber", "plastic_tape" }, hours = 3, dmg = 30, power = 0.15 },
      can_alarm   = { needs = {}, hours = 0.5, dmg = 0, alarm = true, power = 0 },
      barricade   = { needs = { "lumber", "lumber" }, hours = 4, dmg = 25, power = 0.2 },
    },
    SPOTS = { houses = { water = 30, food = 6 }, store = { food = 12, hygiene = 6 }, pharmacy = { meds = 6, inhaler = 7 }, creek = { dirty = 60 }, cache = { water = 80, food = 30, meds = 10, inhaler = 10 } },
    UNIT = { water = 20, food = 1, meds = 1, inhaler = 1, fuel = 1, hygiene = 1, power = 1, alcohol = 1, ethanol = 1, smoke = 2 },
  },
  -- sewers (SewerSim.dailyTick): per-day effects of living in the tunnels
  sewer = {
    moraleLossPerDay = 8,
    lampJunctionMorale = 3,
    darkMorale = 4,
    wadersWearPerDay = 4,
    oilskinWearPerDay = 2,
    glovesWearPerDay = 2,
    wetHealth = 6,
    wetMorale = 3,
    waterPerPersonL = 3,
    dirtyWaterGastroChance = 0.5,
    ratsEatFoodChance = 0.4,
    biteChance = 0.3,
    biteChanceWithTraps = 0.08,
    biteHealth = 4,
    glovesBlockBite = 0.7,
    woundChanceWithKit = 0.3,
    biteLeptoChance = 0.15,
    memberBiteWoundChance = 0.5,
    portionsPerCase = 4,
    hungryHealth = 5,
    hungryMorale = 4,
    woundHealth = 5,
    gastroHealth = 8,
    leptoHealth = 10,
    skinBaseHealth = 3,
    skinHealthPerDay = 2,
    skinToWoundDays = 3,
    memberSkinHealth = 4,
    tooLongDay = 10,
    tooLongHealth = 5,
    tooLongMorale = 5,
    mustLeaveDay = 14,
    mustLeaveHealth = 10,
    rainChancePerDay = 0.25,
    rainMinutes = 360,
    lowMorale = 20,
    lowMoraleHealth = 3,
    memberDeathMorale = 15,
  },
}
-- phone charging away from the wall charger; meanings in section 43
TUNE.phone = { shelterPerHour = 40, solarPerHour = 18, solarFrom = 8, solarTo = 18, crankPerHour = 6 }
-- hospital backup generator (HospitalPower): the basement diesel set carries the emergency circuit (ER lights, elevators,
-- medicine fridge) from the strike on. tankLitres = capacity, startLitres = in the tank at the strike, burnLph = litres
-- per game hour, jerryLitres = moved per jerrycan poured in or siphoned out, lowHours = the panel turns amber at or below,
-- spoilHours = hours without power before the fridge contents are lost; karma for siphoning / refuelling (0 = none)
TUNE.hospital = { tankLitres = 400, startLitres = 360, burnLph = 5, jerryLitres = 20, lowHours = 12, spoilHours = 12,
  siphonKarma = -4, refuelKarma = 2 }
-- the stove rush after the residential gas cut (StoreManager, ShopUI, CrowdManager): see section 46
TUNE.body = { grabRange = 1.7, speedMul = 0.4, noise = 7, seeRange = 12, seeAngle = 110, suspicion = 25, key = "k" }   -- section 51
TUNE.barter = { packUnits = 5 }   -- one pack of cigarettes on the shelter stock scale (section 50)
TUNE.score = { bikers = 8, post = 1, ray = 1, warned = 1, radio = 2 }   -- lives saved outside the group (section 48)
TUNE.gasRush = {
  items = { stove = true, propane = true, charcoal = true, firewood = true },
  stores = { hardware_store = { from = 7, hours = 4 }, gas_station = { from = 3, hours = 6 },
    supermarket = { from = 3, hours = 5 }, freshway = { from = 3, hours = 5 } },
  priceStart = 1.5, priceEnd = 3, queueMinutes = 25, argueChance = 0.3, argueMinutes = 15,
}
-- street details (GutterRain, NpcPhone); meanings in section 39
TUNE.street = {
  rain = { on = 0.25, off = 0.15, range = 25, maxActive = 3, stripLength = 4, rippleSpeed = 1.1, splashRate = 30,
    blockedDrain = 1, puddleGrowSec = 120, puddleDrySec = 300, puddleMin = 0.3, puddleMax = 2.2 },
  phone = { chance = 0.45, callChance = 0.6, callSec = 6, secondLineAt = 3.5, raiseSec = 0.3, downAngle = 150 },
}
function tune(section) return TUNE[section] end
function num(key) return NUM[key] end


10. SYSTEMS IN DETAIL
=====================


10.1 Session, saving & scenes
-----------------------------

[SessionBootstrap]  (51 lines)
SessionBootstrap: keeps ONE Game Session alive across scene loads.
Every scene holds a copy of the Game Session prefab so each map can be played on its own;
when a session already survives from an earlier scene, the new copy removes itself.
── PORT NOTES (generated; regenerate with the spec) ──
System: Session, saving & scenes
Inputs (inspector properties): none
API (functions other scripts call): startKit, resetRun
Events / hooks: none
Talks to: ClueManager, GameConfig, Inventory, MoneyManager, SessionState, TimeManager
Config keys read: dianaStartDoses, rxRefills
Session keys (SessionState): none
──────────────────────────────────────────────────
Named constants:
LIVE = "GameSession_Live"

[SessionState]  (51 lines)
SessionState: simple key/value store for this run (tools owned, doors forced, items picked up).
Lives on the persistent Game Session. A full inventory replaces the tool flags in step 4.
── PORT NOTES (generated; regenerate with the spec) ──
System: Session, saving & scenes
Inputs (inspector properties): none
API (functions other scripts call): set, get, getNum, has, add, reset, all, loadAll, dump, loadDump
Events / hooks: none
Talks to: none
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────

[SaveSlot]  (76 lines)
SaveSlot: one save-and-quit slot. Quitting to the menu from the station or the city writes it;
"Continue" on the title screen loads it and deletes it (no other saves).
── PORT NOTES (generated; regenerate with the spec) ──
System: Session, saving & scenes
Inputs (inspector properties): none
API (functions other scripts call): exists, saveAndQuit, loadAndDelete
Events / hooks: none
Talks to: OutingDirector, ShelterSim, SiegeDirector
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────
Named constants:
SLOT = "quit_slot"
STATE_KEYS = { "shelter.day", "shelter.alive", "shelter.total", "shelter.avgDose", "shelter.deaths", "shelter.pf", "journey.leaveDay", "deb.waterDays", "deb.foodDays", "deb.meds" }

[SceneLoader]  (105 lines)
SceneLoader: one scene per map, with a fade-to-black loading transition.
Map scenes: "MainMenu", "Map1_Station", "Scene" (the city).
── PORT NOTES (generated; regenerate with the spec) ──
System: Session, saving & scenes
Inputs (inspector properties): fadeTime (float), holdTime (float)
API (functions other scripts call): getSceneName, isBusy, load
Events / hooks: onSceneReady
Talks to: Hud, Localization, SessionState, SettingsManager
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────

[SettingsManager]  (58 lines)
SettingsManager: keyboard layout, volumes and subtitles, saved between sessions.
(Language lives in Localization.) Audio volume reaches every AudioSource tagged Music or Sfx.
── PORT NOTES (generated; regenerate with the spec) ──
System: Session, saving & scenes
Inputs (inspector properties): none
API (functions other scripts call): applyAudio, getVersion, isAzerty, getLayout, setLayout, getMaster,
  getMusic, getSfx, setMaster, setMusic, setSfx, getSubtitles, setSubtitles
Events / hooks: none
Talks to: none
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────

[MainMenu]  (48 lines)
MainMenu: the title screen. New game resets the run and loads Map 1.
── PORT NOTES (generated; regenerate with the spec) ──
System: Session, saving & scenes
Inputs (inspector properties): none
API (functions other scripts call): none
Events / hooks: none
Talks to: PauseMenu, SaveSlot, SceneLoader, SessionBootstrap
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────

[PauseMenu]  (145 lines)
PauseMenu: Echap / P / gamepad Start pauses; Resume, Settings, Quit to menu.
Also drives the Settings panel, which the main menu opens too.
── PORT NOTES (generated; regenerate with the spec) ──
System: Session, saving & scenes
Inputs (inspector properties): none
API (functions other scripts call): pause, resume, openSettings, closeSettings, quitToMenu, isPaused,
  isSettingsOpen
Events / hooks: none
Talks to: Hud, Localization, PhoneManager, SaveSlot, SceneLoader, SessionState, SettingsManager
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────
Named constants:
AMBER = Color(0.94, 0.66, 0.19, 1)
DARK = Color(0.12, 0.13, 0.16, 1)


10.2 Localization
-----------------

[Localization]  (1684 lines)
Localization: every UI string goes through t(key). French by default, saved between sessions.
Add a line to STRINGS for each new text: ["key"] = { "français", "English" }.
World signs (shop names on buildings) stay in English: the game is set in Tacoma.
── PORT NOTES (generated; regenerate with the spec) ──
System: Localization
Inputs (inspector properties): defaultLanguage (string)
API (functions other scripts call): getLanguage, getVersion, setLanguage, refreshAll, t, f, has
Events / hooks: none
Talks to: LocalizedText
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────
(1615 FR/EN strings; not reproduced here)
[LocalizedText]  (43 lines)
LocalizedText: shows Localization's string for 'key' on this object's Text,
and follows language changes.
── PORT NOTES (generated; regenerate with the spec) ──
System: Localization
Inputs (inspector properties): key (string)
API (functions other scripts call): refreshNow
Events / hooks: none
Talks to: Localization
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────


10.3 Time & calendar
--------------------

[TimeManager]  (94 lines)
TimeManager: the game clock. 1 in-game day = realSecondsPerDay real seconds.
Lives on the persistent Game Session, so time carries over between maps.
── PORT NOTES (generated; regenerate with the spec) ──
System: Time & calendar
Inputs (inspector properties): startMonth (int), startDay (int), startWeekday (int), startHour (int),
  startMinute (int), realSecondsPerDay (float), strikeInDays (float), timeScale (float), paused (bool)
API (functions other scripts call): getMinuteOfDay, getHourFloat, getHour, getMinute, getDayFraction,
  getDaysElapsed, getElapsedMinutes, getWeekday, getMonth, getDayOfMonth, strikeMin, getStrikeMinutesLeft,
  getStrikeDaysLeft, skipMinutes, setPaused, setClockScale, realTimeScale, reset
Events / hooks: none
Talks to: GameConfig, SessionState
Config keys read: strikeEarlyChance, strikeSplit, strikeWindowEnd, strikeWindowStart
Session keys (SessionState): none
──────────────────────────────────────────────────
Named constants:
DAYS_IN = { 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }
MINUTES_PER_DAY = 1440


10.4 Config & test mode
-----------------------

[GameConfig]  (183 lines)
GameConfig: every tunable number of the game in one place (items, stores, economy, survival).
Other scripts read it through item(), store*() and num(); change values here to rebalance.
Item units: weight kg, volume L, price USD. "days" = person-days of that need covered.
── PORT NOTES (generated; regenerate with the spec) ──
System: Config & test mode
Inputs (inspector properties): none
API (functions other scripts call): clothSlot, clothPrice, clothColor, clothIds, clothDefaultOwned,
  clothDefault, equipSlot, repairable, item, itemIds, storeItems, isSurvival, avail, num
Events / hooks: none
Talks to: none
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────
(see section 9)
[TestMode]  (131 lines)
TestMode: one global switch (GameConfig num "testMode", F9 toggles it live) that strips every
resource gameplay does not need, so playtests run lighter: post-processing and shadows off,
decorative roots, ambient life/audio, traffic and the crowd off, and every character shown as a
light stand-in (a coloured capsule with a name label) instead of its rigged model. Nothing is
deleted: switching it off restores everything.
── PORT NOTES (generated; regenerate with the spec) ──
System: Config & test mode
Inputs (inspector properties): none
API (functions other scripts call): isOn, setOn
Events / hooks: none
Talks to: AmbientLife, CrowdManager, GameConfig
Config keys read: testMode
Session keys (SessionState): none
──────────────────────────────────────────────────
Named constants:
DECOR = { "Ambient Life", "Ambient Audio", "Traffic", "Traffic Manager", "Crowd", "Rain FX", "Puddles", "Port Backdrop", "Pine Trees", "Olympic Peninsula Sign", "Steam Vents" }
FX = { "bloomEnabled", "vignetteEnabled", "ambientOcclusionEnabled", "screenSpaceReflectionsEnabled", "lensFlareEnabled", "chromaticAberrationEnabled", "filmGrainEnabled", "depthOfFieldEnabled", "motionBlurEnabled", "lensDistortionEnabled" }
SOLID_DECOR = { ["Port Backdrop"] = true, ["Pine Trees"] = true, ["Olympic Peninsula Sign"] = true }


10.5 Player control & cameras
-----------------------------

[PlayerController]  (235 lines)
PlayerController: Aaron's movement: walk/run/crouch/jump with keyboard (ZQSD or WASD), gamepad or touch stick; stamina, speed multipliers (flash blindness, injuries), lock during sequences, can throwing.
── PORT NOTES (generated; regenerate with the spec) ──
System: Player control & cameras
Inputs (inspector properties): walkSpeed (float), runSpeed (float), jumpHeight (float), gravity (float),
  turnSpeed (float), crouchSpeed (float), throwPrefab (GameObject)
API (functions other scripts call): setLocked, setSpeedMul, isCrouched
Events / hooks: none
Talks to: MapSystem, PhoneManager, SessionState, SettingsManager, StealthManager, SurfaceNoise, Thrown,
  WeatherManager
Config keys read: none
Session keys (SessionState): cans, stamina, uiOpen
──────────────────────────────────────────────────

[IsoCamera]  (79 lines)
IsoCamera: fixed-angle isometric follow camera with mouse-wheel zoom.
── PORT NOTES (generated; regenerate with the spec) ──
System: Player control & cameras
Inputs (inspector properties): target (GameObject), yaw (float), pitch (float), distance (float),
  minDistance (float), maxDistance (float), zoomStep (float), followSharpness (float),
  zoomSharpness (float), lookAhead (float), fieldOfView (float)
API (functions other scripts call): none
Events / hooks: none
Talks to: PhoneManager
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────

[FollowCamera]  (152 lines)
FollowCamera: third-person orbit camera (drag to look, touch drag on mobile) for maps that do not use the isometric camera.
── PORT NOTES (generated; regenerate with the spec) ──
System: Player control & cameras
Inputs (inspector properties): distance (float), height (float), pitch (float), minPitch (float),
  maxPitch (float), orbitSensitivity (float), smooth (float), touchControls (GameObject)
API (functions other scripts call): none
Events / hooks: none
Talks to: TouchControls
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────

[CutawayController]  (94 lines)
CutawayController (on the camera): finds buildings between the camera and Aaron
and asks them to cut away, so he never disappears behind a wall or a roof.
── PORT NOTES (generated; regenerate with the spec) ──
System: Player control & cameras
Inputs (inspector properties): interval (float)
API (functions other scripts call): none
Events / hooks: none
Talks to: CutawayBuilding
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────
Named constants:
OUTDOOR_ROOTS = { "Props", "Harbor", "Pedestrians", "Olympic Peninsula Sign", "Puddles", "Crowd", "Traffic", "Ambient Life" }

[CutawayBuilding]  (119 lines)
CutawayBuilding: keeps Aaron visible. When he is inside, the roof, the camera-side walls
(FrontWalls) and the floors above him stop drawing; when the building stands between the
camera and Aaron (CutawayController reports it), everything above ground level stops drawing.
Only renderers are switched, so walls keep their colliders.
── PORT NOTES (generated; regenerate with the spec) ──
System: Player control & cameras
Inputs (inspector properties): sizeX (float), sizeY (float), sizeZ (float), centerX (float),
  centerY (float), centerZ (float), levelHeight (float), enterable (bool), streamOutdoor (bool)
API (functions other scripts call): getCenter, getRadius, setOccluding, tick, streamsOutdoor,
  isPlayerInside
Events / hooks: none
Talks to: none
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────

[FloorCutaway]  (55 lines)
FloorCutaway: a multi-storey building seen from the isometric camera. Floors above the one Aaron
stands on stop drawing (renderers, texts and lights off; colliders stay), so he is never hidden.
── PORT NOTES (generated; regenerate with the spec) ──
System: Player control & cameras
Inputs (inspector properties): level1 (GameObject), level2 (GameObject), floorHeight (Float), baseY (Float)
API (functions other scripts call): getFloor
Events / hooks: none
Talks to: none
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────

[TouchControls]  (297 lines)
TouchControls: on-screen joystick, look pad and buttons for touch devices; publishes moveX/moveY/lookX/lookY and button states read by PlayerController and FollowCamera.
── PORT NOTES (generated; regenerate with the spec) ──
System: Player control & cameras
Inputs (inspector properties): stickRadius (float), lookSensitivity (float), showOnTouchOnly (bool)
API (functions other scripts call): none
Events / hooks: none
Talks to: none
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────


10.6 Interaction & close-ups
----------------------------

[Interactable]  (361 lines)
Interactable: anything Aaron can use with E. InteractionManager finds it by the Interactable tag.
kind: "location" (shop/building card with opening hours), "inspect" (short description),
      "cable" (inspect, then plug in: powers 'target'), "monitor" (reveals clueId once powered),
      "exit" (loads sceneName through the SceneLoader), "teleport" (elevators),
      "pickup" (gives itemId once: crowbar, pickgun, can), "door" (locked door: target is the
      hinge; opens during its hours, or forced with a crowbar / picked with a pick gun).
── PORT NOTES (generated; regenerate with the spec) ──
System: Interaction & close-ups
Inputs (inspector properties): kind (string), locationId (string), nameKey (string), descKey (string),
  actionKey (string), radius (float), alwaysOpen (bool), openHour (float), closeHour (float),
  closedOnSunday (bool), target (GameObject), flagId (string), clueId (string), sceneName (string),
  itemId (string), amount (int), closedOnGasCut (bool), storeId (string), dynamicPosition (bool),
  personId (string), shelterId (string), keyItem (string)
API (functions other scripts call): isLocked, canPick, canForce, finishDoor, getDoorStatus, isOpen, tick,
  getPrompt, getTitle, getBody, getStatusText, getStatusKind, interact, isPowered, getVisits
Events / hooks: none
Talks to: ClueManager, Hud, Inventory, Localization, MoneyManager, NewsManager, PersuasionManager,
  SceneLoader, SessionState, StealthManager, StrikeDirector, TensionManager, TimeManager, WardrobeUI
Config keys read: none
Session keys (SessionState): manhole.open., picked., sewers.entered, spawn.pending, tool., tool.crowbar,
  tool.pickgun
──────────────────────────────────────────────────

[InteractionManager]  (189 lines)
InteractionManager: one per map. Finds the nearest Interactable in reach of the player,
shows its prompt and runs it on E (or the gamepad's south button).
── PORT NOTES (generated; regenerate with the spec) ──
System: Interaction & close-ups
Inputs (inspector properties): player (GameObject), interactKey (string), introKey (string)
API (functions other scripts call): getCurrentLocationId, getInteractionCount
Events / hooks: none
Talks to: BarterUI, Hud, InspectSpot, Interactable, KarmaManager, Localization, PauseMenu, PcTerminal,
  PlayerController, SceneLoader, SessionState, ShelterUI, ShopUI, StealthManager, TalkUI
Config keys read: none
Session keys (SessionState): uiClosedAt, uiOpen
──────────────────────────────────────────────────

[InspectSpot]  (23 lines)
InspectSpot: on an interaction point; E opens the inspection view at camPose.
── PORT NOTES (generated; regenerate with the spec) ──
System: Interaction & close-ups
Inputs (inspector properties): camPose (GameObject), ownerName (string)
API (functions other scripts call): enter
Events / hooks: none
Talks to: InspectionView
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────

[InspectionView]  (130 lines)
InspectionView: a static first-person close-up for detailed interactions. open() blends the
camera from the isometric view to a fixed framing; the mouse clicks hotspots (child objects
named "hs_<id>" with a collider); Esc or right-click blends back. Owners read clicks with
consumeEvent(): "hit:<id>" or "closed".
── PORT NOTES (generated; regenerate with the spec) ──
System: Interaction & close-ups
Inputs (inspector properties): none
API (functions other scripts call): open, close, isOpen, getOwner
Events / hooks: consumeEvent
Talks to: Hud, Localization, PlayerController, SessionState
Config keys read: none
Session keys (SessionState): uiClosedAt, uiOpen
──────────────────────────────────────────────────

[ListPanel]  (225 lines)
ListPanel: one reusable list screen (title, 10 rows, info line, 4 buttons) driven by other
scripts: stores, bank, inventory, conversations, shelter management. The owner fills rows
and reads events with consumeEvent(): "row:<i>", "btn:<i>", "inc", "dec", "up", "down", "close".
── PORT NOTES (generated; regenerate with the spec) ──
System: Interaction & close-ups
Inputs (inspector properties): none
API (functions other scripts call): openText, isTextMode, open, close, isOpen, getOwner, setTitle,
  setSubtitle, setInfo, setRow, hideRowsFrom, setButton, getSelected, setSelected
Events / hooks: consumeEvent
Talks to: SessionState
Config keys read: none
Session keys (SessionState): uiClosedAt, uiOpen
──────────────────────────────────────────────────
Named constants:
HEADER = { eas = Color(0.72, 0.09, 0.09, 1), news = Color(0.12, 0.33, 0.62, 1), sms = Color(0.16, 0.45, 0.3, 1), note = Color(0.55, 0.38, 0.12, 1) }


10.7 HUD, phone & status
------------------------

[Hud]  (381 lines)
Hud: top bar (date, time, money, strike countdown), interaction prompt, location card
and toast. It only displays: the managers on the Game Session own the values.
── PORT NOTES (generated; regenerate with the spec) ──
System: HUD, phone & status
Inputs (inspector properties): cardDuration (float), toastDuration (float)
API (functions other scripts call): showPrompt, hidePrompt, showCard, hideCard, isCardOpen, showSubtitle,
  showObjective, hideObjective, setMinimapVisible, showWEA, hideWEA, isWEAShown, tickWEA, showShock,
  hideShock, showToast
Events / hooks: onSceneChanged
Talks to: Localization, MoneyManager, NewsManager, PhoneManager, SessionState, SettingsManager, TimeManager
Config keys read: none
Session keys (SessionState): armor, health, sewer.inMin, shelter.day, stamina, trip.dose
──────────────────────────────────────────────────
Named constants:
WHITE = Color(0.96, 0.95, 0.93, 1)
AMBER = Color(0.94, 0.66, 0.19, 1)
GREEN = Color(0.48, 0.86, 0.56, 1)
RED = Color(0.96, 0.45, 0.4, 1)

[StatusRing]  (101 lines)
StatusRing: the round minimap's border tells Aaron's situation at a glance.
 GREY   safe or neutral: indoors (a roof overhead), the shelter, the sewers' junction chamber
 GREEN  outside, all clear
 ORANGE spotted or danger near: an enemy targets him, a guard's detection meter rising, looter
        turf, high police suspicion or wanted, a dangerous west wind outdoors, a fallout hot spot
 RED    combat or emergency: shots, being hurt, an enemy on him, a police chase closing in, the
        strike countdown / fallout window, an asthma attack, rising flood water
Red overrides orange, orange overrides grey. Colours blend smoothly; red pulses.
── PORT NOTES (generated; regenerate with the spec) ──
System: HUD, phone & status
Inputs (inspector properties): none
API (functions other scripts call): getLevel
Events / hooks: none
Talks to: Combat, CrowdPersuasion, FalloutWind, HotZones, Looter, PersuasionManager, PoliceForce,
  SessionState, SewerSim, ShelterScreen, StealthGuard, StrikeDirector
Config keys read: none
Session keys (SessionState): health
──────────────────────────────────────────────────

[KarmaFx]  (61 lines)
KarmaFx: a small HUD badge for about 1.5 s whenever karma changes: a yellow smiley with a
glowing halo for good deeds, a red angry face for bad ones. The value itself stays hidden.
── PORT NOTES (generated; regenerate with the spec) ──
System: HUD, phone & status
Inputs (inspector properties): duration (float)
API (functions other scripts call): play
Events / hooks: none
Talks to: none
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────

[Phone]  (266 lines)
Phone: Aaron's phone, held at the bottom right. Tab (or the gamepad's Back button) slides it
up; the game keeps running behind it. Apps: Contacts, Messages, Bank, News, Weather, Notes
and Map (the full-screen map, also on M). State (battery, offline map) is PhoneManager's.
── PORT NOTES (generated; regenerate with the spec) ──
System: HUD, phone & status
Inputs (inspector properties): slideSeconds (float), shownY (float), hiddenY (float)
API (functions other scripts call): isShown
Events / hooks: none
Talks to: ClueManager, FalloutWind, Hud, Localization, MapSystem, MoneyManager, NewsManager, PhoneManager,
  SessionState, SettingsManager, ShelterSim, TimeManager, WeatherManager
Config keys read: none
Session keys (SessionState): cans, tool.crowbar, tool.pickgun
──────────────────────────────────────────────────
Named constants:
MSGS = {
  {1, 3.6, "msg.1"}, {1, 11, "msg.2"}, {2, 9, "msg.3"}, {3, 23, "msg.4"},
  {4, 13, "msg.5"}, {5, 18, "msg.6"}, {6, 21, "msg.7"}, {7, 4, "msg.8"},
}
WX_ICON = { clear = "sun", overcast = "cloud", fog = "cloud-fog", drizzle = "cloud-rain", rain = "cloud-rain", wind = "wind" }

[PhoneManager]  (94 lines)
PhoneManager: Aaron's phone state. Battery drains slowly (faster with the screen on) and
charges at home; the offline map can be downloaded while the network is up. After the
strike the network dies but GPS keeps working.
── PORT NOTES (generated; regenerate with the spec) ──
System: HUD, phone & status
Inputs (inspector properties): startBattery (float), drainPerGameHour (float), chargePerGameHour (float),
  downloadSeconds (float)
API (functions other scripts call): networkUp, getBattery, isCharging, isOpen, setOpen, isBusy,
  getOfflineState, getDownloadProgress, hasOfflineMap, startDownload, reset
Events / hooks: none
Talks to: TimeManager
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────


10.8 Map & minimap
------------------

[MapSystem]  (657 lines)
MapSystem: South Tacoma (and the station) drawn as a light vector map. The HUD minimap
shows it around Aaron, turned with the camera; the phone's Map app (M) shows it full screen,
zoomable and pannable, with category filters, custom markers and a GPS route to a waypoint.
Places appear once Aaron has walked near them or read a clue. After the strike the network
dies: with the offline map everything stays, without it only areas Aaron has seen remain.
── PORT NOTES (generated; regenerate with the spec) ──
System: Map & minimap
Inputs (inspector properties): minimapScale (float), discoverRadius (float)
API (functions other scripts call): open, close, isOpen, getWaypointActive, clearWaypoint, dotCount
Events / hooks: none
Talks to: ClueManager, CrowdPersuasion, Hud, Interactable, Localization, Looter, PhoneManager, SewerSim,
  StealthGuard, StealthManager, TimeManager
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────
Named constants:
DATA = (generated data table, omitted)
KIND = {
  Color(0.16, 0.36, 0.58, 1), Color(0.30, 0.40, 0.29, 1), Color(0.60, 0.57, 0.50, 1),
  Color(0.19, 0.20, 0.19, 1), Color(0.15, 0.15, 0.17, 1), Color(0.36, 0.33, 0.38, 1),
}
BUILDING_EDGE = Color(0.14, 0.13, 0.16, 1)
BUILDING_ENTER = Color(0.48, 0.44, 0.52, 1)
ROAD_LINE = Color(0.64, 0.58, 0.40, 0.9)
WRECK = Color(0.05, 0.05, 0.05, 1)
CATS = {
  food = { "fork-knife", Color(0.95, 0.6, 0.2, 1) }, medical = { "first-aid", Color(0.9, 0.3, 0.3, 1) },
  fuel = { "gas-pump", Color(0.95, 0.85, 0.3, 1) }, weapons = { "crosshair", Color(0.7, 0.75, 0.45, 1) },
  money = { "coins", Color(0.4, 0.85, 0.5, 1) }, shelter = { "fallout-shelter", Color(0.95, 0.75, 0.25, 1) },
  police = { "police-car", Color(0.4, 0.6, 0.95, 1) }, friends = { "users", Color(0.85, 0.5, 0.85, 1) },
  supplies = { "wrench", Color(0.7, 0.7, 0.72, 1) },
}
CAT_ORDER = { "food", "medical", "fuel", "weapons", "money", "shelter", "police", "friends", "supplies" }
CAT_OF = {
  cascade_mall = "food", freshway = "food", supermarket = "food", harbor_cafe = "food", quickstop = "food",
  latino_market = "food", asian_market = "food", pharmacy = "medical", hospital = "medical",
  gas_station = "fuel", gun_shop = "weapons", bank = "money", pawn_shop = "money", apartment = "shelter",
  police_station = "police", fire_station = "police", hardware_store = "supplies", garage = "supplies",
  locksmith = "supplies",
}
EXTRA = {
  Scene = {
    { id = "bunker", cat = "shelter", x = -160, z = 34.25, key = "poi.bunker", clue = "bunker_location" },
    { id = "jesse", cat = "friends", x = -126, z = -105.75, key = "poi.jesse", known = true },
  },
}


10.9 Inventory & economy
------------------------

[Inventory]  (77 lines)
Inventory: items held in containers: "aaron" (carried, weight/volume limited), "trunk"
(Aaron's pickup), "home" (apartment storage) and "shelter". Uses GameConfig for sizes.
── PORT NOTES (generated; regenerate with the spec) ──
System: Inventory & economy
Inputs (inspector properties): none
API (functions other scripts call): count, weight, volume, maxWeight, maxVolume, canFit, add, remove, move,
  list, total, setCarAvailable, addTrunkBonus, hasCar, reset
Events / hooks: none
Talks to: GameConfig
Config keys read: carryVolume, carryWeight, trunkVolume, trunkWeight
Session keys (SessionState): none
──────────────────────────────────────────────────

[MoneyManager]  (44 lines)
MoneyManager: Aaron's cash. Shops and events later call spend() / add().
── PORT NOTES (generated; regenerate with the spec) ──
System: Inventory & economy
Inputs (inspector properties): startingMoney (int)
API (functions other scripts call): getBalance, reset, canAfford, getChangeCount, getLastChange, add, spend
Events / hooks: none
Talks to: none
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────

[BankManager]  (61 lines)
BankManager: the bank's revolving credit ($5,000, repaid automatically 24 game-hours later)
and the pawn shop's offer on Aaron's pickup (cash now, but no more car trunk).
── PORT NOTES (generated; regenerate with the spec) ──
System: Inventory & economy
Inputs (inspector properties): none
API (functions other scripts call): canTakeCredit, takeCredit, creditDueInHours, isCarPawned, pawnCar,
  reset
Events / hooks: none
Talks to: GameConfig, Inventory, MoneyManager, TimeManager
Config keys read: carPawnValue, creditAmount, creditHours
Session keys (SessionState): none
──────────────────────────────────────────────────

[StoreManager]  (94 lines)
StoreManager: what each store has left. Survival goods run out as the week's panic grows
(shortage levels from TensionManager); prices creep up; on Sept 20 the FreshWay is looted
(take for free, bad karma). The pharmacy fills Diana's prescription 14 doses at a time and
restocks 3 days later.
── PORT NOTES (generated; regenerate with the spec) ──
System: Inventory & economy
Inputs (inspector properties): none
API (functions other scripts call): refillsLeft, hasPrescription, stock, price, isLooting, buy, reset
Events / hooks: none
Talks to: GameConfig, Inventory, KarmaManager, MoneyManager, SessionState, StealthManager, TensionManager,
  TimeManager
Config keys read: lootKarma, priceGougePerPanic, rxDosesPerFill, rxRefills, rxRestockDays
Session keys (SessionState): rx.refills
──────────────────────────────────────────────────

[ShopUI]  (221 lines)
ShopUI: stores (cart, buy into Aaron's arms or the pickup's trunk, loot during the riot),
the bank (revolving credit), the pawn shop (pawn the pickup) and the inventory (I key):
carried / trunk / home storage, moved by car at the apartment.
── PORT NOTES (generated; regenerate with the spec) ──
System: Inventory & economy
Inputs (inspector properties): none
API (functions other scripts call): openStore, openInventory, isOpen
Events / hooks: none
Talks to: BankManager, GameConfig, Hud, Inventory, ListPanel, Localization, MoneyManager, SessionState,
  StoreManager, TimeManager
Config keys read: carPawnValue, carryVolume, carryWeight, trunkWeight
Session keys (SessionState): none
──────────────────────────────────────────────────
Named constants:
TABS = { "aaron", "trunk", "home" }
HOME = Vector3(-37, 0, 11.75)

[ShelfView]  (58 lines)
ShelfView: a store shelf in close-up. Each product is a hotspot (hs_<itemId>) with a price tag
(child "Tag", WorldText) showing name, price and what is left. Clicking buys one into Aaron's bag.
── PORT NOTES (generated; regenerate with the spec) ──
System: Inventory & economy
Inputs (inspector properties): ownerName (string), storeId (string)
API (functions other scripts call): none
Events / hooks: none
Talks to: GameConfig, Hud, InspectionView, Inventory, Localization, MoneyManager, StoreManager
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────

[BarterUI]  (125 lines)
BarterUI: trade surplus with survivors on the list panel. Each trader has stock, needs (item
categories it values double) and greed. Pick items on your side and theirs (click adds one,
Q/← removes one), switch sides with the second button, then propose: the deal goes through
when what you give is worth at least what you take x greed. Values = base price, more for what
they need and as the week's panic grows.
── PORT NOTES (generated; regenerate with the spec) ──
System: Inventory & economy
Inputs (inspector properties): none
API (functions other scripts call): open
Events / hooks: none
Talks to: FactionManager, GameConfig, Hud, Inventory, ListPanel, Localization, ShelterSim, TensionManager
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────
Named constants:
TRADERS = {
  harbor = { stock = { fustella = 6, water_pack = 3, batteries = 2, ammo = 2, flashlight = 1 }, needs = { meds = true, power = true, barter = true }, greed = 1.15 },
  -- shelter traders deal in stock units: water (20 L), food, fuel, hygiene (person-days), meds, inhaler doses
  refugee = { faction = "community", stock = { food = 6, hygiene = 8, fuel = 2 }, needs = { water = true, meds = true }, greed = 1.2, shelter = true },
  radio   = { faction = "community", stock = { water = 8, fuel = 4, meds = 3, inhaler = 4 }, needs = { food = true, power = true }, greed = 1.3, shelter = true },
  bikers  = { faction = "bikers", stock = { alcohol = 6, ethanol = 4, ammo = 3, smoke = 4 }, needs = { food = true, meds = true }, greed = 1.2, shelter = true },
  vet    = { stock = { first_aid = 2, painkillers = 4, n95 = 2, chlorine_tabs = 3 }, needs = { food = true, water = true }, greed = 1.25 },
}
UNITVAL = { alcohol = 10, ethanol = 14, ammo = 12,  water = 6, food = 6, meds = 9, inhaler = 4, fuel = 7, hygiene = 2, power = 3 }


[CarView]  (97 lines)
CarView: Aaron's old car in close-up. Trunk (owner car_trunk): move everything from the bag
into the trunk or back, with a readable load panel (weight/volume). Hood (owner car_hood): the
oil dipstick and the battery tester; engine oil and a new battery from the gas station fix them.
Low oil or a weak battery means the car breaks down on the final road.
── PORT NOTES (generated; regenerate with the spec) ──
System: Inventory & economy
Inputs (inspector properties): trunkPanel (GameObject), hoodPanel (GameObject)
API (functions other scripts call): none
Events / hooks: none
Talks to: BankManager, Hud, InspectionView, Inventory, Localization, SessionState
Config keys read: none
Session keys (SessionState): car.battery, car.oil
──────────────────────────────────────────────────

10.10 Clues & puzzles
---------------------

[ClueManager]  (27 lines)
ClueManager: clues the player has discovered, plus world flags (a cable plugged in...).
On the persistent Game Session, so they survive map changes.
── PORT NOTES (generated; regenerate with the spec) ──
System: Clues & puzzles
Inputs (inspector properties): none
API (functions other scripts call): add, has, count, setFlag, getFlag, reset
Events / hooks: none
Talks to: none
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────

[CorkBoardView]  (35 lines)
CorkBoardView: Mikko's cork board in close-up. Click the notes; the yellow post-it holds his
PC password.
── PORT NOTES (generated; regenerate with the spec) ──
System: Clues & puzzles
Inputs (inspector properties): none
API (functions other scripts call): none
Events / hooks: none
Talks to: ClueManager, Hud, InspectionView, Localization
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────

[PcTerminal]  (77 lines)
PcTerminal: Mikko's locked PC. Type the password with the number keys (Enter to log in,
Backspace to erase). Unlocked, it shows his last email (the classified order) and the note he
left for whoever got in: the forgotten Cold War valve vault and what to prepare.
── PORT NOTES (generated; regenerate with the spec) ──
System: Clues & puzzles
Inputs (inspector properties): none
API (functions other scripts call): open, isUnlocked
Events / hooks: none
Talks to: ClueManager, ListPanel, Localization
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────
Named constants:
CODE = "210987"
PAGES = { "pc.email", "pc.note", "pc.prep" }

[PcScreenView]  (75 lines)
PcScreenView: Mikko's PC seen in first-person close-up. The text is drawn on the monitor itself.
Type the password with the number keys (Backspace erases, Enter logs in); once unlocked,
click the screen or use the arrow keys to turn pages. Esc / right-click to step back.
── PORT NOTES (generated; regenerate with the spec) ──
System: Clues & puzzles
Inputs (inspector properties): screenText (WorldText), glow (GameObject), ownerName (string),
  powerFlag (string)
API (functions other scripts call): isUnlocked
Events / hooks: none
Talks to: ClueManager, InspectionView, Localization
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────
Named constants:
CODE = "210987"
PAGES = { "pc.email", "pc.note", "pc.prep" }

[PcDesktopUI]  (240 lines)
PcDesktopUI: Mikko's computer as a realistic desktop, shown over the monitor close-up (owner
"pc"). Lock screen (password 210987), desktop with taskbar and clock, and the NorthMail client:
folders, inbox list (unread in bold, classified flag), reading pane (From/To/Cc/Date/Subject,
body, signature), attachment chips that open documents, a scrollbar. Key mails give clues.
── PORT NOTES (generated; regenerate with the spec) ──
System: Clues & puzzles
Inputs (inspector properties): none
API (functions other scripts call): none
Events / hooks: none
Talks to: ClueManager, InspectionView, Localization, TimeManager
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────
Named constants:
MAILS = {
  { id = "order", folder = "inbox", from = "NORTHCOM-OPS <ops-k@northcom.mil>", to = "m.lindqvist@nwgas.net", cc = "", date = "14/09 21:47", unread = true, classified = true, att = { "doc_order" }, clue = "mikko_email" },
  { id = "it", folder = "inbox", from = "Service IT <helpdesk@nwgas.net>", to = "all-staff@nwgas.net", cc = "", date = "14/09 16:05", unread = true, att = {} },
  { id = "safety", folder = "inbox", from = "HSE Tacoma <hse@nwgas.net>", to = "all-staff@nwgas.net", cc = "", date = "13/09 09:12", unread = false, att = {} },
  { id = "hr", folder = "inbox", from = "Ressources humaines <rh@nwgas.net>", to = "m.lindqvist@nwgas.net", cc = "", date = "12/09 14:30", unread = false, att = {} },
  { id = "spam", folder = "inbox", from = "Croisières Soleil <promo@cruise-deals.biz>", to = "m.lindqvist@nwgas.net", cc = "", date = "12/09 03:58", unread = true, att = {} },
  { id = "union", folder = "inbox", from = "Section syndicale <union@nwgas.net>", to = "all-staff@nwgas.net", cc = "", date = "11/09 11:20", unread = false, att = {} },
  { id = "family", folder = "sent", from = "Mikko Lindqvist <m.lindqvist@nwgas.net>", to = "ops-k@northcom.mil", cc = "", date = "14/09 22:03", unread = false, att = {} },
  { id = "note", folder = "drafts", from = "Mikko Lindqvist <m.lindqvist@nwgas.net>", to = "(personne)", cc = "", date = "14/09 22:31", unread = false, att = { "doc_map"  ... (truncated)
FOLDERS = { "inbox", "sent", "drafts", "archive" }
APPS = { "mail", "scada", "docs", "browser", "sheet", "pdf", "calc", "chat", "intranet", "file_shift", "file_vault", "bin" }
ICONS = { mail = "envelope", scada = "gauge", docs = "folder", browser = "compass", sheet = "table", pdf = "file-pdf", calc = "calculator", chat = "chats", intranet = "buildings", file_shift = "file-xls", file_vault = "file-pdf", bin = "trash" }
CONTENT = { file_shift = "sheet_shift", file_vault = "pdf_vault", pdf = "pdf_vault", sheet = "sheet_shift" }

[PadlockView]  (58 lines)
PadlockView: a combination padlock in close-up. Type the 4 digits with the number keys, Enter to
try. Opened, the stockroom behind it can be emptied (opens the store screen in loot mode).
── PORT NOTES (generated; regenerate with the spec) ──
System: Clues & puzzles
Inputs (inspector properties): ownerName (string), codeKey (string), storeId (string), title (string)
API (functions other scripts call): none
Events / hooks: none
Talks to: Hud, InspectionView, Localization, SessionState, ShopUI
Config keys read: none
Session keys (SessionState): open.
──────────────────────────────────────────────────

[DrawerView]  (53 lines)
DrawerView: a locked desk drawer in close-up. A crowbar opens it loudly (noise ring, nearby
enemies hear it), the locksmith's pick gun opens it silently. Inside: a notebook with a code.
── PORT NOTES (generated; regenerate with the spec) ──
System: Clues & puzzles
Inputs (inspector properties): ownerName (string), codeKey (string), notebook (GameObject)
API (functions other scripts call): none
Events / hooks: none
Talks to: Hud, InspectionView, KarmaManager, Localization, SessionState, StealthManager
Config keys read: none
Session keys (SessionState): knows., open., tool.crowbar, tool.pickgun
──────────────────────────────────────────────────

[KeyDoorView]  (42 lines)
KeyDoorView: a locked door in close-up that opens with a key flag, and gives another (the office
upstairs holds the fire engine's key).
── PORT NOTES (generated; regenerate with the spec) ──
System: Clues & puzzles
Inputs (inspector properties): ownerName (string), needFlag (string), giveFlag (string), textKey (string)
API (functions other scripts call): none
Events / hooks: none
Talks to: Hud, InspectionView, Inventory, Localization, SessionState, TimeManager
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────

[LockersView]  (42 lines)
LockersView: the fire station locker room in close-up. Click a locker to search it once: the
captain's holds the office key; the others hold protein bars and small items.
── PORT NOTES (generated; regenerate with the spec) ──
System: Clues & puzzles
Inputs (inspector properties): none
API (functions other scripts call): none
Events / hooks: none
Talks to: Hud, InspectionView, Inventory, Localization, SessionState, TimeManager
Config keys read: none
Session keys (SessionState): key.fireoffice, open.
──────────────────────────────────────────────────
Named constants:
LOOT = { locker1 = { "protein_bars", 2 }, locker2 = { "flashlight", 1 }, locker3 = { "batteries", 1 }, locker4 = { "protein_bars", 1 } }

[PumpView]  (60 lines)
PumpView: the fire engine's pump panel. Its tank holds about 2,000 L of clean but untreated
water. With the truck key, the pump fills Aaron's empty containers; chlorine tablets (one per
80 L) make it safe after a 30-minute wait. Untreated water can also be boiled in the shelter.
── PORT NOTES (generated; regenerate with the spec) ──
System: Clues & puzzles
Inputs (inspector properties): none
API (functions other scripts call): none
Events / hooks: none
Talks to: Hud, InspectionView, Inventory, Localization, SessionState, TimeManager
Config keys read: none
Session keys (SessionState): fire.tank, key.firetruck
──────────────────────────────────────────────────


10.11 Karma & factions
----------------------

[KarmaManager]  (33 lines)
KarmaManager: hidden moral score, -100..+100, never shown as a number.
Later it changes shelter-attack odds and group morale. Each change plays a small
angel or devil badge near the HUD (KarmaFx) and is logged.
── PORT NOTES (generated; regenerate with the spec) ──
System: Karma & factions
Inputs (inspector properties): none
API (functions other scripts call): AddKarma, getValue, getChangeCount, reset
Events / hooks: none
Talks to: KarmaFx
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────

[FactionManager]  (75 lines)
FactionManager: Aaron's standing with each faction (-100..100), kept in the session.
Standing drives trade prices, ambushes in a faction's zone and how often looters attack the
shelter. Siding with the looters' takeover is a full path: a pariah to every other survivor
(no trades, no help, no refugees, karma down) but looters stop attacking the shelter.
── PORT NOTES (generated; regenerate with the spec) ──
System: Karma & factions
Inputs (inspector properties): none
API (functions other scripts call): get, add, list, isLooterPath, joinLooters, helpLooters, trust,
  priceMult, refusesTrade, ambushChance, attackMult
Events / hooks: none
Talks to: ClueManager, Hud, KarmaManager, Localization, SessionState
Config keys read: none
Session keys (SessionState): fac.
──────────────────────────────────────────────────
Named constants:
FACTIONS = { "bikers", "looters", "neighbors", "medics", "community" }
START = { bikers = 0, looters = -20, neighbors = 0, medics = 0, community = 0 }


10.12 Persuasion, police & arrest
---------------------------------

[PersuasionManager]  (115 lines)
PersuasionManager: convincing people with evidence. Each person needs enough evidence points;
showing confidential documents to strangers raises suspicion, hostile people report Aaron.
Suspicion at 100 = arrest: 24 game-hours in a police cell. Data tables below are tunable.
── PORT NOTES (generated; regenerate with the spec) ──
System: Persuasion, police & arrest
Inputs (inspector properties): none
API (functions other scripts call): evidenceList, hasEvidence, personName, attitude, points, need, members,
  illness, skill, childOf, wasShown, isStranger, present, getSuspicion, evidencePoints, evidenceSus,
  addSuspicion, getArrests, convincedList, convincedPeople, favorUsed, useFavor, forceConvinced, reset
Events / hooks: onArrested
Talks to: ClueManager, KarmaManager, TensionManager, TimeManager
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────
Named constants:
PEOPLE = {
  -- story cast (members = people who come to the shelter with Aaron)
  hannah = { name = "Hannah", rel = "family", need = 4, hostile = 0, members = 1, child = "Diana", illness = "asthma" },  -- ER nurse, stays at her post; entrusts Diana (8)
  claire = { name = "Claire Bennett", rel = "friend", need = 4, hostile = 0, members = 1, skill = "scout" },  -- meteorologist: wind forecasts, radiation meter
  devon  = { name = "Devon", rel = "friend", need = 3, hostile = 0.05, members = 1, skill = "engineer" },     -- pickup truck, picks the group up
  -- the Iron Ravens MC: distrust the government; evidence that "they are hiding it" counts double, pleading counts for nothing
  bikers = { name = "Iron Ravens MC", rel = "faction", need = 5, hostile = 0.15, members = 0, bonus = { scada = 2, work_order = 2, convoy = 2, gas_cut = 2 } },
  stranger_bus  = { name = "?", rel = "stranger", need = 6, hostile = 0.35, members = 1 },
  stranger_park = { name = "?", rel = "stranger", need = 6, hostile = 0.35, members = 3 },
  stranger_mall = { name = "?", rel = "stranger", need = 5, hostile = 0.25, members = 2 },
  stranger_street = { name = "?", rel = "stranger", need = 5, hostile = 0.2, members = 1 },
}
EVIDENCE = {   -- points, suspicion if shown to a stranger
  plea = { pts = 1, sus = 0, family = true },
  scada = { pts = 2, sus = 12 }, work_order = { pts = 3, sus = 18 }, pipeline_map = { pts = 1, sus = 6 },
  bunker_location = { pts = 1, sus = 4 }, gas_cut = { pts = 2, sus = 0 }, convoy = { pts = 1, sus = 0 },
}
ORDER = { "plea", "scada", "work_order", "pipeline_map", "bunker_location", "gas_cut", "convoy" }

[CrowdPersuasion]  (378 lines)
CrowdPersuasion: warning strangers in the city. Passersby walk the sidewalks near Aaron;
E next to one opens a short talk: warn with words, show a piece of evidence, or hand a flyer.
G shouts the warning to everyone around. Each stranger reacts: convinced (leaves town, a life
warned), skeptic, or hostile (reports Aaron). Classified documents and shouting raise the
police suspicion gauge; at 100 Aaron is arrested (24 h in a cell); a second arrest keeps him
jailed through the strike. Numbers are tunable below.
── PORT NOTES (generated; regenerate with the spec) ──
System: Persuasion, police & arrest
Inputs (inspector properties): passerbyPrefab (GameObject), count (Int), radius (Float)
API (functions other scripts call): warn, warnCrowd, crowdCount, isChasing, policeCount, policeObject,
  removePolice, forceArrest, policeDistance, movePolice, shout, walkerCount, walkerReact, nearestIndex
Events / hooks: none
Talks to: CityGraph, ClueManager, CrowdManager, EndingUI, FactionManager, Hud, InteractionManager,
  Inventory, KarmaManager, ListPanel, Localization, PersuasionManager, PoliceForce, PrecinctBooking,
  SessionState, StealthManager, TensionManager, TimeManager, TrafficManager
Config keys read: none
Session keys (SessionState): crowd.warned
──────────────────────────────────────────────────
Named constants:
SUS = { plea = 2, flyer = 4, shout = 12 }
BASE = { plea = 0.12, flyer = 0.22, shout = 0.08 }

[TalkUI]  (218 lines)
TalkUI: conversations. Show evidence one piece at a time to convince relatives and strangers;
watch the suspicion gauge (arrest at 100 = 24 h in a cell). Ray at the FreshWay checkout is
met only by helping him. Also keeps Ray at register 3 on days 2-6, 10:00-19:00.
── PORT NOTES (generated; regenerate with the spec) ──
System: Persuasion, police & arrest
Inputs (inspector properties): none
API (functions other scripts call): open
Events / hooks: none
Talks to: ClueManager, EndingUI, Hud, Inventory, KarmaManager, ListPanel, Localization, MoneyManager,
  PersuasionManager, SessionState, StealthManager, TimeManager
Config keys read: none
Session keys (SessionState): car.van, community.services, rx.refills
──────────────────────────────────────────────────
Named constants:
RAY_SPOT = nil
RUMORS = { { id = "convoy", day = 0 }, { id = "checkpoint", day = 2 }, { id = "gas", day = 5 }, { id = "ravens", day = 0 } }

[PoliceForce]  (142 lines)
PoliceForce: hitting or shooting at a police officer turns the patrol into a real fight.
Wanted level: 1 = shots fired near police (arrest on sight), 2 = an officer attacked (arrest =
held through the strike), 3 = an officer killed. Attacking costs karma and standing with the
survivor community; officers fight back, call backup, and subdue Aaron when he is down
rather than kill him. Level 1 fades after a day out of sight; 2 and 3 only end with an arrest.
── PORT NOTES (generated; regenerate with the spec) ──
System: Persuasion, police & arrest
Inputs (inspector properties): none
API (functions other scripts call): getWanted, noteSeen, arrestNow
Events / hooks: onAaronAttack
Talks to: ClueManager, Combat, CrowdPersuasion, EndingUI, FactionManager, Hud, KarmaManager, Localization,
  Looter, PersuasionManager, SessionState, TimeManager
Config keys read: none
Session keys (SessionState): health, police.assaulted, police.custody, police.killed, police.wanted
──────────────────────────────────────────────────

[PrecinctBooking]  (64 lines)
PrecinctBooking: what an arrest does in the South Precinct. Aaron's belongings go into a property
bag, a patrol car brings him into the sally port, he is booked (photo, prints), spends the night
in a holding cell, and is released in the lobby with his property bag returned.
── PORT NOTES (generated; regenerate with the spec) ──
System: Persuasion, police & arrest
Inputs (inspector properties): sallyPoint (GameObject), bookingPoint (GameObject), cellPoint (GameObject),
  releasePoint (GameObject)
API (functions other scripts call): getPhase, propertyBag, arrest
Events / hooks: none
Talks to: Hud, Inventory, Localization, PlayerController, SessionState, TimeManager
Config keys read: none
Session keys (SessionState): police.property
──────────────────────────────────────────────────


10.13 City life: crowd, traffic, ambience
-----------------------------------------

[CrowdManager]  (763 lines)
CrowdManager: the living city's people. A small pool walks the sidewalks around Aaron with
routines tied to the clock (morning commute, daytime shopping, few at night), the weather
(umbrellas, hurrying, fewer people in rain) and the week's panic (nervous, hurrying people,
queues, arguments, looting). Every person gets a different look: base model and outfit,
height and build, a slight tint and accessories. A look is never shown twice at once and the
same base model is never next to itself. People far away stop animating, then go back to
the pool. Static groups: uniformed staff at their posts, bus-stop waiters, queues, looters.
── PORT NOTES (generated; regenerate with the spec) ──
System: City life: crowd, traffic, ambience
Inputs (inspector properties): maxAgents (int), animRadius (float), spawnMin (float), spawnMax (float),
  despawnRadius (float), crowdRoot (GameObject), indoorRoot (GameObject), accessories (GameObject),
  dogPrefab (GameObject), leashTemplate (GameObject), tex1 (Texture), tex2 (Texture), tex3 (Texture),
  tex4 (Texture), tex5 (Texture), tex6 (Texture), tex7 (Texture), tex8 (Texture), tex9 (Texture),
  tex10 (Texture), tex11 (Texture), tex12 (Texture), tex13 (Texture), tex14 (Texture), tex15 (Texture),
  tex16 (Texture), tex17 (Texture), tex18 (Texture), tex19 (Texture), tex20 (Texture), tex21 (Texture),
  tex22 (Texture), tex23 (Texture), tex24 (Texture), tex25 (Texture), tex26 (Texture), tex27 (Texture),
  tex28 (Texture), tex29 (Texture), tex30 (Texture), tex31 (Texture), tex32 (Texture), tex33 (Texture),
  tex34 (Texture), tex35 (Texture), tex36 (Texture), tex37 (Texture), tex38 (Texture), tex39 (Texture),
  tex40 (Texture), look1 (GameObject), look2 (GameObject), look3 (GameObject), look4 (GameObject),
  look5 (GameObject), look6 (GameObject), look7 (GameObject), look8 (GameObject), look9 (GameObject),
  look10 (GameObject), look11 (GameObject), look12 (GameObject), look13 (GameObject), look14 (GameObject),
  look15 (GameObject), look16 (GameObject), look17 (GameObject), look18 (GameObject), look19 (GameObject),
  look20 (GameObject), look21 (GameObject), look22 (GameObject), look23 (GameObject), look24 (GameObject),
  look25 (GameObject), look26 (GameObject), look27 (GameObject), look28 (GameObject), look29 (GameObject),
  look30 (GameObject), look31 (GameObject), look32 (GameObject), look33 (GameObject), look34 (GameObject),
  look35 (GameObject), look36 (GameObject), look37 (GameObject), look38 (GameObject), look39 (GameObject),
  look40 (GameObject), look41 (GameObject), look42 (GameObject), look43 (GameObject), look44 (GameObject),
  look45 (GameObject), look46 (GameObject), look47 (GameObject), look48 (GameObject), look49 (GameObject),
  look50 (GameObject), look51 (GameObject), look52 (GameObject), look53 (GameObject), look54 (GameObject),
  look55 (GameObject), look56 (GameObject), look57 (GameObject), look58 (GameObject), look59 (GameObject),
  look60 (GameObject)
API (functions other scripts call): pedestrianNear, getCount, agentObj, getAnimatedCount
Events / hooks: none
Talks to: CityGraph, Hud, Localization, TensionManager, TimeManager, TrafficManager, WeatherManager
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────
Named constants:
LOOKS = {
  --LOOKS_BEGIN
  { base = 1, kind = "adult", h = 2.08, tgt = 1.78 },
  { base = 2, kind = "adult", h = 2.1, tgt = 1.82 },
  { base = 3, kind = "teen", h = 2.07, tgt = 1.68 },
  { base = 4, kind = "elder", h = 2.05, tgt = 1.68 },
  { base = 5, kind = "adult", h = 2.15, tgt = 1.8 },
  { base = 6, kind = "adult", h = 2.15, tgt = 1.76 },
  { base = 7, kind = "adult", h = 2.07, tgt = 1.68 },
  { base = 8, kind = "adult", h = 2.13, tgt = 1.74 },
  { base = 9, kind = "soldier", h = 2.1, tgt = 1.8 },
  { base = 10, kind = "clerk", h = 2.08, tgt = 1.76 },
  { base = 11, kind = "mail", h = 2.08, tgt = 1.66 },
  { base = 12, kind = "adult", h = 2.09, tgt = 1.66 },
  { base = 13, kind = "adult", h = 2.12, tgt = 1.58 },
  { base = 14, kind = "teen", h = 2.18, tgt = 1.7 },
  { base = 15, kind = "teen", h = 2.11, tgt = 1.62 },
  { base = 16, kind = "child", h = 2.08, tgt = 1.28 },
  { base = 17, kind = "child", h = 2.11, tgt = 1.15 },
  { base = 18, kind = "elder", h = 2.15, tgt = 1.7 },
  { base = 19, kind = "jogger", h = 2.13, tgt = 1.82 },
  { base = 20, kind = "jogger", h = 2.1, tgt = 1.68 },
  { base = 21, kind = "police", h = 2.13, tgt = 1.8 },
  { base = 22, kind = "fire", h = 2.21, tgt = 1.82 },
  { base = 23, kind = "medic", h = 2.1, tgt = 1.68 },
  { base = 16, kind = "child", h = 2.08, tgt = 1.28 },
  { base = 16, kind = "child", h = 2.08, tgt = 1.28 },
  { base = 17, kind = "ch ... (truncated)
LANES = {
  {-55,-12.75,51,-12.75,0.16,n1={9,2,10,2},n2={}},
  {-55,12.75,51,12.75,0.16,n1={},n2={}},
  {-55,-46.75,51,-46.75,0.16,n1={11,2},n2={}},
  {-55,-31.75,51,-31.75,0.16,n1={11,6.18,12,6.18,12,2},n2={}},
  {-7.5,12.25,-7.5,32.25,0.16,n1={},n2={}},
  {7.5,12.25,7.5,32.25,0.16,n1={},n2={}},
  {-7.5,-32.25,-7.5,-12.25,0.16,n1={},n2={}},
  {7.5,-32.25,7.5,-12.25,0.16,n1={},n2={}},
  {-57.5,-32.25,-57.5,-12.25,0.16,n1={4,1,12,2},n2={1,1}},
  {-42.5,-32.25,-42.5,-12.25,0.16,n1={4,1},n2={1,1}},
  {-99,-46.75,-57,-46.75,0.16,n1={16,2,17,2},n2={3,1}},
  {-99,-31.75,-57,-31.75,0.16,n1={18,2},n2={4,1,9,1}},
  {-169,-93.25,57,-93.25,0.16,n1={},n2={}},
  {-164,-67.75,57,-67.75,0.16,n1={},n2={}},
  {-115.5,-68.25,-115.5,-46.25,0.16,n1={},n2={17,1}},
  {-100.5,-68.25,-100.5,-46.25,0.16,n1={},n2={13,6.18,19,6.18,17,2}},
  {-113,-46.75,-101,-46.75,0.16,n1={15,2,16,2},n2={11,1,16,2}},
  {-113,-31.75,-101,-31.75,0.16,n1={},n2={12,1}},
  {27.5,-150.25,27.5,-95.25,0.16,n1={},n2={}},
  {42.5,-150.25,42.5,-95.25,0.16,n1={},n2={}},
  {-148,-168.5,-148,-120.75,3.55,n1={},n2={}},
  {-133,-168.5,-133,-120.75,3.55,n1={},n2={}},
  {-166,-146.25,-117,-146.25,3.55,n1={},n2={}},
  {-166,-131.25,-117,-131.25,3.55,n1={},n2={}},
  {-166,-178.25,-117,-178.25,3.55,n1={},n2={}},
  {-166,-163.25,-117,-163.25,3.55,n1={},n2={}}
}
POSTS = {
  { kind = "police", x = 14.5, z = 12.15, ry = 180, when = "any" }, { kind = "police", x = 18, z = 11.85, ry = 160, when = "day" },
  { kind = "fire", x = 47.5, z = -68.85, ry = 180, when = "any" }, { kind = "medic", x = 29.5, z = 11.65, ry = 200, when = "any" },
  { kind = "clerk", x = -92.5, z = -68.45, ry = 180, when = "day" }, { kind = "clerk", x = 18.5, z = -150.35, ry = 180, when = "day" },
  { kind = "soldier", x = -39.5, z = -70.45, ry = 180, when = "checkpoint" }, { kind = "soldier", x = -45, z = -90.55, ry = 0, when = "checkpoint" },
  { kind = "police", x = -38, z = -91.25, ry = 0, when = "checkpoint" }, { kind = "soldier", x = -67, z = 9.85, ry = 180, when = "checkpoint" },
}
BUS_STOPS = { { x = -22, z = -13.55, ry = 0 }, { x = 14, z = -46.45, ry = 0 } }
QUEUES = {
  gas = { x = -88.4, z = -109.75, dx = -0.85, dz = 0, ry = 90 },
  freshway = { x = 17, z = -150.35, dx = 0, dz = -0.85, ry = 0 },
  hardware = { x = 16, z = -32.95, dx = 0.85, dz = 0, ry = 270 },
}
LOOT = { x0 = 9, x1 = 25, z0 = -141.75, z1 = -111.75 }
DENSITY = { [0] = 0.12, 0.08, 0.06, 0.06, 0.08, 0.2, 0.55, 0.85, 0.9, 0.7, 0.75, 0.85, 1.0, 0.95, 0.85, 0.85, 0.9, 1.0, 0.9, 0.7, 0.5, 0.35, 0.25, 0.18 }
ACC = { Cap = { 0, -0.03, 0 }, Beanie = { 0, -0.04, 0 }, Glasses = { 0, -0.13, 0.1 }, Backpack = { 0, -0.62, -0.2 },
  Bag = { 0.3, -1.25, 0.04 }, Briefcase = { 0.3, -1.25, 0.02 }, Phone = { 0.08, -0.6, 0.28 }, Cup = { 0.26, -1.0, 0.14 },
  Cane = { 0.32, -1.55, 0.18 }, Umbrella = { 0.18, 0.32, 0.05 }, WaterPack = { 0, -0.8, 0.32 } }

[Pedestrian]  (183 lines)
Pedestrian: an ambient townsperson walking a loop around a block's sidewalk.
Steps aside when Aaron is in the way, and stops politely when he is right in front.
── PORT NOTES (generated; regenerate with the spec) ──
System: City life: crowd, traffic, ambience
Inputs (inspector properties): minX (float), maxX (float), minZ (float), maxZ (float), speed (float),
  startOffset (float), reverse (bool), sidestep (float)
API (functions other scripts call): none
Events / hooks: none
Talks to: CityGraph, WeatherManager
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────

[TrafficManager]  (245 lines)
TrafficManager: cars on Main St, Dock St and S 38th St. Cars keep their distance, stop at red
lights, at checkpoints (from Sept 17) and for people in front of them; a driver honks when
Aaron walks in the road. A bus runs a loop and stops at two bus stops. Some cars pull into a
parking space for a while, then leave again.
── PORT NOTES (generated; regenerate with the spec) ──
System: City life: crowd, traffic, ambience
Inputs (inspector properties): carPrefab (GameObject), busPrefab (GameObject), root (GameObject),
  horn (AudioSource), brakes (AudioSource), lightA (GameObject), lightB (GameObject), carsPerLane (int),
  cruise (float)
API (functions other scripts call): isBusAt, carNear, getCarCount
Events / hooks: none
Talks to: CrowdManager, TensionManager, TimeManager
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────
Named constants:
LANES = {
  -- widened streets: arterials (Main St, S 38th) use the inner of two lanes each way beside a centre turn lane; Dock St one lane each way
  { z = -3.5, x0 = -56, x1 = 52, dir = 1 }, { z = 3.5, x0 = -56, x1 = 52, dir = -1 },
  { z = -41, x0 = -114, x1 = 52, dir = 1 }, { z = -37.5, x0 = -114, x1 = 52, dir = -1 },
  { z = -84, x0 = -165, x1 = 58, dir = 1 }, { z = -77, x0 = -165, x1 = 58, dir = -1 },
}
LIGHT_X = 0             -- both lit intersections are on the cross street at x = 0
SLOTS = { { x = -32, z = -10.85, lane = 1 }, { x = 24, z = -10.85, lane = 1 }, { x = -14, z = 10.85, lane = 2 } }
BUS_ROUTE = { { lane = 1, stopX = -22 }, { lane = 3, stopX = 14 } }
COLORS = { Color(0.75, 0.12, 0.1, 1), Color(0.15, 0.2, 0.35, 1), Color(0.8, 0.8, 0.82, 1), Color(0.2, 0.35, 0.22, 1), Color(0.95, 0.95, 0.93, 1), Color(0.1, 0.1, 0.11, 1), Color(0.55, 0.4, 0.25, 1) }

[CityGraph]  (110 lines)
CityGraph (generated from the city's sidewalks, plazas and lots; regenerate after moving buildings
or sidewalks): the pedestrian graph used before the strike. Nodes sit on walkable surfaces with
clearance; edges are only where nothing solid is in the way; crossings link the two sidewalks of a
road at its crosswalks. route(a, b) is A*. After the strike NPCs use the navmesh instead.
── PORT NOTES (generated; regenerate with the spec) ──
System: City life: crowd, traffic, ambience
Inputs (inspector properties): none
API (functions other scripts call): count, pos, isCrossing, nearest, randomNear, route
Events / hooks: none
Talks to: none
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────
Named constants:
RAW = (generated data table, omitted)
CROSSRAW = (generated data table, omitted)
DIRS = { {1,0},{1,1},{0,1},{-1,1},{-1,0},{-1,-1},{0,-1},{1,-1} }

[AmbientLife]  (149 lines)
AmbientLife: small signs of life around Aaron. Crows peck on the ground and fly off when he
comes close; gulls circle over the harbor; trees and flags move with the wind; neon signs
flicker at night. Only things near Aaron are animated.
── PORT NOTES (generated; regenerate with the spec) ──
System: City life: crowd, traffic, ambience
Inputs (inspector properties): flocks (GameObject), gulls (GameObject), trees (GameObject),
  neonRoot (GameObject)
API (functions other scripts call): none
Events / hooks: none
Talks to: TimeManager, WeatherManager
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────

[AmbientAudio]  (60 lines)
AmbientAudio: the city's sound layers, mixed by where Aaron is and what is happening:
traffic, crowd murmur (follows how many people are around), rain (follows the weather),
gulls near the harbor, shop music inside the mall. Volumes follow the settings sliders
(master x effects, master x music for the shop music) and drop indoors.
── PORT NOTES (generated; regenerate with the spec) ──
System: City life: crowd, traffic, ambience
Inputs (inspector properties): traffic (AudioSource), crowd (AudioSource), rain (AudioSource),
  gulls (AudioSource), shopMusic (AudioSource), mall (GameObject)
API (functions other scripts call): none
Events / hooks: none
Talks to: CrowdManager, CutawayBuilding, SettingsManager, TimeManager, WeatherManager
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────

[LightCuller]  (51 lines)
LightCuller: point lights only cost frame time near Aaron. Street lamps stay under
DayNightCycle's control (on at night); this only switches off the ones far away.
── PORT NOTES (generated; regenerate with the spec) ──
System: City life: crowd, traffic, ambience
Inputs (inspector properties): radius (float), interval (float)
API (functions other scripts call): none
Events / hooks: none
Talks to: none
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────


10.14 Week tension & news
-------------------------

[TensionManager]  (49 lines)
TensionManager: the scripted week before the strike (Sept 14-21). Panic 0-100 rises day
by day; flags tell scene directors what to show (night convoys, helicopters, checkpoints,
shortages, the residential gas cut on Sept 20 ~03:00, looting).
── PORT NOTES (generated; regenerate with the spec) ──
System: Week tension & news
Inputs (inspector properties): none
API (functions other scripts call): getDay, isGasCut, isLooting, isMilitaryNight, isHelicopterDay,
  isCheckpoints, getShortageLevel, getPanic
Events / hooks: none
Talks to: TimeManager
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────
Named constants:
BASE = { 5, 9, 22, 35, 50, 62, 78, 92 }

[TensionDirector]  (111 lines)
TensionDirector (city): turns the TensionManager's day-by-day state into things you see.
Night convoys with lights off and helicopters from Sept 16, checkpoints from Sept 17,
emptying shelves from Sept 18, the gas cut on Sept 20 ~03:00 (sold-out signs, closed cafe),
then the looted FreshWay. Crowds, queues and arguments come with the living city (3C).
── PORT NOTES (generated; regenerate with the spec) ──
System: Week tension & news
Inputs (inspector properties): convoy (GameObject), helicopter (GameObject), checkpoints (GameObject),
  shelves (GameObject), gasCutSigns (GameObject), looting (GameObject), alarmLight (GameObject),
  convoySpeed (float), heliEveryHours (float)
API (functions other scripts call): none
Events / hooks: none
Talks to: TensionManager, TimeManager
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────

[NewsManager]  (71 lines)
NewsManager: short evolving headlines per day (keys news.<day><a|b|c> in Localization).
TVs, the phone's News app and the car radio read it.
── PORT NOTES (generated; regenerate with the spec) ──
System: Week tension & news
Inputs (inspector properties): none
API (functions other scripts call): getLatestIndex, getHeadline, getHistory, queueRadio, consumeRadio
Events / hooks: none
Talks to: Localization, TimeManager
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────
Named constants:
ENTRIES = {
  {1, 6, "news.1a"}, {1, 12, "news.1b"}, {1, 19, "news.1c"},
  {2, 6, "news.2a"}, {2, 12, "news.2b"}, {2, 19, "news.2c"},
  {3, 6, "news.3a"}, {3, 12, "news.3b"}, {3, 20, "news.3c"},
  {4, 6, "news.4a"}, {4, 12, "news.4b"}, {4, 19, "news.4c"},
  {5, 6, "news.5a"}, {5, 12, "news.5b"}, {5, 19, "news.5c"},
  {6, 6, "news.6a"}, {6, 12, "news.6b"}, {6, 19, "news.6c"},
  {7, 3.5, "news.7a"}, {7, 9, "news.7b"}, {7, 15, "news.7c"}, {7, 21, "news.7d"},
}

[NewsTV]  (46 lines)
NewsTV: a screen showing the current headline (NewsManager). Read aloud as a subtitle when
Aaron walks up to it (subtitles setting permitting).
── PORT NOTES (generated; regenerate with the spec) ──
System: Week tension & news
Inputs (inspector properties): screenText (GameObject), hearRadius (float), label (string)
API (functions other scripts call): none
Events / hooks: none
Talks to: Hud, NewsManager
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────


10.15 Weather & daylight
------------------------

[WeatherManager]  (124 lines)
WeatherManager: clear / overcast / fog / drizzle / rain / wind, following a scripted
mid-September Tacoma schedule with smooth transitions. Scripts read rain, fog, wetness,
wind (direction and strength, for fallout drift later) and a daily forecast.
── PORT NOTES (generated; regenerate with the spec) ──
System: Weather & daylight
Inputs (inspector properties): transitionSeconds (float)
API (functions other scripts call): getState, getRain, getFog, getDim, getWetness, getWindSpeed, getWindDir,
  getWindVector, getForecastState, getForecastHigh, getForecastLow, getForecastRainChance,
  getForecastWindDir, getForecastWindSpeed, getDayIndex, forceState
Events / hooks: none
Talks to: TimeManager
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────
Named constants:
SCHEDULE = {
  [0] = { {0, "fog"}, {10, "overcast"}, {15, "drizzle"}, {20, "overcast"} },
  [1] = { {0, "overcast"}, {5, "fog"}, {11, "overcast"}, {17, "rain"}, {21, "drizzle"} },
  [2] = { {0, "drizzle"}, {7, "fog"}, {12, "overcast"}, {16, "clear"}, {21, "overcast"} },
  [3] = { {0, "overcast"}, {6, "fog"}, {10, "drizzle"}, {14, "wind"}, {19, "rain"} },
  [4] = { {0, "rain"}, {6, "drizzle"}, {11, "overcast"}, {18, "drizzle"} },
  [5] = { {0, "fog"}, {10, "overcast"}, {13, "clear"}, {19, "overcast"} },
  [6] = { {0, "overcast"}, {4, "fog"}, {9, "drizzle"}, {15, "rain"}, {20, "wind"} },
  [7] = { {0, "wind"}, {5, "overcast"}, {12, "drizzle"} },
}
TEMPS = { [0] = {17, 11}, {16, 12}, {18, 11}, {15, 10}, {14, 11}, {19, 10}, {16, 11}, {15, 9} }
WIND_DIR = { [0] = 200, 190, 170, 240, 210, 180, 230, 260 }

[WeatherFx]  (87 lines)
WeatherFx: shows the WeatherManager's weather in this map. Rain falls around Aaron (tilted
by the wind), fog thickens, roads and sidewalks turn glossy when wet, puddles appear.
Reusable: drop it in any map and point it at that map's rain, puddles and ground groups.
── PORT NOTES (generated; regenerate with the spec) ──
System: Weather & daylight
Inputs (inspector properties): rainFx (GameObject), puddles (GameObject), wetRootA (GameObject),
  wetRootB (GameObject), maxRainRate (float), dryGloss (float), wetGloss (float)
API (functions other scripts call): getDim
Events / hooks: none
Talks to: WeatherManager
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────

[DayNightCycle]  (113 lines)
DayNightCycle: drives the sun/moon light, ambient, sky, fog and street lamps from TimeManager.
── PORT NOTES (generated; regenerate with the spec) ──
System: Weather & daylight
Inputs (inspector properties): sunriseHour (float), sunsetHour (float), maxSunElevation (float),
  dayIntensity (float), moonIntensity (float), lampIntensity (float), nightFogColor (Color),
  nightAmbient (float)
API (functions other scripts call): none
Events / hooks: none
Talks to: TimeManager, WeatherManager
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────
Named constants:
DAWN = Color(1.0, 0.62, 0.42, 1)
DAY = Color(0.93, 0.94, 0.95, 1)
MOON = Color(0.55, 0.65, 0.92, 1)
FOG_NIGHT = Color(0.06, 0.08, 0.12, 1)
FOG_DUSK = Color(0.42, 0.35, 0.36, 1)
FOG_DAY = Color(0.6, 0.65, 0.68, 1)
SKY_NIGHT = Color(0.32, 0.38, 0.55, 1)
SKY_DAY = Color(0.5, 0.5, 0.5, 1)


10.16 Stealth
-------------

[StealthManager]  (67 lines)
StealthManager: noise events for the stealth system. Anything can emit a noise (footsteps,
a thrown can, a forced door); NPC guards poll recent noises. Shows a fading ring on the
ground when stealth is relevant (Aaron crouching, a guard nearby) or the noise is loud.
── PORT NOTES (generated; regenerate with the spec) ──
System: Stealth
Inputs (inspector properties): ringPrefab (GameObject)
API (functions other scripts call): emitNoise, getNoiseCount, getNoisePos, getNoiseRadius, getNoiseTime,
  setCrouching, isCrouching, guardNear, isGuardNear
Events / hooks: none
Talks to: none
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────
Named constants:
MAX = 16

[StealthGuard]  (322 lines)
StealthGuard: a reusable guard NPC. Patrols at night and notices Aaron by sight (vision cone:
shorter at night, in fog and rain, longer with the flashlight; low cover hides a crouching
Aaron) or by noise (footsteps, thrown cans, forced doors). Detection meter above the head:
unaware -> suspicious (goes to look) -> alert. The cone shows on the ground when stealth matters.
── PORT NOTES (generated; regenerate with the spec) ──
System: Stealth
Inputs (inspector properties): patrol (GameObject), model (GameObject), body (GameObject),
  cone (GameObject), meter (GameObject), flashlight (GameObject), viewAngle (float), viewRange (float),
  walkSpeed (float), runSpeed (float), dutyFrom (float), dutyTo (float), hearing (float)
API (functions other scripts call): isOnDuty, canGrab, setHeld, isHonest, isDown, takedown, release,
  getState, getMeter
Events / hooks: none
Talks to: Hud, Localization, PlayerController, StealthManager, TimeManager, WeatherManager
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────
Named constants:
LAYER_ALPHA = { 0.05, 0.08, 0.12 }

[TakedownUI]  (106 lines)
TakedownUI: grab a guard from behind (F) and decide: knock out, tie up (sheeting + tape),
kill and hide the body, use him as a human shield (only with another threat close), or let
him go. Liars talk differently from honest men; a liar let go betrays Aaron half the time.
── PORT NOTES (generated; regenerate with the spec) ──
System: Stealth
Inputs (inspector properties): none
API (functions other scripts call): isHolding
Events / hooks: none
Talks to: Hud, Inventory, KarmaManager, ListPanel, Localization, PersuasionManager, PlayerController,
  StealthGuard, TimeManager
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────
Named constants:
HONEST = { "grd.h1", "grd.h2", "grd.h3" }
LIAR = { "grd.l1", "grd.l2", "grd.l3" }

[Thrown]  (49 lines)
Thrown: a can or bottle Aaron throws as a distraction. Flies in an arc, then makes a noise
where it lands (guards go to look). Disappears after a while.
── PORT NOTES (generated; regenerate with the spec) ──
System: Stealth
Inputs (inspector properties): flightTime (float), noiseRadius (float)
API (functions other scripts call): launch
Events / hooks: none
Talks to: StealthManager
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────

[SurfaceNoise]  (15 lines)
SurfaceNoise: put on the collider of a noisy floor (gravel, broken glass, metal grating).
Aaron's footsteps on it are louder by 'multiplier' (see PlayerController).
── PORT NOTES (generated; regenerate with the spec) ──
System: Stealth
Inputs (inspector properties): multiplier (float)
API (functions other scripts call): none
Events / hooks: none
Talks to: none
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────


10.17 Combat & danger zones
---------------------------

[Combat]  (316 lines)
Combat: real-time fighting for Aaron. 1 fists, 2 melee weapon (knife or crowbar), 3 firearm
(pistol or shotgun), left click attacks toward the mouse, V kicks, R reloads, X bandages
(first aid kit; whiskey only disinfects). Gunshots are loud (noise ring, everyone hears).
Crouching behind something halves the chance enemy bullets hit. Wounds bleed until
bandaged; untreated wounds get infected after 12 game hours. Health 0 = game over.
── PORT NOTES (generated; regenerate with the spec) ──
System: Combat & danger zones
Inputs (inspector properties): enemyPrefab (GameObject)
API (functions other scripts call): lastShotAgo, attack, hurtAaron, enemyShot, isDead, spawnEnemy, spawnAt,
  spawnSiege, spawnFaction, getWeapon
Events / hooks: none
Talks to: ClueManager, EndingUI, Equipment, GameConfig, Hud, InspectionView, Inventory, ListPanel,
  Localization, Looter, PauseMenu, Phone, PlayerController, PoliceForce, SessionState, StealthManager,
  TestMode, TimeManager
Config keys read: armorBulletShare, armorMeleeShare, sealFistDmg, sealKickDmg, sealMeleeTaken
Session keys (SessionState): ammo.reserve, armor, health, mag., test.god, tool.crowbar
──────────────────────────────────────────────────

[Looter]  (272 lines)
Looter: an armed survivor that fights in real time. Hostile ones go for Aaron; others fight
the nearest member of another faction (a clash Aaron can join or ignore). It closes in on the
navmesh (gunmen flank), attacks with a club or a pistol, and runs when badly hurt. Being hit
by Aaron turns it against him and is remembered, so events know whose side he took.
── PORT NOTES (generated; regenerate with the spec) ──
System: Combat & danger zones
Inputs (inspector properties): kind (string), faction (string), hostile (Bool), hp (Float), speed (Float),
  sight (Float), meleeDmg (Float), gunDmg (Float), gunRange (Float), label (string), holdPos (Bool),
  targetsPlayer (Bool), hasGoal (Bool), goalX (Float), goalZ (Float), followPlayer (Bool)
API (functions other scripts call): getState, getTargetName, isDead, getHealth, getFaction, wasHitByPlayer,
  setHostile, wasKilledFleeing, takeHit
Events / hooks: none
Talks to: Combat, HotZones, StealthManager
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────

[HotZones]  (68 lines)
HotZones: dangerous areas after the strike, marked by objects tagged "HotZone" and named
"HotZone|<kind>|<radius>": dose (a fallout hot spot), fire (a burning building or wreck),
looters (their turf). NPCs route around them in character (Looter.navTarget): survivors avoid
all three, looters only fire. Aaron takes burns in fire and three times the dose in a hot spot.
── PORT NOTES (generated; regenerate with the spec) ──
System: Combat & danger zones
Inputs (inspector properties): none
API (functions other scripts call): refresh, count, zoneAt, blocking, doseFactor
Events / hooks: none
Talks to: Hud, Localization, SessionState
Config keys read: none
Session keys (SessionState): health
──────────────────────────────────────────────────


10.18 Prologue
--------------

[PrologueDirector]  (151 lines)
PrologueDirector: the night-shift round at the compressor station, as a control tutorial.
Steps are data: each has a text key and a condition. Reading the SCADA screen makes Mikko
leave with two agents in a black SUV; then his desk can be searched (work order, cigarette
pack note) and his "unplugged" monitor holds the bunker coordinates.
── PORT NOTES (generated; regenerate with the spec) ──
System: Prologue
Inputs (inspector properties): mikko (GameObject), agent1 (GameObject), agent2 (GameObject),
  suv (GameObject), cigPack (GameObject)
API (functions other scripts call): getStep, isMikkoGone
Events / hooks: none
Talks to: ClueManager, Hud, Localization, PhoneManager
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────
Named constants:
STEPS = {
  { key = "obj.move",    cond = "moved" },
  { key = "obj.gauges",  cond = "flags", ids = { "gauge1", "gauge2", "gauge3" } },
  { key = "obj.scada",   cond = "clue", id = "scada" },
  { key = "obj.watch",   cond = "event", id = "mikko_gone" },
  { key = "obj.desk",    cond = "clues", ids = { "work_order", "cig_note", "pipeline_map" } },
  { key = "obj.monitor", cond = "clue", id = "bunker_location" },
  { key = "obj.phone",   cond = "phone" },
  { key = "obj.home",    cond = "never" },
}
PATH = { Vector3(-13.2, 0.1, -2.5), Vector3(-11, 0.1, -8), Vector3(11.5, 0.1, -9), Vector3(12.2, 0.1, -14) }


10.19 Strike & fallout
----------------------

[StrikeDirector]  (262 lines)
StrikeDirector: the strike on Kitsap, ~30 km away, ~500 kt airburst. The minute is rolled per run
(TimeManager.strikeMin, 02:45-03:21) and never shown. When it hits:
 1) FLASH: the night sky turns white. At 30 km it does not burn; it blinds. Anyone with a line of
    sight to the northwest sky (outdoors, or by a window facing it) is dazzled for 10-60 s by how
    directly they faced it; behind a building, wall or vehicle, inside away from windows, or
    underground: unaffected. A red countdown shows the time to the shockwave (~88 s).
 2) RUMBLE a few seconds later: the ground shakes, car alarms, dogs (a warning).
 3) SHOCKWAVE at 0:00: windows burst (flying glass cuts anyone near one), people in the open are
    thrown (crouched behind something solid: bruises only). Underground, in a shelter or a
    windowless inner room: safe. Then fallout is minutes away: shelter or underground, or die.
The clock runs in real time from the flash until Aaron is under cover from the fallout.
── PORT NOTES (generated; regenerate with the spec) ──
System: Strike & fallout
Inputs (inspector properties): none
API (functions other scripts call): minutesLeft, getOutcome, getPhase, inCountdown, getBlind, getInjury,
  countdownLeft, reset
Events / hooks: none
Talks to: Combat, EndingUI, FalloutWind, GameConfig, Hud, Localization, PlayerController, SceneLoader,
  SessionState, ShelterManager, TimeManager
Config keys read: blastDmgMax, blastDmgMin, coverDmg, falloutDelayMax, falloutDelayMin, falloutGraceMin,
  flashBlindMax, flashBlindMin, glassDmgMax, glassDmgMin, kitsapAzimuth, kitsapElevation, shockSpeed,
  strikeDistanceKm, weaClockFactor, weaLeadMax, weaLeadMin
Session keys (SessionState): sewers.survivedStrike, strike.dazzled, strike.falloutDelay, strike.injury,
  strike.seen, wea.lead, wea.shown
──────────────────────────────────────────────────

[FalloutWind]  (158 lines)
── PORT NOTES (generated; regenerate with the spec) ──
System: Strike & fallout
Inputs (inspector properties): none
API (functions other scripts call): dirAt, factorAt, strikeDay, dirFor, factor, todayFactor, isWestNow,
  eventCount, eventList, hasForecast, source, knowledge, outingLine, nightWindKmh, nightWindLine,
  forecastText
Events / hooks: none
Talks to: ClueManager, GameConfig, Hud, Inventory, Localization, SessionState, ShelterSim, TimeManager
Config keys read: nightWindMax, nightWindMin
Session keys (SessionState): run.seed, wind.seedUsed
──────────────────────────────────────────────────
Named constants:
DIRS = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" }
BASE = { N = 0.9, NE = 0.8, E = 0.5, SE = 0.5, S = 0.8, SW = 1.0 }
WEST = 1.7


10.20 Shelter choice & move-in
------------------------------

[ShelterManager]  (97 lines)
ShelterManager: the five shelter options, their requirements and protection, the group that
goes in (Aaron + everyone convinced, + Ray in his bunker) and the move of supplies inside.
── PORT NOTES (generated; regenerate with the spec) ──
System: Shelter choice & move-in
Inputs (inspector properties): none
API (functions other scripts call): list, cap, pf, isCold, hasRay, requirement, available, canDig, dig,
  isDug, forceDug, forceSealed, choose, getChosen, groupSize, admitted, moveSupplies, seal, isSealed,
  sealLate, reset
Events / hooks: none
Talks to: ClueManager, Inventory, PersuasionManager, TimeManager
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────
Named constants:
SHELTERS = {
  ray_bunker    = { cap = 6,  pf = 1000, needs = "clue:ray_met", ray = true },
  basement      = { cap = 8,  pf = 40,   needs = "person:hannah" },   -- Hannah's house
  garden_bunker = { cap = 6,  pf = 200,  needs = "dug" },
  cave          = { cap = 10, pf = 400,  needs = "car", cold = true },
  valve_vault   = { cap = 12, pf = 1000, needs = "clue:bunker_location" },
}
ORDER = { "ray_bunker", "basement", "garden_bunker", "cave", "valve_vault" }

[ShelterUI]  (72 lines)
ShelterUI: at each shelter site: protection, room, requirements; choose it, dig the garden
bunker, and seal yourselves in before the strike (from Sept 20, noon).
── PORT NOTES (generated; regenerate with the spec) ──
System: Shelter choice & move-in
Inputs (inspector properties): none
API (functions other scripts call): open
Events / hooks: none
Talks to: GameConfig, Inventory, ListPanel, Localization, PersuasionManager, ShelterManager, StrikeDirector,
  TimeManager
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────

[DevonPickup]  (78 lines)
DevonPickup: on the night of Sept 20-21 an allied Devon comes with his pickup truck. If a
shelter is chosen and not yet sealed, he offers the ride: everything at home, on Aaron and in
the trunk goes into the shelter, Aaron is dropped at its door and the shelter is sealed before
the strike. Refused, he waits until 02:00 and leaves.
── PORT NOTES (generated; regenerate with the spec) ──
System: Shelter choice & move-in
Inputs (inspector properties): none
API (functions other scripts call): ride, isOffered, isDone
Events / hooks: none
Talks to: ClueManager, Hud, Inventory, ListPanel, Localization, PersuasionManager, ShelterManager,
  TimeManager
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────


10.21 Shelter simulation
------------------------

[ShelterSim]  (770 lines)
── PORT NOTES (generated; regenerate with the spec) ──
System: Shelter simulation
Inputs (inspector properties): none
API (functions other scripts call): goOutside, goSiege, saveState, doseRateOutside, doseRateInside, getDay,
  maxDays, memberCount, aliveCount, memberLine, pool_, daysOf, logLine, cycleTask, acceptRefugees, defend,
  looterAttack, raidQuietUntil, handleBody, outing, craft, craftDone, hasFlag, craftBasic, getDeaths, trapList, trapState,
  trapNeeds, isGroupTold, setGroupTold, armedCount, setTrap, radioTick, addLogLine, tripPack, tripWater,
  tripFood, tripShort, treatAsthma, rescueLeft, getRation, cycleRation, waterDays, isGenOn, toggleGen,
  genDays, kiAlertActive, kiOrdered, kiTablets, giveKI, setMorale, memberHealth, trust, addService,
  tradeList, tradeApply, restart, getRefugees, getPF
Events / hooks: nextEvent, pushEvent
Talks to: BunkerPrep, ClueManager, FactionManager, FalloutWind, GameConfig, Inventory, KarmaManager,
  Localization, PersuasionManager, SessionState, ShelterManager, TimeManager, WeatherManager
Config keys read: none
Session keys (SessionState): car.van, community.services, deb.foodDays, deb.meds, deb.waterDays,
  diana.health, group.alive, group.fates, group.stats, ki.days, load.shelter, load.shelter.outing,
  load.shelter.siege, outing.deconWater, outing.diana, outing.dose, outing.loot, outing.waterLeft,
  radio.corridor, radio.window, sewer.dose, sewer.mhp., sewers.reachedShelter, shelter.alive,
  shelter.avgDose, shelter.day, shelter.deaths, shelter.pf, shelter.total, siege.deaths, siege.defenders,
  siege.fledKilled, siege.raid, siege.result, siege.size, siege.sprung, siege.traps, siege.waves, thyroid.,
  vault.vehicle
──────────────────────────────────────────────────
Named constants:
RATES = {
  water = 4, food = 1, hygiene = 1, power = 1, genFuel = 0.5,
  r1 = 1000,               -- outside dose rate at H+1 (mSv/h), falls as t^-1.2
  rainBoost = 1.6,         -- first-day rain brings more fallout
  refugeeChance = 0.06, looterChance = 0.025, sicknessDose = 1000, lethalDose = 4000,
      -- quiet days after an attack: raidQuietRepelled when it was repelled (siege won, a defence choice that worked, the
      -- traps, or an armed guard on duty), raidQuietRobbed after a robbery or a breach
      raidQuietRepelled = 7, raidQuietRobbed = 4,
      -- meals (section 46): electric cooking, warming fuel, morale lost per person on a cold-food day
      warmFuel = 0.2, cookElectric = 0.1, coldFoodMorale = 2,
      -- unvented charcoal / wood fire (section 47)
      fireAir = 10, coHeadacheMorale = 2, coCollapseDays = 3, coCollapseHp = 20,
  maxDays = 60,
}
TASKS = { "rest", "cook", "purify", "guard", "care", "craft" }
SLOT = "quit_slot_shelter"
OUT_SLOT = "outing_shelter"   -- the shelter waits here while Aaron is outside
ZONES = { houses = "neighbors", store = "bikers", pharmacy = "medics", creek = "", cache = "" }
TRAPS = {
  spike_pit   = { needs = { "shovel", "lumber", "plastic_tape" }, keep = { shovel = true }, hours = 6, dmg = 40, infect = true, power = 0.25 },
  nail_board  = { needs = { "lumber" }, hours = 1, dmg = 20, infect = true, power = 0.1 },
  spring_pole = { needs = { "lumber", "plastic_tape" }, hours = 3, dmg = 30, power = 0.15 },
  can_alarm   = { needs = {}, hours = 0.5, dmg = 0, alarm = true, power = 0 },
  barricade   = { needs = { "lumber", "lumber" }, hours = 4, dmg = 25, power = 0.2 },
}
TRAP_ORDER = { "spike_pit", "nail_board", "spring_pole", "can_alarm", "barricade" }
SKILLS = { "medic", "engineer", "cook", "scout", "none", "none" }
SPOTS = { houses = { water = 30, food = 6 }, store = { food = 12, hygiene = 6 }, pharmacy = { meds = 6, inhaler = 7 }, creek = { dirty = 60 }, cache = { water = 80, food = 30, meds = 10, inhaler = 10 } }
UNIT = { water = 20, food = 1, meds = 1, inhaler = 1, fuel = 1, hygiene = 1, power = 1, alcohol = 1, ethanol = 1, smoke = 2 }
POOLKEY = { water = "water", food = "foodReady", meds = "meds", inhaler = "inhaler", fuel = "fuel", hygiene = "hygiene", power = "power", alcohol = "alcohol", ethanol = "gen", smoke = "smoke" }

[ShelterScreen]  (304 lines)
ShelterScreen: what the player sees and does in the shelter. Dashboard on the left; keys:
T group & tasks, O outing, K crafting, Space speed (x1 / x10 / x60), L leave for the triage
center (from day 14). Events (refugees, looters, a death) open a choice and pause time.
── PORT NOTES (generated; regenerate with the spec) ──
System: Shelter simulation
Inputs (inspector properties): dashboard (Text), hints (Text), people (GameObject)
API (functions other scripts call): asthmaActive
Events / hooks: none
Talks to: BarterUI, ClueManager, EndingUI, FalloutWind, Hud, ListPanel, Localization, RoadTrip, SceneLoader,
  SessionState, ShelterSim, TimeManager
Config keys read: none
Session keys (SessionState): journey.leaveDay, outing.diana
──────────────────────────────────────────────────
Named constants:
SPOT_LIST = { "houses", "store", "pharmacy", "creek", "cache" }
TRAPS = { "spike_pit", "nail_board", "spring_pole", "can_alarm", "barricade" }
RECIPES = { "kap", "toilet", "shield", "kfm", "heater", "filter", "radio_power", "rain" }

[ShelterPanels]  (69 lines)
ShelterPanels: close-ups of the shelter's water valve (V) and generator (G). The valve sets the
daily water ration (4 / 3 / 2 L per person), the generator switch saves diesel at the cost of
light, radio and the air pump. Readouts are shown on the panels and in a HUD card.
── PORT NOTES (generated; regenerate with the spec) ──
System: Shelter simulation
Inputs (inspector properties): none
API (functions other scripts call): none
Events / hooks: none
Talks to: Hud, InspectionView, ListPanel, Localization, ShelterSim
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────


10.22 Mikko's bunker (Valve Vault 9)
------------------------------------

[BunkerPrep]  (61 lines)
── PORT NOTES (generated; regenerate with the spec) ──
System: Mikko's bunker (Valve Vault 9)
Inputs (inspector properties): none
API (functions other scripts call): list, isDone, unlocked, needs, missing, tooLate, doTask, forceDone,
  doneList, reset
Events / hooks: none
Talks to: ClueManager, Inventory, TimeManager
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────
Named constants:
TASKS = {
  farm      = { "seedlings:1", "seeds:1", "potting_soil:2" },   -- hydroponic mini-farm: fresh food later
  cistern   = { "chlorine_tabs:1" },                            -- open the inlet valve + chlorine: safe water
  infirmary = {},                                               -- two weeks of meds already there: sort them
  garage    = { "engine_oil:1", "gasoline:1", "car_battery:1" }, -- the vehicle for the final journey
  armory    = { "gun_oil:1" },                                  -- the weapons only need oiling
  power     = { "diesel:2" },                                   -- solar panels + diesel generator
}
ORDER = { "farm", "cistern", "infirmary", "garage", "armory", "power" }

[VaultTaskView]  (53 lines)
VaultTaskView: one preparation station in Valve Vault 9, seen in close-up. Clicking the station's
hotspot (hs_do) does the task if Aaron brought what it needs, and says what is missing if not.
── PORT NOTES (generated; regenerate with the spec) ──
System: Mikko's bunker (Valve Vault 9)
Inputs (inspector properties): taskId (string), ownerName (string), doneMarker (GameObject)
API (functions other scripts call): none
Events / hooks: none
Talks to: BunkerPrep, GameConfig, Hud, InspectionView, Localization
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────

[BunkerSite]  (36 lines)
BunkerSite: the outside of Valve Vault 9. The two vehicle blast door leaves swing open when Aaron
comes near the apron knowing where the vault is, and close again when he walks away.
── PORT NOTES (generated; regenerate with the spec) ──
System: Mikko's bunker (Valve Vault 9)
Inputs (inspector properties): leafL (GameObject), leafR (GameObject), apron (GameObject)
API (functions other scripts call): getAngle
Events / hooks: none
Talks to: ClueManager
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────

[MikkoRoom]  (86 lines)
MikkoRoom: Mikko's sealed inner room in Valve Vault 9. The switchboard (close-up, four breakers)
powers the inner steel door when breakers 1, 3 and 4 are on (the code is in the blueprint's title
block); the safe inside then opens once. Also turns the room labels toward the camera.
── PORT NOTES (generated; regenerate with the spec) ──
System: Mikko's bunker (Valve Vault 9)
Inputs (inspector properties): door (GameObject), labels (GameObject)
API (functions other scripts call): isOpen, toggle, openSafe
Events / hooks: none
Talks to: ClueManager, Hud, InspectionView, Inventory, Localization, MoneyManager, SessionState
Config keys read: none
Session keys (SessionState): mikko.inner, mikko.safe
──────────────────────────────────────────────────
Named constants:
PATTERN = { true, false, true, true }

[BunkerRooms]  (98 lines)
BunkerRooms: when the group shelters in Valve Vault 9, the shelter scene shows Mikko's bunker instead
of the generic room. Members stand in the room of their task (rest = dormitory, cook = kitchen,
purify = cistern, guard = garage, care = infirmary, craft = workbench) and each system's room label
shows its live state (generator, batteries, cistern, stores, infirmary, filters, hydroponics, radio).
── PORT NOTES (generated; regenerate with the spec) ──
System: Mikko's bunker (Valve Vault 9)
Inputs (inspector properties): bunker (GameObject), genericRoom (GameObject), people (GameObject)
API (functions other scripts call): isActive, memberRoom
Events / hooks: none
Talks to: BunkerPrep, Localization, SessionState, ShelterManager, ShelterSim
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────


10.23 Outings, looter jobs & sieges
-----------------------------------

[OutingDirector]  (294 lines)
OutingDirector: Aaron outside the shelter after the strike. Dose accrues in real time from
the outside rate (7-10 rule, R1 * t^-1.2, more in rain), cut by protective gear; dust
contamination builds up and is washed off at the airlock (30 min, 20 L of water) or carried
inside. Loot spots hold less each day since the strike (others got there first) and stay
emptied once taken. Looters show up more as days pass and when trust is low.
── PORT NOTES (generated; regenerate with the spec) ──
System: Outings, looter jobs & sieges
Inputs (inspector properties): r1 (Float), stockDays (Float), deconWater (Float), deconMinutes (Float)
API (functions other scripts call): saveState, getEvent, forceEvent, getDose, getContam, spotItems,
  returnNow
Events / hooks: none
Talks to: ClueManager, Combat, Equipment, FactionManager, FalloutWind, GameConfig, HotZones, Hud, Inventory,
  KarmaManager, Localization, Looter, SceneLoader, SessionState, TimeManager, WeatherManager
Config keys read: none
Session keys (SessionState): outing.deconWater, outing.dose, outing.loot, outing.looted., outing.resume,
  outing.returnScene, outing.waterLeft, sewer.dose
──────────────────────────────────────────────────
Named constants:
LOOT = {
  house   = { "canned_case:1", "water_jug:1", "first_aid:1", "hygiene_kit:1", "cigarettes:2", "alcohol:1" },
  store   = { "canned_case:2", "water_pack:2", "rice_bag:1", "cigarettes:3", "batteries:1" },
  pharmacy = { "painkillers:3", "first_aid:1", "inhaler:1", "ki_pills:1" },
  garage  = { "gasoline:1", "plastic_tape:1", "ammo:1" },
}
EVENTS = { { id = "biker", victim = "bikers", label = "fac.v.bikers", kind = "pistol" }, { id = "neighbor", victim = "neighbors", label = "fac.v.neighbors", kind = "melee" }, { id = "medic", victim = "medics", label = "fac.v.medics", kind = "melee" }, { id = "offer" } }

[LooterJobs]  (150 lines)
LooterJobs: on the looter path, the looter boss waits near the airlock on every outing (J to
talk). Jobs: guide a raid on a survivor stash (his crew follows Aaron there and fights the
defenders; Aaron gets a share), or sell information on other survivors' shelters and caches
(paid at once; betraying people he knows costs more karma and is remembered). E to talk.
── PORT NOTES (generated; regenerate with the spec) ──
System: Outings, looter jobs & sieges
Inputs (inspector properties): none
API (functions other scripts call): hasBoss, raidState, doRaid, giveInfo
Events / hooks: none
Talks to: ClueManager, Combat, FactionManager, Hud, Inventory, KarmaManager, ListPanel, Localization,
  Looter, SessionState
Config keys read: none
Session keys (SessionState): lj.given.
──────────────────────────────────────────────────
Named constants:
INFO = {
  { id = "ray", betray = true, reward = { "canned_case:2", "ammo:1" } },
  { id = "hospital", betray = true, reward = { "painkillers:4", "first_aid:1" } },
  { id = "neighbors", betray = false, reward = { "canned_case:1", "water_jug:1" } },
  { id = "kearny", betray = false, reward = { "gasoline:1", "ammo:1" } },
}

[SiegeDirector]  (227 lines)
SiegeDirector: looters attack the shelter in real time. Prep: assign the group's defenders to
the three posts (door, loophole, roof), then start. Waves come from the edges; armed traps
spring on whoever steps on them (the barricade slows them), allied Iron Ravens fight beside
the group. N negotiates (hand over food) before the first shot. Attackers at the door wear it
down; if it breaks the shelter is plundered. Results go back to the shelter simulation.
── PORT NOTES (generated; regenerate with the spec) ──
System: Outings, looter jobs & sieges
Inputs (inspector properties): doorHp (Float), breachRate (Float)
API (functions other scripts call): saveState, getPhase, getDoor, getResult, assignPost, beginNow,
  negotiate, attackerCount
Events / hooks: none
Talks to: ClueManager, Combat, FactionManager, Hud, KarmaManager, ListPanel, Localization, Looter,
  SceneLoader, SessionState
Config keys read: none
Session keys (SessionState): load.shelter.siege, siege.deaths, siege.defenders, siege.fledKilled,
  siege.raid, siege.result, siege.resume, siege.size, siege.sprung, siege.traps, siege.waves, trap.spot.
──────────────────────────────────────────────────
Named constants:
POSTS = { "door", "loophole", "roof" }
TRAPDMG = { spike_pit = 60, nail_board = 35, spring_pole = 45 }
DEFAULT_SPOT = { nail_board = 1, spike_pit = 2, spring_pole = 3, can_alarm = 6, barricade = 1 }
LINES = { can_alarm = true, barricade = true }


10.24 Sewers
------------

[SewerSim]  (594 lines)
SewerSim: the sewers as a last-resort refuge on strike night. Children of this object:
 "Pallet"            wooden pallets: E to pick up and carry, E to put down (stacks on another)
 "Steel Door"        locked door to the junction chamber (crowbar = loud, pick gun = quiet)
 "Junction"          box marking the junction chamber (dry, stays dry in the rain)
 "Crank Lamp", "Gear Tarp", "Gear Rope", "Supply Crate"   gear in the junction chamber
 "Low|<id>"          low sections (boxes) that flood when it rains; "Flood|<id>" their water
 "Gas"               box of a gas pocket (headache, leave the area)
 "Ladder|<district>|<cityX>|<cityZ>"   ways up to the city; "Lamp Light" the junction's light
Every day: morale, cold and damp, rats, water, hygiene and infections, shown on the dashboard.
── PORT NOTES (generated; regenerate with the spec) ──
System: Sewers
Inputs (inspector properties): dashText (GameObject), flashlight (GameObject)
API (functions other scripts call): sleep, followerCount, followerPos, isSafeSpot, isFlooding, testRain,
  groupLine, testCampHere
Events / hooks: none
Talks to: Combat, Equipment, FactionManager, FalloutWind, Hud, Inventory, ListPanel, Localization,
  PersuasionManager, SceneLoader, SessionState, ShelterManager, StealthManager, TimeManager, WeatherManager
Config keys read: none
Session keys (SessionState): diana.health, health, outing.returnScene, sewer.camp, sewer.charge,
  sewer.doorOpen, sewer.dose, sewer.food, sewer.inMin, sewer.inf, sewer.lamp, sewer.lastNotes,
  sewer.members, sewer.mhp., sewer.mhp.Aaron, sewer.morale, sewer.skinDays, sewer.took., sewer.water,
  sewer.wet, sewers.reachedShelter, sewers.used, spawn.pending, tool.crowbar, tool.pickgun
──────────────────────────────────────────────────
Named constants:
SHELTER_IDS = { "ray_bunker", "basement", "garden_bunker", "cave", "valve_vault" }


10.25 Road trip to JBLM
-----------------------

[RoadTrip]  (254 lines)
── PORT NOTES (generated; regenerate with the spec) ──
System: Road trip to JBLM
Inputs (inspector properties): none
API (functions other scripts call): aliveCount, avgHealth, hurtGroup, isActive, leaveDay, hostileChance,
  vehicle, dose, water, food, rateNow, slot, rollCarState, canRepair, begin, leaveMap, night, addDose,
  consume, addSupplies, card, arrive, testTeleport, testOnGround, arrested
Events / hooks: onFoot
Talks to: ClueManager, Combat, EndingUI, FactionManager, FalloutWind, GameConfig, Hud, Inventory,
  KarmaManager, ListPanel, Localization, SceneLoader, SessionState, TimeManager
Config keys read: empDead, empNorthwestShift, empRepair, empRestart, empRun, roadDeposition, roadEarlyHot,
  roadShortMult
Session keys (SessionState): car.parkX, car.parkZ, car.van, emp.carState, group.alive, group.fates,
  group.stats, health, journey.dose, journey.leaveDay, journey.saved, trip.abandoned, trip.active,
  trip.dose, trip.food, trip.leaveDay, trip.members, trip.route, trip.short, trip.slot, trip.vehicle,
  trip.water, vault.vehicle
──────────────────────────────────────────────────
Named constants:
SLOT_KEY = { "trip.slot1", "trip.slot2", "trip.slot3", "trip.slot4" }

[RoadSegment]  (251 lines)
RoadSegment: one half-day map of the road to the triage center. Children of this object:
 "Exit|<scene>|<labelKey>|<hoursFoot>|<hoursCar>|<carOk 0/1>|<exposure>"  ways out (E to take);
    scene ARRIVE = the triage center (end of the trip)
 "Search|<id>"  a house, a shop or a car to search once (E)
 "Event Spot"   possible places for this map's 1-2 random events
 "Army Post", "Gate"  (checkpoint map only)
segKey "bivouac" turns the map into the night camp, "checkpoint" into the army checkpoint.
── PORT NOTES (generated; regenerate with the spec) ──
System: Road trip to JBLM
Inputs (inspector properties): segKey (string), exposure (Float), zoneFaction (string)
API (functions other scripts call): eventKinds, forceEvent, rerollEvents, isCleared
Events / hooks: none
Talks to: ClueManager, Combat, FactionManager, Hud, Inventory, KarmaManager, ListPanel, Localization,
  RoadTrip, SessionState, TimeManager
Config keys read: none
Session keys (SessionState): trip.abandoned, trip.escort, trip.searched., trip.vehicle
──────────────────────────────────────────────────
Named constants:
NEUTRAL = { "survivors", "trader", "find", "patrol" }
CAMP = { "where", "fire", "guard", "share" }


10.26 Health conditions
-----------------------

[AsthmaManager]  (91 lines)
AsthmaManager: Diana's asthma outside the shelter. During the city week (once Hannah has
entrusted her to Aaron) and on outings she joins, attacks come from dust (wind), smoke (the
city burning in the last days) and stress (panic). An attack gives 15 real seconds: a puff of
the rescue inhaler (200 puffs a canister) or calming her (works half the time); untreated, she
loses 35 health, kept in the session for the shelter.
── PORT NOTES (generated; regenerate with the spec) ──
System: Health conditions
Inputs (inspector properties): none
API (functions other scripts call): puffs, health, triggerAttack
Events / hooks: none
Talks to: Hud, Inventory, ListPanel, Localization, PersuasionManager, SessionState, TensionManager,
  TimeManager, WeatherManager
Config keys read: none
Session keys (SessionState): diana.health, outing.diana, rescue.puffs
──────────────────────────────────────────────────


10.27 Character look & gear
---------------------------

[Equipment]  (114 lines)
Equipment: Aaron's look in two layers. Clothes are cosmetic and live in the wardrobe
(state "wardrobe.owned", "outfit.<slot>"); equipment is gear from the bag with a durability
(state "equip.<slot>", "dur.<item>") that wears with use and breaks at 0. visualSpec() gives the
parts to draw (equipment over clothes) to the stand-in (AaronLook) and the preview doll.
── PORT NOTES (generated; regenerate with the spec) ──
System: Character look & gear
Inputs (inspector properties): none
API (functions other scripts call): owned, owns, giveCloth, outfit, setOutfit, cycleOutfit, findCloth, worn,
  isWorn, durability, equip, unequip, toggle, wear, repair, hideEquip, isHidden, version, visualSpec
Events / hooks: none
Talks to: GameConfig, Hud, Inventory, Localization, SessionState
Config keys read: none
Session keys (SessionState): armor, dur., equip., look.hideEquip, look.v, outfit., wardrobe.owned
──────────────────────────────────────────────────
Named constants:
SLOTS = { "legs", "feet", "coat", "hands", "face", "head" }
OUTFIT = { "head", "top", "bottom", "shoes", "hair", "beard", "hairColor" }
EQUIP_COLOR = { waders = "0.2,0.27,0.18", oilskin = "0.95,0.78,0.12", work_gloves = "0.55,0.42,0.2", gas_mask = "0.3,0.32,0.33", helmet = "0.3,0.34,0.24", vest = "0.12,0.14,0.2", rubber_boots = "0.12,0.25,0.14" }

[WardrobeUI]  (180 lines)
WardrobeUI: Aaron's character screen (U). Two tabs on the list panel: Wardrobe (clothes and
hair, cosmetic, changed only at home or in a shelter) and Equipment (gear in the bag with its
durability: wear / take off, repair with a kit). A clothing store opens it in shop mode.
The doll on the left shows both layers; a button hides the equipment visuals.
── PORT NOTES (generated; regenerate with the spec) ──
System: Character look & gear
Inputs (inspector properties): none
API (functions other scripts call): canChange, open, openShop, close, isOpen
Events / hooks: none
Talks to: Equipment, GameConfig, Hud, Inventory, ListPanel, Localization, MoneyManager, SessionState
Config keys read: none
Session keys (SessionState): armor
──────────────────────────────────────────────────
Named constants:
OUT_SLOTS = { "head", "top", "bottom", "shoes", "hair", "beard", "hairColor" }
HAIR = { short = { 76, 28, 150 }, buzz = { 72, 14, 156 }, long = { 86, 64, 132 } }
BEARD = { stubble = { 50, 16, 92 }, full = { 60, 34, 88 } }
HOME = Vector3(-37, 0, 11.75)

[AaronLook]  (49 lines)
AaronLook: draws Aaron's clothes and worn equipment on his test-mode stand-in, from
Equipment.visualSpec(). Parts are children of StandIn/Look, tinted per piece; a part not in the
spec is hidden. Real models replace this in the polish pass.
── PORT NOTES (generated; regenerate with the spec) ──
System: Character look & gear
Inputs (inspector properties): none
API (functions other scripts call): apply
Events / hooks: none
Talks to: Equipment
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────
Named constants:
HAIR = { short = { 0.42, 0.2, 0.42, 1.66 }, buzz = { 0.4, 0.1, 0.4, 1.7 }, long = { 0.47, 0.4, 0.47, 1.58 } }
BEARD = { stubble = { 0.26, 0.07, 0.1, 1.38 }, full = { 0.3, 0.17, 0.14, 1.34 } }


10.28 Endings & debrief
-----------------------

[EndingUI]  (60 lines)
EndingUI: end screens (death outside, death in the shelter, arrival at the triage center) with
a debrief that compares the player's choices with real preparedness advice.
── PORT NOTES (generated; regenerate with the spec) ──
System: Endings & debrief
Inputs (inspector properties): none
API (functions other scripts call): show
Events / hooks: none
Talks to: Debrief, ListPanel, Localization, SceneLoader, SessionBootstrap
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────

[Debrief]  (105 lines)
Debrief: the end-of-game summary (lives saved) and a comparison of the player's choices with
real advice (FEMA, Ready.gov, CDC, Kearny's Nuclear War Survival Skills), with the game's
simplifications flagged.
── PORT NOTES (generated; regenerate with the spec) ──
System: Endings & debrief
Inputs (inspector properties): none
API (functions other scripts call): livesSaved, summary, epilogue, lines
Events / hooks: none
Talks to: ClueManager, FactionManager, KarmaManager, Localization, PersuasionManager, SessionState,
  ShelterManager
Config keys read: none
Session keys (SessionState): none
──────────────────────────────────────────────────


11. LOCATIONS & INTERACTIONS PER MAP
====================================

(filled by the location pass below)
[Map1_Station (prologue)] 33 interaction points
  cable     cable                  Power cable  [flagId=mikko_monitor_powered]
  exit      drive_home             Aaron's pickup  [sceneName=Scene]
  inspect   board                  Notice board
  inspect   books                  Bookshelf
  inspect   cig_note               Mikko's cigarette pack  [clueId=cig_note]
  inspect   coffee                 Coffee machine
  inspect   compressor             Compressor C-1  [flagId=gauge1]
  inspect   fridge                 Fridge
  inspect   gauge2                 Compressor C-2  [flagId=gauge2]
  inspect   gauge3                 Compressor C-3  [flagId=gauge3]
  inspect   glassdoor              Glass door
  inspect   hazard                 Hazard sign
  inspect   lockerA                Aaron's locker
  inspect   lockerM                Mikko's locker
  inspect   logbook                Shift logbook
  inspect   manifest               Delivery manifests
  inspect   monitors               SCADA screen  [clueId=scada]
  inspect   pallet                 Parts pallet
  inspect   phone                  On-call phone
  inspect   photo                  Framed photo
  inspect   pipeline_map           Pipeline map  [clueId=pipeline_map]
  inspect   poster                 Safety poster
  inspect   radio                  Radio
  inspect   roster                 Shift roster
  inspect   shelves                PPE shelves
  inspect   tank                   Condensate tank
  inspect   tv                     TV
  inspect   valve                  Main valve
  inspect   vending                Vending machine
  inspect   whiteboard             Whiteboard
  inspect   work_order             Work order  [clueId=work_order]
  view      corkboard              Mikko's cork board
  view      mikkoScreen            Mikko's monitor  [clueId=bunker_location, flagId=mikko_monitor_powered]

[Scene (South Tacoma city, incl. Valve Vault 9 interior zone)] 124 interaction points
  clothes   clothing               Tacoma Outfitters (clothing)
  door      armory                 Armory
  door      backdoor_gunshop       Back-room door
  door      backdoor_hardware      Back-room door
  door      backdoor_pawnshop      Back-room door
  door      backdoor_pharmacy      Back-room door
  door      door_locksmith         Keystone Lock & Key door
  door      evidence               Evidence cage  [keyItem=evidence_key]
  door      secure                 Secure door (buzzer lock)
  inspect   aaron_bed              Bed
  inspect   aaron_kitchen          Kitchenette
  inspect   aaron_tv               TV
  inspect   pd_log                 Evidence log
  inspect   police_cells           Holding cells
  location  apartment              Aaron's Apartment
  location  asian_market           Golden Lotus Asian Market  [storeId=asian_market, hours 8-21]
  location  bank                   Bank  [storeId=bank, hours 9-17 (closed Sun)]
  location  biker_bar              Iron Ravens MC — Bar  [storeId=biker_bar, hours 16-3]
  location  cascade_mall           Cascade Mall  [hours 10-21]
  location  fire_station           Fire Station 8
  location  freshway               FreshWay Supermarket  [storeId=freshway]
  location  garage                 Car Garage  [hours 8-18]
  location  gas_station            Summit Fuel  [storeId=gas_station]
  location  gun_back               Stockroom  [storeId=gun_back]
  location  gun_shop               Gun Shop  [storeId=gun_shop, hours 10-19]
  location  harbor_cafe            Harbor Cafe  [hours 6-18]
  location  hardware_back          Stockroom  [storeId=hardware_back]
  location  hardware_store         Hardware Store  [storeId=hardware_store, hours 7-21]
  location  hospital               Hospital
  location  latino_market          Mercado La Esperanza  [storeId=latino_market, hours 8-20]
  location  locksmith              Keystone Lock & Key  [hours 9-18 (closed Sun)]
  location  pawn_back              Stockroom  [storeId=pawn_back]
  location  pawn_shop              Pawn Shop  [storeId=pawn_shop, hours 10-19]
  location  pharmacy               Pharmacy  [storeId=pharmacy]
  location  police_station         Police Station
  location  quickstop              QuickStop 24  [storeId=quickstop]
  location  smoke_shop             Smoke & Lotto  [storeId=smoke_shop, hours 7-22]
  location  summit_back            Stockroom  [storeId=summit_back]
  location  supermarket            Supermarket  [storeId=supermarket]
  manhole   manhole_bank           Manhole  [sceneName=49|5]
  manhole   manhole_bar            Manhole  [sceneName=6|-2.8]
  manhole   manhole_freshway       Manhole  [sceneName=15|-19.5]
  manhole   manhole_garage         Manhole  [sceneName=-25|-2.6]
  manhole   manhole_hardware       Manhole  [sceneName=-20|19]
  manhole   manhole_pine_view      Manhole  [sceneName=-34|2.8]
  manhole   storm_drain_outfall    Storm drain outfall  [sceneName=-38|0, flagId=outfall]
  person    auto_garage            Ortega Auto Repair (the old van)  [personId=garage]
  person    talk_bar_patrons       Bar patrons  [personId=bar_patrons]
  person    talk_bikers            The Iron Ravens' president  [personId=bikers]
  person    talk_claire            Claire Bennett (meteorologist)  [personId=claire]
  person    talk_devon             Devon (your friend with the pickup)  [personId=devon]
  person    talk_doctor            ER doctor  [personId=doctor]
  person    talk_hannah            Hannah (your sister, ER nurse)  [personId=hannah]
  person    talk_ray               Ray, at register 3  [personId=ray]
  person    talk_stranger_bus      A passer-by  [personId=stranger_bus]
  person    talk_stranger_mall     A passer-by  [personId=stranger_mall]
  person    talk_stranger_park     A passer-by  [personId=stranger_park]
  person    talk_stranger_street   A passer-by  [personId=stranger_street]
  pickup    crowbar_firestation    Crowbar  [itemId=crowbar]
  pickup    crowbar_garage         Crowbar  [itemId=crowbar]
  pickup    crowbar_gasstation     Crowbar  [itemId=crowbar]
  pickup    pd_key                 Evidence room key  [itemId=evidence_key]
  pickup    pd_loot_ammo           Seized ammunition  [itemId=ammo x2]
  pickup    pd_loot_cash           Seized cash  [itemId=cash x1200]
  pickup    pd_loot_gas_mask       Seized mask  [itemId=gas_mask]
  pickup    pd_loot_painkillers    Seized pills  [itemId=painkillers x6]
  pickup    pd_loot_pistol         Seized pistol  [itemId=pistol]
  pickup    pickgun_locksmith      Pick gun (drawer)  [itemId=pickgun]
  pickup    pol_armory_ammo        Police armory  [itemId=ammo x2]
  pickup    pol_armory_vest        Police armory  [itemId=vest]
  pickup    pol_lockers            Police locker room  [itemId=vest]
  pickup    pol_lockers_w          Police locker room  [itemId=vest]
  pickup    throwable_0            Empty can  [itemId=can]
  pickup    throwable_1            Empty bottle  [itemId=can]
  pickup    throwable_2            Empty can  [itemId=can]
  pickup    throwable_3            Empty bottle  [itemId=can]
  pickup    throwable_4            Empty can  [itemId=can]
  pickup    throwable_5            Empty can  [itemId=can]
  pickup    throwable_6            Empty can  [itemId=can]
  shelter   shelter_basement       Diana's basement  [shelterId=basement]
  shelter   shelter_cave           Foothills cave  [shelterId=cave]
  shelter   shelter_garden_bunker  Garden bunker (to dig)  [shelterId=garden_bunker]
  shelter   shelter_ray_bunker     Ray's shelter  [shelterId=ray_bunker]
  shelter   shelter_valve_vault    Valve Vault 9  [shelterId=valve_vault]
  teleport  apt_elevator_down      Elevator
  teleport  apt_elevator_up        Elevator
  teleport  location               Escape shaft
  teleport  location               Hatch in the grass  [clueId=bunker_location]
  teleport  location               Vehicle blast door
  teleport  location               Vehicle blast door  [clueId=bunker_location]
  teleport  mall_elevator_down     Elevator
  teleport  mall_elevator_up       Elevator
  teleport  pd_elev0               Elevator
  teleport  pd_elev1               Elevator
  teleport  vault_door             Armored door (Valve Vault 9)  [clueId=bunker_location]
  teleport  vault_ladder           Ladder to the surface
  trader    trader_harbor          Dock worker trading  [personId=harbor]
  trader    trader_vet             Former army medic  [personId=vet]
  trunk     pol_trunk1             Police car trunk
  trunk     pol_trunk2             Police car trunk
  trunk     police_trunk_lot1      Police car trunk
  trunk     police_trunk_lot2      Police car trunk
  trunk     police_trunk_sally     Police car trunk
  view      car_hood               Car hood
  view      car_trunk              Car trunk
  view      fire_lockers           Firefighters' lockers
  view      fire_office            Office (upstairs)
  view      fire_pump              Fire engine pump
  view      pharm_desk             Manager's desk
  view      pharmacy_back          Stockroom  [storeId=pharmacy_back]
  view      shelf_freshway         FreshWay shelf
  view      shelf_gas_station      Gas station shelf
  view      shelf_gun_shop         Gun shop rack
  view      shelf_hardware_store   Hardware shelf
  view      shelf_pharmacy         Pharmacy shelf
  view      vault_armory           Armory
  view      vault_blueprint        Bunker blueprint
  view      vault_cistern          Cistern: inlet valve
  view      vault_farm             Hydroponic farm
  view      vault_garage           Garage: the vehicle
  view      vault_infirmary        Infirmary
  view      vault_power            Power: solar + diesel generator
  view      vault_safe             Mikko's safe
  view      vault_switch           Switchboard

[Shelter] 0 interaction points


[Outing] 0 interaction points; scripted markers: HotZone|dose x1, HotZone|fire x1, HotZone|looters x1


[Siege] 0 interaction points; scripted markers: HotZone|fire x1


[Sewers] 0 interaction points; scripted markers: Ladder|hardware x1, Ladder|freshway x1, Ladder|bank x1, Ladder|apartment x1, Ladder|bar x1, Ladder|garage x1


[Road1_SouthTacoma] 0 interaction points; scripted markers: HotZone|fire x1, Exit|Road2_I5 x1, Exit|Road2_Lakewood x1, HotZone|dose x1


[Road2_I5] 0 interaction points; scripted markers: HotZone|fire x1, Exit|Road_Bivouac x1, HotZone|dose x1, HotZone|looters x1


[Road2_Lakewood] 0 interaction points; scripted markers: HotZone|fire x1, Exit|Road_Bivouac x1, HotZone|looters x1


[Road_Bivouac] 0 interaction points


[Road3_Detour] 0 interaction points; scripted markers: HotZone|dose x1, Exit|Road4_Checkpoint x2, HotZone|fire x1


[Road4_Checkpoint] 0 interaction points; scripted markers: HotZone|dose x1, Exit|ARRIVE x1


12. SAVE DATA (SaveSlot, verbatim)
==================================

-- SaveSlot: one save-and-quit slot. Quitting to the menu from the station or the city writes it;
-- "Continue" on the title screen loads it and deletes it (no other saves).
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Session, saving & scenes
-- Inputs (inspector properties): none
-- API (functions other scripts call): exists, saveAndQuit, loadAndDelete
-- Events / hooks: none
-- Talks to: OutingDirector, ShelterSim, SiegeDirector
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
local SLOT = "quit_slot"
local STATE_KEYS = { "shelter.day", "shelter.alive", "shelter.total", "shelter.avgDose", "shelter.deaths", "shelter.pf", "journey.leaveDay", "deb.waterDays", "deb.foodDays", "deb.meds" }
local s = {}
local function c(n) return go:GetComponent(n) end

function exists() return Save.Exists(SLOT) end

function saveAndQuit()
  local scene = SceneManager.GetActiveScene().name
  if scene ~= "Scene" and scene ~= "Map1_Station" and scene ~= "Shelter" and scene ~= "Journey" and scene ~= "Outing" and scene ~= "Siege" and string.sub(scene, 1, 4) ~= "Road" then return false end
  local st = c("SessionState")
  -- a dead Aaron cannot be saved: the run is over
  if (tonumber(st.get("health") or 100) or 100) <= 0 then return false end
  local keep = {}
  for _, k in ipairs(STATE_KEYS) do keep[k] = tonumber(st.get(k) or 0) or 0 end
  if scene == "Shelter" then local o = go.Find("Shelter Controller"); local sim = o and o:GetComponent("ShelterSim"); if sim then sim.saveState() end end
  -- outing and siege keep their own progress in the session state before it is written
  if scene == "Outing" then local o = go.Find("Outing Director"); local od = o and o:GetComponent("OutingDirector"); if od then od.saveState() end end
  if scene == "Siege" then local o = go.Find("Siege Director"); local sd = o and o:GetComponent("SiegeDirector"); if sd then sd.saveState() end end
  local inv, clue, pers, sm, bank = c("Inventory"), c("ClueManager"), c("PersuasionManager"), c("ShelterManager"), c("BankManager")
  local clues = {}
  for _, id in ipairs({ "scada", "work_order", "pipeline_map", "cig_note", "bunker_location", "ray_met" }) do if clue.has(id) then table.insert(clues, id) end end
  Save.Write(SLOT, {
    scene = scene, minutes = c("TimeManager").getElapsedMinutes(), money = c("MoneyManager").getBalance(),
    aaron = inv.list("aaron"), trunk = inv.list("trunk"), home = inv.list("home"), car = inv.hasCar(),
    clues = table.concat(clues, ","), convinced = pers.convincedList(), suspicion = pers.getSuspicion(),
    shelter = sm.getChosen(), dug = sm.isDug(), karma = c("KarmaManager").getValue(), carPawned = bank.isCarPawned(),
    sealed = sm.isSealed(), shelterInv = inv.list("shelter"), state = keep, vault = c("BunkerPrep").doneList(), all = st.dump(),
  })
  return true
end

local function fill(inv, cont, list)
  for entry in string.gmatch(list or "", "[^,]+") do
    local id, n = string.match(entry, "([^:]+):(%d+)")
    if id then inv.add(cont, id, tonumber(n)) end
  end
end

function loadAndDelete()
  if not exists() then return "" end
  local d = Save.Read(SLOT, { scene = "Scene", minutes = 0, money = 5000, aaron = "", trunk = "", home = "", car = true, clues = "", convinced = "", suspicion = 0, shelter = "", dug = false, karma = 0, carPawned = false, sealed = false, shelterInv = "", state = {}, vault = "", all = "" })
  Save.Delete(SLOT)
  local tm, money, inv = c("TimeManager"), c("MoneyManager"), c("Inventory")
  tm.skipMinutes(math.max(0, d.minutes - tm.getElapsedMinutes()))
  money.add(d.money - money.getBalance())
  fill(inv, "aaron", d.aaron); fill(inv, "trunk", d.trunk); fill(inv, "home", d.home)
  inv.setCarAvailable(d.car)
  for id in string.gmatch(d.clues, "[^,]+") do c("ClueManager").add(id) end
  for id in string.gmatch(d.convinced, "[^,]+") do c("PersuasionManager").forceConvinced(id) end
  c("PersuasionManager").addSuspicion(d.suspicion)
  if d.dug then c("ShelterManager").forceDug() end
  if d.shelter ~= "" then c("ShelterManager").choose(d.shelter) end
  c("KarmaManager").AddKarma(d.karma, "loaded", false)
  fill(inv, "shelter", d.shelterInv)
  for t in string.gmatch(d.vault, "[^,]+") do c("BunkerPrep").forceDone(t) end
  if d.sealed then c("ShelterManager").forceSealed() end
  local st = c("SessionState")
  st.loadDump(d.all)
  for k, v in pairs(d.state) do st.set(k, v) end
  if d.scene == "Shelter" then st.set("load.shelter", true) end
  if d.scene == "Journey" then st.set("load.journey", true) end
  return d.scene
end


13. SESSION KEYS INDEX (SessionState key -> scripts)
====================================================

ammo.reserve: Combat
armor: Hud, Combat, Equipment, WardrobeUI
cans: PlayerController, Phone
car.battery: CarView
car.oil: CarView
car.parkX: RoadTrip
car.parkZ: RoadTrip
car.van: TalkUI, ShelterSim, RoadTrip
community.services: TalkUI, ShelterSim
crowd.warned: CrowdPersuasion
deb.foodDays: ShelterSim
deb.meds: ShelterSim
deb.waterDays: ShelterSim
diana.health: ShelterSim, AsthmaManager, SewerSim
dur.: Equipment
emp.carState: RoadTrip
equip.: Equipment
fac.: FactionManager
fire.tank: PumpView
group.alive: ShelterSim, RoadTrip
group.fates: ShelterSim, RoadTrip
group.stats: ShelterSim, RoadTrip
health: Hud, Combat, PoliceForce, RoadTrip, SewerSim, HotZones, StatusRing
journey.dose: RoadTrip
journey.leaveDay: ShelterScreen, RoadTrip
journey.saved: RoadTrip
key.fireoffice: LockersView
key.firetruck: PumpView
ki.days: ShelterSim
knows.: DrawerView
lj.given.: LooterJobs
load.shelter: ShelterSim
load.shelter.outing: ShelterSim
load.shelter.siege: ShelterSim, SiegeDirector
look.hideEquip: Equipment
look.v: Equipment
mag.: Combat
manhole.open.: Interactable
mikko.inner: MikkoRoom
mikko.safe: MikkoRoom
open.: DrawerView, PadlockView, LockersView
outfit.: Equipment
outing.deconWater: ShelterSim, OutingDirector
outing.diana: ShelterSim, ShelterScreen, AsthmaManager
outing.dose: ShelterSim, OutingDirector
outing.loot: ShelterSim, OutingDirector
outing.looted.: OutingDirector
outing.resume: OutingDirector
outing.returnScene: OutingDirector, SewerSim
outing.waterLeft: ShelterSim, OutingDirector
picked.: Interactable
police.assaulted: PoliceForce
police.custody: PoliceForce
police.killed: PoliceForce
police.property: PrecinctBooking
police.wanted: PoliceForce
radio.corridor: ShelterSim
radio.window: ShelterSim
rescue.puffs: AsthmaManager
run.seed: FalloutWind
rx.refills: StoreManager, TalkUI
sewer.camp: SewerSim
sewer.charge: SewerSim
sewer.doorOpen: SewerSim
sewer.dose: ShelterSim, OutingDirector, SewerSim
sewer.food: SewerSim
sewer.inMin: Hud, SewerSim
sewer.inf: SewerSim
sewer.lamp: SewerSim
sewer.lastNotes: SewerSim
sewer.members: SewerSim
sewer.mhp.: ShelterSim, SewerSim
sewer.mhp.Aaron: SewerSim
sewer.morale: SewerSim
sewer.skinDays: SewerSim
sewer.took.: SewerSim
sewer.water: SewerSim
sewer.wet: SewerSim
sewers.entered: Interactable
sewers.reachedShelter: ShelterSim, SewerSim
sewers.survivedStrike: StrikeDirector
sewers.used: SewerSim
shelter.alive: ShelterSim
shelter.avgDose: ShelterSim
shelter.day: Hud, ShelterSim
shelter.deaths: ShelterSim
shelter.pf: ShelterSim
shelter.total: ShelterSim
siege.deaths: ShelterSim, SiegeDirector
siege.defenders: ShelterSim, SiegeDirector
siege.fledKilled: ShelterSim, SiegeDirector
siege.raid: ShelterSim, SiegeDirector
siege.result: ShelterSim, SiegeDirector
siege.resume: SiegeDirector
siege.size: ShelterSim, SiegeDirector
siege.sprung: ShelterSim, SiegeDirector
siege.traps: ShelterSim, SiegeDirector
siege.waves: ShelterSim, SiegeDirector
spawn.pending: Interactable, SewerSim
stamina: PlayerController, Hud
strike.dazzled: StrikeDirector
strike.falloutDelay: StrikeDirector
strike.injury: StrikeDirector
strike.seen: StrikeDirector
test.god: Combat
thyroid.: ShelterSim
tool.: Interactable
tool.crowbar: Interactable, Phone, DrawerView, Combat, SewerSim
tool.pickgun: Interactable, Phone, DrawerView, SewerSim
trap.spot.: SiegeDirector
trip.abandoned: RoadTrip, RoadSegment
trip.active: RoadTrip
trip.dose: Hud, RoadTrip
trip.escort: RoadSegment
trip.food: RoadTrip
trip.leaveDay: RoadTrip
trip.members: RoadTrip
trip.route: RoadTrip
trip.searched.: RoadSegment
trip.short: RoadTrip
trip.slot: RoadTrip
trip.vehicle: RoadTrip, RoadSegment
trip.water: RoadTrip
uiClosedAt: InteractionManager, ListPanel, InspectionView
uiOpen: PlayerController, InteractionManager, ListPanel, InspectionView
vault.vehicle: ShelterSim, RoadTrip
wardrobe.owned: Equipment
wea.lead: StrikeDirector
wea.shown: StrikeDirector
wind.seedUsed: FalloutWind

14. DESIGN DECISIONS LOG (owner brief, verbatim)
================================================

[ownerAdditions]
In order: (a) story cast Claire Bennett (wind profiles, radiation meter: no dose readings without her), Hannah (sister, ER nurse, Diana's mother: 14 asthma doses, care kit, KI advice; stays at her post on the 20th), Diana (8, niece, asthmatic, 1 dose/day, child in the group), Devon (pickup: cargo + picks the group up night 20-21), Ray (checkout, tornado bunker, crafting bonus), Mikko (boss, evacuated); (b) Mikko office cork board post-it 210987 + locked PC email and note; (c) first-person inspection view; (d) secret bunker prep tasks; (e) melee/guns, real-time outings, siege, crowd strangers, prescription + hospital. Performance parked; no publish.

[ownerAdditionsStatus]
Done: (a) story cast (Hannah entrusts Diana, Claire meter + wind, Devon pickup, Ray crafting bonus); (b) Mikko office cork board + PC login 210987 with email, note and prep list; (c) inspection view (cork board, vault stations; PC uses the login panel); (d) Valve Vault 9 interior with 6 prep stations, code door, effects after the strike. Next: (e) real-time melee/guns, real-time outings, real-time siege, crowd strangers, prescription + hospital.

[ownerAdditionsStatus2]
Done (turn 2): PC login/pages in close-up; pharmacy chain (drawer: pick gun silent / crowbar loud -> notebook code -> padlock -> stockroom loot); fire station chain (captain locker -> office key -> engine key -> pump 2,000 L into containers -> chlorine 1 tab/80 L + 30 min, or boil in shelter); barter with 2 survivor traders (values x needs x panic, greed); shelter traps (spike pit, nail board, spring pole, can alarm, collapsing barricade; time+dose to set, hurt looters/refugees/neighbors/unwarned members, scouts spot, rain degrades). Not done: traps on the phone map, barter inside the shelter. Next: step (e).

[testMode]
Mechanics test mode is ON by default (GameConfig num testMode = 1; F9 toggles in play): post-processing and sun shadows off, decor/ambient/traffic/crowd roots off, characters shown as coloured capsule stand-ins with name labels (tag Character + StandIn child). Turn testMode to 0 for the visual pass. Crowbar forcing costs no karma (noise only).

[factions]
Iron Ravens MC (biker bar, armed, smoke shop next door): convinced best by "they are hiding it" evidence (x2 points, pleading useless); allies give fuel, a pistol + ammo, protection and scouting; burned + knowing the shelter = raiders later. Post-strike every outing zone has a group (neighbors, Iron Ravens, former medics); trust = 0.4 + karma/100 + 0.06 x community services (refugees taken in, Ray helped, generous trades). High trust = more loot and help; low trust = ambushes, worse trade terms, fake goods. Cigarettes = reference barter currency; smokers lose morale without them; alcohol disinfects.

[combat]
Real-time combat (Combat on the session, Looter AI on enemies): 1 fists, 2 knife/crowbar, 3 pistol/shotgun, LMB attack toward the mouse, V kick, R reload (ammo box = 50 rounds), X bandage (first aid; whiskey only disinfects). Guns are loud noise rings. Crouching behind cover cuts enemy hit chance to 35%. Wounds bleed until bandaged, infect after 12 game hours. Health 0 = game over. A fight near the Iron Ravens bar brings out 3 armed bikers. F10 spawns test looters in test mode.

[outings]
Playable outings: in the shelter press A to go out through the airlock (scene Outing: ruined block with 6 loot spots, burnt cars/debris as cover, navmesh). Dose accrues live from R1*t^-1.2 (more in rain, N95 cuts it 15%), readable only with Claire's meter; dust contamination (poncho cuts it). Loot per spot shrinks with days since strike (empty by day 40) and stays emptied. Looters appear from day 3 (more by day 10 and with low karma) and path on the navmesh. Back at the airlock: 30 min decontamination using 20 L of water, loot goes into shelter stocks, dose added to Aaron. City and outing scenes both have baked navmeshes.

[factionReputation]
FactionManager keeps standing (-100..100) with bikers, looters, neighbors, medics and the survivor community. Standing sets trade prices (x0.8 friends .. x1.6 enemies), refusals (<= -60), ambush chance in their zone and looter attack frequency on the shelter (x0.3..x3). Outings have a random clash (type, place, timing vary each run): helping the victim = victim faction +25, looters -30; helping looters = looters +25, victim faction -30; ignoring = no change. A looter boss can recruit Aaron: looter path = pariah (no trades, no refugees, karma -30 and -1/day) but no more looter attacks. Looter-path endings: karma < 50% arrested (prison); >= 50% escapes charges but group, Diana and his ex cut ties.

[siege]
Real-time looter siege (scene Siege): warning signs a day before (tracks, scout) in the shelter log; on attack choose "Defend (real time)". Prep: assign up to 3 defenders (adults, guards first, armed if guns+ammo) to door/loophole/roof posts; armed traps are laid out (pit 60, nail board 35, spring pole 45 dmg, can alarm warns, barricade slows). Waves from the edges (more after day 15 and in a biker raid); N negotiates before Aaron's first hit (tribute: -25% food, looters +5, future attacks x1.3). Door breaks under attackers -> plundered (-40% water/food, morale -15). Repelled: morale +10, looters -10, no attacks for 7 days; killing fleeing looters -2 karma each. Allied Iron Ravens join the defense (2 gunmen; +0.2 in abstract defense) and scout the final road (trip dose x0.7).

[looterJobs]
Looter path jobs (LooterJobs on outings): the looter boss waits near the airlock (E). Guided raid: a 3-man crew follows Aaron to the farthest stash held by 2 armed survivors; success = food/water/ammo share, looters +15, community -15, karma -8; crew wiped = looters -5. Selling info (Ray's bunker, hospital drugs/Hannah, neighbors' cellar, Kearny fuel cache): instant supplies, looters +10, community -10, karma -5; betraying Ray or Hannah costs another -10 karma and shows in the debrief. Siege attackers now head for the door unless someone is within 12 m; door breach 1.5/s per attacker.

[crowdPersuasion]
CrowdPersuasion (city, before the strike): 8 passersby walk around Aaron. E = warn one: words (+2 suspicion), flyer (+4, bought 400 at Smoke & Lotto), or a piece of evidence (its points raise the chance; classified docs add its suspicion and more hostility). G = shout to everyone within 16 m (+12 suspicion, loud). Reactions: convinced (hurries off, counts as a life warned, karma +1, survivors +1), skeptic, hostile (+20 suspicion, reports). Suspicion 100 = arrest: 24 h in a cell; 2nd arrest = "Behind bars" ending (in custody when the strike hits). Debrief counts strangers warned (goal 5).

[trapPlacement]
Trap screen (J): "Move it" cycles each trap through 6 named spots around the entrance (door front, access path, south lane, west ruins, east wrecks, south edge); the siege lays traps there and the phone map lists them.

[prescription]
Pharmacy: Diana's controller doses (14 per fill) and rescue inhalers need her prescription paper (Hannah hands it over on request, or the ER doctor at the hospital: $150, 3 h, renews 2 refills). One fill per 3 days, refills limited; pharmacy shelves empty from day 6 (Sept 20). Shelter: daily doses by morale (>=90 none, 50-90 one, <50 two); live asthma attacks (5%/day, +15% on a missed dose, +5% low morale) give 15 real seconds: rescue inhaler (1 of 20 puffs per canister) or calming (50%); untreated = -35 health.

[policePatrols]
Two police officers patrol near Aaron in the city before the strike: warning someone within 15 m of an officer adds +15 suspicion (+30 for shouting); at 70+ suspicion an officer within 12 m chases Aaron and arrests him on contact. The regular crowd pedestrians can be warned like the passersby.

[gapList2]
Brief vs build (Dec 2026). Done this pass: run-based epilogue (each member's fate with day and cause, who reached the triage center, Hannah/Diana outcome, Ray, betrayals, vault, strangers warned, bikers, looter path, karma tone) as the first page of every ending; Bilan page second. Still missing or stubbed: deaths on the final road not named in the epilogue. Balance left to the designer: Diana's meds, raid difficulty. | Done since: Devon's pickup (Sept 20 23:00-02:00 offer: loads home, carried and trunk supplies, drops Aaron at the chosen shelter, seals it); bunker prep locked after the strike (unfinished stations listed as out of order in the vault shelter). | Done since: Ortega Auto Repair (old 1994 carburetor van: rent $400, buy $1,800 or hot-wire at night 50%, noise, karma -5) restores a vehicle for moving supplies and the road; FalloutWind: per-day wind after the strike (W/NW plume x1.7, E/SE x0.5) applied to shelter, outing and road doses, forecast 3 days ahead only with Claire (dashboard + departure screen). | Done since: potassium iodide (shelter key I: one tablet per child, protects ~24 h; children's thyroid dose from radioiodine in the first 14 days; on the first day it only works fully within 6 h of the strike; guidance line shown when Hannah advised or the radio has power; debrief thyroid line + "take KI only when public health authorities say so"); road deaths named in the epilogue.

[gapList3]
Brief vs build (Dec 2026, 3rd pass). Done this pass: official emergency radio broadcasts in the shelter (crank radio or power): day 0 alert (shelter in place + KI order for children/pregnant women, which now drives the KI guidance), day 1 heaviest fallout + 4 L water, day 3 stored water/food only, day 7 stop KI, day 10 corridors from day 14 (lower road dose when leaving day 14-30), day 14 corridors open, day 30 triage center; without a radio: "no official instructions". Still missing or stubbed:  | Done since: road deaths per person (trip dose + own dose vs a limit from health, Aaron's wounds, children x0.75); close-ups: FreshWay shelf (click a product = buy 1, price/stock tags), Aaron's car by the apartment (trunk load/unload with load readout; hood oil dipstick + battery tester, fixed with engine oil / new battery from the gas station; unmaintained own car breaks down after 30% of the final road), shelter water valve (V: ration 4/3/2 L) and generator (G: on/off). | Done since: save-and-quit also in Outing (dose, dust, time outside, position) and Siege (fight resumes at the start of the current wave with door, wounds, posts and unsprung traps); the slot now keeps the whole session state; no save once Aaron is dead; phone weather shows Claire's 3-day fallout wind after the strike. | Done since: shelf close-ups at the pharmacy (prescription rules kept), hardware store, gas station and gun shop; police can be fought (PoliceForce): wanted 1 = shots near police (arrest on sight, fades after a day), 2 = officer attacked (officer fights back, backup every 45 s, karma -15, community -15, any arrest = custody ending), 3 = officer killed (karma -30, community -30, cop_killer epilogue line); Aaron below 25 health near police is subdued and arrested instead of killed. | Third end-to-end run (Dec 2026): city (pawn, garage van, Devon pickup) -> shelter (radio, KI, wind, valve) -> outing save/quit/resume/return -> siege save/quit/resume -> road in the van on corridors -> arrival epilogue; police officer-killed path. Fixed: radio broadcasts skipped when days jump, epilogue listing a dead Aaron as alive, HUD money overflow, Aaron's car overlapping a parked car/lamp (and hidden when pawned), missing L (leave) hint. | 60-day stay test (Dec 2026, real time at ~x60): basement for 4 (1000 L, 3 L ration, 20 canned, 8 rice, 6 beans, stove+propane+charcoal) reached day 60 with 3 alive (Diana died of asthma day 10 — designer-owned medicine balance), morale ~94, automatic departure at day 60, road walked at 0.3 mSv/h, arrival epilogue correct. Fixed: nobody cooked unless assigned to "cook" (group starved beside 240 raw food) -> a resting member now cooks at 1.5x fuel with a log hint; days skipped when time jumped several days in one frame -> daily ticks now catch up (max 30 per frame); New Game clears a leftover outing/siege shelter snapshot. Open for the designer: after a robbery there is no quiet period, so raids can come every two days; looters took ~35% of stocks per robbery.

[history]
[{"ts":1796880371554,"author":"agent","fields":["gapList2"],"conversationId":"41b6214c-1ee7-4e3a-b129-59a547cdddf2"},{"ts":1796881220627,"author":"agent","fields":["gapList2"],"conversationId":"41b6214c-1ee7-4e3a-b129-59a547cdddf2"},{"ts":1796882971238,"author":"agent","fields":["gapList2"],"conversationId":"41b6214c-1ee7-4e3a-b129-59a547cdddf2"},{"ts":1796883741228,"author":"agent","fields":["gapList3"],"conversationId":"41b6214c-1ee7-4e3a-b129-59a547cdddf2"},{"ts":1796885766615,"author":"agent","fields":["gapList3"],"conversationId":"41b6214c-1ee7-4e3a-b129-59a547cdddf2"},{"ts":1796886758812,"author":"agent","fields":["gapList3"],"conversationId":"41b6214c-1ee7-4e3a-b129-59a547cdddf2"},{"ts":1796888175890,"author":"agent","fields":["gapList3"],"conversationId":"41b6214c-1ee7-4e3a-b129-59a547cdddf2"},{"ts":1796889517349,"author":"agent","fields":["gapList3"],"conversationId":"41b6214c-1ee7-4e3a-b129-59a547cdddf2"},{"ts":1796903088603,"author":"agent","fields":["gapList3"],"conversationId":"41b6214c-1ee7-4e3a-b129-59a547cdddf2"},{"ts":1796905169426,"author":"agent","fields":["designerDecisions"],"conversationId":"41b6214c-1ee7-4e3a-b129-59a547cdddf2"},{"ts":1796907674375,"author":"agent","fields":["designerDecisions"],"conversationId":"41b6214c-1ee7-4e3a-b129-59a547cdddf2"},{"ts":1796910046980,"author":"agent","fields":["designerDecisions"],"conversationId":"41b6214c-1ee7-4e3a-b129-59a547cdddf2"},{"ts":1796912658084,"author":"agent","fields":["designerDecisions"],"conversationId":"41b6214c-1ee7-4e3a-b129-59a547cdddf2"},{"ts":1796915431322,"author":"agent","fields":["designerDecisions"],"conversationId":"41b6214c-1ee7-4e3a-b129-59a547cdddf2"},{"ts":1796918918654,"author":"agent","fields":["designerDecisions"],"conversationId":"41b6214c-1ee7-4e3a-b129-59a547cdddf2"},{"ts":1796921402511,"author":"agent","fields":["designerDecisions"],"conversationId":"41b6214c-1ee7-4e3a-b129-59a547cdddf2"},{"ts":1796923103532,"author":"agent","fields":["designerDecisions"],"conversationId":"41b6214c-1ee7-4e3a-b129-59a547cdddf2"},{"ts":1796927621983,"author":"agent","fields":["designerDecisions"],"conversationId":"41b6214c-1ee7-4e3a-b129-59a547cdddf2"},{"ts":1796932952285,"author":"agent","fields":["designerDecisions"],"conversationId":"41b6214c-1ee7-4e3a-b129-59a547cdddf2"},{"ts":1796936574789,"author":"agent","fields":["designerDecisions"],"conversationId":"41b6214c-1ee7-4e3a-b129-59a547cdddf2"}]

[designerDecisions]

- Dec 2026 designer answers: (1) Diana starts with Hannah's plush backpack: 14 days of asthma doses + paper prescription with 2 pharmacy refills of 14 days (~42 days if both collected); decline without meds unchanged. (2) Aaron is a former Navy SEAL: bare hands vs up to 3 unarmed men winnable at a real health cost (fists 16, kick 24, takes 60% of melee blows); armed enemies stay deadly. (3) West wind = a few random events per run (2-4, 18-40 h each, outside dose x1.7); warnings: weather kit (hardware store, installed in the shelter) 12-24 h ahead, Claire 3-day outlook, NOAA radio bulletin at onset, else flag/dust/smoke/low clouds now and imprecise; source shown in outing prompts. (4) Final road dose: departure day first (decay + early gridlock/detours), then supplies for the trip (shortage x2.25), wind; KI protects the thyroid only (debrief says so). Day 14+ prepared on foot ~35 mSv, by van much less; day 4 on foot ~480-730 mSv. (5) Text popups use an opaque layout with coloured header (EAS red), large scrolling body, OK bottom-right. (6) Shelter stay capped at day 60.
- Dec 2026: Map 4 redesign — the road to the JBLM triage center is 4 half-day mini-maps loaded in turn with a loading card (day/time, group, dose, supplies): Road1_SouthTacoma (exits: I-5 ramp or Lakewood side streets), Road2_I5 (open sky x1.3, wrecks to search, jammed for vehicles up to day 20) or Road2_Lakewood (cover x0.7, faction zone, more events), Road_Bivouac on foot (sleep spot, fire, guards, sharing; night event), Road3_Detour (collapsed bridge: north footbridge detour or flooded underpass, not drivable), Road4_Checkpoint (decon, ID questions with consequences, weapons handed over, gate, triage tent -> epilogue). Vehicle: a few hours, no bivouac unless forced to leave it. Hostile events: certain up to day 15, then (60-day)/45, none at day 60. Modern car may be killed by the EMP (50%, tunable); van and vault vehicle immune. Dose per map = outside rate x 4.3 x hours x exposure x early hot zones (before day 14) x supplies shortage x2.25 x wind. Old straight road removed. Looters stay away 4 days after a successful robbery (7 after a repelled attack). Phone pages larger (body 24 px). Weather kit on the hardware shelf.
- Dec 2026 HUD/armor/EMP: top-right panel compact (captions 12 px, values 21 px, each cell sized to its text; date = day + month, FR "12 OCT." / EN "OCT 12"). Armor bar (blue, 0-100) under health: a vest takes 75% of a bullet and 30% of a blow (GameConfig armorBulletShare/armorMeleeShare), B puts on a vest (full armor, the worn one is gone); vests in the police locker room and armory (station) and police car trunks (vest + random weapon + ammo; crowbar, noise, suspicion +25 before the strike; also a police wreck on road maps 1 and I-5); armor shown in the bag screen and on the phone home. Minimap round, 20% smaller. Modern car after the pulse: runs 60%, stalls then restarts 25% (+45 min), broken-repairable 10% (engineer or spare battery, +2 h), dead 5%, worse toward the northwest (empNorthwestShift 0.25); van, vault vehicle, old/carbureted and Faraday-caged always run.
- Dec 2026 SEWERS (last-resort refuge): city manholes (Pine View, hardware store, FreshWay, bank, Iron Ravens bar; crowbar or manhole hook, 15 min, loud) and a storm drain outfall (walk in) lead to the Sewers scene; underground at 03:07 = strike survived (PF 40 tunnels, 100 junction chamber, 10 under a manhole). Map: channel + ledges, pallets to carry/stack (2+ = dry bed), north pipe, south pipe with a gas pocket, junction chamber behind a steel door (crowbar loud / pick gun quiet) with crank lamp, tarp, rope, supply crate (water, cans, antibiotics, batteries), 5 ladders up (before the strike: back to that street; after: to an available shelter (only the bag comes in) or an outing that returns to the sewers). Daily: morale -8 (+3 lit junction, -4 dark), wet/cold -6 health unless dry spot or blanket/tarp, 3 L water (dirty water = gastro risk unless chlorine/filter), rats (eat rice/beans unless containers, bites -> wound/leptospirosis; traps cut bites), infections (antibiotics cure, disinfectant/first aid clean wounds), day 10+ and 14+ penalties, 25% rain/day: low sections flood (drowning damage, dose x5). Flashlight drains except in the lit junction. N = sleep until morning. Dashboard on the right; HUD shows SEWERS DAY n. Death there = "Died beneath the city". Debrief: valid last resort / storm drains dangerous in rain / reach a proper shelter asap. New items: manhole hook, rat traps, blanket, tarp, rope (hardware store), antibiotics (pharmacy).
- Dec 2026 AARON CUSTOMIZATION: U opens the character screen (doll preview + list). Wardrobe tab = clothes, cosmetic only, no weight/space (state wardrobe.owned / outfit.<slot>, saved with the save slot): head none/cap/beanie, top t-shirt/hoodie/flannel/canvas jacket (default brown), bottom jeans/cargo/work pants, shoes sneakers/work boots, hair short/buzz/long, beard shaved/stubble/full, hair color brown/black/blond/gray; changed only at home (within 30 m of the apartment) or in the shelter; bought at Tacoma Outfitters (9-21, closes with the strike), 20% chance per outing search spot to find one. Equipment tab = gear from the bag with durability (breaks at 0, repair kit +50% on repairable items): waders (sewers dry, flood damage x0.3, 4%/day), oilskin (dry in sewers, outing rain contamination x0.5), work gloves (70% of rat bites do not infect), gas/dust mask (no gas damage, outing contamination x0.6, not repairable), ballistic helmet (-20% damage, 5% per hit, not repairable), vest = armor bar. Equipment is drawn over the clothes on the test-mode stand-in and the doll; a button hides equipment visuals. Gear sold at the hardware store (waders, oilskin, gloves, mask, repair kit) and gun shop (helmet). SEWERS: convinced people follow Aaron down (followers), share water/food/cold/rats/infections/morale; their health (and Aaron's) carries into the shelter he reaches. 6th ladder: Ortega garage. City rain floods the low sections. Outings from a sewer ladder return there with the bag intact.
- Dec 2026 NPC NAVIGATION: before the strike, city passersby/patrols (test-mode persuasion crowd and the regular crowd) walk a generated sidewalk graph (CityGraph script, 1388 nodes from sidewalks/plazas/lots with clearance and line-of-sight edges, A* routing) and cross only at 16 crosswalks (painted at road ends and every 40 m), waiting while a car is within 12 m; they yield to Aaron, sidestep obstacles, keep apart and get unstuck (sidestep, re-route, jump to nearest node). Chasing police and all post-strike enemies (looters, factions, siege, police fights, road events) use navmesh paths (target sampled onto the navmesh when off it), separation, sidestep, unstuck; idle survivors wander between cover spots, looters cut across open ground. Sewer group follows on a sewer navmesh. City navmesh rebaked from colliders; 59 collider-less solids got colliders (harbor containers/cranes, vault interior walls, retaining walls, pumps, shelves, crates, motorcycles, old van). Test mode keeps colliders of solid decor (trees, port backdrop, sign) and only hides them. Sewer side pipes were half walled off; fixed. SEWER WATER: wading without waders or high rubber boots (new item, hardware store $35) = certain skin infection (+20% leptospirosis), worsening daily (becomes a wound infection after 3 days) until antibiotics; boots/waders + gloves protect while durability lasts; the group wades with Aaron. Minimap no-map text moved under the arrow.
- Dec 2026 STRIKE: time rolled per run (TimeManager.strikeMin, stored in session state, never shown): 1/3 uniform 02:45-02:59, 2/3 uniform 03:00-03:21; HUD shows days, then TONIGHT, then STRUCK. Kitsap ~30 km NW, ~500 kt airburst (GameConfig). Sequence: flash (white sky; flash blindness 10-60 s by how directly Aaron faced the NW sky, only with line of sight: outdoors or beside a NW window; shadowed behind buildings/walls/vehicles, inside away from windows or underground = unaffected; dazzled = white screen fading, slowed), red SHOCKWAVE countdown ~88 s (30 km / 340 m/s), rumble after ~5 s, shockwave: within 3.5 m of a window = glass cuts (20-35 + bleeding), outdoors in the open = thrown (20-35 + bleeding, knocked down), crouched in the shadow of something solid = 5, inner room/shelter/underground = safe; the clock runs in real time from the flash; then fallout reaches the streets in 240 s (falloutDelaySec, shortened for play): shelter or sewers, else the fallout ending. A closed manhole cannot be opened during the countdown (15 min); an already-opened one can. Debrief: do not look, drop and cover away from windows, ~1.5 min at 30 km to reach an inner room/shelter, then stay in. NPC: sidewalk networks joined by 6 crosswalks; placed pedestrians and Mikko's prologue walk use the graph/navmesh; hot zones (dose/fire/looter turf) in outing, siege and road maps: survivors route around all, looters only around fire; Aaron burns in fire, triple dose in hot spots.
- Dec 2026 ALERTS (real US formats, public-domain wording, no real alert sounds): radio/TV = EAS decoder look (full-width black panel, dark-red header EMERGENCY ALERT SYSTEM / SYSTÈME D'ALERTE D'URGENCE, event line e.g. SHELTER IN PLACE WARNING (SPW) · KIRO 710 AM · date, machine sentence THE CIVIL AUTHORITIES HAVE ISSUED A ... FOR THE FOLLOWING COUNTIES: PIERCE, WA; KITSAP, WA; KING, WA; THURSTON, WA. BEGINNING AT .. AND ENDING AT .. (+6 h). MESSAGE FROM WA EMERGENCY MANAGEMENT., then the IPAWS-style spoken message in bold caps, plus a right-to-left crawl of the machine sentence). Codes used: day 0 SPW, day 10 CEM, day 14 EVI (CDW available; RMT/RWT never). Phone = generic WEA banner (Emergency Alert / Alerte d'urgence, now, caps body max 360 chars): BALLISTIC MISSILE THREAT INBOUND TO WESTERN WASHINGTON. SEEK IMMEDIATE SHELTER. THIS IS NOT A DRILL., 7-14 game minutes before the strike (rolled), after which 1 game minute lasts ~6 s. No alert tone at all for now (any future sound must be original, never the 853+960 Hz EAS tone, SAME bursts or WEA tone).
- Dec 2026 CITY STREETS widened to US proportions: Main St and S 38th St arterials 22.5 m (parking 2.5 + 2 lanes 3.5 each way + 3.5 centre turn lane; double yellow lines at ±1.75), Dock St (with Dock St West/Far West), Cross St, West St, S Yakima Ave, Mall Drive and the exit road 12 m (parking 2.5 + lane 3.5 each way). Everything beyond each street moved out (buildings/blocks as units, slabs and sidewalks stretched, parked cars kept in the parking lanes), traffic lanes (inner lane each way on arterials), parking slots, bus stops, crowd posts/queues, home point, bar spot, minimap data, sewer ladder exits and the sidewalk graph/crosswalks (20 + 5 links) updated; navmesh rebaked. Hill residential streets (S 41st/43rd, S Alder) not widened. Minimap: distinct flat colours (asphalt roads with a lighter centre line, beige sidewalks, muted buildings with dark outlines and enterable ones highlighted, green-grey parks, blue water, dark wreck marks after the strike). Status ring on the minimap border: grey safe/indoors, green clear, orange spotted/danger, red combat/emergency, smooth blend, red pulse. Enemy dots: hostiles red only after line of sight within 40 m or noise within 15 m, fade ~4 s after contact, pulse when they have spotted Aaron; allies blue, group green, neutral small grey. Compact interaction pill at lower centre. Fallout delay = 30 km / the night's wind speed, 30-90 game minutes at normal clock speed (+10 min grace), cued by radio line and falling dust.
- Dec 2026 HILL STREETS widened too: S Alder (slope + top) 12 m, S 41st and S 43rd 12 m; hill east/north edges kept, everything west/south pushed out; town west/south limits moved to x -173 / z -194. Mall West Walk sidewalk joins the southern promenade. MIKKO'S BUNKER (Valve Vault 9), blockout: EXTERIOR on the hill's east face (x -116, z -151): flat concrete facade, central vehicle blast door (two leaves swing open when Aaron comes near knowing the location), personnel door on the left (old vault door moved there), lamp + camera, apron with leaves, stepped earth trench banks, grassy half-cylinder mound with bushes/trees, radio mast and hidden escape hatch on top. INTERIOR (city interior zone moved to z 700, off the ground plane): level 0 arch hall = L-shaped garage/workshop (car bay with Mikko's vehicle, workbench, tools, fuel drums, diesel generator alcove, solar battery bank, blueprint board = bunker map in close-up, title block gives switchboard code 1-3-4), decon airlock behind the personnel door; stairs down to level -1: central corridor with 2 dorms, kitchen/mess, infirmary, armory, hydroponics, cistern, storage, sanitary, radio (antenna cable to the mast), air filtration; Mikko's sealed inner room at the far end (switchboard close-up: breakers 1,3,4; safe once: $800, 2 antibiotics, 14 KI, clue mikko_safe); escape shaft ladder to the mound hatch at the other end. Prep stations sit in their rooms. SHELTER STAY in the vault shows the same bunker (BunkerRooms): members stand in the room of their task, room labels show live system states, generic room hidden.
- Dec 2026 ENTRANCE MARKERS: every building's entry circle replaced by a flat translucent glowing half-disc (material M_EntryHalfDisc) glued to the entrance door threshold, flat side on the wall, door-wide; entry triggers moved onto it. REALISM RULE: every enterable building gets an interior faithful to its real-world type (blockout ok, keep gameplay objects, move them into the right room). POLICE STATION rebuilt as Tacoma Police South Precinct, 2 floors, footprint x 6.5-29.5 / z 13.75-41.75 plus fenced back lot to z 48 (town north limit moved to z 55, 8 pine trees moved north). GF public: vestibule, lobby with chairs, front desk behind bulletproof glass with tray, men/women restrooms, records window; buzzer-locked secure door; secure side: squad room (bullpen + briefing whiteboard), sergeant, dispatch/911 (consoles, wall map), report writing, evidence intake with pass-through lockers + evidence room behind a key-only cage gate, locked armory (gun rack, ammo cabinet, vests), men's/women's locker rooms with showers (vest lockers), break room, janitor; rear: sally port with patrol car, booking (counter, prints, photo, property bags, breathalyzer), detention desk with monitors, 5 holding cells + group cell, attorney booth. Upstairs (2-flight stairs + elevator): captain, detectives with case boards, 2 interview rooms with one-way-mirror observation, conference, server/IT closet, roof access onto the rear roof. Systems: arrest = sally port -> booking (belongings into a property bag) -> holding cell overnight -> released in the lobby with the bag returned (PrecinctBooking); patrol cars in the lot + sally port have searchable trunks; armory + both locker rooms give vests; secure/armory doors locked, pick gun or crowbar; evidence puzzle = logbook hint -> key in the sergeant's desk -> cage (cannot be forced) -> seized cash $1200, pistol, ammo, pills, gas mask.

15. KNOWN SIMPLIFICATIONS
=========================

- Gas cut (section 46): the rush empties shelves on a straight line per store, not by simulated customers; no purchase
  limit per customer; queue arguments only cost time. Shelter: electric cooking needs no hot plate item.
- Indoor fire and vests (section 47): carbon monoxide is a day counter, not a gas concentration; one opened vent covers
  the whole day; all vests of one owner share one condition value; a vest given to a companion cannot be taken back.
- Hospital backup generator (section 45): sized for play (5 L/h, 400 L tank; a real hospital set burns far more and
  holds thousands of litres); siphoning needs no hose or empty can and takes no time; the medicine fridge holds no
  loot yet (only its cold / warm / spoiled state is tracked) and its warm hours never reset.
- Visuals are blockout primitives; no real alert sounds (US law forbids imitating EAS/WEA tones); test mode (F9,
  GameConfig testMode) strips resource gating for mechanics testing.
- Radiation: dose rates are tables by day and protection factors per shelter (sewer tunnels PF 40, junction 100,
  under manholes 10); fallout arrival uses one wind speed per night; KI protects the thyroid only.
- Strike: no burns at 30 km; only flash blindness, glass and knockdown; group members' city exposure is not
  simulated individually during the strike; the outcome is set at the flash.
- City people: pooled agents on a 2.5 m sidewalk graph (CityGraph) with crosswalk rules before the strike; some
  maps use navmesh; no full crowd simulation off-screen.
- Vehicles: city cars cannot be driven; the vault vehicle and Devon's pickup are abstracted; the road trip is a
  chain of half-day maps.
- Arrest skips 24 game hours; the property bag is stored as a text list in SessionState.
- Police precinct: no separate abandoned look after the strike; forcing its doors before the strike has no
  extra suspicion cost.
- Shelter view: members are placed by task, they do not walk; Mikko's bunker interior exists twice (city interior
  zone for visits, copy in the Shelter scene).
- Minimap data and many city coordinates are hard-coded and must be regenerated after layout changes
  (MapSystem DATA, CityGraph RAW, CrowdManager posts, TrafficManager lanes, HOME points).
- Single save slot, deleted when loaded; see section 12 for what is saved.

16. CONFIG DEBT (numeric literals still inside scripts)
================================================
Migrated 2026-12-10: ShelterSim RATES/TRAPS/SPOTS/UNIT tables -> GameConfig tune("shelter"); SewerSim daily rules (38 values) ->
tune("sewer"); Combat helmet/enemy fire/cover/SEAL/shotgun/falloff (8 values) -> NUM; StrikeDirector already read all its
22 strike/fallout keys from GameConfig. Counts include layout/geometry numbers. Total now 3944:
MapSystem 750, CrowdManager 576, ShelterSim 188, SewerSim 130, TrafficManager 113, WeatherManager 106, StealthGuard 82, Combat 81, StrikeDirector 79, CrowdPersuasion 74, RoadSegment 69, ShelterScreen 68, OutingDirector 67, Hud 63, RoadTrip 59, Phone 58, ListPanel 58, Looter 57, AmbientLife 53, Pedestrian 51, DayNightCycle 48, FalloutWind 48, NewsManager 47, TalkUI 46, PlayerController 45, SiegeDirector 42, BarterUI 41, StatusRing 34, WardrobeUI 33, TimeManager 32, PrologueDirector 32, KarmaFx 31, TensionManager 30, Interactable 29, PcDesktopUI 28, LooterJobs 27, PoliceForce 27, PersuasionManager 26, BunkerRooms 24, FactionManager 23, AaronLook 23, TensionDirector 21, TakedownUI 21, ShopUI 20, AsthmaManager 18, WeatherFx 16, ShelterManager 16, PumpView 15, CityGraph 15, AmbientAudio 14, IsoCamera 14, PauseMenu 14, PhoneManager 14, BunkerSite 14, StealthManager 12, MikkoRoom 12, PrecinctBooking 12, FollowCamera 11, CutawayBuilding 11, Debrief 11, InspectionView 11, InteractionManager 10, StoreManager 10, ShelterUI 10, SceneLoader 9, HotZones 9, PadlockView 8, Thrown 7, DrawerView 7, DevonPickup 7, ShelfView 7, Equipment 7, PcTerminal 6, TouchControls 5, CutawayController 5, SettingsManager 4, Inventory 4, SaveSlot 4, LockersView 4, LightCuller 3, NewsTV 3, CorkBoardView 3, KeyDoorView 3, FloorCutaway 3, CarView 3, KarmaManager 2, BankManager 2, VaultTaskView 2, PcScreenView 2, MoneyManager 1, SessionBootstrap 1, SurfaceNoise 1, EndingUI 1, BunkerPrep 1, ClueManager 0, LocalizedText 0, MainMenu 0, SessionState 0, InspectSpot 0, TestMode 0, ShelterPanels 0

17. PERFORMANCE & SCENE BUILD (measured with PERF_HARNESS; same Aaron spots = same camera)
================================================
City scene objects: 6,131 -> 4,452. Active mesh renderers 3,326 -> 1,956. Editor build of the city: 41.4 s (tab went to
the background during it, so throttled) -> 27.6 s (tab visible). Map 1 station: 1,577 objects, 12.4 s (background) -> 7.3 s
(visible; that scene was not changed).
What was done: 1,436 static blockout boxes (walls, floors, curbs, sidewalks, stripes, props with no script, tag, reference
or looked-up name) merged into 66 combined meshes "Merged Static..." per building / floor group / material, with
concave mesh colliders where the originals collided; split at 1.2 m so the cutaway still hides upper parts. Deleted
hidden leftovers: the disabled Pedestrians group (291 objects, replaced earlier by CrowdManager) and 18 old entry circles.
Not merged (kept on purpose): anything with scripts or interactions, doors/hinges, hotspots (hs_*), labels, lights,
Window-tagged glass (strike), tension props, NPC rigs, traffic lights, ambient animals, UI.
Left for next steps: 204 smaller merge groups (844 boxes, list in the MERGE_PLAN note), interiors on demand / own scenes,
NPC rig cost, Lua update cost (about 16 ms per frame on the street).


18. INDOOR OCCLUSION, SEE-THROUGH BUBBLE, NPC WALL CLEARANCE (2026-12-11)
================================================
Indoor streaming (CutawayController + CutawayBuilding.contains): when Aaron is inside any enterable building (39 boxes; the
bunker interior zone now has its own CutawayBuilding), every other Town child (other buildings and their interiors), Props,
Harbor, Ground, Town Limits, Rain FX, Puddles, Crowd, Traffic, Ambient Life, the vault interior and every Story object
outside the building box are deactivated; CrowdPersuasion.setHidden(true) switches walkers/police (and their labels) off and
moves them 4x/s; camera clears to black. 0.25 s fade through SceneLoader.setFade. Everything returns on exit (skybox back).
Measured: 4,018 active objects outside -> 372 inside the precinct. Sewers and Map 1 station clear to black.
Cutaway: roof, front walls and upper floors hidden inside (CutawayBuilding, unchanged). Walls in front of Aaron: shader graph
SeeThroughLit (lit, alpha clip + dither): fragments within BubbleRadius (3.5 m, soft 1.2 m) of the camera->Aaron line, closer to
the camera than Aaron (t < 0.96) and above his knees (y > chest - 0.6) are discarded with a dithered edge. 45 "ST <name>"
materials on 430 wall/facade/tree renderers. SeeThroughBubble (on Camera) writes _P_BubblePos 30x/s and resets the materials
on destroy. The old whole-building "occluded" hide is off.
NPC wall clearance: CityGraph regenerated with 1.0 m wall clearance per node and body-width (+/-0.35 m) clear links (1,461 nodes,
26 crossings, one component). CrowdPersuasion and CrowdManager refuse any step whose body capsule (0.6-1.5 m, r 0.32) overlaps a
building collider (slide on x or z, else stay) and send anyone found inside back to the nearest node. NpcWallAudit (Game
Managers, off by default, setOn(true)) samples every walker 4x/s and logs overlaps. 5 districts x 60 s: before 42 overlap samples
/ 8 NPC-wall pairs of 11,010 samples; after 0 of 10,980. Kept check "npcs keep off facades".
Performance throttles: MapSystem (enemy scan 0.15 s, minimap 0.1 s), StatusRing (writes only while blending), DayNightCycle
(0.25 s), NewsTV/AmbientAudio/TensionDirector (0.2 s), WeatherFx (0.1 s), InteractionManager (point search 0.1 s, keys every
frame), CrowdPersuasion (cached lookups, labels 0.1 s, far walkers 0.1 s), FalloutWind (cached strike minute), traffic car
prefab got a kinematic Rigidbody. Precinct got 6 ceiling lights.
After occlusion (short visible runs): street 26-28 fps, supermarket spot 28 fps (the supermarket is a closed shop box, not
enterable), police lobby 49.5 fps, Map 1 control room 51.5 fps. Street floor with all scripts off: 17 ms main thread but frame
time stays ~36 ms (not script- or light-bound).

19. NPC AI AND BARKS (2026-12-11)
================================================
Looter (looters, bikers, survivors) - hostile-to-Aaron state machine (brainUpdate):
  idle (patrol: wander to cover points, pauses; posted: stays at post, turns +-70 deg every 3-8 s; gestures/patrol barks
  every 20-45 s) -> suspicious (stops, turns to stimulus; meter += (0.25 + 1.6*(1-d/range)) per s while seen; noise sets
  meter >= 0.5; decays 0.1/s unseen) -> meter 1: combat ; unseen > 1.5 s with meter > 0.2: investigate ; meter 0: returning.
  Vision: range = sight (18) x attention x 0.6 crouched x 0.75 at night (20:30-06:00); cone = attention cone (120 deg;
  chatting 60, alone 150); eye-to-chest raycast. Hearing: StealthManager noises within radius x attention.
  investigate: walk to last noise/sighting (0.55 speed), check 3 nav spots within 5 m, give up after 14 s -> returning home.
  combat: calls same-faction allies within 22 m (alertTo); pistol: 6-round magazine, 2.4 s reload behind cover (bark),
  cover points = nav points within 6 m hidden from Aaron, flanks 5 m at < 16 m, shoots only with line of sight (1.3 s);
  melee: closes in, 1.4 s strikes; Aaron reloading in view -> "He's reloading!". Unseen > 6 s -> search (allies join,
  4 spots within 10 m, 22 s, barks). HP < 30%: if Aaron holds a gun, in view, < 9 m: 60% surrender, else flee.
  surrender: weapon dropped (kind none), label "hands up"; within 1.9 m: E ties up (needs plastic_tape or rope; state tied,
  harmless), F lets go (flees, no longer hostile). Siege attackers, raid crew and neutral NPC fights keep the older logic.
GuardPost: N posted guards (Combat.spawnFaction, posted = true). Loop: conversation (BarkLines exchanges, 3.6 s per
  line, attention 0.6/60 deg; a clue flag + toast when Aaron hears the whole talk within 14 m unseen), relief break (one
  walks ~9 m away 22-30 s; the other x1.25/150 deg), gestures (smoke, drink, check weapon). Posts: Iron Ravens door
  (2 bikers, neutral, hostile after the strike; clues overheard_convoy, overheard_stash), supermarket looters (2, after
  the strike, hostile; clue overheard_bunker).
Police (CrowdPersuasion): patrol (radio chatter), chase (suspicion >= 70 within 12 m or wanted, "Stop! Police!"),
  arrest bark, gunfire within 45 m -> walk to the shot (20 s) then give up.
Civilians (CrowdPersuasion walkers): routines from GameConfig tune("crowd"): 07-19 shops 45% / work 30%; 19-23 home
  50% / shops 20%; night home 60%; last day (strike minutes left <= 1627) or panic >= 70: shops 70%, queue 15-40 s at
  the door; panic > 60 walks x1.3. Gunfire within 30 m: run away 6 s at 3.6 m/s. Gossip (convoys, gas cut), panic and
  queue barks when two walk side by side. CrowdManager agents (non-test mode) only got the wall guard, not routines.
Night guard (StealthGuard): its lines now show as bubbles; talks to himself on quiet rounds.
Group: SewerSim followers and shelter members (GroupBarks, Shelter Controller) comment on hunger, cold, fear or calm.
Barks: BarkLines (EN/FR text, 7 factions, exchanges, UI strings) + Barks on the Game Session prefab: bubbles (WorldText
  with dark highlight) within 25 m of Aaron, max 3 at once, 5 s per-speaker cooldown, 0.6 s global gap, urgent lines may
  replace the oldest. Test helpers: StealthManager.emitNoiseAt(x,y,z,r,loud), Combat.shotHeardAt(x,y,z),
  Looter.debugSense(). Kept check "guard posts and gunfire".

20. ENTERABLE SHOPS - BUILDING REALISM AUDIT PART 1 (2026-12-11)
================================================
Every shop is an interior zone far from the city (z 900, x 400-1200, objects "Interior - <shop>"): its street door point
became kind "teleport" (target "Entrance" inside; closed outside opening hours until the strike, then open), an "Exit"
point inside teleports to "Street Spot - <shop>" 1.6-1.8 m outside the door. The buy menu moved to a "Checkout" point at
the counter (same storeId and hours). Interiors are CutawayBuildings (outside blacked out, walkers hidden) and use the
see-through (ST) materials (bubble). Blockout = cubes with box colliders under "Blockout", room labels (LocalizedText keys
room.*), ceiling lights. Shelf close-ups (ShelfView) moved into the aisles: pharmacy, hardware, gun shop, gas kiosk; copies
for the supermarket and QuickStop. Map POIs now also come from teleport doors with actionKey act.enter (z < 600).
Supermarket (40x40): vestibule + cart corral, 5 checkout lanes, self-checkout, customer service, aisles (dry goods, canned,
  drinks, household, pharmacy aisle), produce, dairy/frozen wall coolers, deli, meat/seafood counter with service windows,
  bakery, restrooms, swinging doors to the back: service corridor, break room, manager's office (desk drawer = walk-in key
  sm_walkin_key, CCTV, safe), cash office, walk-in cooler and walk-in freezer (doors locked: spareKey sm_walkin_key, or pick
  gun silent / crowbar loud), butcher prep, bakery prep, backstock racks, dock corridor, receiving dock with roll-up door,
  trash compactor, loading ramp outside.
QuickStop 24 / Summit Fuel kiosk (14x12): counter + cigarette wall + lottery, coffee/hot-food island, snack gondola, drink
  cooler wall fed by the walk-in behind, stockroom, office with safe, staff restroom, back door (to the street).
  Summit forecourt: emergency pump shutoff (inspect), air/water post, three tank fill caps, propane cage (no service bay).
Pharmacy (24x24): OTC / first aid / baby aisles, cosmetics wall, photo counter, front registers, drop-off and pick-up windows,
  drive-thru window, raised pharmacy (dispensing bench, Rx stock, controlled-substance safe), counseling booth, office,
  stockroom, restroom, pharmacist's office.
Hardware (30x30 + garden center): fenced outdoor garden center with gate, key cutting, checkout, aisles (tools, plumbing,
  electrical, fasteners), paint mixing counter, lumber racks + cutting station, stockroom, loading dock + ramp.
Gun shop (20x22): display counters (L), rifle racks, ammo wall, safety signs, background-check counter, stock vault (locked
  door gun_vault: pick/force), gunsmith workshop, office with safe, short baffled indoor range.
Pawn shop (14x14): barred counter, jewelry cases, electronics/tools shelves, caged storage (locked door pawn_cage), office safe.
Locksmith (10x10): key wall, key-cutting machines on the counter, safe display, workshop bench, desk drawer = pick gun
  (pickup sets tool.pickgun). Its old city interior is no longer used (door point is now the teleport; old card hidden).
Clothing - Tacoma Outfitters (16x14): racks, wall shelves, cash wrap (wardrobe point), 3 fitting rooms, stockroom; new
  street "Shop Door" at the front.
Simplifications: interiors are reached by door teleport (not seamless with the city box); old alley back rooms (pharmacy,
  gun, pawn, hardware) still exist separately; no NPC staff inside yet; one shelf close-up per shop (none for pawn,
  locksmith, clothing).

21. BUILDING REALISM AUDIT PART 2 (2026-12-11)
================================================
Same pattern as section 20 (interior zones at z 900, street door teleport, Exit points, CutawayBuilding blackout, ST bubble,
labelled rooms, cube blockout with box colliders). Multi-floor interiors use "Blockout" (lowest floor) and "Level1/Level2"
groups hidden above Aaron (levelHeight 4.5); stairs are walkable ramps, elevators are teleport points per floor.
Hospital (root y -4.5): basement = morgue, central supply, laundry, emergency generator, loading dock (exit), service
  corridor; ground = covered ambulance bay with ambulance, ER (walk-in entrance, waiting room, triage, nurse station, 4
  curtained treatment bays, trauma/resus, decon shower by the ambulance doors), main lobby + information desk (old hospital
  card), elevators and stairs, X-ray, lab, hospital pharmacy (counter window), pharmacist's office (keycard hosp_keycard),
  MEDICATION STOREROOM (door locked: keycard, pick gun or crowbar): antibiotics x3, painkillers x3, inhaler x3, ki_pills x2,
  first_aid x3, iv_fluids x4, fridge (insulin/vaccines, inspect), controlled-drug cage (locked, pick/force): painkillers x4;
  operating suite (2 ORs + scrub room); upper = ward (12 patient rooms with beds), nurse station, supply room, med room
  (painkillers x1). Main loot = medication storeroom.
Fire Station 8: apparatus bay (3 engines, 3 roll-up doors), turnout gear racks, hose tower, watch room/office (old card),
  kitchen + dayroom, SCBA fill room, workshop, decon/laundry, lockers by the stairs (captain's locker = captain_office_key);
  upstairs bunk room with fire pole hole, landing, captain's office (locked: captain_office_key or pick/force) with
  fire_truck_key. Engines are not drivable yet.
Bank: ATM vestibule (own street door "ATM Door", open 24/7; glass lobby door open 9-17 except Sunday), lobby, teller line
  behind glass (teller window = old bank counter), personal banker offices, manager's office, cash room with safe, vault
  (round door, keyItem bank_vault_key which nothing gives yet: cannot be picked or forced), safe-deposit boxes, break
  room, back staff door (exit).
Iron Ravens bar: long counter with taps, back bar, booths (bar patrons moved here), pool tables, jukebox, TV, stage,
  restrooms, kitchen, keg cooler, storeroom, back office + stairs to the upstairs club meeting room, back alley with six
  bikes (exit). Smoke shop: counter, display cases, humidor, stockroom. Their store counters keep the old store ids.
MapSystem builds the map over two frames (time budget with the larger scene).

22. BUILDING REALISM AUDIT PART 3 (2026-12-11)
================================================
Aaron stays in Pine View Apartments (owner decision). Pine View (walk-in building) gained lobby mailboxes (inspect), neighbour
flat doors on floors 1-2 (inspect, locked), and a basement interior zone ("Interior - Pine View Basement", x 1200 z 1000:
laundry, storage cages, boiler room) reached by the lobby "Basement Door"; its existing switchback stairs and elevator stay.
Hannah's house (House 2, "Interior - Hannah's House", x 400 z 1000, root y -3, levelHeight 3): porch, living room, dining,
kitchen with pantry and back door, 2 bedrooms + small third, bathroom, hallway linen closet, attached garage with workbench
and car, basement via stairs from the kitchen (furnace, water heater, laundry, storage shelves, 3 window wells to seal), fenced
yard with shed. The "Shelter basement" point (house basement shelter) now sits in that basement. Front door always open.
Other hill houses (x 500-1100 z 1000), front doors closed until the strike: plan A one storey + basement (Houses 4, 7),
plan B two storeys + crawl space hatch (Houses 1, 5, 8), plan C ranch + crawl space + carport (Houses 3, 6).
Map 1 (Map1_Station): "Station Expansion" adds guard house + vehicle gate barrier, compressor building around C-1..C-3
(walk-in, crane, catwalk, control panels, hearing-protection signs), pipeline yard (inlet/outlet headers with valves, pig
launcher and receiver, filter separators), cooling fan bank, emergency generator building, warehouse/maintenance workshop
with forklift, fuel and lube storage cage, staff parking; floor labels in the admin building (entrance hall, locker rooms,
break room; open offices A/B + restrooms with a partition; control room, Mikko's office, manager offices). A CutawayController
on the station camera hides roofs/front walls of the new walk-in buildings.
MapSystem: blocks (120/frame), fog tiles (80/frame), place markers (after blocks) and the first build (1.5 s after load) are
spread over frames; Phone, Combat, StatusRing and CrowdPersuasion tolerate a stopped component.
Interior merge NOT done: mesh saving failed ("mesh edit couldn't be saved"), merged meshes reverted to cubes on reload, so the
draft was restored to before the merge. Interiors remain cube blockouts (city 6,604 objects).

23. MIKKO'S VAULT CHAIN -> PERFECT ENDING (2026-12-11)
================================================
Replaces the breakers 1-3-4 placeholder. All optional; quest entries hidden until found (SessionState quest.<id> =
found/done, J opens the journal card: QuestLog script in City and Outing). Tuning: GameConfig.tune("mikko").
Q1 POWER (VaultPower, object "Vault Power" in Valve Vault 9 Interior): fuses fuse_30a + fuse_15a + decoy fuse_60a in the
  storage room, fuse_20a + 2 road_flare in the garage. Sources: diesel generator close-up (vault_gen, hs_gen) and solar
  charge controller (vault_solar, hs_solar), toggles vault.gen / vault.solar. Switchboard close-up (vault_switch): wiring
  diagram taped inside the open door (click = readable card), main disconnect (knife switch, starts closed), voltage tester,
  brass L1/L2, silver N bar, green G bar, 4 loose wires dragged with the mouse (snap within 9 cm), fuse holders F1-F3
  (click cycles 30/20/15/60/empty among owned fuses). With a source running, touching wires/fuses before opening the main
  switch AND testing = shock (shockDamage 20). Closing the main switch: no source -> nothing; wrong wire -> sparks + colour
  hint; empty holder -> hint; too small fuse blows (lost); too big overheats + hint; all right -> mikko.power=1, lights,
  inner steel door opens (MikkoRoom.setPowered). Fuses are consumed into the panel.
Q2 SAFE (MikkoRoom): code safeCode 2947 = valves circled in Mikko's valve logbook (2,4,7,9) in the Kitsap-branch order of
  the wall pipeline map (V-2, V-9, V-4, V-7); typed with number keys + Enter in the safe close-up. Contents: $800,
  2 antibiotics, 1 box ki_pills (14 tablets), mikko_notebook, sat_phone (dead), sealed note card (clue mikko_note).
Q3 SIGNAL: charging dock in the inner room (vault_charger) charges the phone if powered and a source runs
  (satphone.charged). Outing scene ("Mikko Chain": antenna mast near the airlock, landing zone pad, flare, helicopter,
  MikkoCall script with its own E prompts since outings have no InteractionManager): only when the chosen shelter is
  valve_vault. Calling = dialogue in the ListPanel (Mikko alive at a continuity site east of the mountains, NC-7 was real,
  gag order, five-seat helicopter rotation). Group check reads Save "outing_shelter": exactly crew (Aaron, Diana, Hannah,
  Claire Bennett, Devon), all alive -> heli.promised; otherwise "I can only take five" (heli.refused), no abandon option.
Q4 EVACUATION: from heliDay 15, E on the landing zone with a road_flare: hold within lzRadius 14 m for defendSeconds 180
  (timer pauses when away), waveSize 2 looters every waveEvery 45 s; helicopter descends 10 s, EndingUI.show("perfect"):
  unique epilogue (epi.perfect1/2) + debrief rating line (deb.perfect, best possible). ending.kind=perfect.
Hannah (owner decision): she leaves her ER post and joins the shelter with Diana if persuaded to leaveNeed 8 points
  (need 4 convinces her for Diana only); TalkUI keeps offering evidence while she can be pushed (replies talk.r.stay /
  talk.r.leaves); ShelterSim adds "Hannah" when PersuasionManager.joinsShelter("hannah").
Test helper (test only): MikkoCall.debugSetup(extra) writes the group save (five + extra), charges the phone, gives flares.

24. OPEN ITEMS FROM PARTS 2-3 (2026-12-11)
================================================
Map 1 admin building: ground = entrance hall + reception desk, men's / women's locker rooms (partition), break room
  (logistics room kept); 1st floor = two open-plan offices + restrooms (unchanged); 2nd floor = corridor with manager
  offices (Mikko's, operations manager) and the CONTROL ROOM moved to the east end of the corridor (swapped with the
  north-east office, all clues/close-ups/PC kept; door at the corridor's end). Aaron's Map 1 start moved with it
  (+12 x). Existing outside stair flights between floors kept.
Blackout + bubble: Station Building gets a CutawayBuilding (blackout only; FloorCutaway still handles floors), all
  station walk-in buildings stream the outside out (CutawayController OUTDOOR_ROOTS now include the station roots),
  compressors and gauges belong to the compressor hall; station and sewer renderers use the see-through (ST) materials
  where a variant exists; SeeThroughBubble on the station and sewer cameras (sewer camera background black). The bubble
  switches off during close-ups (InspectionView open).
Hannah's window wells (WindowWells): close-up per well, plywood_sheet + 2 sandbag, or plywood + shovel (dirt); each
  sealed well adds GameConfig num wellSealPF (10) to ShelterManager.pf("basement") (40 -> 70). Plywood x3 + shovel in
  Hannah's garage; hardware store sells plywood_sheet and sandbag.
Hill houses: front doors (flagId "breakin") locked until the strike; pick gun (E, silent) or crowbar (F, loud:
  breakinPoliceChance 0.5 -> suspicion +45 and police moved to the house), burglary karma -3; open to all after the
  strike; not map pins. Loot pickups (flagId "bag" = goes to Aaron's bag) in kitchens, bathroom cabinets, garages and
  basements; Hannah's pantry and basement shelves too.
Plan variations: Houses 5, 6, 7 mirrored (labels un-mirrored), so House 6's carport is on the other side; interior wall
  colours differ for houses 5-8.
Hannah hint: after convincing her, TalkUI shows that solid proof might make her leave her post.
Performance: Looter far from Aaron (> 45 m, not fighting) updates at 4 Hz; street (night, same spot) 8.4 -> 12.5 FPS
  (still well below the 26-28 FPS measured before the NPC-AI and interior turns).
Interior merge retried once: a 4-mesh pilot survived a reload, but at full scale 124 of 171 merged meshes reverted to
  cubes on reload; the draft was restored to before the merge. Interiors stay cube blockouts (city 6,680 objects).

25. PERF PASS - AI LEVEL OF DETAIL (2026-12-11)
================================================
Looter: > 40 m from Aaron or off camera = thinks once a second; > 80 m = frozen (no paths, no barks, CharacterAnimator
  off), resumes when Aaron comes closer; never throttled in combat. Street walkers (CrowdPersuasion): > 40 m or off camera
  = 1 Hz, > 22 m = 10 Hz. PathBudget (Game Managers): at most maxPerFrame = 2 Navigation.CalculatePath per frame across
  Looters and police chases; refused requests keep their old path and retry next frame.
Interiors ("Interior - *" roots and Valve Vault 9 Interior) sleep fully inactive 1.5 s after load and after Aaron leaves
  them; InteractionManager wakes the destination interior before a teleport. CutawayController no longer walks a
  RaycastAll every tick. Lookups of missing objects (Traffic Manager in test mode, Sewer Director in the city, PoliceForce,
  CrowdManager) are cached instead of searching the whole scene every frame.
Forcing a door or drawer costs no karma (only noise / police chance).
Street at night: 11.4 -> 21.7 FPS; active objects in play 5,911 -> 3,477; page heap ~2.0 GB (fresh page) -> 2.2 GB.

26. BARKS + LABELS OVERLAY, NATURAL LINES, DOOR CROWDING (2026-12-11)
================================================
Barks draws speech bubbles and NPC name labels as a screen-space overlay on the HUD (clones of the HUD Toast pill):
  anchored above the head, dark semi-transparent backing (bubbles thin outline, labels none), stacked so none overlap,
  clamped to the screen, fading with distance (labels within labelRange 28 m, bubbles within range 25 m), only the
  maxShown = 3 nearest bubbles at once. World name labels (Label / StandIn/Label) of Character/Enemy objects and of
  CrowdPersuasion walkers and police (registered via Barks.registerLabel) are switched off; their text and colour are
  read live. API: say, sayText, registerLabel, labelCount.
BarkLines rewritten (EN/FR) as natural spoken lines, 3-6 variants per situation, never narrating AI state; the night
  guard (StealthGuard) now draws from the guard variants (suspicious/alert/giveup/caught).
Walkers: personal space 1.5 m; routine targets 2.5-4.5 m around a door; walkers heading home go inside (re-appear
  elsewhere) instead of waiting on the doorstep.

27. EXTREME MECHANICS TEST MODE, LABEL VISIBILITY, FOOTPRINT GUARD, PARKING PAINT (2026-12-11)
================================================
Test mode (F9, reversible) also strips objects tagged in the editor: LiteRemove (decor props, particles, trees with no
  collider = not cover) off; LiteHide (window panes, vehicle wheels/glass/lights/plates, canopy and shelter posts, lamp
  arms, extra tree crown parts) renderer off, colliders kept; LiteLight (all point/spot lights) pooled so only the
  MAX_LIGHTS = 8 nearest Aaron stay on. The tag walk runs 25 objects per frame (first pass 2 s after load, every 15 s).
  New objects that should be stripped in test mode just need one of these tags.
Barks overlay: a label or bubble shows only if the NPC is in line of sight from the camera (raycast camera -> head,
  4 Hz per speaker) or within 3.5 m of Aaron (see-through bubble); a hidden speaker's bark within 15 m shows as a small
  subtitle near the bottom edge.
CrowdPersuasion footprint guard: once a second, any walker or officer more than 3.5 m from the sidewalk graph is put back
  on the nearest node (footprintStats / setFootprintGuard for tests). Looters snap onto the navmesh before freezing.
  "Door NavMesh Blocker" (carving NavMeshObstacle) in the Pine View doorway keeps NPC paths out of the lobby.
Parking paint: "Parking Markings (Main St / Dock St / Dock St West / Mall Lot)" under Roads, one flat mesh each, no
  collider: dashed lane line, a tick every 6.5 m (street stalls), 2.7 x 5.2 m stall lines with a back line in the mall lot.
  Parked cars were snapped into the nearest free stall.

28. NPC VISIBILITY RULE, STREET CHATTER, DECO FOLDERS, DRAINS, SCRIPT PASS (2026-12-11)
================================================
NPC rule: an NPC is never hidden, recycled or teleported on screen or within 40 m of Aaron (CrowdPersuasion.canHide);
  allowed exceptions (designer): visibly entering a building door or a vehicle. Every hide/recycle is logged
  "[npc] <reason> <name> d=<m>" (recycle-far, went-home, police-recycle, bus-boarded, walk-back-to-sidewalk, stuck-repath).
  Cause of the sudden vanishing: walkers reaching a home goal were teleported (added in pass 26), plus the 1 Hz footprint
  guard teleport (pass 27) and police recycling at 35 m. Now: footprint guard plans a walk back; home arrival walks on;
  police recycle only > 45 m and off screen; (re)spawns pick an off-screen node. CrowdManager bus riders only board > 40 m.
Stuck detector: a walker with < 0.3 m progress for 3 s (not queueing/talking) re-paths around via a node 4-12 m away.
Street chatter: civilians alone mutter SOLO lines chosen from live context (weather rain/clear, night/morning, story days
  left: army trucks <= 6, gas cut and prices <= 5, empty shelves <= 4, panic > 50 or <= 2 days); two walkers within 3 m
  hold a CONVERSATION (BarkLines.pickConvo -> "line|reply", reply 2.2 s later from the other). Phone calls for lone walkers: section 39.
Test mode: decor grouped under Deco_Trees, Deco_Lamps, Deco_Vehicles, Deco_Shelters, Deco_Props (city 53/50/0/16/62,
  Map 1 lamps 6, props 6), one SetActive each on F9. Cover trees (with colliders), parked cars (cover, in stalls), loot and
  interactables stay outside. Canopies and bus shelters are fully hidden in test mode.
Storm drains: "Storm Drains" mesh under Roads: 28 curb inlets (slot in the curb face + gutter grate) every 50 m and near
  street ends on Main, Dock, Dock West and S 38th, plus 12 manhole covers (visual). Rain runs into them and the inlets were moved onto the curb line: section 39.
Parking: "Parking Markings (Extra Stalls)" paints a stall under each of the 11 remaining parked cars (squared up).
Script pass: InteractionManager reads each point's radius/dynamicPosition once (not 10x/s across scripts); ShopUI reads
  the scene name every 0.5 s instead of twice per frame. Dead scripts removed: Pedestrian, MERGE_PLAN, PERF_HARNESS.
  FollowCamera/TouchControls kept (unattached template scripts still named by InspectionView/FollowCamera).

28b. SCRIPT PROFILE AND OPTIMISATIONS (for the C# port)
------------------------------------------------
Method: in play, each script type switched off in turn, Lua update ms read before/after (getFrameBreakdown, 15-20 frames).
Findings: no script runs per object in the hundreds (Interactable, LocalizedText, InspectSpot, CutawayBuilding have no
  update); ~70 single managers have update(), most already gated or ticked. Real costs were:
  1. CrowdPersuasion while Aaron is inside an off-city interior (z > 600): every walker was "far", recycled and searched the
     1,461-node sidewalk graph (10 tries) every frame -> ~39 ms. Now the street is frozen while Aaron is in an interior
     (z > 600), and the scene name is read every 0.5 s instead of every frame. Port: suspend street sim when the player
     is in an interior zone.
  2. Barks overlay -> 4.7 ms. Causes: every widget SetActive off/on and re-written every layout (UI rebuild), label text
     gsub per label per layout, and a label scan every 0.5 s whose tag lookups each scan the whole scene. Now: widgets keep
     their slot and each property is written only on change (position > 0.5 px, text, size, colour bucket), stripped label
     text cached per raw string, layout 20 Hz, discovery walks 4 tagged objects per frame (a pass every 3 s) -> 0.9 ms.
     Port: pooled labels with dirty flags; register NPCs on spawn instead of tag scans.
  3. GuardPost (2 posts) -> ~1 ms: routine ran every frame with table allocations and cross-script calls. Now 10 Hz near
     Aaron, 1 Hz beyond 60 m, with accumulated dt.
  Also: InteractionManager caches each point's radius/dynamicPosition; ShopUI reads the scene name every 0.5 s.
  Distance LOD already in place: Looter (>40 m/off screen 1 Hz, >80 m frozen), walkers (>22 m 10 Hz, >40 m/off screen 1 Hz),
  GuardPost (above), path budget 2 CalculatePath/frame. A central manager loop was not built: the profile shows no large
  population of per-object update loops to merge.
Lamp lights are gameplay (night stealth visibility): the 50 city and 6 Map 1 "Lamp Light" objects moved out of Deco_Lamps to
  "Street Lamp Lights" (still pooled: 8 nearest on), so they stay on in test mode while the lamp meshes are hidden.
Walkers going home walk to the door point (8 s limit) and vanish inside (logged "entered-door") - the allowed exception.

29. DRIVING, EMP CAR STATES AND REPAIR; PINE VIEW FACADE NPC (2026-12-11)
================================================
Facade NPC: the passerby stuck in the Pine View brick pier was the STATIC story NPC "Story/NPC Passerby" placed at
  z 12.75 (inside the pier), not a walker - so the walker stuck detector never applied. Moved to z 11.3 on the sidewalk.
Vehicle script (on "Aaron's Car"): F next to the car gets in / out (stopped); Z/W forward, S brake/reverse, Q/A-D steer.
  Arcade: maxSpeed 13 m/s, accel 6, brake 12, coast 3, steer 75 deg/s scaled by speed. Front/back ray: a person ahead
  -> brake to a crawl/stop (never runs anyone over); wall or car -> stop. Follows the ground with two down rays. Loud
  (noise radius 12 each second). Parks where Aaron leaves it (veh.<id>.pos/scene in SessionState). Trunk and hood
  interactables follow the car (dynamicPosition).
EMP: after the strike a vehicle takes empFate: ok | emp (repairable) | dead (veh.<id>.state). The prompt shows the state.
  Repair (F): car_fuse_relay (new item: gas station 4, 35 $) or car_battery, or at the Car Garage without parts;
  6 s action, noise radius 18, +45 game minutes, success 60 % (95 % with Ray/Devon flag crew.ray/crew.devon, or at the garage);
  failure may use up the fuse kit.
Mikko's garage: driving through the open outer vehicle blast door (x -121..-116.5, z -152.6..-147.4) moves the car into
  the vault garage (2.35, 0, 704.5) and wakes the vault; driving out through the inner blast door comes back outside.
Not yet: police cruiser, traffic AI reacting to the player's car, damage. Other drivable vehicles, keys and fuel:
  section 36.

30. REPAIR SKILL FROM GROUP DATA, EAS FOR EVERY BROADCAST (2026-12-11)
================================================
Repair bonus (Vehicle.skilled): Devon convinced to join (PersuasionManager.joinsShelter("devon")) or Ray/Devon listed in
  Save "outing_shelter".members (the group saved when the shelter run starts). Ray has no PersuasionManager entry.
EAS: every emergency broadcast uses the EAS decoder screen (ListPanel kind "eas"). Codes: day 0 eas SPW, 1 stay SPW,
  3 water CDW, 7 ki_end CEM, 10 corridor CEM, 14 move EVI, 30 triage CEM, west-wind fallout bulletin CDW. Shelter: ShelterSim
  queues every broadcast as an event (ShelterScreen shows it). Elsewhere: Hud.showEAS(code, key) / Hud.showEASForDay(day);
  entering an outing or a road map after the strike with a crank radio (bag or trunk) shows the latest broadcast for
  the day (days since strike from TimeManager). New FR/EN bodies: eas.body.stay, water, ki_end, triage, wind.
Brief vs built (this pass): KAP pump, Bonus menu docs and group members in the strike sequence are missing.

31. STRIKE-NIGHT COMPANIONS, KAP PUMP AIR MODEL (2026-12-11)
================================================
StrikeCompanions (city Game Managers): convinced members (PersuasionManager.joinsShelter: hannah, claire, devon) whose
  story NPC is within 25 m of Aaron when the flash comes (phase 1). Flash: in the open, 60 % dazzled (runs 1.4 m/s
  instead of 3.4). Countdown: runs to Aaron along a navmesh path (re-planned every 2 s). Shockwave (phase 2): in the open
  -> thrown; under a roof away from Aaron -> glass cuts (50 %); beside Aaron under cover -> safe. Result in SessionState
  strike.comp.<id> (dazzled/thrown/glass/safe) and "[strike]" log. Not yet applied to shelter health; Ray, Diana and
  members in the car are not covered (no story NPC objects for them).
KAP pump (ShelterSim): recipe lumber + plastic_tape + tarp (Ray improvises). Daily air (0-100): -5 per person +30 with a
  working pump (filter > 20 %); below 50 stale (-1 morale), below 25 everyone -3 health (floor 1). Working pump +1
  morale. Without a working pump: see section 34. Filter -4 %/day, -40 % on each west-wind fallout event (pushEvent "radio:wind"); refit recipe kap_filter
  (tarp or first_aid) -> 100 %. getAir(), getKapFilter(). Stored in the saved flags table.

32. STRIKE INJURIES IN THE SHELTER, DIANA FOLLOWS AARON (2026-12-11)
================================================
ShelterSim first day: strike.comp.<name> -> thrown -40 health, glass -20, dazzled (spots); m.injury set. Daily care:
  +1 health, +6 with Hannah (uninjured) and a first_aid kit (used for wounds); healed at 90 (dazzled: 50 %/day).
"NPC Diana" (city, child capsule, tagged Character, label Diana): walks a step behind Aaron before the strike and rides
  in his car while he drives (StrikeCompanions). StrikeCompanions now also covers Diana (always) and Ray (if within 25 m),
  picks the nearest active character by name, and treats anyone riding in the car as partial cover (glass or safe).
  Test hooks: setGlassChance(p), setFollow(b), getDebug().
Known gap: story NPCs (Hannah, Ray...) are inactive at 03:07 by their routines, so they only take part if a future
  "with Aaron" follow mode keeps them active; Diana is the only member who follows Aaron today.
Not built yet: shelter fast-forward test of traps/KFM/coded radio/refugees/death handling/karma smileys (main-menu
  Bonus page: section 33; hydroponics and no-pump air: section 34).

33. MENU: REFLEX CARDS AND BONUS (2026-12-11)
Reflex Cards and Bonus screens are built at runtime on the menu canvas (MainMenu: openReflex/openBonus, Retour/Escape).
Bonus lists Kearny NWSS (credit: "Copyright © 1986 by Cresson H. Kearny. The copyrighted material may be reproduced without
obtaining permission from anyone."), Ready.gov Nuclear Explosion, CDC Radiation Emergencies, plain text, no logos, not affiliated.
PORT NOTE: addresses are plain text here (Lua cannot open URLs); the Unity port should open them with Application.OpenURL.

34. SHELTER: NO-PUMP AIR, VENT, HYDROPONICS, RETINAL BURN TASK TIME (2026-12-12)
================================================
Bug fixed: in ShelterSim.dailyTick the strike-injury, care, retinal-burn and air blocks sat INSIDE the per-member loop,
  so each ran once per living member per day: air moved n times a day (-5n+8 each pass: 4 people lost 48/day, 1 person
  gained), the pump's +30 pinned air at 100 while its filter wore 4 % x n a day, injuries healed n times a day, and once
  everyone was dead dailyTick stopped and air froze where it was (the "stuck" value). They now run once a day before
  the member loop. Save-and-quit in the shelter also lost flags (air, pump, hydroponics, traps): saveState keeps them.
Air without a working KAP pump (not built, or filter <= 20 %): air -= airLoss (2) x occupants x airMul (ray_bunker,
  garden_bunker, valve_vault 0.5; basement 1; cave 0.7) every day, floor 0 (no plateau). Below airHeadache (40):
  "headaches" log, -1 morale/day, task duration x airSlow (1.15). Below airHurt (20): everyone -airHurtHp (2) health a
  day and no natural +1.5 recovery. With a working pump the old model is kept (section 31).
Vent (craft menu row "Open the vent for 1 h", ShelterSim.openVent): +ventGain (25) air, 60 game minutes pass; if the
  outside rate is >= ventHighRate (10 mSv/h), each living member takes rate x ventExposure (5 %) for the hour
  (H+6: ~58 mSv/h outside -> +2.9 mSv each); no dose at low fallout or before the strike.
Tasks: each day a task gains 1/duration of work from its best worker and is done on the days the work reaches 1 (rest
  carries over), resolved once a day (resolveTasks; anyTask reads the result). Duration = 1 x retinaTaskMul (1.25) with
  retinal burn x airSlow when air is stale without a pump. Replaces the old random 75 % day. A burnt worker finishes
  16 task-days in 20, an unburnt one 20 (measured). Resting is never slowed. taskDone(t), taskDuration(name).
Hydroponics (craft row "Hydroponics"): planting takes 1 seedlings + 1 potting_soil from the shelter stock. One grow day
  per day with power (generator on or batteries) and hydro.water (2 L) from the stock, else it stalls (log). Stages by
  grow days: seedling 0, leafy 7, flowering 14, ripe 21 (RATES.hydro); ripe waits for the harvest (same row): +yield
  (12) ready food, regrows from day regrow (7) so the next crop is 14 days later. Dashboard shows air, pump state and
  the crop stage. Valve Vault's prepared farm (flags.farm, +0.4 food x alive from day 21) is unchanged and separate.
Craft list: the list panel has 10 rows, so the pump row shows "build" until the pump exists, then "replace filter".
Test hooks (ShelterSim): debugSetup(shelterId, n, withKap) (stocked shelter, day reset), debugSetAir, debugSetTask,
  debugSetRetina, debugPlant, debugHarvest, memberMorale, memberDose. FR/EN keys: sim.r/need.vent, sim.vent.open/dose,
  sim.dash.air/pumpOn/pumpOff, sim.r/need.hydro, sim.hydro.planted/harvest/stall/stage.*/st.*.
Decision (agent default, owner may change): the pump keeps its old thresholds (50/25); the 40/20 thresholds apply only
  without a working pump, as the brief asked.

35. SHELTER TEST PART 2: TRAPS, REFUGEES, BODIES + DIANA, KARMA BADGE, CODED RADIO (2026-12-12)
================================================
Bug fixed: ShelterSim declared SPOTS and UNIT as locals AFTER loadTuning, so loadTuning wrote globals and the functions
  below read empty tables: tradeApply crashed (nil UNIT) and outing loot spots were empty. Both are now declared at the top.
Traps (unchanged rules, measured): rain > 0.3 springs each armed trap 20 %/day (11 of 50 trap-days in rain, 0 dry);
  text defense: each damaging trap hits 70 % (178/240), is spotted and left armed 30 % (62/240), the can alarm adds
  +0.25 and now logs "trap.alarmRang"; neighbour hurt 3 %/day, karma -8 (2 in 120 days); a refugee at the door 25 %,
  karma -5 (23 of 80). Real-time siege: alarm rang, barricade cut a looter's speed 3.2 -> 1.44 (x0.45), the spring pole
  went off on a looter. Traps are set from the shelter (J), each costing outdoor hours and dose (the "outing").
Refugees accepted (fixed): each carries water/food/meds (RATES.refugee {min,max}: water 5-15 L, food 1-3, meds 0-2) and
  has illChance 25 % of a chronic condition (heart or diabetes, daily meds); skills as before; karma +5. Refused
  (fixed): karma -5 and everyone -refuseMorale (3) morale.
Bodies (fixed: only bury/seal/keep existed). handleBody(choice), RATES.body; options in the death screen rows:
  bury (Aaron 1 h outside = dose: 106 mSv at H+6), airlock (bagged: -5 morale, smell = 1 + days/3, everyone -smell
  morale a day, disease risk from day 7, dry and gone at day 21), outside (6 min out, -10 morale, looters x1.5 for 10
  days), seal (storeroom: -15 morale, disease 10 days), vehicle (needs Inventory.hasCar or vault.vehicle; 20 min out,
  -8 morale), burn (needs 2 fuel; 1 h out, -10 morale, smoke seen 3 days: looters x2, refugees x2), keep (-25 morale,
  disease 20 days). canBody(choice) greys out vehicle/burn when missing. bodyLooterMul(day) multiplies the looter chance.
Diana (fixed: did not exist). After a body choice, if Diana is alive and not the dead, a second screen asks Tell her
  (Diana -15 morale) or Hide it (each day 15 % chance she finds out, 40 % while the airlock smells: -30 morale and karma
  -3). Measured mean days to find out: 7.1 without smell, 2.3 with.
Karma badge (passed): every KarmaManager.AddKarma plays KarmaFx: angel (smiley + halo) for good, devil (angry, no halo)
  for bad, fully shown then faded out within ~1.7 s; no number or text in the badge.
Mikko's coded radio (passed): with a crank radio or power, day 5 "cache" (outing spot) and day 12 "safe window"
  (SessionState radio.window = 1) are received; without radio/power nothing is received (missed for good).
Test hooks added: debugArmTraps, debugTrapStates, debugDays(n) (runs n real dailyTicks), debugEvents/ClearEvents,
  debugKill, debugAddMember, debugFlag, debugPool, debugDisease, memberSkills.

36. DRIVABLE VEHICLES WITH KEYS, FUEL, PER-VEHICLE TRUNKS, CAR THEFT (2026-12-12)
================================================
Six parked city vehicles carry the Vehicle script (same driving code as Aaron's car). Types in GameConfig
  tune("vehicles") (tank L, use L/100 km, noise radius, trunk kg/L, EMP fate, top speed, half length):
  pickup70 75 L, 30 L/100 km, noise 20, 600 kg/900 L, EMP-proof (ok), 12 m/s | sedan 50 L, 8, noise 9, 300/420, risk
  (emp 70 % else dead), 14 m/s | van 70 L, 13, noise 13, 900/2500, emp, 11 m/s | bike 15 L, 5, noise 16, 20/35, emp, 16 m/s.
  Rules in tune("vehicleRules"): empRisk 0.7, ignitionChance 0.3, gasLitres 20, theft { copRange 15, ownerRange 30,
  ownerSuspicion 30, copSuspicion 20 }.
Vehicles (object, vehicleId, key):
  "Sedan (House 1)" sedan_h1, key_sedan in House 1's dresser drawer (owner home 18-08, door -159,-135) |
  "1970s Pickup (House 7)" pickup_h7, key_pickup on House 7's key hook by the door (owner home 07-23; the house is
  locked before the strike: pick or force the door) | "Pawned Van" van_pawn (Old Van at the Auto Garage), key_van in
  the pawn shop safe tray (pawnbroker at the shop 09-17, 70 m away) | "Iron Ravens Motorbike" bike_ravens, lent when
  bikers trust >= 0.5 or bikers_allies | "Ray's Old Pickup" ray_truck, lent once Ray is met (clue ray_met) |
  "Sedan (Mall Lot)" mall_sedan, keys left in the ignition 30 % of runs (veh.mall_sedan.ignition). No hotwiring.
Fuel: veh.<id>.fuel (fuelStart litres, default half a tank), burned per metre at the type's rate; empty = coasts to a
  stop and cannot start; F next to it with a gasoline jerrycan pours 20 L. Aaron's car (vtype "") has no fuel and keeps
  its config trunk.
Trunks: Inventory "trunk" is the trunk of the vehicle in use; Inventory.useTrunk(id, kg, L) stores the previous
  vehicle's contents and brings this one's (getActiveTrunk). Getting in a vehicle switches to it; on foot next to a
  typed vehicle T loads the bag into its trunk, Y unloads (keys stay in the bag). Aaron's trunk close-up (CarView)
  switches back to aaron_car first.
Theft (before the strike only; Aaron's car and lent vehicles excluded): on getting in, a police officer within 15 m of
  Aaron = wanted 1 (PoliceForce.reportCrime, "car_theft") + suspicion 20; else the owner at home/work within 30 m =
  suspicion 30 and the car is reported (veh.<id>.reported): driving it past an officer later = wanted 1. After the
  strike abandoned cars are free (no witness check). veh.lastTheft = "<id>:cop|owner|unseen".
Known limits: the save slot keeps only the active trunk (other vehicles' trunks are not saved); road trip still uses
  Aaron's car / the vault vehicle; Sedan (House 1) faces an obstacle 4 m ahead (reverse or steer out).

37. LOCKSMITH WORKSHOP AND THE PICK GUN CHAIN (2026-12-12)
================================================
Keystone Lock & Key interior (10 x 10, door teleport): front room = counter (store "locksmith"), key-cutting machines
  on it, key wall, safe display; back room split by a new partition (x 1107, 1 m doorway): workshop (bench) on the left,
  office (desk) on the right, reached from the front through the existing gap. Old leftover pick gun pickup in the unused
  exterior shell (pickgun_locksmith) deactivated (it was reachable through the back wall).
Getting the pick gun: (a) buy it at the counter during opening hours (9-18, closed Sunday): GameConfig item pickgun
  $480 (+ panic gouge: $514 on day 1); StoreManager.buy sets tool.pickgun; from day TUNE.locks.sellUntilDay (5) the
  locksmith refuses ("refused"). (b) The front door is now flagId "shuttered": closed outside hours, and still closed
  after the strike. Back door "Back Door (Locksmith)" (ls_back, west alley -133,-61 -> workshop; inside exit back to the
  alley) is flagId "backdoor": locked always, even after the strike; crowbar 4 s (noise 15 x5 then 20: a looter 13 m
  away behind the building went idle -> suspicious -> investigate), pick gun works too; no karma cost (before the strike
  a forced back door or drawer has the hill-house police chance). The office desk drawer (Pick Gun Drawer, pickup with
  lockKind "drawer") is locked: force (crowbar) or pick, then E takes the pick gun.
Locks (InteractionManager, GameConfig TUNE.locks): pick = pickMin..pickMax (5-8 s), fixed per lock by its id (x1.25 with
  retinal burn), one 1.5 m noise ring; interrupted when a police officer is within seenRange (12 m; before the strike also
  +20 suspicion) or a Guard/Enemy-tagged NPC within 12 m has a clear line of sight. Crowbar = 4 s, noise 15 every 0.8 s and
  20 at the end, never interrupted. Other scripts time locks with startLock(kind, id, x, y, z) / lockResult(id):
  DrawerView (desk drawer), PadlockView (pharmacy stockroom padlock: code, pick, or crowbar pries the hasp), Vehicle (car
  door: veh.<id>.doorOpen = trunk reachable, still no start without the key; theft check before the strike), police car
  trunks (kind trunk, now timed too). lock.last = "<id>:picked|forced:<seconds>", lock.lastInterrupt = police|guard|enemy.
Where the pick gun works (measured): hill house door house3 6.4 s, pharmacy padlock 7.3 s, supermarket cooler (spareKey
  door) 7.4 s, pickup's car door 6.6 s; shop back doors (hardware 7.8 s, pawn 5.8 s) were interrupted by the daytime
  police patrol, as intended. Crowbar: gun shop back door 4.0 s.
Known approximation: the police check is distance only (no line of sight), so a patrol on the other side of a wall within
  12 m still stops a pick.

38. INSPECTION CLOSE-UPS IN EVERY ENTERABLE BUILDING (2026-12-12)
================================================
Audit (before this pass) - puzzle/clue close-ups: Pharmacy (manager desk drawer -> notebook code -> stockroom padlock),
  Fire Station 8 (old exterior lockers / office key door / pump chain), Hannah's House (window wells), Valve Vault 9 and
  Mikko's bunker (vault tasks, switchboard, safe, charger). Shelf close-ups (buying only, no puzzle): Supermarket, QuickStop,
  Summit Fuel kiosk, Hardware, Gun Shop, Pharmacy, FreshWay. No close-up at all: Pawn Shop, Locksmith, Tacoma Outfitters,
  Hospital, Fire Station 8 interior, Bank, Iron Ravens Bar, Smoke Shop, Houses 1, 3-8, Pine View Basement, Police Station,
  Aaron's Apartment, Car Garage.
ClueView (new script) + prefab "CloseUp Rig" (desk, cork board, paper hs_doc with a detailed WorldText document, a box
  hs_box with a status label, a desk lamp Point light, Cam Pose): E opens the close-up (InspectSpot / InspectionView);
  clicking the paper reads it (docEffects once, code noted as knows.<codeKey>); clicking the box opens it per boxLock
  (none | code: type 4 digits + Enter | key: boxKey item in the bag | pick: InteractionManager.startLock, pick gun slow
  and silent or crowbar fast and loud); a second click takes contents (cash:, items, tool.<x>:1, clue:, flag:, state:).
  price > 0 = paid before the strike (free after); otherwise taking before the strike = stealKarma, suspicion,
  stealFaction. Texts FR/EN: cv.<owner>.n/.t/.b/.s; generic cv.* and hs.doc / hs.box. Rig materials are the non
  see-through ones (M_Wood, M_Cork, M_Paper, M_GarageSteel): the ST_ materials vanish near the close-up camera.
  Each instance's ClueView values are set per instance; do NOT prefab.apply from "CloseUp gas" (the source instance)
  without re-setting the others (an apply copies its values onto every instance still holding the old defaults).
24 close-ups (owner: lock -> contents; link):
  cv_gas Summit Fuel back office: shift note shows the safe code; code safe -> $250 + car_fuse_relay (EMP repair); the
    paper map sets map.paper, which keeps the minimap readable after the strike (MapSystem.fogActive).
  cv_super Freshway manager desk: cooler log points at the walk-in key (existing Desk Drawer); pick -> $150 petty cash.
  cv_quick QuickStop register: shift log (patrol at 4 am); open till -> $90 + 3 lottery tickets.
  cv_hardware counter: storm-prep flyer; crowbar on the wall + weather kit, $70 (tool.crowbar).
  cv_gun vault: Walt's key ring (gun_safe_key, new item) + bound book; key safe -> pistol + 2 ammo.
  cv_pawn ledger: ticket 214 = the pawned van at the Auto Garage, keys in the safe tray; pick jewelry case -> $180.
  cv_lock key bench: order book - Mr. Hale's uncollected sedan key copy; envelope tray -> key_mall_sedan (section 36).
  cv_clothing stockroom: packing list; carton -> 2 ponchos + rubber boots, $65.
  cv_hospital medication storeroom: handover sheet shows the cabinet code; code cabinet -> 2 antibiotics, rescue
    inhaler, IV fluids (Diana's asthma, outings).
  cv_fire captain's locker (interior): duty roster ("office key in my locker"); pick -> captain_office_key (fire engine
    chain); the old plain Captain Locker pickup is switched off.
  cv_bank teller drawer: sticky note + key under the keyboard (teller_key, new item); key drawer -> $400.
  cv_bar behind the bar: rumor chalkboard (inhalers, a bunker in the hills, patrols) sets rumor.bar; cartons -> 4
    cigarettes, $40 (stolen before the strike: bikers trust -10).
  cv_smoke register: Z report; till -> $120 + 2 cigarettes + lighter.
  cv_house1 desk: insurance letter (grey sedan, spare key in the dresser, section 36) -> $60 + batteries.
  cv_house3 hall closet: FEMA family plan -> go-bag (water pack, first aid, 2 N95).
  cv_house4 basement shelf: gas notice + window wells -> crank radio (EAS broadcasts).
  cv_house5 kitchen drawer: school KI letter -> ki_pills (children's thyroid rule).
  cv_house6 Ray's bench: tornado shelter checklist + Kearny air pump sketch -> plastic tape + rope (KAP recipe).
  cv_house7 garage bench: F-100 club newsletter (no electronics = EMP-proof) -> engine oil.
  cv_house8 hall drawer: neighborhood watch flyer (patrols 10 am / 10 pm) -> $40 + flashlight.
  cv_pineview storage cage 4B: 1962 fallout shelter sign (basement PF ~40); pick padlock -> 2 water jugs + tarp.
  cv_police evidence locker (inside the cage): intake log; evidence_key -> $300 + crank radio.
  cv_apt Aaron's fridge door: night rota + building notice (basement shelter); drawer -> flashlight + batteries (his own).
  cv_garage repair board: jobs (Ray's F-100, pawned van out back); parts bin -> fuse/relay kit + oil, $50.
Houses: stealKarma -2 before the strike (burglary). Placement: automatic free-spot search (raycasts: wall behind the
  board, clear sides and back, flat floor, away from other interaction points); hospital/police/gun/supermarket rigs
  constrained to the storeroom, evidence cage, vault and manager's office.
Test hook: InspectionView.debugHover() (hotspot under the mouse, hit point, camera).

39. STREET DETAILS: RAIN INTO STORM DRAINS, LONE NPC PHONE CALLS
================================================
Config: GameConfig tune("street") = { rain = { on 0.25, off 0.15 (rain level hysteresis), range 25 m, maxActive 3,
  stripLength 4 m (half length each side of the grate), rippleSpeed 1.1 m/s, splashRate 30/s, blockedDrain 1,
  puddleGrowSec 120, puddleDrySec 300, puddleMin 0.3 m, puddleMax 2.2 m }, phone = { chance 0.45, callChance 0.6,
  callSec 6, secondLineAt 3.5, raiseSec 0.3, downAngle 150 } }.
GutterRain (204 lines, on "Gutter Rain FX" under Roads; system 15): 4 times a second reads WeatherManager.getRain();
  while raining the maxActive nearest "Drain_NN" markers within range of Aaron each get one pooled "Drain Flow n" set
  (3 sets authored in the scene, nothing spawned): a flat water strip 8 x 0.26 m along the curb, 4 light ripples sliding
  toward the grate (moved every frame only while a set is on), and a small splash ParticleSystem at the grate (rate x
  rain). Everything switches off when dry or out of range. Drain blockedDrain is blocked: its splash stays off and
  "Blocked Drain Puddle" (flat disc) grows there with rain (puddleGrowSec to full) and dries in puddleDrySec.
  API: isRaining, activeCount, activeDrain(k), splashRate(k), drainCount, drainPos(i), puddleSize, blockedIndex,
  debugState ("rain|active|drain:rate,...|puddle"). Port: one manager, pooled decals + one particle prefab.
Drain markers: 28 empties "Drain_01..28" under "Storm Drains" (forward = into the road, right = along the curb), editable.
  Curb fix (playtest: strips looked ~2 m out in the road): the curb is the road-facing edge of "Merged Sidewalk Block
  (Blocks)" (top y 0.15). The old inlets at x = -53.5 sat in the open mouth of West St / the exit road (no curb at
  all, including the blocked drain by Pine View), those at x = -6 on block corners (half the strip across Cross St),
  S 38th north 0.4 m out and S 38th south 0.6 m under the sidewalk. Now every marker sits 0.13 m off a block edge
  (strip touching it), at least 4.7 m from the block end so the whole 8 m strip lies along a curb, and the 28 inlets
  of the "Storm Drains" mesh were moved with them (slot face on the curb face, grate in the gutter). New x per drain:
  Main N -45.3, -10.7, 47.3 | Main S -39.3, -10.7, 47.3 | Dock N -39.3, -10.7, 47.3 | Dock S -51.3, -6, 47.3 |
  Dock West N -93.3, -60.7 | Dock West S -95.3, -60.7 | S 38th N -160.3, -118.7, -65, -15, 35, 53.3 |
  S 38th S -160.3, -115, -65, -15, 35, 53.3. The 12 manhole covers did not move.
NpcPhone (161 lines, on Game Managers; system 13): each CrowdPersuasion walker owns a phone with probability chance
  (decided once, by entityId). In the street-chatter turn a lone walker (nobody within 3 m, not queueing) that owns a
  phone starts a call with probability callChance: a pooled "NPC Phone Rig" (prefab: Shoulder > UpperArm, Forearm, Hand,
  Phone box 1.8 x 14 x 7 cm) is parented to the walker, the shoulder swings from downAngle to 0 in raiseSec (hand and
  phone at the ear), the walker says a CONV first line (BarkLines.pickConvo), at secondLineAt a closing line
  (BarkLines.pickPhone, 5 EN/FR variants), and at callSec the arm lowers and the rig is hidden and returned to the
  pool. A lone walker without a phone never speaks conversation lines: it keeps the SOLO context lines (soloTopic) or
  panic lines. Pairs and queueing walkers are unchanged. CrowdManager's ambient crowd does not chatter, so it makes no
  calls. API: hasPhone(o), onCall(o), startCall(o), callChance, activeCalls, totalCalls, callsWithoutPhone,
  testCalls(n) (test aid: gives the n nearest walkers a phone and starts their calls), debugState.
  CrowdPersuasion additions only: phoneRef(), one branch in the chatter turn, walkerObj(i).
Tests (short runs next to Aaron): rain on -> strips + splashes at the nearest drains at 3 drains, dry -> all off;
  puddle grows at the blocked drain with its splash off; 3 forced lone calls: arm raised + phone shown during, rigs
  hidden and pooled after; natural chatter 80 s: calls happen, callsWithoutPhone = 0; no script errors; top views at
  drains 1, 8 and 25 show the strip against the sidewalk edge. Street frame time at drain 2 in rain with 2 sets and 2
  calls live, 6 alternating readings each: features off 51.5 ms (19.4 fps), on 52.4 ms (19.1 fps), spread 46-57 ms
  either way, so the cost is below what the readings can separate. All 20 saved checks pass.
Kept check and the fall seen on the S 38th south sidewalk while testing: section 40.
Config debt: layout numbers left in the scripts (strip/ripple sizes, splash particle settings, rig tints).

40. GROUND HOLES: INDOOR-STREAMING BOXES PAST THEIR FLOOR, GROUNDAUDIT, SAVED CHECKS
================================================
Cause of the fall on the S 38th south sidewalk: no collider was missing. CutawayController treats Aaron as indoors
  while he is inside an enterable CutawayBuilding box with streamOutdoor, and switches off Ground, Town Limits and every
  other Town child (roads, sidewalks). Two boxes were still where their buildings stood before they were moved ~25.75 m
  south, so they covered the street: stepping into them removed the ground and Aaron fell out of the world.
Fixed boxes (CutawayBuilding size/center, local = world for the two at the origin):
  Cascade Mall: x -45..25, z -120..-80 -> centerX -12, sizeX 69.9, centerZ -125.75, sizeZ 39.9 (x -46.95..22.95,
    z -145.7..-105.8 = its own "L0 Floor"). It no longer covers S 38th's south lanes, sidewalk and plaza, and the
    cutaway now covers the whole building (the back half z < -120 was outside the old box).
  Cascade Parking Ramp: x -78.5..-53.5, z -122..-84 -> centerX -72, sizeX 19.9, centerZ -128.75, sizeZ 37.9 (the
    decks x -82..-62, z -147.7..-109.8). The sloped "Ramp Up 1" strip (x -62..-58) was left outdoors here; section 41
    gives it its own floor and puts it back in the box.
  Aaron's Apartment: front edge moved 0.12 m onto the Lobby Floor (centerZ 6.06, sizeZ 11.88).
  Police Station: front edge +0.27 m and back edge -0.27 m onto its own floor (centerZ 14.0, sizeZ 27.96); the back
    strip faced the rear annex, whose floor is not the station's own.
Rule for new buildings: an enterable streaming box must not reach past colliders that belong to the building itself.
GroundAudit (183 lines, on Game Managers, test aid, idle until called): probe(x, y, z); column(x, y, z) (colliders
  under a point with their top-level object; note transform.root is the "Scene Root", so the script walks parents);
  scan(x0, x1, z0, z1, yTop, yBottom, yStep, step, needEnclosed) = points with standing room (no solid within 0.3 m)
  and no collider below; scanBuilding(i, step, needEnclosed) / streamHoles(step) / streamHoleCount(step) = points in a
  streaming box with standing room and no floor that stays on while indoors (own colliders, or roots the controller
  leaves on). Triggers are ignored during a scan.
Scan results (city scene): street level every 2 m inside the Town Limits walls (x -172..58, z -193..54, 14,384
  points): 0 without ground. Levels under the city, -1..-11 m every 2 m, walled-in points only (86,304 samples): 0.
  33 streaming boxes (8 in place, 25 "Interior - ..." rooms woken for the scan; interiors count walled-in points
  only), every 0.25 m (0.5 m for the mall, supermarket and hospital interiors), 175,844 samples: before the fix
  Cascade Mall 7,065 points, Cascade Parking Ramp 2,820, Police Station 3 at the front door + 14 along the back
  edge, Aaron's Apartment 2 at the front door; after the fix 0 everywhere. The seven street points where Aaron fell
  now hold him (y 0 on the road, 0.15 on the sidewalk); inside the mall and the ramp the outdoor still streams out
  and their own floors hold; walking (keyboard, running) from S 38th across both old box areas stays on the ground.
  Limits: parked cars and other colliders count as ground under them; other scenes were not scanned.
Saved checks (still 20): "road map ground" + "road card popup layout" merged into "road map ground and card"
  (same scene, same steps in sequence). New "street gutters phone and ground" (city): 28 drains read, rain -> gutter
  water at the drains near Aaron, dry -> off, lone calls start and end with none by a phone-less walker,
  GroundAudit.streamHoleCount(1) = 0, no script errors. All 20 pass.

41. GROUND AUDIT ON THE OTHER MAPS, INTERIORS, PARKING RAMP FLOOR
================================================
Method added to GroundAudit (321 lines): a FLOOD that walks a grid from Aaron's start and from every interaction
  spot the way he could: a step is refused when a solid lies between the cells at chest or head height, when a
  0.25 m body sphere does not fit at the target or half way, or when a low wall/rail/kerb (top 0.38 m above both
  floors) stands between; it follows the ground down steps, ramps and ledges. A cell he can step to with no collider
  at all below is a hole. API: floodStart(x, y, z, step, maxCells), floodSeed / floodSeeds("x,y,z;..."),
  floodBounds(x0, x1, z0, z1), floodStep(n), floodHoles(), floodEdges(from, count) (exact last supported point of
  each hole, 5 cm steps, with the step direction: used to place blockers). Lessons: the walled-in scan of section 40
  misses door openings and stair sides, so the flood is the reference; back faces count (one-sided wall meshes stop
  the character from both sides); CutawayController switches off the first object NAMED "Ground" as well as the
  roots, so a scan with streaming disabled must re-activate every object named in OUTDOOR_ROOTS, not only roots.
  The test-aid objects added to the other scenes for the scan were removed again (section 42); the city keeps the
  script on Game Managers.
Results and fixes (flood every 1 m unless noted; "points" = hole cells found):
  City, Cascade Parking Ramp: new "Ramp Strip Floor" (x -62..-58, z -147.75..-109.75, top y 0.01, copy of Ground
    Deck) under the sloped strip; box back to centerX -70, sizeX 23.9 (x -81.95..-58.05). 0 points at 0.25 m; Aaron
    walked up the ramp from the street to y 5.4 with the outdoor streamed out.
  City, Valve Vault 9 Interior: the lower stairs (z 717.4..722) had no side walls and no floor beside them: 8 points,
    Aaron walked off either side and fell. Fix: "Stair Side Wall W/E" (x -0.5..-0.3 and 2.0..2.2, z 717.2..722.2,
    y -4.6..0, vault wall material, BoxCollider). 0 after; stairs still walkable.
  City, the 25 "Interior - ..." rooms and the vault entry: door openings, porch and yard edges, back doors, the
    fire-station bays, the hospital basement side and the hardware store's sunken dock opened onto the void (a step
    out also leaves the room's box, which switches the room off): 247 points at 1 m plus 46 more at 0.5 m, in 23
    rooms. Aaron walked out of the Pawn Shop door, off House 1's porch and out of the Bank's back opening and fell.
    Fix: 73 invisible BoxCollider blockers (0.2 m thick, 3 m high, inner face on the last supported point), children
    "Exit Blockers/Blocker n" of each room. After: 0 points at 0.5 m (16,435 + 24,535 cells); the three walks stop at
    the threshold. Moving a room moves its blockers with it; a new door or porch needs a blocker.
  Map1_Station: flood 8,264 cells inside the Site Limits, 0 points; walled-in scan 0; boxes: Station Building had 9
    points on the thresholds of its two front doors (box started 0.3 m before its own floor) -> centerZ 4.15,
    sizeZ 16.1; Compressor, Generator, Warehouse Workshop and Guard House boxes 0.
  Sewers: the tunnel leaked onto the open floor slab (x -49..61, z -30..30, no edge walls) through three gaps: the
    "Outfall Grate" had no collider, the north wall stopped at x 34 and the south wall at x 35 while the junction
    walls start at x 36. 342 edge points. Fix: BoxCollider on the grate, "Wall N E" and "Wall S E" stretched to
    x 36.2. After: flood stays in the tunnels (872 cells), 0 points; walks into the three spots are stopped.
  Shelter scene: no walking character (ShelterSim screen, one dressed room for Ray's bunker, Hannah's basement,
    the garden bunker and the cave; "Bunker Interior" is inactive): nothing can fall, not scanned.
  Outing: ground 70 x 70 m with no edge walls: 343 edge points, Aaron walked off the east edge and fell. Fix:
    "Outing Zone/Zone Limits" (4 BoxColliders, 1 m inside the edge, 4 m high). After: 4,296 cells, 0 points.
  Siege: same, 222 edge points. Fix: "Siege Zone/Zone Limits". After: 2,551 cells, 0 points; spawn points are 2 m
    or more inside the walls.
  Road maps (every map of the road to the triage center, ground slab with no edge walls): Road1_SouthTacoma 584,
    Road2_I5 524, Road2_Lakewood 584, Road_Bivouac 204, Road3_Detour 507, Road4_Checkpoint 444 edge points. Fix:
    "Map/Map Limits" (4 BoxColliders just outside the ground edge, so exits near the edge stay reachable). After: 0
    on each (Checkpoint flooded on both sides of the closed gate).
Rule: every walkable ground needs limits at its edges, and every room must be closed inside its own box.
Saved checks: all 20 pass. Kept flood check: section 42.

42. DOORS IN AND OUT OF EVERY ROOM, READABLE BLOCKERS, EXIT CRASH FIX, KEPT WALK-OFF CHECK
================================================
Count correction: the city has 23 "Interior - ..." rooms plus Valve Vault 9 Interior = 24 enterable far rooms (sections
  40-41 said 25); the streaming boxes are 10 in place + 23 rooms.
Bug found by the door test (not caused by the blockers): InteractionManager's teleport code climbed the parents of the
  destination looking for an "Interior - ..." root to wake and ran past the top: above a top-level object sits the scene
  root, whose transform has no game object -> "attempt to index nil with 'name'" (line 265). Every EXIT (destination =
  a top-level "Street Spot - ...") crashed the script, and with it every later door, prompt and E action of the session.
  Entering worked (the loop stops at the room root). Fix: "while up and up.gameObject do". Port note: in Unity the walk
  ends with parent == null; no special case needed there.
Door test (real E key through InteractionManager, Aaron placed 0.7 m from each street door point; exits reached by
  walking from the arrival spot toward the exit point, the other exits by standing on their point): all 28 ways in, 39
  ways out and the 4 hospital elevators work.
  Shops: Supermarket, QuickStop 24 (+ back door), Summit Fuel Kiosk (+ back door), Pharmacy, Hardware Store, Gun Shop,
    Pawn Shop, Keystone Lock & Key (front + back door), Tacoma Outfitters, Smoke Shop, Iron Ravens Bar (+ alley): in
    OK, out OK. Civic: Hospital (main, ER, bay, dock, 4 elevators), Fire Station 8, Bank (main + ATM lobby + staff
    exit): in OK, out OK. Homes: Hannah's House (door, garage, yard), Houses 1, 3 (+ carport), 4, 5, 6 (+ carport), 7,
    8, Pine View Basement: in OK, out OK. Valve Vault 9: vault door, vehicle door, escape hatch in; ladder, vehicle
    door, escape ladder out: OK.
  By design and lifted only for the test: shop doors shut outside opening hours (run starts 03:47), house doors and the
  locksmith's back door locked until picked, the vault needs the clue bunker_location.
Readable blockers: every one of the 73 "Exit Blockers/Blocker n" colliders now has a visible shape beside it in the
  same container (no collider of its own):
  32 "Closed Door n": a 8 cm slab across the opening in the green door-panel material; 2.1 m high (2.4 m for openings
    wider than 2 m), or 1.0 m high on the camera side (south and west walls, which the cutaway hides) so it never
    covers Aaron. Rule: opening up to 1.6 m, or up to 4.6 m with an exit point within 1.8 m or on a shop's front line.
  41 "Rail n" + 135 "Rail Post n.k": a 7 cm top rail at 1.0 m with posts at most 3 m apart, in the parking-ramp rail
    material, along porch, yard, carport and dock edges (230 m in all).
  A new opening needs a blocker and its door or rail.
Test aids: the "Ground Audit (test aid)" objects were removed from Map1_Station, Sewers, Outing, Siege and the six
  road maps. GroundAudit (375 lines) stays as a component on Game Managers in the city, where two kept checks call
  it; new hooks: placeAaron(x, y, z), interiorsWake(), interiorsFloodBegin(step) (starts from every Interactable in
  the rooms), floodDone(), floodHoleCount(), floodCellCount().
Saved checks (20): "shops are enterable" + "civic buildings enterable" merged into "shops and civic buildings
  enterable" (same reads, in sequence). New "interior doors and walk-off edges" (city): Aaron placed at the QuickStop
  24 door, E -> inside, E -> back on the street (guards the exit crash), then every room is woken and walked on a 1 m
  grid from its interaction spots: more than 5,000 cells, 0 steps into the void, no script errors.

43. MAPS AND PHONE AFTER THE STRIKE: FOG, OFFLINE AND PAPER MAP, GPS, BATTERY AND CHARGING
================================================
Rules (PhoneManager 152 lines, MapSystem 734 lines):
  Network: up until the strike minute, dead after (PhoneManager.networkUp). GPS never depends on it.
  Fog (MapSystem.fogActive): on when the network is dead AND there is no offline map AND the paper map is not known.
    Then only the 20 m city tiles Aaron has been in or next to stay clear (3 x 3 tiles around him, recorded all week),
    and places in fogged tiles are hidden. 144 tiles in the city; a run that never left the apartment keeps 9.
  Offline map: "Download offline map" in the Map app while the network is up (6 s); afterwards the whole city stays.
  Paper map: reading the shift note in the Summit Fuel back-office close-up (ClueView "CloseUp gas", docEffects
    state:map.paper) sets SessionState map.paper; the fog lifts exactly as with the offline map.
  Side panel: status line online / offline map / paper map memorized / GPS only; the download button reads "No
    network: download impossible" once the network is dead (keys map.paperOk, map.noDownload added, EN + FR).
  GPS: Aaron's marker, the minimap and waypoints work after the strike; the route is redrawn from his position.
  Battery: drains drainPerGameHour 3 %/h, x3 while the phone is open; at 0 the phone and the Map app do not open
    (toast phone.dead now names the ways to recharge). Charge sources, best one wins (getChargeSource):
      "wall"    ChargeZone within 4 m (the charger in Aaron's apartment), chargePerGameHour 40 %/h, no drain
      "shelter" shelter power: Shelter scene while ShelterSim has power (pool power > 0, or generator on with fuel);
                Mikko's vault at the Charger Desk while VaultPower.sourceOn(); tune("phone").shelterPerHour 40
      "solar"   solar_charger in Aaron's bag, outdoors scene, between solarFrom 8 and solarTo 18 o'clock:
                solarPerHour 18 x WeatherManager.getDim(), minus the drain
      "dynamo"  crank_radio in Aaron's bag (or the shelter's in the Shelter scene), phone closed: crankPerHour 6,
                minus the drain
    New item solar_charger ("Solar charger" / "Chargeur solaire", 0.5 kg, 1.0 L, $59, cat power, tool), 4 in stock
    at the hardware store. GameConfig: TUNE.phone = { shelterPerHour = 40, solarPerHour = 18, solarFrom = 8,
    solarTo = 18, crankPerHour = 6 }.
  Saves: battery (phone.battery), offline map (phone.offline) and explored tiles (map.explored, "i,j;i,j;...") are
    mirrored in SessionState, which SaveSlot already dumps; a loaded value that differs from the one written is taken
    over. Before this pass a saved game lost all three.
Bugs fixed: (1) the home charger never charged: "Phone Charger" was a direct child of Town, so indoor streaming
  switched it off as soon as Aaron was in his apartment; it now sits under "Aaron's Apartment". With a week of 3 %/h
  drain the phone was always dead by the strike. (2) No way to recharge after the strike existed. (3) The charge check
  ran on scaled time and never fired in the Shelter scene; it now uses unscaled time. (4) Phone and map state were not
  saved.
Tests (TimeManager.skipMinutes past the strike, short runs): no download -> fog on, 135 of 144 tiles fogged, places
  hidden, map opens with "GPS only", route 6 segments; offline map downloaded before -> 0 fog tiles, "offline map
  available"; paper map read by clicking the note in the close-up -> map.paper true -> 0 fog tiles; dead battery ->
  map does not open; drain -6 % per 2 h; wall +40 %/h; dynamo +6 % per 2 h; solar at 11:00 with dim 0.79: 40 -> 51 %
  in 1 h; vault desk with the generator on +20 % in 30 min, nothing without power; Shelter scene with power
  +40 %/h, drains without; restored values taken over.
Limits noted here (road graph in 7 unconnected parts, minimap visible with a dead phone, wall charger working after
  the strike) are all resolved in section 44.
Shelter scene: the inactive "Bunker Interior" copy of the vault got the same two stair side walls and the entry
  blocker with its closed door (city positions + 199.2 / 0 / -700); no character walks there, so they were not walked.
Test hooks added to MapSystem: fogOn, tileTotal, fogTiles, shownPois, routeSegments, testWaypoint(x, z).
Saved checks (20): "homes enterable" + "houses locked and wells" merged into "homes enterable and houses locked";
  new "post-strike map and phone" (home charger, skip past the strike, fog without a map, GPS route, paper map and
  offline map clear the fog, crank charging, no script errors).

44. GRID DOWN AFTER THE STRIKE, STREET-FOLLOWING GPS ROUTES, MINIMAP NEEDS CHARGE, SAVE AND CONTINUE
================================================
Grid rule: mains electricity is up until the strike minute and dead from it on (same moment as the phone network).
  Only sources with their own power keep working: Mikko's vault (generator / solar, VaultPower), the Shelter scene's
  generator or battery bank (ShelterSim), a solar charger, a crank radio, flashlights.
  GridPower (59 lines, new, on Game Managers in the city; system 19): at start gathers the mains lights (tags
    InteriorLight and LiteLight, 157 in the city; everything under "Valve Vault 9 Interior" and objects named
    "Flashlight" are left out) and sets their intensity to 0 when the grid dies. API: isUp, mainsLights, litMains.
  Street lamps: DayNightCycle sets the lamp level to 0 after the strike (LightCuller then switches them off).
  Wall charger: PhoneManager's "wall" source needs networkUp(); after the strike the home charger gives nothing.
  Elevators: an Interactable teleport whose object name starts with "Elevator" returns "card" after the strike, with
    the status text card.noPower ("No power: the elevator is out of service." / FR). 2 in the police station, 4 in the
    hospital (the hospital has stairs; the police upper floor holds only the elevator stop). Since section 45 the
    hospital's 4 keep running on its backup generator while it has diesel.
  Plugged devices: Interactable.powered() (cable / monitor kinds, the PC terminal) is false after the strike.
  TVs: NewsTV blanks its screen and stops the subtitles after the strike.
  Not changed: the 24 "Desk Lamp" lights of the inspection close-ups stay on (they light the close-up view).
GPS routes (MapSystem 808 lines): in the city the route runs over the sidewalk graph (CityGraph.route between the
  nodes nearest Aaron and the waypoint), reduced to its corners with Douglas-Peucker (0.8 m), drawn with the 40 route
  segments; it is searched again only when Aaron has moved 4 m or the waypoint changed. The old 40-node road graph (7
  unconnected parts) stays as the fallback and for maps without a CityGraph. From Aaron's street: fire station 15
  segments / 178 m (110 m straight), Hannah's 27 / 424 m, Summit Fuel 24 / 341 m, mall 22 / 249 m, S 38th east
  13 / 203 m; identical before and after the strike. Routes cross streets at crosswalks only, hence the detours.
Minimap: Hud.setMinimapPower(on); MapSystem switches the minimap off while the phone battery is at 0 and back on once
  it has charge. Other screens keep using setMinimapVisible; the minimap shows when both allow it.
Save and Continue: the waypoint is mirrored in SessionState map.wp ("<scene>|x,z") and restored on the map it was set
  on. SaveSlot.loadAndDelete calls PhoneManager.onLoaded(), which takes the saved battery and does not drain for the
  minutes the load skips (without it the restored week of minutes emptied the phone). Real test: Save and Quit
  (SaveSlot.saveAndQuit, the pause-menu function) after the strike, play stopped, new session in MainMenu, Continue
  clicked: battery 85 -> 84.9, fog 115 tiles -> 115, waypoint and its 15-segment route back, network dead, minutes
  kept; with the offline map: battery 100 -> 99.9, offline map still there, 0 fog tiles. The save slot is deleted on
  load as before.
Texts added (EN + FR): card.noPower; phone.dead now says "at a wall socket while the grid is up".
Kept check "post-strike map and phone" now also covers: mains lights on before / out after, wall charger dead after,
  a street-following route to another district, minimap off at 0 % and back with charge. All 20 saved checks pass.

45. RAID COOLDOWNS FOR EVERY REPEL; HOSPITAL BACKUP GENERATOR
================================================
Raid cooldowns (ShelterSim 1039 lines; audit fix): every repelled attack now sets the same quiet period,
  flags.deterredUntil = day + RATES.raidQuietRepelled (7): the real-time siege won (applySiege, as before), defend()
  when the armed traps stop the looters, defend() when the chosen defence works (barricade / negotiate / fight / hide)
  and looterAttack() when a guard is on duty and the shelter is armed (auto-repel). Before, the last three left the
  cooldown untouched, so a new attack could be rolled the very next day. A robbery or a breach keeps
  RATES.raidQuietRobbed (4). Both numbers now live in GameConfig tune("shelter").RATES. dailyTick still rolls no
  attack while day < deterredUntil. New API: raidQuietUntil().
Hospital backup generator (HospitalPower, 233 lines, new, on Game Managers in the city; system 19):
  Rule: mains feeds the whole hospital until the strike minute. From the strike on the basement diesel set carries the
    emergency circuit only: the 5 lights named "Ceiling Light (Emergency)" (ER waiting / triage, ER nurse station and
    bays, ambulance bay, ground-floor elevator hall, basement light by the elevator and the generator room), the 4
    hospital elevators and the medicine fridge. The other 14 ceiling lights (ward floor, pharmacy, OR, lab, lobby,
    basement corridors) go out with the grid. A light joins the circuit by its name, nothing else.
  Fuel: TUNE.hospital = { tankLitres = 400, startLitres = 360, burnLph = 5, jerryLitres = 20, lowHours = 12,
    spoilHours = 12, siphonKarma = -4, refuelKarma = 2 }. 360 L at the strike = 72 h; one jerrycan = 4 h. The tank is
    settled from the game clock (TimeManager.getElapsedMinutes) every time it is read, so it also drains while Aaron
    is on another map or in the shelter. Session keys: hosp.gen.l (litres), hosp.gen.t (minute of the last settle),
    hosp.gen.refueled / hosp.gen.siphoned (counts), hosp.fridge.warm (minutes without power), hosp.fridge.spoiled.
    They travel with the SessionState dump (Save and Continue).
  Panel: "Generator Panel" (box) + "Generator Panel Text" (WorldText) on top of the generator in the basement
    generator room, turned to the isometric camera: hours left in large digits, state and litres under them. Standby
    before the strike (pale blue), running (green), at or under lowHours (amber), "0 h / tank empty" (red). Refreshed
    once a second.
  Interaction: the "Generator" Interactable (ho_gen) is kind "generator" (prompt act.use); InteractionManager opens
    HospitalPower.openMenu() (ListPanel owner "hospgen", subtitle = state, litres, hours). Row 1: pour in one diesel
    jerrycan from Aaron's bag (+20 L; refused with none in the bag or when it would pass tankLitres). Row 2: siphon
    20 L into one diesel jerrycan in Aaron's bag (refused under 20 L or when the bag cannot take 17 kg / 22 L); the
    jerrycan reaches the shelter like any other carried item and ShelterSim counts diesel as generator fuel. Both
    work before the strike too. Karma (hidden): siphoning -4, refuelling +2, not witnessed by the group.
  Empty tank: every hospital light is off, the elevators answer card.noPower like the rest of the grid, the fridge
    warms. Pouring a jerrycan restarts the set at once (auto-start).
  Fridge (ho_fridge, medication storeroom): card status "cold" while powered, "no power for X h" without, and
    "contents spoiled" for good once it has been without power for spoilHours in total (hosp.fridge.spoiled).
  Wiring: GridPower (59 lines) leaves everything under "Interior - Hospital" to HospitalPower. Interactable
    (401 lines): objects whose locationId starts with "ho_" look up HospitalPower on Game Managers;
    elevatorDead() is false while HospitalPower.isOn(); getStatusText() returns the fridge / generator state.
    InteractionManager (299 lines): kind "generator" opens the menu.
  API: isOn, onGenerator, litres, hoursLeft, statusText, fridgeState, fridgeText, refuel, siphon, openMenu,
    isMenuOpen; for tests: litLights, emergencyLights, totalLights, panelLine, debugSetLitres.
Texts added (EN + FR, Localization 2394 lines): act.use, ho.gen.* (menu and results), ho.panel.* (panel),
  ho.fridge.* (fridge status).
Play runs (stepped clock, script calls, simulated E / Escape; interiors woken with GroundAudit.interiorsWake):
  raid cooldowns, Shelter scene, 8 / 8: robbery = day + 4; barricade repel = day + 7; armed guard auto-repel = day + 7.
    Not covered: the trap-stop branch of defend() (random), same assignment.
  hospital generator, city, 31 / 31: 19 lights found, 5 on the emergency circuit; before the strike 19 lit, 360 L,
    panel on standby, E opens the menu, Escape closes it; after the strike generator on, 5 lit, city mains 0 lit,
    litres falling at 5 L/h, elevator rides, fridge cold; pour +20 L and the jerrycan leaves the bag, no jerrycan =
    nothing, siphon -20 L and a jerrycan in the bag, under 20 L = refused; at 0 L no power, 0 lit, elevator out of
    service, fridge warm, 13 h later spoiled; refuel at 0 L = 5 lights back.
Kept checks: the draft is at its limit of 20 saved checks, so none was added; "post-strike map and phone" now also
  checks the hospital on its generator (onGenerator, 5 lit lights). All 20 pass.

46. GAS CUT: STOVE RUSH, DEAD HOME APPLIANCES, SHELTER MEALS NEED A HEAT SOURCE
================================================
Timeline (TensionManager 51 lines): the residential gas cut is Sept 20 (day 7) at 03:00, official story "major pipeline
  leak" (phone alert msg.8, news.7a, as before). New API hoursIntoCutDay(). The panic gauge numbers moved to GameConfig
  NUM: gasCutPanic = 10 at the cut, lootingPanic = 6 from 14:00 on top of it. Measured: 78.7 at 02:30 -> 88.9 at 03:12
  -> 98.2 at 14:30.
Stove rush (StoreManager 164 lines, config TUNE.gasRush):
  Rush items: stove, propane, charcoal, firewood (new item: "Firewood bundle", 9 kg, 20 L, $9, fuel 5).
  Before the cut these four no longer thin out with the week's shortage levels: full shelves, the normal panic price.
    Measured for a camping stove at Sound Hardware: $50.55 on Sept 14, $68.21 on Sept 19, 8 in stock both days.
  From the cut: every store's rush runs from its `from` hour for `hours`: gas station 03:00-09:00, supermarket and
    FreshWay 03:00-08:00, Sound Hardware 07:00 (opening) - 11:00. Shelf count = floor((base - bought) x (1 - progress)),
    0 for good once the rush is over. A store not listed (QuickStop) is emptied at the cut; back rooms keep the old
    shortage rule. Price of a rush item = normal price x priceStart (1.5) at the cut, rising to x priceEnd (3) as that
    store empties, and it stays there. Measured stove price: $112.73 at 03:12, $185.66 at 09:30, $227.58 at 11:30.
  Stock added so the three stores sell them: supermarket stove 3 / propane 18 / charcoal 16, FreshWay propane 30 /
    charcoal 30, gas station charcoal 12 / firewood 12 (propane 20 as before), hardware store firewood 20.
  Shop screen (ShopUI 231 lines): every row already shows "stock N"; during a rush the subtitle reads "Gas-cut rush: N
    stoves / fuel items left, shelves bare in ~H h", after it "sold out". Opening a store in its rush puts Aaron in the
    line first: StoreManager.queueUp skips queueMinutes (25) game minutes, plus argueMinutes (15) when an argument
    breaks out (argueChance 0.3); the info line says which. Stock keeps falling while he waits.
  API: isRushItem, sellsRush, rushProgress, rushActive, rushSoldOut, rushHoursLeft, rushLeft, queueUp, lastArgued;
    price(id, storeId) (storeId optional; ShelfView and ShopUI pass it).
  Queues (CrowdManager 803 lines): the three existing queue spots (gas station, FreshWay, Sound Hardware) also fill
    while their store's rush is active (9 people at day-7 panic). Every 4-8 s someone in a rush queue argues: a speech
    bubble from BarkLines civilians.rush (8 lines EN/FR). New API queueCount(name). Test mode switches the crowd off,
    so queues and bubbles only show with test mode off (F9).
  Signs (TensionDirector 121 lines): the hardware store's "sold out" banner now sits in "Gas Cut Signs/Hardware Sold
    Out" and goes up when StoreManager.rushSoldOut("hardware_store"), not at 03:00. Cafe sign and QuickStop note: at the cut.
Home effect:
  Interactable (408 lines) has a new property gasAppliance ("stove" | "heater") and API gasWorks(): true until the cut,
    false after. The card status reads "Gas stove: working / no gas since the cut" or "Gas heating: working / off".
    Set on 13 objects, at least one per home: Aaron's kitchen and the building boiler, Hannah's pantry shelf (kitchen)
    and furnace, the kitchens of hill houses 1, 3, 4, 5, 6, 7, 8 and the furnaces of houses 4 and 7.
  Cafes and restaurants: the city has one, the Harbor Cafe (closedOnGasCut = true, "CLOSED / NO GAS" sign). Any eatery
    added later only needs closedOnGasCut on its location Interactable. The biker bar stays open (drinks).
  Barks: lone walkers only talk about the gas (solo_gas, weighted x2) and the rush (solo_rush, 5 new lines) once the gas
    is really off; before this pass solo_gas could come up from Sept 16. The two older gossip lines about the gas are
    gated since section 47.
Shelter meals (ShelterSim 1069 lines, numbers in tune("shelter").RATES):
  Heat source of the day: "electric" while the shelter has power (generator running or battery), else "fuel" when the
    cooking-fuel pool is not empty, else "none". Fuel pool at move-in (recountFuel): propane x 3 only with a camping
    stove, charcoal x 6, firewood x 5 (units from GameConfig ITEMS.<id>.fuel).
  Electric: a hot meal draws cookElectric (0.1) of generator fuel or battery a day. Fuel: warming ready food burns
    warmFuel (0.2) a day; cooking raw food costs 1 (0.5 with a cook, 1.5 with nobody on the cook task), as before.
    Raw food can now be cooked on electric too.
  None: ready food is eaten cold, every living member loses coldFoodMorale (2) morale that day, raw food stays raw; log
    line sim.coldFood on the first cold day and every 7th. Dashboard line "Meals: hot (electric) / hot (stove or fire)
    / cold: no heat source". API: cookSource, coldDays, recountFuel; tests: debugSetPool.
  Measured (Hannah, morale set to 50 before each day): electric 54, fuel without power 51, cold 49; power 200 -> 198.9;
    fuel 6 -> 5.8 warming, 6 -> 4.5 cooking raw with nobody on cook; 2 firewood = 10, + 2 propane without stove = 10,
    + stove = 16, + 1 charcoal = 22.
Texts added (EN + FR, Localization 2409 lines): item.firewood, shop.rush, shop.rushOver, shop.rush.queue, shop.rush.argue,
  card.gas.stove.on/off, card.gas.heater.on/off, sim.coldFood, sim.dash.cook, sim.cook.electric/fuel/none.
Play runs: gas cut and rush in the city 25 / 25 (stepped clock, script calls, time skipped with TimeManager.skipMinutes);
  rush queues 5 / 5 with test mode off (no queue the night before, 9 at the gas station at 05:00, 9 at Sound Hardware at
  09:20, an argument bubble seen); shop screen in the rush seen; shelter meals 9 / 9. Found and fixed on the way: the
  rush did not reach the queues (StoreManager reference declared after start()).
Kept checks: still 20 (the limit), all pass; none added for this pass.

47. GOSSIP GATE, INDOOR FIRE AND CARBON MONOXIDE, VEST AS TORSO EQUIPMENT, COMPANION VESTS
================================================
(a) Gas gossip (BarkLines 171 lines): a line or a street conversation can carry a third field "gas"; pick() and pickConvo()
  skip it until TensionManager.isGasCut(). Tagged: civilians.gossip "They cut the gas in my building." and the CONV pair
  that opens with it. Measured over 120 draws each: 0 and 0 before the cut, 20 and 23 after.
(b) Indoor fire (ShelterSim 1118 lines, numbers in tune("shelter").RATES):
  The fuel pool keeps its solid part apart: pool.solid = charcoal + firewood units (recountFuel). Propane on the camping
    stove is used first and is clean. cookSource() now returns "electric" | "fuel" (propane) | "fire" (only charcoal or
    wood left) | "none".
  A day cooked or warmed on charcoal / wood is a fire day. Ventilated = the KAP pump works (pumpOn) or a vent was opened
    that day (openVent sets flags.ventDay). Unventilated fire day: air -fireAir (10), carbon monoxide level flags.co +1;
    any other day -1 (never under 0). co >= 1: headache, -coHeadacheMorale (2) per person, log sim.co.headache.
    co >= coCollapseDays (3): collapse, -coCollapseHp (20) health per person and day, log sim.co.collapse.
    API coLevel(). Dashboard meal line names the open fire and that it needs the vent or the pump.
  Reflex: on the first unventilated fire day the log shows reflex.charcoal ("never burn charcoal or wood indoors without
    ventilation") and the reflex card "co" is unlocked (Save "reflex_cards"). MainMenu (163 lines) has a 7th card
    "Fire indoors / never burn charcoal indoors", source CDC; it sits alone on a third row of the 3-wide grid.
  Measured (basement, 4 people, no power): propane day air 100 -> 92, Hannah's morale 50 -> 51, co 0; fire day air
    100 -> 82, morale 50 -> 49, co 1; third fire day in a row health 100 -> 81.5; vent opened or KAP pump: co 0.
(c) Vest as equipment:
  GameConfig: vest has equip = "torso", repair = false. NUM: vestRunFactor = 0.9, vestCrouchNoise = 1.5,
    companionVestShare = 0.6 (armorBulletShare 0.75 and armorMeleeShare 0.3 as before).
  Equipment (121 lines): new slot "torso". The session value "armor" (HUD armor bar, phone, shop, wardrobe) is now a mirror
    of the worn vest's durability dur.vest (0 with no vest on), kept in step by syncArmor(). API vestOn().
    visualSpec() draws the "Vest" part (dark shape on StandIn/Look and on the HUD doll) while the torso slot holds it.
  Combat (342 lines): B calls toggleVest(): puts the vest from the bag on, or takes the worn one off ("on" | "off" |
    "none"); it is no longer consumed for a flat 100. hurtAaron wears the worn vest through Equipment.wear: at 0 it
    breaks and leaves the bag. Shares unchanged: 75 % of a bullet, 30 % of a knife or club blow.
  PlayerController (246 lines): run speed x vestRunFactor and crouched footstep noise x vestCrouchNoise while worn
    (checked every 0.25 s). API vestWorn(), lastStepNoise().
  WardrobeUI: the vest is an ordinary equipment row (worn / condition); the old "armor" row is gone.
  Sources as before: police lockers (2), police armory, 5 police car trunks, road-trip police cars.
  Measured: 60 running frames 6.16 m without, 5.70 m with; crouched step noise 1.2 -> 1.8; armor 100 -> 70 on a
    40-point bullet (health -10), 70 -> 58 on a 40-point knife blow; off: the full 10 of a 10-point bullet; back on: 58;
    worn out: vest gone from the bag, slot empty.
  Companions: ShelterSim.giveVest(i) takes a vest from the stockroom (else a spare one in Aaron's bag, never the worn
    one) for member i; kept in the session as "vest.<name>" (armor points, 100 new). One per person, it stays with them.
    ShelterScreen (335 lines): in the group list (T) V gives one to the selected person; the row shows "vest".
    Effects: looterAttack() blows are cut by companionVestShare while points last; goSiege() writes the points as a 4th
    field of siege.defenders ("name:hp:armed:vest"); SiegeDirector (235 lines) hands them to the defender's Looter
    (609 lines: setArmor / getArmor, takeHit absorbs the share) and saves what is left. Measured in the Siege scene:
    Claire with a vest 90 -> 74 on a 40-point hit (armor 100 -> 76), Devon without 80 -> 40.
  Not covered: Diana and other followers outside the shelter and the siege cannot be given a vest yet.
Texts (EN + FR, Localization 2422 lines): armor.on (now with the armor value and the two drawbacks), armor.off, armor.picked,
  vest.tag, vest.hint, vest.give.ok/none/has/dead/aaron, reflex.charcoal, sim.co.headache, sim.co.collapse, sim.cook.fire.
Kept checks: still 20. Merged: "shops and civic buildings enterable" + "homes enterable and houses locked" ->
  "shops and homes enterable"; "sewer water infects without gear" + "sewers survive strike" -> "sewers infection and
  strike". New: "vest armor and gas-cut rush" (city) and "shelter raids meals fire and vests" (Shelter). All 20 pass.

48. OPEN AUDIT ITEM 1: LIVES-SAVED SCORE COUNTS EVERYONE AARON GOT THROUGH IT
================================================
Before: Debrief.livesSaved() = journey.saved, the group members who reached the triage center, shown as "x / group".
Now (Debrief, numbers in GameConfig TUNE.score = { bikers = 8, post = 1, ray = 1, warned = 1, radio = 2 }):
  livesSaved() = savedGroup() + savedOthers(). savedGroup() = journey.saved as before. savedOthersList() returns
  "label|count;..." for the people saved outside the group:
  - convinced contacts who prepare on their own. Before the shelter phase (shelter.total = 0, also the endings where
    Aaron never reaches a shelter: dead outside, jailed through the strike) every convinced person counts with their
    head count (PersuasionManager.members, + the child: "Hannah + Diana" 2, a convinced family 1-3). Once the shelter
    phase has begun they are group members and count there if they make it; only a convinced parent who stays at her
    post (Hannah at the ER, not fully persuaded) still counts outside, for `post`.
  - the Iron Ravens (convinced in PersuasionManager or the bikers_allies flag): `bikers`, they ride north (helpers).
  - Ray, met and not betrayed, when he is not in Aaron's shelter (his own bunker = the safe house): `ray`.
  - strangers warned in the street (crowd.warned): `warned` each.
  - the radio contact, once Aaron has closed a deal with them (session saved.radio, set by BarterUI.deal): `radio`.
  Interpretation of the owner's "(radio contact, safe house, helper)": the radio trading partner, Ray in his own bunker
  and Hannah at her hospital post, the allied Iron Ravens. No new contact roles were built.
  Summary line (deb.sum): "Lives saved: T (group G / N · others O) · shelter · days · average dose". The advice page adds
  "[+] Saved outside the group: <label count, ...>" (deb.others).
BarterUI: the deal moved into deal() -> "pick" | "no" | "fake" | "ok" (same rules); debugPick(side, id, n) for tests.
Texts (EN + FR): deb.sum (changed), deb.others, deb.atPost, deb.o.bikers / ray / warned / radio / stranger.
Play runs: city 12 / 12 (0 at start; Hannah 2; + family 5; + 4 warned 9; + Ravens 17; shelter phase 13; + group 5 = 18;
  + radio 20; + Ray 21; betrayed Ray 20; summary and ending card seen); Shelter barter 6 / 6 (no pick, too little, fair
  deal ok, saved.radio set, +2 in the score, goods arrive). Kept checks: "strike time rolled in window" + "WEA missile
  alert before strike" merged into "strike time and WEA alert"; new "lives saved score". 20 / 20 pass.

49. OPEN AUDIT ITEM 2: SECOND ARREST, THE "JAILED THROUGH THE STRIKE" ENDING TESTED END TO END
================================================
Flow (unchanged rule): suspicion at 100 = arrest. First arrest: PrecinctBooking sally port -> booking (property bag) ->
  holding cell, 24 h skipped -> release in the lobby, belongings back, suspicion restarts near 30. Second arrest
  (PersuasionManager.getArrests() >= 2, from the street in CrowdPersuasion.arrest or from a talk in TalkUI.arrest):
  EndingUI.show("jailed"), "Behind bars".
Tested end to end in play: first arrest (cell, release, flashlight returned), second arrest, ending card with its summary,
  epilogue page and advice page, "Main menu" (run reset: arrests 0, suspicion 0, nobody convinced, lives saved 0, no
  player left in the menu scene), "New game" -> Map1_Station on Sept 14 with objective 1/8 and no script error.
Found and changed:
  - the epilogue had no line for this ending (epi.custody existed but was never shown): Debrief.epilogue now opens with
    epi.jailed ("Arrested a second time, Aaron spent the strike in a cell.") for "jailed" and epi.custody for "custody".
  - Aaron stayed where he was arrested behind the ending card: PrecinctBooking.jail() now puts him in the holding cell
    and locks him (called by both arrest paths before the ending).
  - with item 1 the ending's score still credits the people he convinced ("group 0 / 1 · others n").
Noted, not changed: "New game" ignores clicks while the scene loader is still fading the menu in (about a second).
  The TalkUI arrest path was not driven in play (same two calls as the street path). The HUD still shows suspicion 100
  behind the ending card.
Kept checks: "arrest goes to cell" extended to "arrest cell then jailed ending" (second arrest, ending card, Aaron in
  the cell). 20 / 20 pass.

50. OPEN AUDIT ITEM 3: CIGARETTE PACKS AS THE BARTER CURRENCY AFTER THE STRIKE
================================================
Rule: after the strike every barter value is shown in packs of cigarettes; before it, in dollars as before.
BarterUI (all trades go through it: survivors at the shelter door, the radio contact, the Iron Ravens, and the two city
  traders harbor and vet):
  - struck() = a shelter trade, or the strike minute has passed in the city. packValue() = one pack on the scale in
    use: GameConfig TUNE.barter.packUnits (5) on the shelter's stock scale (water 20 L = 6, food day = 6, fuel day = 7,
    meds = 9, ammo = 12), the shop price of a pack (9) on the item scale.
  - every row shows "x.x packs" (priceText), the info line reads "You give: x.x packs of value · They want at least:
    y.y packs" (given rounded down, wanted rounded up), the subtitle adds "prices in cigarette packs".
  - cigarettes go at face value with every trader: exactly 1 pack, never doubled by a trader's needs, no panic factor.
    In the shelter one trade unit of "smoke" is one pack (2 pool units).
  - same trade rule as before (offer >= asked x greed x faction price factor), now through deal().
  API: rowPrice(id), rowPacks(id), infoLine(), pricesInPacks().
Road trip: the water trader's card now states his price in packs (trip.traderPrice): 1 pack for 6 L of water and a day
  of food; without cigarettes, a day of food (about 1 pack) for 5 L.
Not changed: shops still sell for dollars; after the strike they are shut or looted, so no dollar sale was found there,
  but nothing forbids one during opening hours.
Texts (EN + FR): bt.packs, bt.infoPacks, bt.ref, trip.traderPrice.
Play runs: city 6 / 6 (dollars before the strike, packs after, a pack = 1, batteries 9.8 packs); Shelter 8 / 8 (water
  1.2 packs, a pack = 1, 2 packs refused for a day of fuel, 3 accepted, 3 packs gone, fuel arrived; screen seen). The
  road trader's price line was not opened in play.
Kept checks: "lives saved score" extended to "lives saved score and pack prices"; two pack expectations added to
  "shelter raids meals fire and vests". 20 / 20 pass.

51. OPEN AUDIT ITEM 4: BODIES STAY, CAN BE DRAGGED, AND ALERT WHOEVER SEES THEM
================================================
Before: killing the night guard hid his body at once and skipped 10 game minutes ("you hide the body behind the
  dumpsters"); knocked-out or dead fighters lay where they fell and nobody reacted to them.
Now (BodyDrag, 198 lines, new; added to the Player at runtime by PlayerController.start, so it runs on every map; numbers in
  GameConfig TUNE.body = { grabRange = 1.7, speedMul = 0.4, noise = 7, seeRange = 12, seeAngle = 110, suspicion = 25,
  key = "k" }):
  Bodies = dead fighters (tag Enemy, Looter.isDead) and the night guard while he is down (knocked out, tied or dead).
    StealthGuard.takedown("kill") lays him down like the other takedowns and no longer hides him; a dead guard stays
    visible off duty too. TakedownUI no longer skips 10 minutes. New StealthGuard API: isDead(), bodyFound().
  Dragging: K within grabRange of a body grabs it, K again lets go (prompt "K: drag the body"). The body follows 0.9 m
    behind Aaron. PlayerController.setDrag(mul, noise): speed x speedMul, no running, every footstep at least `noise`
    loud (walking is 4.5, crouching 1.2). A knocked-out guard who wakes up is dropped.
  Discovery: twice a second, every living fighter (not Aaron's followers or the shelter's side, not surrendered or tied)
    and the night guard on duty check each body within seeRange, inside a seeAngle cone, with a clear line
    (Physics.LinecastHit from eye height). The first time one sees a body: Looter.alertTo(body position) and the same
    faction within 22 m is called; the night guard goes fully alert; once per body a toast "A body has been found!" and,
    before the strike, +suspicion with the police. Out of sight simply means no such view reaches the body.
  API: isDragging, toggle, nearBody, bodyCount, foundCount, visibleNow; test helper debugKillNearest.
Texts (EN + FR): body.prompt, body.dragging, body.dropped, body.found; grd.kill and grd.done.kill reworded.
Play runs (city, stepped clock, simulated K / Shift / W, script calls):
  killed guard is dead and his body stays visible; K grabs within reach; Shift + W for 90 frames moves Aaron 1.43 m
  (9.13 m when free), the body 0.9 m behind him, footstep noise 7; K drops; the body does not move while Aaron walks
  2.36 m away; a dead fighter nobody sees: 0 found; a living fighter 6 m away facing it: found, suspicion 0 -> 25.
  12 / 12 over the two runs (the first run's two failures were the test standing where the guard was not).
  Not exercised: a wall between watcher and body, the night guard as the one who finds a body, the kill choice through
  the takedown menu, other maps than the city.
Kept checks: "apartment door interaction" extended to "apartment door and body dragging". 20 / 20 pass ("evidence cage
  needs the key" was blocked once by a slow first second and passed when run again).

52. OPEN AUDIT ITEM 5: WEST WIND - DOOR CUE NEVER WRONG, GRASS / DUST DROP, FLAG OUTSIDE THE SHELTER
================================================
Door cue (FalloutWind.outingLine, 178 lines): before, without a weather kit, forecast or radio, the cue named one direction and
  in 30 % of the 90-minute windows it named the neighbouring one, so "SW" could read "W" (a false plume alarm) and "W"
  could read "NW". Now it names two neighbouring directions in clockwise order and the true one is always among them
  (observedSector(): the true direction first or second, half and half): "wind between E and SE right now (imprecise;
  outside, L: drop some grass)". Measured over 150 windows after the strike: 0 wrong, true direction first 74 times and
  second 76 times. sectorIsHonest() is kept for the saved check.
Grass / dust drop (WindCheck, 71 lines, new; added to the Player at runtime by PlayerController.start): L outside drops a
  pinch. FalloutWind.grassLine() gives the exact wind of the moment: "The grass and dust drift toward NW: the wind comes
  from SE.", plus "The Kitsap plume is coming your way." when the wind is from W or NW. A thin streak runs 3 m downwind
  from Aaron's hand for 2.5 s (a LineRenderer added at runtime, drawn with a material borrowed from his stand-in).
  One second between drops. API: drop, lastLine, drops, isDrifting.
Flag (WindFlag, 30 lines, new): "Wind Flag" objects (pole + orange cloth on a "Pivot") stand by the airlock door of the
  Outing scene (3, 0, -4.5) and by the shelter door of the Siege scene (4.5, 0, 8). The cloth points where the wind
  blows (FalloutWind.downwindYaw, 0 = north / +z) and sways 6 degrees. API: yaw, windFrom.
New FalloutWind API: dirNow, towardNow, downwindYaw, observedSector, sectorIsHonest, grassLine.
Texts (EN + FR): wind.obsSector, wind.grass, wind.grassWest (wind.obsNow is no longer used).
Play runs: city 5 / 5 (L drops, the streak drifts, 150 cue samples all honest, drift direction opposite the wind in all
  150); Outing 2 / 2 (flag yaw 315 = wind yaw 315 with wind from SE, grass line shown, flag and streak seen). The first
  streak was drawn pink (no material) and was fixed. Not exercised: a west-wind event (none fell in the 10 sampled days),
  the Siege scene flag.
Kept checks: four cue samples and the grass drop added to "post-strike map and phone".
```
