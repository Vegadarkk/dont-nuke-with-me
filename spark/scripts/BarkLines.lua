-- BarkLines: the text of every NPC bark (short speech bubble), in English and French, and the multi-line
-- conversations posted guards hold. Data only; Barks shows them. Voices come later (polish).
-- Writing rule (designer): short lines a real person would say in that moment, 3-6 variants per situation,
-- contractions and slang where they fit, never a line that narrates the AI state ("resuming patrol").
-- API: pick(faction, state, lang) -> text or "", exchangeCount(faction), exchangeLength(faction, i),
--   exchangeLine(faction, i, j, lang) -> "speaker|text" (speaker 1 or 2), exchangeClue(faction, i) -> flag or "",
--   ui(key, lang) -> text for prompts.
-- Factions: looters, bikers, police, guard (security), civilians, group (Aaron's people), action (gestures).
-- Talks to: nobody (read by Barks, GuardPost, Looter, StealthGuard, CrowdPersuasion, GroupBarks).
local L = {
  looters = {
    patrol = { { "Anything good in there?", "Y a un truc de bien là-dedans ?" }, { "Eyes open, alright?", "Ouvre l'œil, OK ?" }, { "Boss wants more gas. Always more gas.", "Le chef veut de l'essence. Toujours plus." }, { "Man, it's dead out here.", "Putain, c'est mort ici." }, { "My feet are killing me.", "J'ai mal aux pieds, sérieux." } },
    chat = { { "You hear those trucks last night?", "T'as entendu les camions cette nuit ?" }, { "Cops won't come down here. Not anymore.", "Les flics descendent plus ici. C'est fini." }, { "I'd kill for a hot meal.", "Je tuerais pour un repas chaud." }, { "Think the pharmacy's still got stuff?", "Tu crois qu'il reste des trucs à la pharmacie ?" } },
    suspicious = { { "Who's there?", "Qui est là ?" }, { "You hear that?", "T'as entendu ?" }, { "Something moved over there.", "Ça a bougé, là-bas." }, { "Hello? Don't be shy.", "Ohé ? Fais pas le timide." } },
    investigate = { { "Hang on, I'll go look.", "Attends, je vais voir." }, { "Come on out. I won't hurt you.", "Sors de là. Je te ferai rien." }, { "If that's you, Rico, it ain't funny.", "Si c'est toi, Rico, c'est pas drôle." } },
    giveup = { { "Just rats.", "Juste des rats." }, { "Nah, nothing.", "Non, rien." }, { "Wind, probably.", "Le vent, sûrement." }, { "I'm hearing things.", "J'entends des trucs, moi." } },
    alert = { { "Over here!", "Par ici !" }, { "There he is!", "Le voilà !" }, { "Get him!", "Chopez-le !" }, { "Hey! Stop right there!", "Hé ! Bouge plus !" } },
    reload = { { "Reloading, cover me!", "Je recharge, couvre-moi !" }, { "I'm out!", "J'ai plus rien !" }, { "Gimme a sec!", "Une seconde !" } },
    playerReload = { { "He's reloading! Go, go!", "Il recharge ! Vas-y, vas-y !" }, { "He's empty! Push!", "Il est à sec ! On pousse !" }, { "Now! He's reloading!", "Maintenant ! Il recharge !" } },
    hurt = { { "I'm hit! I'm hit!", "Je suis touché ! Touché !" }, { "Screw this, I'm out!", "Je me casse, j'en ai marre !" }, { "Back off, back off!", "Recule, recule !" } },
    surrender = { { "Okay! Okay! Don't shoot!", "OK ! OK ! Tire pas !" }, { "I'm done, man, I'm done!", "C'est bon, mec, j'arrête !" }, { "Easy! Gun's down!", "Doucement ! J'ai lâché mon flingue !" } },
    tied = { { "Come on, man...", "Allez, mec..." }, { "This is too tight.", "C'est trop serré." }, { "You can't just leave me here.", "Tu peux pas me laisser là." } },
    released = { { "Thanks. I'm gone.", "Merci. Je disparais." }, { "You won't see me again.", "Tu me reverras pas." }, { "Owe you one. I guess.", "Je t'en dois une. Je crois." } },
    search = { { "Spread out!", "Dispersez-vous !" }, { "Check behind the cars.", "Regardez derrière les bagnoles." }, { "He's still around, I know it.", "Il est encore là, je le sens." }, { "Look under everything!", "Fouillez partout !" } },
    lost = { { "Where'd he go?", "Il est passé où ?" }, { "Lost him.", "Je l'ai perdu." }, { "Damn it, he's gone.", "Merde, il a filé." } },
  },
  bikers = {
    patrol = { { "Nobody touches the bikes.", "Personne touche aux bécanes." }, { "Station's dry again.", "La station est encore à sec." }, { "Long night.", "Longue nuit." }, { "Ravens look after their own.", "Les Ravens s'occupent des leurs." } },
    chat = { { "More army trucks on the I-5.", "Encore des camions de l'armée sur la I-5." }, { "Prices at the store are insane.", "Les prix au magasin, c'est n'importe quoi." }, { "Prez says we ride north if it gets bad.", "Le prez dit qu'on monte au nord si ça tourne mal." }, { "My old lady wants to leave town.", "Ma copine veut quitter la ville." } },
    suspicious = { { "Who's creeping out there?", "Qui rôde là-bas ?" }, { "Hey. You hear something?", "Hé. T'entends un truc ?" }, { "Somebody's out there.", "Y a quelqu'un dehors." } },
    investigate = { { "Stay here, I'll look.", "Reste là, je regarde." }, { "Let me go see.", "J'y vais." }, { "Probably nothing. I'll check.", "Sûrement rien. Je vérifie." } },
    giveup = { { "Nobody. Forget it.", "Personne. Laisse tomber." }, { "Probably a cat.", "Sûrement un chat." }, { "Jumpy tonight, huh.", "On est nerveux ce soir, hein." } },
    alert = { { "Ravens! On me!", "Les Ravens ! Avec moi !" }, { "You picked the wrong bar, buddy!", "T'as choisi le mauvais bar, mon pote !" }, { "Get him!", "Choppe-le !" } },
    reload = { { "Reloading!", "Je recharge !" }, { "Cover me!", "Couvre-moi !" }, { "Out! I'm out!", "Vide ! J'suis vide !" } },
    playerReload = { { "He's reloading!", "Il recharge !" }, { "Go now!", "Maintenant !" }, { "He's dry! Move!", "Il est vide ! Bouge !" } },
    hurt = { { "I'm bleeding!", "Je pisse le sang !" }, { "Back off!", "On recule !" }, { "Son of a...!", "Fils de... !" } },
    surrender = { { "Alright! Alright! Don't shoot!", "C'est bon ! C'est bon ! Tire pas !" }, { "I'm out, man. Done.", "Je lâche, mec. Fini." }, { "Okay, you win!", "OK, t'as gagné !" } },
    tied = { { "The club's gonna hear about this.", "Le club va en entendre parler." }, { "Big mistake, pal.", "Grosse erreur, mon gars." }, { "You're dead when I get out.", "T'es mort quand je sors." } },
    released = { { "You're lucky, man.", "T'as de la chance, mec." }, { "Don't come back here.", "Reviens pas ici." }, { "We're square. For now.", "On est quittes. Pour l'instant." } },
    search = { { "Sweep the lot!", "Fouillez le parking !" }, { "Check the alley!", "Regardez la ruelle !" }, { "He's on foot, find him!", "Il est à pied, trouvez-le !" } },
    lost = { { "He's gone.", "Il a filé." }, { "Lost him.", "Perdu." }, { "Forget it. He'll be back.", "Laisse. Il reviendra." } },
  },
  police = {
    patrol = { { "Dispatch, all quiet on Pine.", "Central, R.A.S. sur Pine." }, { "Long shift tonight.", "Longue garde ce soir." }, { "Keep it moving, folks.", "On circule, s'il vous plaît." }, { "Coffee. I need coffee.", "Un café. Il me faut un café." }, { "Everybody's on edge tonight.", "Tout le monde est à cran ce soir." } },
    suspicious = { { "Sir? Hold up a sec.", "Monsieur ? Une seconde." }, { "Hey. You okay there?", "Hé. Ça va, vous ?" }, { "Hang on. What've you got there?", "Attendez. Vous avez quoi, là ?" } },
    alert = { { "Police! Stop!", "Police ! Stop !" }, { "Don't move!", "Ne bougez plus !" }, { "Hands where I can see 'em!", "Les mains bien en vue !" }, { "Stop right there!", "Arrêtez-vous !" } },
    arrest = { { "You're under arrest.", "Vous êtes en état d'arrestation." }, { "Turn around. Hands behind your back.", "Retournez-vous. Les mains dans le dos." }, { "You have the right to remain silent.", "Vous avez le droit de garder le silence." } },
    gunfire = { { "Shots fired! Shots fired!", "Coups de feu ! Coups de feu !" }, { "Dispatch, shots fired, need backup!", "Central, coups de feu, j'ai besoin de renfort !" }, { "Everybody down!", "Tout le monde à terre !" } },
    giveup = { { "Alright, nothing to see.", "Bon, y a rien." }, { "Probably kids again.", "Encore des gamins, sûrement." }, { "Dispatch, all quiet on Pine.", "Central, R.A.S. sur Pine." }, { "False alarm.", "Fausse alerte." } },
    search = { { "Suspect fled on foot!", "Le suspect a fui à pied !" }, { "Anyone see where he went?", "Quelqu'un a vu où il est parti ?" }, { "Dispatch, lost visual.", "Central, je l'ai perdu de vue." } },
  },
  guard = {
    patrol = { { "Another night shift...", "Encore une nuit de garde..." }, { "Doors locked. Good.", "Portes fermées. Bien." }, { "Two more hours. Two more hours.", "Encore deux heures. Deux heures." }, { "Cold in here tonight.", "Il fait froid ici ce soir." } },
    suspicious = { { "Huh? Someone there?", "Hein ? Il y a quelqu'un ?" }, { "Hello?", "Ohé ?" }, { "What was that?", "C'était quoi, ça ?" } },
    alert = { { "Hey! You! What're you doing?", "Hé ! Toi ! Qu'est-ce que tu fabriques ?" }, { "Stop right there!", "Bouge plus !" }, { "You can't be in here!", "T'as rien à faire ici !" } },
    giveup = { { "...Must've imagined it.", "... J'ai dû rêver." }, { "Pipes again.", "Encore la tuyauterie." }, { "Need more sleep.", "Faut que je dorme plus." } },
    caught = { { "Get out before I call the cops!", "Dégage avant que j'appelle les flics !" }, { "Out! Now!", "Dehors ! Tout de suite !" }, { "Don't let me see you here again.", "Que je te revoie pas ici." } },
  },
  civilians = {
    gossip = { { "Did you see the convoys on the I-5?", "T'as vu les convois sur la I-5 ?" }, { "They cut the gas in my building.", "Ils ont coupé le gaz dans mon immeuble.", "gas" }, { "My cousin says the base is on alert.", "Mon cousin dit que la base est en alerte." }, { "Gas went up a buck overnight.", "L'essence a pris un dollar en une nuit." }, { "What's with all the helicopters?", "C'est quoi tous ces hélicos ?" }, { "Nobody's answering at the base.", "Personne répond à la base." } },
    panic = { { "The stores are empty!", "Les magasins sont vides !" }, { "They're not telling us something.", "On nous cache un truc." }, { "I'm taking the kids to my mom's.", "J'emmène les gosses chez ma mère." }, { "This is how it starts, I swear.", "C'est comme ça que ça commence, j'te jure." } },
    shop = { { "Is there any water left?", "Il reste de l'eau ?" }, { "Line goes around the block!", "La queue fait le tour du pâté !" }, { "Quit pushing!", "Arrêtez de pousser !" }, { "Two cases max? Seriously?", "Deux packs max ? Sérieux ?" } },
    flee = { { "Gunshots! Run!", "Des coups de feu ! Courez !" }, { "Oh God, get down!", "Mon Dieu, à terre !" }, { "Somebody call 911!", "Appelez le 911 !" }, { "Move, move!", "Bougez, bougez !" } },
    -- SOLO lines, muttered alone, picked from live context (weather, time, story day, panic, gas cut, shelves, prices)
    solo_rain = { { "Great. Rain again.", "Génial. Encore la pluie." }, { "Should've brought an umbrella.", "J'aurais dû prendre un parapluie." }, { "Soaked. Totally soaked.", "Trempé. Complètement trempé." }, { "Seattle weather, man.", "Un vrai temps de Seattle." }, { "Ugh, my shoes...", "Pff, mes chaussures..." }, { "Raining cats and dogs out here.", "Purée, il pleut comme vache qui pisse..." } },
    solo_clear = { { "Nice day for once.", "Il fait beau, pour une fois." }, { "Sun's out. Weird.", "Du soleil. Bizarre." }, { "Finally, some sun.", "Enfin un peu de soleil." }, { "Should go to the park later.", "Faudrait que j'aille au parc plus tard." } },
    solo_night = { { "God, I'm tired.", "Bon sang, je suis crevé." }, { "Gotta get to bed.", "Faut que j'aille me coucher." }, { "Who's still out at this hour...", "Qui traîne encore à cette heure-ci..." }, { "Should've taken a cab.", "J'aurais dû prendre un taxi." }, { "Another night shift. Yay.", "Encore une nuit de boulot. Youpi." } },
    solo_morning = { { "Need coffee. Now.", "Il me faut un café. Tout de suite." }, { "Late again. Great.", "Encore en retard. Super." }, { "Too early for this.", "Trop tôt pour ça." }, { "Bus better be on time.", "Le bus a intérêt à être à l'heure." } },
    solo_army = { { "Weird, all these army trucks. Nobody said anything about an exercise.", "Bizarre, tous ces camions militaires. Personne n'a parlé d'un exercice." }, { "Another convoy? What's going on?", "Encore un convoi ? Qu'est-ce qui se passe ?" }, { "Since when do helicopters fly this low?", "Depuis quand les hélicos volent aussi bas ?" }, { "Base must be up to something.", "La base prépare un truc, c'est sûr." }, { "Third convoy today. Huh.", "Troisième convoi aujourd'hui. Tiens." } },
    solo_panic = { { "I gotta get out of here.", "Faut que je me tire d'ici." }, { "Where are my keys, where are my keys...", "Où sont mes clés, où sont mes clés..." }, { "This is bad. This is really bad.", "C'est grave. C'est vraiment grave." }, { "Mom's not picking up...", "Maman répond pas..." }, { "Okay. Breathe. Just breathe.", "OK. Respire. Respire." } },
    -- the stove rush after the gas cut: arguments in the queues (CrowdManager), and what lone walkers mutter about it
    rush = { { "Two canisters each! That's the rule!", "Deux cartouches par personne ! C'est la règle !" }, { "Hey, no cutting the line!", "Hé, on ne double pas !" }, { "I was here before you!", "J'étais là avant vous !" }, { "Forty bucks for charcoal? Are you kidding me?", "Quarante dollars le charbon ? Vous vous foutez de moi ?" }, { "They're out of stoves. I heard him say it.", "Y a plus de réchauds. Je l'ai entendu le dire." }, { "My kids haven't had a hot meal since yesterday.", "Mes gosses n'ont rien mangé de chaud depuis hier." }, { "Leave some propane for the rest of us!", "Laissez du propane pour les autres !" }, { "Back off, man. Back off.", "Recule, mec. Recule." } },
    solo_rush = { { "No stove, no propane, nothing. Three stores.", "Pas de réchaud, pas de propane, rien. Trois magasins." }, { "Should've bought that camping stove last week.", "J'aurais dû acheter ce réchaud la semaine dernière." }, { "A pipeline leak. Sure. Citywide.", "Une fuite de pipeline. Bien sûr. Dans toute la ville." }, { "Cold beans for dinner, I guess.", "Haricots froids ce soir, j'imagine." }, { "Cafe's closed. No gas, no coffee.", "Le café est fermé. Pas de gaz, pas de café." } },
    solo_gas = { { "Still no gas at my place.", "Toujours pas de gaz chez moi." }, { "Cold shower again. Thanks, city.", "Encore une douche froide. Merci la ville." }, { "How long are they gonna cut the gas?", "Ils vont couper le gaz combien de temps ?" }, { "Can't even cook dinner.", "Même pas moyen de faire à manger." } },
    solo_shelves = { { "Empty. The whole aisle, empty.", "Vide. Tout le rayon, vide." }, { "No water anywhere.", "Plus d'eau nulle part." }, { "Three stores and no batteries.", "Trois magasins et pas une pile." }, { "Who buys forty cans of beans?", "Qui achète quarante boîtes de haricots ?" } },
    solo_prices = { { "Eight bucks for water? Come on.", "Huit dollars l'eau ? Sérieux." }, { "Prices are insane.", "Les prix sont délirants." }, { "Gas doubled. Doubled!", "L'essence a doublé. Doublé !" }, { "Can't afford anything anymore.", "J'peux plus rien me payer." } },
  },
  group = {
    hunger = { { "When do we eat?", "On mange quand ?" }, { "My stomach won't shut up.", "Mon ventre arrête pas de gargouiller." }, { "I'd kill for a pizza.", "Je tuerais pour une pizza." }, { "Beans again? Great.", "Encore des haricots ? Génial." } },
    cold = { { "I can't feel my feet.", "Je sens plus mes pieds." }, { "It's freezing down here.", "On se les gèle ici." }, { "Anybody got another blanket?", "Quelqu'un a une autre couverture ?" }, { "My hands are numb.", "J'ai les mains engourdies." } },
    fear = { { "What if it's not over?", "Et si c'était pas fini ?" }, { "Did you hear that? Upstairs?", "T'as entendu ? En haut ?" }, { "I keep thinking about the people out there.", "Je pense sans arrêt aux gens dehors." }, { "How long can we stay down here?", "On peut tenir combien de temps ici ?" } },
    calm = { { "We're gonna make it. Right?", "On va s'en sortir. Hein ?" }, { "Thanks for getting us here.", "Merci de nous avoir amenés ici." }, { "Could be worse. Could be up there.", "Ça pourrait être pire. On pourrait être là-haut." } },
  },
  action = {
    smoke = { { "Gimme a sec, I need this.", "Deux secondes, j'en ai besoin." }, { "Last one. Swear to God.", "La dernière. Je te jure." }, { "Anybody got a light?", "Quelqu'un a du feu ?" } },
    drink = { { "Ugh. Warm beer.", "Beurk. Bière tiède." }, { "Don't tell the boss.", "Le dis pas au chef." }, { "Cheers to nothing.", "À la nôtre. Enfin, à rien." } },
    weapon = { { "Still jams. Piece of junk.", "Il s'enraye encore. Quelle merde." }, { "Safety's on. I think.", "La sécurité est mise. Je crois." }, { "Need to clean this thing.", "Faut que je nettoie ce truc." } },
    relieve = { { "Gotta take a leak. Back in five.", "Je vais pisser. Je reviens." }, { "Hold the fort, nature calls.", "Tiens le fort, j'ai une envie." }, { "Two minutes. Don't touch my stuff.", "Deux minutes. Touche pas à mes affaires." } },
    back = { { "Okay, I'm back.", "C'est bon, je suis là." }, { "Miss me?", "Je t'ai manqué ?" }, { "Anything happen?", "Il s'est passé un truc ?" } },
  },
}
-- posted-guard conversations: { clue flag or "", { speaker, en, fr }, ... }
local EX = {
  bikers = {
    { "overheard_convoy", { 1, "Convoy's rolling on the 16 at three.", "Le convoi passe sur la 16 à trois heures." }, { 2, "Navy trucks? Headed to Bremerton?", "Des camions de la Navy ? Vers Bremerton ?" }, { 1, "Yeah. Whole base is packing up.", "Ouais. Toute la base fait ses valises." }, { 2, "That's no drill, man.", "C'est pas un exercice, mec." } },
    { "", { 1, "Diesel's seven bucks now.", "Le diesel est à sept dollars." }, { 2, "Kill the bar lights. Save the gen.", "Éteins le bar. Garde le groupe." }, { 1, "Prez won't like it.", "Le prez va pas aimer." } },
    { "overheard_stash", { 1, "Boss stashed rifles at the laundromat.", "Le chef a planqué des fusils à la laverie." }, { 2, "Back room? Behind the dryers?", "L'arrière-salle ? Derrière les séchoirs ?" }, { 1, "Keep your mouth shut about it.", "Tu fermes ta gueule là-dessus." } },
  },
  looters = {
    { "", { 1, "How much'd we get?", "On a pris combien ?" }, { 2, "Not enough. Pharmacy's next.", "Pas assez. La pharmacie, après." }, { 1, "Cops still there?", "Les flics y sont encore ?" }, { 2, "Not for long.", "Plus pour longtemps." } },
    { "overheard_bunker", { 1, "Heard there's a bunker up on the hill.", "Paraît qu'il y a un bunker sur la colline." }, { 2, "Behind the old pumping station?", "Derrière la vieille station de pompage ?" }, { 1, "Yeah. Steel door. Bring a crowbar.", "Ouais. Porte en acier. Amène un pied-de-biche." } },
  },
}
-- two-person street conversations: { { en, fr } (first speaker), { en, fr } (reply) }
local CONV = {
  { { "Did you see the convoys on the I-5?", "T'as vu les convois sur la I-5 ?" }, { "Yeah. Nobody's saying why.", "Ouais. Personne dit pourquoi." } },
  { { "My cousin says the base is on alert.", "Mon cousin dit que la base est en alerte." }, { "Your cousin says a lot of things.", "Ton cousin dit beaucoup de trucs." } },
  { { "They cut the gas in my building.", "Ils ont coupé le gaz dans mon immeuble.", "gas" }, { "Ours too. Since yesterday.", "Chez nous aussi. Depuis hier." } },
  { { "Gas went up a buck overnight.", "L'essence a pris un dollar en une nuit." }, { "I filled up just in case.", "J'ai fait le plein, au cas où." } },
  { { "What's with all the helicopters?", "C'est quoi tous ces hélicos ?" }, { "Probably just training.", "Sûrement un entraînement." } },
  { { "You going to the game Sunday?", "Tu vas au match dimanche ?" }, { "If it's not cancelled.", "S'il est pas annulé." } },
  { { "Nobody's answering at the base.", "Personne répond à la base." }, { "That's not normal, right?", "C'est pas normal, hein ?" } },
}
local lastConv = 0
-- lines and conversations tagged "gas" (a third field) are only said once the residential gas is really cut
local tenBL = nil
local function gasCut()
  if tenBL == nil then local s0 = go.Find("GameSession_Live"); tenBL = s0 and s0:GetComponent("TensionManager") or false end
  return tenBL and tenBL.isGasCut()
end
-- pickConvo(lang) -> "first|reply"
function pickConvo(lang)
  local i = math.random(1, #CONV)
  if i == lastConv then i = i % #CONV + 1 end
  if CONV[i][1][3] == "gas" and not gasCut() then i = i % #CONV + 1 end
  lastConv = i
  local k = if lang == "en" then 1 else 2
  return CONV[i][1][k] .. "|" .. CONV[i][2][k]
end
-- lone walkers on a phone call (NpcPhone): the caller opens with a CONV first line, then hangs up with one of these
local PHONE_CLOSE = {
  { "Okay. I'll call you back.", "Ok. Je te rappelle." },
  { "I gotta go. Love you.", "Je dois y aller. Je t'embrasse." },
  { "Just... be careful, okay?", "Fais... fais attention, d'accord ?" },
  { "Text me when you know more.", "Envoie-moi un texto quand t'en sais plus." },
  { "Hello? You're breaking up.", "Allô ? Ça coupe." },
}
local lastClose = 0
-- pickPhone(lang) -> closing line of a phone call
function pickPhone(lang)
  local i = math.random(1, #PHONE_CLOSE)
  if i == lastClose then i = i % #PHONE_CLOSE + 1 end
  lastClose = i
  return PHONE_CLOSE[i][if lang == "en" then 1 else 2]
end
local UI = {
  surrenderPrompt = { "E: tie up   F: let go", "E : ligoter   F : relâcher" },
  needTape = { "You need tape or rope to tie him up.", "Il faut du ruban ou une corde pour le ligoter." },
  surrendered = { "hands up", "mains en l'air" },
  tiedUp = { "tied up", "ligoté" },
  overheard = { "Overheard: ", "Entendu : " },
}
local last = {}
local function idx(lang) return if lang == "en" then 1 else 2 end
function pick(faction, state, lang)
  local f = L[faction] or L.looters
  local list = f[state]
  if not list or #list == 0 then return "" end
  local key = faction .. "." .. state
  local i = math.random(1, #list)
  if #list > 1 and i == last[key] then i = i % #list + 1 end
  if #list > 1 and list[i][3] == "gas" and not gasCut() then i = i % #list + 1 end
  last[key] = i
  return list[i][idx(lang)]
end
function has(faction, state) local f = L[faction]; return f ~= nil and f[state] ~= nil end
function exchangeCount(faction) local e = EX[faction]; return if e then #e else 0 end
function exchangeLength(faction, i) local e = EX[faction] and EX[faction][i]; return if e then #e - 1 else 0 end
function exchangeLine(faction, i, j, lang) local e = EX[faction] and EX[faction][i]; local l = e and e[j + 1]; if not l then return "" end; return tostring(l[1]) .. "|" .. l[idx(lang) + 1] end
function exchangeClue(faction, i) local e = EX[faction] and EX[faction][i]; return if e then e[1] else "" end
function ui(key, lang) local u = UI[key]; return if u then u[idx(lang)] else key end
