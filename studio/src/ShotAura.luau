-- CUE HUNTERS "Void Strike" aura (client, every client). It dresses the shooter, not the scene, so it reads on the
-- black void and never hides the stroke:
--   u (ShotPose.Progress)  0.00-0.16  the player lights up: highlight in the cue colour, rune ring, element particles
--                          0.12-0.60  the jump: flips + corkscrew twists inside a Blender double helix and tornado
--                          0.55-0.95  the wind-up and the aerial strike: the aura burns, a crystal core grows on the tip
--   Release()              the core explodes: a Blender starburst, light waves, the cue's signature finale
-- The tubes, blades, helices, tornado, crystal core, shock rings and speed-line tunnel are Blender meshes
-- (blender/shot_props.py, "Shot*") recoloured with the cue colour; A.Fx / A.Animate drive them.
-- Every cue has its own style (A.Style): jump height, flips and twists in the air, an element (wood chips, leaves, embers,
-- sparks, shards, coins, bubbles, rainbow rays, lava, ice, fire, lightning, snow, stars, sun rays, shadow, nebula,
-- wings, vortex, planets, crown) and signatures that pile up with the tier. Legend runs all of them at once.
-- Phones and other players' shots use half the particles. Everything is local and removed by Stop().
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local MeshBuilder = require(RS.Shared.MeshBuilder)
local ShotPose = require(RS.Shared.ShotPose)
local V = Vector3.new
local WHITE = Color3.new(1, 1, 1)
local rgb = Color3.fromRGB
local A = {}

local TEX = {
	spark = "rbxasset://textures/particles/sparkles_main.dds",
	fire = "rbxasset://textures/particles/fire_main.dds",
	smoke = "rbxasset://textures/particles/smoke_main.dds",
}

local function smooth(x) x = math.clamp(x, 0, 1); return x * x * (3 - 2 * x) end
local function seg(u, a, b) return math.clamp((u - a) / (b - a), 0, 1) end
local function bump(u, a, b, c, d) return smooth(seg(u, a, b)) * (1 - smooth(seg(u, c, d))) end
local function tween(o, t, props, style)
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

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

local function rainbow(t, off) return Color3.fromHSV((t * 0.35 + (off or 0)) % 1, 0.75, 1) end

-- The player's body during the own shot (Throw sets it): a prop between the camera and the player fades out so it
-- never hides the animation
A.Focus = nil
local function occluded(p)
	local f = A.Focus
	if not f then return 0 end
	local e = workspace.CurrentCamera.CFrame.Position
	local seg = f - e
	local len = seg.Magnitude
	if len < 1 then return 0 end
	local dir = seg / len
	local t = (p.Position - e):Dot(dir)
	if t <= 0 or t >= len - 1.5 then return 0 end
	local r = math.min(p.Size.Magnitude * .3, 6) + 1.5
	return math.clamp(1 - (e + dir * t - p.Position).Magnitude / r, 0, 1)
end

-- A Blender FX mesh (blender/shot_props.py) in the cue colour. fx.set(cf, scale) places the model ORIGIN at cf
-- (MeshBuilder puts the largest piece there with its own offset, so the offset is kept and scaled here).
function A.Fx(name, color, scale, parent)
	local s0 = scale or 1
	local p = MeshBuilder.Create(name, CFrame.identity, { Glow = color or WHITE }, s0)
	if not p then return nil end
	p.CastShadow = false
	for _, d in p:GetDescendants() do if d:IsA("BasePart") then d.CastShadow = false end end
	p.Transparency = 1
	p.Parent = parent or workspace
	local fx = { p = p, off = p.CFrame.Position / s0, base = p.Size / s0, s = s0 }
	function fx.set(cf, sc)
		sc = math.max(sc or fx.s, 0.01)
		if math.abs(sc - fx.s) > 1e-3 then fx.s = sc; p.Size = fx.base * sc end
		p.CFrame = cf * CFrame.new(fx.off * fx.s)
	end
	function fx.alpha(a)
		a = math.clamp(math.max(a, .88 * occluded(p)), 0, 1)
		p.Transparency = a
		if fx.light then fx.light.Brightness = fx.lb * (1 - a) end
		if fx.hl then fx.hl.OutlineTransparency = 0.15 + 0.85 * a; fx.hl.FillTransparency = 0.82 + 0.18 * a end
	end
	-- it lights its surroundings: a point light in its glow colour that fades with it
	function fx.glow(range, brightness)
		if fx.light then return fx end
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Shadows, l.Brightness = color or WHITE, range or 12, false, 0
		l.Parent = p
		fx.light, fx.lb = l, brightness or 2.5
		return fx
	end
	-- a crisp light outline (Highlight) around the whole prop
	function fx.outline(c)
		if fx.hl then return fx end
		local h = Instance.new("Highlight")
		h.Adornee, h.DepthMode = p, Enum.HighlightDepthMode.Occluded
		h.OutlineColor, h.FillColor = c or WHITE, (color or WHITE):Lerp(WHITE, 0.3)
		h.OutlineTransparency, h.FillTransparency = 1, 1
		h.Parent = p
		fx.hl = h
		return fx
	end
	function fx.color(c) -- recolours the Glow slot (uploaded meshes keep one MeshPart per palette slot)
		if fx.light then fx.light.Color = c end
		if p:GetAttribute("Slot") == "Glow" then p.Color = c end
		for _, d in p:GetChildren() do
			if d:IsA("BasePart") and d:GetAttribute("Slot") == "Glow" then d.Color = c end
		end
	end
	return fx
end

-- runs step(a 0..1, fx) every frame for dur seconds, then destroys the mesh
function A.Animate(fx, dur, step)
	if not fx then return end
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local a = math.clamp((os.clock() - t0) / dur, 0, 1)
		if fx.p.Parent then pcall(step, a, fx) end
		if a >= 1 or not fx.p.Parent then conn:Disconnect(); fx.p:Destroy() end
	end)
end

-- one-shot helpers used by the shot: a mesh appears at cf, scales s0 -> s1 and fades out
function A.Pop(name, color, cf, s0, s1, dur, spin)
	local fx = A.Fx(name, color, s0)
	if not fx then return nil end
	fx.glow(6 + 10 * s1, 3)
	fx.set(cf, s0)
	A.Animate(fx, dur, function(a)
		local e = 1 - (1 - a) ^ 3
		fx.set(cf * CFrame.Angles(0, (spin or 0) * a, 0), s0 + (s1 - s0) * e)
		fx.alpha(a ^ 1.6)
	end)
	return fx
end
local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, rgb(255, 80, 80)), ColorSequenceKeypoint.new(0.2, rgb(255, 200, 60)),
	ColorSequenceKeypoint.new(0.4, rgb(90, 255, 120)), ColorSequenceKeypoint.new(0.6, rgb(70, 200, 255)),
	ColorSequenceKeypoint.new(0.8, rgb(170, 100, 255)), ColorSequenceKeypoint.new(1, rgb(255, 90, 220)),
})

