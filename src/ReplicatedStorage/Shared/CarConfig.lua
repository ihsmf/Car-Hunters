local C = Color3.fromRGB
local PartConfig = require(script.Parent.PartConfig)
local EconomyConfig = require(script.Parent.EconomyConfig)

local CarConfig = {}

CarConfig.RarityOrder = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" }
CarConfig.Rarities = {
	Common = { index = 1, color = C(176, 184, 196), soft = C(232, 235, 240) },
	Uncommon = { index = 2, color = C(76, 201, 128), soft = C(214, 245, 226) },
	Rare = { index = 3, color = C(72, 152, 255), soft = C(214, 232, 255) },
	Epic = { index = 4, color = C(255, 77, 109), soft = C(255, 220, 226) },
	Legendary = { index = 5, color = C(255, 176, 32), soft = C(255, 238, 200) },
	-- v27: prism = animated rainbow effects (aura, reveal shine, exhaust); color = the static fallback
	Mythic = { index = 6, color = C(200, 80, 255), soft = C(240, 220, 255), prism = true },
}

CarConfig.MaxLevel = 10
CarConfig.IncomeGrowth = 0.25
CarConfig.IncomeMult = 32.5 -- v19: cars earn 2.5x more than v18 (progress felt too slow); v25: x10 ("pennies"), all money x10
CarConfig.ValueMultiplier = 1000 -- v25: x10 with IncomeMult; v19: worth / sell / upgrade 2.5x too, so upgrades keep their payback
CarConfig.UpgradeCostBase = 0.5
CarConfig.UpgradeCostGrowth = 1.35
-- v22: rarer cars earn proportionally more (base income in the list x this); value / upgrade / sell scale with it
-- v24: Epic 2.2 -> 2.4, Legendary 3 -> 3.5 (late game lost permanent tuning; late costs re-tuned with tools/econ_sim.py)
CarConfig.RarityIncomeMult = { Common = 1, Uncommon = 1.3, Rare = 1.7, Epic = 2.4, Legendary = 3.5, Mythic = 5 }

