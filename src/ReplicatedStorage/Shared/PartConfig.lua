local C = Color3.fromRGB

local PartConfig = {}

-- 16 parts (v27: +brake kit, radiator, nitro tank, V12 block and two Mythic parts), sorted by points.
-- v28: a throw's car rarity is the average `rarity` of its parts (CarConfig.RollParts); `points` is only a value rank now.
PartConfig.Order = { "bolts", "plugs", "tire", "brake_kit", "filter", "engine", "gearbox", "radiator", "turbo", "nitro_tank",
	"intercooler", "core", "v12_block", "chip", "quantum_core", "plasma_turbine" }

PartConfig.Parts = {
	bolts = { id = "bolts", rarity = "Common", color = C(200, 205, 215), points = 1, emoji = "🔩", name = "Bolts" },
	plugs = { id = "plugs", rarity = "Common", color = C(230, 230, 236), points = 2, emoji = "🕯️", name = "Spark Plugs" },
	tire = { id = "tire", rarity = "Uncommon", color = C(90, 220, 140), points = 4, emoji = "🛞", name = "Tire" },
	brake_kit = { id = "brake_kit", rarity = "Uncommon", color = C(70, 200, 120), points = 5, emoji = "🛑", name = "Brake Kit" },
	filter = { id = "filter", rarity = "Uncommon", color = C(120, 235, 170), points = 6, emoji = "🌀", name = "Air Filter" },
	engine = { id = "engine", rarity = "Rare", color = C(80, 170, 255), points = 10, emoji = "⚙️", name = "Engine" },
	gearbox = { id = "gearbox", rarity = "Rare", color = C(110, 190, 255), points = 14, emoji = "🔧", name = "Gearbox" },
	radiator = { id = "radiator", rarity = "Rare", color = C(60, 150, 240), points = 18, emoji = "🌡️", name = "Radiator" },
	turbo = { id = "turbo", rarity = "Epic", color = C(255, 77, 109), points = 22, emoji = "💨", name = "Turbo" },
	nitro_tank = { id = "nitro_tank", rarity = "Epic", color = C(255, 95, 130), points = 26, emoji = "🧪", name = "Nitro Tank" },
	intercooler = { id = "intercooler", rarity = "Epic", color = C(255, 120, 150), points = 30, emoji = "❄️", name = "Intercooler" },
	core = { id = "core", rarity = "Legendary", color = C(255, 195, 50), points = 50, emoji = "⚡", name = "Energy Core" },
	v12_block = { id = "v12_block", rarity = "Legendary", color = C(255, 170, 40), points = 60, emoji = "🔥", name = "V12 Block" },
	chip = { id = "chip", rarity = "Legendary", color = C(255, 225, 90), points = 70, emoji = "💎", name = "Quantum Chip" },
	quantum_core = { id = "quantum_core", rarity = "Mythic", color = C(200, 80, 255), points = 110, emoji = "🔮", name = "Quantum Core" },
	plasma_turbine = { id = "plasma_turbine", rarity = "Mythic", color = C(150, 120, 255), points = 160, emoji = "🌪️", name = "Plasma Turbine" },
}

-- car upgrades cost the first part of the car's rarity
PartConfig.PartForRarity = {
	Common = "bolts", Uncommon = "tire", Rare = "engine", Epic = "turbo", Legendary = "core", Mythic = "quantum_core",
}

