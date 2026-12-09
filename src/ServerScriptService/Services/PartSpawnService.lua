local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Util = require(Shared:WaitForChild("Util"))
local PartConfig = require(Shared:WaitForChild("PartConfig"))
local MapConfig = require(Shared:WaitForChild("MapConfig"))
local PartVisual = require(Shared:WaitForChild("PartVisual"))
local EconomyConfig = require(Shared:WaitForChild("EconomyConfig"))
local Net = require(Shared:WaitForChild("Net"))

local PartSpawn = {}
local S
local points = {}
local rng = Random.new()
local drops
-- spatial grid over the spawn points (X/Z cells): a pickup check only looks at the cells around the player
local CELL = 32
local grid = {}
local function cellKey(cx, cz)
	return (cx + 50000) * 100000 + (cz + 50000)
end

function PartSpawn.Init(hub)
	S = hub
end

function PartSpawn.Amount(pt)
	local n = PartConfig.CrateAmount[pt.risk]
	if not n then
		return 1
	end
	local z = MapConfig.Zones[pt.zone]
	n = PartConfig.CrateAmountTier[z and z.tier or 1] or n
	return pt.golden and n * 2 or n -- v33: the GOLDEN crate on each district's last road pays double
end

local function cooldownFor(risk)
	local c = PartConfig.Cooldowns[risk] or PartConfig.Cooldowns.safe
	return c[1] + rng:NextNumber() * (c[2] - c[1])
end

local function spawnAt(pt)
	local zoneTables = PartConfig.SpawnTables[pt.zone]
	local entries = zoneTables and zoneTables[pt.risk]
	if not entries then
		return
	end
	local partId = Util.WeightedPick(entries, rng:NextNumber())
	local model = PartVisual.Build(partId)
	model:PivotTo(CFrame.new(pt.pos + Vector3.new(0, 3.6, 0))) -- glow ring stays >= 0.3 above the ground at the bob minimum
	model:SetAttribute("PointId", pt.id)
	model:SetAttribute("Risk", pt.risk)
	model:SetAttribute("Amount", PartSpawn.Amount(pt))
	if pt.golden then
		-- v33 GOLDEN crate: gold tint + light, visible from the safe kerb as the prize of the hardest road
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Color = Color3.fromRGB(255, 196, 40)
				d.Material = Enum.Material.Neon
			end
		end
		local anchor = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
		if anchor then
			local light = Instance.new("PointLight")
			light.Color, light.Range, light.Brightness = Color3.fromRGB(255, 200, 60), 14, 2
			light.Parent = anchor
		end
		model:SetAttribute("Golden", true)
	end
	CollectionService:AddTag(model, "SpinBob")
	model.Parent = drops
	pt.model = model
	pt.partId = partId
	pt.active = true
end