-- Fictional parody cars: inspired by familiar body styles, no real names, logos or badges.
local list = {
	{ id = "furd_fiasta", name = "Zippa Pebble", rarity = "Common", style = "compact", income = 2, body = C(40, 110, 220), accent = C(30, 30, 36), tag = "Small car, big dreams." },
	{ id = "dodje_caravon", name = "Roomster Van", rarity = "Common", style = "van", income = 3, body = C(150, 30, 40), accent = C(30, 30, 36), tag = "Seats the whole crew." },
	{ id = "furd_f150", name = "Haulmax Ranger", rarity = "Common", style = "pickup", income = 4, body = C(190, 196, 204), accent = C(30, 30, 36), tag = "Hauls anything, anywhere." },
	{ id = "awdi_a4", name = "Orbis Quad", rarity = "Common", style = "sedan", income = 5, body = C(196, 200, 206), accent = C(30, 30, 36), tag = "Four doors of pure order." },
	{ id = "bmv_m3", name = "Kestrel K3", rarity = "Uncommon", style = "sedan", income = 8, body = C(30, 90, 190), accent = C(20, 20, 24), tag = "Blinkers sold separately." },
	{ id = "mursides_e", name = "Stellar Executive", rarity = "Uncommon", style = "sedan", income = 10, body = C(20, 20, 24), accent = C(200, 200, 210), tag = "The boss has arrived." },
	{ id = "tezla_model3", name = "Voltara Three", rarity = "Uncommon", style = "sedan", income = 12, body = C(236, 238, 242), accent = C(20, 20, 24), tag = "Silent, smooth, electric." },
	{ id = "jagwar_xe", name = "Panthera XE", rarity = "Uncommon", style = "sedan", income = 15, body = C(16, 70, 50), accent = C(200, 200, 210), tag = "Purrs on every corner." },
	{ id = "furd_mustank", name = "Stallion Fury", rarity = "Rare", style = "muscle", income = 25, body = C(210, 40, 36), accent = C(240, 240, 240), spoiler = true, tag = "Wild horse on wheels." },
	{ id = "dodje_chalenjer", name = "Brawler Duel", rarity = "Rare", style = "muscle", income = 32, body = C(255, 120, 20), accent = C(20, 20, 24), tag = "Burnouts before breakfast." },
	{ id = "ranje_rover", name = "Summit Rover", rarity = "Rare", style = "suv", income = 40, body = C(232, 232, 228), accent = C(20, 20, 24), tag = "Royalty rides high." },
	{ id = "bmv_m4", name = "Kestrel K4", rarity = "Rare", style = "sport", income = 50, body = C(120, 190, 60), accent = C(20, 20, 24), spoiler = true, tag = "Lives at the rev limiter." },
	{ id = "mursides_g", name = "Stellar G-Brick", rarity = "Epic", style = "suv", income = 100, body = C(24, 26, 28), accent = C(200, 200, 210), tag = "A brick that outruns you." },
	{ id = "awdi_r8", name = "Orbis R-Blade", rarity = "Epic", style = "supercar", income = 125, body = C(200, 204, 210), accent = C(20, 20, 24), chrome = true, tag = "Engine behind, world ahead." },
	{ id = "jagwar_ftype", name = "Panthera F-Prowl", rarity = "Epic", style = "sport", income = 150, body = C(150, 20, 30), accent = C(20, 20, 24), tag = "Long hood, loud roar." },
	{ id = "mazeratti_gt", name = "Tridente GranVia", rarity = "Epic", style = "sport", income = 200, body = C(20, 40, 90), accent = C(200, 200, 210), tag = "Opera on four wheels." },
	{ id = "lamborgini_hurakan", name = "Taurio Tempest", rarity = "Legendary", style = "supercar", income = 500, body = C(120, 220, 40), accent = C(20, 20, 24), neon = C(120, 255, 60), tag = "A storm with number plates." },
	{ id = "tezla_cybertrak", name = "Voltara Wedge", rarity = "Legendary", style = "pickup", income = 650, body = C(176, 180, 186), accent = C(20, 20, 24), chrome = true, tag = "Low-poly from the future." },
	{ id = "mazeratti_mc20", name = "Tridente MC-Twenty", rarity = "Legendary", style = "supercar", income = 800, body = C(240, 240, 236), accent = C(30, 60, 160), neon = C(110, 150, 255), tag = "Carbon, thunder, style." },
	{ id = "lamborgini_aventadoor", name = "Taurio Scissor", rarity = "Legendary", style = "proto", income = 1000, body = C(255, 150, 10), accent = C(20, 20, 24), neon = C(255, 190, 40), spoiler = true, tag = "The final hunt." },
	-- ---- wave 2
	{ id = "fiat_500", name = "Bambino Cinque", rarity = "Common", style = "compact", income = 2, body = C(150, 220, 190), accent = C(240, 240, 240), tag = "Espresso-sized." },
	{ id = "mini_kooper", name = "Pocket Rocket", rarity = "Common", style = "compact", income = 3, body = C(200, 30, 40), accent = C(240, 240, 240), tag = "Go-kart with a roof." },
	{ id = "volksvagen_gulf", name = "Peoples Hatch GT", rarity = "Common", style = "compact", income = 4, body = C(236, 236, 236), accent = C(200, 30, 30), tag = "The hot hatch original." },
	{ id = "hunda_civik", name = "Kazemo Civic-R", rarity = "Common", style = "sedan", income = 5, body = C(250, 250, 250), accent = C(200, 30, 30), spoiler = true, tag = "VTEC just kicked in." },
	{ id = "jeap_rangler", name = "Trailhound Wrangle", rarity = "Uncommon", style = "suv", income = 9, body = C(250, 190, 20), accent = C(20, 20, 24), tag = "Roads are optional." },
	{ id = "mazta_miyata", name = "Breezer Miyo", rarity = "Uncommon", style = "sport", income = 11, body = C(220, 30, 30), accent = C(20, 20, 24), tag = "The answer is always Miyata." },
	{ id = "subaroo_wrx", name = "Pleiad Rally-X", rarity = "Uncommon", style = "sedan", income = 13, body = C(20, 70, 180), accent = C(220, 180, 60), spoiler = true, tag = "Born on gravel." },
	{ id = "chevy_kamaro", name = "Thunder Kamo", rarity = "Uncommon", style = "muscle", income = 14, body = C(255, 200, 0), accent = C(20, 20, 24), tag = "Loud, proud and yellow." },
	{ id = "toyoda_supera", name = "Sakura Supreme", rarity = "Rare", style = "sport", income = 28, body = C(255, 110, 20), accent = C(20, 20, 24), spoiler = true, tag = "Ten-second legend." },
	{ id = "chevy_korvette", name = "Thunder Corsair", rarity = "Rare", style = "sport", income = 36, body = C(210, 20, 30), accent = C(20, 20, 24), tag = "American thunder." },
	{ id = "nisan_gtr", name = "Raijin GT-Arr", rarity = "Rare", style = "sport", income = 45, body = C(236, 236, 240), accent = C(20, 20, 24), spoiler = true, tag = "They call it the monster." },
	{ id = "porshe_911", name = "Swabia Nine", rarity = "Rare", style = "sport", income = 48, body = C(255, 200, 0), accent = C(20, 20, 24), tag = "Engine in the trunk. On purpose." },
	{ id = "bentli_kontinental", name = "Regent Continental", rarity = "Epic", style = "sport", income = 110, body = C(110, 16, 30), accent = C(200, 200, 210), tag = "A mansion that does 200." },
	{ id = "rolz_fantom", name = "Royal Phantasm", rarity = "Epic", style = "sedan", income = 140, body = C(240, 236, 222), accent = C(200, 200, 210), chrome = false, tag = "Quiet money." },
	{ id = "maklaren_p1", name = "Orbital P-One", rarity = "Epic", style = "supercar", income = 170, body = C(0, 150, 200), accent = C(20, 20, 24), spoiler = true, tag = "Built in a wind tunnel." },
	{ id = "ferarri_488", name = "Cavallo 488", rarity = "Epic", style = "supercar", income = 190, body = C(220, 16, 20), accent = C(20, 20, 24), tag = "Red goes faster." },
	{ id = "ferarri_laferarri", name = "Cavallo LaGrande", rarity = "Legendary", style = "proto", income = 600, body = C(190, 0, 16), accent = C(20, 20, 24), neon = C(255, 60, 40), tag = "The The-Car." },
	{ id = "pagany_wyra", name = "Zephyr Wind", rarity = "Legendary", style = "proto", income = 750, body = C(120, 140, 165), accent = C(20, 20, 24), chrome = true, tag = "Art that breaks the wind." },
	{ id = "konigseg_agera", name = "Nordik Ager", rarity = "Legendary", style = "proto", income = 900, body = C(244, 244, 244), accent = C(20, 20, 24), neon = C(60, 160, 255), spoiler = true, tag = "The ghost of speed." },
	{ id = "bugati_shiron", name = "Etoile Shiro", rarity = "Legendary", style = "proto", income = 1200, body = C(20, 70, 180), accent = C(20, 20, 24), neon = C(60, 140, 255), tag = "The king of top speed." },
	-- ---- wave 3 (v8): 8 more per rarity
	{ id = "hunda_jazzy", name = "Kazemo Jazzy", rarity = "Common", style = "compact", income = 2, body = C(240, 120, 40), accent = C(30, 30, 36), tag = "Fits a fridge, somehow." },
	{ id = "toyoda_korolla", name = "Sakura Corolline", rarity = "Common", style = "sedan", income = 3, body = C(170, 176, 186), accent = C(30, 30, 36), tag = "Runs forever, never complains." },
	{ id = "nisan_mikra", name = "Raijin Micro", rarity = "Common", style = "compact", income = 2, body = C(250, 200, 210), accent = C(30, 30, 36), tag = "Parks in a shoebox." },
	{ id = "kia_soal", name = "Boxy Soul", rarity = "Common", style = "compact", income = 3, body = C(110, 200, 80), accent = C(30, 30, 36), tag = "A toaster with attitude." },
	{ id = "hyunday_elantro", name = "Hanaro Elanza", rarity = "Common", style = "sedan", income = 4, body = C(30, 60, 120), accent = C(200, 200, 210), tag = "Sensible shoes on wheels." },
	{ id = "skodda_oktavia", name = "Vlasta Octavo", rarity = "Common", style = "sedan", income = 4, body = C(40, 120, 90), accent = C(200, 200, 210), tag = "Room for everything." },
	{ id = "shevy_spork", name = "Thunder Spork", rarity = "Common", style = "compact", income = 2, body = C(80, 200, 220), accent = C(30, 30, 36), tag = "Tiny, cheerful, loud horn." },
	{ id = "volvoo_240", name = "Viking Two-Forty", rarity = "Common", style = "sedan", income = 5, body = C(120, 30, 40), accent = C(200, 200, 210), tag = "A brick of pure safety." },
	{ id = "toyoda_takoma", name = "Sakura Trailhauler", rarity = "Uncommon", style = "pickup", income = 9, body = C(200, 170, 110), accent = C(30, 30, 36), tag = "Mud is a lifestyle." },
	{ id = "furd_brongo", name = "Stallion Bronc", rarity = "Uncommon", style = "suv", income = 11, body = C(60, 140, 200), accent = C(20, 20, 24), tag = "Doors off, fun on." },
	{ id = "hunda_akkord", name = "Kazemo Accordo", rarity = "Uncommon", style = "sedan", income = 10, body = C(236, 236, 240), accent = C(20, 20, 24), tag = "Quietly perfect." },
	{ id = "volksvagen_bitle", name = "Peoples Bug", rarity = "Uncommon", style = "compact", income = 8, body = C(250, 220, 60), accent = C(240, 240, 240), tag = "Round, happy, unstoppable." },
	{ id = "awdi_tt", name = "Orbis Tee-Two", rarity = "Uncommon", style = "sport", income = 13, body = C(200, 204, 210), accent = C(20, 20, 24), tag = "Bauhaus on four wheels." },
	{ id = "lexxus_is", name = "Luxor I-Ess", rarity = "Uncommon", style = "sedan", income = 12, body = C(20, 20, 24), accent = C(200, 200, 210), tag = "Silk gloves, sharp claws." },
	{ id = "dodje_ramm", name = "Brawler Ram", rarity = "Uncommon", style = "pickup", income = 14, body = C(150, 20, 30), accent = C(200, 200, 210), tag = "Built like a battering ram." },
	{ id = "mitsubishy_evo", name = "Tristar Evo", rarity = "Uncommon", style = "sedan", income = 15, body = C(30, 30, 36), accent = C(220, 180, 60), spoiler = true, tag = "Rally stage in a suit." },
	{ id = "nisan_350z", name = "Raijin Three-Fifty", rarity = "Rare", style = "sport", income = 26, body = C(255, 170, 30), accent = C(20, 20, 24), tag = "Sideways is the right way." },
	{ id = "bmv_x5", name = "Kestrel X5", rarity = "Rare", style = "suv", income = 30, body = C(30, 40, 60), accent = C(200, 200, 210), tag = "School run, autobahn speed." },
	{ id = "kadillak_eskalade", name = "Monarch Escalator", rarity = "Rare", style = "suv", income = 38, body = C(20, 20, 24), accent = C(200, 200, 210), tag = "Arrives before it arrives." },
	{ id = "toyoda_landkruiser", name = "Sakura Landroamer", rarity = "Rare", style = "suv", income = 34, body = C(230, 226, 216), accent = C(20, 20, 24), tag = "Crosses deserts for fun." },
	{ id = "shelbi_kobra", name = "Serpent Striker", rarity = "Rare", style = "muscle", income = 44, body = C(30, 60, 160), accent = C(240, 240, 240), tag = "Two stripes, zero chill." },
	{ id = "pontiak_firebyrd", name = "Phoenix Blazebird", rarity = "Rare", style = "muscle", income = 40, body = C(20, 20, 24), accent = C(220, 180, 60), tag = "Eagle on the hood, fire in the heart." },
	{ id = "porshe_kayen", name = "Swabia Kayo", rarity = "Rare", style = "suv", income = 46, body = C(150, 156, 166), accent = C(20, 20, 24), tag = "The sports car that does groceries." },
	{ id = "mursides_amg", name = "Stellar Apex GT", rarity = "Rare", style = "sport", income = 50, body = C(110, 200, 60), accent = C(20, 20, 24), tag = "Green hell certified." },
	{ id = "astin_db11", name = "Albion DB-Eleven", rarity = "Epic", style = "sport", income = 120, body = C(30, 80, 60), accent = C(200, 200, 210), tag = "Licence to cruise." },
	{ id = "lamborgini_uroos", name = "Taurio Bull-X", rarity = "Epic", style = "suv", income = 160, body = C(255, 200, 0), accent = C(20, 20, 24), tag = "A bull that seats five." },
	{ id = "ferarri_romma", name = "Cavallo Romana", rarity = "Epic", style = "sport", income = 150, body = C(220, 30, 30), accent = C(20, 20, 24), tag = "La dolce vita, 600 hp." },
	{ id = "porshe_taykun", name = "Swabia Taikon", rarity = "Epic", style = "sport", income = 130, body = C(40, 120, 200), accent = C(20, 20, 24), tag = "Silent rocket." },
	{ id = "maklaren_720", name = "Orbital Seven-Twenty", rarity = "Epic", style = "supercar", income = 185, body = C(255, 120, 20), accent = C(20, 20, 24), tag = "Eyes like a predator." },
	{ id = "awdi_rs6", name = "Orbis Rocket Wagon", rarity = "Epic", style = "sedan", income = 115, body = C(110, 116, 124), accent = C(20, 20, 24), tag = "The fastest estate in town." },
	{ id = "bentli_bentaiga", name = "Regent Bentora", rarity = "Epic", style = "suv", income = 145, body = C(60, 20, 30), accent = C(200, 200, 210), tag = "A lounge on stilts." },
	{ id = "mursides_maibah", name = "Stellar Majesty", rarity = "Epic", style = "sedan", income = 175, body = C(20, 20, 24), accent = C(240, 240, 240), chrome = true, tag = "Champagne in the back." },
	{ id = "bugati_veiron", name = "Etoile Vayron", rarity = "Legendary", style = "proto", income = 700, body = C(30, 30, 90), accent = C(200, 200, 210), neon = C(80, 120, 255), tag = "The original hyper." },
	{ id = "konigseg_jesko", name = "Nordik Yesko", rarity = "Legendary", style = "proto", income = 1100, body = C(240, 240, 240), accent = C(20, 20, 24), neon = C(255, 80, 60), spoiler = true, tag = "Wing bigger than your ego." },
	{ id = "ferarri_sf90", name = "Cavallo SF-Ninety", rarity = "Legendary", style = "supercar", income = 850, body = C(220, 16, 20), accent = C(20, 20, 24), neon = C(255, 60, 40), tag = "Hybrid fury." },
	{ id = "lamborgini_sian", name = "Taurio Sianne", rarity = "Legendary", style = "proto", income = 950, body = C(200, 190, 60), accent = C(20, 20, 24), neon = C(255, 220, 60), tag = "Lightning in a bottle." },
	{ id = "maklaren_senna", name = "Orbital Sennara", rarity = "Legendary", style = "proto", income = 1000, body = C(255, 240, 240), accent = C(220, 30, 30), neon = C(255, 80, 80), spoiler = true, tag = "Track first, road maybe." },
	{ id = "astin_valkyry", name = "Albion Valkyra", rarity = "Legendary", style = "proto", income = 1300, body = C(30, 90, 70), accent = C(20, 20, 24), neon = C(90, 255, 180), tag = "A fighter jet with plates." },
	{ id = "pagany_huayrar", name = "Zephyr Storm", rarity = "Legendary", style = "proto", income = 1150, body = C(40, 40, 44), accent = C(220, 180, 60), chrome = true, neon = C(255, 200, 80), tag = "Carbon art at 850 hp." },
	{ id = "rimak_nevara", name = "Volta Nevra", rarity = "Legendary", style = "supercar", income = 1250, body = C(80, 90, 110), accent = C(20, 20, 24), neon = C(80, 220, 255), tag = "Electric thunder." },
	-- ---- wave 4: 4 more per rarity (100 cars)
	{ id = "toyoda_priuz", name = "Sakura Pious", rarity = "Common", style = "compact", income = 2, body = C(200, 210, 220), accent = C(30, 30, 36), tag = "Saves the planet at 40 mph." },
	{ id = "hunda_odysee", name = "Kazemo Odessa", rarity = "Common", style = "van", income = 3, body = C(110, 116, 126), accent = C(30, 30, 36), tag = "Soccer practice, full send." },
	{ id = "furd_fokus", name = "Zippa Focal", rarity = "Common", style = "compact", income = 4, body = C(220, 120, 30), accent = C(30, 30, 36), tag = "Sharp, sensible, secretly fun." },
	{ id = "toyoda_kamry", name = "Sakura Calmry", rarity = "Common", style = "sedan", income = 5, body = C(150, 20, 30), accent = C(200, 200, 210), tag = "Calm in every lane." },
	{ id = "toyoda_rav4", name = "Sakura Ravine", rarity = "Uncommon", style = "suv", income = 9, body = C(90, 120, 90), accent = C(30, 30, 36), tag = "Weekend trail, weekday mall." },
	{ id = "furd_eksplorer", name = "Haulmax Trekker", rarity = "Uncommon", style = "suv", income = 11, body = C(30, 40, 60), accent = C(200, 200, 210), tag = "Maps are for quitters." },
	{ id = "hunda_s2000", name = "Kazemo S-Twin", rarity = "Uncommon", style = "sport", income = 12, body = C(240, 200, 20), accent = C(20, 20, 24), tag = "Nine thousand rpm of joy." },
	{ id = "kia_stingar", name = "Boxy Stinga", rarity = "Uncommon", style = "sedan", income = 14, body = C(200, 30, 30), accent = C(20, 20, 24), tag = "Bites harder than it looks." },
	{ id = "dodje_chardjer", name = "Brawler Charja", rarity = "Rare", style = "muscle", income = 27, body = C(20, 20, 24), accent = C(200, 200, 210), tag = "Four doors, zero manners." },
	{ id = "mazta_rx7", name = "Breezer Rotary-7", rarity = "Rare", style = "sport", income = 35, body = C(220, 20, 30), accent = C(20, 20, 24), spoiler = true, tag = "Brap brap goes the triangle." },
	{ id = "nisan_skylain", name = "Raijin Skyrunner", rarity = "Rare", style = "sport", income = 42, body = C(40, 90, 200), accent = C(20, 20, 24), spoiler = true, tag = "Street legend, midnight runs." },
	{ id = "hunda_nsx", name = "Kazemo N-Ess-X", rarity = "Rare", style = "sport", income = 49, body = C(236, 236, 240), accent = C(20, 20, 24), tag = "Tuned by a racing legend." },
	{ id = "mursides_sls", name = "Stellar Gullwing", rarity = "Epic", style = "sport", income = 110, body = C(200, 204, 210), accent = C(20, 20, 24), chrome = true, tag = "Doors that wave hello." },
	{ id = "lexxus_lfa", name = "Luxor El-Fa", rarity = "Epic", style = "supercar", income = 145, body = C(240, 240, 244), accent = C(20, 20, 24), tag = "Sounds like a choir of angels." },
	{ id = "dodje_vipur", name = "Brawler Venom", rarity = "Epic", style = "sport", income = 170, body = C(30, 60, 160), accent = C(240, 240, 240), tag = "Ten cylinders of bad mood." },
	{ id = "ferarri_f40", name = "Cavallo F-Forty", rarity = "Epic", style = "supercar", income = 195, body = C(220, 16, 20), accent = C(20, 20, 24), spoiler = true, tag = "Turbo lag, then chaos." },
	{ id = "porshe_918", name = "Swabia Nine-Eighteen", rarity = "Legendary", style = "proto", income = 600, body = C(220, 224, 230), accent = C(20, 20, 24), neon = C(120, 255, 120), tag = "Hybrid with a racing soul." },
	{ id = "ferarri_enzo", name = "Cavallo Enzio", rarity = "Legendary", style = "proto", income = 900, body = C(200, 10, 20), accent = C(20, 20, 24), neon = C(255, 60, 40), tag = "Named after the boss himself." },
	{ id = "lamborgini_revuelto", name = "Taurio Revolto", rarity = "Legendary", style = "supercar", income = 1100, body = C(255, 120, 0), accent = C(20, 20, 24), neon = C(255, 170, 40), tag = "A bull with a battery." },
	{ id = "konigseg_regera", name = "Nordik Regal", rarity = "Legendary", style = "proto", income = 1300, body = C(30, 30, 34), accent = C(220, 180, 60), neon = C(255, 210, 90), tag = "One gear. All the speed." },
	-- ---- v27: Mythic (20 hypercars and concepts; huge throws and boss districts only)
	{ id = "lotos_evija", name = "Lumen Eviya", rarity = "Mythic", style = "proto", income = 2000, body = C(30, 34, 40), accent = C(255, 220, 40), neon = C(255, 230, 80), tag = "Two thousand horses, zero noise." },
	{ id = "czinjer_21c", name = "Forgia Twenty-One", rarity = "Mythic", style = "proto", income = 2100, body = C(60, 64, 70), accent = C(255, 90, 20), neon = C(255, 120, 40), tag = "Printed, not built." },
	{ id = "ssc_tuatarra", name = "Saltflat Tuatarra", rarity = "Mythic", style = "proto", income = 2200, body = C(240, 240, 244), accent = C(20, 20, 24), neon = C(80, 200, 255), tag = "Fastest lizard on the salt." },
	{ id = "ferarri_daytona_sp3", name = "Cavallo Daytonna", rarity = "Mythic", style = "supercar", income = 2300, body = C(200, 10, 20), accent = C(20, 20, 24), neon = C(255, 70, 50), tag = "A 24-hour race in one car." },
	{ id = "gordon_t50", name = "Murrow Fan-Fifty", rarity = "Mythic", style = "supercar", income = 2400, body = C(0, 110, 120), accent = C(20, 20, 24), neon = C(60, 255, 230), tag = "A fan that sucks it to the road." },
	{ id = "maklaren_speedtayl", name = "Orbital Longtail", rarity = "Mythic", style = "proto", income = 2500, body = C(200, 210, 225), accent = C(20, 20, 24), neon = C(120, 180, 255), tag = "Three seats, one very long tail." },
	{ id = "rimak_konsept1", name = "Volta Concept Uno", rarity = "Mythic", style = "proto", income = 2550, body = C(20, 120, 200), accent = C(20, 20, 24), neon = C(80, 220, 255), tag = "The first spark of a legend." },
	{ id = "lamborgini_tsentenario", name = "Taurio Centenaro", rarity = "Mythic", style = "proto", income = 2650, body = C(30, 30, 34), accent = C(255, 210, 0), neon = C(255, 220, 40), tag = "A birthday cake with 770 hp." },
	{ id = "bugati_diwo", name = "Etoile Divino", rarity = "Mythic", style = "proto", income = 2750, body = C(110, 150, 170), accent = C(20, 20, 24), neon = C(120, 220, 255), tag = "Corners like a goddess." },
	{ id = "henessy_venom_f5", name = "Hexley Tornado F5", rarity = "Mythic", style = "proto", income = 2850, body = C(255, 140, 0), accent = C(20, 20, 24), neon = C(255, 170, 40), tag = "Named after the biggest storm." },
	{ id = "konigseg_cc850", name = "Nordik CC-Eight-Fifty", rarity = "Mythic", style = "proto", income = 2950, body = C(230, 230, 226), accent = C(200, 30, 30), neon = C(255, 80, 80), tag = "A manual gearbox from the future." },
	{ id = "ferarri_fxxk", name = "Cavallo FX-Track", rarity = "Mythic", style = "proto", income = 3050, body = C(20, 20, 24), accent = C(220, 16, 20), spoiler = true, neon = C(255, 50, 30), tag = "Too wild for public roads." },
	{ id = "pagany_zonda_r", name = "Zephyr Zondar", rarity = "Mythic", style = "proto", income = 3150, body = C(40, 42, 46), accent = C(220, 30, 30), spoiler = true, neon = C(255, 60, 60), tag = "A screaming V12 with no rules." },
	{ id = "mursides_amg_won", name = "Stellar Project Won", rarity = "Mythic", style = "proto", income = 3250, body = C(190, 196, 204), accent = C(20, 20, 24), spoiler = true, neon = C(60, 255, 200), tag = "A race-car engine with a number plate." },
	{ id = "pagany_utopya", name = "Zephyr Utopio", rarity = "Mythic", style = "supercar", income = 3350, body = C(20, 60, 110), accent = C(220, 180, 60), chrome = true, neon = C(120, 170, 255), tag = "Clockwork art at 200 mph." },
	{ id = "lamborgini_venenno", name = "Taurio Venomo", rarity = "Mythic", style = "proto", income = 3450, body = C(90, 96, 104), accent = C(30, 200, 80), spoiler = true, neon = C(60, 255, 120), tag = "A stealth fighter with plates." },
	{ id = "konigseg_one1", name = "Nordik One-to-One", rarity = "Mythic", style = "proto", income = 3600, body = C(30, 30, 34), accent = C(255, 120, 20), spoiler = true, neon = C(255, 150, 40), tag = "One horsepower per kilo." },
	{ id = "bugati_tsentodieci", name = "Etoile Centodiece", rarity = "Mythic", style = "proto", income = 3750, body = C(236, 238, 242), accent = C(20, 70, 180), neon = C(80, 160, 255), tag = "Ten of them. Ever." },
	{ id = "bugati_bolid", name = "Etoile Bolide-X", rarity = "Mythic", style = "proto", income = 3900, body = C(20, 40, 110), accent = C(20, 20, 24), spoiler = true, neon = C(60, 140, 255), tag = "A track missile with sixteen cylinders." },
	{ id = "bugati_shiron_ss", name = "Etoile Shiro Supreme", rarity = "Mythic", style = "proto", income = 4000, body = C(240, 120, 20), accent = C(20, 20, 24), neon = C(255, 150, 40), tag = "Three hundred miles an hour, officially." },
}
do -- show order: rarity, then income
	local idx = { Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5, Mythic = 6 }
	table.sort(list, function(a, b)
		if idx[a.rarity] ~= idx[b.rarity] then
			return idx[a.rarity] < idx[b.rarity]
		end
		return a.income < b.income
	end)