-- Elements: the particle stream around the body (tex, colours a -> b, size, speed, lifetime, acceleration) and the
-- signature effects (sig). Colours left nil come from the cue's aura colour.
local EL = {
	wood = { tex = "smoke", a = rgb(200, 160, 110), b = rgb(120, 85, 50), size = 1.1, speed = 3, life = 0.9, acc = V(0, 2, 0), alpha = 0.55,
		sig = { { "debris", shape = "chip", color = rgb(170, 115, 60), n = 10 } } },
	ash = { tex = "smoke", a = rgb(220, 210, 195), b = rgb(110, 100, 95), size = 1.3, speed = 3, life = 1.1, acc = V(0, 3, 0), alpha = 0.5,
		sig = { { "debris", shape = "chip", color = rgb(200, 170, 120), n = 14 } } },
	leaf = { tex = "spark", a = rgb(170, 230, 90), b = rgb(240, 170, 60), size = 0.7, speed = 6, life = 1.4, acc = V(0, -2, 0), rot = true,
		sig = { { "orbit", shape = "leaf", n = 10, r = 3.4, size = 0.6, color = rgb(230, 150, 50), color2 = rgb(150, 210, 70), rise = true } } },
	copper = { tex = "spark", a = rgb(255, 170, 120), b = rgb(200, 90, 50), size = 0.75, speed = 6, life = 1.4, acc = V(0, -2, 0), rot = true,
		sig = { { "orbit", shape = "leaf", n = 12, r = 3.6, size = 0.65, color = rgb(230, 120, 80), color2 = rgb(255, 190, 120), rise = true } } },
	ember = { tex = "fire", a = rgb(255, 200, 90), b = rgb(200, 40, 20), size = 1.2, speed = 5, life = 0.7, acc = V(0, 8, 0),
		sig = { { "debris", shape = "ember", color = rgb(255, 120, 40), n = 16 } } },
	circuit = { tex = "spark", a = rgb(160, 250, 255), b = rgb(0, 160, 255), size = 0.5, speed = 12, life = 0.5, acc = V(0, 0, 0),
		sig = { { "orbit", shape = "cube", n = 8, r = 3.2, size = 0.35, glow = true }, { "bolts", every = 0.5, small = true } } },
	obsidian = { tex = "spark", a = rgb(150, 255, 220), b = rgb(60, 140, 120), size = 0.6, speed = 7, life = 0.8, acc = V(0, 4, 0),
		sig = { { "orbit", shape = "shard", n = 10, r = 3.8, size = 0.9, color = rgb(25, 20, 30), edge = true } } },
	ruby = { tex = "spark", a = rgb(255, 230, 150), b = rgb(210, 40, 60), size = 0.7, speed = 7, life = 0.9, acc = V(0, 5, 0),
		sig = { { "orbit", shape = "shard", n = 10, r = 3.8, size = 0.8, color = rgb(200, 30, 50), glow = true }, { "halo", color = rgb(255, 210, 110) } } },
	gildleaf = { tex = "spark", a = rgb(255, 240, 170), b = rgb(240, 180, 60), size = 0.8, speed = 6, life = 1.4, acc = V(0, -1.5, 0), rot = true,
		sig = { { "orbit", shape = "leaf", n = 14, r = 3.8, size = 0.7, color = rgb(255, 205, 90), glow = true, rise = true }, { "debris", shape = "coin", n = 12 } } },
	gold = { tex = "spark", a = rgb(255, 250, 200), b = rgb(255, 190, 50), size = 0.9, speed = 8, life = 1.2, acc = V(0, 3, 0),
		sig = { { "debris", shape = "coin", n = 24 }, { "orbit", shape = "coin", n = 12, r = 4, size = 0.9, glow = true }, { "rays", n = 6, color = rgb(255, 215, 110) } } },
	pearl = { tex = "spark", a = rgb(255, 255, 250), b = rgb(200, 240, 220), size = 0.8, speed = 4, life = 1.6, acc = V(0, 4, 0),
		sig = { { "bubbles", n = 14 }, { "halo", color = rgb(255, 245, 220) } } },
	ivory = { tex = "spark", a = rgb(255, 255, 245), b = rgb(120, 220, 190), size = 0.9, speed = 5, life = 1.5, acc = V(0, 5, 0),
		sig = { { "bubbles", n = 18 }, { "halo", color = rgb(130, 230, 200) }, { "rays", n = 8, color = rgb(250, 245, 225) } } },
	prism = { tex = "spark", rainbow = true, size = 0.9, speed = 9, life = 1.1, acc = V(0, 3, 0),
		sig = { { "rays", n = 12, rainbow = true }, { "orbit", shape = "shard", n = 12, r = 4.2, size = 0.8, rainbow = true, glow = true } } },
	magma = { tex = "fire", a = rgb(255, 210, 90), b = rgb(150, 20, 0), size = 1.6, speed = 7, life = 0.9, acc = V(0, 10, 0),
		sig = { { "debris", shape = "ember", color = rgb(255, 90, 20), n = 26 }, { "orbit", shape = "rock", n = 10, r = 4, size = 0.9, color = rgb(45, 20, 15), lava = true }, { "pillar", color = rgb(255, 90, 30), w = 5 } } },
	crystal = { tex = "spark", a = rgb(240, 255, 255), b = rgb(90, 190, 255), size = 0.9, speed = 8, life = 1, acc = V(0, 4, 0),
		sig = { { "orbit", shape = "shard", n = 16, r = 4.2, size = 1.1, color = rgb(170, 230, 255), glass = true }, { "rays", n = 8, color = rgb(190, 240, 255) } } },
	glacier = { tex = "spark", a = rgb(255, 255, 255), b = rgb(150, 210, 255), size = 0.7, speed = 4, life = 2, acc = V(0, -3, 0), spread = 180,
		sig = { { "orbit", shape = "shard", n = 14, r = 4.4, size = 1.3, color = rgb(200, 235, 255), glass = true }, { "spikes", color = rgb(180, 225, 255), n = 10 } } },
	inferno = { tex = "fire", a = rgb(255, 230, 120), b = rgb(255, 60, 10), size = 2.4, speed = 10, life = 0.9, acc = V(0, 16, 0),
		sig = { { "firetornado" }, { "debris", shape = "ember", color = rgb(255, 140, 40), n = 30 }, { "pillar", color = rgb(255, 120, 30), w = 6 } } },
	thunder = { tex = "spark", a = rgb(255, 255, 220), b = rgb(255, 230, 90), size = 0.9, speed = 14, life = 0.4, acc = V(0, 0, 0),
		sig = { { "bolts", every = 0.22 }, { "orbit", shape = "cube", n = 10, r = 3.6, size = 0.4, glow = true, color = rgb(255, 240, 120) } } },
	frost = { tex = "spark", a = rgb(255, 255, 255), b = rgb(140, 210, 255), size = 0.8, speed = 14, life = 1.4, acc = V(0, -2, 0), spread = 180,
		sig = { { "blizzard" }, { "spikes", color = rgb(190, 235, 255), n = 14 }, { "halo", color = rgb(200, 240, 255) } } },
	night = { tex = "spark", a = rgb(255, 255, 255), b = rgb(150, 190, 255), size = 0.7, speed = 3, life = 2, acc = V(0, 1, 0), spread = 180,
		sig = { { "orbit", shape = "star", n = 18, r = 5, size = 0.5, glow = true, color = rgb(220, 235, 255), rise = true }, { "clouds", color = rgb(30, 40, 90) }, { "halo", color = rgb(210, 230, 160) } } },
	storm = { tex = "spark", a = rgb(255, 255, 200), b = rgb(140, 120, 255), size = 1, speed = 14, life = 0.5, acc = V(0, 0, 0),
		sig = { { "bolts", every = 0.14 }, { "clouds", color = rgb(40, 35, 80) }, { "firetornado", color = rgb(150, 140, 255), color2 = rgb(255, 245, 120) } } },
	sun = { tex = "fire", a = rgb(255, 250, 200), b = rgb(255, 170, 60), size = 1.8, speed = 7, life = 0.9, acc = V(0, 9, 0),
		sig = { { "rays", n = 16, color = rgb(255, 220, 120), big = true }, { "halo", color = rgb(255, 230, 150) }, { "pillar", color = rgb(255, 210, 120), w = 6 } } },
	shadow = { tex = "smoke", a = rgb(60, 20, 90), b = rgb(10, 5, 15), size = 2.6, speed = 4, life = 1.4, acc = V(0, 3, 0), alpha = 0.25, emission = 0,
		sig = { { "tendrils", color = rgb(150, 70, 255) }, { "clouds", color = rgb(20, 8, 30) }, { "orbit", shape = "shard", n = 12, r = 4.4, size = 0.9, color = rgb(25, 10, 35), edge = true } } },
	nebula = { tex = "smoke", a = rgb(150, 160, 255), b = rgb(255, 110, 200), size = 3, speed = 3, life = 2, acc = V(0, 1, 0), alpha = 0.45,
		sig = { { "clouds", color = rgb(120, 80, 220), color2 = rgb(255, 110, 200) }, { "orbit", shape = "star", n = 20, r = 5, size = 0.5, glow = true, rainbow = true, rise = true }, { "rays", n = 10, color = rgb(160, 170, 255) } } },
	celestial = { tex = "spark", a = rgb(255, 255, 255), b = rgb(255, 220, 130), size = 1.1, speed = 6, life = 1.4, acc = V(0, 6, 0),
		sig = { { "wings", color = rgb(255, 245, 210) }, { "halo", color = rgb(255, 225, 120) }, { "pillar", color = rgb(255, 245, 200), w = 7 }, { "rays", n = 12, color = rgb(160, 230, 255) } } },
	vortex = { tex = "spark", a = rgb(230, 220, 255), b = rgb(150, 110, 255), size = 1, speed = 10, life = 1, acc = V(0, 2, 0),
		sig = { { "vortex", color = rgb(190, 170, 255) }, { "firetornado", color = rgb(170, 140, 255), color2 = rgb(255, 210, 230) }, { "orbit", shape = "shard", n = 16, r = 5, size = 0.7, glow = true, color = rgb(210, 190, 255) } } },
	cosmic = { tex = "spark", a = rgb(255, 200, 250), b = rgb(130, 80, 255), size = 1.2, speed = 8, life = 1.4, acc = V(0, 2, 0), spread = 180,
		sig = { { "planets" }, { "clouds", color = rgb(70, 30, 140), color2 = rgb(255, 100, 220) }, { "rays", n = 14, rainbow = true }, { "meteors", every = 0.35 } } },
	zenith = { tex = "spark", a = rgb(255, 230, 220), b = rgb(220, 80, 230), size = 1.3, speed = 10, life = 1.2, acc = V(0, 8, 0),
		sig = { { "crown" }, { "pillar", color = rgb(255, 170, 230), w = 8 }, { "wings", color = rgb(255, 180, 220) }, { "bolts", every = 0.3 }, { "vortex", color = rgb(230, 120, 240) } } },
	legend = { tex = "spark", rainbow = true, size = 1.6, speed = 14, life = 1.4, acc = V(0, 8, 0), spread = 180,
		sig = { { "pillar", rainbow = true, w = 10 }, { "wings", rainbow = true, big = true }, { "crown" }, { "rays", n = 20, rainbow = true, big = true },
			{ "planets" }, { "meteors", every = 0.16 }, { "bolts", every = 0.12, rainbow = true }, { "firetornado", rainbow = true },
			{ "vortex", rainbow = true }, { "clouds", color = rgb(80, 20, 120), color2 = rgb(255, 60, 160) } } },
	dragon = { tex = "fire", a = rgb(200, 255, 140), b = rgb(30, 200, 80), size = 2, speed = 9, life = 0.9, acc = V(0, 12, 0),
		sig = { { "wings", color = rgb(80, 230, 120), dragon = true }, { "firetornado", color = rgb(90, 255, 130), color2 = rgb(255, 220, 80) }, { "debris", shape = "ember", color = rgb(120, 255, 120), n = 24 } } },
}

-- per cue (index = tier, 31 = Dragon pass): element; jump / turns grow with the tier unless given
local CUE_EL = {
	"wood", "ash", "leaf", "copper", "ember", "ember", "circuit", "obsidian", "ruby", "gildleaf",
	"gold", "pearl", "ivory", "prism", "magma", "crystal", "glacier", "inferno", "thunder", "frost",
	"night", "storm", "sun", "shadow", "nebula", "celestial", "vortex", "cosmic", "zenith", "legend",
}

function A.Style(cue, dragon)
	local i = dragon and 31 or math.clamp(math.floor(cue or 1), 1, 30)
	local k = dragon and 0.62 or (i - 1) / 29
	local s = { index = i, k = k, el = dragon and "dragon" or CUE_EL[i] }
	s.jump = i == 30 and 10 or 2.4 + 6.4 * k
	-- forward somersaults + corkscrew twists in the air (whole turns, so the player always lands facing the ball)
	s.flips = i == 30 and 3 or (dragon and 2 or (i <= 9 and 1 or 2))
	s.twists = (i == 30 or (i >= 25 and not dragon)) and 2 or 1
	s.turns = s.flips
	s.move = i -- its own move (ShotPose.Moves) and props (A.MoveFx)
	s.legend = i == 30
	s.waves = i == 30 and 3 or (k >= 0.6 and 2 or 1) -- light waves at the release
	return s
end

-- ===== signature effects. Each returns { update = fn(u, t, cf, air, burn, whirl), release = fn() } =====
local SIG = {}

local function sigColor(o, s, t, i)
	if s.rainbow then return rainbow(t, (i or 0) * 0.07) end
	return s.color or o.accent
end

-- pieces flung out from the feet at the jump and again at the landing
function SIG.debris(o, s, folder)
	local fired = {}
	local function fling(at, n, up)
		for _ = 1, math.floor(n * o.pk) do
			local d = o.rnd:NextUnitVector()
			d = V(d.X, math.abs(d.Y) * up + 0.25, d.Z).Unit
			local p
			if s.shape == "coin" then
				p = part(folder, V(0.12, 0.55, 0.55), rgb(255, 200, 60), Enum.PartType.Cylinder, Enum.Material.Metal)
				p.Reflectance = 0.3
			elseif s.shape == "ember" then
				p = part(folder, V(0.3, 0.3, 0.3), s.color or o.accent, Enum.PartType.Ball)
			else
				p = part(folder, V(0.45, 0.18, 0.3), s.color or rgb(170, 115, 60), nil, Enum.Material.Wood)
			end
			p.CFrame = CFrame.new(at) * CFrame.Angles(o.rnd:NextNumber(0, 6), o.rnd:NextNumber(0, 6), 0)
			local dist = o.rnd:NextNumber(4, 9)
			local peak = at + d * dist * 0.6 + V(0, dist * 0.5, 0)
			tween(p, 0.35, { CFrame = CFrame.new(peak) * CFrame.Angles(o.rnd:NextNumber(0, 9), o.rnd:NextNumber(0, 9), 0) }).Completed:Once(function()
				if p.Parent then tween(p, 0.45, { Position = at + d * dist + V(0, -2.5, 0), Transparency = 1 }, Enum.EasingStyle.Quad) end
			end)
			task.delay(0.9, p.Destroy, p)
		end
	end
	return {
		update = function(u)
			if u >= 0.12 and not fired.jump then fired.jump = true; fling(o.feet, s.n, 1) end
			if u >= 0.44 and not fired.land then fired.land = true; fling(o.feet, s.n * 0.7, 0.6) end
		end,
		release = function() fling(o.tip, s.n * 0.6, 0.8) end,
	}
end

