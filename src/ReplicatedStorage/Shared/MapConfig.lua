local C = Color3.fromRGB

local MapConfig = {}

MapConfig.Seed = 12345
MapConfig.Version = 38 -- bump when the map changes: a saved older GeneratedMap is rebuilt at server start
-- v31: the run zones are ~10% narrower than the plaza (the empty strips by the walls went); the plaza, its walls, the
-- garage ring and the three boss arenas keep the full PlazaHalfWidth. Lanes, z order and distances are unchanged.
MapConfig.PlazaHalfWidth = 190
MapConfig.MapHalfWidth = 171 -- run zones (walls, tunnels, traffic loop, spawns)
MapConfig.StartZ = -330
MapConfig.EndZ = 1056 -- recomputed below once every district is placed
MapConfig.PlazaEndZ = 70
MapConfig.DecorationDensity = 0.75
MapConfig.GraphicsQuality = "MobileFriendly"
MapConfig.Cartoon = true

MapConfig.RoadTopY = 0.2
MapConfig.SidewalkTopY = 0.8
MapConfig.SidewalkWidth = 6
MapConfig.TunnelLength = 50
MapConfig.EntryHalfWidth = 42.5 -- v26: the fence opening is the arch itself (towers at x +-40, their concrete feet to +-42.5)
MapConfig.GateHalfWidth = 30
MapConfig.EntryZ = 74
-- v26 run start: the arch stands in the fence line; a paved apron runs from the boulevard through the arch onto the
-- city grass (z1..z2, |x| <= half); the checkered start line lies under the arch from EntryZ (safe-zone edge) on
MapConfig.ArchZ = MapConfig.EntryZ + 1.5
MapConfig.RunApron = { half = 48, z1 = 38, z2 = 90 }
MapConfig.PromenadeHalfWidth = 68

MapConfig.BasePlot = { x = 110, z = 95 } -- full-size (design) garage plot; v30 garages stand at BaseLayout.Scale of it
MapConfig.BaseCount = 8

-- v30 HUB: one round square in the middle of the spawn, ringed by the garages. Every stand sits on a ring around the
-- fountain, faces the centre and is placed by angle (degrees, 0 = +X, 90 = +Z towards the arch). The four axis
-- directions stay open: +Z is the run road to the arch, the others lead out to the ring road and the garages.
-- top = stand floor level (the hub paving the stands stand on).
MapConfig.Hub = { x = 0, z = -150, r = 54, top = 0.42, island = 11.5 }

-- v30 garage ring: the 8 half-size garages stand round the hub on one circle, their open fronts (and the throw
-- platforms in front of them) facing the centre. The ring leaves a 60 degree gap to the north for the run road.
-- Angles in the order of the base index: 1-2 next to the road (the first players get the shortest run), then down.
-- paved = radius of the round safe-zone paving (hub, ring road, platforms and the garage fronts)
MapConfig.GarageRing = { radius = 128, gap = 60, paved = 106 }
do
	local ring = MapConfig.GarageRing
	local step = (360 - ring.gap) / (MapConfig.BaseCount - 1)
	local west, east = 90 + ring.gap / 2, 90 - ring.gap / 2 -- the two garages next to the road
	ring.angles = {}
	for k = 0, MapConfig.BaseCount / 2 - 1 do
		table.insert(ring.angles, west + k * step) -- odd index: west side (x < 0), going south
		table.insert(ring.angles, (east - k * step) % 360) -- even index: east side (x > 0)
	end
	MapConfig.BaseCenters = {}
	for i, deg in ipairs(ring.angles) do
		local a = math.rad(deg)
		MapConfig.BaseCenters[i] = { x = MapConfig.Hub.x + ring.radius * math.cos(a), z = MapConfig.Hub.z + ring.radius * math.sin(a), angle = deg }
	end
end
-- v30 run road: one wide asphalt road from the hub's north edge straight to the run apron under the arch
MapConfig.RunRoad = { halfWidth = 22, z1 = MapConfig.Hub.z + MapConfig.Hub.r, z2 = MapConfig.RunApron.z1 }