end

-- old save ids -> new ids (same rarity and income slot)
CarConfig.LegacyIds = {
	rusty_compact = "furd_fiasta", pocket_hatch = "dodje_caravon", dusty_sedan = "furd_f150", mule_pickup = "awdi_a4",
	street_runner = "bmv_m3", city_taxi = "mursides_e", cargo_hopper = "tezla_model3", boulevard_gt = "jagwar_xe",
	night_phantom = "furd_mustank", iron_hauler = "dodje_chalenjer", redline_coupe = "ranje_rover", volt_cruiser = "bmv_m4",
	turbo_vortex = "mursides_g", chrome_viper = "awdi_r8", apex_predator = "jagwar_ftype", solar_flare = "mazeratti_gt",
	neon_specter = "lamborgini_hurakan", hyper_nova = "tezla_cybertrak", quantum_drift = "mazeratti_mc20", eclipse_titan = "lamborgini_aventadoor",
}

-- exclusive cars: never drop from the trap, granted by a game pass
CarConfig.Exclusive = {
	{ id = "golden_magnat_gt", name = "Golden Magnat GT", rarity = "Legendary", style = "supercar", income = 15000, body = C(232, 178, 50), accent = C(20, 20, 24), chrome = true, neon = C(255, 210, 90), exclusive = true, tag = "Only for true magnates." },
}

