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

function Fall.Drop(pos)
	if Fall.current then
		return false
	end
	local kind = cfg.kinds[rng:NextInteger(1, #cfg.kinds)]
	Fall.current = { pos = pos, hit = now() + cfg.warn, kind = kind }
	Net.Get("FallingCar"):FireAllClients({ pos = pos, hit = Fall.current.hit, warn = cfg.warn, radius = cfg.radius, kind = kind })
	return true
end

local function impact(c)
	for _, p in ipairs(Players:GetPlayers()) do
		local hrp = S.Data.GetRoot(p)
		if hrp then
			local d = Vector3.new(hrp.Position.X - c.pos.X, 0, hrp.Position.Z - c.pos.Z)
			if d.Magnitude <= cfg.radius - 1.5 and hrp.Position.Y < c.pos.Y + 9 then -- 1.5 studs of ping slack: a player who stepped out on screen is not hit
				local dirX = math.sign(d.X)
				S.Traffic.Wreck(p, dirX ~= 0 and dirX or 1)
			end
		end
	end
end

-- one tick (Heartbeat; the harness calls it directly)
function Fall.Step()
	local t = now()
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

function Fall.Start()
	RunService.Heartbeat:Connect(Fall.Step)
end

return Fall
