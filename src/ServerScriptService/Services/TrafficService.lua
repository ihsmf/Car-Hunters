local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MapConfig = require(Shared:WaitForChild("MapConfig"))
local Net = require(Shared:WaitForChild("Net"))
local TrafficMath = require(Shared:WaitForChild("TrafficMath"))
local VehicleKinds = require(Shared:WaitForChild("VehicleKinds"))
local EconomyConfig = require(Shared:WaitForChild("EconomyConfig"))

local Traffic = {}
local S

function Traffic.Init(hub)
	S = hub
end

-- Returns the lane whose car overlaps pos at time t (margin widens the hitbox).
function Traffic.HitTest(pos, t, roadIdx, margin)
	margin = margin or 0
	local groundY = MapConfig.RoadTopY
	for _, lane in ipairs(TrafficMath.RoadLanes[roadIdx]) do
		if math.abs(pos.Z - lane.z) < 7 + (lane.weaveA or 0) + (lane.lcA or 0) + (lane.driftA or 0) + 24 + margin then
			for k = 1, lane.count do
				local kind = VehicleKinds[lane.kinds[k]]
				local dz = math.abs(pos.Z - TrafficMath.CarZ(lane, k, t))
				local x = TrafficMath.CarX(lane, k, t)
				if math.abs(pos.X - x) <= kind.L / 2 + 1.0 + margin and dz <= kind.W / 2 + 1.0 + margin and pos.Y < groundY + kind.H + 2.5 then
					return lane
				end
			end
		end
	end
	return nil
end

-- v31 Airport: the baggage tug and its trailers (TrafficMath.TugUnits, the same boxes the client draws)
function Traffic.HitAny(pos, t, roadIdx, margin)
	if roadIdx then
		local lane = Traffic.HitTest(pos, t, roadIdx, margin)
		if lane then
			return lane
		end
	end
	local dir = TrafficMath.TugHit(pos, t, margin)
	return dir and { dir = dir } or nil
end

-- Instant death: one touch = WRECKED, carried loot of this run is lost (InventoryService.OnDeath).
local function wreck(player, s, hum, lane)
	s.lastHit = os.clock()
	if S.Shop.TryAirbag(s) then
		-- airbag pops: knocked back, shielded for a moment, loot kept
		s.protectedUntil = os.clock() + 1.5
		Net.Get("HitFx"):FireClient(player, Vector3.new(lane and lane.dir or 1, 0, 0), "airbag")
		S.Data.Push(player)
		return
	end
	Net.Get("HitFx"):FireClient(player, Vector3.new(lane and lane.dir or 1, 0, 0), "wrecked")
	hum.Health = 0
end

local function eligible(player)
	local s = S.Data.Get(player)
	local now = os.clock()
	-- owner GOD MODE (OwnerService): never hit
	if s and s.ready and not (s.owner and s.owner.god) and now > s.protectedUntil and now - s.lastHit >= EconomyConfig.HitCooldown then
		local hrp, hum = S.Data.GetRoot(player)
		if hrp then
			local pos = hrp.Position
			local ri = TrafficMath.RoadAtZ(pos.Z, 3)
			local tug = MapConfig.Tug and pos.Z > MapConfig.Tug.b1 - 4 and pos.Z < MapConfig.Tug.b2 + 4 -- v31 airport apron
			if (ri or tug) and math.abs(pos.X) <= MapConfig.MapHalfWidth + 6 then
				return s, hum, pos, ri
			end
		end
	end
	return nil
end

-- v33 CLOSE CALL: within 3 studs of a car without a hit = +1 toward the combo (once per 2.5 s)
local CLOSE_MARGIN, CLOSE_GAP, CLOSE_BONUS = 3, 2.5, 1
local CLOSE_MAX = 6 -- per run: no farming a combo while standing next to a lane
-- only a player actually crossing (moving along Z at a running pace) earns a CLOSE CALL
local function movingAcross(player)
	local hrp = S.Data.GetRoot(player)
	return hrp ~= nil and math.abs(hrp.AssemblyLinearVelocity.Z) > 8
end

function Traffic.Start()
	-- client reports what it saw; server re-checks the recent past with a small tolerance
	Net.Get("TrafficHit").OnServerEvent:Connect(function(player)
		local s, hum, pos, ri = eligible(player)
		if not s then
			return
		end
		local t = TrafficMath.Now() -- v31: traffic clock (Slow Traffic event)
		for back = 0, 0.5, 0.1 do
			local lane = Traffic.HitAny(pos, t - back, ri, 2.5)
			if lane then
				wreck(player, s, hum, lane)
				return
			end
		end
	end)
	-- authoritative fallback
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc = acc + dt
		if acc < EconomyConfig.TrafficTickRate then
			return
		end
		acc = 0
		local t = TrafficMath.Now() -- v31: traffic clock (Slow Traffic event)
		for _, player in ipairs(Players:GetPlayers()) do
			local s, hum, pos, ri = eligible(player)
			if s then
				local lane = Traffic.HitAny(pos, t, ri, 0)
				if lane then
					wreck(player, s, hum, lane)
				elseif ri and s.run and (s.run.picked or 0) > 0 and os.clock() - (s.closeAt or 0) > CLOSE_GAP
					and (s.run.closeCalls or 0) < CLOSE_MAX and movingAcross(player)
					and Traffic.HitTest(pos, t, ri, CLOSE_MARGIN) then
					-- v33 CLOSE CALL: a car just missed a player carrying loot. Paid 0.7 s later, only if still alive.
					s.closeAt = os.clock()
					s.run.closeCalls = (s.run.closeCalls or 0) + 1 -- s.run resets on bank / crash
					local hitBefore = s.lastHit
					task.delay(0.7, function()
						if player.Parent and s.run and s.lastHit == hitBefore and hum.Health > 0 and (s.run.picked or 0) > 0 then
							s.run.picked = s.run.picked + CLOSE_BONUS
							s.run.mult = S.Inventory.ComboMult(s.run.picked)
							S.Data.Notify(player, "closeCall", { CLOSE_BONUS }, "good")
							S.Data.Push(player)
						end
					end)
				end
			end
		end
	end)
end

-- shared instant death for bosses, rivers, etc. (airbag still applies; owner GOD MODE: never)
function Traffic.Wreck(player, dirX)
	local s = S.Data.Get(player)
	local _, hum = S.Data.GetRoot(player)
	local now = os.clock()
	if s and s.ready and hum and hum.Health > 0 and not (s.owner and s.owner.god) and now > s.protectedUntil and now - s.lastHit >= EconomyConfig.HitCooldown then
		wreck(player, s, hum, { dir = dirX or 1 })
		return true
	end
	return false
end

function Traffic.Protect(player, seconds)
	local s = S.Data.Get(player)
	if s then
		s.protectedUntil = math.max(s.protectedUntil, os.clock() + seconds)
	end
end

return Traffic
