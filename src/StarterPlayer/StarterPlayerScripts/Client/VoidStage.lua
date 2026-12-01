-- v26 throw cinematic in a black void (client only, visual only: the server already decided the result).
--   VoidStage.Play(res, ctx, opts)   the player throws the parts onto a podium (only the player, the podium and the parts
--                                    are lit; everything else is pure black) -> the podium spins up with a rarity aura ->
--                                    flash, the car bursts out at the lens -> void road: white lane lines only, the car
--                                    weaves lane to lane trailing its rarity aura. Returns with the screen black and the
--                                    void Lighting still held (the reveal card shows over black next).
--   VoidStage.Teardown(ctx, camBack) destroys the stage, restores every Lighting property / child it touched and the FOV,
--                                    and puts the camera back to camBack if it is still in the void. Safe to call at any
--                                    time and more than once (every exit path of TrapFx calls it).
-- ctx is TrapFx's cinematic context: ctx.aborted (the player got wrecked) stops every loop on the next frame.
-- Highlights: at most 2 at once (player + parts, then player + car, then the car alone).
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CarConfig = require(Shared:WaitForChild("CarConfig"))
local PartConfig = require(Shared:WaitForChild("PartConfig"))
local VehicleFactory = require(Shared:WaitForChild("VehicleFactory"))
local PartVisual = require(Shared:WaitForChild("PartVisual"))
local Cine = require(script.Parent:WaitForChild("CineFx"))
local Perf = require(script.Parent:WaitForChild("Perf"))
local CarPreload = require(script.Parent:WaitForChild("CarPreload"))

-- camera zoom kicks respect the "FOV effects" setting
local function zoom(fov, t, style)
	local ok, opt = pcall(function()
		return game:GetService("Players").LocalPlayer:GetAttribute("Opt_fov")
	end)
	if ok and opt == false then
		fov = math.clamp(fov, 66, 80)
	end
	Cine.Zoom(fov, t, style)
end

local VS = {}

local C = Color3.fromRGB
local BLACK = Color3.new(0, 0, 0)
local WHITE = Color3.new(1, 1, 1)
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"

-- far above the plaza (z < EntryZ): the zone mood (WorldFx) and the weather (ZoneFx) follow the camera's z and stay calm
local ORIGIN = Vector3.new(0, 3000, -128) -- above the hub: traffic pools of the nearest roads stay loaded
local ACTOR = ORIGIN + Vector3.new(-9, 0, 0) -- the player's feet; faces +X, towards the podium
local PODIUM = ORIGIN + Vector3.new(6, 0, 0) -- centre of the podium foot, on the stage floor
local POD_R = 5.5
local POD_TOP = 1.6 -- top of the podium plate above the floor
local LAND_R = 3.3 -- the parts land on this ring of the podium top
local PART_SCALE = 0.55
local LANE_W = 12

-- per rarity: c1 / c2 aura colours, swirl particles per second, rings per second, beams to the parts, lightning
-- bolts, sun rays, trail strength
local AURA = {
	Common = { c1 = C(190, 196, 206), c2 = C(245, 246, 250), swirl = 14, rings = 0.8, beams = 0, bolts = 0, rays = 0, arms = 2 },
	Uncommon = { c1 = C(76, 201, 128), c2 = C(200, 255, 215), swirl = 26, rings = 1.2, beams = 3, bolts = 0, rays = 0, arms = 2 },
	Rare = { c1 = C(72, 152, 255), c2 = C(170, 225, 255), swirl = 46, rings = 1.6, beams = 5, bolts = 0, rays = 0, arms = 3 },
	Epic = { c1 = C(255, 77, 109), c2 = C(255, 140, 230), swirl = 60, rings = 2, beams = 6, bolts = 3, rays = 0, arms = 3 },
	Legendary = { c1 = C(255, 176, 32), c2 = C(255, 240, 170), swirl = 80, rings = 2.5, beams = 8, bolts = 4, rays = 10, arms = 4, flames = true },
	-- v27: the strongest aura; prism = its colours rotate through the rainbow (prismAt) while it charges / drives
	Mythic = { c1 = C(200, 80, 255), c2 = C(140, 230, 255), swirl = 100, rings = 3, beams = 10, bolts = 5, rays = 14, arms = 5, flames = true, prism = true },
}
-- rotating rainbow pair for prism auras: c1 = the hue now, c2 = a third of the wheel further, lighter
local function prismAt(now)
	local h = (now * 0.35) % 1
	return Color3.fromHSV(h, 0.75, 1), Color3.fromHSV((h + 0.33) % 1, 0.45, 1)
end
local QUALITY = { HIGH = 1, MED = 0.7, LOW = 0.4 }
local PART_CAP = { HIGH = 12, MED = 8, LOW = 5 }

-- the void look. FogEnd keeps the far lane lines fading out; the black room below hides the sky in any case.
local LIGHT = {
	Ambient = BLACK,
	OutdoorAmbient = BLACK,
	Brightness = 0,
	ClockTime = 0,
	ExposureCompensation = 0,
	EnvironmentDiffuseScale = 0,
	EnvironmentSpecularScale = 0,
	ColorShift_Top = BLACK,
	ColorShift_Bottom = BLACK,
	FogColor = BLACK,
	FogStart = 160,
	FogEnd = 650,
}
-- post effects left running: the cinematic ones (CineFx, the reveal card) and the bloom (it makes the aura glow)
local KEEP_FX = { CineCC = true, CineBlur = true, RevealBlur = true }

-- throw pose keyframes: joint -> rotation (x, y, z) in the joint's parent part space (character faces -Z there)
-- overhand throw: rs goes -2.5 (behind the head) -> -4.3 (release) -> -5.3 (follow-through); "proud" is its rest
-- angle minus a full turn, so after the last throw the arm finishes the swing instead of rewinding over the head
local POSE = {
	idle = {},
	windup = { rs = { -2.5, 0, 0.15 }, re = { 1.5, 0, 0 }, ls = { 1.3, 0, -0.2 }, le = { 0.6, 0, 0 }, waist = { 0.06, -0.55, 0 }, neck = { 0, 0.35, 0 } },
	release = { rs = { -4.3, 0, 0 }, re = { 0.3, 0, 0 }, ls = { 0.5, 0, -0.1 }, le = { 0.3, 0, 0 }, waist = { -0.16, 0.3, 0 }, neck = { 0.08, -0.15, 0 } },
	follow = { rs = { -5.3, 0, -0.15 }, re = { 0.2, 0, 0 }, ls = { 0.2, 0, 0 }, le = { 0.2, 0, 0 }, waist = { -0.24, 0.45, 0 }, neck = { 0.12, -0.25, 0 } },
	proud = { rs = { 0.2 - 2 * math.pi, 0, 0.12 }, ls = { 0.2, 0, -0.12 }, waist = { 0.04, 0, 0 }, neck = { -0.12, 0, 0 } },
}
local JOINTS = {
	rs = { "RightShoulder", "Right Shoulder" },
	re = { "RightElbow" },
	ls = { "LeftShoulder", "Left Shoulder" },
	le = { "LeftElbow" },
	waist = { "Waist", "RootJoint" },
	neck = { "Neck" },
}
local ZERO3 = { 0, 0, 0 }