-- pieces circling the body (leaves, shards, coins, cubes, stars, rocks)
function SIG.orbit(o, s, folder)
	local items = {}
	for i = 1, math.max(3, math.floor(s.n * (o.lite and 0.6 or 1))) do
		local p
		local sz = s.size or 0.6
		if s.shape == "leaf" then
			p = part(folder, V(sz, 0.06, sz * 0.55), (i % 2 == 0 and s.color2) or s.color or o.accent, nil, s.glow and Enum.Material.Neon or Enum.Material.SmoothPlastic)
		elseif s.shape == "coin" then
			p = part(folder, V(0.12, sz, sz), rgb(255, 205, 70), Enum.PartType.Cylinder, s.glow and Enum.Material.Neon or Enum.Material.Metal)
		elseif s.shape == "cube" or s.shape == "star" then
			p = part(folder, V(sz, sz, sz), s.color or o.accent, nil, Enum.Material.Neon)
		elseif s.shape == "rock" then
			p = part(folder, V(sz, sz * 0.8, sz * 1.1), s.color or rgb(45, 20, 15), nil, Enum.Material.Basalt)
		else -- shard
			p = part(folder, V(sz * 0.35, sz * 1.4, sz * 0.35), s.color or o.accent, nil,
				s.glow and Enum.Material.Neon or s.glass and Enum.Material.Glass or Enum.Material.SmoothPlastic)
			if s.glass then p.Transparency = 0.25; p.Reflectance = 0.2 end
		end
		if s.edge or s.lava then
			local h = Instance.new("SelectionBox")
			h.Adornee, h.LineThickness, h.Color3, h.SurfaceTransparency = p, 0.03, s.lava and rgb(255, 110, 30) or o.accent, 1
			h.Parent = p
		end
		p.Transparency = 1
		items[i] = { p = p, a = (i / s.n) * math.pi * 2, h = o.rnd:NextNumber(-1.8, 2.4), w = o.rnd:NextNumber(0.8, 1.3),
			base = p.Material == Enum.Material.Glass and 0.25 or 0 }
	end
	return {
		update = function(u, t, cf, _, burn, whirl)
			local vis = smooth(seg(u, 0.04, 0.2))
			local r = (s.r or 3.5) * (0.6 + 0.4 * vis) * (1 + 0.25 * whirl)
			for i, it in items do
				local a = it.a + t * (1.2 + 2.5 * burn + 5 * whirl) * it.w
				local y = it.h + (s.rise and math.sin(t * 1.5 + i) * 1.2 or 0)
				it.p.CFrame = CFrame.new(cf.Position + V(math.cos(a) * r, y, math.sin(a) * r)) * CFrame.Angles(t * 2 + i, a, t * 1.3)
				it.p.Transparency = it.base + (1 - it.base) * (1 - vis)
				if s.rainbow then it.p.Color = rainbow(t, i / #items) end
			end
		end,
		release = function()
			for _, it in items do
				local out = (it.p.Position - o.tip).Unit
				tween(it.p, 0.5, { Position = it.p.Position + out * 9, Transparency = 1 }, Enum.EasingStyle.Quart)
			end
		end,
	}
end

-- long light rays fanning out behind the player (sun, prism)
function SIG.rays(o, s, folder)
	local rays = {}
	local n = s.n or 8
	for i = 1, n do
		local p = part(folder, V(0.25, 0.25, 1), sigColor(o, s, 0, i), nil, Enum.Material.Neon)
		p.Transparency = 1
		rays[i] = p
	end
	local len = s.big and 26 or 16
	return {
		update = function(u, t, cf, _, burn)
			local vis = smooth(seg(u, 0.1, 0.3)) * (0.5 + 0.5 * burn)
			for i, p in rays do
				local a = (i / n) * math.pi * 2 + t * 0.6
				local d = V(math.cos(a), math.sin(a), 0)
				local l = len * vis * (0.75 + 0.25 * math.sin(t * 3 + i * 1.7))
				local w = (s.big and 0.5 or 0.3) * (1 + burn)
				p.Size = V(w, w, math.max(0.1, l))
				local c = cf.Position + o.backDir * 1.5
				p.CFrame = CFrame.lookAt(c + d * l * 0.5, c + d * l)
				p.Transparency = 1 - 0.7 * vis
				if s.rainbow then p.Color = rainbow(t, i / n) end
			end
		end,
		release = function()
			for _, p in rays do tween(p, 0.4, { Size = p.Size * V(3, 3, 1.8), Transparency = 1 }, Enum.EasingStyle.Quart) end
		end,
	}
end

local function bolt(folder, from, to, color, width)
	local len = (to - from).Magnitude
	local fx = len > 0.5 and A.Fx("ShotBolt", color, 1, folder)
	if fx then -- Blender lightning: origin at its base, 10 studs tall along +Y
		local sc = len / 10
		local cf = CFrame.lookAt(to, from) * CFrame.Angles(-math.pi / 2, math.random() * 6.28, 0)
		fx.set(cf, sc)
		local w = math.clamp(width / 0.3, 0.4, 1.4)
		fx.p.Size = fx.base * sc * V(w, 1, w)
		fx.p.CFrame = cf * CFrame.new(fx.off * sc)
		fx.alpha(0)
		A.Animate(fx, 0.22, function(a) fx.alpha(a ^ 0.7) end)
		local flash = part(folder, V(2, 2, 2), color:Lerp(WHITE, 0.5), Enum.PartType.Ball, Enum.Material.Neon)
		flash.CFrame = CFrame.new(to)
		tween(flash, 0.25, { Size = V(6, 6, 6), Transparency = 1 })
		task.delay(0.3, flash.Destroy, flash)
		return
	end
	local pts, n = { from }, 7
	for i = 1, n - 1 do
		local p = from:Lerp(to, i / n)
		pts[#pts + 1] = p + V(math.random() - 0.5, 0, math.random() - 0.5) * 2.6
	end
	pts[#pts + 1] = to
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local piece = part(folder, V(width, width, (b - a).Magnitude + width), color, nil, Enum.Material.Neon)
		piece.CFrame = CFrame.lookAt((a + b) / 2, b)
		tween(piece, 0.18, { Transparency = 1, Size = piece.Size * V(0.3, 0.3, 1) })
		task.delay(0.2, piece.Destroy, piece)
	end
	local flash = part(folder, V(2, 2, 2), color:Lerp(WHITE, 0.5), Enum.PartType.Ball, Enum.Material.Neon)
	flash.CFrame = CFrame.new(to)
	tween(flash, 0.25, { Size = V(6, 6, 6), Transparency = 1 })
	task.delay(0.3, flash.Destroy, flash)
end

-- lightning strikes from the sky around the player
function SIG.bolts(o, s, folder)
	local last = 0
	return {
		update = function(u, t, cf)
			if u < 0.06 or u > 0.92 or t - last < (s.every or 0.3) / (o.lite and 0.6 or 1) then return end
			last = t
			local a = o.rnd:NextNumber(0, math.pi * 2)
			local r = s.small and 3 or o.rnd:NextNumber(4, 9)
			local to = V(cf.Position.X + math.cos(a) * r, o.feet.Y, cf.Position.Z + math.sin(a) * r)
			local from = s.small and cf.Position or to + V(o.rnd:NextNumber(-3, 3), 26, o.rnd:NextNumber(-3, 3))
			bolt(folder, from, to, s.rainbow and rainbow(t) or s.color or rgb(255, 250, 200), s.small and 0.12 or 0.3)
			if o.onBolt and not s.small then o.onBolt() end
		end,
		release = function()
			for i = 1, s.small and 2 or 5 do
				local a = i / 5 * math.pi * 2
				bolt(folder, o.tip + V(0, 28, 0), o.tip + V(math.cos(a) * 5, -0.9, math.sin(a) * 5), s.rainbow and rainbow(i / 5) or rgb(255, 250, 210), 0.35)
			end
		end,
	}
end

-- a halo ring floating over the head
function SIG.halo(o, s, folder)
	local h = MeshBuilder.Create("AuraRing", CFrame.new(o.feet), { Glow = s.color or o.accent }, 0.24)
	if not h then
		h = part(folder, V(0.15, 2.2, 2.2), s.color or o.accent, Enum.PartType.Cylinder)
	end
	h.Parent = folder
	h.Transparency = 1
	local isMesh = h:IsA("MeshPart")
	return {
		update = function(u, t, cf)
			local vis = smooth(seg(u, 0.05, 0.22))
			h.CFrame = CFrame.new(cf.Position + V(0, 3.4 + 0.12 * math.sin(t * 3), 0)) * CFrame.Angles(0, t * 1.5, 0) * (isMesh and CFrame.identity or CFrame.Angles(0, 0, math.pi / 2))
			h.Transparency = 1 - vis
		end,
		release = function() tween(h, 0.5, { Size = h.Size * 3, Transparency = 1 }) end,
	}
end

-- a crown of light: eight spires around a ring over the head
function SIG.crown(o, _, folder)
	local spires = {}
	for i = 1, 8 do
		local p = part(folder, V(0.22, 1.1, 0.22), rgb(255, 215, 90), nil, Enum.Material.Neon)
		p.Transparency = 1
		spires[i] = p
	end
	local ring = SIG.halo(o, { color = rgb(255, 215, 90) }, folder)
	return {
		update = function(u, t, cf, ...)
			ring.update(u, t, cf, ...)
			local vis = smooth(seg(u, 0.08, 0.25))
			for i, p in spires do
				local a = i / 8 * math.pi * 2 + t * 1.5
				local top = cf.Position + V(math.cos(a) * 1.05, 3.9 + (i % 2) * 0.25, math.sin(a) * 1.05)
				p.CFrame = CFrame.new(top)
				p.Size = V(0.22, (i % 2 == 0 and 1.3 or 0.8) * vis + 0.05, 0.22)
				p.Transparency = 1 - vis
				p.Color = rgb(255, 215, 90):Lerp(rainbow(t, i / 8), 0.35)
			end
		end,
		release = function()
			ring.release()
			for _, p in spires do tween(p, 0.45, { Position = p.Position + V(0, 6, 0), Transparency = 1 }) end
		end,
	}
end

-- a column of light from the ground into the sky
function SIG.pillar(o, s, folder)
	local col = part(folder, V(200, 1, 1), sigColor(o, s, 0), Enum.PartType.Cylinder, Enum.Material.Neon)
	local glow = part(folder, V(200, 1, 1), sigColor(o, s, 0), Enum.PartType.Cylinder, Enum.Material.ForceField)
	col.Transparency, glow.Transparency = 1, 1
	local w = s.w or 6
	return {
		update = function(u, t, cf, _, burn)
			local vis = smooth(seg(u, 0.18, 0.4)) * (0.35 + 0.65 * burn)
			local d = w * (0.3 + 0.7 * vis) * (1 + 0.05 * math.sin(t * 20))
			local base = V(cf.Position.X, o.feet.Y + 100, cf.Position.Z)
			col.Size, glow.Size = V(200, d * 0.35, d * 0.35), V(200, d, d)
			col.CFrame = CFrame.new(base) * CFrame.Angles(0, t, math.pi / 2)
			glow.CFrame = CFrame.new(base) * CFrame.Angles(0, -t * 2, math.pi / 2)
			col.Transparency, glow.Transparency = 1 - 0.55 * vis, 1 - 0.8 * vis
			if s.rainbow then col.Color, glow.Color = rainbow(t), rainbow(t, 0.3) end
		end,
		release = function()
			tween(col, 0.6, { Size = V(200, w * 4, w * 4), Transparency = 1 })
			tween(glow, 0.7, { Size = V(200, w * 7, w * 7), Transparency = 1 })
		end,
	}
end

-- wings of light behind the back: feather blades that open and beat
function SIG.wings(o, s, folder)
	local blades = {}
	local n = s.big and 7 or 5
	for side = -1, 1, 2 do
		for i = 1, n do
			local p = part(folder, V(0.18, 0.5, 1), sigColor(o, s, 0, i), nil, Enum.Material.Neon)
			p.Transparency = 1
			blades[#blades + 1] = { p = p, side = side, i = i }
		end
	end
	local span = s.big and 1.6 or 1.15
	return {
		update = function(u, t, cf, air, burn)
			local open = smooth(seg(u, 0.08, 0.26))
			local beat = math.sin(t * (4 + 8 * air)) * (0.15 + 0.35 * air)
			local back = cf * CFrame.new(0, 1.3, 0.7)
			for _, b in blades do
				local f = b.i / n
				local ang = (-0.25 + f * 1.25) * open + beat
				local len = (2 + 3.2 * math.sin(f * math.pi * 0.85)) * span * open
				local root = back * CFrame.Angles(0, b.side * 0.35, 0) * CFrame.Angles(0, 0, b.side * (math.pi / 2 - ang))
				b.p.Size = V(0.18, s.dragon and 0.7 or 0.45, math.max(0.1, len))
				b.p.CFrame = root * CFrame.Angles(math.pi / 2, 0, 0) * CFrame.new(0, 0, -len / 2)
				b.p.Transparency = 1 - (0.85 * open) * (0.75 + 0.25 * burn)
				if s.rainbow then b.p.Color = rainbow(t, f) end
			end
		end,
		release = function()
			for _, b in blades do tween(b.p, 0.5, { Size = b.p.Size * V(1, 1, 2), Transparency = 1 }) end
		end,
	}
end

-- a fire / energy tornado wrapping the body while it spins
function SIG.firetornado(o, s, folder)
	local carrier = part(folder, V(1, 1, 1), WHITE)
	carrier.Transparency = 1
	local e = emitter(carrier, {
		Texture = TEX.fire, Color = s.rainbow and RAINBOW or ColorSequence.new(s.color2 or rgb(255, 230, 120), s.color or rgb(255, 70, 10)),
		Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(2, 4),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.2), NumberSequenceKeypoint.new(1, 0.4) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) }),
		Acceleration = V(0, 14, 0), RotSpeed = NumberRange.new(-200, 200), Rotation = NumberRange.new(0, 360),
		Shape = Enum.ParticleEmitterShape.Cylinder, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward, ZOffset = 0.3,
	})
	return {
		update = function(u, t, cf, air, burn, whirl)
			local on = math.max(whirl, 0.35 * burn)
			carrier.Size = V(3 + 3 * on, 6 + 4 * on, 3 + 3 * on)
			carrier.CFrame = CFrame.new(cf.Position) * CFrame.Angles(0, t * 12, 0)
			e.Rate = 120 * on * o.pk
		end,
		release = function() e.Rate = 0; e:Emit(math.floor(60 * o.pk)) end,
	}
end

-- snow storm whirling around
function SIG.blizzard(o, _, folder)
	local carrier = part(folder, V(14, 8, 14), WHITE)
	carrier.Transparency = 1
	local e = emitter(carrier, {
		Texture = TEX.spark, Color = ColorSequence.new(WHITE, rgb(190, 230, 255)), Lifetime = NumberRange.new(1, 1.6),
		Speed = NumberRange.new(10, 18), Size = NumberSequence.new(0.35, 0.1), SpreadAngle = Vector2.new(180, 30),
		Acceleration = V(0, -4, 0), Drag = 0.6, Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
	})
	return {
		update = function(u, t, cf, _, burn)
			carrier.CFrame = CFrame.new(cf.Position) * CFrame.Angles(0, t * 3, 0)
			e.Rate = (60 + 120 * burn) * smooth(seg(u, 0.05, 0.2)) * o.pk
		end,
		release = function() e.Rate = 0 end,
	}
