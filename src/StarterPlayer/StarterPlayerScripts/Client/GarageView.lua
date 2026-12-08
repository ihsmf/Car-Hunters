-- v30 GARAGE MENU MODE. Near your own garage (terminal prompt or the HUD GARAGE button) the camera locks onto the
-- garage like a menu: one floor at a time (▲ ▼), everything around it pure black, the cars outlined. Click / tap a car
-- for its action card (UPGRADE, STORE, GEAR, SELL): the world blurs and the car lifts out of its bay, big and
-- spinning. Empty bays park a car from storage, the next locked bay is bought right there, ▲ past the top level buys
-- the next level. Players no longer walk inside the garage (GaragePrompts closes its front).
--
-- Everything the mode changes belongs to one session object and is undone by GarageView.Close(reason): a stack of
-- cleanup steps, each in its own pcall, so one failing step can never strand the camera or the HUD. Close is
-- idempotent and runs for: the X / ESC / gamepad B, walking out of range, death, respawn, any cinematic starting
-- (UI.SetCinematic calls it first), the Roblox menu, the base being unassigned, and errors in the frame loop.
--
-- Geometry comes only from the BaseLayout public API (bay frames, floor heights) and the bounding boxes of the real
-- garage parts, so it works at any garage scale and any yaw (garage local +X = its open front).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BaseLayout = require(Shared:WaitForChild("BaseLayout"))
local EconomyConfig = require(Shared:WaitForChild("EconomyConfig"))
local CarConfig = require(Shared:WaitForChild("CarConfig"))
local Util = require(Shared:WaitForChild("Util"))

local GV = {}
local UI, Cine, K, P, H, store, actions
local session -- the open view, nil when closed
local lastFloor = 1 -- the floor the view reopens on

local BLACK = Color3.new(0, 0, 0)
local WHITE = Color3.new(1, 1, 1)
local RENDER_NAME = "GarageViewCamera"
local SINK_NAME = "GarageViewKeys"
local BUILDING = { BackWall = true, Roof = true, Column = true, SideFin = true } -- the garage shell (all floors)
local OPEN_FADE = 0.35
local FLOOR_MOVE = 0.55
local LIFT_TIME = 0.45
local PAD_HINT = "◀ ▶ pick   A select   B back"

local function isPad(t)
	return t ~= nil and string.sub(t.Name, 1, 7) == "Gamepad"
end

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props or {}) do
		o[k] = v
	end
	if parent then
		o.Parent = parent
	end
	return o
end

local function money(n)
	return "$" .. Util.FormatNumber(n)
end

local function smooth(a)
	a = math.clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

local function warnf(...)
	warn("[GarageView]", ...)
end

---------------------------------------------------------------- geometry (garage-local space: +X = the open front)
local function baseModel(index)
	local map = Workspace:FindFirstChild("GeneratedMap")
	local bases = map and map:FindFirstChild("Bases")
	return bases and bases:FindFirstChild(string.format("Base%02d", index), true)
end
GV.BaseModel = baseModel

-- axis-aligned extents of a part in the frame `frame`
local function localAABB(frame, part)
	local cf = frame:ToObjectSpace(part.CFrame)
	local h = part.Size / 2
	local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
	local e = Vector3.new(
		math.abs(r.X) * h.X + math.abs(u.X) * h.Y + math.abs(l.X) * h.Z,
		math.abs(r.Y) * h.X + math.abs(u.Y) * h.Y + math.abs(l.Y) * h.Z,
		math.abs(r.Z) * h.X + math.abs(u.Z) * h.Y + math.abs(l.Z) * h.Z
	)
	local p = cf.Position
	return p - e, p + e
end

local function vmin(a, b)
	return Vector3.new(math.min(a.X, b.X), math.min(a.Y, b.Y), math.min(a.Z, b.Z))
end
local function vmax(a, b)
	return Vector3.new(math.max(a.X, b.X), math.max(a.Y, b.Y), math.max(a.Z, b.Z))
end

-- The garage of base `index` in its own frame: front / back X, side Z, deck heights, bay pitch. Measured from the
-- built shell (BackWall / Roof / Column / SideFin of every floor); falls back to the bay frames when the map is not
-- there yet. Used by the view (camera, black void, hitboxes) and by GaragePrompts (the closed front).
function GV.Bounds(index)
	local bcf = BaseLayout.GetBaseCFrame(index)
	local spf = BaseLayout.SlotsPerFloor
	local function slotLocal(slot)
		return bcf:PointToObjectSpace(BaseLayout.SlotCFrame(index, slot).Position)
	end
	local s1 = slotLocal(1)
	local pitch = (slotLocal(2) - s1).Magnitude
	if pitch < 0.1 then
		pitch = 7.5
	end
	local fh = BaseLayout.FloorHeight
	if BaseLayout.MaxFloors > 1 then
		local d = slotLocal(spf + 1).Y - s1.Y
		if d > 0.1 then
			fh = d
		end
	end
	local zmin, zmax = math.huge, -math.huge
	for i = 1, spf do
		local p = slotLocal(i)
		zmin, zmax = math.min(zmin, p.Z), math.max(zmax, p.Z)
	end
	local model = baseModel(index)
	local mn, mx
	if model then
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") and BUILDING[d.Name] then
				local a, b = localAABB(bcf, d)
				mn = mn and vmin(mn, a) or a
				mx = mx and vmax(mx, b) or b
			end
		end
	end
	local B = { index = index, bcf = bcf, pitch = pitch, fh = fh, deck1 = s1.Y, slotX = s1.X, model = model }
	if mn and mx.X > s1.X and mn.X < s1.X then
		B.frontX, B.backX = mx.X, mn.X
		B.minZ, B.maxZ = math.min(mn.Z, zmin - pitch * 0.5), math.max(mx.Z, zmax + pitch * 0.5)
		B.topY = math.max(mx.Y, s1.Y + fh)
		B.measured = true
	else
		B.frontX, B.backX = s1.X + pitch * 1.6, s1.X - pitch * 1.4
		B.minZ, B.maxZ = zmin - pitch * 0.8, zmax + pitch * 0.8
		B.topY = s1.Y + fh * BaseLayout.MaxFloors
	end
	return B
end

local function deckY(B, f)
	return B.deck1 + (f - 1) * B.fh
end

local function floorSlots(f)
	local spf = BaseLayout.SlotsPerFloor
	return (f - 1) * spf + 1, f * spf
end

local function carBySlot(st)
	local t = {}
	for _, c in ipairs(st.cars or {}) do
		if c.slot then
			t[c.slot] = c
		end
	end
	return t
end

local function findCar(st, uid)
	for _, c in ipairs(st.cars or {}) do
		if c.uid == uid then
			return c
		end
	end
	return nil
end

local function carModel(s, slot)
	local cars = s.B.model and s.B.model:FindFirstChild("Cars")
	return cars and cars:FindFirstChild("Car_" .. slot)
end

-- the car's pivot as VehicleFactory builds it (Root, nose on local +X): the reveal clone is pivoted the same way
local function carPivot(model)
	local root = model.PrimaryPart or model:FindFirstChild("Root")
	if root and root:IsA("BasePart") then
		return root.CFrame
	end
	return model:GetPivot()
end

---------------------------------------------------------------- session cleanup stack
local function onClose(s, fn)
	table.insert(s.cleanup, fn)
end

local function connect(s, signal, fn)
	local c = signal:Connect(fn)
	table.insert(s.conns, c)
	return c
end

---------------------------------------------------------------- hiding the world: characters, foreground props
local function hideInst(s, inst)
	if s.hidden[inst] ~= nil then
		return
	end
	if inst:IsA("BasePart") or inst:IsA("Decal") then -- Decal covers Texture
		s.hidden[inst] = inst.LocalTransparencyModifier
		inst.LocalTransparencyModifier = 1
	elseif inst:IsA("SurfaceGui") or inst:IsA("ParticleEmitter") or inst:IsA("Beam") or inst:IsA("Trail") then
		if inst.Enabled then
			s.disabled[inst] = true
			inst.Enabled = false
		end
	end
end

local function hideTree(s, root)
	hideInst(s, root)
	for _, d in ipairs(root:GetDescendants()) do
		hideInst(s, d)
	end
end

local function hideCharacters(s)
	for _, plr in ipairs(Players:GetPlayers()) do
		local ch = plr.Character
		if ch then
			for _, d in ipairs(ch:GetDescendants()) do
				if d:IsA("BasePart") or d:IsA("Decal") then
					if s.hidden[d] == nil then
						s.hidden[d] = 0 -- characters always come back fully visible
					end
					d.LocalTransparencyModifier = 1 -- re-applied: the camera scripts write it too
				end
			end
		end
	end
end

local function isCharacterPart(inst)
	local m = inst:FindFirstAncestorOfClass("Model")
	while m do
		if Players:GetPlayerFromCharacter(m) then
			return true
		end
		m = m.Parent and m.Parent:FindFirstAncestorOfClass("Model")
	end
	return false
end