local function onRing(deg, r)
	local a = math.rad(deg)
	local h = MapConfig.Hub
	-- yaw: local -Z (the stand's front) looks at the hub centre
	return { x = h.x + r * math.cos(a), z = h.z + r * math.sin(a), yaw = math.pi / 2 - a, angle = deg, r = r }
end
MapConfig.HubRing = onRing
MapConfig.Shop = onRing(28, 45) -- Pit Stop
MapConfig.MagnatPodium = onRing(62, 42) -- Golden Magnat GT on its stand
MapConfig.DonateStall = onRing(118, 45) -- Golden Magnate
MapConfig.Leaderboard = onRing(152, 49) -- screen; the top-3 podium stands 11 studs towards the centre
MapConfig.Tony = onRing(232, 45) -- Big Tony's Gears garage
-- v25: the Job Board (308) is gone, jobs open from the JOBS HUD button; its slot is a garden now
MapConfig.HubGardens = { onRing(200, 46), onRing(308, 46), onRing(340, 46) } -- tree beds with benches in the free slots

MapConfig.NoNeon = true -- map decor uses lit materials only where something is a real light source

-- base walk speed; v26: no speed lanes any more - the client doubles it anywhere in the safe zone off the garage plots
MapConfig.WalkSpeed = 18

-- Route along +Z: plaza -> Tier 1 (4 districts) -> arena -> Tier 2 -> arena -> Tier 3 -> final arena.
MapConfig.ZoneOrder = {
	"city", "highway", "industrial", "neon", "scrapyard",
	"docks", "desert", "bridge", "airport", "canyon",
	"circuit", "drift", "storm", "rush", "colosseum",
}

MapConfig.Gates = {
	{ zone = "highway", z = 318 },
	{ zone = "industrial", z = 564 },
	{ zone = "neon", z = 810 },
}

MapConfig.Zones = {
	city = {
		id = "city", tier = 1, name = "CITY DISTRICT", zMin = 84, zMax = 310, roads = { 1, 2 }, hitDamage = 999,
		palette = {
			ground = C(110, 205, 95), road = C(62, 64, 72), sidewalk = C(222, 212, 192), curb = C(180, 172, 156),
			accent = C(255, 160, 50), accent2 = C(60, 170, 230),
			buildings = { C(255, 196, 120), C(255, 120, 100), C(110, 200, 255), C(255, 226, 110), C(255, 160, 180), C(130, 225, 150) },
		},
	},
	highway = {
		id = "highway", tier = 1, name = "HIGHWAY DISTRICT", zMin = 326, zMax = 556, roads = { 3, 4 }, hitDamage = 999,
		palette = {
			ground = C(126, 146, 116), road = C(50, 52, 58), sidewalk = C(176, 178, 184), curb = C(140, 142, 150),
			accent = C(255, 210, 40), accent2 = C(230, 70, 60),
			buildings = { C(200, 205, 215), C(120, 150, 190), C(230, 230, 235), C(90, 100, 120), C(255, 190, 70) },
		},
	},
	industrial = {
		id = "industrial", tier = 1, name = "INDUSTRIAL DISTRICT", zMin = 572, zMax = 802, roads = { 5, 6 }, hitDamage = 999,
		palette = {
			ground = C(150, 136, 116), road = C(52, 50, 50), sidewalk = C(168, 160, 148), curb = C(120, 114, 104),
			accent = C(255, 120, 30), accent2 = C(255, 220, 60),
			buildings = { C(150, 120, 100), C(110, 120, 130), C(170, 90, 70), C(130, 150, 120), C(190, 170, 130) },
		},
	},
	neon = {
		id = "neon", tier = 1, name = "NIGHT DISTRICT", zMin = 818, zMax = 1048, roads = { 7, 8 }, hitDamage = 999,
		palette = {
			ground = C(46, 52, 62), road = C(30, 32, 38), sidewalk = C(96, 100, 110), curb = C(70, 74, 84),
			accent = C(255, 170, 60), accent2 = C(90, 190, 255),
			buildings = { C(60, 70, 88), C(44, 52, 66), C(84, 74, 70), C(38, 42, 52), C(70, 84, 100) },
		},
	},
}

MapConfig.Plaza = {
	ground = C(110, 205, 95), paving = C(236, 228, 210), floor = C(52, 54, 62),
	accent = C(60, 200, 255),
}

-- v31 City: island = a painted SAFE refuge with bollards on the (8 wide) median at every crossing (BuildCityMap); the
-- first district teaches island-hopping. Validate checks no car's hit box reaches it.
MapConfig.Roads = {
	{ id = 1, zone = "city", z = 150, width = 40, lanesPerSide = 2, laneWidth = 8, median = 8, island = true,
		speed = { 30, 40 }, spacing = { 70, 95 }, kinds = { "compact", "sedan", "taxi", "van" } },
	{ id = 2, zone = "city", z = 245, width = 40, lanesPerSide = 2, laneWidth = 8, median = 8, island = true,
		speed = { 34, 44 }, spacing = { 65, 90 }, kinds = { "compact", "sedan", "taxi", "van" } },
	{ id = 3, zone = "highway", z = 395, width = 40, lanesPerSide = 2, laneWidth = 9, median = 4,
		speed = { 52, 66 }, spacing = { 70, 95 }, kinds = { "sedan", "sport", "minibus", "supercar" } },
	{ id = 4, zone = "highway", z = 488, width = 40, lanesPerSide = 2, laneWidth = 9, median = 4,
		speed = { 55, 70 }, spacing = { 65, 90 }, kinds = { "sedan", "sport", "minibus", "supercar" } },
	{ id = 5, zone = "industrial", z = 640, width = 38, lanesPerSide = 2, laneWidth = 8.5, median = 4,
		speed = { 42, 58 }, spacing = { 75, 100 }, kinds = { "truck", "pickup", "service" }, surge = 0.2,
		barrier = { x = 0, offset = 0 } },
	{ id = 6, zone = "industrial", z = 733, width = 38, lanesPerSide = 2, laneWidth = 8.5, median = 4,
		speed = { 45, 60 }, spacing = { 70, 95 }, kinds = { "truck", "pickup", "service" }, surge = 0.2,
		barrier = { x = 0, offset = 9 } },
	{ id = 7, zone = "neon", z = 886, width = 40, lanesPerSide = 2, laneWidth = 9, median = 4,
		speed = { 68, 84 }, spacing = { 70, 95 }, kinds = { "proto", "supercar", "sport" }, laneChange = { every = 9, chance = 0.45 } },
	{ id = 8, zone = "neon", z = 979, width = 40, lanesPerSide = 2, laneWidth = 9, median = 4,
		speed = { 72, 90 }, spacing = { 65, 90 }, kinds = { "proto", "supercar", "sport" }, laneChange = { every = 9, chance = 0.45 } },
}


-- Highway hazard: cars fall from the sky onto the roads (FallingCarService + client FallFx). A red ring with a
-- shrinking outline marks the spot for `warn` seconds; only the ring at the impact moment wrecks. One at a time.
MapConfig.FallingCars = { zone = "highway", warn = 1.6, radius = 7, every = { 3.5, 6 }, spread = 22, kinds = { "sedan", "sport", "minibus", "supercar" } }
-- v31 Rush section 1: the same falling cars on the DROP YARD between the Rush gate and its first road (zFrom..zTo from
-- the zone's zMin; |x| <= half). The first `zFrom` studs after the gate stay clear: watch the rings from there.
MapConfig.FallingCars.rush = { zone = "rush", warn = 1.6, radius = 7, every = { 2.5, 4.5 }, spread = 18, zFrom = 20, zTo = 28, half = MapConfig.MapHalfWidth - 8 - 7 } -- v31 review fix: wall to wall (no walking round the yard)

-- Docks extras (BuildCityMap builds them, DocksService runs them). Offsets are from the docks zone's zMin / zMax.
--   vault: a fenced yard next to the checkpoint with a rare heavy part on a pedestal behind a timed gate (west side,
--          facing the run). A rear opening at the east end of its south fence (onto the truck road) is the long
--          detour through traffic when the gate is shut: never a dead end, and the gate never wrecks anyone.
--   canal: a short canal across the west half with one gangway; a container ship periodically sails in and berths
--          across the gangway (beacons + horn + countdown first). The east half is the always-open way round.
MapConfig.Docks = {
	vault = { x1 = 52, x2 = 88, zFromMax1 = 38, zFromMax2 = 12, gateW = 12, rearW = 10 },
	gateOpen = 25, gateClosed = 35, prizeRespawn = 45, prizes = { { "sport_engine", 0.65 }, { "offroad_susp", 0.35 } },
	canal = { zFromMin = 20, halfW = 5, xEnd = -24, crossX = -70, crossW = 12 },
	ship = { len = 64, width = 10, speed = 26, warn = 6, berth = 9, away = { 30, 45 } },
}

-- v31 Circuit: racers come in dense packs of 3-4 (both lanes of a side together, `spacing` studs apart) with long gaps;
-- the loop is loopMul x the tunnel-to-tunnel length so a gap after the LAST car lasts >= SafeCross seconds
local CIRCUIT_PACKS = { size = { 3, 4 }, spacing = 22, count = 3, loopMul = 2.3, jitter = 0.08, safeCross = 2.0 }
-- v31 Rush section 2: the same packs, fewer per loop (Rush traffic is faster, so the gaps need more length)
local RUSH_PACKS = { size = { 3, 4 }, spacing = 22, count = 2, loopMul = 2.3, jitter = 0.08, safeCross = 2.0 }
-- v31 Drift: every `every` s some inner-lane cars drift out in an arc over the outer lane and back (`dur` s); the arc
-- is painted on the road `preview` s before. Inner lanes never weave, outer lanes weave a little (`weave` on the road),
-- so the wide median behind its low barriers (`median`) is always safe.
local DRIFT = { every = 7, chance = 0.4, dur = 1.6, preview = 2.0 }

-- Tier 2-3 districts and the three boss arenas. style = which Tier 1 look the builder reuses.
-- Each road: { off from zMin, lanesPerSide, laneWidth, speed, spacing, kinds, [loop, count, weave, surge] }
local EXTRA = {
	{ id = "scrapyard", tier = 1, arena = true, boss = "crusher", name = "SCRAPYARD ARENA", len = 300, style = "industrial",
		palette = { ground = C(132, 112, 88), road = C(52, 50, 50), sidewalk = C(150, 140, 126), curb = C(110, 100, 90), accent = C(255, 150, 40), accent2 = C(255, 220, 60),
			buildings = { C(140, 110, 90), C(110, 116, 122), C(160, 90, 70) } } },
	{ id = "docks", tier = 2, name = "DOCKS", len = 230, style = "industrial", hazard = "train",
		palette = { ground = C(120, 130, 136), road = C(46, 48, 52), sidewalk = C(160, 164, 168), curb = C(110, 116, 124), accent = C(255, 190, 40), accent2 = C(60, 150, 220),
			buildings = { C(200, 70, 50), C(50, 110, 180), C(230, 180, 40), C(60, 140, 90), C(220, 220, 224) } },
		roads = { { off = 66, rail = true, lanes = 1, lw = 10, speed = { 70, 80 }, loop = 1500, count = 1, kinds = { "train" } },
			{ off = 161, lanes = 2, lw = 9, speed = { 60, 76 }, spacing = { 60, 85 }, kinds = { "truck", "service", "pickup" } } } },
	{ id = "desert", tier = 2, name = "DESERT HIGHWAY", len = 230, style = "highway", hazard = "sandstorm",
		palette = { ground = C(226, 190, 130), road = C(70, 66, 62), sidewalk = C(214, 196, 160), curb = C(186, 160, 120), accent = C(255, 140, 40), accent2 = C(200, 80, 50),
			buildings = { C(226, 170, 110), C(200, 150, 100), C(240, 210, 160), C(180, 120, 80) } },
		roads = { { off = 66, lanes = 3, lw = 8.5, speed = { 62, 80 }, spacing = { 60, 85 }, kinds = { "pickup", "suv", "muscle", "truck" }, median = 10 },
			{ off = 166, lanes = 3, lw = 8.5, speed = { 66, 84 }, spacing = { 58, 80 }, kinds = { "pickup", "suv", "muscle", "sport" }, median = 10 } } },
	{ id = "bridge", tier = 2, name = "RIVER BRIDGES", len = 230, style = "city", hazard = "river",
		palette = { ground = C(104, 190, 96), road = C(58, 60, 68), sidewalk = C(214, 206, 190), curb = C(170, 164, 150), accent = C(60, 170, 230), accent2 = C(255, 160, 50),
			buildings = { C(240, 200, 150), C(200, 120, 100), C(120, 180, 220), C(250, 230, 180) } },
		roads = { { off = 52, lanes = 2, lw = 9, speed = { 66, 82 }, spacing = { 60, 85 }, kinds = { "sedan", "sport", "suv" } },
			{ off = 178, lanes = 2, lw = 9, speed = { 68, 86 }, spacing = { 58, 82 }, kinds = { "sedan", "sport", "minibus" } } } },
	{ id = "airport", tier = 2, name = "AIRPORT", len = 230, style = "highway", hazard = "jets",
		palette = { ground = C(120, 170, 100), road = C(64, 66, 72), sidewalk = C(190, 192, 196), curb = C(150, 152, 158), accent = C(255, 210, 40), accent2 = C(60, 120, 220),
			buildings = { C(220, 224, 230), C(140, 170, 210), C(240, 240, 244), C(90, 110, 140) } },
		roads = { { off = 70, lanes = 1, lw = 30, median = 8, speed = { 24, 30 }, loop = 1100, count = 2, kinds = { "plane" } },
			{ off = 168, lanes = 2, lw = 9, speed = { 60, 74 }, spacing = { 60, 82 }, kinds = { "service", "minibus", "van" } } } },
	{ id = "canyon", tier = 2, arena = true, boss = "juggernaut", name = "CANYON ARENA", len = 300, style = "highway",
		palette = { ground = C(196, 120, 80), road = C(70, 60, 56), sidewalk = C(200, 150, 110), curb = C(160, 100, 70), accent = C(255, 170, 60), accent2 = C(220, 70, 50),
			buildings = { C(190, 110, 70), C(170, 90, 60), C(210, 140, 90) } } },
	{ id = "circuit", tier = 3, name = "RACE CIRCUIT", len = 230, style = "highway", hazard = "racers",
		palette = { ground = C(96, 170, 90), road = C(44, 46, 52), sidewalk = C(230, 230, 230), curb = C(214, 52, 44), accent = C(255, 210, 40), accent2 = C(214, 52, 44),
			buildings = { C(230, 230, 236), C(214, 52, 44), C(40, 44, 52), C(255, 210, 40) } },
		roads = { { off = 66, lanes = 2, lw = 9.5, speed = { 96, 112 }, spacing = { 100, 140 }, kinds = { "racer" }, surge = 0.12, packs = CIRCUIT_PACKS, median = 10 },
			{ off = 161, lanes = 2, lw = 9.5, speed = { 100, 118 }, spacing = { 95, 130 }, kinds = { "racer" }, surge = 0.12, packs = CIRCUIT_PACKS, median = 10 } } },
	{ id = "drift", tier = 3, name = "DRIFT DISTRICT", len = 230, style = "neon", hazard = "weave",
		palette = { ground = C(52, 56, 70), road = C(32, 34, 40), sidewalk = C(100, 104, 116), curb = C(76, 80, 92), accent = C(255, 90, 140), accent2 = C(80, 200, 255),
			buildings = { C(70, 60, 90), C(50, 56, 72), C(90, 70, 80), C(40, 46, 60) } },
		roads = { { off = 66, lanes = 2, lw = 10.5, speed = { 74, 92 }, spacing = { 64, 90 }, kinds = { "sport", "muscle", "supercar" }, weave = 1.2, median = 8, drift = DRIFT },
			{ off = 161, lanes = 2, lw = 10.5, speed = { 78, 96 }, spacing = { 62, 86 }, kinds = { "sport", "muscle", "supercar" }, weave = 1.2, median = 8, drift = DRIFT } } },
	{ id = "storm", tier = 3, name = "STORM VALLEY", len = 230, style = "neon", hazard = "storm",
		palette = { ground = C(70, 84, 80), road = C(34, 36, 40), sidewalk = C(110, 116, 120), curb = C(84, 90, 96), accent = C(255, 230, 120), accent2 = C(120, 170, 255),
			buildings = { C(80, 90, 100), C(60, 70, 80), C(100, 104, 110), C(50, 56, 64) } },
		roads = { { off = 66, lanes = 2, lw = 9, speed = { 82, 98 }, spacing = { 62, 86 }, kinds = { "suv", "truck", "sport", "pickup" } },
			{ off = 161, lanes = 2, lw = 9, speed = { 84, 102 }, spacing = { 60, 84 }, kinds = { "suv", "sedan", "supercar" } } } },
	{ id = "rush", tier = 3, name = "RUSH HOUR", len = 230, style = "highway", hazard = "rush",
		palette = { ground = C(110, 150, 110), road = C(48, 50, 56), sidewalk = C(186, 186, 190), curb = C(146, 146, 152), accent = C(255, 120, 40), accent2 = C(255, 210, 40),
			buildings = { C(200, 205, 215), C(120, 150, 190), C(255, 190, 70), C(90, 100, 120) } },
		-- v31 Rush: three short sections reusing earlier hazards: 1) the DROP YARD after the gate (falling cars,
		-- MapConfig.FallingCars.rush), 2) a Circuit-style pack road, then a half-way SAVE / RISK checkpoint, 3) a
		-- Drift-style road with RISK PRIZE parts behind it (one notch deeper, only for those who chose RISK)
		roads = { { off = 66, lanes = 2, lw = 9.5, speed = { 84, 104 }, spacing = { 100, 140 }, kinds = { "sedan", "taxi", "sport", "supercar" }, surge = 0.12, packs = RUSH_PACKS, median = 10 },
			{ off = 166, lanes = 2, lw = 10.5, speed = { 88, 108 }, spacing = { 62, 86 }, kinds = { "sport", "muscle", "proto" }, weave = 1.2, median = 8, drift = DRIFT } } },
	{ id = "colosseum", tier = 3, arena = true, boss = "titan", name = "COLOSSEUM", len = 300, style = "neon",
		palette = { ground = C(214, 196, 160), road = C(60, 56, 52), sidewalk = C(230, 220, 196), curb = C(190, 176, 150), accent = C(255, 200, 60), accent2 = C(214, 52, 44),
			buildings = { C(230, 216, 186), C(200, 186, 156), C(240, 230, 210) } } },
}

