local C = require(script.Parent.Config)
local MeshBuilder = require(script.Parent.MeshBuilder)
local RunService = game:GetService("RunService")
local catalog = script.Parent:FindFirstChild("BallDesigns")
local materials = { Enum.Material.SmoothPlastic, Enum.Material.Metal, Enum.Material.Neon, Enum.Material.Sandstone, Enum.Material.Glass }
local shapes = { Enum.PartType.Ball, Enum.PartType.Block, Enum.PartType.Cylinder }
local BallArt = {}
local V = Vector3.new
local WHITE = Color3.new(1, 1, 1)
local CASH_IMAGE = "rbxassetid://133706813365786" -- the UI cash icon (tools/ui_icons.json)

-- Variant looks on top of the Blender colours (palette slots Body / Band / Spot / Trim / Accent / Glow)
local LOOKS = {
	Gold = { Body = Color3.fromRGB(255, 196, 48), Band = Color3.fromRGB(255, 226, 120), Accent = Color3.fromRGB(170, 110, 20), material = Enum.Material.Foil },
	Diamond = { Body = Color3.fromRGB(170, 240, 255), Band = Color3.fromRGB(230, 252, 255), Accent = Color3.fromRGB(90, 170, 220), material = Enum.Material.Glass, transparency = 0.25 },
	Aura = { Body = Color3.fromRGB(130, 60, 230), Band = Color3.fromRGB(210, 160, 255), Glow = Color3.fromRGB(230, 170, 255) },
	Rainbow = {},
	Larping = { Body = Color3.fromRGB(40, 170, 80), Band = Color3.fromRGB(190, 255, 170), Accent = Color3.fromRGB(20, 90, 40), Trim = Color3.fromRGB(255, 210, 60) },
}

local function emitter(parent, props)
	local e = Instance.new("ParticleEmitter")
	e.LightEmission = 1
	for k, v in props do e[k] = v end
	e.Parent = parent
	return e
end

-- client-side animation of a ball's variant (rainbow colours, orbiting banknotes); stops when the ball is removed
local function animate(model, step)
	if not RunService:IsClient() then return end
	local conn
	conn = RunService.Heartbeat:Connect(function(dt)
		if not model.Parent then conn:Disconnect(); return end
		step(dt)
	end)
end

local function dress(model, root, look, diameter, compact)
	local parts = {}
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then table.insert(parts, p) end
	end
	local L = LOOKS[look]
	if not L then return end
	for _, p in parts do
		local slot = p:GetAttribute("Slot") or (p == root and "Body")
		if L[slot] then p.Color = L[slot] end
		if L.material and (slot == "Body" or slot == "Band") then p.Material = L.material end
		if L.transparency and slot == "Body" then p.Transparency = L.transparency end
	end
	if look == "Aura" then -- a breathing violet aura and light
		emitter(root, { Color = ColorSequence.new(Color3.fromRGB(200, 120, 255), WHITE), Rate = compact and 8 or 18, Lifetime = NumberRange.new(0.6, 1.1),
			Speed = NumberRange.new(0.4, 1.2) , SpreadAngle = Vector2.new(180, 180), Size = NumberSequence.new(diameter * 0.35, 0),
			Transparency = NumberSequence.new(0.3, 1) })
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness, l.Parent = Color3.fromRGB(190, 120, 255), diameter * 4, 1.4, root
	elseif look == "Rainbow" then -- the whole ball cycles through the rainbow
		local body = {}
		for _, p in parts do
			local slot = p:GetAttribute("Slot") or (p == root and "Body")
			if slot == "Body" or slot == "Band" or slot == "Glow" then table.insert(body, { p, slot == "Band" and 0.35 or slot == "Glow" and 0.6 or 0 }) end
		end
		local t = math.random()
		animate(model, function(dt)
			t = (t + dt * 0.25) % 1
			for _, e in body do e[1].Color = Color3.fromHSV((t + e[2]) % 1, 0.75, 1) end
		end)
		emitter(root, { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 80, 80)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(80, 255, 140)), ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 120, 255)) }),
			Rate = compact and 5 or 12, Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(0.5, 1.5), SpreadAngle = Vector2.new(180, 180),
			Size = NumberSequence.new(diameter * 0.15, 0) })
	elseif look == "Larping" then -- the richest ball: banknotes orbit it and cash rains off it
		local notes = {}
		local n = compact and 4 or 7
		for i = 1, n do
			local note = Instance.new("Part")
			note.Name, note.Anchored, note.CanCollide, note.CanQuery, note.CanTouch, note.CastShadow = "Banknote", true, false, false, false, false
			note.Size = V(0.62, 0.03, 0.3) * diameter
			note.Color, note.Material = Color3.fromRGB(110, 205, 110), Enum.Material.SmoothPlastic
			local band = Instance.new("Part")
			band.Name, band.Anchored, band.CanCollide, band.CanQuery, band.CanTouch, band.CastShadow = "Band", true, false, false, false, false
			band.Size, band.Color = V(0.14, 0.035, 0.31) * diameter, Color3.fromRGB(235, 255, 225)
			band.Parent, note.Parent = note, model
			notes[i] = { note, band, i * math.pi * 2 / n, 0.85 + (i % 3) * 0.1, (i % 2 == 0 and 1 or -1) * 0.35 }
		end
		emitter(root, { Texture = CASH_IMAGE, LightEmission = 0, Rate = compact and 2 or 5, Lifetime = NumberRange.new(1.2, 1.8),
			Speed = NumberRange.new(1, 2), SpreadAngle = Vector2.new(60, 60), Acceleration = V(0, -3, 0),
			Size = NumberSequence.new(diameter * 0.25), Rotation = NumberRange.new(-40, 40), RotSpeed = NumberRange.new(-90, 90) })
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness, l.Parent = Color3.fromRGB(140, 255, 140), diameter * 4, 1.2, root
		local t = 0
		animate(model, function(dt)
			t += dt
			local c = root.Position
			for _, e in notes do
				local a = e[3] + t * 1.6
				local r = diameter * e[4]
				local cf = CFrame.new(c + V(math.cos(a) * r, math.sin(a * 2 + e[3]) * diameter * 0.18 + e[5] * diameter * 0.3, math.sin(a) * r))
					* CFrame.Angles(0, -a, 0) * CFrame.Angles(0.35 * math.sin(t * 3 + e[3]), 0, 0.5)
				e[1].CFrame, e[2].CFrame = cf, cf
			end
		end)
	end