-- props between the garage front and the camera (platform, terminal, lamps, the lift...) disappear: only the garage
-- itself stands in the void
local function hideForeground(s)
	local B = s.B
	local x0, x1 = B.frontX + 0.05, s.endX + 2
	local zA, zB = B.minZ - 1, B.maxZ + 1
	local yA, yB = B.deck1 - 2, B.topY + B.fh * 4
	local terrain = Workspace:FindFirstChildOfClass("Terrain")
	local function consider(part)
		if part == terrain or part.Transparency >= 1 or s.hidden[part] ~= nil or part:IsDescendantOf(s.folder) then
			return
		end
		local mn, mx = localAABB(B.bcf, part)
		if mn.X >= x0 and mn.X <= x1 and mx.Z >= zA and mn.Z <= zB and mx.Y >= yA and mn.Y <= yB and not isCharacterPart(part) then
			hideTree(s, part)
		end
	end
	local seen = {}
	local function scan(root)
		for _, d in ipairs(root:GetDescendants()) do
			if d:IsA("BasePart") and not seen[d] then
				seen[d] = true
				consider(d)
			end
		end
	end
	if B.model then
		scan(B.model)
	end
	for _, child in ipairs(Workspace:GetChildren()) do
		if child.Name ~= "GeneratedMap" and child ~= terrain and not child:IsA("Camera") and child ~= s.folder then
			if child:IsA("BasePart") then
				seen[child] = true
				consider(child)
			end
			scan(child)
		end
	end
	-- the rest of the map: only what a box query finds there (queryable parts)
	local ok, found = pcall(function()
		local op = OverlapParams.new()
		op.FilterType = Enum.RaycastFilterType.Exclude
		op.FilterDescendantsInstances = { s.folder }
		local c = Vector3.new((x0 + x1) / 2, (yA + yB) / 2, (zA + zB) / 2)
		return Workspace:GetPartBoundsInBox(B.bcf * CFrame.new(c), Vector3.new(x1 - x0, yB - yA, zB - zA), op)
	end)
	if ok and found then
		for _, part in ipairs(found) do
			if not seen[part] then
				seen[part] = true
				consider(part)
			end
		end
	end
end

local function restoreHidden(s)
	for inst, v in pairs(s.hidden) do
		pcall(function()
			inst.LocalTransparencyModifier = v
		end)
	end
	table.clear(s.hidden)
	for inst in pairs(s.disabled) do
		pcall(function()
			inst.Enabled = true
		end)
	end
	table.clear(s.disabled)
end

---------------------------------------------------------------- the black void around the floor
local function slab(parent, B, name, a, b)
	local mn, mx = vmin(a, b), vmax(a, b)
	local size = mx - mn
	return new("Part", {
		Name = name, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
		Material = Enum.Material.Neon, Color = BLACK, Transparency = 0,
		Size = Vector3.new(math.max(size.X, 0.05), math.max(size.Y, 0.05), math.max(size.Z, 0.05)),
		CFrame = B.bcf * CFrame.new((mn + mx) / 2),
		TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth,
	}, parent)
end

-- floors fa..fb visible (both while the camera rides between two floors): a closed black box around them and the
-- camera. Floor plane just under deck fa, a ceiling just over the deck above fb (over the garage only), a header
-- wall on the front plane above that, so nothing of the other floors shows, and the box runs out past the camera.
local function buildTube(s, fa, fb)
	local B = s.B
	if s.tube then
		s.tube:Destroy()
	end
	local tube = new("Folder", { Name = "Void" }, s.folder)
	s.tube = tube
	local T = 1
	local yLo = deckY(B, fa) - 0.06
	local yCeil = deckY(B, fb) + B.fh + 0.06
	local yHi = yCeil + B.fh * 3
	local zA, zB = B.minZ - 0.6, B.maxZ + 0.6
	local back = B.backX - 0.6
	local endX = s.endX
	local V = Vector3.new
	slab(tube, B, "Floor", V(back - T, yLo - T, zA - T), V(endX + T, yLo, zB + T))
	slab(tube, B, "Back", V(back - T, yLo - T, zA - T), V(back, yHi + T, zB + T))
	slab(tube, B, "SideA", V(back - T, yLo - T, zA - T), V(endX + T, yHi + T, zA))
	slab(tube, B, "SideB", V(back - T, yLo - T, zB), V(endX + T, yHi + T, zB + T))
	slab(tube, B, "Ceiling", V(back, yCeil, zA), V(B.frontX, yCeil + T, zB))
	slab(tube, B, "Header", V(B.frontX, yCeil, zA), V(B.frontX + 0.2, yHi, zB))
	slab(tube, B, "Top", V(B.frontX, yHi, zA - T), V(endX + T, yHi + T, zB + T))
	local cap = slab(tube, B, "Cap", V(endX, yLo - T, zA - T), V(endX + T, yHi + T, zB + T))
	-- soft white key light from the camera side (the cap's -X face looks at the garage)
	new("SurfaceLight", { Face = Enum.NormalId.Left, Range = math.min(60, endX - B.backX + 4), Angle = 75, Brightness = 0.9, Color = Color3.fromRGB(255, 250, 240), Shadows = false }, cap)
end

---------------------------------------------------------------- camera framing
local function viewportSize()
	local cam = Workspace.CurrentCamera
	local v = cam and cam.ViewportSize or Vector2.new(1280, 720)
	if v.X < 2 or v.Y < 2 then
		v = Vector2.new(1280, 720)
	end
	return v
end

-- the camera for floor f: in front of the garage, looking slightly down at the floor, the whole width in view
local function frameFor(s, f)
	local B = s.B
	local v = viewportSize()
	local aspect = math.max(0.3, v.X / v.Y)
	local fov = aspect < 1 and 55 or 42
	local t = math.tan(math.rad(fov / 2))
	local W = B.maxZ - B.minZ
	local y0 = deckY(B, f)
	local dist = math.max(W * 0.53 / (t * aspect), B.fh * 0.8 / t, B.pitch * 2)
	local depth = B.frontX - B.backX
	local cz = (B.minZ + B.maxZ) / 2
	local pos = Vector3.new(B.frontX + dist, y0 + B.fh * 0.6, cz)
	local look = Vector3.new(B.frontX - depth * 0.45, y0 + B.fh * 0.4, cz)
	return B.bcf * CFrame.lookAt(pos, look), fov, B.frontX + dist
end

---------------------------------------------------------------- lighting: no atmosphere / fog over the void
local function holdLighting(s)
	local h = { atmo = {}, fog = { Lighting.FogStart, Lighting.FogEnd }, attr = Lighting:GetAttribute("VoidHold"), conns = {} }
	local FOG = 1e5
	local function stash(c)
		if c:IsA("Atmosphere") and h.atmo[c] == nil then
			h.atmo[c] = Lighting
			c.Parent = nil
		end
	end
	for _, c in ipairs(Lighting:GetChildren()) do
		stash(c)
	end
	Lighting:SetAttribute("VoidHold", true) -- WorldFx pauses its zone-mood writes meanwhile
	Lighting.FogStart, Lighting.FogEnd = FOG, FOG
	pcall(function()
		table.insert(h.conns, Lighting.ChildAdded:Connect(function(c)
			task.defer(function()
				if not h.released then
					stash(c)
				end
			end)
		end))
		table.insert(h.conns, Lighting.Changed:Connect(function(k)
			if h.released or (k ~= "FogStart" and k ~= "FogEnd") then
				return
			end
			local cur = Lighting[k]
			if cur ~= FOG then
				h.fog[k == "FogStart" and 1 or 2] = cur -- someone else's value: restored at the end
				Lighting[k] = FOG
			end
		end))
	end)
	onClose(s, function()
		h.released = true
		for _, c in ipairs(h.conns) do
			c:Disconnect()
		end
		Lighting.FogStart, Lighting.FogEnd = h.fog[1], h.fog[2]
		for c, parent in pairs(h.atmo) do
			pcall(function()
				c.Parent = parent
			end)
		end
		Lighting:SetAttribute("VoidHold", h.attr)
	end)
end

---------------------------------------------------------------- GUI helpers
local function guiScale()
	local v = viewportSize()
	return math.clamp(math.min(v.Y / 760, v.X / 1240), 0.5, 1.2)
end

-- logical screen size (what the scaled layer is laid out in)
local function logical(s)
	local v = viewportSize()
	return Vector2.new(v.X / s.scale, v.Y / s.scale)
end

local function compact(s)
	return logical(s).X < 900
end

local function rarityColor(r)
	local rr = CarConfig.Rarities[r]
	return rr and rr.color or P.grey
end

local function label(parent, props)
	return K.text(parent, props)
end

-- world point -> scaled-layer position (and whether it is in front of the camera)
local function toLayer(s, world)
	local cam = Workspace.CurrentCamera
	local p, onScreen = cam:WorldToViewportPoint(world)
	return Vector2.new(p.X / s.scale, p.Y / s.scale), onScreen and p.Z > 0
end

---------------------------------------------------------------- cards
local function closeCard(s)
	if s.card then
		local c = s.card
		s.card = nil
		pcall(function()
			local so = GuiService.SelectedObject
			if so and so:IsDescendantOf(c.holder) then
				GuiService.SelectedObject = nil
			end
		end)
		pcall(function()
			c.holder:Destroy()
		end)
	end
end

-- gamepad: put the GUI selection on the card's first action button (the X only when there is nothing else)
local function padSelectCard(s)
	local c = s.card
	if not (s.pad and c) then
		return
	end
	-- the card's main action (set by the card), else its X
	local pick = (c.padFirst and c.padFirst.face) or (c.closeBtn and c.closeBtn.face)
	if pick then
		pcall(function()
			GuiService.SelectedObject = pick
		end)
	end
end

-- a pop-up card in the scaled layer; anchor = layer position it should sit next to (nil = centred)
local function openCard(s, kind, w, h, color, title, anchor, side)
	closeCard(s)
	local L = logical(s)
	w = math.min(w, L.X - 24)
	h = math.min(h, L.Y - 24)
	local box, holder = K.dialogShell(s.layer, { Name = "GarageCard", Size = UDim2.fromOffset(w, h), ZIndex = 40, Color = color, HeadH = 54, Title = title, TitleSize = 26,
		Radius = 22, Class = "TextButton" }) -- a button card: taps on it never reach the 3D click handler
	local x, y
	if side == "right" then
		x, y = L.X - w / 2 - 20, L.Y / 2
	elseif side == "bottom" then
		x, y = L.X / 2, L.Y - h / 2 - 16
	elseif anchor then
		x, y = anchor.X + w / 2 + 30, anchor.Y
		if x + w / 2 > L.X - 12 then
			x = anchor.X - w / 2 - 30 -- no room on the right: the left side of the point
		end
	else
		x, y = L.X / 2, L.Y / 2
	end
	-- clamped to the screen, clear of the bottom bar
	x = math.clamp(x, w / 2 + 12, math.max(w / 2 + 12, L.X - w / 2 - 12))
	y = math.clamp(y, h / 2 + 12, math.max(h / 2 + 12, L.Y - h / 2 - (side == "bottom" and 16 or 120)))
	holder.Position = UDim2.fromOffset(x, y)
	local sc = new("UIScale", { Scale = 0.7 }, holder)
	K.tween(sc, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
	local closeBtn = K.toy(box, { Name = "Close", Text = "X", Color = P.red, Size = UDim2.fromOffset(48, 54), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 10, 0, -12),
		TextSize = 24, ZIndex = 48, OnClick = function()
			if s.card and s.card.box == box then
				s.back()
			end
		end })
	local c = { kind = kind, box = box, holder = holder, w = w, h = h, closeBtn = closeBtn }
	s.card = c
	return c
end

-- a scrolling list of cars (storage) with PARK (into `slot`, or the best free bay) and SELL
local function fillCarList(s, c, slot, withSell)
	local st = store.State
	local list = new("ScrollingFrame", { Name = "List", BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(14, 66), Size = UDim2.new(1, -28, 1, -80),
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 6, ScrollBarImageColor3 = P.ink, ZIndex = 44 }, c.box)
	K.list(list, Enum.FillDirection.Vertical, 8)
	new("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, list)
	local stored = {}
	for _, car in ipairs(H.sortedCars(st)) do
		if not car.slot and CarConfig.ById[car.typeId] then
			table.insert(stored, car)
		end
	end
	if #stored == 0 then
		label(list, { Text = "No cars in storage. Throw parts on your platform to catch more!", Font = K.BODY, TextSize = 19, TextColor3 = P.ink, TextWrapped = true,
			Size = UDim2.new(1, 0, 0, 60), TextXAlignment = Enum.TextXAlignment.Center, Outline = false, ZIndex = 45 })
		return 0
	end
	local now = store.ServerNow()
	for i, car in ipairs(stored) do
		if i > 40 then
			break
		end
		local def = CarConfig.ById[car.typeId]
		local row = new("Frame", { Name = "Row", BackgroundColor3 = P.white, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 58), LayoutOrder = i, ZIndex = 45 }, list)
		K.corner(row, 14)
		K.stroke(row, P.ink, 2.5)
		local strip = new("Frame", { BackgroundColor3 = rarityColor(def.rarity), BorderSizePixel = 0, Size = UDim2.fromOffset(10, 42), Position = UDim2.fromOffset(8, 8), ZIndex = 46 }, row)
		K.corner(strip, 5)
		local btnW = withSell and 158 or 92
		label(row, { Text = def.name, TextSize = 19, TextColor3 = P.ink, Outline = false, Position = UDim2.fromOffset(26, 5), Size = UDim2.new(1, -36 - btnW, 0, 24), ZIndex = 46 })
		label(row, { Text = string.format("%s  ·  LV %d  ·  +%s/s", string.upper(def.rarity), car.level, money(CarConfig.CarIncome(car, now))), Font = K.BODY, TextSize = 14,
			TextColor3 = P.muted, Outline = false, Position = UDim2.fromOffset(26, 30), Size = UDim2.new(1, -36 - btnW, 0, 20), ZIndex = 46 })
		local uid = car.uid
		local park = K.toy(row, { Name = "Park", Text = "PARK", Color = P.green, Size = UDim2.fromOffset(84, 46), AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, withSell and -74 or -6, 0.5, 2), TextSize = 18, Depth = 4, Radius = 12, ZIndex = 47, OnClick = function()
				local cur = store.State
				if not cur then
					return
				end
				actions.Place(uid, slot or H.freeSlot(cur))
				if slot then
					closeCard(s) -- the bay fills: back to the floor
				end
			end })
		if i == 1 then
			c.padFirst = park
		end
		if withSell then
			K.toy(row, { Name = "Sell", Text = "SELL", Color = P.red, Size = UDim2.fromOffset(64, 46), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 2),
				TextSize = 16, Depth = 4, Radius = 12, ZIndex = 47, OnClick = function()
					local cur = store.State and findCar(store.State, uid)
					if cur then
						H.confirmSell(cur)
					end
				end })
		end
	end
	return #stored
