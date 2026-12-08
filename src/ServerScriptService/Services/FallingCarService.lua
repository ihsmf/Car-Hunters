-- Highway hazard: traffic cars fall from the sky. The server picks a spot on a road near a player in the district,
-- broadcasts it (FallingCar: pos, kind, hit = server time of impact) and, at the impact moment, wrecks only the
-- players inside the ring (Traffic.Wreck: airbag, GOD MODE and spawn protection all apply). One car at a time.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local MapConfig = require(Shared:WaitForChild("MapConfig"))

local Fall = {}
local S
local cfg = MapConfig.FallingCars
local rng = Random.new()
Fall.current = nil -- { pos, hit, kind }
Fall.nextAt = 0

function Fall.Init(hub)
	S = hub
end

local function now()
	return Workspace:GetServerTimeNow()
end

local function roadsOf(zoneId)
	local zone = MapConfig.Zones[zoneId]
	local out = {}
	for _, id in ipairs(zone and zone.roads or {}) do
		for _, r in ipairs(MapConfig.Roads) do
			if r.id == id then
				table.insert(out, r)
			end
		end
	end
	return out
end

-- a spot on the road nearest to the player, a little to the side so it reads as a warning, not an execution
local function pickSpot(pos)
	local best, bd
	for _, r in ipairs(roadsOf(cfg.zone)) do
		local d = math.abs(r.z - pos.Z)
		if not bd or d < bd then
			best, bd = r, d
		end
	end
	if not best then
		return nil
	end
	local hz = best.width / 2 - cfg.radius * 0.6
	local x = pos.X + rng:NextNumber(-cfg.spread, cfg.spread)
	x = math.clamp(x, -MapConfig.MapHalfWidth + 12, MapConfig.MapHalfWidth - 12)
	return Vector3.new(x, 0.2, best.z + rng:NextNumber(-hz, hz))
end

-- v31 Rush section 1: a second, independent channel on the Rush DROP YARD (MapConfig.FallingCars.rush), one car at a
-- time there too. The highway channel is Fall itself (Fall.current / Fall.nextAt, unchanged).
local rcfg = cfg.rush
Fall.rush = { current = nil, nextAt = 0 }

function Fall.Drop(pos, ch)
	ch = ch or Fall
	if ch.current then
		return false
	end
	local c = (ch == Fall) and cfg or rcfg
	local kind = cfg.kinds[rng:NextInteger(1, #cfg.kinds)]
	ch.current = { pos = pos, hit = now() + c.warn, kind = kind, radius = c.radius }
	Net.Get("FallingCar"):FireAllClients({ pos = pos, hit = ch.current.hit, warn = c.warn, radius = c.radius, kind = kind })
	return true
end

-- the Rush yard band (world z) and a spot in it near a player: never in the first zFrom studs after the gate
local function rushBand()
	local zone = MapConfig.Zones[rcfg.zone]
	return zone.zMin + rcfg.zFrom, zone.zMin + rcfg.zTo
end
local function rushSpot(pos)
	local z1, z2 = rushBand()
	local x = math.clamp(pos.X + rng:NextNumber(-rcfg.spread, rcfg.spread), -rcfg.half, rcfg.half)
	local z = math.clamp(pos.Z + rng:NextNumber(-6, 10), z1, z2)
	return Vector3.new(x, 0.2, z)
end

local function impact(c)
	for _, p in ipairs(Players:GetPlayers()) do
		local hrp = S.Data.GetRoot(p)
		if hrp then
			local d = Vector3.new(hrp.Position.X - c.pos.X, 0, hrp.Position.Z - c.pos.Z)
			if d.Magnitude <= (c.radius or cfg.radius) - 1.5 and hrp.Position.Y < c.pos.Y + 9 then -- 1.5 studs of ping slack: a player who stepped out on screen is not hit
				local dirX = math.sign(d.X)
				S.Traffic.Wreck(p, dirX ~= 0 and dirX or 1)
			end
		end
	end
end

-- one tick (Heartbeat; the harness calls it directly)
local function rushStep(t)
	local ch = Fall.rush
	local c = ch.current
	if c then
		if t >= c.hit then
			ch.current = nil
			impact(c)
			ch.nextAt = t + rng:NextNumber(rcfg.every[1], rcfg.every[2])
		end
		return
	end
	if t < ch.nextAt then
		return
	end
	local zone = MapConfig.Zones[rcfg.zone]
	local _, z2 = rushBand()
	local inYard = {}
	for _, p in ipairs(Players:GetPlayers()) do
		local hrp = S.Data.GetRoot(p)
		-- anyone from the gate to the yard's far edge (the watchers at the gate see the rings land ahead of them)
		if hrp and hrp.Position.Z >= zone.zMin - 8 and hrp.Position.Z <= z2 + 6 then
			table.insert(inYard, hrp.Position)
		end
	end
	if #inYard == 0 then
		ch.nextAt = t + 1
		return
	end
	Fall.Drop(rushSpot(inYard[rng:NextInteger(1, #inYard)]), ch)
end

function Fall.Step()
	local t = now()
	if rcfg then
		rushStep(t)
	end
	local c = Fall.current
	if c then
		if t >= c.hit then
			Fall.current = nil
			impact(c)
			Fall.nextAt = t + rng:NextNumber(cfg.every[1], cfg.every[2])
		end
		return
	end
	if t < Fall.nextAt then
		return
	end
	local inZone = {}
	for _, p in ipairs(Players:GetPlayers()) do
		local hrp = S.Data.GetRoot(p)
		if hrp and MapConfig.ZoneAt(hrp.Position.Z) == cfg.zone then
			table.insert(inZone, hrp.Position)
		end
	end
	if #inZone == 0 then
		Fall.nextAt = t + 1
		return
	end
	local spot = pickSpot(inZone[rng:NextInteger(1, #inZone)])
	if spot then
		Fall.Drop(spot)
	end
end

-- Studio test trigger: a car right at the player's feet (after the current one lands)
function Fall.Force(player)
	local hrp = S.Data.GetRoot(player)
	if hrp then
		Fall.Drop(Vector3.new(hrp.Position.X, 0.2, hrp.Position.Z))
	end
end

-- Studio test trigger (Alt+-): a car on the Rush drop yard near the player (or its middle)
function Fall.ForceRush(player)
	local hrp = S.Data.GetRoot(player)
	local z1, z2 = rushBand()
	local pos = hrp and hrp.Position or Vector3.new(0, 0, (z1 + z2) / 2)
	Fall.Drop(Vector3.new(math.clamp(pos.X, -rcfg.half, rcfg.half), 0.2, math.clamp(pos.Z + 8, z1, z2)), Fall.rush)
end

function Fall.Start()
	RunService.Heartbeat:Connect(Fall.Step)
end

return Fall
