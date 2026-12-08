-- Heavy loot (PartConfig.Heavy): a big part carried in both hands, one at a time (s.heavy), outside the backpack.
--   pickups: a world model with a ProximityPrompt (Heavy.SpawnPickup); taking it welds a copy to the character
--   carrying: the player's "Heavy" attribute = id (client SpeedLanes slows the walk and lowers the jump)
--   drop:     G / the DROP button (remote HeavyDrop) puts it back on the ground as a pickup anyone can take again
--   crash:    lost like other loot (Inventory.OnDeath -> Heavy.Lose)
--   home:     banked into data.heavy with the rest of the loot (Inventory.Bank -> Heavy.Bank); no combo multiplier
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local PartConfig = require(Shared:WaitForChild("PartConfig"))
local CarConfig = require(Shared:WaitForChild("CarConfig"))

local Heavy = {}
local S
local carriedModel = {} -- player -> welded model

function Heavy.Init(hub)
	S = hub
end

local function folder()
	local f = Workspace:FindFirstChild("HeavyLoot")
	if not f then
		f = Instance.new("Folder")
		f.Name = "HeavyLoot"
		f.Parent = Workspace
	end
	return f
end

-- the Blender model (ServerStorage.BuilderAssets.Props.<def.model>) or a code-built stand-in; pivot at its base
local function build(id)
	local def = PartConfig.Heavy[id]
	local props = ServerStorage:FindFirstChild("BuilderAssets")
	props = props and props:FindFirstChild("Props")
	local tpl = props and def and props:FindFirstChild(def.model)
	local m
	if tpl then
		m = tpl:Clone()
	else
		m = Instance.new("Model")
		local function add(name, size, cf, color, mat, shape)
			local p = Instance.new("Part")
			p.Name = name
			p.Size = size
			p.CFrame = cf
			p.Color = color
			p.Material = mat or Enum.Material.Metal
			if shape then
				p.Shape = shape
			end
			p.Parent = m
			return p
		end
		local c = def and def.color or Color3.fromRGB(200, 200, 200)
		if id == "offroad_susp" then
			-- coil-over pair on a bar
			add("Body", Vector3.new(3.6, 0.5, 0.5), CFrame.new(0, 0.6, 0), Color3.fromRGB(50, 52, 58))
			for _, x in ipairs({ -1.4, 1.4 }) do
				add("Body", Vector3.new(2.2, 0.9, 0.9), CFrame.new(x, 1.5, 0) * CFrame.Angles(0, 0, math.pi / 2), c, Enum.Material.Metal, Enum.PartType.Cylinder)
				add("Body", Vector3.new(2.6, 0.45, 0.45), CFrame.new(x, 1.6, 0) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(220, 220, 228), Enum.Material.Metal, Enum.PartType.Cylinder)
			end
		else
			-- engine block: block, cam covers, intake, pulley
			add("Body", Vector3.new(2.8, 1.6, 2), CFrame.new(0, 0.9, 0), Color3.fromRGB(60, 62, 70))
			add("Body", Vector3.new(2.6, 0.5, 0.7), CFrame.new(0, 1.95, -0.5), c)
			add("Body", Vector3.new(2.6, 0.5, 0.7), CFrame.new(0, 1.95, 0.5), c)
			add("Body", Vector3.new(1.2, 0.6, 1), CFrame.new(0, 2.4, 0), Color3.fromRGB(200, 200, 210))
			add("Body", Vector3.new(0.3, 1, 1), CFrame.new(1.55, 1, 0) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(30, 30, 34), Enum.Material.Metal, Enum.PartType.Cylinder)
		end
		local _, ext = m:GetBoundingBox()
		m.WorldPivot = CFrame.new(0, 0, 0)
		m:SetAttribute("H", ext.Y)
	end
	m.Name = "Heavy_" .. id
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide, d.CanTouch = false, false
			d.CanQuery = true
			d.Massless = true
		end
	end
	m:SetAttribute("HeavyId", id)
	return m
end
Heavy.Build = build

-- a pickup on the ground; onTaken(player) fires once when someone takes it
function Heavy.SpawnPickup(id, cf, onTaken)
	if not PartConfig.Heavy[id] then
		return nil
	end
	local m = build(id)
	m:PivotTo(cf)
	local anchor = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Pick up"
	prompt.ObjectText = PartConfig.Heavy[id].name
	prompt.HoldDuration = 0.35
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.Parent = anchor
	m.Parent = folder()
	local taken = false
	prompt.Triggered:Connect(function(player)
		if taken or not Heavy.Take(player, id) then
			return
		end
		taken = true
		m:Destroy()
		if onTaken then
			onTaken(player)
		end
	end)
	return m