end

local function storedSig(st)
	local t = {}
	for _, car in ipairs(st.cars or {}) do
		if not car.slot then
			table.insert(t, tostring(car.uid) .. ":" .. tostring(car.level))
		end
	end
	table.sort(t)
	return table.concat(t, ",")
end

local function openStorage(s, slot)
	local st = store.State
	if not st then
		return
	end
	local n = 0
	for _, car in ipairs(st.cars) do
		if not car.slot then
			n += 1
		end
	end
	local rows = math.clamp(n, 1, 6)
	local title = slot and ("PARK IN BAY " .. slot) or ("STORAGE  (" .. n .. ")")
	local anchor
	if slot and s.bayWorld and s.bayWorld[slot] then
		anchor = toLayer(s, s.bayWorld[slot])
	end
	local c = openCard(s, slot and "bay" or "storage", slot and 420 or 520, 86 + rows * 66, P.green, title, anchor)
	c.slot = slot
	c.sig = storedSig(st)
	fillCarList(s, c, slot, slot == nil)
end

local function openLocked(s, slot)
	local st = store.State
	if not st then
		return
	end
	local nextSlot = st.slots + 1
	local cost = EconomyConfig.SlotCosts[slot]
	local anchor = s.bayWorld and s.bayWorld[slot] and toLayer(s, s.bayWorld[slot])
	local c = openCard(s, "locked", 380, 220, P.blue, "BAY " .. slot .. " LOCKED", anchor)
	c.slot = slot
	local body = slot == nextSlot and "Buy this parking bay: every parked car earns money every second."
		or string.format("Buy bay %d first.", nextSlot)
	label(c.box, { Text = body, Font = K.BODY, TextSize = 18, TextColor3 = P.ink, TextWrapped = true, Outline = false, Position = UDim2.fromOffset(20, 64),
		Size = UDim2.new(1, -40, 0, 54), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 44 })
	if slot == nextSlot and cost then
		c.buy = K.toy(c.box, { Name = "BuyBay", Text = "BUY BAY  " .. money(cost), Color = store.Money >= cost and P.blue or P.grey, Size = UDim2.fromOffset(260, 66),
			AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), TextSize = 22, ZIndex = 45, OnClick = function()
				local cur = store.State
				if cur then
					actions.BuySlot(cur.slots)
				end
			end })
		c.cost = cost
		c.padFirst = c.buy
	end
end

local function openBuyFloor(s)
	local st = store.State
	if not st then
		return
	end
	local floors = st.floors or 1
	local cost = EconomyConfig.FloorCosts[floors + 1]
	if not cost then
		return
	end
	local full = st.slots >= floors * BaseLayout.SlotsPerFloor
	local L = logical(s)
	local c = openCard(s, "floor", 380, 230, P.orange, "LEVEL " .. (floors + 1), Vector2.new(L.X - 120, L.Y / 2), nil)
	c.floors = floors
	label(c.box, { Text = full and ("Build level " .. (floors + 1) .. ": " .. BaseLayout.SlotsPerFloor .. " more parking bays.")
		or ("Buy all bays on level " .. floors .. " first."), Font = K.BODY, TextSize = 18, TextColor3 = P.ink, TextWrapped = true, Outline = false,
		Position = UDim2.fromOffset(20, 64), Size = UDim2.new(1, -40, 0, 54), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 44 })
	c.buy = K.toy(c.box, { Name = "BuyFloor", Text = "BUY LEVEL  " .. money(cost), Color = (full and store.Money >= cost) and P.orange or P.grey, Size = UDim2.fromOffset(280, 66),
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), TextSize = 22, ZIndex = 45, OnClick = function()
			local cur = store.State
			if not cur then
				return
			end
			if cur.slots < (cur.floors or 1) * BaseLayout.SlotsPerFloor then
				UI.Toast("Buy all bays on this level first.", "warn")
				return
			end
			actions.BuyFloor(cur.floors or 1)
		end })
	c.cost, c.full = cost, full
	c.padFirst = c.buy
end

-- the car's action card (selection): stats + UPGRADE / STORE / GEAR / SELL
local function updateCarCard(s)
	local c = s.card
	if not c or c.kind ~= "car" then
		return
	end
	local st = store.State
	local car = st and findCar(st, c.uid)
	local def = car and CarConfig.ById[car.typeId]
	if not def then
		return
	end
	c.car = car
	local now = store.ServerNow()
	c.level.Text = string.format("LEVEL %d / %d", car.level, def.maxLevel)
	c.earns.Text = "+" .. money(CarConfig.CarIncome(car, now)) .. "/s"
	c.worth.Text = "WORTH " .. money(CarConfig.SellPrice(def, car.level))
	local tag = UI.GearTag and UI.GearTag(car)
	c.gear.Text = tag and ("GEAR " .. tag) or "No gear"
	local ucost, ok = H.upgradeInfo(def, car)
	if ucost then
		c.up.SetColor(ok and P.blue or P.grey)
		c.up.SetText("UPGRADE", money(ucost))
	else
		c.up.SetColor(P.gold)
		c.up.SetText("MAX LEVEL", "")
	end
	c.gearBtn.SetColor(tag and P.cyan or P.yellow)
	c.sell.SetText("SELL", money(CarConfig.SellPrice(def, car.level)))
end