-- ---------------------------------------------------------------- helpers
local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do
		o[k] = v
	end
	if parent then
		o.Parent = parent
	end
	return o
end

local function block(props, parent)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		p[k] = v
	end
	p.Parent = parent
	return p
end

local function anchor(cf, parent)
	return block({ Name = "Anchor", Transparency = 1, Size = Vector3.one, CFrame = cf }, parent)
end

local function att(parent, pos)
	return new("Attachment", { Position = pos or Vector3.zero }, parent)
end

local function emitter(parent, o)
	local life = o.life or 0.6
	local speed = o.speed or 10
	return new("ParticleEmitter", {
		Texture = o.texture or SPARK,
		Color = ColorSequence.new(o.c1, o.c2 or o.c1),
		LightEmission = o.light or 1,
		LightInfluence = 0,
		Size = NumberSequence.new(o.s1 or 0.6, o.s2 or 0),
		Transparency = NumberSequence.new(o.t1 or 0, 1),
		Lifetime = NumberRange.new(life, life * 1.5),
		Speed = NumberRange.new(speed, speed * 1.6),
		SpreadAngle = o.spread or Vector2.new(180, 180),
		Acceleration = o.acc or Vector3.zero,
		Drag = o.drag or 2,
		Rate = o.rate or 0,
		LockedToPart = false,
		EmissionDirection = o.dir or Enum.NormalId.Top,
		ZOffset = 1,
	}, parent)
end

local function beam(a0, a1, color, width, parent, o)
	o = o or {}
	return new("Beam", {
		Attachment0 = a0,
		Attachment1 = a1,
		Color = ColorSequence.new(color, o.c2 or color),
		Width0 = width,
		Width1 = o.w1 or width,
		LightEmission = 1,
		LightInfluence = 0,
		Brightness = o.bright or 2,
		FaceCamera = true,
		Segments = 1,
		Transparency = NumberSequence.new(o.t0 or 0.1, o.t1 or o.t0 or 0.1),
	}, parent)
end

local function faceCF(pos, dir)
	return CFrame.new(pos) * CFrame.Angles(0, math.atan2(-dir.Z, dir.X), 0)
end

local function smooth(a)
	a = math.clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

-- point at polar angle `ang` (radians, CFrame.Angles(0, ang, 0) convention) and radius r around the podium axis
local function onPodium(ang, r, h)
	return PODIUM + Vector3.new(r * math.cos(ang), h, -r * math.sin(ang))
end

-- jagged lightning: a chain of beams between attachments in `holder` (a part); set() takes holder-local points
local function bolt(holder, color, segs, width)
	local atts, beams = {}, {}
	for i = 1, segs + 1 do
		atts[i] = att(holder)
	end
	for i = 1, segs do
		beams[i] = beam(atts[i], atts[i + 1], color, width, holder, { c2 = WHITE, bright = 3, t0 = 0 })
		beams[i].Enabled = false
	end
	local b = { on = false }
	function b.set(p0, p1, jitter)
		local d = p1 - p0
		if d.Magnitude < 0.01 then
			d = Vector3.new(0, 0.01, 0)
		end
		local s1 = d:Cross(Vector3.yAxis)
		s1 = s1.Magnitude > 1e-3 and s1.Unit or Vector3.xAxis
		local s2 = d:Cross(s1).Unit
		for i = 1, segs + 1 do
			local a = (i - 1) / segs
			local off = Vector3.zero
			if i > 1 and i <= segs then
				off = (s1 * (math.random() * 2 - 1) + s2 * (math.random() * 2 - 1)) * jitter
			end
			atts[i].Position = p0 + d * a + off
		end
	end
	function b.show(on)
		if b.on ~= on then
			b.on = on
			for _, bm in ipairs(beams) do
				bm.Enabled = on
			end
		end
	end
	return b
end