end

-- the old part-built designs (BallDesigns catalog) when the Blender mesh of a design is not available
local function fromParts(it, diameter, origin, compact)
	if not catalog then return nil end
	local section = it.section or it.id
	local ok, collection = pcall(require, catalog[string.format("Section%02d", section)])
	if not ok then return nil end
	local design = it.design or 1
	local rows = collection[design] or collection[1]
	local variant = C.Variants[it.v or 1]
	local model = Instance.new("Model")
	model.Name = C.DesignName(it)
	for i, row in rows do
		if compact and i > 4 and i < #rows - 3 and i % 3 == 0 then continue end
		local shape, finish, color, offset, size, rotation = table.unpack(row)
		local p = Instance.new("Part")
		p.Name = i == 1 and "Shell" or "Inlay"
		p.Shape = shapes[shape + 1]
		p.Size = size * diameter
		p.CFrame = origin * CFrame.new(offset * diameter) * rotation
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Color = variant.color and color:Lerp(variant.color, i == 1 and .5 or .15) or color
		p.Material = i == 1 and variant.material and Enum.Material[variant.material] or materials[finish + 1]
		if i == 1 and finish == 4 then p.Transparency = .34 end
		p.Parent = model
		if i == 1 then model.PrimaryPart = p; p.PivotOffset = p.CFrame:ToObjectSpace(origin) end
	end
	return model
end

-- Blender ball v3 (blender/balls.py): mesh "Ball_tNN_dK" at unit diameter, variant look on top.
function BallArt.Make(it, diameter, at, compact)
	local section = it.section or it.id
	local design = ((it.design or 1) - 1) % C.DesignCount + 1
	local origin = at or CFrame.identity
	local variant = C.Variants[it.v or 1] or C.Variants[1]
	local root = MeshBuilder.Create(string.format("Ball_t%02d_d%d", section, design), origin, nil, diameter)
	if not root then return fromParts(it, diameter, origin, compact) end
	local model = Instance.new("Model")
	model.Name = C.DesignName(it)
	root.Name = "Shell"
	root.Parent = model
	model.PrimaryPart = root
	root.PivotOffset = root.CFrame:ToObjectSpace(origin)
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false end
	end
	if variant.look then dress(model, root, variant.look, diameter, compact) end
	return model
end

return BallArt
