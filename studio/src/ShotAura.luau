-- CUE HUNTERS "Void Strike" aura (client, every client). It dresses the shooter, not the scene, so it reads on the
-- black void and never hides the stroke:
--   u (ShotPose.Progress)  0.00-0.30  the player lights up: highlight in the cue colour, rune ring, rising sparks
--                          0.14-0.40  the jump: a flame aura and a light trail follow the body into the air
--                          0.40-0.86  the draw: the aura burns brighter, a core of light grows on the cue tip
--   Release()              the core explodes: burst, double light wave, ring burst
-- Phones and other players' shots use half the particles. Everything is local and removed by Stop().
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local MeshBuilder = require(RS.Shared.MeshBuilder)
local V = Vector3.new
local WHITE = Color3.new(1, 1, 1)
local A = {}

local function smooth(x) x = math.clamp(x, 0, 1); return x * x * (3 - 2 * x) end
local function seg(u, a, b) return math.clamp((u - a) / (b - a), 0, 1) end

local function part(folder, size, color, shape, material)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Material, p.Color, p.Size = material or Enum.Material.Neon, color, size
	if shape then p.Shape = shape end
	p.Parent = folder
	return p
end

local function emitter(parent, props)
	local e = Instance.new("ParticleEmitter")
	e.LightEmission, e.Rate = 1, 0
	for k, v in props do e[k] = v end
	e.Parent = parent
	return e
end

