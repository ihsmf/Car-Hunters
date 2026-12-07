-- Own-garage bits created on this client only: the OPEN GARAGE prompt on the terminal, the price tag of the next bay,
-- the invisible wall over the garage front (v30: the garage is run from the menu mode, GarageView), privacy walls.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BaseLayout = require(Shared:WaitForChild("BaseLayout"))
local EconomyConfig = require(Shared:WaitForChild("EconomyConfig"))
local Util = require(Shared:WaitForChild("Util"))
local Net = require(Shared:WaitForChild("Net"))
local GV = require(script.Parent:WaitForChild("GarageView"))

local GP = {}
local K, store
local folder
local sig = ""

local function anchor(name, cf)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Transparency = 1
	p.Size = Vector3.new(4, 4, 4)
	p.CFrame = cf
	p.Parent = folder
	return p
end

local function prompt(part, action, object, onTrigger)
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = action
	pp.ObjectText = object
	pp.HoldDuration = 0.35
	pp.MaxActivationDistance = 12
	pp.RequiresLineOfSight = false
	pp.Parent = part
	pp.Triggered:Connect(onTrigger)
	return pp
end

local function priceTag(part, text, color)
	local bb = K.new("BillboardGui", { Adornee = part, Size = UDim2.fromOffset(150, 44), StudsOffset = Vector3.new(0, 3, 0), MaxDistance = 80, LightInfluence = 0 }, part)
	local f = K.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = color }, bb)
	K.corner(f, 14)
	K.stroke(f, K.P.ink, 3)
	K.text(f, { Text = text, TextSize = 22, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center })
end

-- v30: nobody walks inside the garage any more (the garage menu mode, GarageView, does parking / selling / bays /
-- levels): an invisible wall closes your garage's open front, on this client only. A player still standing inside
-- when it appears is put out on the forecourt.
local function frontWall(index)
	local B = GV.Bounds(index)
	if not B.measured then
		return false -- the map is not there yet: try again on the next rebuild
	end
	local yA = B.deck1 - 0.5
	local yB = B.deck1 + B.fh * BaseLayout.MaxFloors + 2
	local zA, zB = B.minZ - 0.5, B.maxZ + 0.5
	local x = B.frontX + 0.4
	local w = Instance.new("Part")
	w.Name = "GarageFront"
	w.Anchored, w.CanCollide, w.CanQuery, w.CanTouch, w.CastShadow = true, true, false, false, false
	w.Transparency = 1
	w.Size = Vector3.new(0.6, yB - yA, zB - zA)
	w.CFrame = B.bcf * CFrame.new(x, (yA + yB) / 2, (zA + zB) / 2)
	w.Parent = folder
	local char = Players.LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if hrp then
		local p = B.bcf:PointToObjectSpace(hrp.Position)
		if p.X < x and p.X > B.backX - 1 and p.Z > zA and p.Z < zB and p.Y > yA and p.Y < yB then
			local out = B.bcf * CFrame.new(B.frontX + 6, B.deck1 + 3, math.clamp(p.Z, zA + 3, zB - 3))
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.CFrame = CFrame.lookAt(out.Position, out.Position + B.bcf:VectorToWorldSpace(Vector3.new(1, 0, 0)))
		end
	end
	return true
end

local function rebuild()
	local st = store.State
	if not st or not st.baseIndex then
		return
	end
	local floors = st.floors or 1
	-- affordability is part of the key: the price tag turns green the moment the money is there
	local canBay = store.Money >= (EconomyConfig.SlotCosts[st.slots + 1] or math.huge)
	local hasMap = GV.BaseModel(st.baseIndex) ~= nil
	local key = table.concat({ st.baseIndex, st.slots, floors, tostring(canBay), tostring(hasMap) }, ":")
	if key == sig then
		return
	end
	sig = key
	folder:ClearAllChildren()
	local bcf = BaseLayout.GetBaseCFrame(st.baseIndex)

	-- next bay: a price tag on the bay (bought from the garage menu)
	local nextSlot = st.slots + 1
	if nextSlot <= floors * BaseLayout.SlotsPerFloor and EconomyConfig.SlotCosts[nextSlot] then
		local cost = EconomyConfig.SlotCosts[nextSlot]
		local scf = BaseLayout.SlotCFrame(st.baseIndex, nextSlot)
		local a = anchor("BayPrice", scf * CFrame.new(0, BaseLayout.FloorHeight * 0.15, 0))
		priceTag(a, "🔒 $" .. Util.FormatNumber(cost), store.Money >= cost and K.P.green or K.P.grey)
	end

	-- the garage terminal opens the garage menu (owner only: this prompt exists on the owner's client alone)
	local tm = BaseLayout.ToWorld(st.baseIndex, BaseLayout.TerminalLocal)
	local term = anchor("OpenGarage", CFrame.new(tm) * (bcf - bcf.Position) * CFrame.new(0, BaseLayout.FloorHeight * 0.2, 0))
	local pp = prompt(term, "Open Garage", "My Garage", function()
		GV.Open("prompt")
	end)
	pp.HoldDuration = 0
	pp.KeyboardKeyCode = Enum.KeyCode.E
	pp.MaxActivationDistance = 10
	pp.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow

	if hasMap and not frontWall(st.baseIndex) then
		sig = "" -- shell not measurable yet: rebuild again on the next change
	end
end

-- other players' garages are closed to you (no walking in, no stealing); yours stays open
local lastPrivacy
local function privacy(st)
	if lastPrivacy == st.baseIndex then
		return
	end
	lastPrivacy = st.baseIndex
	local map = Workspace:FindFirstChild("GeneratedMap")
	for _, d in ipairs(map and map:GetDescendants() or {}) do
		if d.Name == "PrivacyWall" and d:IsA("BasePart") then
			d.CanCollide = d:GetAttribute("BaseIndex") ~= st.baseIndex
		end
	end
end

function GP.Start(kit)
	K = kit
	store = K.store
	folder = Instance.new("Folder")
	folder.Name = "GaragePrompts"
	folder.Parent = Workspace
	store.MoneyChanged.Event:Connect(rebuild) -- price tags turn green as soon as income pays for them (cheap: signature check)
	store.Changed.Event:Connect(function()
		rebuild()
		if store.State and store.State.baseIndex then
			privacy(store.State)
		end
	end)
	rebuild()
	-- the garage map can arrive after the first state push: the front wall is retried until it is built
	task.spawn(function()
		for _ = 1, 60 do
			task.wait(2)
			if sig ~= "" and store.State and GV.BaseModel(store.State.baseIndex or 0) then
				break
			end
			rebuild()
		end
	end)
	Net.Get("BuyFloor") -- make sure the remote exists before the first click
end

return GP