CarConfig.List = list
CarConfig.ById = {}
CarConfig.ByRarity = {}
for _, r in ipairs(CarConfig.RarityOrder) do
	CarConfig.ByRarity[r] = {}
end
for i, def in ipairs(list) do
	def.order = i
	def.baseIncome = def.income
	def.income = math.floor(def.income * CarConfig.RarityIncomeMult[def.rarity] + 0.5)
	def.value = def.income * CarConfig.ValueMultiplier
	def.maxLevel = CarConfig.MaxLevel
	CarConfig.ById[def.id] = def
	table.insert(CarConfig.ByRarity[def.rarity], def)
end

for _, def in ipairs(CarConfig.Exclusive) do
	def.value = def.income * CarConfig.ValueMultiplier
	def.maxLevel = CarConfig.MaxLevel
	def.order = 1000
	CarConfig.ById[def.id] = def
end

function CarConfig.IncomeAt(def, level)
	return math.floor(def.income * CarConfig.IncomeMult * (1 + CarConfig.IncomeGrowth * (level - 1)) + 0.5)
end

-- income of one owned car incl. its active income gear (GearConfig)
-- `now` (optional): the time gears are checked at; the client passes server time, the server leaves it out (os.time)
function CarConfig.CarIncome(car, now)
	local def = CarConfig.ById[car.typeId]
	if not def then
		return 0
	end
	return math.floor(CarConfig.IncomeAt(def, car.level) * require(script.Parent.GearConfig).CarMult(car, now) + 0.5)
