-- Docks extras (MapConfig.Docks; geometry from BuildCityMap.buildDocksExtras):
--   vault gate: open gateOpen s, shut gateClosed s, in a loop. Replicated on the gate model: GateOpen (bool) and
--               GateUntil (server time of the next switch), so the sign timer is the same for everyone. The gate
--               lifts / lowers slowly and never wrecks; the yard's rear opening (onto the truck road) is always open.
--   prize:      a rare heavy part (PartConfig.Heavy) on the pedestal; taken -> a new one after prizeRespawn s.
--               PrizeSpot attribute PrizeId = what is there now (nil while empty).
--   ship:       away -> warn (beacons + horn, ShipUntil countdown) -> in -> berth (across the gangway) -> out -> away.
--               ShipState / ShipUntil on the ShipLane part. The hull blocks; it never wrecks.
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MapConfig = require(Shared:WaitForChild("MapConfig"))

local Docks = {}
local S
local D = MapConfig.Docks
local rng = Random.new()
local gate, spot, lane, ship
local gateClosedCF, gateY = nil, 0
local LIFT = 11 -- the gate rises this high to open (clear of any player)

function Docks.Init(hub)
	S = hub
end

local function now()
	return Workspace:GetServerTimeNow()
end

-- ---------------------------------------------------------------- gate
function Docks.SetGate(open, dur)
	if not gate then
		return
	end
	gate:SetAttribute("GateOpen", open)
	gate:SetAttribute("GateUntil", now() + (dur or (open and D.gateOpen or D.gateClosed)))
end

function Docks.GateOpen()
	return gate ~= nil and gate:GetAttribute("GateOpen") == true
end

-- for the checkpoint card in the docks: what is behind the gate and for how long the gate stays as it is
function Docks.PrizeInfo(zid)
	if zid ~= "docks" or not gate or not spot then
		return nil
	end
	return { id = spot:GetAttribute("PrizeId"), open = gate:GetAttribute("GateOpen"), untilT = gate:GetAttribute("GateUntil") }
end

local function stepGate(dt)
	if not gate then
		return
	end
	if now() >= (gate:GetAttribute("GateUntil") or 0) then
		Docks.SetGate(not Docks.GateOpen())
	end
	-- lift / lower slowly (about 1.5 s)
	local want = Docks.GateOpen() and LIFT or 0
	if gateY ~= want then
		gateY = want > gateY and math.min(want, gateY + dt * 8) or math.max(want, gateY - dt * 8)
		gate:PivotTo(gateClosedCF + Vector3.new(0, gateY, 0))
	end
end

-- ---------------------------------------------------------------- prize
local function pickPrize()
	local x, acc = rng:NextNumber(), 0
	for _, e in ipairs(D.prizes) do
		acc = acc + e[2]
		if x < acc then
			return e[1]
		end
	end
	return D.prizes[1][1]
end

function Docks.SpawnPrize()
	if not spot or spot:GetAttribute("PrizeId") then
		return
	end
	local id = pickPrize()
	spot:SetAttribute("PrizeId", id)
	local top = spot.CFrame * CFrame.new(0, spot.Size.Y / 2, 0)
	S.Heavy.SpawnPickup(id, top * CFrame.Angles(0, math.pi / 2, 0), function()
		spot:SetAttribute("PrizeId", nil)
		task.delay(D.prizeRespawn, Docks.SpawnPrize)
	end)
end