local function openCarCard(s, uid)
	local st = store.State
	local car = st and findCar(st, uid)
	local def = car and CarConfig.ById[car.typeId]
	if not def then
		return
	end
	local side = compact(s) and "bottom" or "right"
	local c = openCard(s, "car", 400, 330, rarityColor(def.rarity), string.upper(def.name), nil, side)
	c.uid = uid
	if H.isPrism(def.rarity) then
		local head = c.box:FindFirstChild("Head")
		local g = head and head:FindFirstChildOfClass("UIGradient")
		if g then
			g.Color, g.Rotation = H.PRISM, 0
		end
	end
	local z = 44
	c.level = label(c.box, { Text = "", TextSize = 20, TextColor3 = P.ink, Outline = false, Position = UDim2.fromOffset(20, 62), Size = UDim2.new(0.5, -20, 0, 26), ZIndex = z })
	label(c.box, { Text = string.upper(def.rarity), TextSize = 18, TextColor3 = K.lift(rarityColor(def.rarity), -0.3), Outline = false, AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -20, 0, 63), Size = UDim2.new(0.5, -20, 0, 26), TextXAlignment = Enum.TextXAlignment.Right, ZIndex = z })
	c.earns = label(c.box, { Text = "", TextSize = 30, TextColor3 = P.money, Outline = false, Position = UDim2.fromOffset(20, 90), Size = UDim2.new(0.55, -20, 0, 34), ZIndex = z })
	c.worth = label(c.box, { Text = "", Font = K.BODY, TextSize = 17, TextColor3 = P.muted, Outline = false, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -20, 0, 98),
		Size = UDim2.new(0.45, -20, 0, 22), TextXAlignment = Enum.TextXAlignment.Right, ZIndex = z })
	c.gear = label(c.box, { Text = "", Font = K.BODY, TextSize = 16, TextColor3 = P.muted, Outline = false, Position = UDim2.fromOffset(20, 128), Size = UDim2.new(1, -40, 0, 20),
		ZIndex = z })
	local grid = new("Frame", { Name = "Buttons", BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 156), Size = UDim2.new(1, -32, 0, 156), ZIndex = z }, c.box)
	new("UIGridLayout", { CellSize = UDim2.new(0.5, -6, 0, 72), CellPadding = UDim2.fromOffset(12, 10), SortOrder = Enum.SortOrder.LayoutOrder }, grid)
	local function btn(order, name, color, text, sub, onClick)
		local cell = new("Frame", { Name = name, BackgroundTransparency = 1, LayoutOrder = order, ZIndex = z }, grid)
		return K.toy(cell, { Name = name, Text = text, Sub = sub, Color = color, Size = UDim2.new(1, 0, 0, 72), TextSize = 22, SubSize = 15, ZIndex = z + 1, OnClick = onClick })
	end
	local function cur()
		local s2 = store.State
		return s2 and findCar(s2, uid)
	end
	c.up = btn(1, "Upgrade", P.blue, "UPGRADE", "", function()
		local x = cur()
		if x then
			H.upgradeCar(x)
		end
	end)
	c.store = btn(2, "Store", P.orange, "STORE", nil, function()
		local x = cur()
		if x and x.slot then
			H.parkOrStore(x)
		end
	end)
	c.gearBtn = btn(3, "Gear", P.yellow, "GEAR", nil, function()
		if UI.OnGear then
			UI.OnGear(uid)
		end
	end)
	c.sell = btn(4, "Sell", P.red, "SELL", "", function()
		local x = cur()
		if x then
			H.confirmSell(x)
		end
	end)
	c.padFirst = c.up
	updateCarCard(s)
end

---------------------------------------------------------------- selection: blur + the car lifted out (ViewportFrame)
local function setModelHidden(s, model, on)
	s.selHidden = s.selHidden or {}
	if on then
		for _, d in ipairs(model:GetDescendants()) do
			if (d:IsA("BasePart") or d:IsA("Decal")) and s.selHidden[d] == nil then
				s.selHidden[d] = d.LocalTransparencyModifier
				d.LocalTransparencyModifier = 1
			end
		end
	else
		for d, v in pairs(s.selHidden) do
			pcall(function()
				d.LocalTransparencyModifier = v
			end)
		end
		table.clear(s.selHidden)
	end
end

-- the viewport camera that shows the clone exactly where the world camera sees the real car
local function mappedCamera(sel)
	local cam = Workspace.CurrentCamera
	local rel = sel.pivot:ToObjectSpace(cam.CFrame)
	return CFrame.new(rel.Position * sel.k) * rel.Rotation, cam.FieldOfView
end

local function heroCamera(sel, spin)
	local a = sel.a0 + 0.6 + spin
	local dir = Vector3.new(math.cos(a), 0.36, math.sin(a)).Unit
	local pos = sel.center + dir * sel.r
	return CFrame.lookAt(pos, sel.center), 38
end

local function finishDeselect(s)
	local sel = s.sel
	if not sel then
		return
	end
	s.sel = nil
	if sel.blur then
		pcall(function()
			sel.blur:Destroy()
		end)
	end
	pcall(function()
		sel.vp:Destroy()
	end)
	pcall(function()
		sel.glow:Destroy()
	end)
	setModelHidden(s, nil, false)
	if s.hl[sel.slot] then
		s.hl[sel.slot].Enabled = true
	end
	s.showOverview(true)
end

-- mode: "anim" (the car flies back into its bay), "fade" (the car is gone: fade out), "instant"
local function deselect(s, mode)
	local sel = s.sel
	if not sel then
		return
	end
	if s.card and s.card.kind == "car" then
		closeCard(s)
	end
	if mode == "instant" then
		finishDeselect(s)
		return
	end
	if sel.dir < 0 and (mode ~= "fade" or sel.fadeOut) then
		return -- already on its way back
	end
	sel.dir = -1
	sel.fadeOut = mode == "fade"
	if sel.blur then
		TweenService:Create(sel.blur, TweenInfo.new(LIFT_TIME * 0.9), { Size = 0 }):Play()
	end
	if sel.fadeOut then
		TweenService:Create(sel.vp, TweenInfo.new(0.25), { ImageTransparency = 1 }):Play()
	end
end