end

function CarConfig.ValueAt(def, level)
	return math.floor(def.value * (1 + 0.3 * (level - 1)))
end

function CarConfig.SellPrice(def, level)
	return math.floor(CarConfig.ValueAt(def, level) * EconomyConfig.SellFraction)
end

function CarConfig.DiscoverBonus(def)
	return math.floor(def.value * EconomyConfig.DiscoverBonusMult)
end

function CarConfig.UpgradeCost(def, level)
	return math.ceil(def.value * CarConfig.UpgradeCostBase * (CarConfig.UpgradeCostGrowth ^ (level - 1)))
end

function CarConfig.IsHighTier(rarity)
	local r = CarConfig.Rarities[rarity]
	return r ~= nil and r.index >= CarConfig.Rarities.Epic.index -- Epic, Legendary, Mythic
end

-- v28 catch by AVERAGE PART RARITY: the car's rarity is the average rarity of the parts thrown (Common 1 .. Mythic 6),
-- but a throw of N parts can't go above the tier N allows (EconomyConfig.TierMinParts): expensive cars need many parts.
--   avg  = sum(n_i * tier_i) / N
--   tier = floor(avg), +1 with chance frac(avg) (r1); capped at TierCap(N)
--   noise (r3): -1 with RollNoise.down, +1 with min(RollNoise.upMax, RollNoise.up * luck); clamped to [1, cap]
--   pity (pity >= PityThreshold - 1): at least min(Epic, cap) - the caller resets pity only when an Epic+ drops
--   model inside the rarity: r2
local function partTier(id)
	local p = PartConfig.Parts[id]
	local r = p and CarConfig.Rarities[p.rarity]
	return r and r.index