-- o = { start = cue-ball position, dir = shot direction, root = HumanoidRootPart, char = Model, accent = Color3,
--       tier = 0..1, mine = bool }
function A.Start(o)
	local folder = Instance.new("Folder")
	folder.Name = "ShotAura"
	folder.Parent = workspace
	local k = math.clamp(o.tier or 0, 0, 1)
	local accent = o.accent or WHITE
	local hot = accent:Lerp(WHITE, 0.55)
	local lite = not o.mine or (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled)
	local pk = lite and 0.5 or 1
	local feet = o.root and (o.root.Position - V(0, 2.9, 0)) or (o.start - o.dir * 6 - V(0, 2.5, 0))
	local tip = o.start - o.dir * 0.55 + V(0, 0.1, 0)
	local S = { folder = folder, released = false, shake = 0 }

	-- the shooter glows: a highlight in the cue colour (outline brighter than the fill)
	local hl
	if o.char then
		hl = Instance.new("Highlight")
		hl.FillColor, hl.OutlineColor = accent, hot
		hl.FillTransparency, hl.OutlineTransparency = 1, 1
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.Adornee = o.char
		hl.Parent = folder
	end
	-- rune ring under the feet
	local ring = MeshBuilder.Create("AuraRing", CFrame.new(feet + V(0, 0.06, 0)), { Glow = accent }, 1)
	if ring then
		ring.Parent = folder
	else
		ring = part(folder, V(0.1, 9, 9), accent, Enum.PartType.Cylinder)
		ring.Transparency = 0.35
	end
	local ringIsMesh = ring:IsA("MeshPart")
	local ringBase = ring.Size
	ring.Size = ringBase * 0.05
	-- aura carrier following the body (with the jump): flames hugging the character, rising sparks, a soft shell
	local body = part(folder, V(3, 5.4, 3), accent)
	body.Transparency = 1
	local flames = emitter(body, {
		Color = ColorSequence.new(hot, accent), Lifetime = NumberRange.new(0.35, 0.75), Speed = NumberRange.new(4, 8 + 6 * k),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.3 + 0.9 * k), NumberSequenceKeypoint.new(1, 0) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) }),
		EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(8, 8), Acceleration = V(0, 7, 0),
		Shape = Enum.ParticleEmitterShape.Cylinder, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward, ZOffset = 0.5,
	})
	local sparks = emitter(body, {
		Color = ColorSequence.new(WHITE, accent), Lifetime = NumberRange.new(0.6, 1.2), Speed = NumberRange.new(5, 12),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0) }),
		EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(35, 35), Acceleration = V(0, 4, 0),
		Drag = 1.5, Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
	})
	local trailA0, trailA1 = Instance.new("Attachment"), Instance.new("Attachment")
	trailA0.Position, trailA1.Position, trailA0.Parent, trailA1.Parent = V(0, 2.4, 0), V(0, -2.4, 0), body, body
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1, trail.Lifetime, trail.LightEmission = trailA0, trailA1, 0.35, 1
	trail.Color, trail.Transparency = ColorSequence.new(hot, accent), NumberSequence.new(0.35, 1)
	trail.Enabled, trail.Parent = false, body
	local shell = part(folder, V(1, 1, 1), accent, Enum.PartType.Ball, Enum.Material.ForceField)
	shell.Transparency = 1
	local key = Instance.new("PointLight")
	key.Color, key.Range, key.Brightness, key.Shadows, key.Parent = accent, 18, 0, false, body
	-- the spin tornado: two counter-rotating rune rings around the waist + a force-field funnel
	local rings = {}
	for i = 1, 2 do
		local rr = MeshBuilder.Create("AuraRing", CFrame.new(feet), { Glow = i == 1 and accent or hot }, 0.7)
		if rr then rr.Parent = folder; rr.Transparency = 1; rings[i] = rr end
	end
	local funnel = part(folder, V(1, 1, 1), accent, Enum.PartType.Cylinder, Enum.Material.ForceField)
	funnel.Transparency = 1
	-- the core on the cue tip
	local core = part(folder, V(0.2, 0.2, 0.2), WHITE, Enum.PartType.Ball)
	core.Transparency, core.CFrame = 1, CFrame.new(tip)
	local coreLight = Instance.new("PointLight")
	coreLight.Color, coreLight.Range, coreLight.Brightness, coreLight.Shadows, coreLight.Parent = hot, 12, 0, false, core
	local coreHalo = part(folder, V(1, 1, 1), accent, Enum.PartType.Ball, Enum.Material.ForceField)
	coreHalo.Transparency = 1

	function S.Update(u, lift) -- u = ShotPose.Progress, lift = the visual jump height
		lift = lift or 0
		local t = os.clock()
		local light = smooth(seg(u, 0, 0.25))
		local air = smooth(seg(u, 0.12, 0.2)) * (1 - smooth(seg(u, 0.38, 0.44)))
		local burn = smooth(seg(u, 0.4, 0.86))
		if hl then
			hl.FillTransparency = 1 - (0.35 + 0.25 * burn + 0.3 * smooth(seg(u, 0.2, 0.28)) * (1 - smooth(seg(u, 0.32, 0.4)))) * light
			hl.OutlineTransparency = 1 - light
		end
		ring.Size = ringBase * (0.05 + 0.95 * light + 0.3 * burn) * (1 + 0.05 * math.sin(t * 14))
		ring.CFrame = CFrame.new(feet + V(0, 0.06, 0)) * CFrame.Angles(0, t * (1.5 + 5 * burn), 0) * (ringIsMesh and CFrame.identity or CFrame.Angles(0, 0, math.pi / 2))
		local cf = o.root and o.root.CFrame or CFrame.new(feet + V(0, 3 + lift, 0)) -- the root itself jumps now
		local whirl = smooth(seg(u, 0.13, 0.18)) * (1 - smooth(seg(u, 0.38, 0.44)))
		for i, rr in rings do
			local tilt = i == 1 and 0.35 or -0.35
			rr.CFrame = CFrame.new(cf.Position + V(0, (i == 1 and -0.6 or 0.9), 0)) * CFrame.Angles(tilt, (i == 1 and 1 or -1) * t * 14, 0)
			rr.Transparency = 1 - whirl
		end
		funnel.Size = V(9, 5 + 3 * whirl, 5 + 3 * whirl)
		funnel.CFrame = CFrame.new(cf.Position) * CFrame.Angles(0, t * 9, math.pi / 2)
		funnel.Transparency = 1 - 0.55 * whirl
		body.CFrame = cf
		trail.Enabled = air > 0.05
		flames.Rate = (14 + 30 * air + 60 * burn) * (1 + k) * pk
		sparks.Rate = (10 + 25 * light + 30 * burn) * pk
		key.Brightness = 1.5 + 2 * light + 3 * burn
		shell.Size = V(1, 1, 1) * (5.6 + 1.2 * burn + 0.25 * math.sin(t * 8))
		shell.CFrame = cf * CFrame.Angles(0, t * 2, 0)
		shell.Transparency = 1 - (0.25 * light + 0.35 * burn)
		local grow = smooth(seg(u, 0.72, 0.97))
		core.Size = V(1, 1, 1) * (0.2 + (1.1 + 0.6 * k) * grow) * (1 + 0.12 * math.sin(t * 40) * grow)
		core.CFrame = CFrame.new(tip)
		core.Color = accent:Lerp(WHITE, 0.4 + 0.6 * grow)
		core.Transparency = grow > 0 and 0.05 or 1
		coreLight.Brightness = 6 * grow
		coreHalo.Size = core.Size * (2.2 + 0.3 * math.sin(t * 25))
		coreHalo.CFrame = CFrame.new(tip) * CFrame.Angles(t * 3, t * 2, 0)
		coreHalo.Transparency = 1 - 0.8 * grow
		S.shake = (air > 0.5 and 0.03 or 0) + 0.07 * burn * (u > 0.9 and 0.4 or 1)
	end

	function S.Release() -- the cue hits: the core explodes
		if S.released then return end
		S.released = true
		flames.Rate, sparks.Rate = 0, 0
		trail.Enabled = false
		sparks.Speed = NumberRange.new(20, 40)
		sparks.Parent = core
		sparks.Shape = Enum.ParticleEmitterShape.Sphere
		sparks:Emit(math.floor(80 * pk))
		local blast = part(folder, V(1, 1, 1), hot, Enum.PartType.Ball)
		blast.CFrame = CFrame.new(tip)
		TweenService:Create(blast, TweenInfo.new(0.35, Enum.EasingStyle.Quart), { Size = V(14, 14, 14), Transparency = 1 }):Play()
		local wave = part(folder, V(1, 1, 1), accent, Enum.PartType.Ball, Enum.Material.ForceField)
		wave.CFrame = CFrame.new(tip)
		TweenService:Create(wave, TweenInfo.new(0.6, Enum.EasingStyle.Quad), { Size = V(30, 30, 30), Transparency = 1 }):Play()
		core.Transparency, coreHalo.Transparency, coreLight.Brightness = 1, 1, 0
		coreLight.Parent = blast
		coreLight.Brightness, coreLight.Range = 10, 24
		TweenService:Create(coreLight, TweenInfo.new(0.5), { Brightness = 0 }):Play()
		TweenService:Create(ring, TweenInfo.new(0.5, Enum.EasingStyle.Quad), { Size = ringBase * 2.2, Transparency = 1 }):Play()
		TweenService:Create(shell, TweenInfo.new(0.4, Enum.EasingStyle.Quad), { Size = V(12, 12, 12), Transparency = 1 }):Play()
		for _, rr in rings do rr.Transparency = 1 end
		funnel.Transparency = 1
		TweenService:Create(key, TweenInfo.new(0.6), { Brightness = 0 }):Play()
		if hl then TweenService:Create(hl, TweenInfo.new(0.7), { FillTransparency = 1, OutlineTransparency = 1 }):Play() end
		local t0 = os.clock()
		local conn
		conn = RunService.Heartbeat:Connect(function()
			if os.clock() - t0 > 1.2 or not folder.Parent then conn:Disconnect(); S.Stop() end
		end)
	end

	function S.Stop()
		if folder.Parent then folder:Destroy() end
	end

	return S
end

return A