function PartSpawn.Start()
	drops = Workspace:FindFirstChild("RuntimeDrops")
	if not drops then
		drops = Instance.new("Folder")
		drops.Name = "RuntimeDrops"
		drops.Parent = Workspace
	end
	local map = Workspace:WaitForChild("GeneratedMap")
	local folder = map:WaitForChild("PartSpawnPoints")
	for _, inst in ipairs(folder:GetDescendants()) do
		if inst:IsA("BasePart") and inst:GetAttribute("ZoneId") then
			table.insert(points, {
				id = inst:GetFullName(), pos = inst.Position, zone = inst:GetAttribute("ZoneId"),
				risk = inst:GetAttribute("Risk") or "safe", active = false, readyAt = 0,
			})
		end
	end
	-- v33: in every district the road crate on the deepest road (closest to the middle) turns GOLDEN
	local best = {}
	for _, pt in ipairs(points) do
		if pt.risk == "road" then
			local b = best[pt.zone]
			if not b or pt.pos.Z > b.pos.Z + 1 or (math.abs(pt.pos.Z - b.pos.Z) <= 1 and math.abs(pt.pos.X) < math.abs(b.pos.X)) then
				best[pt.zone] = pt
			end
		end
	end
	for _, pt in pairs(best) do
		pt.golden = true
	end
	local now = os.clock()
	for i, pt in ipairs(points) do
		pt.readyAt = now + rng:NextNumber() * 5
		local key = cellKey(math.floor(pt.pos.X / CELL), math.floor(pt.pos.Z / CELL))
		local cell = grid[key]
		if not cell then
			cell = {}
			grid[key] = cell
		end
		table.insert(cell, i)
	end
	local nearby = {}

	local acc = 0
	local warnedAt = {}
	RunService.Heartbeat:Connect(function(dt)
		acc = acc + dt
		if acc < EconomyConfig.PickupCheckInterval then
			return
		end
		acc = 0
		local t = os.clock()
		for _, pt in ipairs(points) do
			if not pt.active and t >= pt.readyAt then
				spawnAt(pt)
			end
		end
		for _, player in ipairs(Players:GetPlayers()) do
			local s = S.Data.Get(player)
			local r = s and S.Shop.PickupRadius(s) or EconomyConfig.PickupRadius
			local r2 = r * r
			if s and s.ready then
				local hrp = S.Data.GetRoot(player)
				if hrp then
					local pos = hrp.Position
					-- same order as a full scan (sorted point indices), but only the points within reach
					table.clear(nearby)
					for cx = math.floor((pos.X - r) / CELL), math.floor((pos.X + r) / CELL) do
						for cz = math.floor((pos.Z - r) / CELL), math.floor((pos.Z + r) / CELL) do
							local cell = grid[cellKey(cx, cz)]
							if cell then
								for _, i in ipairs(cell) do
									table.insert(nearby, i)
								end
							end
						end
					end
					table.sort(nearby)
					for _, i in ipairs(nearby) do
						local pt = points[i]
						if pt.active then
							local d = pt.pos - pos
							local locked = pt.risk == "prize" and not (S.Checkpoint and S.Checkpoint.HasPrize(s))
							if locked and d.X * d.X + d.Z * d.Z <= r2 and math.abs(d.Y) < 12 then
								-- v31 Rush: RISK PRIZE parts are for players who chose RISK at the half-way checkpoint
								if t - (warnedAt[player] or 0) > 3 then
									warnedAt[player] = t
									S.Data.Notify(player, "prizeLocked", nil, "warn")
								end
							elseif d.X * d.X + d.Z * d.Z <= r2 and math.abs(d.Y) < 12 then
								local amount = PartSpawn.Amount(pt)
								if S.Inventory.CarriedTotal(s) + amount > S.Shop.CarryCap(s) then
									if t - (warnedAt[player] or 0) > 3 then
										warnedAt[player] = t
										S.Data.Notify(player, "carryFull", nil, "warn")
									end
								else
									pt.active = false
									local partId = pt.partId
									if pt.model then
										pt.model:Destroy()
										pt.model = nil
									end
									pt.readyAt = t + cooldownFor(pt.risk)
									if pt.risk == "prize" then
										s.rushPrize = nil -- one RISK PRIZE per RISK: no camping the safe spots
									end
									local gd = PartConfig.GearDrops[pt.zone]
									if gd and math.random() < gd.chance then
										-- bonus: a gear goes straight to the player's gear box
										local gear = S.Gears.GiveRandom(player, PartConfig.RoadGearDrops)
										if gear then
											S.Data.Notify(player, "gearDrop", { gear.name }, "good")
										end
									end
									-- v31 x3 Parts event: this new pickup counts x3, up to the backpack limit (never less than normal)
									local em = S.Events and S.Events.Mult("parts") or 1
									local baseAmount = amount
									if em > 1 then
										amount = math.max(amount, math.min(amount * em, S.Shop.CarryCap(s) - S.Inventory.CarriedTotal(s)))
									end
									if S.Inventory.AddCarried(player, partId, amount, pt.zone, nil, baseAmount) then
										if pt.golden then
											S.Data.Notify(player, "goldenCrate", { amount }, "good")
										else
											S.Data.Notify(player, "picked", { partId }, "pickup")
										end
										Net.Get("PickupFx"):FireClient(player, { partId = partId, amount = amount, pos = pt.pos, risk = pt.risk })
										if pt.risk == "road" then
											S.Contracts.Progress(player, "road", 1)
										end
									end
								end
							end
						end
					end
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		warnedAt[p] = nil
	end)
end

function PartSpawn.PointCount()
	return #points
end

return PartSpawn