-- ---------------------------------------------------------------- Lighting hold / release
local function stash(h, c)
	if h.released or h.parent[c] or h.enabled[c] ~= nil then
		return
	end
	if c:IsA("Atmosphere") then
		-- an Atmosphere overrides the classic fog: out of Lighting while the void is up
		h.parent[c] = c.Parent
		c.Parent = nil
	elseif c:IsA("Sky") then
		if not h.sky[c] then
			h.sky[c] = { c.StarCount, c.CelestialBodiesShown }
			c.StarCount = 0
			c.CelestialBodiesShown = false
		end
	elseif (c:IsA("ColorCorrectionEffect") or c:IsA("SunRaysEffect") or c:IsA("DepthOfFieldEffect")) and not KEEP_FX[c.Name] then
		h.enabled[c] = c.Enabled
		c.Enabled = false
		-- someone (Perf's quality step) switching it back on: that becomes the value to restore, the void stays clean
		table.insert(
			h.conns,
			c:GetPropertyChangedSignal("Enabled"):Connect(function()
				if not h.released and c.Enabled then
					h.enabled[c] = true
					c.Enabled = false
				end
			end)
		)
	end
end

local function holdLighting(st)
	local h = { props = {}, parent = {}, enabled = {}, sky = {}, conns = {} }
	st.light = h
	for k in pairs(LIGHT) do
		local ok, v = pcall(function()
			return Lighting[k]
		end)
		if ok then
			h.props[k] = v
		end
	end
	Lighting:SetAttribute("VoidHold", true) -- WorldFx pauses its zone-mood writes meanwhile
	for k, v in pairs(LIGHT) do
		if h.props[k] ~= nil then
			pcall(function()
				Lighting[k] = v
			end)
		end
	end
	-- another writer (or a server change) on a held property: keep its value for the restore, keep the void
	-- (compares values instead of a "setting" flag: with deferred signals our own writes arrive here later)
	table.insert(
		h.conns,
		Lighting.Changed:Connect(function(k)
			local want = LIGHT[k]
			if h.released or want == nil or h.props[k] == nil then
				return
			end
			local cur = Lighting[k]
			if cur ~= want then
				h.props[k] = cur
				Lighting[k] = want
			end
		end)
	)
	for _, c in ipairs(Lighting:GetChildren()) do
		stash(h, c)
	end
	table.insert(
		h.conns,
		Lighting.ChildAdded:Connect(function(c)
			task.defer(stash, h, c) -- reparenting inside ChildAdded itself is refused
		end)
	)
	local clouds = Workspace.Terrain:FindFirstChildOfClass("Clouds")
	if clouds then
		h.enabled[clouds] = clouds.Enabled
		clouds.Enabled = false
	end
end

local function releaseLighting(st)
	local h = st.light
	if not h then
		return
	end
	st.light = nil
	h.released = true
	for _, c in ipairs(h.conns) do
		c:Disconnect()
	end
	for k, v in pairs(h.props) do
		pcall(function()
			Lighting[k] = v
		end)
	end
	for inst, p in pairs(h.parent) do
		pcall(function()
			inst.Parent = p
		end)
	end
	for inst, v in pairs(h.enabled) do
		pcall(function()
			inst.Enabled = v
		end)
	end
	for inst, s in pairs(h.sky) do
		pcall(function()
			inst.StarCount = s[1]
			inst.CelestialBodiesShown = s[2]
		end)
	end
	pcall(function()
		Lighting:SetAttribute("VoidHold", nil)
	end)
	if Perf.ApplyLighting then
		pcall(Perf.ApplyLighting) -- a quality change during the void must win over the restored snapshot
	end
end

-- ---------------------------------------------------------------- builders
-- a black box around the stage and the road: whatever the sky does, the background stays pure black
local function buildRoom(parent)
	local m = new("Model", { Name = "Room" }, parent)
	local c = ORIGIN + Vector3.new(300, 150, 0)
	local S = Vector3.new(2000, 900, 1400)
	local faces = {
		{ Vector3.new(0, -S.Y / 2, 0), Vector3.new(S.X, 4, S.Z) },
		{ Vector3.new(0, S.Y / 2, 0), Vector3.new(S.X, 4, S.Z) },
		{ Vector3.new(-S.X / 2, 0, 0), Vector3.new(4, S.Y, S.Z) },
		{ Vector3.new(S.X / 2, 0, 0), Vector3.new(4, S.Y, S.Z) },
		{ Vector3.new(0, 0, -S.Z / 2), Vector3.new(S.X, S.Y, 4) },
		{ Vector3.new(0, 0, S.Z / 2), Vector3.new(S.X, S.Y, 4) },
	}
	for _, f in ipairs(faces) do
		block({ Name = "Void", Size = f[2], CFrame = CFrame.new(c + f[1]), Color = BLACK, Material = Enum.Material.SmoothPlastic }, m)
	end
	return m
end

-- metal-rim podium; returns the model and its spinning parts with their offsets (the foot stays put)
local function buildPodium(parent, rc)
	local m = new("Model", { Name = "Podium" }, parent)
	local up = CFrame.Angles(0, 0, math.pi / 2) -- cylinder axis X -> Y
	local base = CFrame.new(PODIUM)
	local function cyl(name, y0, y1, d, color, mat)
		return block({
			Name = name,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(y1 - y0, d, d),
			CFrame = base * CFrame.new(0, (y0 + y1) / 2, 0) * up,
			Color = color,
			Material = mat,
		}, m)
	end
	-- stacked discs, every top face at its own height and every side at its own radius (no shared faces)
	cyl("Foot", 0, 0.5, POD_R * 2 + 1.4, C(24, 25, 29), Enum.Material.Metal)
	local spin = {}
	table.insert(spin, cyl("Body", 0.5, 1.3, POD_R * 2, C(44, 46, 53), Enum.Material.DiamondPlate))
	table.insert(spin, cyl("Rim", 1.1, 1.45, POD_R * 2 + 0.3, C(196, 202, 212), Enum.Material.Metal))
	table.insert(spin, cyl("Glow", 1.4, 1.53, POD_R * 2 - 0.4, rc, Enum.Material.Neon))
	table.insert(spin, cyl("Plate", 1.45, POD_TOP, POD_R * 2 - 1.2, C(30, 31, 36), Enum.Material.Metal))
	-- spokes on the plate: they show the spin
	for i = 0, 5 do
		local a = i * math.pi / 3
		table.insert(
			spin,
			block({
				Name = "Spoke",
				Size = Vector3.new(1.8, 0.1, 0.32),
				CFrame = CFrame.new(onPodium(a, POD_R - 2.2, POD_TOP + 0.05)) * CFrame.Angles(0, a, 0),
				Color = rc,
				Material = Enum.Material.Neon,
			}, m)
		)
	end
	local pod = { model = m, ang = 0, w = 0.5, parts = {} }
	for _, p in ipairs(spin) do
		table.insert(pod.parts, { p, base:ToObjectSpace(p.CFrame) })
	end
	function pod.step(dt)
		pod.ang = pod.ang + pod.w * dt
		local cf = base * CFrame.Angles(0, pod.ang, 0)
		for _, e in ipairs(pod.parts) do
			e[1].CFrame = cf * e[2]
		end
	end
	return pod
end

-- the dark floor under the stage (a faint pool where the key light falls) + the stage lights
local function buildStageLights(parent, rc)
	block({
		Name = "Floor",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1, 90, 90),
		CFrame = CFrame.new(ORIGIN - Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		Color = C(9, 9, 11),
		Material = Enum.Material.SmoothPlastic,
	}, parent)
	local key = anchor(CFrame.lookAt(ACTOR + Vector3.new(7, 11, 9), ACTOR + Vector3.new(0, 2.5, 0)), parent)
	new("SpotLight", { Brightness = 4, Range = 26, Angle = 55, Color = C(255, 244, 228), Shadows = true, Face = Enum.NormalId.Front }, key)
	local rim = anchor(CFrame.new(ACTOR + Vector3.new(-4, 6, -4)), parent)
	new("PointLight", { Brightness = 3, Range = 12, Color = rc }, rim)
	local top = anchor(CFrame.lookAt(PODIUM + Vector3.new(0, 10, 0.01), PODIUM), parent)
	new("SpotLight", { Brightness = 3, Range = 18, Angle = 60, Color = WHITE, Face = Enum.NormalId.Front }, top)
	local glowA = anchor(CFrame.new(PODIUM + Vector3.new(0, POD_TOP + 2.5, 0)), parent)
	local glow = new("PointLight", { Brightness = 0.6, Range = 10, Color = rc }, glowA)
	return glow
end

-- a pose-able clone of the local character (nil when there is none: the parts then come from off-stage)
local function buildActor(parent, rc)
	local char = Players.LocalPlayer.Character
	local hum0 = char and char:FindFirstChildOfClass("Humanoid")
	if not (char and hum0 and char:FindFirstChild("HumanoidRootPart")) or hum0.Health <= 0 then
		return nil
	end
	local was = char.Archivable
	char.Archivable = true
	local ok, clone = pcall(function()
		return char:Clone()
	end)
	char.Archivable = was
	if not ok or not clone then
		return nil
	end
	local hrp = clone:FindFirstChild("HumanoidRootPart")
	local hum = clone:FindFirstChildOfClass("Humanoid")
	if not (hrp and hrp:IsA("BasePart") and hum) then
		clone:Destroy()
		return nil
	end
	clone.Name = "VoidActor"
	local motors = {}
	for _, d in ipairs(clone:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("BillboardGui") or d:IsA("ProximityPrompt") or d:IsA("ForceField")
			or d:IsA("Animator") or d:IsA("BodyMover") or d:IsA("Highlight") or d:IsA("ClickDetector") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = d == hrp
			d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
			d.Massless = true
			d.LocalTransparencyModifier = 0
		elseif d:IsA("Motor6D") then
			motors[d.Name] = d
		end
	end
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.BreakJointsOnDeath = false
	hum.RequiresNeck = false
	pcall(function()
		hum.EvaluateStateMachine = false
	end)
	local up = hrp.Size.Y / 2 + (hum.RigType == Enum.HumanoidRigType.R15 and hum.HipHeight or 2)
	clone.PrimaryPart = hrp
	clone:PivotTo(CFrame.lookAt(ACTOR + Vector3.new(0, up, 0), ACTOR + Vector3.new(1, up, 0)))
	local joints = {}
	for key, names in pairs(JOINTS) do
		for _, n in ipairs(names) do
			local m = motors[n]
			if m then
				joints[key] = { m = m, c0 = m.C0 }
				break
			end
		end
	end
	new("Highlight", {
		Adornee = clone,
		FillColor = rc,
		FillTransparency = 0.88,
		OutlineColor = rc:Lerp(WHITE, 0.35),
		OutlineTransparency = 0.1,
		DepthMode = Enum.HighlightDepthMode.Occluded,
	}, clone)
	clone.Parent = parent
	local hand = clone:FindFirstChild("RightHand") or clone:FindFirstChild("Right Arm")
	local actor = { model = clone, joints = joints, hand = hand, hrp = hrp, cur = {}, from = {}, to = {}, t0 = 0, dur = 0 }
	function actor.apply(pose)
		for key, j in pairs(joints) do
			local r = pose[key] or ZERO3
			j.m.C0 = CFrame.new(j.c0.Position) * CFrame.Angles(r[1], r[2], r[3]) * j.c0.Rotation
		end
	end
	function actor.poseTo(name, dur)
		actor.from = actor.cur
		actor.to = POSE[name] or POSE.idle
		actor.t0 = os.clock()
		actor.dur = math.max(dur, 1e-3)
	end
	function actor.step(now)
		local a = smooth((now - actor.t0) / actor.dur)
		local cur = {}
		for key in pairs(joints) do
			local f = actor.from[key] or ZERO3
			local t = actor.to[key] or ZERO3
			cur[key] = { f[1] + (t[1] - f[1]) * a, f[2] + (t[2] - f[2]) * a, f[3] + (t[3] - f[3]) * a }
		end
		actor.cur = cur
		actor.apply(cur)
	end
	function actor.handPos()
		if hand and hand.Parent then
			return (hand.CFrame * CFrame.new(0, -hand.Size.Y * 0.4, 0)).Position
		end
		return hrp.CFrame.Position + Vector3.new(0.8, 1.5, 0)
	end
	return actor
end

-- the part ids to throw: what the player really threw (res.plan, rarest last) thinned out to `cap`
function VS.PartList(res, cap)
	local list = {}
	if type(res.plan) == "table" then
		for _, id in ipairs(PartConfig.Order) do
			local n = math.floor(tonumber(res.plan[id]) or 0)
			for _ = 1, math.clamp(n, 0, 200) do
				table.insert(list, id)
			end
		end
	end
	if #list == 0 then
		local id = PartConfig.Parts[res.partId] and res.partId or "bolts"
		for _ = 1, math.clamp(math.floor(tonumber(res.parts) or 3), 1, cap) do
			table.insert(list, id)
		end
	end
	if #list > cap then
		local out = {}
		for i = 1, cap do
			out[i] = list[math.floor((i - 1) * (#list - 1) / math.max(1, cap - 1) + 0.5) + 1]
		end
		list = out
	end
	return list
end

local function buildPart(id, parent)
	local m = PartVisual.Build(id)
	for _, n in ipairs({ "Halo", "HaloCore" }) do
		local h = m:FindFirstChild(n)
		if h then
			h:Destroy()
		end
	end
	pcall(function()
		m:ScaleTo(m:GetScale() * PART_SCALE)
	end)
	m:PivotTo(CFrame.new(ACTOR + Vector3.new(0, 4, 0)))
	m.Parent = parent
	return m
end

-- the road: rows of white dashes (SurfaceGui, LightInfluence 0: pure white on black); segments behind the car
-- jump ahead (recycled). update(carX) each frame.
local function buildRoad(parent, x0, lanes, ahead, behind)
	local m = new("Model", { Name = "Road" }, parent)
	local rows = {}
	local y = ORIGIN.Y
	for j = 0, lanes do
		local edge = j == 0 or j == lanes
		local len, period = edge and 36 or 8, edge and 36 or 18
		local count = math.ceil((ahead + behind) / period) + 1
		local row = { z = ORIGIN.Z + (j - lanes / 2) * LANE_W, span = count * period, segs = {} }
		for s = 1, count do
			local x = x0 - behind + (s - 1) * period
			-- self-lit white dash (Neon reads pure white on the black stage; one plain part, no SurfaceGui per dash = cheap on phones)
			local p = block({ Name = "Line", Size = Vector3.new(len, 0.2, edge and 0.6 or 0.45), Color = WHITE, Material = Enum.Material.Neon,
				CFrame = CFrame.new(x, y, row.z) }, m)
			table.insert(row.segs, { p = p, x = x, tr = 0 })
		end
		table.insert(rows, row)
	end
	local road = { model = m }
	local fadeFrom = ahead - 120
	function road.update(carX)
		for _, row in ipairs(rows) do
			for _, s in ipairs(row.segs) do
				if s.x < carX - behind then
					s.x = s.x + row.span
					s.p.CFrame = CFrame.new(s.x, y, row.z)
				end
				local tr = math.clamp((s.x - carX - fadeFrom) / 120, 0, 1)
				if math.abs(tr - s.tr) > 0.04 or (tr == 0 and s.tr ~= 0) then
					s.tr = tr
					s.p.Transparency = tr
				end
			end
		end
	end
	road.update(x0)
	return road
end

-- the result car with its rarity aura (Highlight, lights, trails, particles; lightning + flames for the top tiers)
local function buildCar(def, parent, lvl, rc, aura, q, low)
	local car = VehicleFactory.BuildCar(def, { Low = low })
	local root = car.PrimaryPart
	local _, size = car:GetBoundingBox()
	local L, H, W = size.X, size.Y, size.Z
	local hl = new("Highlight", {
		Adornee = car,
		FillColor = rc,
		FillTransparency = lvl >= 5 and 0.72 or 0.8,
		OutlineColor = rc:Lerp(WHITE, 0.3),
		OutlineTransparency = 0,
		DepthMode = Enum.HighlightDepthMode.Occluded,
	}, car)
	new("PointLight", { Brightness = 2.5, Range = 14, Color = WHITE }, att(root, Vector3.new(0, H + 2.5, 0)))
	new("PointLight", { Brightness = 3, Range = 12, Color = rc }, att(root, Vector3.new(0, 0.6, 0)))
	local rear = -L / 2 + 0.3
	-- two upright ribbons off the rear corners: taller and brighter by rarity
	for s = -1, 1, 2 do
		local a0 = att(root, Vector3.new(rear, 0.35, s * (W / 2 - 0.25)))
		local a1 = att(root, Vector3.new(rear, 0.85 + 0.45 * lvl, s * (W / 2 - 0.25)))
		new("Trail", {
			Attachment0 = a0,
			Attachment1 = a1,
			Color = aura.prism and PartVisual.PRISM or ColorSequence.new(aura.c2, aura.c1),
			LightEmission = 1,
			LightInfluence = 0,
			Brightness = 1 + 0.4 * lvl,
			Transparency = NumberSequence.new(0.55 - 0.08 * lvl, 1),
			WidthScale = NumberSequence.new(1, 0.25),
			Lifetime = 0.2 + 0.1 * lvl,
			MinLength = 0.05,
		}, root)
	end
	if lvl >= 2 then
		-- a wide ribbon across the rear
		local a0 = att(root, Vector3.new(rear, H * 0.45, -W * 0.45))
		local a1 = att(root, Vector3.new(rear, H * 0.45, W * 0.45))
		new("Trail", {
			Attachment0 = a0,
			Attachment1 = a1,
			Color = aura.prism and PartVisual.PRISM or ColorSequence.new(aura.c1, aura.c2),
			LightEmission = 1,
			LightInfluence = 0,
			Brightness = 1 + 0.3 * lvl,
			Transparency = NumberSequence.new(0.4, 1),
			Lifetime = 0.12 + 0.06 * lvl,
			MinLength = 0.05,
		}, root)
		emitter(att(root, Vector3.new(rear, H * 0.5, 0)), { c1 = aura.c2, c2 = aura.c1, s1 = 0.5, life = 0.55, speed = 1.5, rate = 12 * lvl * q })
	end
	if aura.flames then
		for s = -1, 1, 2 do
			local e = emitter(att(root, Vector3.new(-L / 2 - 0.2, 0.9, s * W * 0.28)), {
				texture = FIRE,
				c1 = C(255, 220, 90),
				c2 = C(255, 110, 20),
				s1 = 1.5,
				s2 = 0.2,
				life = 0.22,
				speed = 10,
				spread = Vector2.new(12, 12),
				rate = 60 * q,
				dir = Enum.NormalId.Left, -- the root's -X: out of the back
			})
			e.Transparency = NumberSequence.new(0.1, 1)
		end
	end
	local trails = {}
	for _, d in ipairs(root:GetChildren()) do
		if d:IsA("Trail") then
			table.insert(trails, d)
		end
	end
	local bolts = {}
	if aura.bolts > 0 then
		for _ = 1, low and 1 or (lvl >= 5 and 3 or 2) do
			table.insert(bolts, bolt(root, aura.c2, 5, 0.18))
		end
	end
	car.Parent = parent
	local c = { model = car, root = root, L = L, H = H, W = W, bolts = bolts, nextBolt = 0 }
	-- off while the car jumps from the stage to the road (a trail would streak across the jump)
	function c.trails(on)
		for _, t in ipairs(trails) do
			t.Enabled = on
			if on then
				t:Clear()
			end
		end
	end
	-- lightning crackling around the body (and the prism highlight cycling its colours)
	function c.crackle(now)
		if aura.prism then
			local p1, p2 = prismAt(now)
			hl.FillColor, hl.OutlineColor = p1, p2
		end
		if #bolts == 0 or now < c.nextBolt then
			return
		end
		c.nextBolt = now + 0.06
		for _, b in ipairs(bolts) do
			if math.random() < 0.7 then
				local p0 = Vector3.new((math.random() - 0.5) * L, 0.4 + math.random() * H, (math.random() - 0.5) * W * 1.3)
				local p1 = p0 + Vector3.new(math.random() - 0.5, math.random() - 0.3, math.random() - 0.5).Unit * (2 + math.random() * 2.5)
				b.set(p0, p1, 0.5)
				b.show(true)
			else
				b.show(false)
			end
		end
	end
	return c
end

-- lane changes as S-curves: { t0, t1, z0, z1 }; none start after holdFrom (the final shot needs a steady lane)
local function laneSchedule(lanes, holdFrom)
	local function zOf(l)
		return (l - (lanes + 1) / 2) * LANE_W
	end
	local lane = math.ceil(lanes / 2)
	local z0 = zOf(lane)
	local seq = {}
	local t = 0.45
	while true do
		local d = 0.7 + math.random() * 0.25
		if t + d > holdFrom then
			break
		end
		local nl = lane + (math.random() < 0.5 and -1 or 1)
		if nl < 1 or nl > lanes then
			nl = lane + (lane <= 1 and 1 or -1)
		end
		table.insert(seq, { t, t + d, zOf(lane), zOf(nl) })
		lane = nl
		t = t + d + 0.05 + math.random() * 0.15
	end
	local function at(tt)
		local z = z0
		for _, s in ipairs(seq) do
			if tt < s[1] then
				break
			end
			if tt <= s[2] then
				local d = s[2] - s[1]
				local u = (tt - s[1]) / d
				local dz = s[4] - s[3]
				return s[3] + dz * smooth(u), dz * 6 * u * (1 - u) / d, dz * 6 * (1 - 2 * u) / (d * d)
			end
			z = s[4]
		end
		return z, 0, 0
	end
	return at, seq
end

-- ---------------------------------------------------------------- the cinematic
function VS.Play(res, ctx, opts)
	opts = opts or {}
	local sfx = opts.sfx or function() end
	local def = CarConfig.ById[res.typeId]
	assert(def, "VoidStage: unknown car " .. tostring(res.typeId))
	local rar = CarConfig.Rarities[res.rarity] or CarConfig.Rarities.Common
	local lvl, rc = rar.index, rar.color
	local aura = AURA[res.rarity] or AURA.Common
	if aura.prism then
		aura = table.clone(aura) -- c1 / c2 are animated per play
	end
	local level = Perf.Level()
	local q = QUALITY[level] or 1
	local low = level == "LOW"
	local k = 1 / math.max(1, res.speed or 1) -- a fast trap pass (game pass) shortens the beats
	local cam = Workspace.CurrentCamera

	local st = { tasks = {}, conns = {}, cam = { want = cam.CFrame, cf = cam.CFrame, rate = 4, snap = true } }
	ctx.void = st
	local function check()
		if ctx.aborted then
			error("aborted", 0)
		end
		if st.err then
			error(st.err, 0)
		end
	end
	local function wait(t)
		local t0 = os.clock()
		repeat
			task.wait(math.clamp(t - (os.clock() - t0), 0, 0.05))
			check()
		until os.clock() - t0 >= t
	end
	local function addTask(fn)
		table.insert(st.tasks, fn)
	end

	-- one frame loop: every running task, then the camera (eased towards cam.want, or exact with cam.direct)
	st.render = RunService.RenderStepped:Connect(function(dt)
		if ctx.aborted or st.err then
			return
		end
		local now = os.clock()
		for i = #st.tasks, 1, -1 do
			local fn = st.tasks[i]
			local ok, done = pcall(fn, now, dt)
			if not ok then
				st.err = "VoidStage task: " .. tostring(done)
				return
			end
			if done then
				table.remove(st.tasks, i)
			end
		end
		local c = st.cam
		if c.fn then
			c.want = c.fn(now, dt)
		end
		if c.snap or c.direct then
			c.cf = c.want
			c.snap = false
		else
			c.cf = c.cf:Lerp(c.want, 1 - math.exp(-dt * c.rate))
		end
		cam.CFrame = c.cf
	end)
	table.insert(st.conns, st.render)

	-- ============ A) fade to black, build the stage, black out the world. The THROW button usually faded the screen
	-- out already (UI hold): then the fade below just keeps it black (or finishes it) and the stage builds right away
	local wasDark = Cine.IsDark()
	Cine.Letterbox(true, 0.3)
	Cine.Darken(1, wasDark and 0.05 or 0.25)
	wait(wasDark and 0.06 or 0.27)
	st.folder = new("Folder", { Name = "VoidStage" })
	holdLighting(st)
	buildRoom(st.folder)
	local stage = new("Model", { Name = "Stage" }, st.folder)
	local pod = buildPodium(stage, rc)
	local glow = buildStageLights(stage, rc)
	local okA, actor = pcall(buildActor, stage, rc)
	if not okA then
		warn("VoidStage actor: " .. tostring(actor))
		actor = nil
	end
	local partsM = new("Model", { Name = "Parts" }, stage)
	new("Highlight", {
		Adornee = partsM,
		FillColor = rc,
		FillTransparency = 0.6,
		OutlineColor = rc:Lerp(WHITE, 0.3),
		OutlineTransparency = 0,
		DepthMode = Enum.HighlightDepthMode.Occluded,
	}, partsM)
	local ids = VS.PartList(res, PART_CAP[level] or 12)
	local items = {}
	for i, id in ipairs(ids) do
		items[i] = { model = buildPart(id, partsM), landed = false, tum = 0 }
		items[i].root = items[i].model.PrimaryPart
		items[i].root.Transparency = 1
		items[i].model.Parent = nil -- shown when thrown
	end
	st.folder.Parent = Workspace
	CarPreload.Ensure({ def }) -- normally long done: the car is needed at the climax

	local spinF = 0
	addTask(function(now, dt)
		pod.step(dt)
		if actor then
			actor.step(now)
		end
		-- parts on the podium ride it; from 30 % of the spin-up they lift off and orbit faster and tighter
		local g = math.clamp((spinF - 0.3) / 0.7, 0, 1)
		for i, it in ipairs(items) do
			if it.landed and it.root.Parent then
				it.ang = it.ang + pod.w * (1 + 0.6 * g) * dt
				it.tum = it.tum + dt * 5 * g
				local h = POD_TOP + 0.95 + g * (4 + math.sin(now * 5 + i) * 0.6)
				it.root.CFrame = CFrame.new(onPodium(it.ang, it.r * (1 - 0.5 * g), h)) * CFrame.Angles(0, it.ang, 0) * CFrame.Angles(it.tum, it.tum * 0.7, 0)
			end
		end
	end)

	-- opening shot: a slow crane around the player and the podium
	local mid = (ACTOR + PODIUM) / 2
	local throwT0 = os.clock()
	local function throwCam(now)
		local a = math.clamp((now - throwT0) / 4, 0, 1)
		local ang = math.rad(122 - 30 * a)
		local dist = 25 - 4 * a
		return CFrame.lookAt(mid + Vector3.new(math.cos(ang) * dist, 6.5 - 2 * a, math.sin(ang) * dist), mid + Vector3.new(0, 2.6, 0))
	end
	st.cam.fn = throwCam
	st.cam.snap = true
	st.cam.rate = 3
	zoom(70, 0.05)
	wait(0.06)
	Cine.Darken(0, 0.35)
	wait(0.35 * math.max(k, 0.7))

	-- ============ the throws: one part per swing, each arcs onto its own spot of the podium ring
	local n = #items
	local iv = math.clamp(1.7 / n, 0.15, 0.36) * k
	local flight = 0.5 * k
	local lastClank = 0
	local function land(it)
		it.landed = true
		local now = os.clock()
		if now - lastClank > 0.12 then
			lastClank = now
			sfx("clank")
		end
		Cine.Shake(0.25, 0.15)
		local a = anchor(CFrame.new(it.root.CFrame.Position), stage)
		emitter(a, { c1 = C(255, 225, 160), c2 = rc, s1 = 0.35, life = 0.35, speed = 12, acc = Vector3.new(0, -35, 0) }):Emit(math.floor(10 * q) + 4)
		task.delay(1, function()
			a:Destroy()
		end)
	end
	local function launch(it, slot)
		it.model.Parent = partsM
		local from = actor and actor.handPos() or (ACTOR + Vector3.new(0.8, 4.5, 0))
		local ang = slot + pod.ang + pod.w * flight -- the podium turns while the part flies
		local r = n > 1 and LAND_R or 0
		local to = onPodium(ang, r, POD_TOP + 0.95)
		it.ang, it.r = ang, r
		local t0 = os.clock()
		addTask(function(now)
			local a = math.min(1, (now - t0) / flight)
			local p = from:Lerp(to, a) + Vector3.new(0, math.sin(a * math.pi) * 5, 0)
			it.root.CFrame = CFrame.new(p) * CFrame.Angles(0, ang, 0) * CFrame.Angles((1 - a) * 3 * math.pi, (1 - a) * 2 * math.pi, 0)
			if a >= 1 then
				land(it)
				return true
			end
			return false
		end)
	end
	if actor then
		actor.poseTo("windup", 0.3 * k)
	end
	sfx("throw")
	wait(0.3 * k)
	for i, it in ipairs(items) do
		if actor then
			actor.poseTo("release", iv * 0.45)
		end
		wait(iv * 0.45)
		if i > 1 and i % 3 == 1 then
			sfx("throw")
		end
		launch(it, (i - 1) / n * 2 * math.pi)
		if actor then
			actor.poseTo("follow", iv * 0.25)
		end
		wait(iv * 0.25)
		if i < n then
			if actor then
				actor.poseTo("windup", iv * 0.3)
			end
			wait(iv * 0.3)
		end
	end
	if actor then
		actor.poseTo("proud", 0.5 * k)
	end
	wait(flight + 0.15 * k)

	-- ============ B) the podium spins up, the aura builds between the parts
	local auraM = new("Model", { Name = "Aura" }, stage)
	local core = anchor(CFrame.new(PODIUM + Vector3.new(0, POD_TOP + 0.2, 0)), auraM)
	local aBase = att(core)
	local aTop = att(core, Vector3.new(0, 45, 0))
	local column = beam(aBase, aTop, aura.c2, 0, auraM, { c2 = aura.c1, t0 = 0.05, t1 = 1, bright = 3 })
	local puff = emitter(aBase, { texture = SMOKE, c1 = aura.c1, c2 = aura.c2, s1 = 3, s2 = 7, t1 = 0.7, life = 1.2, speed = 2, acc = Vector3.new(0, 3, 0), rate = 0, light = 1 })
	local arms = {}
	for j = 1, aura.arms do
		local a = att(core)
		arms[j] = { a = a, e = emitter(a, { c1 = aura.c2, c2 = aura.c1, s1 = 0.55, life = 0.9, speed = 1.5, acc = Vector3.new(0, 6, 0), rate = 0 }) }
	end
	local beams = {}
	for i = 1, math.min(aura.beams, n) do
		local b = beam(aBase, att(items[i].root), aura.c1, 0.25, auraM, { c2 = aura.c2, t0 = 0.2 })
		b.Enabled = false
		beams[i] = b
	end
	local bolts = {}
	for _ = 1, low and math.min(1, aura.bolts) or aura.bolts do
		table.insert(bolts, bolt(core, aura.c2, 7, 0.22))
	end
	local rays = {}
	local nRays = low and math.min(4, aura.rays) or aura.rays
	if nRays > 0 then
		local aMid = att(core, Vector3.new(0, 2, 0))
		for i = 1, nRays do
			local tip = att(core)
			local b = beam(aMid, tip, aura.c2, 0, auraM, { c2 = aura.c1, w1 = 0, t0 = 0.25, t1 = 1, bright = 3 })
			rays[i] = { tip = tip, b = b, base = i / nRays * 2 * math.pi, tilt = (i % 2 == 0) and 0.35 or -0.1 }
		end
	end
	local ringSegs = low and 10 or 18
	local function ring()
		local holder = anchor(CFrame.new(PODIUM + Vector3.new(0, POD_TOP + 0.3, 0)), auraM)
		local atts, bs = {}, {}
		for i = 1, ringSegs do
			atts[i] = att(holder)
		end
		for i = 1, ringSegs do
			bs[i] = beam(atts[i], atts[i % ringSegs + 1], aura.c2, 0.5, holder, { c2 = aura.c1, t0 = 0 })
		end
		local t0, dur, r1 = os.clock(), 0.75, 15 + 4 * lvl
		addTask(function(now)
			if not holder.Parent then
				return true -- the aura is gone (climax)
			end
			local a = math.min(1, (now - t0) / dur)
			local r = 3 + (r1 - 3) * (1 - (1 - a) ^ 3)
			for i = 1, ringSegs do
				local ang = i / ringSegs * 2 * math.pi
				atts[i].Position = Vector3.new(r * math.cos(ang), 0, r * math.sin(ang))
			end
			local tr = NumberSequence.new(a ^ 1.5)
			for _, b in ipairs(bs) do
				b.Transparency = tr
				b.Width0 = 0.6 * (1 - a) + 0.1
				b.Width1 = b.Width0
			end
			if a >= 1 then
				holder:Destroy()
				return true
			end
			return false
		end)
	end

	local chargeT = (1.3 + 0.35 * lvl) * k
	local spinT0 = os.clock()
	local nextRing, nextBolt, nextShake = 0, 0, 0
	sfx("charge")
	addTask(function(now)
		if st.climax then
			return true
		end
		local f = math.min(1, (now - spinT0) / chargeT)
		spinF = f
		if aura.prism then -- rotate the whole aura through the rainbow (new rings / bolts pick up aura.c1 / c2)
			aura.c1, aura.c2 = prismAt(now)
			local seqA, seqB = ColorSequence.new(aura.c2, aura.c1), ColorSequence.new(aura.c1, aura.c2)
			column.Color, puff.Color = seqA, seqB
			glow.Color = aura.c1
			for _, arm in ipairs(arms) do
				arm.e.Color = seqA
			end
			for _, b in ipairs(beams) do
				b.Color = seqB
			end
			for _, ray in ipairs(rays) do
				ray.b.Color = seqA
			end
		end
		pod.w = 0.5 + 16 * f * f
		local wc = (1.2 + 0.6 * lvl) * f * f
		column.Width0, column.Width1 = wc, wc * 0.4
		glow.Brightness = 0.6 + (4 + lvl) * f
		glow.Range = 10 + 18 * f
		puff.Rate = (2 + lvl * 2) * q * f
		local r = 3.6 * (1 - 0.5 * f)
		for j, arm in ipairs(arms) do
			local ang = pod.ang * 1.6 + j / #arms * 2 * math.pi
			arm.a.Position = Vector3.new(r * math.cos(ang), 0.4 + f * 3.5, -r * math.sin(ang))
			arm.e.Rate = aura.swirl * q * (0.3 + 0.7 * f) / #arms * 2
		end
		local g = math.clamp((f - 0.3) / 0.7, 0, 1)
		for _, b in ipairs(beams) do
			b.Enabled = g > 0
			b.Width0 = 0.1 + 0.3 * g
			b.Width1 = b.Width0
		end
		for i, ray in ipairs(rays) do
			local ang = ray.base + pod.ang * 0.25
			ray.tip.Position = Vector3.new(math.cos(ang) * 26, 2 + ray.tilt * 26 + math.sin(now * 3 + i) * 2, -math.sin(ang) * 26)
			ray.b.Width0 = 1.6 * math.clamp((f - 0.35) / 0.4, 0, 1)
		end
		if now >= nextRing and aura.rings > 0 then
			nextRing = now + 1 / (aura.rings * (0.5 + f))
			ring()
		end
		if #bolts > 0 and now >= nextBolt then
			nextBolt = now + 0.07
			local on = f > (lvl >= 5 and 0.2 or 0.3)
			for bi, b in ipairs(bolts) do
				if on and math.random() < 0.75 then
					local target
					local it = items[math.random(1, n)]
					if it and it.landed and it.root.Parent and math.random() < 0.6 then
						target = core.CFrame:PointToObjectSpace(it.root.CFrame.Position)
					else
						local ang = math.random() * 2 * math.pi
						local rr = 6 + math.random() * 5
						target = Vector3.new(rr * math.cos(ang), math.random() * 8, rr * math.sin(ang))
					end
					b.set(Vector3.new(0, 3 + bi + f * 4, 0), target, 0.9)
					b.show(true)
				else
					b.show(false)
				end
			end
		end
		if now >= nextShake then
			nextShake = now + 0.1
			Cine.Shake(0.05 + f * 0.18 * lvl, 0.15)
		end
		return false
	end)
	st.cam.fn = function()
		local f = spinF
		local ang = math.rad(103 - 12 * f)
		local dist = 17 - 5 * f
		local pos = PODIUM + Vector3.new(math.cos(ang) * dist - 2, 3.6 - 1.2 * f, math.sin(ang) * dist)
		return CFrame.lookAt(pos, PODIUM + Vector3.new(-2.5 * (1 - f), 3 + f * 1.5, 0))
	end
	wait(chargeT)
	-- the car must be ready before it bursts out (normally done long ago); the aura keeps going meanwhile
	local w0 = os.clock()
	while not CarPreload.IsReady(def) and os.clock() - w0 < 1.5 do
		wait(0.05)
	end

	-- ============ climax: flash, the parts are absorbed, the car bursts out of the podium at the lens
	st.climax = true
	sfx(lvl >= 4 and "revealBig" or "reveal")
	Cine.Flash(aura.c2, 0, 0.55)
	Cine.Shake(1.2 + lvl * 0.4, 0.6)
	if lvl >= 3 then
		Cine.Glitch(0.14 + lvl * 0.04, 0.5 + lvl * 0.2)
	end
	if lvl >= 4 then
		-- hype without naming the rarity (the reveal card's tier climb reveals it); Mythic gets its own shout
		Cine.Title(lvl >= 6 and "MYTHIC!!!" or lvl >= 5 and "INSANE!!" or "WHOA!", lvl >= 6 and aura.c2 or rc, lvl >= 6 and 1.3 or 1.1, lvl >= 6 and 170 or 150, 0.28)
	end
	partsM:Destroy() -- (and its Highlight: the car's takes its place)
	auraM:Destroy()
	local burstA = anchor(CFrame.new(PODIUM + Vector3.new(0, POD_TOP + 1, 0)), stage)
	emitter(burstA, { c1 = aura.c2, c2 = aura.c1, s1 = 0.9, life = 0.9, speed = 26 + lvl * 4, drag = 2 }):Emit(math.floor((30 + lvl * 25) * q))
	glow.Brightness = 10
	local car = buildCar(def, st.folder, lvl, rc, aura, q, low)
	local dirB = Vector3.new(-0.3, 0, 1).Unit
	local camB = PODIUM + dirB * 19 + Vector3.new(0, 3.2, 0)
	st.cam.fn = nil
	st.cam.want = CFrame.lookAt(camB, PODIUM + Vector3.new(0, 2.6, 0))
	st.cam.snap = true
	zoom(60, 0.12)
	local p0 = PODIUM + Vector3.new(0, POD_TOP - car.H * 0.5, 0)
	local p1 = PODIUM + Vector3.new(0, POD_TOP + 0.4, 0)
	local p2 = camB + dirB * 1.5 - Vector3.new(0, 2.4, 0)
	local popT, rushT = 0.28 * math.max(k, 0.7), 0.5 * math.max(k, 0.7)
	local burstT0 = os.clock()
	local rushing = false
	addTask(function(now)
		local t = now - burstT0
		local pos, pitch
		if t < popT then
			local a = smooth(t / popT)
			pos, pitch = p0:Lerp(p1, a), 0.25 * a
		else
			if not rushing then
				rushing = true
				sfx("whoosh")
				zoom(100, rushT, Enum.EasingStyle.Quad)
			end
			local a = math.min(1, (t - popT) / rushT)
			pos, pitch = p1:Lerp(p2, a ^ 2.2) + Vector3.new(0, math.sin(a * math.pi) * 1.2, 0), 0.25 - 0.18 * a
		end
		car.root.CFrame = faceCF(pos, dirB) * CFrame.Angles(0, 0, pitch)
		car.crackle(now)
		return t >= popT + rushT
	end)
	wait(popT + rushT * 0.92)
	Cine.Darken(1, 0.06)
	wait(0.1)
	car.trails(false)

	-- ============ C) the void road: white lane lines only, the car weaves lane to lane
	stage:Destroy()
	st.tasks = {}
	local lanes = low and 3 or 4
	local ahead, behind = low and 220 or 380, 40
	local roadDur = (2.5 + 0.5 * (lvl - 1)) * (low and 0.75 or 1) * math.max(0.6, k)
	local v = 92 + 8 * lvl
	local x0 = ORIGIN.X - 250
	local road = buildRoad(st.folder, x0, lanes, ahead, behind)
	local holdFrom = 0.72 * roadDur
	local lateral = laneSchedule(lanes, holdFrom)
	local roadT0 = os.clock()
	local carPos = Vector3.new(x0, ORIGIN.Y + 7, ORIGIN.Z + lateral(0))
	local landed, trailsOn = false, false
	addTask(function(now)
		local t = now - roadT0
		local z, dz, az = lateral(t)
		local x = x0 + v * t
		local drop = t < 0.3 and (1 - t / 0.3) ^ 2 * 7 or 0
		if not trailsOn and t >= 0.06 then
			trailsOn = true
			car.trails(true)
		end
		if not landed and t >= 0.3 then
			landed = true
			sfx("land")
			Cine.Shake(0.6, 0.25)
		end
		carPos = Vector3.new(x, ORIGIN.Y + drop + math.sin(now * 30) * 0.03, ORIGIN.Z + z)
		local bank = math.clamp(-az * 0.004, -0.12, 0.12)
		car.root.CFrame = faceCF(carPos, Vector3.new(v, 0, dz)) * CFrame.Angles(bank, 0, 0)
		road.update(x)
		car.crackle(now)
		return false
	end)
	-- camera: low chase -> low side tracking -> a fixed lens the car rushes past
	local camZ = lateral(0)
	local offA, lookA = Vector3.new(-12, 2.4, 3), Vector3.new(12, 1, 0)
	local offB, lookB = Vector3.new(2, 1.5, 11), Vector3.new(3, 1, 0)
	st.cam.direct = true
	st.cam.fn = function(now, dt)
		local t = now - roadT0
		camZ = camZ + (carPos.Z - ORIGIN.Z - camZ) * (1 - math.exp(-dt * 4))
		local b = smooth((t / roadDur - 0.4) / 0.15)
		local off, look = offA:Lerp(offB, b), lookA:Lerp(lookB, b)
		local base = Vector3.new(carPos.X, ORIGIN.Y, ORIGIN.Z + camZ)
		return CFrame.lookAt(base + off, Vector3.new(carPos.X, ORIGIN.Y, carPos.Z) + look)
	end
	st.cam.snap = true
	zoom(78, 0.05)
	sfx("drive")
	wait(0.04)
	Cine.Darken(0, 0.2)
	local nextRumble = 0
	addTask(function(now)
		if now >= nextRumble then
			nextRumble = now + 0.18
			Cine.Shake(0.12, 0.2)
		end
		return false
	end)
	wait(holdFrom + 0.05)
	-- final shot: a fixed lens beside the car's lane, the car rushes past and away into the dark
	local side = carPos.Z > ORIGIN.Z and -1 or 1
	local camC = Vector3.new(carPos.X + v * 0.32, ORIGIN.Y + 1.6, carPos.Z + side * 6.5)
	st.cam.direct = false
	st.cam.rate = 9
	st.cam.fn = function()
		return CFrame.lookAt(camC, carPos + Vector3.new(0, 1, 0))
	end
	st.cam.want = st.cam.fn()
	st.cam.snap = true
	zoom(66, 0.05)
	local passed = false
	addTask(function()
		if not passed and carPos.X > camC.X - 6 then
			passed = true
			sfx("whoosh")
		end
		return passed
	end)
	wait(math.max(0.4, roadDur - holdFrom - 0.05))
	Cine.Darken(1, 0.2)
	wait(0.22)

	-- black: the stage is no longer needed (Lighting stays held until Teardown, after the reveal card)
	st.tasks = {}
	if st.render then
		st.render:Disconnect()
		st.render = nil
	end
	for _, ch in ipairs(st.folder:GetChildren()) do
		if ch.Name ~= "Room" then
			ch:Destroy()
		end
	end
end

-- everything back as it was (also half-way, on errors and on aborts)
function VS.Teardown(ctx, camBack)
	local st = ctx and ctx.void
	if not st then
		return
	end
	ctx.void = nil
	st.tasks = {}
	for _, c in ipairs(st.conns) do
		pcall(function()
			c:Disconnect()
		end)
	end
	if st.folder then
		pcall(function()
			st.folder:Destroy()
		end)
	end
	local ok, err = pcall(releaseLighting, st)
	if not ok then
		warn("VoidStage lighting restore: " .. tostring(err))
	end
	zoom(70, 0.05)
	local cam = Workspace.CurrentCamera
	if cam and camBack and cam.CFrame.Position.Y > ORIGIN.Y - 1000 then
		cam.CFrame = camBack -- never leave the camera in the empty void
	end
end

return VS