local function selectCar(s, slot)
	local st = store.State
	local car = st and carBySlot(st)[slot]
	local def = car and CarConfig.ById[car.typeId]
	local model = carModel(s, slot)
	if not (def and model) then
		return
	end
	deselect(s, "instant")
	closeCard(s)
	local ok, clone = pcall(H.cloneCar, model, def)
	if not ok or not clone then
		warnf("clone failed", clone)
		openCarCard(s, car.uid) -- the card still works without the lift effect
		return
	end
	local _, wsize = model:GetBoundingBox()
	local ccf, csize = clone:GetBoundingBox()
	local k = (wsize.Magnitude > 0.01) and (csize.Magnitude / wsize.Magnitude) or 1
	local vp = new("ViewportFrame", { Name = "SelectedCar", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Ambient = Color3.fromRGB(190, 190, 200),
		LightColor = Color3.fromRGB(255, 250, 240), LightDirection = Vector3.new(-1, -1.6, -0.6), ZIndex = 3 }, s.full)
	local vcam = new("Camera", { FieldOfView = Workspace.CurrentCamera.FieldOfView }, vp)
	vp.CurrentCamera = vcam
	clone.Parent = vp
	local glow = new("Frame", { Name = "Glow", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromScale(0.62, 0.62), ZIndex = 2 }, s.full)
	new("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Height }, glow)
	local rc = rarityColor(def.rarity)
	local rings = {}
	for i, sz in ipairs({ 1, 0.72, 0.46 }) do
		local ring = new("Frame", { BackgroundColor3 = rc:Lerp(WHITE, (i - 1) * 0.25), BackgroundTransparency = 1, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(sz, sz), ZIndex = 2 }, glow)
		K.corner(ring, 9999)
		local st2 = new("UIStroke", { Color = rc, Thickness = 4, Transparency = 1 }, ring)
		rings[i] = { f = ring, stroke = st2, alpha = 0.86 - i * 0.1 }
	end
	local center = ccf.Position
	local L = math.max(csize.X, csize.Z, csize.Y * 1.5)
	local aspect = math.max(0.3, viewportSize().X / viewportSize().Y)
	local narrow = aspect < 1.25
	local fit = math.tan(math.rad(19)) * math.min(1, aspect) * (narrow and 0.8 or 0.62)
	local sel = { slot = slot, uid = car.uid, model = model, clone = clone, vp = vp, vcam = vcam, glow = glow, rings = rings,
		pivot = carPivot(model), k = k, center = center, r = (L * 0.5) / fit, a = 0, dir = 1, spin = 0,
		shift = narrow and Vector2.new(0, -0.17) or Vector2.new(-0.17, 0) }
	local startCF = mappedCamera(sel)
	local rel = startCF.Position - center
	sel.a0 = math.atan2(rel.Z, rel.X)
	vcam.CFrame = startCF
	s.sel = sel
	setModelHidden(s, model, true) -- same frame as the clone appears: no double car
	if s.hl[slot] then
		s.hl[slot].Enabled = false
	end
	local blur = new("BlurEffect", { Name = "GarageViewBlur", Size = 0 }, Lighting)
	sel.blur = blur
	TweenService:Create(blur, TweenInfo.new(LIFT_TIME), { Size = 18 }):Play()
	s.showOverview(false)
	openCarCard(s, car.uid)
	UI.Sfx("open")
end

-- per frame: lift / spin / return
local function stepSelection(s, dt)
	local sel = s.sel
	if not sel then
		return
	end
	sel.a = math.clamp(sel.a + sel.dir * dt / LIFT_TIME, 0, 1)
	sel.spin += dt * 0.35
	local e = smooth(sel.a)
	local fromCF, fromFov = mappedCamera(sel)
	local toCF, toFov = heroCamera(sel, sel.spin * e)
	sel.vcam.CFrame = fromCF:Lerp(toCF, e)
	sel.vcam.FieldOfView = fromFov + (toFov - fromFov) * e
	sel.vp.Position = UDim2.fromScale(sel.shift.X * e, sel.shift.Y * e)
	sel.glow.Position = UDim2.fromScale(0.5 + sel.shift.X, 0.5 + sel.shift.Y)
	for _, r in ipairs(sel.rings) do
		r.f.BackgroundTransparency = 1 - (1 - r.alpha) * e
		r.stroke.Transparency = 1 - 0.5 * e
	end
	sel.glow.Rotation = sel.spin * 20
	if sel.dir < 0 and sel.a <= 0 then
		finishDeselect(s)
	end
end

---------------------------------------------------------------- hitboxes, highlights, bay labels
local function rebuildFloor(s)
	local st = store.State
	if not st then
		return
	end
	s.hits:ClearAllChildren()
	for _, h in pairs(s.hl) do
		pcall(function()
			h:Destroy()
		end)
	end
	table.clear(s.hl)
	for _, l in pairs(s.labels) do
		l:Destroy()
	end
	table.clear(s.labels)
	s.bayWorld = {}
	s.hover = nil
	local B = s.B
	local bySlot = carBySlot(st)
	local first, last = floorSlots(s.floor)
	local bayH = B.fh * 0.5
	for slot = first, last do
		local scf = BaseLayout.SlotCFrame(s.index, slot)
		local car = bySlot[slot]
		local model = car and carModel(s, slot)
		local cf, size
		if model then
			cf, size = model:GetBoundingBox()
			size += Vector3.new(0.3, 0.3, 0.3)
		else
			local rot = scf - scf.Position
			cf = CFrame.new(scf.Position) * rot * CFrame.new(0, bayH / 2, 0)
			size = Vector3.new(B.pitch * 1.9, bayH, B.pitch * 0.9)
		end
		local kind = car and "car" or (slot <= st.slots and "empty" or (slot == st.slots + 1 and "next" or "locked"))
		local hb = new("Part", { Name = "Bay" .. slot, Anchored = true, CanCollide = false, CanTouch = false, CanQuery = true, CastShadow = false, Transparency = 1,
			Size = size, CFrame = cf }, s.hits)
		hb:SetAttribute("Slot", slot)
		hb:SetAttribute("Kind", kind)
		s.bayWorld[slot] = (scf * CFrame.new(0, bayH * 0.55, 0)).Position
		if model and kind == "car" then
			local def = CarConfig.ById[car.typeId]
			s.hl[slot] = new("Highlight", { Name = "CarOutline", Adornee = model, DepthMode = Enum.HighlightDepthMode.Occluded, FillColor = WHITE, FillTransparency = 1,
				OutlineColor = WHITE, OutlineTransparency = 0.45, Enabled = not (s.sel and s.sel.slot == slot) }, s.folder)
			s.hl[slot]:SetAttribute("Rarity", def and def.rarity or "")
		end
		-- a pill on every empty / locked bay
		local txt, color
		if kind == "empty" then
			txt, color = "+ PARK", P.green
		elseif kind == "next" then
			local cost = EconomyConfig.SlotCosts[slot]
			txt, color = cost and ("BUY  " .. money(cost)) or "LOCKED", (cost and store.Money >= cost) and P.blue or P.grey
		elseif kind == "locked" then
			txt, color = "LOCKED", P.grey
		end
		if txt then
			local f = K.pill(s.layer, txt, color, { H = 32, TextSize = 17 })
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			f.ZIndex = 12
			for _, d in ipairs(f:GetDescendants()) do
				if d:IsA("GuiObject") then
					d.ZIndex = 13
				end
			end
			f.Visible = false
			s.labels[slot] = f
		end
	end
	-- hover highlight follows the outline set
	s.hoverSlot = nil
end

local function setHover(s, slot, kind)
	if s.hoverSlot == slot then
		return
	end
	local old = s.hoverSlot and s.hl[s.hoverSlot]
	if old then
		old.OutlineTransparency, old.FillTransparency, old.OutlineColor = 0.45, 1, WHITE
	end
	s.hoverSlot = slot
	local h = slot and s.hl[slot]
	if h then
		local r = h:GetAttribute("Rarity")
		h.OutlineColor = (r and CarConfig.Rarities[r]) and rarityColor(r) or WHITE
		h.OutlineTransparency, h.FillTransparency = 0, 0.82
	end
	local st = store.State
	local car = slot and st and carBySlot(st)[slot]
	local def = car and CarConfig.ById[car.typeId]
	if def then
		s.tip.Text = string.format("%s  ·  LV %d  ·  +%s/s", def.name, car.level, money(CarConfig.CarIncome(car, store.ServerNow())))
	elseif kind == "empty" then
		s.tip.Text = s.pad and "Empty bay: press A to park a car" or "Empty bay: click to park a car"
	elseif kind == "next" then
		s.tip.Text = s.pad and "Locked bay: press A to buy it" or "Locked bay: click to buy it"
	elseif kind == "locked" then
		s.tip.Text = "Locked bay"
	end
	s.tipFrame.Visible = slot ~= nil
end

local function bayKind(s, slot)
	local hb = slot and s.hits and s.hits:FindFirstChild("Bay" .. slot)
	return hb and hb:GetAttribute("Kind")
end

-- what a click / tap / gamepad A on a bay does
local function openBay(s, slot, kind)
	if kind == "car" then
		selectCar(s, slot)
	elseif kind == "empty" then
		openStorage(s, slot)
	elseif kind == "next" or kind == "locked" then
		openLocked(s, slot)
	end
end

-- the bays of the shown level, left to right on screen
local function bayOrder(s)
	local list = {}
	for slot, w in pairs(s.bayWorld or {}) do
		local p = toLayer(s, w)
		table.insert(list, { slot = slot, x = p.X, y = p.Y })
	end
	table.sort(list, function(a, b)
		if math.abs(a.x - b.x) > 1 then
			return a.x < b.x
		end
		if math.abs(a.y - b.y) > 1 then
			return a.y < b.y
		end
		return a.slot < b.slot
	end)
	return list
end

local function raycastHit(s, ray)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { s.hits }
	local r = Workspace:Raycast(ray.Origin, ray.Direction.Unit * 2000, params)
	return r and r.Instance
end

---------------------------------------------------------------- overview UI (top title, floor arrows, bottom bar)
local function updateBar(s)
	local st = store.State
	if not st or not s.bar then
		return
	end
	local floors = st.floors or 1
	local parked, stored, commons = 0, 0, 0
	for _, car in ipairs(st.cars) do
		if car.slot then
			parked += 1
		else
			stored += 1
			local def = CarConfig.ById[car.typeId]
			if def and def.rarity == "Common" then
				commons += 1
			end
		end
	end
	s.title.Text = string.format("MY GARAGE  ·  LEVEL %d / %d", s.floor, floors)
	s.sub.Text = string.format("+%s/s   ·   %d / %d bays", money(store.Income or 0), parked, st.slots)
	s.floorLabel.Text = "LEVEL " .. s.floor
	local canUp = s.floor < floors or floors < BaseLayout.MaxFloors
	s.upBtn.SetColor(s.floor < floors and P.blue or (canUp and P.orange or P.grey))
	s.upBtn.SetText(s.floor < floors and "▲" or (canUp and "+" or "▲"))
	s.downBtn.SetColor(s.floor > 1 and P.blue or P.grey)
	s.bar.park.SetColor(#st.cars > 0 and P.green or P.grey)
	s.bar.commons.SetText("SELL COMMONS", tostring(math.min(commons, 100)))
	s.bar.commons.SetColor(commons > 0 and P.red or P.grey)
	s.bar.storage.SetText("STORAGE", tostring(stored))
end

local function buildGui(s)
	local pg = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui") or Players.LocalPlayer:WaitForChild("PlayerGui")
	local gui = new("ScreenGui", { Name = "GarageViewUI", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 9, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	pcall(function()
		gui.ScreenInsets = Enum.ScreenInsets.None
	end)
	s.gui = gui
	s.full = new("Frame", { Name = "Full", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 1 }, gui)
	s.scale = guiScale()
	s.layer = new("Frame", { Name = "Layer", BackgroundTransparency = 1, Size = UDim2.fromScale(1 / s.scale, 1 / s.scale), ZIndex = 10 }, gui)
	s.uiScale = new("UIScale", { Scale = s.scale }, s.layer)
	-- the buttons and titles sit inside the phone safe area (notch, rounded corners, home bar); the black backdrop,
	-- the bay pills and the cards keep the full screen. A probe ScreenGui with the safe insets measures the area.
	s.safe = new("Frame", { Name = "Safe", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 20 }, s.layer)
	s.insets = { 0, 0, 0, 0 }
	local probeGui = new("ScreenGui", { Name = "GarageViewSafeProbe", ResetOnSpawn = false, IgnoreGuiInset = true, Enabled = true })
	local okInsets = pcall(function()
		probeGui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	end)
	if okInsets then
		s.probe = new("Frame", { Name = "Probe", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, probeGui)
		probeGui.Parent = pg
		onClose(s, function()
			probeGui:Destroy()
		end)
	else
		probeGui:Destroy()
	end
	local ph = compact(s)

	-- title
	local top = new("Frame", { Name = "Top", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, ph and 46 or 18),
		Size = UDim2.fromOffset(ph and 360 or 640, 74), ZIndex = 11 }, s.safe)
	s.top = top
	s.title = label(top, { Text = "MY GARAGE", TextSize = ph and 26 or 38, Size = UDim2.new(1, 0, 0, 44), TextXAlignment = Enum.TextXAlignment.Center, Outline = 3, ZIndex = 12 })
	s.sub = label(top, { Text = "", Font = K.BODY, TextSize = ph and 17 or 21, TextColor3 = Color3.fromRGB(150, 245, 160), Position = UDim2.fromOffset(0, 44),
		Size = UDim2.new(1, 0, 0, 26), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 12 })

	-- close (top right)
	s.closeBtn = K.toy(s.safe, { Name = "CloseGarage", Text = "X", Color = P.red, Size = UDim2.fromOffset(64, 70), AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, ph and 46 or 16), TextSize = 30, ZIndex = 20, OnClick = function()
			GV.Close("button")
		end })

	-- floor arrows (right middle)
	local nav = new("Frame", { Name = "Floors", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -16, 0.5, 0), Size = UDim2.fromOffset(86, 210), ZIndex = 11 },
		s.safe)
	s.nav = nav
	s.upBtn = K.toy(nav, { Name = "Up", Text = "▲", Color = P.blue, Size = UDim2.fromOffset(86, 72), TextSize = 30, ZIndex = 12, OnClick = function()
		s.goFloor(s.floor + 1)
	end })
	s.floorLabel = label(nav, { Text = "", TextSize = 20, Position = UDim2.fromOffset(0, 82), Size = UDim2.new(1, 0, 0, 40), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 12 })
	s.downBtn = K.toy(nav, { Name = "Down", Text = "▼", Color = P.blue, Size = UDim2.fromOffset(86, 72), Position = UDim2.fromOffset(0, 134), TextSize = 30, ZIndex = 12, OnClick = function()
		s.goFloor(s.floor - 1)
	end })

	-- bottom bar (v31: PARK BEST, SELL COMMONS, STORAGE, BACKPACK, OTHER CARS; v32: + MORE -> REBIRTH / JOBS / TRADE)
	-- 6 buttons: the width shrinks to the screen (the safe area insets come later: keep a margin)
	local bh = ph and 70 or 78
	local bw = math.clamp(math.floor((logical(s).X - 80 - 12 * 5) / 6), 80, ph and 104 or 190)
	local bar = new("Frame", { Name = "Bar", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -18), Size = UDim2.fromOffset(bw * 6 + 60, bh),
		ZIndex = 11 }, s.safe)
	K.list(bar, Enum.FillDirection.Horizontal, 12, Enum.HorizontalAlignment.Center)
	s.bar = { frame = bar }
	s.bar.park = K.toy(bar, { Name = "ParkBest", Text = "PARK BEST", Color = P.green, Size = UDim2.fromOffset(bw, bh), TextSize = ph and 15 or 22, LayoutOrder = 1, ZIndex = 12,
		OnClick = function()
			H.parkBest()
		end })
	s.bar.commons = K.toy(bar, { Name = "SellCommons", Text = "SELL COMMONS", Sub = "", Color = P.red, Size = UDim2.fromOffset(bw, bh), TextSize = ph and 13 or 20, LayoutOrder = 2,
		ZIndex = 12, OnClick = function()
			H.sellCommons()
		end })
	s.bar.storage = K.toy(bar, { Name = "Storage", Text = "STORAGE", Sub = "", Color = P.orange, Size = UDim2.fromOffset(bw, bh), TextSize = ph and 15 or 22, LayoutOrder = 3, ZIndex = 12,
		OnClick = function()
			if s.card and s.card.kind == "storage" then
				closeCard(s)
			else
				s.back("card")
				openStorage(s, nil)
			end
		end })
	-- BACKPACK / OTHER CARS: the HUD panels (Backpack.lua, the CARS index) shown over the garage view; closing one goes
	-- back to the garage overview (s.back), the camera stays where it is
	local more -- the MORE pop-up (built below)
	local function hudPanel(name)
		if more then
			more.Visible = false
		end
		if UI.GaragePanelOpen and UI.GaragePanelOpen() == name then
			UI.TogglePanel(nil)
			return
		end
		s.back("card")
		if not (UI.ShowPanelInGarage and UI.ShowPanelInGarage(name, s.layer, function()
			if session == s then
				s.back("card")
			end
		end)) then
			UI.Toast("Not available right now", "warn")
		end
	end
	s.bar.backpack = K.toy(bar, { Name = "Backpack", Text = "BACKPACK", Color = P.blue, Size = UDim2.fromOffset(bw, bh), TextSize = ph and 15 or 22, LayoutOrder = 4, ZIndex = 12,
		OnClick = function()
			hudPanel("backpack")
		end })
	s.bar.others = K.toy(bar, { Name = "OtherCars", Text = "OTHER CARS", Color = P.green, Size = UDim2.fromOffset(bw, bh), TextSize = ph and 13 or 20, LayoutOrder = 5, ZIndex = 12,
		OnClick = function()
			hudPanel("index")
		end })
	-- v32 MORE: the panels that lost their HUD buttons (REBIRTH, JOBS, TRADE) in one small pop-up above the bar
	s.bar.more = K.toy(bar, { Name = "More", Text = "MORE", Color = P.yellow, Size = UDim2.fromOffset(bw, bh), TextSize = ph and 15 or 22, LayoutOrder = 6, ZIndex = 12,
		OnClick = function()
			more.Visible = not more.Visible
		end })
	more = new("Frame", { Name = "MoreMenu", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -bh - 30),
		Size = UDim2.fromOffset(bw * 3 + 24, bh), Visible = false, ZIndex = 13 }, s.safe)
	K.list(more, Enum.FillDirection.Horizontal, 12, Enum.HorizontalAlignment.Center)
	s.more = more
	for i, it in ipairs({ { "Rebirth", "REBIRTH", P.cyan, "rebirth" }, { "Jobs", "JOBS", P.orange, "jobs" }, { "Trade", "TRADE", P.blue, "tradeList" } }) do
		K.toy(more, { Name = it[1], Text = it[2], Color = it[3], Size = UDim2.fromOffset(bw, bh), TextSize = ph and 15 or 22, LayoutOrder = i, ZIndex = 14,
			OnClick = function()
				hudPanel(it[4])
			end })
	end
	local touchOnly = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
	s.hint = label(s.safe, { Text = "", Font = K.BODY, TextSize = 17, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -bh - 28), Size = UDim2.fromOffset(600, 22),
		TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 11 })
	-- v31 review fix: the MORE pop-up sits on the hint line: the hint hides while it is open
	more:GetPropertyChangedSignal("Visible"):Connect(function()
		s.hint.Visible = s.bar.frame.Visible and not more.Visible -- (the bar shows only in the overview)
	end)
	function s.updateHint()
		s.hint.Text = s.pad and PAD_HINT or (touchOnly and "Tap a car to manage it" or "Click a car to manage it   ·   ▲ ▼ change level")
	end
	s.updateHint()
	-- safe area: re-measured every frame (cheap), applied when it changes
	function s.updateSafe()
		if not s.probe then
			return
		end
		local ok, l, t, r, b = pcall(function()
			local fp, fs = s.full.AbsolutePosition, s.full.AbsoluteSize
			local pp, ps = s.probe.AbsolutePosition, s.probe.AbsoluteSize
			if ps.X < 1 or ps.Y < 1 or fs.X < 1 or fs.Y < 1 then
				return 0, 0, 0, 0
			end
			return pp.X - fp.X, pp.Y - fp.Y, (fp.X + fs.X) - (pp.X + ps.X), (fp.Y + fs.Y) - (pp.Y + ps.Y)
		end)
		if not ok then
			return
		end
		local v = viewportSize()
		local function c(x, m)
			return math.clamp(math.floor((x or 0) + 0.5), 0, math.floor(m / 4))
		end
		l, t, r, b = c(l, v.X), c(t, v.Y), c(r, v.X), c(b, v.Y)
		local ins = s.insets
		if ins[1] == l and ins[2] == t and ins[3] == r and ins[4] == b then
			return
		end
		s.insets = { l, t, r, b }
		local k = s.scale
		s.safe.Position = UDim2.fromOffset(l / k, t / k)
		s.safe.Size = UDim2.new(1, -(l + r) / k, 1, -(t + b) / k)
	end

	-- hover tooltip (mouse)
	local tipFrame = new("Frame", { Name = "Tip", BackgroundColor3 = P.ink, BackgroundTransparency = 0.15, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 30),
		Visible = false, ZIndex = 30 }, s.layer)
	K.corner(tipFrame, 10)
	new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, tipFrame)
	s.tipFrame = tipFrame
	s.tip = label(tipFrame, { Text = "", Font = K.BODY, TextSize = 16, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), ZIndex = 31, NoFit = true })

	function s.showOverview(on)
		s.top.Visible = on
		s.nav.Visible = on
		s.bar.frame.Visible = on
		s.hint.Visible = on and not s.more.Visible
		if not on then
			s.more.Visible = false
			s.tipFrame.Visible = false
		end
	end
	gui.Parent = pg
	onClose(s, function()
		pcall(function()
			local so = GuiService.SelectedObject
			if so and so:IsDescendantOf(gui) then
				GuiService.SelectedObject = nil
			end
		end)
		gui:Destroy()
	end)