-- ---------------------------------------------------------------- ship
local function buildShip()
	local props = ServerStorage:FindFirstChild("BuilderAssets")
	props = props and props:FindFirstChild("Props")
	local tpl = props and props:FindFirstChild("R_ContainerShip")
	local L, W = D.ship.len, D.ship.width
	local m
	if tpl then
		m = tpl:Clone()
	else
		m = Instance.new("Model")
		local function add(name, size, cf, color, collide)
			local p = Instance.new("Part")
			p.Name = name
			p.Size = size
			p.CFrame = cf
			p.Color = color
			p.Material = Enum.Material.SmoothPlastic
			p.CanCollide = collide == true
			p.Parent = m
			return p
		end
		add("Hull", Vector3.new(L, 5, W), CFrame.new(0, 1.5, 0), Color3.fromRGB(40, 60, 90))
		add("HullStripe", Vector3.new(L + 0.1, 0.8, W + 0.1), CFrame.new(0, 0.2, 0), Color3.fromRGB(190, 40, 40))
		add("Bow", Vector3.new(6, 5, W * 0.7), CFrame.new(L / 2 + 2, 1.5, 0) * CFrame.Angles(0, math.rad(45), 0), Color3.fromRGB(40, 60, 90))
		add("Bridge", Vector3.new(7, 8, W - 1), CFrame.new(-L / 2 + 5, 8, 0), Color3.fromRGB(235, 235, 240))
		add("Funnel", Vector3.new(2.6, 4, 2.6), CFrame.new(-L / 2 + 3, 13, 0), Color3.fromRGB(255, 190, 40))
		local cols = { Color3.fromRGB(220, 70, 50), Color3.fromRGB(50, 120, 200), Color3.fromRGB(240, 190, 50), Color3.fromRGB(70, 160, 90) }
		for i = 0, 5 do
			for j = 0, 1 do
				add("Container", Vector3.new(7.6, 3, W * 0.42), CFrame.new(-L / 2 + 13 + i * 8, 5.5 + j * 3, (j - 0.5) * W * 0.46), cols[(i + j) % 4 + 1])
			end
		end
		m.WorldPivot = CFrame.new()
	end
	m.Name = "ContainerShip"
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
		end
	end
	-- one solid blocker for the whole hull (simple, reliable collision)
	local block = Instance.new("Part")
	block.Name = "ShipBlocker"
	block.Size = Vector3.new(L + 4, 12, W)
	block.CFrame = m:GetPivot() * CFrame.new(0, 6, 0)
	block.Transparency = 1
	block.Anchored = true
	block.CanCollide = true
	block.Parent = m
	m.Parent = Workspace
	return m
end

local function shipX()
	local st = lane:GetAttribute("ShipState")
	local outX, berthX = lane:GetAttribute("OutX"), lane:GetAttribute("BerthX")
	local untilT = lane:GetAttribute("ShipUntil") or 0
	local travel = math.abs(berthX - outX) / D.ship.speed
	local a = 1 - math.clamp((untilT - now()) / travel, 0, 1)
	a = a * a * (3 - 2 * a) -- ease in / out
	if st == "in" then
		return outX + (berthX - outX) * a
	elseif st == "berth" then
		return berthX
	elseif st == "out" then
		return berthX + (outX - berthX) * a
	end
	return outX
end
Docks.ShipX = shipX

function Docks.SetShip(state, dur)
	lane:SetAttribute("ShipState", state)
	lane:SetAttribute("ShipUntil", now() + dur)
end

local function stepShip()
	if not lane then
		return
	end
	if now() >= (lane:GetAttribute("ShipUntil") or 0) then
		local st = lane:GetAttribute("ShipState")
		local travel = math.abs(lane:GetAttribute("BerthX") - lane:GetAttribute("OutX")) / D.ship.speed
		if st == "away" then
			Docks.SetShip("warn", D.ship.warn)
		elseif st == "warn" then
			Docks.SetShip("in", travel)
		elseif st == "in" then
			Docks.SetShip("berth", D.ship.berth)
		elseif st == "berth" then
			Docks.SetShip("out", travel)
		else
			Docks.SetShip("away", rng:NextNumber(D.ship.away[1], D.ship.away[2]))
		end
	end
	if ship then
		ship:PivotTo(CFrame.new(shipX(), 0, lane.Position.Z))
	end
end

-- Studio test trigger: gate open now with a full timer (and the ship warning, to see both)
function Docks.Test()
	Docks.SetGate(true)
	if lane and lane:GetAttribute("ShipState") == "away" then
		Docks.SetShip("warn", D.ship.warn)
	end
	Docks.SpawnPrize()
end

function Docks.Start()
	task.spawn(function()
		local map = Workspace:WaitForChild("GeneratedMap", 60)
		if not map then
			return
		end
		task.wait(1)
		gate = CollectionService:GetTagged("DocksGate")[1]
		spot = CollectionService:GetTagged("DocksPrizeSpot")[1]
		lane = CollectionService:GetTagged("ShipLane")[1]
		if gate then
			gateClosedCF = gate:GetPivot()
			Docks.SetGate(true)
		end
		if spot then
			Docks.SpawnPrize()
		end
		if lane then
			ship = buildShip()
			Docks.SetShip("away", 8)
		end
		RunService.Heartbeat:Connect(function(dt)
			stepGate(math.min(dt, 0.1))
			stepShip()
		end)
	end)
end

return Docks
