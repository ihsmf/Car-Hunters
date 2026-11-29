-- CUE HUNTERS signature shot v2: the aura builds up from pressing SHOOT until the cue tip touches the ball (client).
-- u = 0..1 over the windup (the stroke itself runs at u ~0.86..1):
--   0.00-0.22  IGNITE    a rune ring opens under the player, sparks start rising off the body
--   0.15-0.50  GATHER    a flame aura grows around the character, the 15 rack balls appear as spirits and orbit the
--                        player faster and faster, stones tear loose from the floor and hover
--   0.45-0.72  STORM     neon cracks run across the floor, a force-field pillar rises from the ring, lightning arcs
--                        snap from the ground to the cue
--   0.70-0.88  IMPLOSION spirits, stones and pillar are sucked into the cue tip, a blinding core grows there
--   release    the core explodes: shell + pillar burst, the spirits break like a break shot, stones blast away
-- Intensity grows with the cue tier; phones and other players' shots use fewer pieces. Everything is local and removed
-- by Stop(). There is no hint of how far the ball will go.
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local MeshBuilder = require(RS.Shared.MeshBuilder)
local V = Vector3.new
local WHITE = Color3.new(1, 1, 1)
local RACK = { -- the 15 billiard ball colours, solids then stripes
	Color3.fromRGB(255, 205, 40), Color3.fromRGB(40, 90, 230), Color3.fromRGB(235, 50, 50), Color3.fromRGB(140, 50, 200),
	Color3.fromRGB(255, 130, 20), Color3.fromRGB(30, 160, 70), Color3.fromRGB(140, 30, 40), Color3.fromRGB(24, 24, 28),
	Color3.fromRGB(255, 225, 120), Color3.fromRGB(120, 160, 255), Color3.fromRGB(255, 120, 120), Color3.fromRGB(200, 140, 255),
	Color3.fromRGB(255, 180, 110), Color3.fromRGB(110, 220, 140), Color3.fromRGB(210, 110, 120),
}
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

local function beam(p, a, b, w, alpha) -- a thin neon segment from a to b
	local d = b - a
	if d.Magnitude < 0.01 then p.Transparency = 1; return end
	p.CFrame = CFrame.lookAt((a + b) * 0.5, b)
	p.Size = V(w, w, d.Magnitude + w)
	p.Transparency = math.clamp(alpha, 0, 1)
end