for i, g in ipairs(MapConfig.Gates) do
	g.index = i
end
do
	local cur = MapConfig.Zones.neon.zMax + 16
	for _, e in ipairs(EXTRA) do
		local z = { id = e.id, tier = e.tier, name = e.name, arena = e.arena, boss = e.boss, style = e.style, hazard = e.hazard, palette = e.palette,
			zMin = cur, zMax = cur + e.len, roads = {}, hitDamage = 999 }
		for _, r in ipairs(e.roads or {}) do
			local med = r.median or 4
			local width = 2 * r.lanes * r.lw + med
			local road = { id = #MapConfig.Roads + 1, zone = e.id, z = z.zMin + r.off, width = width, lanesPerSide = r.lanes, laneWidth = r.lw, median = med,
				speed = r.speed, spacing = r.spacing or { 80, 100 }, kinds = r.kinds, loop = r.loop, count = r.count, weave = r.weave, surge = r.surge, rail = r.rail,
				packs = r.packs, drift = r.drift }
			table.insert(MapConfig.Roads, road)
			table.insert(z.roads, road.id)
		end
		MapConfig.Zones[e.id] = z
		table.insert(MapConfig.Gates, { zone = e.id, z = cur - 8 })
		cur = z.zMax + 16
	end
	MapConfig.EndZ = cur - 8
end
for _, z in pairs(MapConfig.Zones) do
	z.style = z.style or z.id
end

-- Traffic speed ramp (v13): one smooth curve over the whole route instead of per-road numbers.
-- u = position along the route (0 = first city road, 1 = last road before the final arena);
-- speed = 18 studs/s (= walking) at the start, rising to 92 at the end; +-12% spread between lanes; gaps x1.2.
-- Trains and planes keep their own timing. Server and clients read the same numbers (TrafficMath).
MapConfig.TrafficSpeed = { from = 18, to = 92, curve = 1.3, spread = 0.12, gap = 1.2 }
do
	local cfg = MapConfig.TrafficSpeed
	local zoneIndex = {}
	for i, id in ipairs(MapConfig.ZoneOrder) do
		zoneIndex[id] = i
	end
	local perZone, seen = {}, {}
	for _, r in ipairs(MapConfig.Roads) do
		perZone[r.zone] = (perZone[r.zone] or 0) + 1
	end
	for _, r in ipairs(MapConfig.Roads) do
		seen[r.zone] = (seen[r.zone] or 0) + 1
		local special = r.kinds and (r.kinds[1] == "train" or r.kinds[1] == "plane")
		if not special then
			local u = ((zoneIndex[r.zone] or 1) - 1 + (seen[r.zone] - 0.5) / perZone[r.zone]) / #MapConfig.ZoneOrder
			local mid = cfg.from + (cfg.to - cfg.from) * u ^ cfg.curve
			r.speed = { mid * (1 - cfg.spread), mid * (1 + cfg.spread) }
			if r.spacing then
				r.spacing = { r.spacing[1] * cfg.gap, r.spacing[2] * cfg.gap }
			end
		end
	end