end

---------------------------------------------------------------- open / close
local function character()
	local ch = Players.LocalPlayer.Character
	local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	return ch, hrp, hum
end

local function nearOwnBase(index, extra)
	local _, hrp, hum = character()
	if not hrp or (hum and hum.Health <= 0) then
		return false
	end
	local c = BaseLayout.GetBaseCFrame(index).Position
	return (hrp.Position - c).Magnitude <= EconomyConfig.BaseActionDistance + (extra or 0)
end

function GV.IsOpen()
	return session ~= nil
end

-- ok, reason (a message for the player, or nil when there is nothing to say)
function GV.CanOpen()
	if not UI then
		return false, nil
	end
	if UI.IsCinematic() or Cine.IsScripted() then
		return false, nil
	end
	if UI.IsTradeLive and UI.IsTradeLive() then
		return false, "Finish your trade first"
	end
	local st = store.State
	if not st or not st.baseIndex then
		return false, "You have no garage yet"
	end
	local _, hrp, hum = character()
	if not hrp or (hum and hum.Health <= 0) then
		return false, nil
	end
	if not nearOwnBase(st.baseIndex) then
		return false, "Go to your garage to open it"
	end
	if not baseModel(st.baseIndex) then
		return false, "Your garage is still loading"
	end
	return true
end

local function controls(on)
	pcall(function()
		local ps = Players.LocalPlayer:FindFirstChild("PlayerScripts")
		local pm = ps and ps:FindFirstChild("PlayerModule")
		if pm then
			local c = require(pm):GetControls()
			if on then
				c:Enable()
			else
				c:Disable()
			end
		end
	end)
end

