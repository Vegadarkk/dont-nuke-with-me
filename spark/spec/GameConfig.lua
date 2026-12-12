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
  sm_walkin_key = { name = "Walk-in cooler key", w = 0.05, v = 0.05, price = 0, cat = "tools" },
  hosp_keycard = { name = "Hospital staff keycard", w = 0.02, v = 0.02, price = 0, cat = "tools" },
  captain_office_key = { name = "Fire captain office key", w = 0.05, v = 0.05, price = 0, cat = "tools" },
  fire_truck_key = { name = "Fire engine key", w = 0.05, v = 0.05, price = 0, cat = "tools" },
  key_sedan     = { name = "Sedan key (House 1)", w = 0.05, v = 0.05, price = 0, cat = "tools" },
  pickgun       = { name = "Pick gun (locksmith)", w = 0.4, v = 0.5, price = 480, cat = "tools" },
  gun_safe_key  = { name = "Gun safe key", w = 0.05, v = 0.05, price = 0, cat = "tools" },
  teller_key    = { name = "Teller drawer key", w = 0.05, v = 0.05, price = 0, cat = "tools" },
  key_pickup    = { name = "1970s pickup key (House 7)", w = 0.05, v = 0.05, price = 0, cat = "tools" },
  key_van       = { name = "Van key (pawned)", w = 0.05, v = 0.05, price = 0, cat = "tools" },
  key_ray_truck = { name = "Ray's pickup key", w = 0.05, v = 0.05, price = 0, cat = "tools" },
  key_bike      = { name = "Motorbike key (Iron Ravens)", w = 0.05, v = 0.05, price = 0, cat = "tools" },
  key_mall_sedan = { name = "Sedan key (left in the ignition)", w = 0.05, v = 0.05, price = 0, cat = "tools" },
  iv_fluids = { name = "IV fluid bag", w = 1.0, v = 1.2, price = 0, cat = "meds" },
  fuse_30a = { name = "Cartridge fuse 30 A", w = 0.05, v = 0.05, price = 0, cat = "tools" },
  fuse_20a = { name = "Cartridge fuse 20 A", w = 0.05, v = 0.05, price = 0, cat = "tools" },
  fuse_15a = { name = "Cartridge fuse 15 A", w = 0.05, v = 0.05, price = 0, cat = "tools" },
  fuse_60a = { name = "Cartridge fuse 60 A", w = 0.06, v = 0.05, price = 0, cat = "tools" },
  sat_phone = { name = "Satellite phone", w = 0.4, v = 0.3, price = 0, cat = "tools" },
  mikko_notebook = { name = "Mikko's notebook", w = 0.2, v = 0.2, price = 0, cat = "tools" },
  road_flare = { name = "Road flare", w = 0.2, v = 0.3, price = 4, cat = "tools" },
  plywood_sheet = { name = "Plywood sheet", w = 12, v = 30, price = 25, cat = "build" },
  sandbag = { name = "Sandbag (filled)", w = 15, v = 12, price = 4, cat = "build" },
  -- secret bunker preparation
  seedlings    = { name = "Vegetable seedlings, tray", w = 3, v = 12, price = 24, cat = "farm" },
  seeds        = { name = "Seed packets (lettuce, beans, radish)", w = 0.2, v = 0.3, price = 12, cat = "farm" },
  potting_soil = { name = "Potting soil, 25 L", w = 12, v = 25, price = 9, cat = "farm" },
  chlorine_tabs = { name = "Chlorine tablets (water)", w = 0.3, v = 0.3, price = 14, cat = "water" },
  engine_oil   = { name = "Engine oil, 5 L", w = 4.5, v = 5, price = 32, cat = "vehicle" },
  car_battery  = { name = "Car battery", w = 18, v = 9, price = 159, cat = "vehicle" },
  car_fuse_relay = { name = "Car fuses & relays kit", w = 0.4, v = 0.3, price = 35, cat = "vehicle" },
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
  hardware_store= { "solar_charger:4", "plywood_sheet:20", "sandbag:40", "weather_kit:4", "waders:3", "rubber_boots:5", "oilskin:4", "work_gloves:8", "gas_mask:2", "repair_kit:6", "manhole_hook:4", "rat_trap:8", "blanket:10", "tarp:10", "rope:10", "empty_container:20", "seedlings:6", "seeds:20", "potting_soil:15", "chlorine_tabs:10", "stove:8", "propane:40", "charcoal:20", "firewood:20", "flashlight:15", "crank_radio:10", "water_filter:10", "plastic_tape:20", "shovel:10", "lumber:12", "generator:3", "batteries:20" },
  gas_station   = { "gasoline:30", "diesel:20", "engine_oil:10", "car_battery:3", "car_fuse_relay:4", "propane:20", "charcoal:12", "firewood:12", "water_pack:10" },
  gun_shop      = { "helmet:3", "pistol:6", "shotgun:4", "ammo:40", "gun_oil:10" },
  locksmith     = { "pickgun:1" },   -- Keystone Lock & Key counter; refused from TUNE.locks.sellUntilDay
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
  -- a worn vest (torso slot): run speed x vestRunFactor, crouched footstep noise x vestCrouchNoise; a vest given to a
  -- companion takes companionVestShare of each hit
  vestRunFactor = 0.9, vestCrouchNoise = 1.5, companionVestShare = 0.6,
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
  wellSealPF = 10,            -- protection factor added by each sealed basement window well (Hannah's house)
  breakinPoliceChance = 0.5,  -- forcing a private door with the crowbar before the strike: a neighbour calls the police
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
      -- meals: a hot meal needs a heat source: electric while the shelter has power (cookElectric units of generator fuel or
      -- battery a day), else stove / fire fuel (warmFuel units a day to warm ready food; cooking raw food costs more, see
      -- ShelterSim). No heat source = cold food only: -coldFoodMorale per person and day; raw food cannot be eaten
      warmFuel = 0.2, cookElectric = 0.1, coldFoodMorale = 2,
      -- charcoal or firewood burned inside with neither the KAP pump running nor a vent opened that day: -fireAir air, and
      -- carbon monoxide builds up (+1 a day, -1 on a day without it): headache from 1 (-coHeadacheMorale per person),
      -- collapse from coCollapseDays (-coCollapseHp health per person and day)
      fireAir = 10, coHeadacheMorale = 2, coCollapseDays = 3, coCollapseHp = 20,
      maxDays = 60,
      -- air without a working KAP pump: -airLoss per occupant per day x airMul by shelter; below airHeadache
      -- headaches (-1 morale) and tasks x airSlow; below airHurt everyone loses airHurtHp health a day
      airLoss = 2, airMul = { ray_bunker = 0.5, garden_bunker = 0.5, valve_vault = 0.5, basement = 1, cave = 0.7 },
      airHeadache = 40, airHurt = 20, airHurtHp = 2, airSlow = 1.15,
      -- vent opened for ventMinutes: +ventGain air; outside rate >= ventHighRate mSv/h -> dose = rate x ventExposure per hour
      ventGain = 25, ventMinutes = 60, ventHighRate = 10, ventExposure = 0.05,
      retinaTaskMul = 1.25,    -- retinal burn: task duration x1.25
      -- hydroponics: grow days to reach each stage (days with power and water), water L/day, food per harvest, regrow
      hydro = { leafy = 7, flowering = 14, ripe = 21, water = 2, yield = 12, regrow = 7 },
      -- refugees taken in: each carries water/food/meds in {min, max}; illChance of a chronic condition (daily meds);
      -- turning them away costs everyone refuseMorale
      refugee = { water = { 5, 15 }, food = { 1, 3 }, meds = { 0, 2 }, illChance = 0.25, refuseMorale = 3 },
      -- a body: airlock smell = 1 + days / airlockSmellEvery (morale a day), disease from airlockDiseaseDay, gone at
      -- airlockDays; outside: morale, looters x outsideLooterMul for outsideDays; vehicle: minutes outside, morale;
      -- burn: fuel, hours outside, smoke seen burnSmokeDays (looters x burnLooterMul, refugees x2); Diana: told -tellMorale,
      -- hidden: found with hideFind a day (hideFindSmell with a smell) -> -foundMorale
      body = { airlockSmellEvery = 3, airlockDiseaseDay = 7, airlockDays = 21, outsideMorale = 10, outsideLooterMul = 1.5,
        outsideDays = 10, vehicleMinutes = 20, vehicleMorale = 8, burnFuel = 2, burnHours = 1, burnSmokeDays = 3,
        burnLooterMul = 2, burnMorale = 10, tellMorale = 15, hideFind = 0.15, hideFindSmell = 0.4, foundMorale = 30 },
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
  -- street crowd (CrowdPersuasion): where walkers go by hour, shop rush on the last day / in panic, gunfire
  crowd = {
    shops = { { -33, -32.6 }, { -16, -32.6 }, { 16, -32.6 }, { -63, -32.6 }, { -76, -32.6 }, { 37.4, -32.6 }, { -20, 11.9 }, { -95, -68.6 }, { -67, -68.6 }, { -81, -68.6 }, { -11, -149.1 }, { 13, -149.1 } },
    work = { { 16, 11.9 }, { 32.2, 11.9 }, { 42, -68.8 }, { -93, -32.6 } },
    homes = { { -37, 11.9 }, { -140, -150 }, { -152, -168 }, { -128, -176 } },
    rushMinutesLeft = 1627,   -- from Sept 20 00:00 (day 7) to the strike
    rushPanic = 70, rushShopShare = 0.7, shopWaitMin = 15, shopWaitMax = 40,
    gunfireFleeRadius = 30, fleeSeconds = 6, fleeSpeed = 3.6, policeGunfireRadius = 45, policeInvestigateSeconds = 20,
    panicWalkMul = 1.3, gossipEvery = 5,
  },
  -- sewers (SewerSim.dailyTick): per-day effects of living in the tunnels
  -- Mikko's vault chain (VaultPower, MikkoRoom, MikkoCall): switchboard, safe code, helicopter
  mikko = {
    shockDamage = 20,             -- touching live wires (source running, main switch not opened + tested)
    fuseNeed = { 30, 20, 15 },    -- amps per holder F1..F3, as on the wiring diagram
    safeCode = "2947",            -- valve tags circled in the logbook, in the order of the Kitsap branch
    heliDay = 15,                 -- first day after the strike flights are allowed
    seats = 5,                    -- helicopter capacity
    crew = { "Aaron", "Diana", "Hannah", "Claire Bennett", "Devon" },   -- the only group Mikko takes
    defendSeconds = 180,          -- hold the landing zone this long
    waveEvery = 45,               -- seconds between attacker waves at the landing zone
    waveSize = 2,
    lzRadius = 14,                -- stay this close to the flare or the clock stops
  },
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
-- locks (InteractionManager, DrawerView, PadlockView, Vehicle): a pick takes pickMin..pickMax s (fixed per lock), quiet
-- (pickNoise radius once), stopped if seen within seenRange (police before the strike also add seenSuspicion); the crowbar
-- takes forceSeconds, noise forceNoise every 0.8 s and forceEndNoise at the end; the locksmith stops selling the pick
-- gun from day sellUntilDay (panic)
TUNE.locks = { pickMin = 5, pickMax = 8, forceSeconds = 4, pickNoise = 1.5, forceNoise = 15, forceEndNoise = 20,
  seenRange = 12, seenSuspicion = 20, sellUntilDay = 5 }
-- drivable vehicles (Vehicle.vtype): tank L, use L/100 km, noise radius (m, every second while driving), trunk kg / L,
-- EMP fate after the strike (ok | emp | dead | risk: emp with vehicleRules.empRisk, else dead), top speed m/s, half length m
TUNE.vehicles = {
  pickup70 = { name = "1970s pickup", tank = 75, use = 30, noise = 20, trunkW = 600, trunkV = 900, emp = "ok", maxSpeed = 12, half = 2.3 },
  sedan    = { name = "Modern sedan", tank = 50, use = 8, noise = 9, trunkW = 300, trunkV = 420, emp = "risk", maxSpeed = 14, half = 2.2 },
  van      = { name = "Van", tank = 70, use = 13, noise = 13, trunkW = 900, trunkV = 2500, emp = "emp", maxSpeed = 11, half = 2.3 },
  bike     = { name = "Motorbike", tank = 15, use = 5, noise = 16, trunkW = 20, trunkV = 35, emp = "emp", maxSpeed = 16, half = 0.9 },
}
-- keys in the ignition (chance per run), litres in a gasoline jerrycan; theft before the strike: a cop within copRange
-- = wanted 1 + copSuspicion; the owner at home/work within ownerRange = ownerSuspicion and the car is reported stolen
TUNE.vehicleRules = { empRisk = 0.7, ignitionChance = 0.3, gasLitres = 20,
  theft = { copRange = 15, ownerRange = 30, ownerSuspicion = 30, copSuspicion = 20 } }
-- street details (GutterRain, NpcPhone). rain: on/off = WeatherManager rain level that starts / stops the running
-- gutters (hysteresis); range m around Aaron; at most maxActive drains run (nearest first); stripLength = half length
-- (m) of the water strip each side of the grate; rippleSpeed m/s; splashRate particles/s at full rain; blockedDrain =
-- Drain_NN index whose water pools; puddle grows over puddleGrowSec s of full rain, dries in puddleDrySec s, from
-- puddleMin to puddleMax m. phone: chance a lone walker owns a phone; callChance per chatter turn; call length callSec
-- s; closing line at secondLineAt s; arm raise/lower raiseSec s; downAngle = shoulder angle (deg) with the arm down
TUNE.street = {
  rain = { on = 0.25, off = 0.15, range = 25, maxActive = 3, stripLength = 4, rippleSpeed = 1.1, splashRate = 30,
    blockedDrain = 1, puddleGrowSec = 120, puddleDrySec = 300, puddleMin = 0.3, puddleMax = 2.2 },
  phone = { chance = 0.45, callChance = 0.6, callSec = 6, secondLineAt = 3.5, raiseSec = 0.3, downAngle = 150 },
}
-- phone charging away from the wall charger (PhoneManager), in % per game hour: shelterPerHour while the shelter has
-- power (generator running or battery bank); solarPerHour with a solar charger in Aaron's bag, outdoors between
-- solarFrom and solarTo o'clock, times the weather's daylight factor; crankPerHour with a hand-crank radio in the bag
-- while the phone is closed. Solar and crank are net of the phone's own drain.
TUNE.phone = { shelterPerHour = 40, solarPerHour = 18, solarFrom = 8, solarTo = 18, crankPerHour = 6 }
-- hospital backup generator (HospitalPower): the basement diesel set carries the emergency circuit (ER lights, elevators,
-- medicine fridge) from the strike on. tankLitres = capacity, startLitres = in the tank at the strike, burnLph = litres
-- per game hour, jerryLitres = moved per jerrycan poured in or siphoned out, lowHours = the panel turns amber at or below,
-- spoilHours = hours without power before the fridge contents are lost; karma for siphoning / refuelling (0 = none)
TUNE.hospital = { tankLitres = 400, startLitres = 360, burnLph = 5, jerryLitres = 20, lowHours = 12, spoilHours = 12,
  siphonKarma = -4, refuelKarma = 2 }
-- the stove rush after the residential gas cut (StoreManager, ShopUI, CrowdManager). items = what people fight over (these
-- do not thin out with the week's shortage before the cut: a stove bought before the cut is the calm, cheap option).
-- stores: the rush starts at `from` o'clock on the cut day (the cut itself for 24 h stores, the opening hour otherwise)
-- and the shelves are bare `hours` later; a store not listed is emptied at once; back rooms are not touched.
-- price: x priceStart from the cut, rising to x priceEnd when the store's shelves are bare. Shopping during a store's rush
-- costs queueMinutes in the line, plus argueMinutes when an argument breaks out (argueChance).
-- lives saved outside Aaron's group (Debrief.savedOthersList): head counts. bikers = the Iron Ravens who ride north when
-- convinced or allied; post = a convinced parent who stays at her post (Hannah at the ER); ray = Ray in his own bunker;
-- warned = per stranger warned in the street; radio = the radio contact once Aaron has traded with them
-- barter after the strike (BarterUI): a pack of cigarettes is the reference currency. packUnits = what one pack is
-- worth on the shelter's stock scale (water 20 L = 6, food day = 6, fuel day = 7, meds = 9, ammo = 12 ...)
-- bodies (BodyDrag): grabRange m to grab one, speedMul while dragging (no running), noise = footstep noise radius while
-- dragging, seeRange / seeAngle = how far and how wide a living guard or fighter spots a body, suspicion = police
-- suspicion when one is found before the strike, key = the drag key
TUNE.body = { grabRange = 1.7, speedMul = 0.4, noise = 7, seeRange = 12, seeAngle = 110, suspicion = 25, key = "k" }
TUNE.barter = { packUnits = 5 }
TUNE.score = { bikers = 8, post = 1, ray = 1, warned = 1, radio = 2 }
TUNE.gasRush = {
  items = { stove = true, propane = true, charcoal = true, firewood = true },
  stores = { hardware_store = { from = 7, hours = 4 }, gas_station = { from = 3, hours = 6 },
    supermarket = { from = 3, hours = 5 }, freshway = { from = 3, hours = 5 } },
  priceStart = 1.5, priceEnd = 3, queueMinutes = 25, argueChance = 0.3, argueMinutes = 15,
}
function tune(section) return TUNE[section] end
function num(key) return NUM[key] end