end

-- v31 Industrial barrier timing (traffic seconds). Each cycle: gate down `hold` s; the walk light shows READY while
-- the cars already past the stop line clear the crossing (`clear`, from the slowest car's speed), then WALK, then
-- HURRY for the last `hurry` s and STOP `endGap` s before the gate rises. `warn` s of READY before the gate drops.
do
	local amp = 0.2
	for _, r in ipairs(MapConfig.Roads) do
		local b = r.barrier
		if b then
			b.half, b.gap, b.period, b.hold, b.recover = 6, 5, 18, 9, 8
			b.warn, b.hurry, b.endGap = 2.5, 1.5, 1.2
			local VehicleKinds = require(script.Parent.VehicleKinds)
			local longest = 0
			for _, kind in ipairs(r.kinds) do
				longest = math.max(longest, VehicleKinds[kind].L)
			end
			local travel = 2 * b.half + b.gap + longest + 3.5 + 1
			b.clear = math.ceil(travel / (r.speed[1] * (1 - (r.surge or amp))) * 10) / 10
		end
	end
end

-- river crossing in the bridge district: z range of water between its two roads
MapConfig.River = { zone = "bridge", z1 = MapConfig.Zones.bridge.zMin + 84, z2 = MapConfig.Zones.bridge.zMin + 146, bridges = { { x = 0, w = 16, lift = true }, { x = -86, w = 8 }, { x = 86, w = 8 } } }

-- v31 Bridge: the middle bridge is a drawbridge in two leaves with a safe island between them; the side bridges are the
-- long detour and never move. Each leaf (traffic seconds, its own offset): down `open` s, BLINK `warn` s, then CLEAR
-- `push` s (still flat: anyone on it is pushed at `pushSpeed` to the nearer end, bank or island), lifts over `move` s
-- to `angle` degrees about its bank hinge, stays up, lowers over `move` s. Lifting never wrecks anyone by itself.
do
	local r = MapConfig.River
	local zc = (r.z1 + r.z2) / 2
	local island = 12
	MapConfig.Bridge = {
		zone = "bridge", x = 0, w = 16, island = island, zc = zc,
		period = 20, open = 11, warn = 3, push = 1.5, move = 1.6, angle = 68, pushSpeed = 12,
		spans = {
			{ z1 = r.z1, z2 = zc - island / 2, hinge = r.z1, dir = 1, offset = 0 },
			{ z1 = zc + island / 2, z2 = r.z2, hinge = r.z2, dir = -1, offset = 10 },
		},
	}
	local b = MapConfig.Bridge
	b.up = b.period - b.open - b.warn - b.push - 2 * b.move
end

-- v31 Desert: wind gusts across the roads (along +-Z) on the shared traffic clock. Each cycle (`period` s) starts with
-- a gust of `blow` s (eases in / out over `ramp` s, at most `speed` studs/s, weaker than walking); the `warn` s before
-- it the wind socks and arrows turn to the coming direction with a countdown. Never pushes anyone from the kerb or
-- the ground onto the asphalt (only someone already on the road drifts). No push on the lee side of a concrete block
-- (within `shelter` studs downwind, over the block's width) or pressed against its windward face.
do
	local zone = MapConfig.Zones.desert
	local g = { zone = "desert", period = 13, warn = 3.5, blow = 3, ramp = 0.6, speed = 6, shelter = 9, blocks = {} }
	for _, rid in ipairs(zone.roads) do
		local r = MapConfig.Roads[rid]
		for _, x in ipairs({ -126, -26, 74, 124 }) do -- on the median
			table.insert(g.blocks, { x = x, z = r.z, w = 8, d = 3, h = 4.5 })
		end
		for _, s in ipairs({ -1, 1 }) do -- on both sidewalks
			for _, x in ipairs({ -120, -25, 40, 112 }) do
				table.insert(g.blocks, { x = x, z = r.z + s * (r.width / 2 + 3), w = 8, d = 3, h = 4.5 })
			end
		end
	end
	g.z1, g.z2 = zone.zMin, zone.zMax
	MapConfig.Gust = g
end

-- v31 Airport: a baggage tug pulling 2-4 trailers runs across the apron between the runway and the service road on the
-- shared traffic clock: in from behind the east wall along lane A, a corner cut diagonally over the middle crossing,
-- out along lane B behind the west wall. Every `period` s; the trailer count (2-4) is fixed per cycle. The path is
-- painted on the apron (dashed yellow + arrows); its lamps light `warn` s ahead of the tug front and signs at the three
-- walking paths count down. TrafficMath.TugUnits / TugHit are the one source for the client model and server hit test.
do
	local zone = MapConfig.Zones.airport
	local rA, rB = MapConfig.Roads[zone.roads[1]], MapConfig.Roads[zone.roads[2]]
	local b1 = rA.z + rA.width / 2 + MapConfig.SidewalkWidth -- the apron block between the two roads
	local b2 = rB.z - rB.width / 2 - MapConfig.SidewalkWidth
	local zA, zB = b1 + 6, b2 - 6
	local far = MapConfig.MapHalfWidth + 40 -- starts / ends behind the walls (out of sight)
	MapConfig.Tug = {
		zone = "airport", period = 26, speed = 20, offset = 4, warn = 2.5, b1 = b1, b2 = b2, zA = zA, zB = zB,
		tug = { L = 7, W = 4.6, H = 4.4 }, trailer = { L = 8, W = 4.6, H = 3.8 }, hitch = 1.6, trailers = { 2, 4 },
		path = { Vector2.new(far, zA), Vector2.new(24, zA), Vector2.new(-24, zB), Vector2.new(-far, zB) },
		signs = { MapConfig.MapHalfWidth * 0.5, 0, -MapConfig.MapHalfWidth * 0.5 }, -- x of the walking paths it crosses
	}
end

-- v31 Storm: lowland basins (never on a road or sidewalk) flood on the shared traffic clock. Each cycle: dry `dry` s,
-- WARN `warn` s (the beacons flash with FLOOD IN n and the water starts to rise visibly, to `warnDepth`), rises to
-- `depth` over `rise` s, stays `full` s, drains over `drain` s. Water only slows (client walk speed x `slow` at full
-- depth, never below `floor` x base with heavy loot stacked on top); it never kills and nothing pushes.
do
	local zone = MapConfig.Zones.storm
	local z0 = zone.zMin
	MapConfig.Flood = {
		zone = "storm", period = 20, dry = 10, warn = 3, rise = 1, full = 5, drain = 1, depth = 1.8, warnDepth = 0.4,
		slow = 0.6, floor = 0.5,
		basins = {
			{ x1 = -34, x2 = 34, z1 = z0 + 96, z2 = z0 + 131 }, -- on the direct path between the two roads
			{ x1 = -80, x2 = -36, z1 = z0 + 8, z2 = z0 + 32 },
			{ x1 = 36, x2 = 80, z1 = z0 + 191, z2 = z0 + 214 },
		},
	}
end

-- v31 narrowing: half width of the walled area at z. The plaza (up to the entry fence line), the boss arenas (gate to
-- gate) and the end keep PlazaHalfWidth; every other district uses MapHalfWidth. WidthSteps = the z where it changes.
MapConfig.EntryStepZ = MapConfig.EntryZ + 1.5 -- the entry fence line
function MapConfig.HalfWidthAt(z)
	if z < MapConfig.EntryStepZ or z > MapConfig.EndZ - 0.5 then
		return MapConfig.PlazaHalfWidth
	end
	for _, zone in pairs(MapConfig.Zones) do
		if zone.arena and z >= zone.zMin - 8 and z <= zone.zMax + 8 then
			return MapConfig.PlazaHalfWidth
		end
	end
	return MapConfig.MapHalfWidth
end
MapConfig.WidthSteps = { MapConfig.EntryStepZ }
for _, id in ipairs(MapConfig.ZoneOrder) do
	local zone = MapConfig.Zones[id]
	if zone.arena then
		for _, z in ipairs({ zone.zMin - 8, zone.zMax + 8 }) do
			if z < MapConfig.EndZ - 0.5 then
				table.insert(MapConfig.WidthSteps, z)
			end
		end
	end
end

-- Lane "surge": whole lane periodically speeds up/slows down (deterministic, client == server)
MapConfig.Surge = { amp = 0.35, period = { 5, 9 } }

MapConfig.TrafficColors = {
	C(220, 60, 60), C(60, 120, 220), C(240, 200, 50), C(70, 70, 78),
	C(235, 235, 240), C(70, 170, 100), C(240, 130, 40), C(40, 200, 220),
}

function MapConfig.ZoneAt(z)
	if z < MapConfig.EntryZ then
		return "plaza"
	end
	for i = #MapConfig.Gates, 1, -1 do
		if z >= MapConfig.Gates[i].z then
			return MapConfig.Gates[i].zone
		end
	end
	return "city"
end

function MapConfig.GateOfZone(zoneId)
	for _, g in ipairs(MapConfig.Gates) do
		if g.zone == zoneId then
			return g
		end
	end
	return nil
end

function MapConfig.ZoneIndex(zoneId)
	for i, id in ipairs(MapConfig.ZoneOrder) do
		if id == zoneId then
			return i
		end
	end
	return 0
end

function MapConfig.ZoneSpawn(zoneId)
	local z = MapConfig.Zones[zoneId]
	if not z then
		return nil
	end
	return Vector3.new(0, 4, z.zMin + 12)
end

function MapConfig.ZoneBlocks(zoneId)
	local zone = MapConfig.Zones[zoneId]
	local blocks = {}
	local prev = (zoneId == "city") and MapConfig.EntryZ + 10 or zone.zMin
	for _, rid in ipairs(zone.roads) do
		local r = MapConfig.Roads[rid]
		table.insert(blocks, { prev, r.z - r.width / 2 - MapConfig.SidewalkWidth })
		prev = r.z + r.width / 2 + MapConfig.SidewalkWidth
	end
	table.insert(blocks, { prev, zone.zMax })
	return blocks
end

-- v32 signs: one layout for BuildCityMap and Validate. Every map sign keeps the walking paths and the crossing
-- approaches clear, its text fits (two short lines at most, equal-size, never under `minText` studs = readable at
-- 40 studs) and nothing stands in front of it from where it is read.
--   hazard: a wide, low board (top <= `top`) beside the crossing, `gap` studs or more from the crossing centre (outside
--           the block path), on the far sidewalk facing the player who waits on the near kerb (HazardSignSpot); never
--           in a hazard footprint (then `back` studs behind the near sidewalk, turned `yaw` degrees to the path)
--   light:  the traffic lights stand `light` studs from the crossing centre, on the other side from the hazard sign
--   arch:   the gate beam: the district name big, the checkpoint line small (the checkpoint pad is just before it)
MapConfig.Signs = {
	charW = 0.62, -- LuckiestGuy advance per character / text size (capitals, spaces included)
	minText = 1.2, -- studs
	maxChars = 22, -- per line on hazard / kerb boards
	pad = 0.3, -- studs of padding round the text on every board
	pathHalf = 13.4, -- the block path in front of the middle crossing (BuildCityMap BlockPath + its edges)
	zebraHalf = 3.5,
	clear = 6, -- nothing stands within this many studs of a zebra on the approach
	hazard = { w = 22, h = 4.2, top = 7, gap = 16, back = 5.5, yaw = 25 },
	light = 15,
	arch = { h = 5.6, y = 23, nameH = 3.0, subH = 1.4 },
	text = {
		laneChange = { "BLINKING CAR", "CHANGES LANE" },
		packs = { "CROSS AFTER THE FLAG", "WAIT ON THE MEDIAN" },
		packsSide = { "STOP ON THE MEDIAN", "LOOK AGAIN" },
		drift = { "PINK ARC = DRIFT PATH", "WAIT BEHIND BARRIER" },
		island = { "CROSS IN TWO HOPS", "WAIT ON THE ISLAND" },
		gust = { "WIND GUSTS", "HIDE BEHIND CONCRETE" },
		barrier = { "GATE STOPS TRAFFIC", "CROSS ON WALK" },
		tug = { "BAGGAGE TUG", "WATCH THE SIGNALS" },
		flood = { "BEACONS FLASH = FLOOD", "WATER SLOWS YOU" },
		bridge = { "DRAWBRIDGE LIFTS", "WAIT ON THE ISLAND" },
		rush = { "RUSH: CARS DROP", "PACKS AND DRIFTS" },
		halfway = { "HALF WAY", "SAVE OR RISK FOR PRIZE" },
		checkpoint = "CHECKPOINT · SAVE OR RISK", -- small line under the gate name (and under END OF THE CITY)
	},
}

-- the three zebra crossings of every road (BuildCityMap paints them; the tug signs use the same x)
function MapConfig.CrossingXs()
	local hw = MapConfig.MapHalfWidth
	return { -hw * 0.5, 0, hw * 0.5 }
end

-- text size (studs) of equal-size lines in a w x h box: the smaller of the line box height and the width fit
function MapConfig.SignTextSize(lines, w, h)
	local S = MapConfig.Signs
	local longest = 1
	for _, t in ipairs(lines) do
		longest = math.max(longest, utf8.len(t) or #t)
	end
	return math.min((h - 2 * S.pad) / #lines * 0.9, (w - 2 * S.pad) / (longest * S.charW))
end

-- hazard rectangles no sign may stand in (x1, x2, z1, z2): tug lanes, flood basins, the Rush drop yard, the river
function MapConfig.HazardRects()
	local out = {}
	local tg = MapConfig.Tug
	if tg then
		local half = tg.tug.W / 2 + 3.2
		table.insert(out, { x1 = -MapConfig.MapHalfWidth, x2 = MapConfig.MapHalfWidth, z1 = tg.zA - half, z2 = tg.zB + half, what = "tug lane" })
	end
	for _, b in ipairs(MapConfig.Flood and MapConfig.Flood.basins or {}) do
		table.insert(out, { x1 = b.x1 - 2, x2 = b.x2 + 2, z1 = b.z1 - 2, z2 = b.z2 + 2, what = "flood basin" })
	end
	local fr = MapConfig.FallingCars.rush
	if fr then
		local z0 = MapConfig.Zones[fr.zone].zMin
		table.insert(out, { x1 = -fr.half - fr.radius, x2 = fr.half + fr.radius, z1 = z0 + fr.zFrom - fr.radius - 1, z2 = z0 + fr.zTo + fr.radius + 1, what = "drop yard" })
	end
	local rv = MapConfig.River
	if rv then
		table.insert(out, { x1 = -MapConfig.MapHalfWidth, x2 = MapConfig.MapHalfWidth, z1 = rv.z1, z2 = rv.z2, what = "river / drawbridge" })
	end
	return out
end

local function inRects(rects, x1, x2, z1, z2)
	for _, r in ipairs(rects) do
		if x2 > r.x1 and x1 < r.x2 and z2 > r.z1 and z1 < r.z2 then
			return r
		end
	end
	return nil
end

-- which side of a crossing its hazard sign stands on (+1 = +x): towards the middle of the map (the middle crossing:
-- -x), unless the far sidewalk has something in the way there (a gust cover block, the far walk light at a barrier).
-- The second result is true when both sides of the far sidewalk are taken (the sign then stands behind the near one).
function MapConfig.SignSide(cx, road)
	local pref = (cx > 0.5) and { -1, 1 } or ((cx < -0.5) and { 1, -1 } or { -1, 1 })
	if not road then
		return pref[1]
	end
	local H = MapConfig.Signs.hazard
	local zf = road.z + road.width / 2 + MapConfig.SidewalkWidth / 2
	for _, side in ipairs(pref) do
		local a, b = cx + side * H.gap, cx + side * (H.gap + H.w)
		local x1, x2 = math.min(a, b) - 3, math.max(a, b) + 3
		local blocked = road.barrier ~= nil and side == -1 -- the far walk light stands at -x of a barrier crossing
		for _, gb in ipairs((MapConfig.Gust and road.zone == MapConfig.Gust.zone) and MapConfig.Gust.blocks or {}) do
			if math.abs(gb.z - zf) < 4 and gb.x + gb.w / 2 > x1 and gb.x - gb.w / 2 < x2 then
				blocked = true
			end
		end
		if not blocked then
			return side, false
		end
	end
	return pref[1], true
end

-- the hazard sign of crossing cx of `road`: centre x, z, yaw (radians; its Front face looks -z, at the player waiting
-- on the near kerb) and its footprint (x1, x2, z1, z2). Default: flat on the FAR sidewalk's back half, beside the
-- crossing: in view across the road from the waiting spot (~48 studs), never between the player and the road, low
-- enough to see the far lanes over it. zBack instead puts it behind that line, turned towards the path (the bridge
-- bank, the Rush gate strip), and so does a far sidewalk inside a hazard footprint.
function MapConfig.HazardSignSpot(road, cx, zBack)
	local S = MapConfig.Signs
	local H = S.hazard
	local side, taken = MapConfig.SignSide(cx, road)
	local rects = MapConfig.HazardRects()
	if not zBack then
		local x = cx + side * (H.gap + H.w / 2)
		local z = road.z + road.width / 2 + MapConfig.SidewalkWidth - 1.2
		local spot = { x = x, z = z, yaw = 0, x1 = x - H.w / 2, x2 = x + H.w / 2, z1 = z - 0.4, z2 = z + 0.4, flat = true, far = true }
		if not taken and not inRects(rects, spot.x1, spot.x2, spot.z1, spot.z2) then
			return spot
		end
		zBack = road.z - road.width / 2 - MapConfig.SidewalkWidth
	end
	local a = math.rad(H.yaw)
	local ex, ez = H.w / 2 * math.cos(a), H.w / 2 * math.sin(a) -- half extents of the turned board
	local x = cx + side * (H.gap + ex)
	local z = zBack - H.back
	return { x = x, z = z, yaw = side * a, x1 = x - ex, x2 = x + ex, z1 = z - ez - 0.4, z2 = z + ez + 0.4, flat = false, far = false }
end

-- traffic lights at a crossing: { x, z, yaw } on both sidewalks, on the other side from the hazard sign
function MapConfig.TrafficLightSpots(road, cx)
	local side = -MapConfig.SignSide(cx, road)
	local out = {}
	for _, s in ipairs({ -1, 1 }) do
		table.insert(out, { x = cx + side * MapConfig.Signs.light, z = road.z + s * (road.width / 2 + 4.6), yaw = (s < 0) and math.pi or 0 })
	end
	return out
end

-- every hazard / kerb sign the map builds next to a road crossing: { road, cx, key } (BuildCityMap builds exactly these)
function MapConfig.RoadSigns()
	local out = {}
	for _, r in ipairs(MapConfig.Roads) do
		if not r.rail then
			local main
			if r.laneChange then
				main = "laneChange"
			elseif r.packs then
				main = "packs"
			elseif r.drift then
				main = "drift"
			elseif r.barrier then
				main = "barrier"
			elseif r.island and r.id == MapConfig.Zones.city.roads[1] then
				main = "island"
			elseif MapConfig.Gust and r.zone == MapConfig.Gust.zone then
				main = "gust"
			elseif MapConfig.Tug and r.zone == MapConfig.Tug.zone and r.id == MapConfig.Zones[r.zone].roads[1] then
				main = "tug"
			elseif MapConfig.Flood and r.zone == MapConfig.Flood.zone and r.id == MapConfig.Zones[r.zone].roads[1] then
				main = "flood"
			end
			if main then
				table.insert(out, { road = r, cx = r.barrier and r.barrier.x or 0, key = main })
			end
			if r.packs then
				for _, cx in ipairs(MapConfig.CrossingXs()) do
					if cx ~= 0 then
						table.insert(out, { road = r, cx = cx, key = "packsSide" })
					end
				end
			end
		end
	end
	return out
end

-- the sign rules MapConfig can check (BuildCityMap's lune check covers the built map: tools / scratchpad signs check)
function MapConfig.SignErrors(errors)
	local S = MapConfig.Signs
	local H = S.hazard
	local rects = MapConfig.HazardRects()
	for key, lines in pairs(S.text) do
		if type(lines) == "table" then
			if #lines > 2 then
				table.insert(errors, "Sign " .. key .. ": more than 2 lines")
			end
			for _, t in ipairs(lines) do
				if (utf8.len(t) or #t) > S.maxChars then
					table.insert(errors, "Sign " .. key .. ": line '" .. t .. "' is longer than " .. S.maxChars .. " characters")
				end
			end
			if MapConfig.SignTextSize(lines, H.w, H.h) < S.minText then
				table.insert(errors, "Sign " .. key .. ": text under " .. S.minText .. " studs on the hazard board")
			end
		end
	end
	if H.top > 7 or H.top - H.h < 2.5 then
		table.insert(errors, "Hazard board must be low (top <= 7) and clear of the ground")
	end
	-- the arch: name big, checkpoint line small, both readable on the gate beam
	local A = S.arch
	local beamW = 2 * MapConfig.GateHalfWidth + 8
	for id, z in pairs(MapConfig.Zones) do
		local name = z.arena and (z.name .. " - BOSS") or z.name
		local nameSize = math.min(A.nameH * 0.9, (beamW - 2 * S.pad) / ((utf8.len(name) or #name) * S.charW))
		local subSize = math.min(A.subH * 0.9, (beamW - 2 * S.pad) / ((utf8.len(S.text.checkpoint) or 0) * S.charW))
		if nameSize < 2 or subSize < S.minText or A.nameH + A.subH + 2 * S.pad > A.h then
			table.insert(errors, "Gate arch of " .. id .. ": text does not fit")
		end
	end
	local xs = MapConfig.CrossingXs()
	for _, rs in ipairs(MapConfig.RoadSigns()) do
		local r = rs.road
		local sp = MapConfig.HazardSignSpot(r, rs.cx)
		local tag = string.format("Road%d %s sign", r.id, rs.key)
		for _, cx in ipairs(xs) do
			local reach = S.zebraHalf + S.clear
			if cx == 0 then
				reach = math.max(reach, S.pathHalf)
			end
			if sp.x2 > cx - reach and sp.x1 < cx + reach then
				table.insert(errors, tag .. ": on the walking path / crossing approach at x " .. cx)
			end
		end
		if not (sp.far and sp.z1 > r.z + r.width / 2) and sp.z2 > r.z - r.width / 2 - MapConfig.SidewalkWidth then
			table.insert(errors, tag .. ": stands between the kerb waiting spot and the road")
		end
		local hit = inRects(rects, sp.x1, sp.x2, sp.z1, sp.z2)
		if hit then
			table.insert(errors, tag .. ": inside the " .. hit.what)
		end
		if math.abs(sp.x) + H.w / 2 > MapConfig.MapHalfWidth - 4 then
			table.insert(errors, tag .. ": outside the walls")
		end
		-- the traffic lights: off the crossing approach, not in front of the sign from the path
		for _, tl in ipairs(MapConfig.TrafficLightSpots(r, rs.cx)) do
			if math.abs(tl.x - rs.cx) < S.zebraHalf + S.clear or (rs.cx == 0 and math.abs(tl.x) < S.pathHalf) then
				table.insert(errors, tag .. ": a traffic light stands on the crossing approach")
			end
			if (tl.x - rs.cx) * (sp.x - rs.cx) > 0 then
				table.insert(errors, tag .. ": a traffic light stands on the sign's side")
			end
		end
	end
	-- 2D line of sight (top view + height): the far traffic lights never cover the text of the arch / checkpoint board
	-- ahead, seen from the middle crossing's approach (eye y 5, 6 to 24 studs behind the near kerb)
	local TL_TOP, TL_HALF = 12.6, 0.8
	for zid, zone in pairs(MapConfig.Zones) do
		local last = zone.roads[#zone.roads] and MapConfig.Roads[zone.roads[#zone.roads]]
		if last and not last.rail and not last.barrier then
			local gz = zone.zMax + 8 -- the next gate (or the end sign)
			local bw = 2 * MapConfig.GateHalfWidth + 8 - 2 * S.pad
			local y1 = A.y - A.h / 2 + S.pad
			for _, d in ipairs({ 6, 12, 24 }) do
				local ez = last.z - last.width / 2 - MapConfig.SidewalkWidth - d
				for _, tl in ipairs(MapConfig.TrafficLightSpots(last, 0)) do
					local t = (tl.z - ez) / (gz - ez)
					if t > 0 and t < 1 then
						-- the face points whose ray passes the light's x: x_face = tl.x / t (and y at the light below its top)
						local xf = math.abs(tl.x) / t
						local yAt = 5 + t * (y1 - 5)
						if xf - TL_HALF / t < bw / 2 and yAt < TL_TOP then
							table.insert(errors, string.format("%s: a traffic light (x %.1f) covers the arch text seen from %d studs behind road %d", zid, tl.x, d, last.id))
						end
					end
				end
			end
		end
	end
end

function MapConfig.Validate()
	local errors = {}
	for _, r in ipairs(MapConfig.Roads) do
		local w = 2 * r.lanesPerSide * r.laneWidth + r.median
		if w ~= r.width then
			table.insert(errors, "Road" .. r.id .. ": width " .. r.width .. " ~= computed " .. w)
		end
	end
	-- v31 review fix: hazard roads need what their code assumes
	for _, r in ipairs(MapConfig.Roads) do
		if (r.laneChange or r.drift) and r.lanesPerSide < 2 then
			table.insert(errors, "Road" .. r.id .. ": lane changes / drifts need lanesPerSide >= 2")
		end
		if r.island then
			-- v31 City: the painted safe island (median minus its kerb) stays clear of the widest car's hit box
			local VK = require(script.Parent.VehicleKinds)
			local widest = 0
			for _, kind in ipairs(r.kinds) do
				widest = math.max(widest, VK[kind].W)
			end
			local reach = r.median / 2 + r.laneWidth / 2 - widest / 2 - 1 -- nearest z (from the road centre) a car can hit
			if reach < r.median / 2 - 0.7 + 0.25 or r.weave or r.drift or r.laneChange then
				table.insert(errors, "Road" .. r.id .. ": the safe island is inside a car's hit box")
			end
		end
		local b = r.barrier
		if b then
			local hw = MapConfig.MapHalfWidth
			local onPath = false
			for _, cx in ipairs({ 0, -hw * 0.5, hw * 0.5 }) do -- the zebra crossings (BuildCityMap)
				if math.abs(b.x - cx) <= 1 then
					onPath = true
				end
			end
			if math.abs(b.x) + b.half + 10 > hw or not onPath then
				table.insert(errors, "Road" .. r.id .. ": barrier x " .. b.x .. " is off the road or off the crossing path")
			end
		end
		for _, z in ipairs(MapConfig.WidthSteps or {}) do
			if math.abs(z - r.z) < r.width / 2 + MapConfig.SidewalkWidth then
				table.insert(errors, "Road" .. r.id .. ": a wall width step (z " .. z .. ") falls inside the road / its tunnels")
			end
		end
	end
	-- v30 ring: every garage's footprint (the shrunken plot plus the full-size platform, terminal and spawn in front
	-- of it) as oriented rectangles; none may touch another garage's, the hub, the run road or the apron, and all
	-- stay inside the plaza walls
	local hub = MapConfig.Hub
	local okLayout, BaseLayout = pcall(require, script.Parent.BaseLayout)
	if not okLayout or type(BaseLayout) ~= "table" then
		table.insert(errors, "BaseLayout failed to load: " .. tostring(BaseLayout))
		return errors
	end
	local function rect(cf, lx, lz, hx, hz)
		local c = cf:PointToWorldSpace(Vector3.new(lx, 0, lz))
		local ux, uz = cf:VectorToWorldSpace(Vector3.new(1, 0, 0)), cf:VectorToWorldSpace(Vector3.new(0, 0, 1))
		return { c = Vector2.new(c.X, c.Z), u = { Vector2.new(ux.X, ux.Z), Vector2.new(uz.X, uz.Z) }, h = { hx, hz } }
	end
	local function axisRect(x1, x2, z1, z2)
		return { c = Vector2.new((x1 + x2) / 2, (z1 + z2) / 2), u = { Vector2.new(1, 0), Vector2.new(0, 1) }, h = { (x2 - x1) / 2, (z2 - z1) / 2 } }
	end
	local function corners(r)
		local out = {}
		for _, s in ipairs({ { 1, 1 }, { 1, -1 }, { -1, -1 }, { -1, 1 } }) do
			table.insert(out, r.c + r.u[1] * (s[1] * r.h[1]) + r.u[2] * (s[2] * r.h[2]))
		end
		return out
	end
	-- separating-axis test, with `gap` studs that must stay free between the two
	local function hits(a, b, gap)
		for _, axis in ipairs({ a.u[1], a.u[2], b.u[1], b.u[2] }) do
			local function span(r)
				local lo, hi = math.huge, -math.huge
				for _, p in ipairs(corners(r)) do
					local d = p:Dot(axis)
					lo, hi = math.min(lo, d), math.max(hi, d)
				end
				return lo, hi
			end
			local a0, a1 = span(a)
			local b0, b1 = span(b)
			if a1 + gap <= b0 or b1 + gap <= a0 then
				return false
			end
		end
		return true
	end
	local function circleGap(r, x, z, rad)
		-- distance from the circle's edge to the rectangle (negative = they overlap)
		local d = Vector2.new(x, z) - r.c
		local lx, lz = d:Dot(r.u[1]), d:Dot(r.u[2])
		local qx, qz = math.max(math.abs(lx) - r.h[1], 0), math.max(math.abs(lz) - r.h[2], 0)
		return math.sqrt(qx * qx + qz * qz) - rad
	end
	local L = BaseLayout
	local feet, trapC = {}, {}
	for i = 1, #MapConfig.BaseCenters do
		local cf = L.GetBaseCFrame(i)
		local t, tm, sp = L.TrapLocal, L.TerminalLocal, L.SpawnLocal
		-- v31: the podium stands inside the plot (checked on its own below); the plot rect already covers it for the
		-- base-to-base checks
		feet[i] = {
			plot = rect(cf, 0, 0, L.PlotX / 2, L.PlotZ / 2),
			terminal = rect(cf, tm.X, tm.Z, 1.2, 2),
			spawn = rect(cf, sp.X, sp.Z, 4, 4),
		}
		local f = feet[i]
		local trap = rect(cf, t.X, t.Z, L.TrapReach, L.TrapReach) -- the plinth and every upgrade level round it
		local building = rect(cf, (L.BackWallX + L.DeckEdgeX) / 2, 0, (L.DeckEdgeX - L.BackWallX) / 2 + 0.5, L.PlotZ / 2)
		local lane = rect(cf, L.LaneX, 0, 1.5, L.PlotZ / 2) -- the drive line the cars come in on
		if math.abs(t.X) + L.TrapReach > L.PlotX / 2 - 0.5 or math.abs(t.Z) + L.TrapReach > L.PlotZ / 2 - 2 then
			table.insert(errors, "Base " .. i .. ": its podium leaves the plot (or touches the neighbour side)")
		end
		if math.abs(t.Z) < L.TrapReach + 3 then
			table.insert(errors, "Base " .. i .. ": its podium blocks the middle of the forecourt (the entrance)")
		end
		if hits(trap, building, 1) or hits(trap, lane, 0) then
			table.insert(errors, "Base " .. i .. ": its podium hits the garage building or the drive line")
		end
		if hits(f.terminal, f.plot, 1) or hits(f.terminal, trap, 4) or hits(f.spawn, trap, 6) or hits(f.spawn, f.plot, 2) then
			table.insert(errors, "Base " .. i .. ": its podium / terminal / spawn overlap the garage or each other")
		end
		local tw = cf:PointToWorldSpace(Vector3.new(t.X, 0, t.Z))
		trapC[i] = Vector2.new(tw.X, tw.Z)
	end
	-- the THROW zones (and the upgrade prompt inside them) of two podiums never overlap, nor reach another plot's podium
	for i = 1, #feet do
		for j = i + 1, #feet do
			if (trapC[i] - trapC[j]).Magnitude < 2 * L.ThrowShowRadius + 4 then
				table.insert(errors, string.format("Bases %d and %d: their podium zones overlap", i, j))
			end
		end
	end
	local road, ap = MapConfig.RunRoad, MapConfig.RunApron
	local roadRect = axisRect(-road.halfWidth - 1.2, road.halfWidth + 1.2, road.z1, road.z2) -- with its curbs
	local apronRect = axisRect(-ap.half, ap.half, ap.z1, math.min(ap.z2, MapConfig.EntryZ))
	for i, f in ipairs(feet) do
		for key, r in pairs(f) do
			for j = i + 1, #feet do
				for key2, r2 in pairs(feet[j]) do
					if hits(r, r2, 6) then
						table.insert(errors, string.format("Bases %d and %d overlap (%s / %s)", i, j, key, key2))
					end
				end
			end
			if circleGap(r, hub.x, hub.z, hub.r) < (key == "spawn" and 4 or 10) then
				table.insert(errors, string.format("Base %d %s is too close to the hub", i, key))
			end
			if hits(r, roadRect, 4) then
				table.insert(errors, string.format("Base %d %s is on the run road", i, key))
			end
			if hits(r, apronRect, 4) then
				table.insert(errors, string.format("Run apron overlaps base %d %s", i, key))
			end
			for _, p in ipairs(corners(r)) do
				if math.abs(p.X) > MapConfig.PlazaHalfWidth - 8 or p.Y < MapConfig.StartZ + 8 or p.Y > MapConfig.EntryZ - 8 then
					table.insert(errors, string.format("Base %d %s leaves the plaza", i, key))
					break
				end
			end
		end
	end
	if hub.z - hub.r < MapConfig.StartZ or hub.z + hub.r > MapConfig.EntryZ then
		table.insert(errors, "Hub outside the plaza")
	end
	if math.abs(road.z1 - (hub.z + hub.r)) > 1 or road.z2 ~= ap.z1 or road.halfWidth > ap.half then
		table.insert(errors, "Run road must run from the hub's north edge to the run apron")
	end
	-- v26 run start: the arch opening sits inside the fence opening
	if MapConfig.EntryHalfWidth < 40 then
		table.insert(errors, "Entry fence opening is narrower than the arch")
	end
	if ap.z1 >= MapConfig.EntryZ or ap.z2 <= MapConfig.EntryZ + 4 or ap.z2 >= MapConfig.Roads[1].z - MapConfig.Roads[1].width / 2 - MapConfig.SidewalkWidth then
		table.insert(errors, "Run apron must cross the arch and stop before the first road")
	end
	-- v31 narrowing: the run zones fit inside the plaza width, and the docks extras stay inside the narrowed walls
	local HW = MapConfig.MapHalfWidth
	if HW > MapConfig.PlazaHalfWidth or HW < MapConfig.EntryHalfWidth + 40 then
		table.insert(errors, "MapHalfWidth must sit between the entry opening and the plaza width")
	end
	local dv = MapConfig.Docks.vault
	if dv.x2 > HW - 12 or MapConfig.Docks.canal.crossX - MapConfig.Docks.canal.crossW / 2 < -HW + 6 then
		table.insert(errors, "Docks vault / canal crossing leave the narrowed run area")
	end
	for _, b in ipairs(MapConfig.River.bridges) do
		if math.abs(b.x) + b.w / 2 > HW - 20 then
			table.insert(errors, "River bridge at x " .. b.x .. " is too close to the wall")
		end
	end
	-- v31 batch 2 review: bridge / drift / gust timing and geometry
	local VKs = require(script.Parent.VehicleKinds)
	local function widest(r)
		local w = 0
		for _, kind in ipairs(r.kinds) do
			w = math.max(w, VKs[kind].W)
		end
		return w
	end
	local br = MapConfig.Bridge
	if br then
		for _, sp in ipairs(br.spans) do
			if sp.z2 - sp.z1 <= 0 then
				table.insert(errors, "Bridge: a leaf has no length")
			end
		end
		if br.up <= 0 or br.island >= (MapConfig.River.z2 - MapConfig.River.z1) then
			table.insert(errors, "Bridge: up time <= 0 or the island is longer than the river")
		end
	end
	for _, r in ipairs(MapConfig.Roads) do
		if r.drift then
			local dr = r.drift
			local reach = r.median / 2 + r.laneWidth / 2 - widest(r) / 2 - 1
			if dr.every - dr.dur - dr.preview - 1 <= 0 or reach < r.median / 2 then
				table.insert(errors, "Road" .. r.id .. ": drift timing does not fit, or a car's hit box reaches the median")
			end
		end
	end
	local gu = MapConfig.Gust
	if gu then
		for _, b in ipairs(gu.blocks) do
			for _, rid in ipairs(MapConfig.Zones[gu.zone].roads) do
				local r = MapConfig.Roads[rid]
				local rel = math.abs(b.z - r.z)
				local onMedian = rel + b.d / 2 <= r.median / 2 - 0.5
				local offRoad = rel - b.d / 2 >= r.width / 2
				if not onMedian and not offRoad then
					table.insert(errors, string.format("Gust block at x %d z %.1f is in a lane or overhangs the median", b.x, b.z))
				end
			end
		end
	end
	-- v31 Storm: basins stay off every road and sidewalk (and the checkpoint), the warning is >= 1.5 s, water only slows
	local fl = MapConfig.Flood
	if fl then
		local zone = MapConfig.Zones[fl.zone]
		if fl.warn < 1.5 or fl.slow <= 0 or fl.slow >= 1 or fl.floor <= 0 or fl.dry + fl.warn + fl.rise + fl.full + fl.drain ~= fl.period then
			table.insert(errors, "Flood timing / slow factor out of range")
		end
		for i, b in ipairs(fl.basins) do
			if b.z1 < zone.zMin + 2 or b.z2 > zone.zMax - 12 or math.abs(b.x1) > HW - 8 or math.abs(b.x2) > HW - 8 then
				table.insert(errors, "Flood basin " .. i .. " leaves the storm district")
			end
			for _, rid in ipairs(zone.roads) do
				local r = MapConfig.Roads[rid]
				local half = r.width / 2 + MapConfig.SidewalkWidth + 1
				if b.z2 > r.z - half and b.z1 < r.z + half then
					table.insert(errors, "Flood basin " .. i .. " touches road " .. rid)
				end
			end
		end
	end
	-- v31 Rush: the drop yard (rings included) stays between the gate's safe strip and the first road's sidewalk
	local fr = MapConfig.FallingCars.rush
	if fr then
		local zone = MapConfig.Zones[fr.zone]
		local rA = MapConfig.Roads[zone.roads[1]]
		if fr.zFrom - fr.radius < 12 or zone.zMin + fr.zTo + fr.radius > rA.z - rA.width / 2 - MapConfig.SidewalkWidth or fr.half + fr.radius ~= HW - 8 or fr.warn < 1.5 then
			table.insert(errors, "Rush drop yard overlaps the gate strip, the first road or the walls, is not wall to wall (or warns < 1.5 s)")
		end
		if not (rA.packs and MapConfig.Roads[zone.roads[2]].drift) then
			table.insert(errors, "Rush: road 1 must run packs and road 2 drifts")
		end
	end
	-- v31 Airport tug: its path keeps every unit's box inside the apron block (never on a road or a sidewalk), starts
	-- and ends behind the walls, and one run (whole train) fits in a period
	local tg = MapConfig.Tug
	if tg then
		local L = math.max(tg.tug.L, tg.trailer.L)
		local Wd = math.max(tg.tug.W, tg.trailer.W)
		local total = 0
		for i = 1, #tg.path - 1 do
			local a, b = tg.path[i], tg.path[i + 1]
			local d = b - a
			total = total + d.Magnitude
			local u = d.Unit
			local ext = math.abs(u.Y) * L / 2 + math.abs(u.X) * Wd / 2
			if math.min(a.Y, b.Y) - ext < tg.b1 + 1 or math.max(a.Y, b.Y) + ext > tg.b2 - 1 then
				table.insert(errors, "Airport tug path segment " .. i .. " leaves the apron block")
			end
		end
		local train = tg.tug.L + tg.trailers[2] * (tg.hitch + tg.trailer.L)
		if tg.period * tg.speed < total + train + 2 * tg.speed then
			table.insert(errors, "Airport tug: a run does not fit in its period")
		end
		if math.abs(tg.path[1].X) < HW + 20 or math.abs(tg.path[#tg.path].X) < HW + 20 then
			table.insert(errors, "Airport tug path must start and end behind the walls")
		end
	end
	for _, key in ipairs({ "Shop", "DonateStall", "MagnatPodium", "Leaderboard", "Tony" }) do
		local s = MapConfig[key]
		if not s or math.sqrt((s.x - hub.x) ^ 2 + (s.z - hub.z) ^ 2) > hub.r - 4 then
			table.insert(errors, key .. " is not on the hub ring")
		end
	end
	MapConfig.SignErrors(errors) -- v32 signs
	return errors
end

return MapConfig