local function build(s)
	local st = store.State
	local cam = Workspace.CurrentCamera
	s.index = st.baseIndex
	s.B = GV.Bounds(s.index)
	s.floor = math.clamp(lastFloor, 1, st.floors or 1)

	-- 1. camera (restored last)
	local savedCF, savedType, savedFov = cam.CFrame, cam.CameraType, cam.FieldOfView
	onClose(s, function(reason)
		local c = Workspace.CurrentCamera
		if reason == "cinematic" or reason == "death" then
			Cine.ReleaseInstant() -- the cinematic takes the camera in this same frame
			c.CFrame = savedCF
		else
			c.CFrame = savedCF
			c.FieldOfView = savedFov
			Cine.ReleaseInstant()
			pcall(Cine.Flash, BLACK, 0, OPEN_FADE)
		end
		if savedType ~= Enum.CameraType.Scriptable and savedType ~= Enum.CameraType.Custom then
			c.CameraType = savedType
		end
	end)
	Cine.Take()

	-- 2. the HUD goes, our layer comes
	UI.SetGarageMode(true)
	onClose(s, function()
		UI.SetGarageMode(false)
	end)

	-- 3. lighting
	holdLighting(s)

	-- 4. input: movement sunk, floor keys, back keys, controls off, free mouse
	controls(false)
	local mouseIcon = UserInputService.MouseIconEnabled
	onClose(s, function()
		ContextActionService:UnbindAction(SINK_NAME)
		UserInputService.MouseIconEnabled = mouseIcon
		if not UI.IsCinematic() then
			controls(true)
		end
	end)
	-- gamepad: a focused bay on the shown level (D-pad / left stick ◀ ▶), A opens it exactly like a click
	s.pad = false
	pcall(function()
		s.pad = isPad(UserInputService:GetLastInputType())
	end)
	s.stickArmed = true
	function s.setPad(on)
		if s.pad == on then
			return
		end
		s.pad = on
		if not on then
			s.focus = nil
		end
		if s.updateHint then
			s.updateHint()
		end
	end
	function s.moveFocus(dir)
		if session ~= s or s.move or s.sel or s.card then
			return
		end
		local order = bayOrder(s)
		if #order == 0 then
			return
		end
		local idx
		for i, e in ipairs(order) do
			if e.slot == s.focus then
				idx = i
			end
		end
		if idx then
			idx = math.clamp(idx + dir, 1, #order)
		else
			idx = dir > 0 and 1 or #order
		end
		if order[idx].slot ~= s.focus then
			s.focus = order[idx].slot
			UI.Sfx("click")
		end
	end
	function s.activateFocus()
		if session ~= s or s.move or s.sel or s.card then
			return
		end
		if not (s.focus and s.bayWorld[s.focus]) then
			local order = bayOrder(s)
			s.focus = order[1] and order[1].slot
		end
		local kind = bayKind(s, s.focus)
		if kind then
			openBay(s, s.focus, kind)
			padSelectCard(s)
		end
	end
	local PASS_ON_CARD = { [Enum.KeyCode.ButtonA] = true, [Enum.KeyCode.DPadUp] = true, [Enum.KeyCode.DPadDown] = true, [Enum.KeyCode.DPadLeft] = true,
		[Enum.KeyCode.DPadRight] = true, [Enum.KeyCode.Thumbstick1] = true }
	ContextActionService:BindActionAtPriority(SINK_NAME, function(_, inputState, input)
		if session ~= s then
			return Enum.ContextActionResult.Sink
		end
		local kc = input.KeyCode
		if isPad(input.UserInputType) or kc == Enum.KeyCode.ButtonA or kc == Enum.KeyCode.ButtonB or kc == Enum.KeyCode.Thumbstick1 or string.sub(kc.Name, 1, 4) == "DPad" then
			s.setPad(true)
		end
		-- a card is up: the gamepad drives the GUI selection inside it (B still goes back)
		if s.card and PASS_ON_CARD[kc] then
			if kc == Enum.KeyCode.ButtonA and inputState == Enum.UserInputState.Begin then
				local inCard = false
				pcall(function()
					local so = GuiService.SelectedObject
					inCard = so ~= nil and so:IsDescendantOf(s.card.holder)
				end)
				if not inCard then
					padSelectCard(s)
					return Enum.ContextActionResult.Sink
				end
			end
			return Enum.ContextActionResult.Pass
		end
		if kc == Enum.KeyCode.Thumbstick1 then
			local x = input.Position and input.Position.X or 0
			if inputState == Enum.UserInputState.End or math.abs(x) < 0.35 then
				s.stickArmed = true
			elseif s.stickArmed and math.abs(x) > 0.7 then
				s.stickArmed = false
				s.moveFocus(x > 0 and 1 or -1)
			end
			return Enum.ContextActionResult.Sink
		end
		if inputState == Enum.UserInputState.Begin then
			if kc == Enum.KeyCode.Up or kc == Enum.KeyCode.W or kc == Enum.KeyCode.DPadUp or kc == Enum.KeyCode.PageUp then
				s.goFloor(s.floor + 1)
			elseif kc == Enum.KeyCode.Down or kc == Enum.KeyCode.S or kc == Enum.KeyCode.DPadDown or kc == Enum.KeyCode.PageDown then
				s.goFloor(s.floor - 1)
			elseif kc == Enum.KeyCode.DPadLeft then
				s.moveFocus(-1)
			elseif kc == Enum.KeyCode.DPadRight then
				s.moveFocus(1)
			elseif kc == Enum.KeyCode.ButtonA then
				s.activateFocus()
			elseif kc == Enum.KeyCode.ButtonB or kc == Enum.KeyCode.Backspace then
				s.back()
			end
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 50,
		Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D, Enum.KeyCode.Space, Enum.KeyCode.Up, Enum.KeyCode.Down, Enum.KeyCode.Left,
		Enum.KeyCode.Right, Enum.KeyCode.PageUp, Enum.KeyCode.PageDown, Enum.KeyCode.Backspace, Enum.KeyCode.ButtonA, Enum.KeyCode.ButtonB,
		Enum.KeyCode.DPadUp, Enum.KeyCode.DPadDown, Enum.KeyCode.DPadLeft, Enum.KeyCode.DPadRight, Enum.KeyCode.Thumbstick1)

	-- 5. our world objects (void, hitboxes, outlines)
	s.folder = new("Folder", { Name = "GarageView" }, Workspace)
	s.hits = new("Folder", { Name = "Hitboxes" }, s.folder)
	onClose(s, function()
		s.folder:Destroy()
	end)

	-- 6. world hiding (characters, props in front of the garage)
	onClose(s, function()
		restoreHidden(s)
	end)

	-- 7. GUI
	buildGui(s)
	-- v31: a BACKPACK / OTHER CARS panel hosted in our layer goes back under the HUD root before the layer is destroyed
	onClose(s, function()
		if UI.GaragePanelOpen and UI.GaragePanelOpen() then
			UI.TogglePanel(nil)
		end
	end)

	-- 8. selection / card go first on close
	onClose(s, function()
		closeCard(s)
		deselect(s, "instant")
		setModelHidden(s, nil, false)
	end)

	-- floor moves
	local _, fov0, camX = frameFor(s, s.floor)
	s.endX = camX + 4
	function s.goFloor(f, instant)
		local cur = store.State
		if session ~= s or not cur then
			return
		end
		local floors = cur.floors or 1
		if f < 1 then
			return
		end
		if f > floors then
			if floors < BaseLayout.MaxFloors then
				deselect(s, "instant")
				if s.card and s.card.kind == "floor" then
					closeCard(s)
				else
					openBuyFloor(s)
				end
			else
				UI.Toast("This is the top level", "info")
			end
			return
		end
		if f == s.floor and not instant then
			return
		end
		closeCard(s)
		deselect(s, "instant")
		local from = s.floor
		s.floor = f
		s.focus = nil -- the gamepad focus starts again on the new level
		lastFloor = f
		local cf, fov, cx = frameFor(s, f)
		s.endX = cx + 4
		rebuildFloor(s)
		if instant then
			buildTube(s, f, f)
			s.move = nil
			s.camCF, s.fov = cf, fov
		else
			buildTube(s, math.min(from, f), math.max(from, f))
			local c = Workspace.CurrentCamera
			s.move = { from = c.CFrame, fromFov = c.FieldOfView, to = cf, toFov = fov, t = 0 }
			UI.Sfx("click")
		end
		updateBar(s)
	end
	-- back: card -> selection -> close the view
	function s.back(only)
		if session ~= s then
			return
		end
		if only == nil and UI.GaragePanelOpen and UI.GaragePanelOpen() then
			UI.TogglePanel(nil) -- BACKPACK / OTHER CARS close first (back key / gamepad B)
			return
		end
		if s.sel then
			deselect(s, "anim")
			closeCard(s)
		elseif s.card then
			closeCard(s)
		elseif only ~= "card" then
			GV.Close("back")
		end
	end
	s.fov = fov0
	s.goFloor(s.floor, true)
	hideForeground(s)
	hideCharacters(s)
	local c = Workspace.CurrentCamera
	c.CFrame, c.FieldOfView = s.camCF, s.fov
	pcall(Cine.Flash, BLACK, 0, OPEN_FADE)

	-- live data
	s.dirty = false
	connect(s, store.Changed.Event, function()
		s.dirty = true
	end)
	connect(s, store.MoneyChanged.Event, function()
		s.moneyDirty = true
	end)
	local carsFolder = s.B.model and s.B.model:FindFirstChild("Cars")
	if carsFolder then
		connect(s, carsFolder.ChildAdded, function()
			s.dirty = true
		end)
		connect(s, carsFolder.ChildRemoved, function()
			s.dirty = true
		end)
	end

	-- clicks / taps on the 3D view (never through a GUI button)
	connect(s, UserInputService.InputBegan, function(input, gp)
		if session ~= s then
			return
		end
		if input.KeyCode == Enum.KeyCode.Escape then
			s.back()
			return
		end
		if gp then
			return
		end
		local t = input.UserInputType
		if t ~= Enum.UserInputType.MouseButton1 and t ~= Enum.UserInputType.Touch then
			return
		end
		if s.move then
			return
		end
		if s.sel or s.card then
			s.back("card") -- a tap outside the card closes it (and drops the selection)
			return
		end
		local cam2 = Workspace.CurrentCamera
		local hit = raycastHit(s, cam2:ScreenPointToRay(input.Position.X, input.Position.Y))
		if not hit then
			return
		end
		openBay(s, hit:GetAttribute("Slot"), hit:GetAttribute("Kind"))
	end)
	-- the last input decides the hint and whether the mouse or the gamepad focus drives the highlight
	if UserInputService.LastInputTypeChanged then
		connect(s, UserInputService.LastInputTypeChanged, function(t)
			if session ~= s then
				return
			end
			if isPad(t) then
				s.setPad(true)
			elseif t == Enum.UserInputType.MouseMovement or t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch or t == Enum.UserInputType.Keyboard then
				s.setPad(false)
			end
		end)
	end
	connect(s, GuiService.MenuOpened, function()
		GV.Close("menu")
	end)

	-- death / respawn / character gone
	local ch, _, hum = character()
	if hum then
		connect(s, hum.Died, function()
			GV.Close("death")
		end)
	end
	connect(s, Players.LocalPlayer.CharacterAdded, function()
		GV.Close("respawn")
	end)
	if ch then
		connect(s, ch.AncestryChanged, function(_, parent)
			if parent == nil then
				GV.Close("respawn")
			end
		end)
	end
	onClose(s, function()
		for _, cn in ipairs(s.conns) do
			cn:Disconnect()
		end
		table.clear(s.conns)
	end)

	-- the frame loop: camera, selection, hover, labels, live refresh
	local errors = 0
	local hoverClock = 0
	local lastVp = viewportSize()
	RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Camera.Value + 2, function(dt)
		if session ~= s then
			return
		end
		local ok, err = pcall(function()
			local cam2 = Workspace.CurrentCamera
			if cam2.CameraType ~= Enum.CameraType.Scriptable then
				cam2.CameraType = Enum.CameraType.Scriptable -- someone else let go of it: the menu keeps it
			end
			local vpNow = viewportSize()
			if vpNow ~= lastVp then
				lastVp = vpNow
				s.scale = guiScale()
				s.uiScale.Scale = s.scale
				s.layer.Size = UDim2.fromScale(1 / s.scale, 1 / s.scale)
				s.insets = { -1, -1, -1, -1 } -- re-apply the safe area at the new scale
				local cf, fov, cx = frameFor(s, s.floor)
				s.camCF, s.fov, s.endX = cf, fov, cx + 4
				buildTube(s, s.floor, s.floor)
				s.move = nil
			end
			if s.move then
				local m = s.move
				m.t += dt
				local e = smooth(m.t / FLOOR_MOVE)
				cam2.CFrame = m.from:Lerp(m.to, e)
				cam2.FieldOfView = m.fromFov + (m.toFov - m.fromFov) * e
				if m.t >= FLOOR_MOVE then
					s.move = nil
					s.camCF, s.fov = m.to, m.toFov
					buildTube(s, s.floor, s.floor)
				end
			else
				cam2.CFrame = s.camCF
				cam2.FieldOfView = s.fov
			end
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
			UserInputService.MouseIconEnabled = true
			-- own character: the camera scripts may write its transparency
			local me = Players.LocalPlayer.Character
			if me then
				for _, d in ipairs(me:GetDescendants()) do
					if d:IsA("BasePart") or d:IsA("Decal") then
						if s.hidden[d] == nil then
							s.hidden[d] = 0
						end
						d.LocalTransparencyModifier = 1
					end
				end
			end
			if s.dirty then
				s.dirty = false
				s.refresh()
				if session ~= s then
					return -- the refresh closed the view (base unassigned): nothing of this frame is left to touch
				end
			elseif s.moneyDirty then
				s.moneyDirty = false
				updateBar(s)
				updateCarCard(s)
				if s.card and s.card.buy and s.card.cost then
					local okColor = s.card.kind == "floor" and (P.orange) or P.blue
					s.card.buy.SetColor((store.Money >= s.card.cost and (s.card.kind ~= "floor" or s.card.full)) and okColor or P.grey)
				end
			end
			stepSelection(s, dt)
			if session ~= s then
				return
			end
			s.updateSafe()
			-- bay pills
			local showLabels = not s.sel and not s.move
			for slot, f in pairs(s.labels) do
				local w = s.bayWorld[slot]
				if showLabels and w then
					local p, on = toLayer(s, w)
					f.Visible = on
					f.Position = UDim2.fromOffset(p.X, p.Y)
				else
					f.Visible = false
				end
			end
			-- hover (mouse)
			hoverClock += dt
			if hoverClock >= 0.05 then
				hoverClock = 0
				if s.pad then
					-- gamepad focus: the first bay when nothing is focused yet
					if not s.sel and not s.card and not s.move then
						if not (s.focus and s.bayWorld[s.focus]) then
							local order = bayOrder(s)
							s.focus = order[1] and order[1].slot
						end
						setHover(s, s.focus, bayKind(s, s.focus))
						local w = s.focus and s.bayWorld[s.focus]
						if w and s.tipFrame.Visible then
							local p = toLayer(s, w)
							s.tipFrame.Position = UDim2.fromOffset(p.X + 24, p.Y - 56)
						end
					elseif s.hoverSlot then
						setHover(s, nil)
					end
				elseif UserInputService.MouseEnabled and not s.sel and not s.card and not s.move then
					local mp = UserInputService:GetMouseLocation()
					local hit = raycastHit(s, cam2:ViewportPointToRay(mp.X, mp.Y))
					setHover(s, hit and hit:GetAttribute("Slot"), hit and hit:GetAttribute("Kind"))
					if s.tipFrame.Visible then
						s.tipFrame.Position = UDim2.fromOffset(mp.X / s.scale + 18, mp.Y / s.scale + 14)
					end
				elseif s.hoverSlot then
					setHover(s, nil)
				end
			end
		end)
		if not ok then
			errors += 1
			warnf("frame error", err)
			if errors >= 5 then
				GV.Close("error")
			end
		end
	end)
	onClose(s, function()
		RunService:UnbindFromRenderStep(RENDER_NAME)
	end)

	-- live refresh (cars added / removed / sold / upgraded, bays bought, floors built)
	function s.refresh()
		local cur = store.State
		if not cur or cur.baseIndex ~= s.index then
			GV.Close("base")
			return
		end
		local floors = cur.floors or 1
		if s.floor > floors then
			s.goFloor(floors, true)
		end
		-- the selected car: still parked in that bay?
		if s.sel then
			local car = findCar(cur, s.sel.uid)
			local model = carModel(s, s.sel.slot)
			if not car or car.slot ~= s.sel.slot or not model then
				deselect(s, (model and model == s.sel.model) and "anim" or "fade")
			elseif model ~= s.sel.model then
				setModelHidden(s, nil, false) -- rebuilt (upgrade / gear): hide the new model instead
				s.sel.model = model
				s.sel.pivot = carPivot(model)
				setModelHidden(s, model, true)
			end
		end
		rebuildFloor(s)
		if s.sel and s.hl[s.sel.slot] then
			s.hl[s.sel.slot].Enabled = false
		end
		local c = s.card
		if c then
			if c.kind == "car" then
				updateCarCard(s)
			elseif c.kind == "bay" then
				local occupied = carBySlot(cur)[c.slot]
				if occupied or c.slot > cur.slots then
					closeCard(s)
				elseif storedSig(cur) ~= c.sig then
					openStorage(s, c.slot)
				end
			elseif c.kind == "storage" then
				if storedSig(cur) ~= c.sig then
					openStorage(s, nil)
				end
			elseif c.kind == "locked" then
				if c.slot <= cur.slots then
					closeCard(s) -- bought
				end
			elseif c.kind == "floor" then
				if floors > c.floors then
					closeCard(s)
					s.goFloor(floors) -- the new level: ride up to it
				end
			end
		end
		updateBar(s)
	end
	s.refresh()

	-- range / base / cinematic / character watchdog
	task.spawn(function()
		while session == s do
			task.wait(0.5)
			if session ~= s then
				break
			end
			local cur = store.State
			local reason
			if UI.IsCinematic() then
				reason = "cinematic"
			elseif not cur or cur.baseIndex ~= s.index then
				reason = "base"
			else
				local _, hrp, hum2 = character()
				if not hrp or (hum2 and hum2.Health <= 0) then
					reason = "death"
				elseif not nearOwnBase(s.index) then -- the server's own range: actions never fail silently
					reason = "range"
				end
			end
			if reason then
				GV.Close(reason)
				break
			end
			pcall(hideCharacters, s)
		end
	end)