end

-- highest tier index (1..6) a throw of n parts may reach
function CarConfig.TierCap(n)
	local cap = 1
	for i, r in ipairs(CarConfig.RarityOrder) do
		if (n or 0) >= (EconomyConfig.TierMinParts[r] or 1) then
			cap = i
		end
	end
	return cap
end

-- N, average tier and cap of a throw (counts = { partId = n }); nil when it holds no known part
function CarConfig.ThrowStats(counts)
	local n, sum = 0, 0
	for id, k in pairs(counts or {}) do
		local t = partTier(id)
		k = tonumber(k) or 0
		if t and k > 0 then
			n = n + k
			sum = sum + k * t
		end
	end
	if n <= 0 then
		return nil
	end
	return n, sum / n, CarConfig.TierCap(n)
end

-- chance of the -1 / +1 noise step (luck >= 1 widens the +1 step)
local function noiseOdds(luck)
	luck = tonumber(luck) or 1
	if luck ~= luck or luck < 1 then
		luck = 1
	end
	local nz = EconomyConfig.RollNoise
	return nz.down, math.min(nz.upMax, nz.up * luck)
end

-- the rarity a few more parts would unlock: (rarity, parts needed) when the part-count cap holds this mix back
-- (its average, plus the +1 noise step, could reach above the cap), else nil
function CarConfig.NextTierNeed(counts, luck)
	local n, avg, cap = CarConfig.ThrowStats(counts)
	if not n or cap >= #CarConfig.RarityOrder then
		return nil
	end
	local _, up = noiseOdds(luck)
	local top = math.ceil(avg - 1e-9) + (up > 0 and 1 or 0)
	if top <= cap then
		return nil
	end
	local r = CarConfig.RarityOrder[cap + 1]
	return r, EconomyConfig.TierMinParts[r]