end

local function unweld(player)
	local m = carriedModel[player]
	if m then
		m:Destroy()
		carriedModel[player] = nil
	end
	player:SetAttribute("Heavy", nil)
end

-- weld a copy in front of the chest (both hands); returns true when the player now carries it
function Heavy.Take(player, id)
	local s = S.Data.Get(player)
	if not s or not s.ready or s.heavy then
		if s and s.heavy then
			S.Data.Notify(player, "heavyHandsFull", nil, "warn")
		end
		return false
	end
	local hrp = S.Data.GetRoot(player)
	if not hrp then
		return false
	end
	s.heavy = id
	local m = build(id)
	m:PivotTo(hrp.CFrame * CFrame.new(0, -0.4, -1.9))
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanQuery = false
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1 = hrp, d
			w.Parent = d
		end
	end
	m.Parent = player.Character
	carriedModel[player] = m
	player:SetAttribute("Heavy", id)
	S.Data.Notify(player, "heavyPicked", { PartConfig.Heavy[id].name }, "good")
	S.Data.Push(player)
	return true
end

local DROP_LIFETIME = 120 -- s a dropped heavy part stays on the ground

-- G / DROP: back on the ground in front of the player
function Heavy.Drop(player)
	local s = S.Data.Get(player)
	if not s or not s.heavy or not S.Data.RateLimit(player, "heavyDrop", 0.5) then
		return
	end
	local hrp = S.Data.GetRoot(player)
	local id = s.heavy
	s.heavy = nil
	unweld(player)
	if hrp then
		local p = hrp.CFrame.Position + hrp.CFrame.LookVector * 3
		local m = Heavy.SpawnPickup(id, CFrame.new(p.X, math.max(0.2, p.Y - 3), p.Z) * CFrame.Angles(0, math.random() * 6.28, 0))
		if m then
			task.delay(DROP_LIFETIME, function()
				if m.Parent then
					m:Destroy() -- nobody picked it back up: gone, so drops never pile up on a long server
				end
			end)
		end
	end
	S.Data.Push(player)
end

-- crash: gone, like the rest of the run's loot
function Heavy.Lose(player)
	local s = S.Data.Get(player)
	if s and s.heavy then
		s.heavy = nil
		S.Data.Notify(player, "heavyLost", nil, "error")
	end
	unweld(player)
end

-- home: into data.heavy (no combo multiplier on a unique part)
function Heavy.Bank(player, s)
	if not s.heavy then
		return false
	end
	local id = s.heavy
	s.heavy = nil
	s.data.heavy = s.data.heavy or {}
	s.data.heavy[id] = (s.data.heavy[id] or 0) + 1
	unweld(player)
	S.Data.Notify(player, "heavyBanked", { PartConfig.Heavy[id].name }, "good")
	return true
end

-- the platform throw uses one of each banked heavy part: { style = weight } for CarConfig.RollParts.
-- PeekBias only looks; SpendBias(s, ids, rarity) spends just the parts whose style exists in the rolled
-- rarity's pool, so a Common/Legendary/Mythic roll (no sport/suv cars) never burns an engine for nothing.
function Heavy.PeekBias(s)
	local bias, ids = nil, {}
	local h = s.data.heavy or {}
	for _, id in ipairs(PartConfig.HeavyOrder) do
		if (h[id] or 0) > 0 then
			bias = bias or {}
			bias[PartConfig.Heavy[id].bias] = PartConfig.HeavyBias
			table.insert(ids, id)
		end
	end
	return bias, ids
end

function Heavy.SpendBias(s, ids, rarity)
	local used = {}
	local h = s.data.heavy or {}
	local pool = CarConfig.ByRarity[rarity] or {}
	for _, id in ipairs(ids) do
		local style = PartConfig.Heavy[id].bias
		local fits = false
		for _, def in ipairs(pool) do
			if def.style == style then
				fits = true
				break
			end
		end
		if fits and (h[id] or 0) > 0 then
			h[id] = h[id] - 1
			if h[id] <= 0 then
				h[id] = nil
			end
			table.insert(used, id)
		end
	end
	return used
end

function Heavy.Start()
	Players.PlayerRemoving:Connect(function(player)
		carriedModel[player] = nil
	end)
end

return Heavy