end

function GV.Open(source)
	if session then
		return true
	end
	local ok, why = GV.CanOpen()
	if not ok then
		if why then
			UI.Toast(why, "warn")
		end
		return false
	end
	local s = { cleanup = {}, conns = {}, hidden = {}, disabled = {}, hl = {}, labels = {}, source = source }
	session = s
	local built, err = pcall(build, s)
	if not built then
		warnf("open failed", err)
		GV.Close("error")
		UI.Toast("Could not open the garage", "error")
		return false
	end
	UI.Sfx("open")
	return true
end

-- every cleanup step runs, newest first, each in its own pcall; a second call is a no-op
function GV.Close(reason)
	local s = session
	if not s then
		return false
	end
	session = nil
	s.closed = reason or "close"
	for i = #s.cleanup, 1, -1 do
		local ok, err = pcall(s.cleanup[i], reason)
		if not ok then
			warnf("close step failed", reason, err)
		end
	end
	table.clear(s.cleanup)
	return true
end

-- the gamepad-focused bay of the open view (nil when none)
function GV.FocusedBay()
	return session and session.pad and session.focus or nil
end

function GV.Toggle()
	if session then
		GV.Close("button")
	else
		GV.Open("hud")
	end
end

function GV.Start(ui, cine)
	UI, Cine = ui, cine
	K = UI.Kit()
	P = K.P
	H = UI.GarageHelpers
	store, actions = K.store, K.actions
	UI.GarageView = GV
	UI.GarageViewClose = GV.Close
	UI.OnGarageButton = GV.Toggle
end

return GV
