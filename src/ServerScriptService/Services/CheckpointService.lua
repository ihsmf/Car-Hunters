-- District checkpoints: at the far end of every district a player carrying loot chooses
--   SAVE & GO HOME  -> loot is banked right here and the player is teleported to the garage
--   RISK IT         -> teleported to the start of the next district (must be unlocked); loot stays at risk,
--                      the run's risk multiplier grows by +0.5 (applied when the loot is finally banked).
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local MapConfig = require(Shared:WaitForChild("MapConfig"))
local BaseLayout = require(Shared:WaitForChild("BaseLayout"))
local EconomyConfig = require(Shared:WaitForChild("EconomyConfig"))
local TrafficMath = require(Shared:WaitForChild("TrafficMath"))

local CP = {}
local S
local pads = {}
CP.RiskStep = 0.5
CP.MaxRisk = 4

function CP.Init(hub)
	S = hub
end

local function nextZone(zid)
	local i = MapConfig.ZoneIndex(zid)
	return MapConfig.ZoneOrder[i + 1]
end

-- v31 Rush half-way pad (attribute Mid): SAVE banks and goes home as usual; RISK keeps you where you are (no
-- teleport), raises the run's risk like any RISK and opens the RISK PRIZE parts behind the last road for a while
-- (session only: no save key). Crossing it with nothing to lose opens them too.
CP.PrizeWindow = 180
function CP.HasPrize(s)
	return s ~= nil and s.rushPrize ~= nil and os.clock() - s.rushPrize < CP.PrizeWindow
end

local function offer(player, pad)
	local s = S.Data.Get(player)
	if not s or not s.ready then
		return
	end
	local mid = pad:GetAttribute("Mid") == true
	if S.Inventory.CarriedTotal(s) <= 0 and not s.heavy then
		if mid then
			s.rushPrize = os.clock()
		end
		return
	end
	local zid = pad:GetAttribute("ZoneId")
	local key = mid and (zid .. "_mid") or zid
	local now = os.clock()
	if s.checkpoint and s.checkpoint.key == key and now - s.checkpoint.at < 6 then
		return
	end
	if mid and s.run and s.run.midRisk then
		return -- RISK at half-way is once per run (s.run resets on bank / crash): no farming the risk multiplier here
	end
	if mid then
		s.checkpoint = { zone = zid, key = key, at = now, pad = pad, mid = true }
		local risk = (s.run and s.run.risk) or 1
		Net.Get("CheckpointOffer"):FireClient(player, {
			zone = zid, mid = true, nextOpen = true, carried = S.Inventory.CarriedTotal(s), combo = (s.run and s.run.mult) or 1,
			risk = risk, nextRisk = math.min(CP.MaxRisk, risk + CP.RiskStep), heavy = s.heavy,
		})
		return
	end
	local nz = nextZone(zid)
	local open = nz ~= nil and S.Zone.IsUnlocked(s, nz)
	local req = nz and EconomyConfig.ZoneUnlock[nz]
	s.checkpoint = { zone = zid, key = key, at = now, pad = pad }
	local risk = (s.run and s.run.risk) or 1
	Net.Get("CheckpointOffer"):FireClient(player, {
		zone = zid, nextZone = nz, nextOpen = open, price = req and req.cost or nil,
		carried = S.Inventory.CarriedTotal(s), combo = (s.run and s.run.mult) or 1,
		risk = risk, nextRisk = math.min(CP.MaxRisk, risk + CP.RiskStep),
		heavy = s.heavy, prize = S.Docks and S.Docks.PrizeInfo(zid) or nil, -- v31 docks: rare part behind the timed gate
	})
end

function CP.Choose(player, choice)
	local s = S.Data.Get(player)
	local cp = s and s.checkpoint
	if not cp or not s.ready or (choice ~= "save" and choice ~= "risk") then
		return
	end
	s.checkpoint = nil
	local hrp = S.Data.GetRoot(player)
	if not hrp or math.abs(hrp.Position.Z - cp.pad.Position.Z) > 60 or os.clock() - cp.at > 20 then -- (z only: the pads span the width)
		return
	end
	if TrafficMath.RoadAtZ(hrp.Position.Z, 3) ~= nil then
		S.Data.Notify(player, "checkpointRoad", nil, "warn") -- no SAVE escape hatch from the middle of a road
		return
	end
	if S.Inventory.CarriedTotal(s) <= 0 and not s.heavy then
		return
	end
	if choice == "save" then
		S.Inventory.Bank(player)
		local target = BaseLayout.ToWorld(s.baseIndex, BaseLayout.SpawnLocal) + Vector3.new(0, 4, 0)
		hrp.AssemblyLinearVelocity = Vector3.zero
		local trap = BaseLayout.ToWorld(s.baseIndex, BaseLayout.TrapLocal) -- v30: home facing your platform
		hrp.CFrame = CFrame.lookAt(target, Vector3.new(trap.X, target.Y, trap.Z))
		S.Traffic.Protect(player, 1.5)
		Net.Get("CheckpointFx"):FireClient(player, { choice = "save" })
	elseif cp.mid then
		-- Rush half-way RISK: stay, risk up, the prize parts open
		s.run = s.run or { picked = 0, mult = 1 }
		s.run.risk = math.min(CP.MaxRisk, (s.run.risk or 1) + CP.RiskStep)
		s.run.midRisk = true
		s.rushPrize = os.clock()
		S.Data.Notify(player, "riskOn", { s.run.risk, MapConfig.Zones[cp.zone].name }, "warn")
		Net.Get("CheckpointFx"):FireClient(player, { choice = "risk", risk = s.run.risk, zone = cp.zone, mid = true })
		S.Data.Push(player)
	else
		local nz = nextZone(cp.zone)
		if not nz or not S.Zone.IsUnlocked(s, nz) then
			S.Data.Notify(player, "zoneLocked", nil, "warn")
			return
		end
		s.run = s.run or { picked = 0, mult = 1 }
		s.run.risk = math.min(CP.MaxRisk, (s.run.risk or 1) + CP.RiskStep)
		local target = MapConfig.ZoneSpawn(nz) + Vector3.new(math.random(-6, 6), 0, 0)
		hrp.AssemblyLinearVelocity = Vector3.zero
		hrp.CFrame = CFrame.lookAt(target, target + Vector3.new(0, 0, 1)) -- deeper into the run: facing +Z, down the road
		S.Traffic.Protect(player, 2.5)
		S.Data.Notify(player, "riskOn", { s.run.risk, MapConfig.Zones[nz].name }, "warn")
		Net.Get("CheckpointFx"):FireClient(player, { choice = "risk", risk = s.run.risk, zone = nz })
		S.Data.Push(player)
	end
end

function CP.Start()
	task.spawn(function()
		local map = workspace:WaitForChild("GeneratedMap", 60)
		if not map then
			return
		end
		local function hook(pad)
			if pads[pad] then
				return
			end
			pads[pad] = true
			pad.Touched:Connect(function(hit)
				local player = Players:GetPlayerFromCharacter(hit.Parent)
				if player then
					offer(player, pad)
				end
			end)
		end
		for _, pad in ipairs(CollectionService:GetTagged("Checkpoint")) do
			hook(pad)
		end
		CollectionService:GetInstanceAddedSignal("Checkpoint"):Connect(hook)
	end)
end

return CP