end

local function pityFloor(pity, cap)
	-- only a throw that may reach Epic (5+ parts) uses the guarantee; a smaller throw is not lifted at all
	-- (lifting it to its cap without spending pity would be an endless free guarantee)
	if pity and pity >= EconomyConfig.PityThreshold - 1 and cap >= CarConfig.Rarities.Epic.index then
		return CarConfig.Rarities.Epic.index
	end
	return 1
end

-- exact odds (percent per rarity, sums to 100) of RollParts for these counts
function CarConfig.ChancesForParts(counts, luck, pity)
	local out = {}
	for _, r in ipairs(CarConfig.RarityOrder) do
		out[r] = 0
	end
	local n, avg, cap = CarConfig.ThrowStats(counts)
	if not n then
		out.Common = 100
		return out
	end
	local base = math.floor(avg)
	local frac = avg - base
	local down, up = noiseOdds(luck)
	local floorTier = pityFloor(pity, cap)
	local steps = { { -1, down }, { 0, 1 - down - up }, { 1, up } }
	local function add(t, w)
		if w <= 0 then
			return
		end
		t = math.min(t, cap)
		for _, s in ipairs(steps) do
			local x = math.max(math.max(1, math.min(cap, t + s[1])), floorTier)
			local r = CarConfig.RarityOrder[x]
			out[r] = out[r] + w * s[2] * 100
		end
	end
	add(base, 1 - frac)
	add(base + 1, frac)
	return out
end

-- one car from a throw of `counts` (r1, r2, r3 in [0, 1); luck = multiplier >= 1, see noiseOdds).
-- Returns rarity, def, pityHit (true when the pity floor lifted the result)
-- bias (v31 heavy loot, optional): { style = weight } - cars of that style weigh more in the rolled rarity's pool;
-- the rarity itself is decided before and never changes
function CarConfig.RollParts(counts, pity, r1, r2, luck, r3, bias)
	local n, avg, cap = CarConfig.ThrowStats(counts)
	local tier = 1
	if n then
		tier = math.floor(avg)
		if (r1 or 0) < avg - tier then
			tier = tier + 1
		end
		tier = math.min(tier, cap)
		local down, up = noiseOdds(luck)
		local x = r3 or 0.5
		if x < down then
			tier = tier - 1
		elseif x >= 1 - up then
			tier = tier + 1
		end
		tier = math.max(1, math.min(cap, tier))
	else
		cap = 1
	end
	local pityHit = false
	local floorTier = pityFloor(pity, cap)
	if tier < floorTier then
		tier = floorTier
		pityHit = true
	end
	local rarity = CarConfig.RarityOrder[tier]
	local pool = CarConfig.ByRarity[rarity]
	local def = CarConfig.PickInPool(pool, r2 or 0, bias)
	return rarity, def, pityHit