-- Spawns: smooth progression. Every district is centred one notch deeper in the part list
-- (city ~ bolts, colosseum ~ chip); risky spots sit 1 notch deeper, road crates 2 notches deeper.
-- v27: notches scale with the list length (#Order), so adding parts keeps the old curve. Mythic parts only
-- drop in Tier 3 (and its final arena), at MYTHIC_WEIGHT of their curve weight.
local ZONES = { "city", "highway", "industrial", "neon", "scrapyard", "docks", "desert", "bridge", "airport", "canyon",
	"circuit", "drift", "storm", "rush", "colosseum" }
local ARENAS = { scrapyard = true, canyon = true, colosseum = true }
local MYTHIC_ZONES = { circuit = true, drift = true, storm = true, rush = true, colosseum = true }
local MYTHIC_WEIGHT = 0.5
local NON_MYTHIC = 0
for _, id in ipairs(PartConfig.Order) do
	if PartConfig.Parts[id].rarity ~= "Mythic" then
		NON_MYTHIC = NON_MYTHIC + 1
	end
end
local NOTCH = (NON_MYTHIC - 1) / 9 -- the v13 curve was tuned for 10 parts
PartConfig.SpawnTables, PartConfig.PointCounts = {}, {}
local function table_for(centre, mythic)
	local out, sum = {}, 0
	for rank, id in ipairs(PartConfig.Order) do
		local isMythic = PartConfig.Parts[id].rarity == "Mythic"
		local w = math.exp(-((rank - centre) ^ 2) / (2 * (1.1 * NOTCH) ^ 2)) * (isMythic and MYTHIC_WEIGHT or 1)
		if isMythic and not mythic then
			w = 0
		end
		if w > 0.05 then
			table.insert(out, { id, w })
			sum = sum + w
		end
	end
	for _, e in ipairs(out) do
		e[2] = math.max(1, math.floor(e[2] / sum * 100 + 0.5))
	end
	return out
end
for zi, zone in ipairs(ZONES) do
	local c = 1 + (zi - 1) * 0.6 * NOTCH
	local m = MYTHIC_ZONES[zone] == true
	PartConfig.SpawnTables[zone] = { safe = table_for(c, m), risky = table_for(c + NOTCH, m), road = table_for(c + 2 * NOTCH, m) }
	if zone == "rush" then
		-- v31 Rush: RISK PRIZE spots behind the last road, road-crate depth (safe ground, so no deeper), only for
		-- RISK takers and ONE prize per RISK (PartSpawnService closes the window on pickup)
		PartConfig.SpawnTables[zone].prize = table_for(c + 2 * NOTCH, m)
	end
	PartConfig.PointCounts[zone] = ARENAS[zone] and { safe = 18, risky = 10, road = 0 } or { safe = zi == 1 and 12 or 10, risky = 8, road = 6 } -- v34: 2 safe parts -> 2 more road crates
end

-- chance that a pickup in this zone also drops a gear (GearConfig) into the player's gear box.
-- Arena bosses in these zones reward every helper with a gear too (BossService).
PartConfig.GearDrops = {
	scrapyard = { chance = 0.015 },
	canyon = { chance = 0.025 },
	circuit = { chance = 0.03 }, drift = { chance = 0.03 },
	storm = { chance = 0.035 }, rush = { chance = 0.04 },
	colosseum = { chance = 0.06 },
}
PartConfig.RoadGearDrops = { "nitro", "clover" } -- the gears a pickup can drop
PartConfig.BossGearDrops = { "cashturbo", "rocket" } -- the gears a scared boss gives

PartConfig.Cooldowns = { safe = { 30, 45 }, risky = { 35, 55 }, road = { 30, 45 }, prize = { 40, 60 } } -- v34: shared points refill faster (busy servers)
PartConfig.CrateAmount = { road = 2 } -- road crates hold several parts
PartConfig.CrateAmountTier = { [2] = 3, [3] = 4 } -- deeper districts: fatter crates

-- v31 heavy loot (docks vault): carried in both hands, one at a time, never in the backpack count. Slows you
-- (HeavySpeedMul / HeavyJumpMul, client SpeedLanes), can be dropped (G / DROP) and picked up again, lost on a crash.
-- Banked into data.heavy; the next platform throw uses one of each and favours that car style inside the rolled
-- rarity (CarConfig.RollParts bias): never changes the rarity itself. Not counted as boss-throw parts.
PartConfig.Heavy = {
	sport_engine = { id = "sport_engine", name = "Sport Engine", emoji = "🏎️", color = C(230, 60, 50), bias = "sport", model = "R_SportEngine" },
	offroad_susp = { id = "offroad_susp", name = "Off-road Suspension", emoji = "🛻", color = C(90, 160, 70), bias = "suv", model = "R_OffroadSusp" },
}
PartConfig.HeavyOrder = { "sport_engine", "offroad_susp" }
PartConfig.HeavySpeedMul = 0.65 -- walk speed while carrying
PartConfig.HeavyJumpMul = 0.55 -- jump height while carrying
PartConfig.HeavyBias = 4 -- weight of matching-style cars in the rarity's pool (others weigh 1)

return PartConfig