end

-- ice spikes burst out of the ground in a ring at the landing
function SIG.spikes(o, s, folder)
	local done = false
	local function ring(at, n, r)
		for i = 1, n do
			local a = i / n * math.pi * 2
			local h = 2 + math.random() * 2.5
			local p = part(folder, V(0.6, 0.1, 0.6), s.color or rgb(190, 235, 255), nil, Enum.Material.Glass)
			p.Transparency, p.Reflectance = 0.15, 0.25
			local base = at + V(math.cos(a) * r, 0, math.sin(a) * r)
			local tilt = CFrame.Angles(math.sin(a) * 0.4, 0, -math.cos(a) * 0.4)
			p.CFrame = CFrame.new(base) * tilt
			tween(p, 0.18, { Size = V(0.6, h, 0.6), CFrame = CFrame.new(base) * tilt * CFrame.new(0, h / 2, 0) }, Enum.EasingStyle.Back)
			task.delay(1.4, function() if p.Parent then tween(p, 0.4, { Transparency = 1 }) end end)
			task.delay(1.9, p.Destroy, p)
		end
	end
	return {
		update = function(u)
			if u >= 0.44 and not done then done = true; ring(o.feet, s.n or 10, 4.5) end
		end,
		release = function() ring(o.tip - V(0, 0.9, 0), math.floor((s.n or 10) * 0.8), 3) end,
	}
end

-- a ring of soft clouds (storm, nebula, shadow, night)
function SIG.clouds(o, s, folder)
	local carrier = part(folder, V(16, 1, 16), WHITE)
	carrier.Transparency = 1
	local e = emitter(carrier, {
		Texture = TEX.smoke, Color = ColorSequence.new(s.color or o.accent, s.color2 or s.color or o.accent),
		Lifetime = NumberRange.new(2, 3), Speed = NumberRange.new(0.5, 1.5), LightEmission = 0.4,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 4), NumberSequenceKeypoint.new(1, 8) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.55), NumberSequenceKeypoint.new(1, 1) }),
		RotSpeed = NumberRange.new(-20, 20), Rotation = NumberRange.new(0, 360),
		Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
	})
	return {
		update = function(u)
			carrier.CFrame = CFrame.new(o.feet + V(0, 1, 0))
			e.Rate = 10 * smooth(seg(u, 0.02, 0.2)) * o.pk
		end,
		release = function() e.Rate = 0 end,
	}
end

-- shadow tendrils whipping up around the body
function SIG.tendrils(o, s, folder)
	local list = {}
	for i = 1, 6 do
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		local carrier = part(folder, V(0.2, 0.2, 0.2), WHITE)
		carrier.Transparency = 1
		a0.Position, a1.Position = V(0, 0.35, 0), V(0, -0.35, 0)
		a0.Parent, a1.Parent = carrier, carrier
		local tr = Instance.new("Trail")
		tr.Attachment0, tr.Attachment1, tr.Lifetime, tr.LightEmission = a0, a1, 0.6, 0.6
		tr.Color = ColorSequence.new(s.color or o.accent, rgb(15, 5, 25))
		tr.Transparency = NumberSequence.new(0.1, 1)
		tr.WidthScale = NumberSequence.new(1, 0)
		tr.Parent = carrier
		list[i] = { p = carrier, tr = tr, ph = i / 6 * math.pi * 2 }
	end
	return {
		update = function(u, t, cf, _, burn)
			local vis = smooth(seg(u, 0.03, 0.2))
			for i, it in list do
				local a = it.ph + t * (2.5 + 3 * burn)
				local h = ((t * 0.9 + i / 6) % 1)
				local r = (1.5 + 3 * h) * vis
				it.p.Position = V(cf.Position.X + math.cos(a + h * 3) * r, o.feet.Y + h * 8, cf.Position.Z + math.sin(a + h * 3) * r)
				it.tr.Enabled = vis > 0.1
			end
		end,
		release = function() for _, it in list do it.tr.Enabled = false end end,
	}
end

-- a spiral vortex of light: streaks climbing a funnel
function SIG.vortex(o, s, folder)
	local list = {}
	local n = o.lite and 5 or 8
	for i = 1, n do
		local carrier = part(folder, V(0.2, 0.2, 0.2), WHITE)
		carrier.Transparency = 1
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Position, a1.Position = V(0, 0.18, 0), V(0, -0.18, 0)
		a0.Parent, a1.Parent = carrier, carrier
		local tr = Instance.new("Trail")
		tr.Attachment0, tr.Attachment1, tr.Lifetime, tr.LightEmission = a0, a1, 0.35, 1
		tr.Color = ColorSequence.new(WHITE, s.color or o.accent)
		tr.Transparency = NumberSequence.new(0.1, 1)
		tr.Parent = carrier
		list[i] = { p = carrier, tr = tr, ph = i / n }
	end
	return {
		update = function(u, t, cf, _, burn, whirl)
			local vis = smooth(seg(u, 0.08, 0.25))
			for i, it in list do
				local h = (t * 0.7 + it.ph) % 1
				local a = h * math.pi * 6 + t * (3 + 4 * whirl)
				local r = (6 - 4.5 * h) * vis
				it.p.Position = V(cf.Position.X + math.cos(a) * r, o.feet.Y + h * 10, cf.Position.Z + math.sin(a) * r)
				it.tr.Enabled = vis > 0.1
				if s.rainbow then it.tr.Color = ColorSequence.new(WHITE, rainbow(t, i / n)) end
			end
		end,
		release = function() for _, it in list do it.tr.Enabled = false end end,
	}
end

-- floating bubbles rising and popping
function SIG.bubbles(o, s, folder)
	local list = {}
	for i = 1, math.floor(s.n * (o.lite and 0.6 or 1)) do
		local p = part(folder, V(1, 1, 1), rgb(230, 250, 255), Enum.PartType.Ball, Enum.Material.Glass)
		p.Transparency, p.Reflectance = 1, 0.4
		list[i] = { p = p, a = o.rnd:NextNumber(0, 6.28), r = o.rnd:NextNumber(1.8, 4.5), sp = o.rnd:NextNumber(0.25, 0.5), sz = o.rnd:NextNumber(0.4, 1.1), ph = o.rnd:NextNumber() }
	end
	return {
		update = function(u, t, cf)
			local vis = smooth(seg(u, 0.03, 0.2))
			for _, b in list do
				local h = (t * b.sp + b.ph) % 1
				b.p.Size = V(1, 1, 1) * b.sz * (0.6 + 0.4 * h)
				b.p.Position = V(cf.Position.X + math.cos(b.a + t * 0.6) * b.r, o.feet.Y + h * 8, cf.Position.Z + math.sin(b.a + t * 0.6) * b.r)
				b.p.Transparency = 1 - vis * 0.55 * (1 - h)
			end
		end,
		release = function() for _, b in list do tween(b.p, 0.25, { Size = b.p.Size * 2, Transparency = 1 }) end end,
	}
end

-- small planets with rings circling on tilted orbits
function SIG.planets(o, _, folder)
	local list = {}
	local cols = { rgb(255, 150, 90), rgb(120, 190, 255), rgb(200, 130, 255), rgb(255, 225, 120) }
	for i = 1, 4 do
		local p = part(folder, V(1, 1, 1) * (0.7 + i * 0.15), cols[i], Enum.PartType.Ball, Enum.Material.Neon)
		p.Transparency = 1
		local r = MeshBuilder.Create("AuraRing", CFrame.new(o.feet), { Glow = cols[i]:Lerp(WHITE, 0.4) }, 0.16)
		if r then r.Parent = folder; r.Transparency = 1 end
		list[i] = { p = p, ring = r, tilt = (i - 2.5) * 0.35, r = 3.5 + i * 1.1, sp = 1.6 - i * 0.22 }
	end
	return {
		update = function(u, t, cf, _, burn)
			local vis = smooth(seg(u, 0.05, 0.25))
			for i, pl in list do
				local a = t * pl.sp * (1 + burn) + i * 1.7
				local pos = cf.Position + CFrame.Angles(pl.tilt, 0, pl.tilt * 0.5):VectorToWorldSpace(V(math.cos(a), 0, math.sin(a)) * pl.r * (0.5 + 0.5 * vis))
				pl.p.Position = pos
				pl.p.Transparency = 1 - vis
				if pl.ring then pl.ring.CFrame = CFrame.new(pos) * CFrame.Angles(0.5, t, 0.3); pl.ring.Transparency = 1 - vis end
			end
		end,
		release = function()
			for _, pl in list do
				tween(pl.p, 0.5, { Position = pl.p.Position + (pl.p.Position - o.tip).Unit * 12, Transparency = 1 })
				if pl.ring then tween(pl.ring, 0.4, { Transparency = 1 }) end
			end
		end,
	}
end

-- meteors falling from the sky around the player, bursting where they land
function SIG.meteors(o, s, folder)
	local last = 0
	local function meteor(t, big)
		local a = o.rnd:NextNumber(0, math.pi * 2)
		local r = big and o.rnd:NextNumber(2, 6) or o.rnd:NextNumber(6, 14)
		local to = V(o.feet.X + math.cos(a) * r, o.feet.Y, o.feet.Z + math.sin(a) * r)
		local from = to + V(o.rnd:NextNumber(-14, 14), 40, o.rnd:NextNumber(-14, 14))
		local c = s.rainbow and rainbow(t) or rainbow(t * 3, o.rnd:NextNumber())
		local m = part(folder, V(1, 1, 1) * (big and 1.6 or 1), c:Lerp(WHITE, 0.4), Enum.PartType.Ball, Enum.Material.Neon)
		m.Position = from
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Position, a1.Position = V(0, 0.5, 0), V(0, -0.5, 0)
		a0.Parent, a1.Parent = m, m
		local tr = Instance.new("Trail")
		tr.Attachment0, tr.Attachment1, tr.Lifetime, tr.LightEmission = a0, a1, 0.3, 1
		tr.Color, tr.Transparency, tr.FaceCamera = ColorSequence.new(WHITE, c), NumberSequence.new(0, 1), true
		tr.WidthScale = NumberSequence.new(2, 0)
		tr.Parent = m
		tween(m, 0.45, { Position = to }, Enum.EasingStyle.Quad).Completed:Once(function()
			if not m.Parent then return end
			local b = part(folder, V(1, 1, 1), c, Enum.PartType.Ball, Enum.Material.Neon)
			b.Position = to
			tween(b, 0.35, { Size = V(1, 1, 1) * (big and 9 or 5), Transparency = 1 })
			task.delay(0.4, b.Destroy, b)
			m:Destroy()
		end)
		task.delay(1, function() if m.Parent then m:Destroy() end end)
	end
	return {
		update = function(u, t)
			if u < 0.08 or u > 0.95 or t - last < (s.every or 0.3) / (o.lite and 0.6 or 1) then return end
			last = t
			meteor(t)
		end,
		release = function() for i = 1, o.lite and 4 or 8 do task.delay(i * 0.05, meteor, i * 0.13, true) end end,
	}
end

-- ===== Ghosts: neon force-field copies of the avatar (anime afterimages, Prism clones, Glitch copies) =====
function A.Ghost(char, color, lite, dur, shift)
	if not char then return end
	dur = dur or 0.38
	local ghost = Instance.new("Folder")
	ghost.Name = "Afterimage"
	ghost.Parent = workspace
	local n = 0
	for _, p in char:GetDescendants() do
		if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" and p.Transparency < 0.9 and p.Size.Magnitude < 8 then
			n += 1
			if lite and n % 2 == 0 then continue end
			local ok, g = pcall(function() return p:Clone() end)
			if ok and g then
				g:ClearAllChildren()
				g.Anchored, g.CanCollide, g.CanQuery, g.CanTouch, g.CastShadow, g.Massless = true, false, false, false, false, true
				g.Material, g.Color, g.Transparency, g.LocalTransparencyModifier = Enum.Material.ForceField, color, 0.1, 0
				if g:IsA("MeshPart") then g.TextureID = "" end
				g.CFrame = shift and (p.CFrame + shift) or p.CFrame
				g.Parent = ghost
				tween(g, dur, { Transparency = 1, Size = g.Size * 1.08 })
			end
		end
	end
	task.delay(dur + 0.05, ghost.Destroy, ghost)
	return ghost
end