end

-- one car of a rarity's pool from r in [0, 1): uniform, or weighted by style (bias = { style = weight })
function CarConfig.PickInPool(pool, r, bias)
	if bias then
		local total = 0
		for _, def in ipairs(pool) do
			total = total + (bias[def.style] or 1)
		end
		local x, acc = r * total, 0
		for _, def in ipairs(pool) do
			acc = acc + (bias[def.style] or 1)
			if x < acc then
				return def
			end
		end
		return pool[#pool]
	end
	return pool[math.floor(r * #pool) + 1] or pool[#pool]
end

-- the most likely rarity of a ChancesForParts row (ties go to the rarer one)
function CarConfig.MostLikely(chances)
	local best, bestP = "Common", -1
	for _, r in ipairs(CarConfig.RarityOrder) do
		if (chances[r] or 0) >= bestP - 1e-9 then
			best, bestP = r, chances[r] or 0
		end
	end
	return best, bestP
end

-- expected tier index of a ChancesForParts row (Validate, simulator)
function CarConfig.ExpectedTier(chances)
	local e = 0
	for i, r in ipairs(CarConfig.RarityOrder) do
		e = e + i * (chances[r] or 0) / 100
	end
	return e
end

function CarConfig.IndexStats(discovered)
	local tiers, found = 0, 0
	for _, r in ipairs(CarConfig.RarityOrder) do
		local all = true
		for _, def in ipairs(CarConfig.ByRarity[r]) do
			if discovered[def.id] then
				found = found + 1
			else
				all = false
			end
		end
		if all then
			tiers = tiers + 1
		end
	end
	local mult = 1 + tiers * EconomyConfig.IndexTierBonus
	if found >= #list then
		mult = mult + EconomyConfig.IndexFullBonus
	end
	return found, #list, tiers, mult
end

function CarConfig.Validate()
	local errors = {}
	local count = 0
	for _, r in ipairs(CarConfig.RarityOrder) do
		if #CarConfig.ByRarity[r] ~= #CarConfig.ByRarity.Common or #CarConfig.ByRarity[r] < 4 then
			table.insert(errors, r .. ": uneven car count " .. #CarConfig.ByRarity[r])
		end
		count = count + #CarConfig.ByRarity[r]
	end
	if count ~= #list then
		table.insert(errors, "car count mismatch " .. count)
	end
	-- v28 average-rarity roll: tier requirements climb, every part maps to a tier, every odds row sums to 100,
	-- and adding one part at least as rare as the throw's average never lowers the expected car tier
	local need = 0
	for _, r in ipairs(CarConfig.RarityOrder) do
		local m = EconomyConfig.TierMinParts[r]
		if type(m) ~= "number" or m < need or m < 1 then
			table.insert(errors, "TierMinParts." .. r .. " must be a number >= 1 and >= the tier below")
		else
			need = m
		end
	end
	local nz = EconomyConfig.RollNoise
	if nz.down < 0 or nz.up < 0 or nz.down + nz.upMax > 1 then
		table.insert(errors, "RollNoise out of range")
	end
	for id in pairs(PartConfig.Parts) do
		if not partTier(id) then
			table.insert(errors, id .. ": part rarity has no tier")
		end
	end
	local tierPart = PartConfig.PartForRarity
	local function rowError(row, what)
		local sum = 0
		for _, r in ipairs(CarConfig.RarityOrder) do
			sum = sum + (row[r] or 0)
		end
		if math.abs(sum - 100) > 1e-6 then
			table.insert(errors, what .. ": chances sum to " .. sum)
			return true
		end
		return false
	end
	local bad = 0
	for a = 1, #CarConfig.RarityOrder do
		for b = 1, #CarConfig.RarityOrder do
			for j = 0, 3 do
				for k = 1, 14 do
					local counts = { [tierPart[CarConfig.RarityOrder[a]]] = k }
					if j > 0 and b ~= a then
						counts[tierPart[CarConfig.RarityOrder[b]]] = j
					end
					local _, avg = CarConfig.ThrowStats(counts)
					for _, luck in ipairs({ 1, 3 }) do
						local row = CarConfig.ChancesForParts(counts, luck, 0)
						if bad < 5 and rowError(row, string.format("%s x%d + %s x%d", tierPart[CarConfig.RarityOrder[a]], k, tierPart[CarConfig.RarityOrder[b]], j)) then
							bad = bad + 1
						end
						local e = CarConfig.ExpectedTier(row)
						for t = 1, #CarConfig.RarityOrder do
							if t >= avg - 1e-9 and bad < 5 then
								local more = table.clone(counts)
								local id = tierPart[CarConfig.RarityOrder[t]]
								more[id] = (more[id] or 0) + 1
								if CarConfig.ExpectedTier(CarConfig.ChancesForParts(more, luck, 0)) < e - 1e-9 then
									bad = bad + 1
									table.insert(errors, string.format("adding a %s part lowers the expected tier (a=%d k=%d b=%d j=%d)", id, a, k, b, j))
								end
							end
						end
					end
				end
			end
		end
	end
	return errors
end

return CarConfig
