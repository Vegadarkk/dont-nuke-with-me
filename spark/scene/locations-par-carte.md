# Points d'interaction par carte (section 11 du GAME_SPEC)

Pas encore de coordonnées : voir README.md de ce dossier.

```text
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
```