-- ===== The props of each cue's move (ShotPose.Moves): Blender meshes placed around the stance =====
-- o = { move, accent, stance (CFrame), ball (Vector3), feetY, jump, char, root, lite, legend }
-- returns { update(u, t), release(), stop() }
function A.MoveFx(o)
	local folder = Instance.new("Folder")
	folder.Name = "ShotMoveFx"
	folder.Parent = workspace
	local i = o.move or 11
	local accent, J = o.accent or WHITE, o.jump or 6
	local st = o.stance
	local rot = st.Rotation
	local floor = V(st.Position.X, o.feetY, st.Position.Z)
	local ball = o.ball
	local lite = o.lite
	local function W(v) return st:VectorToWorldSpace(v) end
	local function body() return o.root and o.root.Position or st.Position end
	local fired, live = {}, {}
	local function once(key, cond) if cond and not fired[key] then fired[key] = true; return true end return false end
	-- the big props stood round the player and hid the animation: only the small traces are made now
	local PROP = { ShotHelix = 1, ShotSlash = 1, ShotBurst = 1, ShotWave = 1, ShotGeyser = 1, ShotStep = 1, ShotRamp = 1,
		ShotWings = 1, ShotFlake = 1, ShotMoon = 1, ShotFunnel = 1, ShotSun = 1, ShotPortal = 1, ShotShock = 1, ShotDragon = 1,
		ShotSpikes = 1, ShotTendril = 1 }
	local function fx(name, color, sc) if PROP[name] then return nil end return A.Fx(name, color, sc, folder) end
	local Pop = { Pop = function(name, ...) if PROP[name] then return nil end return A.Pop(name, ...) end }
	local BIG = { ShotWings = 1, ShotDragon = 1, ShotPortal = 1, ShotRamp = 1, ShotWave = 1, ShotMoon = 1, ShotSun = 1,
		ShotGeyser = 1, ShotFunnel = 1, ShotHelix = 1, ShotFlake = 1, ShotSlash = 1, ShotBurst = 1, ShotShock = 1 }
	local lights = 0
	local function keep(f, upd)
		if not f then return f end
		live[#live + 1] = { fx = f, upd = upd }
		-- the big props light the scene and get a crisp outline (a few per shot: lights and Highlights are limited)
		if f.glow and BIG[f.p.Name] and lights < (lite and 2 or 5) then
			lights += 1
			f.glow(f.p.Name == "ShotSun" and 40 or 22, f.p.Name == "ShotSun" and 5 or 3)
			if not lite then f.outline(WHITE) end
		end
		return f
	end
	local ORANGE, GOLD, COPPER, ICE = rgb(255, 120, 30), rgb(255, 205, 70), rgb(230, 140, 90), rgb(170, 235, 255)
	local M, B = {}, {} -- M: props made once at the start; B: beats checked every frame

	local function leaves(colors, n)
		for k = 1, (lite and n // 2 or n) do
			local ph = k * 2.399
			local c = colors[(k - 1) % #colors + 1]
			keep(fx("ShotLeaf", c, 0.9), function(f, u, t)
				local a = bump(u, .12, .2, .74, .84)
				local r = 2.4 + (k % 3) * 0.6
				local b = body()
				local y = 2.2 * math.sin(t * 1.1 + ph) - ((t * 0.8 + ph) % 3)
				f.set(CFrame.new(b + V(math.cos(t * 1.6 + ph) * r, y + 1.5, math.sin(t * 1.6 + ph) * r)) * CFrame.Angles(t * 3 + ph, t * 2, ph), 0.9)
				f.alpha(1 - 0.95 * a)
			end)
		end
	end
	local function coins(p0, n)
		for _ = 1, (lite and n // 2 or n) do
			local f = fx("ShotCoin", GOLD, 0.6)
			if not f then return end
			local v = V(math.random() * 12 - 6, 18 + math.random() * 10, math.random() * 12 - 6)
			local spin = V(math.random() * 20, math.random() * 20, 0)
			A.Animate(f, 1.3, function(a)
				local tt = a * 1.3
				local p = p0 + v * tt + V(0, -40, 0) * (tt * tt / 2)
				f.set(CFrame.new(p) * CFrame.Angles(spin.X * tt, spin.Y * tt, 0), 0.6)
				f.alpha(a > 0.75 and (a - 0.75) / 0.25 or 0)
			end)
		end
	end
	local function wings(c, sc)
		keep(fx("ShotWings", c, sc), function(f, u, t)
			local a = bump(u, .1, .16, .8, .88)
			local r = o.root and o.root.CFrame or st
			f.set(r * CFrame.new(0, 0.8, 0.7) * CFrame.Angles(0.15 * math.sin(t * 10), 0, 0), sc * (1 + 0.06 * math.sin(t * 10)))
			f.alpha(1 - 0.92 * a)
			if o.legend then f.color(rainbow(t)) end
		end)
	end
	local function halo(c, sc, up)
		if true then return end -- a ring round the body: gone
		local h = MeshBuilder.Create("AuraRing", CFrame.new(floor), { Glow = c }, sc)
		if not h then return end
		h.Parent, h.Transparency = folder, 1
		keep({ p = h, set = function() end, alpha = function(a) h.Transparency = a end }, function(_, u, t)
			local r = o.root and o.root.CFrame or st
			h.CFrame = r * CFrame.new(0, up, 0) * CFrame.Angles(0, t * 2, 0)
			h.Transparency = 1 - 0.95 * bump(u, .1, .18, .84, .9)
		end)
	end
	local function beam(c, w)
		if true then return end -- a light column over the player: gone
		local p = part(folder, V(60, w, w), c, Enum.PartType.Cylinder)
		p.Transparency = 1
		keep({ p = p }, function(_, u, t)
			p.CFrame = CFrame.new(floor + V(0, 30, 0)) * CFrame.Angles(0, 0, math.pi / 2)
			p.Transparency = 1 - (0.35 + 0.1 * math.sin(t * 9)) * bump(u, .1, .2, .8, .88)
		end)
	end
	local function stars(n)
		for k = 1, (lite and n // 2 or n) do
			local ph = k * 2.399
			keep(fx("ShotStar", Color3.fromHSV((k / n) % 1, 0.5, 1), 0.9), function(f, u, t)
				local r = 3 + (k % 4) * 0.7
				f.set(CFrame.new(body() + V(math.cos(t * 0.7 + ph) * r, math.sin(t * 0.9 + ph * 2) * 2.2, math.sin(t * 0.7 + ph) * r)) * CFrame.Angles(0, t + ph, t * 2), 0.9)
				f.alpha(1 - bump(u, .12, .2, .8, .88))
			end)
		end
	end
	local function popSlash(c, cf, s1, d)
		local f = fx("ShotSlash", c, 0.5)
		if not f then return end
		A.Animate(f, d or .35, function(a)
			f.set(cf * CFrame.Angles(-a * 2, 0, 0), 0.5 + (s1 - 0.5) * (1 - (1 - a) ^ 3))
			f.alpha(a ^ 1.4)
		end)
	end

	M[2] = function()
		keep(fx("ShotHelix", accent:Lerp(WHITE, .2), 0.45), function(f, u, t)
			f.set(CFrame.new(body()) * CFrame.Angles(0, t * 14, 0), 0.45)
			f.alpha(1 - 0.85 * bump(u, .16, .2, .48, .54))
		end)
	end
	M[3] = function() leaves({ rgb(240, 120, 40), rgb(220, 60, 40), rgb(250, 190, 60) }, 12) end
	B[4] = function(u)
		if once("ring", u >= .31) then
			local f = body() - V(0, 2.7, 0)
			Pop.Pop("ShotShock", COPPER, CFrame.new(f), 0.5, 1.8, 0.5, 2)
			Pop.Pop("ShotHelix", COPPER, CFrame.new(f - V(0, 1.2, 0)), 0.25, 0.45, 0.45, 8)
		end
	end
	B[5] = function(u) if once("crack", u >= .12) then Pop.Pop("ShotCrack", rgb(120, 115, 125), CFrame.new(floor), 0.3, 1.2, 1.2) end end
	M[6] = function()
		for k = 0, 1 do
			keep(fx("ShotSlash", ORANGE, 0.9), function(f, u, t, P)
				local roll = P and P.ex and P.ex.roll or 0
				f.set(CFrame.fromMatrix(body(), st.LookVector, Vector3.yAxis) * CFrame.Angles(roll + k * math.pi + t * 6, 0, 0), 0.9)
				f.alpha(1 - 0.9 * bump(u, .16, .2, .56, .62))
				if o.legend then f.color(rainbow(t)) end
			end)
		end
	end
	B[7] = function(u)
		for k, tt in ShotPose.GlitchT do
			if once("g" .. k, u >= tt - .025) then
				local b = body()
				A.Ghost(o.char, rgb(0, 220, 255), lite, 0.5)
				for _ = 1, (lite and 3 or 6) do
					Pop.Pop("ShotCube", rgb(0, 220, 255), CFrame.new(b + V(math.random() * 4 - 2, math.random() * 4 - 2, math.random() * 4 - 2)) * CFrame.Angles(math.random() * 6, math.random() * 6, 0), 0.4, 0.9, 0.45, 3)
				end
			end
		end
	end
	M[8] = function()
		keep(fx("ShotBurst", ORANGE, 1.1), function(f, u, t)
			f.set(CFrame.new(body()) * CFrame.Angles(t * 5, t * 3, 0), 1.1)
			f.alpha(1 - 0.75 * seg(u, .84, .9))
		end)
	end
	M[9] = function()
		for k = 0, 1 do
			keep(fx("ShotSlash", accent:Lerp(WHITE, .3), 0.85), function(f, u, t)
				f.set(CFrame.fromMatrix(body(), Vector3.yAxis, Vector3.xAxis) * CFrame.Angles(t * 22 + k * math.pi, 0, 0), 0.85)
				f.alpha(1 - 0.85 * bump(u, .16, .2, .54, .6))
			end)
		end
	end
	M[10] = function() halo(GOLD, 0.22, 3.1); leaves({ GOLD, rgb(255, 230, 140) }, 10) end
	B[11] = function(u) if once("c1", u >= .12) then coins(floor + V(0, 0.5, 0), 14) end end
	M[12] = function()
		keep(fx("ShotWave", accent:Lerp(WHITE, .2), 0.3), function(f, u, t)
			local g = 0.3 + 0.8 * smooth(seg(u, .06, .22))
			local z = 4.5 - 2.5 * smooth(seg(u, .3, .6))
			f.set(CFrame.new(floor + W(V(0, 0, z))) * rot, g)
			f.alpha(1 - 0.8 * bump(u, .06, .12, .6, .7))
		end)
	end
	M[13] = function()
		keep(fx("ShotHelix", accent:Lerp(WHITE, .4), 0.5), function(f, uu, t)
			f.set(CFrame.new(body()) * CFrame.Angles(0, -t * 16, 0), 0.5)
			f.alpha(1 - 0.85 * bump(uu, .05, .1, .3, .36))
		end)
	end
	B[13] = function(u)
		for k, tt in { .14, .22, .30 } do
			if once("p" .. k, u >= tt) then Pop.Pop("ShotShock", accent, CFrame.new(floor + V(0, .1, 0)), 0.4, 1.4 + 0.3 * k, 0.4, 1) end
		end
	end
	B[14] = function(u)
		if once("c1", u >= .62) then
			local s = W(V(-3.5, 0, -0.5))
			A.Ghost(o.char, rgb(255, 60, 90), lite, 0.7, s)
			popSlash(rgb(255, 60, 90), CFrame.fromMatrix(body() + s, st.RightVector, Vector3.yAxis), 1.4)
		end
		if once("c2", u >= .72) then
			local s = W(V(3.5, 0, -0.5))
			A.Ghost(o.char, rgb(60, 140, 255), lite, 0.7, s)
			popSlash(rgb(60, 140, 255), CFrame.fromMatrix(body() + s, st.RightVector, Vector3.yAxis), 1.4)
		end
	end
	M[15] = function()
		keep(fx("ShotGeyser", ORANGE, 0.2), function(f, uu, t)
			local g = smooth(seg(uu, .06, .16)) * (1 - 0.3 * smooth(seg(uu, .3, .42)))
			f.set(CFrame.new(floor) * CFrame.Angles(0, t * 4, 0), math.max(0.05, math.max(0.6, (1.3 * J + 2) / 8) * g))
			f.alpha(1 - 0.95 * bump(uu, .06, .1, .3, .44))
		end)
	end
	B[15] = function(u)
		if once("lava", u >= .14) then Pop.Pop("ShotBurst", ORANGE, CFrame.new(body()), 0.4, 2.6, 0.5, 2) end
	end
	B[16] = function(u)
		for k, tt in ShotPose.Stairs.t do
			if once("s" .. k, u >= tt - .02) then
				local top = floor + W(V(0, 0, k * ShotPose.Stairs.z)) + V(0, k * ShotPose.Stairs.h, 0)
				local f = fx("ShotStep", accent:Lerp(WHITE, .25), 0.2)
				if f then
					A.Animate(f, 2.2 + (5 - k) * 0.25, function(a)
						f.set(CFrame.new(top) * rot * CFrame.Angles(0, k, 0), 0.2 + 0.9 * (1 - (1 - math.min(1, a * 8)) ^ 3))
						f.alpha(a > 0.8 and (a - 0.8) / 0.2 or 0.05)
					end)
				end
			end
		end
	end
	M[17] = function()
		keep(fx("ShotRamp", ICE, 0.4), function(f, u, t)
			f.set(CFrame.new(floor + W(ShotPose.RampCenter)) * rot, 0.4 + 0.6 * smooth(seg(u, .03, .1)))
			f.alpha(1 - 0.92 * bump(u, .03, .08, .6, .7))
		end)
	end
	M[18] = function() wings(ORANGE, 0.72) end
	B[19] = function(u)
		local Y = rgb(255, 250, 200)
		if once("b1", u >= .14) then bolt(folder, floor + V(1, 40, -1), body(), Y, 0.5) end
		if once("b2", u >= .3) then bolt(folder, body() + V(-2, 30, 2), body(), Y, 0.5) end
	end
	M[20] = function()
		keep(fx("ShotFlake", ICE, 0.9), function(f, u, t)
			local b = body()
			f.set(CFrame.new(b.X, o.feetY + 0.1, b.Z) * CFrame.Angles(0, t * 3, 0), 0.9)
			f.alpha(1 - 0.9 * bump(u, .12, .2, .8, .88))
		end)
	end
	M[21] = function()
		keep(fx("ShotMoon", rgb(220, 235, 255), 1.1), function(f, u, t)
			f.set(CFrame.new(floor + W(V(0, J + 5, 7))) * rot * CFrame.Angles(0, 0, 0.2 * math.sin(t)), 1.1)
			f.alpha(1 - 0.95 * bump(u, .1, .2, .8, .88))
		end)
		beam(rgb(200, 220, 255), 4)
	end
	M[22] = function()
		keep(fx("ShotFunnel", accent, 1.6), function(f, uu, t)
			f.set(CFrame.new(floor + V(0, 6.4, 0)) * CFrame.Angles(0, -t * 7, 0), 1.6)
			f.alpha(1 - 0.5 * bump(uu, .1, .16, .56, .64))
		end)
	end
	B[22] = function(u)
		local n = math.floor(u / .07)
		if u > .1 and u < .7 and once("b" .. n, true) then
			local a = math.random() * 6.28
			local p = floor + V(math.cos(a) * 6, 0, math.sin(a) * 6)
			bolt(folder, p + V(0, 28, 0), p, rgb(255, 250, 200), 0.3)
		end
	end
	M[23] = function()
		keep(fx("ShotSun", GOLD, 0.3), function(f, uu, t)
			f.set(CFrame.new(body() + W(V(0, 1, 3))) * rot * CFrame.Angles(0, 0, t * 0.6), 0.3 + 0.9 * smooth(seg(uu, .4, .5)))
			f.alpha(1 - bump(uu, .4, .46, .58, .64))
		end)
	end
	B[23] = function(u)
		if once("flash", u >= .5) then Pop.Pop("ShotBurst", GOLD, CFrame.new(body()), 0.5, 4, 0.5, 1) end
	end
	B[24] = function(u)
		local PUR = rgb(150, 70, 255)
		local function rise(at)
			for k = 1, (lite and 3 or 5) do
				local a = k / 5 * 6.28
				local f = fx("ShotTendril", PUR, 0.1)
				if f then
					local cf = CFrame.new(at + V(math.cos(a) * 1.7, 0, math.sin(a) * 1.7)) * CFrame.Angles(0, -a, 0)
					A.Animate(f, 0.9, function(x)
						f.set(cf * CFrame.Angles(0, x * 2, 0.15 * math.sin(x * 9)), 0.1 + 0.75 * smooth(x / 0.3) * (1 - smooth((x - 0.7) / 0.3)))
						f.alpha(x > 0.75 and (x - 0.75) / 0.25 or 0)
					end)
				end
			end
			Pop.Pop("ShotShock", rgb(30, 10, 50), CFrame.new(at + V(0, .05, 0)), 1.2, 2.2, 0.9, 1)
		end
		if once("in", u >= .1) then rise(floor) end
		if once("out", u >= .34) then rise(floor + W(ShotPose.ShadowExit)) end
	end
	M[25] = function() stars(14) end
	M[26] = function() wings(rgb(255, 250, 230), 0.78); halo(GOLD, 0.2, 3.1) end
	M[27] = function()
		keep(fx("ShotPortal", accent, 0.2), function(f, u, t)
			f.set(CFrame.new(floor + V(0, J + 4.5, 0)) * CFrame.Angles(0, t * 4, 0), 0.2 + 1.0 * smooth(seg(u, .18, .26)))
			f.alpha(1 - bump(u, .18, .24, .32, .38))
		end)
		keep(fx("ShotPortal", accent, 0.2), function(f, u, t)
			f.set(CFrame.new(st.Position + W(ShotPose.PortalExit) + V(0, J, 0)) * rot * CFrame.Angles(math.pi / 2, 0, 0) * CFrame.Angles(0, t * 4, 0), 0.2 + 1.0 * smooth(seg(u, .34, .42)))
			f.alpha(1 - bump(u, .34, .4, .5, .56))
		end)
	end
	M[28] = function()
		local c = V(ball.X, 0, ball.Z)
		local r = (V(st.Position.X, 0, st.Position.Z) - c).Magnitude
		keep(fx("ShotShock", accent:Lerp(WHITE, .3), r / 0.9), function(f, u, t)
			f.set(CFrame.new(ball.X, body().Y - 1, ball.Z) * CFrame.Angles(0, t, 0), r / 0.9)
			f.alpha(1 - 0.8 * bump(u, .14, .2, .6, .66))
		end)
	end
	M[29] = function()
		halo(GOLD, 0.24, 3.2)
		beam(rgb(255, 235, 170), 6)
		keep(fx("ShotSun", GOLD, 0.4), function(f, u, t)
			local r = o.root and o.root.CFrame or st
			f.set(r * CFrame.new(0, 1.5, 1.2) * CFrame.Angles(0, 0, t), 0.4)
			f.alpha(1 - 0.9 * bump(u, .12, .2, .8, .88))
		end)
	end
	M[30] = function()
		wings(rainbow(0), 0.8)
		stars(14)
	end
	B[30] = function(u)
		if once("tp", u >= .13) then
			Pop.Pop("ShotPortal", rainbow(os.clock()), CFrame.new(body()) * rot * CFrame.Angles(math.pi / 2, 0, 0), 0.3, 1.3, 0.5, 4)
			Pop.Pop("ShotPortal", rainbow(os.clock() + 1), CFrame.new(st.Position + W(V(0, 0, 5)) + V(0, 1, 0)) * rot * CFrame.Angles(math.pi / 2, 0, 0), 0.3, 1.3, 0.6, -4)
		end
	end
	M[31] = function()
		keep(fx("ShotDragon", rgb(90, 255, 130), 0.75), function(f, u, t)
			local b = body()
			local a = t * 2.2
			local p = V(b.X + math.cos(a) * 6, b.Y + 1 + math.sin(t * 3) * 0.6, b.Z + math.sin(a) * 6)
			local tan = V(-math.sin(a), 0, math.cos(a))
			f.set(CFrame.lookAt(p, p - tan), 0.75)
			f.alpha(1 - 0.85 * bump(u, .04, .12, .9, 1))
		end)
	end

	-- the props that live through the move are made on the first update (so A.MoveFx can be called early)
	local made = false
	local R = {}
	function R.update(u, t, P)
		if not made then
			made = true
			if M[i] then pcall(M[i]) end
		end
		if B[i] then pcall(B[i], u) end
		for _, L in live do
			if L.fx.p and L.fx.p.Parent then
				local ok = pcall(L.upd, L.fx, u, t, P)
				if ok and o.legend and L.fx.color then L.fx.color(rainbow(t)) end
			end
		end
	end
	function R.release()
		local b = body()
		if i == 8 then
			local f = fx("ShotSpikes", rgb(140, 90, 255), 0.2)
			if f then
				A.Animate(f, 1.6, function(a)
					f.set(CFrame.new(floor), 0.2 + 1.0 * (1 - (1 - math.min(1, a * 7)) ^ 3))
					f.alpha(a > 0.7 and (a - 0.7) / 0.3 or 0)
				end)
			end
		elseif i == 11 then
			coins(ball, 20)
		elseif i == 12 then
			Pop.Pop("ShotWave", accent:Lerp(WHITE, .2), CFrame.new(V(ball.X, o.feetY, ball.Z)) * rot * CFrame.new(0, 0, 2.5), 0.5, 1.2, 0.7, 0)
		elseif i == 19 then
			bolt(folder, ball + V(2, 40, -2), ball, rgb(255, 250, 200), 0.6)
		elseif i == 20 then
			Pop.Pop("ShotFlake", ICE, CFrame.new(ball.X, o.feetY + 0.1, ball.Z), 0.4, 1.4, 0.8, 3)
		elseif i == 26 or i == 29 then
			Pop.Pop("ShotBurst", WHITE, CFrame.new(b), 0.5, 3.5, 0.5, 1)
		elseif i == 31 then
			local mouth = floor + W(V(0, 5, 5))
			local dir = (ball - mouth).Unit
			for _, L in live do if L.fx.p.Name == "ShotDragon" then L.fx.set(CFrame.lookAt(floor + W(V(0, 4, 7)), ball), 0.75) end end
			local f = fx("ShotFunnel", ORANGE, 0.4)
			if f then
				A.Animate(f, 0.6, function(a)
					local s = 0.4 + 0.5 * smooth(a / 0.3)
					f.set(CFrame.lookAt(mouth + dir * 4 * s, ball) * CFrame.Angles(math.pi / 2, a * 8, 0), s)
					f.alpha(math.clamp((a - 0.4) / 0.6, 0, 1))
				end)
			end
			Pop.Pop("ShotBurst", ORANGE, CFrame.new(ball), 0.4, 3, 0.5, 2)
		end
		for _, L in live do
			if L.fx.p and L.fx.p.Parent and L.fx.p.Name ~= "ShotDragon" then tween(L.fx.p, 0.35, { Transparency = 1 }) end
		end
		task.delay(1.6, function() if folder.Parent then folder:Destroy() end end)
	end
	function R.stop() if folder.Parent then folder:Destroy() end end
	return R
end


-- o = { start = cue-ball position, dir = shot direction, root = HumanoidRootPart, char = Model, accent = Color3,
--       style = A.Style(...), mine = bool }
function A.Start(o)
	local folder = Instance.new("Folder")
	folder.Name = "ShotAura"
	folder.Parent = workspace
	local style = o.style or A.Style(1)
	local k = style.k
	local el = EL[style.el] or EL.wood
	local accent = o.accent or WHITE
	local hot = accent:Lerp(WHITE, 0.55)
	local lite = not o.mine or (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled)
	local pk = lite and 0.5 or 1
	local feet = o.root and (o.root.Position - V(0, 2.9, 0)) or (o.start - o.dir * 6 - V(0, 2.5, 0))
	local tip = o.start - o.dir * 0.55 + V(0, 0.1, 0)
	local S = { folder = folder, released = false, shake = 0, style = style }
	-- low tiers stay modest: the generic aura (shell, tornado, flames) grows in with the tier
	local amp = 0.35 + 0.65 * k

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
	local ringBase = ring.Size * (0.7 + 0.5 * k)
	ring.Size = ringBase * 0.05
	-- aura carrier following the body (with the jump): flames hugging the character, rising sparks, a soft shell
	local body = part(folder, V(3, 5.4, 3), accent)
	body.Transparency = 1
	local flames = emitter(body, {
		Color = ColorSequence.new(hot, accent), Lifetime = NumberRange.new(0.35, 0.75), Speed = NumberRange.new(4, 8 + 6 * k),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7 + 0.5 * k), NumberSequenceKeypoint.new(1, 0) }),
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
	-- the cue's element stream
	local element = emitter(body, {
		Texture = TEX[el.tex] or TEX.spark,
		Color = el.rainbow and RAINBOW or ColorSequence.new(el.a or hot, el.b or accent),
		Lifetime = NumberRange.new((el.life or 1) * 0.7, el.life or 1), Speed = NumberRange.new((el.speed or 6) * 0.6, el.speed or 6),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, el.size or 1), NumberSequenceKeypoint.new(1, (el.size or 1) * 0.2) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, el.alpha or 0.1), NumberSequenceKeypoint.new(1, 1) }),
		LightEmission = el.emission or 1, Acceleration = el.acc or V(0, 3, 0), Drag = 0.8,
		SpreadAngle = Vector2.new(el.spread or 60, el.spread or 60),
		RotSpeed = el.rot and NumberRange.new(-260, 260) or NumberRange.new(-40, 40), Rotation = NumberRange.new(0, 360),
		Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, ZOffset = 0.6,
	})
	local trailA0, trailA1 = Instance.new("Attachment"), Instance.new("Attachment")
	trailA0.Position, trailA1.Position, trailA0.Parent, trailA1.Parent = V(0, 2.4, 0), V(0, -2.4, 0), body, body
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1, trail.Lifetime, trail.LightEmission = trailA0, trailA1, 0.35, 1
	trail.Color, trail.Transparency = el.rainbow and RAINBOW or ColorSequence.new(hot, accent), NumberSequence.new(0.35, 1)
	trail.Enabled, trail.Parent = false, body
	local shell = part(folder, V(1, 1, 1), accent, Enum.PartType.Ball, Enum.Material.ForceField)
	shell.Transparency = 1
	local key = Instance.new("PointLight")
	key.Color, key.Range, key.Brightness, key.Shadows, key.Parent = accent, 18, 0, false, body
	-- stage lighting: a white-hot spot from high above follows the player (real shadows on the floor) and a rim light
	-- in the cue colour behind them cuts their silhouette out of the dark
	local stage = part(folder, V(0.2, 0.2, 0.2), WHITE)
	stage.Transparency = 1
	local spot = Instance.new("SpotLight")
	spot.Face, spot.Angle, spot.Range, spot.Brightness, spot.Shadows, spot.Color = Enum.NormalId.Bottom, 46, 44, 0, not lite, hot
	spot.Parent = stage
	local rimPart = part(folder, V(0.2, 0.2, 0.2), WHITE)
	rimPart.Transparency = 1
	local rim = Instance.new("PointLight")
	rim.Range, rim.Brightness, rim.Shadows, rim.Color, rim.Parent = 16, 0, false, accent, rimPart
	-- the flight: a Blender double helix wraps the flipping body (two, counter-spinning, from tier 2 on) and a
	-- Blender tornado funnel spins under it (all pre-built here, so nothing is created mid-flip)
	-- (no helix or funnel round the body any more: nothing may hide the player, the body trails draw the motion)
	local helices = {}
	local funnel = nil
	-- the core on the cue tip: a white heart inside a spinning Blender crystal star
	local core = part(folder, V(0.2, 0.2, 0.2), WHITE, Enum.PartType.Ball)
	core.Transparency, core.CFrame = 1, CFrame.new(tip)
	local crystal = A.Fx("ShotCore", accent, 0.5, folder)
	local coreLight = Instance.new("PointLight")
	coreLight.Color, coreLight.Range, coreLight.Brightness, coreLight.Shadows, coreLight.Parent = hot, 12, 0, false, core
	local coreHalo = part(folder, V(1, 1, 1), accent, Enum.PartType.Ball, Enum.Material.ForceField)
	coreHalo.Transparency = 1
	-- the charge sucks energy in: particles spawn on a sphere around the tip and fly into the core
	local suck = part(folder, V(9, 9, 9), WHITE, Enum.PartType.Ball)
	suck.Transparency, suck.CFrame = 1, CFrame.new(tip)
	local implode = emitter(suck, {
		Texture = TEX.spark, Color = el.rainbow and RAINBOW or ColorSequence.new(WHITE, accent), LightEmission = 1,
		Lifetime = NumberRange.new(0.3, 0.4), Speed = NumberRange.new(12, 15),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 0.5) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0), NumberSequenceKeypoint.new(1, 0.2) }),
		Shape = Enum.ParticleEmitterShape.Sphere, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward,
	})
	-- anime speed lines for the shooter: a Blender tunnel of streaks pinned in front of the camera, spinning in the
	-- flips and closing in for the strike (bound after the camera so it never lags a frame)
	local streaks = o.mine and A.Fx("ShotStreaks", hot, 0.5, folder)
	local streakOn, streakClose = 0, 0
	local bindName = "ShotStreaks" .. tostring(folder):sub(-6)
	if streaks then
		RunService:BindToRenderStep(bindName, Enum.RenderPriority.Camera.Value + 2, function()
			if not streaks.p.Parent then return end
			local t = os.clock()
			local cam = workspace.CurrentCamera
			local flick = math.sin(t * 31) > -0.3 and 1 or 0.55
			streaks.set(cam.CFrame * CFrame.new(0, 0, -4) * CFrame.Angles(0, 0, t * (2 + 6 * streakOn)), 0.5 - 0.12 * streakClose)
			streaks.alpha(streakOn > 0.02 and 1 - 0.5 * streakOn * flick or 1)
			if style.legend then streaks.color(rainbow(t)) end
		end)
		folder.Destroying:Connect(function() pcall(RunService.UnbindFromRenderStep, RunService, bindName) end)
	end

	-- the signature effects of this cue
	local ctx = { accent = accent, feet = feet, tip = tip, pk = pk, lite = lite, rnd = Random.new(),
		backDir = (-o.dir).Unit, onBolt = function() S.shake = math.max(S.shake, 0.08) end }
	local sigs = {}
	for _, s in (o.props and el.sig) or {} do -- signature props only on request: they stood round the player
		local make = SIG[s[1]]
		if make then
			local ok, fx = pcall(make, ctx, s, folder)
			if ok and fx then sigs[#sigs + 1] = fx end
		end
	end

	function S.Update(u, lift) -- u = ShotPose.Progress, lift = the visual jump height
		lift = lift or 0
		local t = os.clock()
		local light = smooth(seg(u, 0, 0.25))
		local air = smooth(seg(u, 0.12, 0.2)) * (1 - smooth(seg(u, 0.55, 0.62)))
		local burn = smooth(seg(u, 0.55, 0.95))
		local col = accent
		if style.legend then -- Legend: the whole aura cycles through the rainbow
			col = rainbow(t)
			hot = col:Lerp(WHITE, 0.5)
			ring.Color, shell.Color, coreHalo.Color, key.Color = col, col, col, col
			if funnel then funnel.color(col) end
			if crystal then crystal.color(col) end
			for i, h in helices do h.color(i == 1 and col or hot) end
		end
		if hl then
			hl.FillColor, hl.OutlineColor = col, hot
			hl.FillTransparency = 1 - (0.25 + 0.25 * burn * amp + 0.3 * smooth(seg(u, 0.2, 0.28)) * (1 - smooth(seg(u, 0.32, 0.4)))) * light
			hl.OutlineTransparency = 1 - light
		end
		ring.Size = ringBase * (0.05 + 0.95 * light + 0.3 * burn) * (1 + 0.05 * math.sin(t * 14))
		ring.CFrame = CFrame.new(feet + V(0, 0.06, 0)) * CFrame.Angles(0, t * (1.5 + 5 * burn) + (S.ringSpin or 0), 0) * (ringIsMesh and CFrame.identity or CFrame.Angles(0, 0, math.pi / 2))
		local cf = o.root and o.root.CFrame or CFrame.new(feet + V(0, 3 + lift, 0)) -- the root itself jumps now
		local whirl = smooth(seg(u, 0.16, 0.22)) * (1 - smooth(seg(u, 0.54, 0.62)))
		S.ringSpin = (S.ringSpin or 0) + whirl * 0.35 -- the floor rune spins up with the player
		for i, h in helices do -- the double helix screws round the body, the second one the other way and wider
			local dirn = i == 1 and 1 or -1
			h.set(CFrame.new(cf.Position) * CFrame.Angles(0, dirn * t * 11, 0), (0.5 + 0.12 * i) * (0.75 + 0.25 * whirl))
			h.alpha(1 - whirl * (i == 1 and 0.9 or 0.6))
		end
		if funnel then -- the tornado stands on the floor and reaches up to the flipping body
			local h = math.max(2, cf.Position.Y - feet.Y + 1.5)
			local sc = math.clamp(h / 8, 0.45, 1.3) * (0.8 + 0.2 * amp)
			funnel.set(CFrame.new(cf.Position.X, feet.Y + 4 * sc, cf.Position.Z) * CFrame.Angles(0, -t * 9, 0), sc)
			funnel.alpha(1 - 0.42 * whirl * (0.5 + 0.5 * amp))
		end
		body.CFrame = cf
		stage.CFrame = CFrame.new(cf.Position + V(0, 24, 0))
		spot.Brightness = (1.2 + 1.6 * air + 2.4 * burn) * light
		spot.Color = col:Lerp(WHITE, 0.6)
		rimPart.CFrame = CFrame.new(cf.Position - o.dir * 3.2 + V(0, 1.5, 0))
		rim.Brightness = (1 + 3 * air + 4 * burn) * light * (0.7 + 0.3 * amp)
		rim.Color = col
		trail.Enabled = air > 0.05
		flames.Rate = (8 + 30 * air + 60 * burn) * amp * (1 + k) * pk
		sparks.Rate = (10 + 25 * light + 30 * burn) * amp * pk
		element.Rate = (12 + 30 * light + 50 * burn + 40 * air) * (0.6 + 0.8 * k) * pk
		key.Brightness = (1.5 + 2 * light + 3 * burn) * (0.6 + 0.4 * amp)
		shell.Size = V(1, 1, 1) * (5.6 + 1.2 * burn + 0.25 * math.sin(t * 8))
		shell.CFrame = cf * CFrame.Angles(0, t * 2, 0)
		shell.Transparency = 1 -- (the shell would veil the player)
		local grow = smooth(seg(u, 0.80, 0.99))
		core.Size = V(1, 1, 1) * (0.2 + (1.1 + 0.6 * k) * grow) * (1 + 0.12 * math.sin(t * 40) * grow)
		core.CFrame = CFrame.new(tip)
		core.Color = col:Lerp(WHITE, 0.4 + 0.6 * grow)
		core.Transparency = grow > 0 and 0.05 or 1
		coreLight.Brightness = 6 * grow
		coreHalo.Size = core.Size * (2.2 + 0.3 * math.sin(t * 25))
		coreHalo.CFrame = CFrame.new(tip) * CFrame.Angles(t * 3, t * 2, 0)
		coreHalo.Transparency = 1 - 0.8 * grow
		if crystal then
			crystal.set(CFrame.new(tip) * CFrame.Angles(t * 4, t * 6, t * 3), (0.15 + (0.55 + 0.3 * k) * grow) * (1 + 0.1 * math.sin(t * 40) * grow))
			crystal.alpha(grow > 0.01 and 0.05 or 1)
		end
		for _, fx in sigs do pcall(fx.update, u, t, cf, air, burn, whirl) end
		-- implosion while the core grows
		local pull = smooth(seg(u, 0.80, 0.86)) * (1 - smooth(seg(u, 0.98, 1)))
		implode.Rate = (40 + 120 * k) * pull * pk
		streakOn = math.max(whirl * (0.5 + 0.5 * k), smooth(seg(u, 0.84, 0.97)))
		streakClose = smooth(seg(u, 0.84, 0.99))
		S.shake = math.max(S.shake * 0.85, ((air > 0.5 and 0.03 or 0) + 0.07 * burn * (u > 0.9 and 0.4 or 1)) * (0.5 + 0.5 * amp) + (style.legend and 0.05 * burn or 0))
	end

	function S.Release() -- the cue hits: the core explodes
		if S.released then return end
		S.released = true
		flames.Rate, sparks.Rate, element.Rate, implode.Rate = 0, 0, 0, 0
		if streaks then streaks.p:Destroy(); streaks = nil end
		trail.Enabled = false
		sparks.Speed = NumberRange.new(20, 40)
		sparks.Parent = core
		sparks.Shape = Enum.ParticleEmitterShape.Sphere
		sparks:Emit(math.floor((50 + 80 * k) * pk))
		element.Parent = core
		element.Speed = NumberRange.new(14, 30)
		element.SpreadAngle = Vector2.new(180, 180)
		element:Emit(math.floor((30 + 90 * k) * pk))
		for _, fx in sigs do pcall(fx.release) end
		local col = style.legend and rainbow(os.clock()) or hot
		local blast = part(folder, V(1, 1, 1), col, Enum.PartType.Ball)
		blast.CFrame = CFrame.new(tip)
		tween(blast, 0.35, { Size = V(1, 1, 1) * (10 + 10 * k), Transparency = 1 }, Enum.EasingStyle.Quart)
		-- the Blender starburst: long spikes shoot out of the tip and a second, white one spins inside it
		A.Pop("ShotBurst", col, CFrame.new(tip) * CFrame.Angles(math.random() * 6, math.random() * 6, 0), 0.3, 2.6 + 2.4 * k, 0.45, 1.2)
		A.Pop("ShotBurst", WHITE, CFrame.new(tip) * CFrame.Angles(math.random() * 6, 0, math.random() * 6), 0.2, 1.4 + 1.2 * k, 0.3, -2)
		for w = 1, 1 do
			task.delay((w - 1) * 0.12, function()
				if not folder.Parent then return end
				local wave = part(folder, V(1, 1, 1), style.legend and rainbow(w / 3) or accent, Enum.PartType.Ball, Enum.Material.ForceField)
				wave.CFrame = CFrame.new(tip)
				tween(wave, 0.6, { Size = V(1, 1, 1) * (24 + 10 * w + 14 * k), Transparency = 1 })
			end)
		end
		core.Transparency, coreHalo.Transparency, coreLight.Brightness = 1, 1, 0
		coreLight.Parent = blast
		coreLight.Brightness, coreLight.Range = 10, 24
		tween(coreLight, 0.5, { Brightness = 0 })
		tween(ring, 0.5, { Size = ringBase * 2.2, Transparency = 1 })
		tween(shell, 0.4, { Size = V(12, 12, 12), Transparency = 1 })
		for _, h in helices do -- the helices fly apart
			local h0 = h
			tween(h0.p, 0.35, { Size = h0.p.Size * 1.8, Transparency = 1 })
		end
		if funnel then tween(funnel.p, 0.3, { Transparency = 1 }) end
		if crystal then crystal.alpha(1) end
		tween(key, 0.6, { Brightness = 0 })
		spot.Brightness = 7 -- the strike flashes the stage light, then it dims
		tween(spot, 0.9, { Brightness = 0 })
		tween(rim, 0.6, { Brightness = 0 })
		if hl then tween(hl, 0.7, { FillTransparency = 1, OutlineTransparency = 1 }) end
		local t0 = os.clock()
		local conn
		conn = RunService.Heartbeat:Connect(function()
			if os.clock() - t0 > (style.legend and 2.2 or 1.4) or not folder.Parent then conn:Disconnect(); S.Stop() end
		end)
	end

	function S.Stop()
		if folder.Parent then folder:Destroy() end
	end

	return S
end

-- ===== Body trails: every cue its own kind of trace behind the hands and the feet (the shooter's shot) =====
local TRAIL_OF = {
	wood = "ribbon", ivory = "ribbon", pearl = "ribbon", copper = "ribbon", leaf = "petal", gildleaf = "gold", gold = "gold",
	ember = "flame", magma = "flame", inferno = "flame", ruby = "flame", sun = "flame", dragon = "flame",
	crystal = "ice", glacier = "ice", frost = "ice",
	thunder = "lightning", storm = "lightning", zenith = "lightning",
	circuit = "glitch", prism = "glitch",
	ash = "shadow", obsidian = "shadow", night = "shadow", shadow = "shadow",
	nebula = "star", celestial = "star", cosmic = "star", vortex = "star", legend = "rainbow",
}
local function seq(a, b) return NumberSequence.new(a, b) end
local TRAIL_KIND = {
	-- life (s), width (start/end), glow, colours (from the cue colour), particles
	ribbon = function(c) return { life = .45, w = { 1, 0 }, glow = .6, col = ColorSequence.new(c:Lerp(WHITE, .6), c), tr = seq(.15, 1) } end,
	petal = function(c) return { life = .6, w = { 1, .2 }, glow = .4, col = ColorSequence.new(rgb(190, 255, 150), rgb(80, 200, 90)), tr = seq(.2, 1),
		pt = { Texture = TEX.spark, Color = ColorSequence.new(rgb(150, 230, 110)), Rate = 10, Size = seq(.35, 0), Life = .9, Speed = 1.5 } } end,
	gold = function(c) return { life = .5, w = { 1.2, 0 }, glow = .9, col = ColorSequence.new(rgb(255, 245, 190), rgb(255, 190, 40)), tr = seq(.05, 1),
		pt = { Texture = TEX.spark, Color = ColorSequence.new(rgb(255, 220, 90)), Rate = 24, Size = seq(.3, 0), Life = .7, Speed = 2, Accel = V(0, -8, 0) } } end,
	flame = function(c) return { life = .32, w = { 1.5, .3 }, glow = 1, col = ColorSequence.new(rgb(255, 240, 160), c:Lerp(rgb(255, 80, 20), .5)), tr = seq(0, 1),
		pt = { Texture = TEX.fire, Color = ColorSequence.new(rgb(255, 200, 80), c), Rate = 26, Size = seq(.7, 0), Life = .45, Speed = 2, Accel = V(0, 6, 0) } } end,
	ice = function(c) return { life = .7, w = { .8, .8 }, glow = .8, col = ColorSequence.new(WHITE, rgb(150, 225, 255)), tr = seq(.1, 1),
		pt = { Texture = TEX.spark, Color = ColorSequence.new(WHITE, rgb(170, 235, 255)), Rate = 18, Size = seq(.3, .05), Life = 1, Speed = .6, Accel = V(0, -3, 0) } } end,
	lightning = function(c) return { life = .2, w = { 1.4, .2 }, glow = 1, col = ColorSequence.new(WHITE, rgb(255, 245, 140)), tr = seq(0, .9), flicker = true,
		pt = { Texture = TEX.spark, Color = ColorSequence.new(WHITE, rgb(255, 240, 120)), Rate = 30, Size = seq(.25, 0), Life = .2, Speed = 9 } } end,
	glitch = function(c) return { life = .3, w = { 1, 1 }, glow = 1, col = ColorSequence.new(rgb(0, 255, 255), rgb(255, 0, 200)), tr = seq(.05, .8), glitch = true } end,
	shadow = function(c) return { life = .65, w = { 1.6, .4 }, glow = 0, col = ColorSequence.new(rgb(60, 20, 90), rgb(10, 5, 20)), tr = seq(.1, 1),
		pt = { Texture = TEX.smoke, Color = ColorSequence.new(rgb(70, 30, 110), rgb(10, 5, 20)), Rate = 16, Size = seq(.8, 1.6), Life = .8, Speed = .5, Light = 0 } } end,
	star = function(c) return { life = .8, w = { .9, 0 }, glow = 1, col = ColorSequence.new(c:Lerp(WHITE, .5), rgb(90, 60, 200)), tr = seq(.05, 1),
		pt = { Texture = TEX.spark, Color = ColorSequence.new(WHITE, c:Lerp(WHITE, .5)), Rate = 20, Size = seq(.35, 0), Life = 1.2, Speed = .3 } } end,
	rainbow = function(c) return { life = .6, w = { 1.3, 0 }, glow = 1, col = RAINBOW, tr = seq(0, 1), rainbow = true,
		pt = { Texture = TEX.spark, Color = RAINBOW, Rate = 24, Size = seq(.35, 0), Life = .8, Speed = 1.5 } } end,
}
-- returns { update(u, t, visible), stop() }
function A.BodyTrails(char, style, accent)
	local kind = TRAIL_OF[style.el] or "ribbon"
	local K = TRAIL_KIND[kind](accent or WHITE)
	local made = {}
	local trails, emitters = {}, {}
	local function on(partName, h, hands)
		local p = char:FindFirstChild(partName)
		if not (p and p:IsA("BasePart")) then return end
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Name, a1.Name = "ShotTrail0", "ShotTrail1"
		local y = p.Size.Y > 1.5 and -p.Size.Y / 2 + .35 or 0 -- R6 limbs: at the hand / foot end
		a0.Position, a1.Position = V(0, y + h, 0), V(0, y - h, 0)
		a0.Parent, a1.Parent = p, p
		local tr = Instance.new("Trail")
		tr.Attachment0, tr.Attachment1 = a0, a1
		tr.Lifetime, tr.LightEmission, tr.FaceCamera = K.life * 1.7, K.glow, true -- long, wide comet tails
		tr.WidthScale = seq(K.w[1], K.w[2])
		tr.Color, tr.Transparency = K.col, K.tr
		tr.MinLength = .05
		tr.Enabled = false
		tr.Parent = p
		made[#made + 1] = a0; made[#made + 1] = a1; made[#made + 1] = tr
		trails[#trails + 1] = tr
		if hands and K.pt then
			local pt = K.pt
			local e = Instance.new("ParticleEmitter")
			e.Texture, e.Color, e.Size, e.Rate = pt.Texture, pt.Color, pt.Size, 0
			e.Lifetime, e.Speed = NumberRange.new(pt.Life * .7, pt.Life), NumberRange.new(pt.Speed * .5, pt.Speed)
			e.SpreadAngle, e.LightEmission, e.Acceleration = Vector2.new(180, 180), pt.Light or 1, pt.Accel or V(0, 0, 0)
			e.Transparency = seq(.1, 1)
			e.Parent = a0
			made[#made + 1] = e
			emitters[#emitters + 1] = { e = e, rate = pt.Rate }
		end
	end
	local R15 = char:FindFirstChild("RightHand") ~= nil
	if R15 then
		on("RightHand", .5, true); on("LeftHand", .5, true); on("RightFoot", .42, false); on("LeftFoot", .42, false)
	else
		on("Right Arm", .55, true); on("Left Arm", .55, true); on("Right Leg", .5, false); on("Left Leg", .5, false)
	end
	local R = {}
	function R.update(u, t, visible)
		local live = visible and u > .1
		local flick = not K.flicker or math.noise(t * 23, 1.7) > -.25
		for i, tr in trails do
			tr.Enabled = live and flick
			if K.glitch then -- hard RGB jumps and stepped widths
				local s = math.floor(t * 14 + i) % 3
				tr.Color = s == 0 and ColorSequence.new(rgb(0, 255, 255)) or s == 1 and ColorSequence.new(rgb(255, 0, 200)) or ColorSequence.new(WHITE)
				tr.WidthScale = seq(.5 + s * .4, .5 + s * .4)
			end
		end
		for _, E in emitters do E.e.Rate = live and E.rate or 0 end
	end
	function R.stop()
		for _, tr in trails do tr.Enabled = false end
		for _, E in emitters do E.e.Rate = 0 end
		local list = made
		made = {}
		task.delay(1.2, function() for _, x in list do if x.Parent then x:Destroy() end end end)
	end
	return R
end

-- ===== Nothing between the camera and the player (the shooter's shot) =====
-- Every effect created during the shot that stands on the line from the camera to
-- the player is hidden (LocalTransparencyModifier) while it is there. Returns stop().
function A.Occlude(ignore)
	local Players = game:GetService("Players")
	local me = Players.LocalPlayer and Players.LocalPlayer.Character
	local roots = {}
	local hidden = {}
	local function add(x)
		if x == me or (ignore and ignore[x]) then return end
		if x:IsA("Terrain") or x:IsA("Camera") then return end
		roots[x] = true
	end
	for _, x in workspace:GetChildren() do
		if x.Name == "ShotMoveFx" or x.Name == "ShotAura" then add(x) end
	end
	-- (the other players are already switched off by the void of the own shot)
	local conn = workspace.ChildAdded:Connect(add)
	local name = "ShotOcclude" .. tostring(math.random(1, 1e9))
	local function test(p, e, dir, len)
		local s = p.Size.Magnitude
		if s > 40 then return false end -- the void, the floor, the hall: never
		local c = p.Position
		local t = (c - e):Dot(dir)
		if t <= .3 or t >= len - 1.2 then return false end
		return (e + dir * t - c).Magnitude < math.min(s * .5, 8) + .8
	end
	RunService:BindToRenderStep(name, Enum.RenderPriority.Camera.Value + 1, function()
		local f = A.Focus
		local cam = workspace.CurrentCamera
		if not (f and cam) then return end
		local e = cam.CFrame.Position
		local seg = f - e
		local len = seg.Magnitude
		if len < 1 then return end
		local dir = seg / len
		for x in roots do
			if not x.Parent then roots[x] = nil; continue end
			local list = x:IsA("BasePart") and { x } or x:GetDescendants()
			for _, p in list do
				if p:IsA("BasePart") then
					local block = test(p, e, dir, len)
					if block and not hidden[p] then
						hidden[p] = true
						p.LocalTransparencyModifier = 1
					elseif not block and hidden[p] then
						hidden[p] = nil
						p.LocalTransparencyModifier = 0
					end
				end
			end
		end
	end)
	return function()
		conn:Disconnect()
		pcall(RunService.UnbindFromRenderStep, RunService, name)
		for p in hidden do if p.Parent then p.LocalTransparencyModifier = 0 end end
		hidden = {}
	end
end


return A