-- o = { start = cue-ball position, dir = shot direction (unit), root = HumanoidRootPart or nil, accent = Color3,
--       tier = 0..1, mine = bool }
function A.Start(o)
	local folder = Instance.new("Folder")
	folder.Name = "ShotAura"
	folder.Parent = workspace
	local k = math.clamp(o.tier or 0, 0, 1)
	local accent = o.accent or WHITE
	local hot = accent:Lerp(WHITE, 0.55)
	local lite = not o.mine or (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled)
	local feet = o.root and (o.root.Position - V(0, 2.9, 0)) or (o.start - o.dir * 6 - V(0, 2.5, 0))
	local floorY = feet.Y + 0.05
	local tip = o.start - o.dir * 0.55 + V(0, 0.1, 0)
	local rng = Random.new()
	local S = { folder = folder, released = false, shake = 0 }

	-- rune ring under the player (Blender "AuraRing"; a neon disc if the mesh is missing)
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

	-- aura carrier: an invisible box that follows the body; flames + sparks hug the character
	local body = part(folder, V(3, 5.2, 3), accent)
	body.Transparency = 1
	local flames = emitter(body, {
		Color = ColorSequence.new(hot, accent), Lifetime = NumberRange.new(0.35, 0.7), Speed = NumberRange.new(4, 7 + 6 * k),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.1 + 0.8 * k), NumberSequenceKeypoint.new(1, 0) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) }),
		EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(8, 8), Acceleration = V(0, 6, 0),
		Shape = Enum.ParticleEmitterShape.Cylinder, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward, ZOffset = 0.5,
	})
	local sparks = emitter(body, {
		Color = ColorSequence.new(WHITE, accent), Lifetime = NumberRange.new(0.6, 1.2), Speed = NumberRange.new(5, 12),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.22), NumberSequenceKeypoint.new(1, 0) }),
		EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(35, 35), Acceleration = V(0, 4, 0),
		Drag = 1.5, Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
	})
	local shell = part(folder, V(1, 1, 1), accent, Enum.PartType.Ball, Enum.Material.ForceField)
	shell.Transparency = 1
	local glow = Instance.new("PointLight")
	glow.Color, glow.Range, glow.Brightness, glow.Shadows, glow.Parent = accent, 16, 0, false, body

	-- floor motes swirling up out of the ring
	local base = part(folder, V(8, 0.2, 8), accent)
	base.Transparency, base.CFrame = 1, CFrame.new(feet + V(0, 0.2, 0))
	local motes = emitter(base, {
		Color = ColorSequence.new(hot, accent), Lifetime = NumberRange.new(1, 1.6), Speed = NumberRange.new(2, 4),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.35), NumberSequenceKeypoint.new(1, 0) }),
		EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(10, 10), RotSpeed = NumberRange.new(-200, 200),
		Shape = Enum.ParticleEmitterShape.Disc, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, Acceleration = V(0, 3, 0),
	})

	-- force-field pillar rising out of the ring
	local pillar = part(folder, V(0.1, 1, 1), accent, Enum.PartType.Cylinder, Enum.Material.ForceField)
	pillar.Transparency = 1

	-- floor cracks: jagged neon lines running out from the feet
	local cracks = {}
	local nCracks = lite and 6 or 10
	for i = 1, nCracks do
		local a = (i + rng:NextNumber(-0.3, 0.3)) * math.pi * 2 / nCracks
		local pts, p = { feet }, feet
		for j = 1, 3 do
			a += rng:NextNumber(-0.5, 0.5)
			p += V(math.cos(a), 0, math.sin(a)) * rng:NextNumber(1.6, 3.2) * (1 + 0.3 * k)
			pts[j + 1] = p
		end
		local segs = {}
		for j = 1, 3 do segs[j] = part(folder, V(0.1, 0.1, 1), j == 1 and hot or accent) end
		cracks[i] = { pts = pts, segs = segs, delay = rng:NextNumber(0, 0.25) }
	end

	-- lightning: zig-zag bolts from the floor around the player to the cue tip, re-rolled every few frames
	local bolts = {}
	for i = 1, (lite and 2 or 4) do
		local segs = {}
		for j = 1, 6 do segs[j] = part(folder, V(0.1, 0.1, 1), j % 2 == 0 and WHITE or hot) end
		bolts[i] = segs
	end
	local boltClock = 0

	-- stones torn from the floor
	local stones = {}
	for i = 1, (lite and 6 or 12) do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(2.2, 5)
		local s = rng:NextNumber(0.25, 0.65)
		local p = part(folder, V(s, s * 0.8, s * 1.1), Color3.fromRGB(58, 52, 66), nil, Enum.Material.Slate)
		local chip = part(folder, V(s * 0.3, s * 0.3, s * 0.3), accent)
		local home = V(feet.X + math.cos(a) * r, floorY + s * 0.3, feet.Z + math.sin(a) * r)
		p.CFrame, chip.CFrame = CFrame.new(home), CFrame.new(home)
		p.Transparency, chip.Transparency = 1, 1
		stones[i] = { p = p, chip = chip, home = home, h = rng:NextNumber(1.2, 3.8), a = a, r = r, spin = rng:NextUnitVector() * rng:NextNumber(2, 5),
			delay = rng:NextNumber(0, 0.15), v = Vector3.zero, size = s }
	end

	-- the 15 rack spirits
	local spirits = {}
	for i = 1, 15 do
		local b = part(folder, V(0.9, 0.9, 0.9), RACK[i], Enum.PartType.Ball)
		b.Transparency = 1
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Position, a1.Position, a0.Parent, a1.Parent = V(0, 0.3, 0), V(0, -0.3, 0), b, b
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1, trail.Lifetime, trail.LightEmission = a0, a1, 0.3, 1
		trail.Color, trail.Transparency = ColorSequence.new(RACK[i], WHITE), NumberSequence.new(0.25, 1)
		trail.Parent = b
		spirits[i] = { p = b, a = i * math.pi * 2 / 15, tilt = (i % 3 - 1) * 0.45, h = (i % 5) * 0.55, v = Vector3.zero }
	end

	-- the core at the cue tip
	local core = part(folder, V(0.2, 0.2, 0.2), WHITE, Enum.PartType.Ball)
	core.Transparency, core.CFrame = 1, CFrame.new(tip)
	local coreLight = Instance.new("PointLight")
	coreLight.Color, coreLight.Range, coreLight.Brightness, coreLight.Shadows, coreLight.Parent = hot, 12, 0, false, core
	local coreHalo = part(folder, V(1, 1, 1), accent, Enum.PartType.Ball, Enum.Material.ForceField)
	coreHalo.Transparency = 1

	-- domain: a vast translucent force-field dome swallows the table while the storm rages
	local domain = part(folder, V(1, 1, 1), accent, Enum.PartType.Ball, Enum.Material.ForceField)
	domain.Transparency = 1
	-- spirals: helix streams of light winding up from the ring into the cue tip
	local spirals = {}
	for i = 1, (lite and 2 or 3) do
		local segs = {}
		for j = 1, 12 do segs[j] = part(folder, V(0.1, 0.1, 1), j % 3 == 0 and WHITE or hot) end
		spirals[i] = segs
	end
	-- heartbeat ripples running out over the floor
	local ripples = {}
	for i = 1, 3 do
		local r = part(folder, V(0.12, 1, 1), accent, Enum.PartType.Cylinder)
		r.Transparency = 1
		ripples[i] = r
	end

	local last = os.clock()
	local suck = {} -- where each piece was when the implosion began
	function S.Update(u) -- u = 0..1 over the windup
		local t = os.clock()
		local dt = math.clamp(t - last, 0, 0.1)
		last = t
		local ignite = smooth(seg(u, 0, 0.22))
		local gather = smooth(seg(u, 0.15, 0.5))
		local storm = smooth(seg(u, 0.45, 0.72))
		local implode = smooth(seg(u, 0.7, 0.88))
		local live = 1 - implode
		local centre = o.root and o.root.Position or feet + V(0, 3, 0)

		-- ring + body aura
		ring.Size = ringBase * (0.05 + 0.95 * ignite + 0.35 * storm) * (1 - 0.6 * implode) * (1 + 0.05 * math.sin(t * 18))
		ring.CFrame = CFrame.new(feet + V(0, 0.06, 0)) * CFrame.Angles(0, t * (1.5 + 5 * gather + 6 * storm), 0)
			* (ringIsMesh and CFrame.identity or CFrame.Angles(0, 0, math.pi / 2))
		body.CFrame = o.root and o.root.CFrame or CFrame.new(centre)
		sparks.Rate = (12 + 30 * k) * ignite * live * (lite and 0.5 or 1)
		flames.Rate = (16 + 50 * gather + 40 * storm) * (1 + k) * live * (lite and 0.45 or 1)
		motes.Rate = (10 + 30 * storm) * gather * live * (lite and 0.5 or 1)
		glow.Brightness = (1 + 4 * gather + 3 * storm) * live
		glow.Range = 12 + 14 * storm
		shell.Size = V(1, 1, 1) * (3 + 4.2 * gather + 1.2 * storm) * (1 - 0.8 * implode)
		shell.CFrame = CFrame.new(centre) * CFrame.Angles(0, t * 2, 0)
		shell.Transparency = 1 - (0.75 * gather) * live

		-- pillar
		local ph = 30 * storm
		pillar.Size = V(ph, (4 + 3 * k) * storm * live + 0.05, (4 + 3 * k) * storm * live + 0.05)
		pillar.CFrame = CFrame.new(feet + V(0, ph / 2, 0)) * CFrame.Angles(0, t * 3, math.pi / 2)
		pillar.Transparency = 1 - 0.9 * storm * live

		-- cracks grow outward during the storm, flicker, fade in the implosion
		for _, c in cracks do
			local grow = seg(storm, c.delay, c.delay + 0.75) * 3
			for j, p in c.segs do
				local f = math.clamp(grow - (j - 1), 0, 1)
				local a, b = c.pts[j], c.pts[j + 1]
				beam(p, V(a.X, floorY, a.Z), V(a.X, floorY, a.Z):Lerp(V(b.X, floorY, b.Z), f), 0.16 - j * 0.03,
					f > 0 and (0.05 + 0.25 * math.noise(t * 6, j, c.delay * 10) + 0.7 * implode) or 1)
			end
		end

		-- lightning
		boltClock -= dt
		local boltsOn = storm > 0.05 and implode < 0.95
		if boltClock <= 0 or not boltsOn then
			boltClock = 0.08
			for i, segs in bolts do
				local on = boltsOn and rng:NextNumber() < 0.35 + 0.65 * storm
				local a = rng:NextNumber(0, math.pi * 2)
				local from = V(feet.X + math.cos(a) * rng:NextNumber(2, 5), floorY, feet.Z + math.sin(a) * rng:NextNumber(2, 5))
				local to = i % 2 == 0 and tip or centre + V(0, 1.2, 0)
				local prev = from
				for j, p in segs do
					local f = j / #segs
					local nxt = from:Lerp(to, f) + (j < #segs and rng:NextUnitVector() * 0.9 or Vector3.zero)
					if on then beam(p, prev, nxt, j % 2 == 0 and 0.07 or 0.12, 0.05) else p.Transparency = 1 end
					prev = nxt
				end
			end
		end

		-- stones: tear loose, hover and spin, then get sucked into the tip
		for _, s in stones do
			local lift = smooth(seg(gather, s.delay, s.delay + 0.6))
			local a = s.a + t * (0.4 + 1.2 * storm) * (s.r > 3.5 and 1 or -1)
			local hover = V(feet.X + math.cos(a) * s.r * (1 + 0.2 * storm), floorY + s.h * lift + math.sin(t * 3 + s.a) * 0.25 * lift, feet.Z + math.sin(a) * s.r * (1 + 0.2 * storm))
			if implode > 0 and not suck[s] then suck[s] = hover end
			local pos = implode > 0 and suck[s]:Lerp(tip, implode ^ 1.6) or hover
			local rot = CFrame.fromAxisAngle(s.spin.Unit, t * s.spin.Magnitude)
			s.p.CFrame = CFrame.new(pos) * rot
			s.chip.CFrame = CFrame.new(pos) * rot * CFrame.new(0, s.size * 0.35, 0)
			s.p.Transparency = lift > 0 and implode < 0.97 and 0 or 1
			s.chip.Transparency = lift > 0 and implode < 0.97 and 0.1 or 1
		end

		-- rack spirits: three tilted orbits, faster and tighter, then into the tip
		for i, s in spirits do
			local appear = smooth(seg(u, 0.15 + i * 0.012, 0.3 + i * 0.012))
			local a = s.a + t * (2 + 6 * gather + 6 * storm)
			local r = 3.6 + k - 0.8 * storm
			local orbit = centre + CFrame.Angles(s.tilt, 0, s.tilt * 0.6):VectorToWorldSpace(V(math.cos(a) * r, 0, math.sin(a) * r)) + V(0, s.h - 1, 0)
			if implode > 0 and not suck[s] then suck[s] = orbit end
			s.p.Position = implode > 0 and suck[s]:Lerp(tip, implode ^ 1.4) or orbit
			s.p.Transparency = implode > 0.97 and 1 or 1 - 0.9 * appear
		end

		-- domain dome, light spirals, heartbeat ripples
		local dom = storm * (1 - implode)
		domain.Size = V(1, 1, 1) * (6 + (lite and 40 or 56) * dom)
		domain.CFrame = CFrame.new(feet) * CFrame.Angles(0, t * 0.6, 0)
		domain.Transparency = 1 - 0.5 * dom
		local sp = smooth(seg(u, 0.22, 0.48)) * (1 - implode)
		for i, segs in spirals do
			local prev
			for j, p in segs do
				local f = (j - 1) / (#segs - 1)
				local a = t * 5 + i * 2.09 + f * 7
				local r = 4.4 * (1 - f) + 0.3
				local pos = feet:Lerp(tip, f) + V(math.cos(a) * r, 0, math.sin(a) * r)
				if prev and sp > 0 then beam(p, prev, pos, 0.16 + 0.1 * storm, 1 - 0.9 * sp) else p.Transparency = 1 end
				prev = pos
			end
		end
		for i, r in ripples do
			local ph = (t / 0.7 + i / 3) % 1
			r.Size = V(0.12, 2 + 30 * ph, 2 + 30 * ph)
			r.CFrame = CFrame.new(V(feet.X, floorY + 0.03, feet.Z)) * CFrame.Angles(0, 0, math.pi / 2)
			r.Transparency = 1 - 0.55 * (1 - ph) * gather * live
		end

		-- the core: a sun growing on the cue tip
		local grow = smooth(seg(u, 0.62, 0.95))
		core.Size = V(1, 1, 1) * (0.2 + (1.2 + 0.8 * k) * grow) * (1 + 0.12 * math.sin(t * 40) * grow)
		core.CFrame = CFrame.new(tip)
		core.Color = accent:Lerp(WHITE, 0.4 + 0.6 * grow)
		core.Transparency = grow > 0 and 0.05 or 1
		coreLight.Brightness = 6 * grow
		coreHalo.Size = core.Size * (2.2 + 0.3 * math.sin(t * 25))
		coreHalo.CFrame = CFrame.new(tip) * CFrame.Angles(t * 3, t * 2, 0)
		coreHalo.Transparency = 1 - 0.8 * grow

		-- camera rumble for Throw: builds through the storm, peaks in the implosion, a held breath before the hit
		S.shake = (0.02 + 0.08 * storm + 0.12 * implode) * (u > 0.9 and 0.4 or 1)
		S.storm, S.implode = storm, implode
	end

	function S.Release() -- the cue hits: everything stored in the core explodes outward
		if S.released then return end
		S.released = true
		flames.Rate, sparks.Rate, motes.Rate = 0, 0, 0
		sparks.Speed = NumberRange.new(20, 40)
		sparks.Parent = core
		sparks.Shape = Enum.ParticleEmitterShape.Sphere
		sparks:Emit(lite and 30 or 80)
		for _, segs in bolts do for _, p in segs do p.Transparency = 1 end end
		for _, segs in spirals do for _, p in segs do p.Transparency = 1 end end
		for _, r in ripples do r.Transparency = 1 end
		domain.Transparency = 0.4
		TweenService:Create(domain, TweenInfo.new(0.35, Enum.EasingStyle.Quart), { Size = V(110, 110, 110), Transparency = 1 }):Play()
		local blast = part(folder, V(1, 1, 1), hot, Enum.PartType.Ball)
		blast.CFrame = CFrame.new(tip)
		TweenService:Create(blast, TweenInfo.new(0.35, Enum.EasingStyle.Quart), { Size = V(16, 16, 16), Transparency = 1 }):Play()
		local wave = part(folder, V(1, 1, 1), accent, Enum.PartType.Ball, Enum.Material.ForceField)
		wave.CFrame = CFrame.new(tip)
		TweenService:Create(wave, TweenInfo.new(0.6, Enum.EasingStyle.Quad), { Size = V(30, 30, 30), Transparency = 1 }):Play()
		core.Transparency, coreHalo.Transparency, coreLight.Brightness = 1, 1, 0
		coreLight.Parent = blast
		coreLight.Brightness, coreLight.Range = 10, 24
		TweenService:Create(coreLight, TweenInfo.new(0.5), { Brightness = 0 }):Play()
		TweenService:Create(ring, TweenInfo.new(0.5, Enum.EasingStyle.Quad), { Size = ringBase * 2.2, Transparency = 1 }):Play()
		TweenService:Create(shell, TweenInfo.new(0.4, Enum.EasingStyle.Quad), { Size = V(14, 14, 14), Transparency = 1 }):Play()
		TweenService:Create(glow, TweenInfo.new(0.5), { Brightness = 0 }):Play()
		for _, c in cracks do -- the cracks flash white, then die out
			for _, p in c.segs do
				if p.Transparency < 1 then
					p.Color, p.Transparency = WHITE, 0
					TweenService:Create(p, TweenInfo.new(0.7), { Transparency = 1, Color = accent }):Play()
				end
			end
		end
		for _, s in spirits do -- the break shot: out of the tip in a fan along the shot
			local spread = rng:NextUnitVector() * V(1, 0.4, 1)
			s.v = (o.dir * rng:NextNumber(10, 22) + spread * rng:NextNumber(8, 16)) + V(0, rng:NextNumber(3, 8), 0)
			s.p.Position = tip
			s.p.Transparency = 0.15
		end
		for _, s in stones do
			s.v = rng:NextUnitVector() * rng:NextNumber(14, 26) + V(0, 8, 0)
			s.p.CFrame, s.chip.CFrame = CFrame.new(tip), CFrame.new(tip)
			s.p.Transparency, s.chip.Transparency = 0, 0.1
		end
		local t0 = os.clock()
		local conn
		conn = RunService.Heartbeat:Connect(function(dt)
			local age = os.clock() - t0
			if age > 1.6 or not folder.Parent then conn:Disconnect(); S.Stop(); return end
			for _, s in spirits do
				s.v += V(0, -30, 0) * dt
				s.p.Position += s.v * dt
				s.p.Transparency = math.min(1, s.p.Transparency + dt * 0.7)
			end
			for _, s in stones do
				s.v += V(0, -40, 0) * dt
				local pos = s.p.Position + s.v * dt
				if pos.Y < floorY + s.size * 0.4 then pos = V(pos.X, floorY + s.size * 0.4, pos.Z); s.v = V(s.v.X * 0.5, -s.v.Y * 0.35, s.v.Z * 0.5) end
				local rot = CFrame.fromAxisAngle(s.spin.Unit, os.clock() * s.spin.Magnitude * 3)
				s.p.CFrame = CFrame.new(pos) * rot
				s.chip.CFrame = s.p.CFrame * CFrame.new(0, s.size * 0.35, 0)
				local fade = math.clamp((age - 1) / 0.6, 0, 1)
				s.p.Transparency, s.chip.Transparency = fade, math.max(0.1, fade)
			end
			pillar.Transparency = math.min(1, pillar.Transparency + dt * 2)
		end)
	end

	function S.Stop()
		if folder.Parent then folder:Destroy() end
	end

	return S
end

return A
