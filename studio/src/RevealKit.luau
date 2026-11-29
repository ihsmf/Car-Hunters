-- Shared building blocks for the per-table ball-drop scenes (RevealTables1..3). A scene is
--   function(S, it, k, col, K) -> step(u, dt) -> eye, at   (world positions for the camera)
-- S comes from RevealScenes' stage(): S.O (stage origin), S.folder, S.part, S.ball, S.emit, S.light, S.prize (the ball
-- model, diameter 3), S.boom(worldPos) (the reveal burst + sound + flash), S.sound(name), S.flash(color, a, t).
-- Positions given to K are stage-local (relative to S.O) unless a name says World.
local RS = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local MeshBuilder = require(RS.Shared.MeshBuilder)
local V = Vector3.new
local WHITE = Color3.new(1, 1, 1)
local K = {}

K.V, K.WHITE, K.rgb = V, WHITE, Color3.fromRGB
K.lite = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled -- phones: fewer particles
function K.smooth(x) x = math.clamp(x, 0, 1); return x * x * (3 - 2 * x) end
function K.seg(u, a, b) return math.clamp((u - a) / (b - a), 0, 1) end
function K.ss(u, a, b) return K.smooth(K.seg(u, a, b)) end -- smooth segment
function K.outBack(x) x = math.clamp(x, 0, 1); local c = 1.7; return 1 + (c + 1) * (x - 1) ^ 3 + c * (x - 1) ^ 2 end
function K.outQuad(x) x = math.clamp(x, 0, 1); return 1 - (1 - x) ^ 2 end
function K.inQuad(x) x = math.clamp(x, 0, 1); return x * x end
function K.bounce(x) -- 0..1 -> 0..1 with three bounces (a dropped ball)
	x = math.clamp(x, 0, 1)
	local n, d = 7.5625, 2.75
	if x < 1 / d then return n * x * x
	elseif x < 2 / d then x -= 1.5 / d; return n * x * x + 0.75
	elseif x < 2.5 / d then x -= 2.25 / d; return n * x * x + 0.9375 end
	x -= 2.625 / d
	return n * x * x + 0.984375
end
function K.arc(a, b, h, t) -- parabola from a to b peaking h above the straight line
	return a:Lerp(b, t) + V(0, 4 * h * t * (1 - t), 0)
end
function K.wobble(t, f, a) return math.sin(t * f) * a end

-- ===== props (Blender meshes Rv_tNN_<Piece>) =====
-- P.at(cf) places the prop's model origin at S.O * cf; P.hinge(pivot, rotation, cf) turns it about a stage-local
-- pivot; P.scale(s) scales it about its model origin; P.fade(t) sets its transparency (all colour pieces).
function K.has(name)
	local assets = RS:FindFirstChild("MeshAssets")
	return (assets and assets:FindFirstChild(name)) ~= nil
end

function K.prop(S, name, scale, overrides)
	local base = CFrame.new(S.O)
	local s0 = scale or 1
	local m = MeshBuilder.Create(name, base, overrides, s0)
	local P = { part = m, cf = CFrame.identity, s = 1 }
	local off0
	if m then
		if K.lite then m.CastShadow = false end -- phones: no prop shadows (60 FPS)
		m.Parent = S.folder
		off0 = base:ToObjectSpace(m.CFrame)
		P.size0 = m.Size
	end
	local off = off0
	function P.at(cf)
		P.cf = cf
		if m then m.CFrame = base * cf * off end
	end
	function P.hinge(pivot, rotation, cf)
		P.at((cf or CFrame.identity) * CFrame.new(pivot) * rotation * CFrame.new(-pivot))
	end
	function P.scale(s)
		s = math.max(0.01, s)
		if not m or math.abs(s - P.s) < 1e-4 then return end
		P.s = s
		m.Size = P.size0 * s
		off = CFrame.new(off0.Position * s) * off0.Rotation
		P.at(P.cf)
	end
	function P.grow(pivot, s, cf) -- scale about a stage-local point (e.g. a flower opening on its stem)
		P.scale(s)
		P.at((cf or CFrame.identity) * CFrame.new(pivot - pivot * P.s))
	end
	function P.fade(t)
		if m then m.Transparency = t end
	end
	local slots
	function P.slot(slot, props) -- change only the colour pieces of one palette slot (e.g. glass, water)
		if not m then return end
		if not slots then
			slots = {}
			for _, p in { m, table.unpack(m:GetChildren()) } do
				local sl = p:IsA("BasePart") and p:GetAttribute("Slot")
				if sl then slots[sl] = slots[sl] or {}; table.insert(slots[sl], p) end
			end
		end
		for _, p in slots[slot] or {} do
			for kk, v in props do
				if p[kk] ~= v then p[kk] = v end
			end
		end
	end
	P.at(CFrame.identity)
	return P
end

-- ===== prize =====
-- The ball model is only rescaled when the scale really changes (Model:ScaleTo is costly every frame), and while it
-- is "not there yet" (tiny) its parts and particle emitters (rainbow shimmer, Larping banknotes) are hidden.
local function setHidden(S, hidden)
	if S.prizeHidden == hidden then return end
	S.prizeHidden = hidden
	for _, d in S.prize:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = hidden and 1 or 0
		elseif d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam") or d:IsA("Light") then
			if d:GetAttribute("RevealWasOn") == nil then d:SetAttribute("RevealWasOn", d.Enabled) end
			d.Enabled = (not hidden) and d:GetAttribute("RevealWasOn")
			if hidden and d:IsA("ParticleEmitter") then d:Clear() end
		end
	end
end
function K.prize(S, pos, rot, scale)
	S.prize:PivotTo(CFrame.new(S.O + pos) * (rot or CFrame.identity))
	if scale then
		scale = math.clamp(scale, 0.01, 1)
		if not S.prizeScale or math.abs(scale - S.prizeScale) > 0.004 or (scale == 1 and S.prizeScale ~= 1) then
			S.prizeScale = scale
			S.prize:ScaleTo(scale)
		end
		setHidden(S, scale < 0.06)
	end
end
function K.prizeShow(S) setHidden(S, false) end

-- ===== simple parts and effects =====
function K.ground(S, color, material, d, y)
	-- top face 0.05 below the given height, so prop floors lying exactly at y 0 never z-fight with it
	return S.part(V(1, d or 700, d or 700), CFrame.new(S.O + V(0, (y or 0) - 0.55, 0)) * CFrame.Angles(0, 0, math.pi / 2), color, material or Enum.Material.Grass, Enum.PartType.Cylinder)
end

function K.water(S, y, d, color, transparency)
	local p = S.part(V(0.4, d or 700, d or 700), CFrame.new(S.O + V(0, y or 0, 0)) * CFrame.Angles(0, 0, math.pi / 2), color or Color3.fromRGB(60, 150, 210), Enum.Material.Glass, Enum.PartType.Cylinder)
	p.Transparency = transparency or 0.25
	return p
end

function K.neon(S, size, pos, color, shape)
	local p = S.part(size, CFrame.new(S.O + pos), color, Enum.Material.Neon, shape)
	return p
end

function K.beam(p, a, b, w, alpha) -- stretch a part between two stage-local points
	local d = b - a
	if d.Magnitude < 0.01 then p.Transparency = 1; return end
	p.Size = V(w, w, d.Magnitude)
	p.CFrame = CFrame.lookAt(a + d / 2, b) -- caller passes world points
	p.Transparency = alpha or 0
end

function K.anchor(S, pos, size) -- an invisible part to hang emitters / lights on
	local p = S.part(size or V(1, 1, 1), CFrame.new(S.O + pos), WHITE)
	p.Transparency = 1
	return p
end

local PRESETS = {
	sparks = { Lifetime = NumberRange.new(0.4, 0.9), Speed = NumberRange.new(8, 18), SpreadAngle = Vector2.new(180, 180), Size = NumberSequence.new(0.35, 0), Acceleration = V(0, -20, 0), Drag = 1 },
	embers = { Lifetime = NumberRange.new(1, 2), Speed = NumberRange.new(2, 5), SpreadAngle = Vector2.new(30, 30), Size = NumberSequence.new(0.3, 0), Acceleration = V(0, 3, 0), EmissionDirection = Enum.NormalId.Top },
	smoke = { Lifetime = NumberRange.new(1.5, 3), Speed = NumberRange.new(1, 3), SpreadAngle = Vector2.new(25, 25), Size = NumberSequence.new(2, 6), Transparency = NumberSequence.new(0.4, 1), LightEmission = 0, EmissionDirection = Enum.NormalId.Top, RotSpeed = NumberRange.new(-40, 40) },
	steam = { Lifetime = NumberRange.new(0.8, 1.6), Speed = NumberRange.new(3, 6), SpreadAngle = Vector2.new(20, 20), Size = NumberSequence.new(1, 4), Transparency = NumberSequence.new(0.5, 1), LightEmission = 0.2, EmissionDirection = Enum.NormalId.Top },
	confetti = { Lifetime = NumberRange.new(2, 3), Speed = NumberRange.new(10, 20), SpreadAngle = Vector2.new(60, 60), Size = NumberSequence.new(0.45), Acceleration = V(0, -12, 0), Drag = 1.5, RotSpeed = NumberRange.new(-300, 300), LightEmission = 0.2, EmissionDirection = Enum.NormalId.Top },
	petals = { Lifetime = NumberRange.new(3, 5), Speed = NumberRange.new(1, 3), SpreadAngle = Vector2.new(180, 180), Size = NumberSequence.new(0.5), Acceleration = V(0, -1.5, 0), RotSpeed = NumberRange.new(-120, 120), LightEmission = 0, Rotation = NumberRange.new(0, 360) },
	leaves = { Lifetime = NumberRange.new(3, 5), Speed = NumberRange.new(1, 3), SpreadAngle = Vector2.new(180, 180), Size = NumberSequence.new(0.6), Acceleration = V(0, -2.5, 0), RotSpeed = NumberRange.new(-150, 150), LightEmission = 0, Rotation = NumberRange.new(0, 360) },
	bubbles = { Lifetime = NumberRange.new(2, 4), Speed = NumberRange.new(2, 5), SpreadAngle = Vector2.new(15, 15), Size = NumberSequence.new(0.5, 0.2), Transparency = NumberSequence.new(0.3, 1), EmissionDirection = Enum.NormalId.Top, LightEmission = 0.3 },
	snow = { Lifetime = NumberRange.new(4, 6), Speed = NumberRange.new(2, 4), SpreadAngle = Vector2.new(20, 20), Size = NumberSequence.new(0.3), EmissionDirection = Enum.NormalId.Bottom, LightEmission = 0.4 },
	rain = { Lifetime = NumberRange.new(0.5, 0.8), Speed = NumberRange.new(40, 50), SpreadAngle = Vector2.new(3, 3), Size = NumberSequence.new(0.15), EmissionDirection = Enum.NormalId.Bottom, LightEmission = 0.3, Transparency = NumberSequence.new(0.3) },
	splash = { Lifetime = NumberRange.new(0.5, 1), Speed = NumberRange.new(10, 18), SpreadAngle = Vector2.new(50, 50), Size = NumberSequence.new(0.6, 0.1), Acceleration = V(0, -40, 0), EmissionDirection = Enum.NormalId.Top, LightEmission = 0.3 },
	dust = { Lifetime = NumberRange.new(1, 2), Speed = NumberRange.new(4, 9), SpreadAngle = Vector2.new(80, 80), Size = NumberSequence.new(1.5, 4), Transparency = NumberSequence.new(0.4, 1), LightEmission = 0, Drag = 2, EmissionDirection = Enum.NormalId.Top },
	stars = { Lifetime = NumberRange.new(0.8, 1.6), Speed = NumberRange.new(2, 6), SpreadAngle = Vector2.new(180, 180), Size = NumberSequence.new(0.5, 0), RotSpeed = NumberRange.new(-200, 200) },
	glow = { Lifetime = NumberRange.new(1, 2), Speed = NumberRange.new(0.5, 1.5), SpreadAngle = Vector2.new(180, 180), Size = NumberSequence.new(1.2, 0), Transparency = NumberSequence.new(0.3, 1) },
}

-- K.fx(S, pos, size, preset, color1, color2, rate) -> emitter on an invisible box at pos (stage-local)
function K.fx(S, pos, size, preset, c1, c2, rate, extra)
	local a = K.anchor(S, pos, size)
	local props = {}
	for kk, v in PRESETS[preset] or {} do props[kk] = v end
	props.Color = ColorSequence.new(c1 or WHITE, c2 or c1 or WHITE)
	props.Shape = Enum.ParticleEmitterShape.Box
	for kk, v in extra or {} do props[kk] = v end
	local e = S.emit(a, props)
	e.Rate = (rate or 0) * (K.lite and 0.5 or 1)
	e:SetAttribute("BaseRate", rate or 0)
	return e, a
end
function K.rate(e, r) e.Rate = r * (K.lite and 0.5 or 1) end
function K.puff(e, n) e:Emit(math.floor(n * (K.lite and 0.5 or 1))) end

-- flying debris: K.shatter(S, posWorld, n, color, material, speed, size) - parts fly out and fall, cleaned up later
function K.shatter(S, at, n, color, material, speed, size)
	S.bits = S.bits or {}
	local rnd = Random.new()
	for _ = 1, math.floor(n * (K.lite and 0.6 or 1)) do
		local s = (size or 0.6) * rnd:NextNumber(0.5, 1.4)
		local p = S.part(V(s, s * rnd:NextNumber(0.4, 1.2), s), CFrame.new(at) * CFrame.Angles(rnd:NextNumber(0, 6), rnd:NextNumber(0, 6), 0), color, material or Enum.Material.SmoothPlastic)
		table.insert(S.bits, { p = p, v = rnd:NextUnitVector() * (speed or 18) * rnd:NextNumber(0.5, 1) + V(0, (speed or 18) * 0.5, 0), w = rnd:NextUnitVector() * rnd:NextNumber(4, 10), age = 0 })
	end
end
function K.tick(S, dt) -- called every frame by RevealScenes
	if not S.bits then return end
	for i = #S.bits, 1, -1 do
		local b = S.bits[i]
		b.age += dt
		b.v += V(0, -45, 0) * dt
		local pos = b.p.Position + b.v * dt
		if pos.Y < S.O.Y + 0.2 then pos = V(pos.X, S.O.Y + 0.2, pos.Z); b.v = V(b.v.X * 0.6, -b.v.Y * 0.3, b.v.Z * 0.6) end
		b.p.CFrame = CFrame.new(pos) * b.p.CFrame.Rotation * CFrame.fromAxisAngle(b.w.Unit, b.w.Magnitude * dt)
		if b.age > 1.6 then b.p.Transparency = math.min(1, b.p.Transparency + dt * 2) end
		if b.age > 2.2 then b.p:Destroy(); table.remove(S.bits, i) end
	end
end

-- ===== camera: keyframes { {u, eye, at}, ... } in stage space, smoothly interpolated =====
function K.path(S, keys, u)
	if u <= keys[1][1] then return S.O + keys[1][2], S.O + keys[1][3] end
	for i = 1, #keys - 1 do
		local a, b = keys[i], keys[i + 1]
		if u <= b[1] then
			local t = K.smooth((u - a[1]) / (b[1] - a[1]))
			return S.O + a[2]:Lerp(b[2], t), S.O + a[3]:Lerp(b[3], t)
		end
	end
	local z = keys[#keys]
	return S.O + z[2], S.O + z[3]
end
function K.orbit(S, u, dist, height, a0, speed, at)
	local a = (a0 or 0.5) + u * (speed or 1.2)
	return S.O + V(math.sin(a) * dist, height, math.cos(a) * dist), S.O + (at or V(0, 3, 0))
end
function K.shake(eye, amount)
	if amount <= 0 then return eye end
	local t = os.clock()
	return eye + V(math.noise(t * 30, 1) * amount, math.noise(t * 33, 2) * amount, math.noise(t * 36, 3) * amount)
end

-- lighting of the scene (merged over the theme's): only these keys are restored afterwards
function K.sky(S, props) S.sky = props end

-- ===== skyboxes (blender/skyboxes.py, ids from tools/skyboxes.json) + the horizon ring and a base ground =====
local rgb = Color3.fromRGB
K.SKIES = {
	Day = { fog = rgb(190, 225, 255), ground = rgb(110, 165, 95), far = rgb(110, 130, 175), near = rgb(95, 150, 100), snow = rgb(245, 248, 255), mat = "Grass" },
	Golden = { fog = rgb(255, 210, 160), ground = rgb(170, 150, 90), far = rgb(150, 120, 140), near = rgb(140, 130, 80), snow = rgb(255, 240, 220), mat = "Grass" },
	Sunset = { fog = rgb(240, 150, 100), ground = rgb(110, 70, 60), far = rgb(120, 60, 90), near = rgb(90, 55, 60), snow = rgb(255, 200, 180), mat = "Slate" },
	Dawn = { fog = rgb(250, 200, 200), ground = rgb(150, 140, 130), far = rgb(150, 130, 170), near = rgb(120, 120, 110), snow = rgb(255, 235, 240), mat = "Grass" },
	Dusk = { fog = rgb(150, 90, 130), ground = rgb(60, 45, 70), far = rgb(60, 40, 80), near = rgb(45, 35, 55), snow = rgb(200, 170, 210), mat = "Slate" },
	Night = { fog = rgb(30, 45, 85), ground = rgb(30, 35, 50), far = rgb(25, 30, 55), near = rgb(20, 28, 40), snow = rgb(150, 170, 210), mat = "Slate" },
	Aurora = { fog = rgb(25, 55, 70), ground = rgb(200, 220, 235), far = rgb(20, 40, 55), near = rgb(25, 40, 45), snow = rgb(200, 230, 240), mat = "Snow" },
	Nebula = { fog = rgb(30, 15, 55), ground = rgb(60, 55, 80), far = rgb(40, 25, 70), near = rgb(35, 30, 55), snow = rgb(150, 120, 220), mat = "Slate" },
	Storm = { fog = rgb(110, 115, 130), ground = rgb(70, 80, 75), far = rgb(70, 75, 95), near = rgb(60, 70, 70), snow = rgb(200, 205, 215), mat = "Grass" },
	Candy = { fog = rgb(230, 215, 235), ground = rgb(255, 200, 225), far = rgb(200, 160, 230), near = rgb(160, 230, 210), snow = rgb(255, 255, 255), mat = "SmoothPlastic" },
	Synth = { fog = rgb(120, 20, 110), ground = rgb(25, 10, 45), far = rgb(60, 10, 80), near = rgb(40, 8, 60), snow = rgb(255, 80, 200), mat = "SmoothPlastic" },
	Ember = { fog = rgb(120, 35, 20), ground = rgb(45, 30, 30), far = rgb(50, 20, 20), near = rgb(40, 25, 25), snow = rgb(255, 120, 40), mat = "Basalt" },
	Arctic = { fog = rgb(225, 240, 255), ground = rgb(235, 245, 255), far = rgb(170, 200, 235), near = rgb(220, 235, 250), snow = rgb(255, 255, 255), mat = "Snow" },
	Underwater = { fog = rgb(20, 90, 130), ground = rgb(200, 190, 150), far = rgb(30, 80, 110), near = rgb(40, 100, 110), snow = rgb(60, 140, 150), mat = "Sand" },
	Desert = { fog = rgb(250, 220, 180), ground = rgb(225, 180, 120), far = rgb(200, 140, 100), near = rgb(215, 165, 110), snow = rgb(255, 235, 210), mat = "Sand" },
	Royal = { fog = rgb(180, 110, 120), ground = rgb(90, 60, 80), far = rgb(90, 50, 90), near = rgb(70, 45, 70), snow = rgb(255, 210, 200), mat = "Slate" },
}
K.SKY_IDS = {} -- filled by tools/skyboxes.py output (see below)
--SKY_IDS_BEGIN
K.SKY_IDS.Arctic = { Bk = 130460103174474, Dn = 107924320811207, Ft = 123385370835013, Lf = 83269611172265, Rt = 91824854532129, Up = 121777696935857 }
K.SKY_IDS.Aurora = { Bk = 135217094842515, Dn = 136683957404188, Ft = 74770635191178, Lf = 127003529878130, Rt = 125660528801176, Up = 113195051499184 }
K.SKY_IDS.Candy = { Bk = 70751726315153, Dn = 118383594651670, Ft = 113676709094917, Lf = 88359328009242, Rt = 111749492527009, Up = 117147130447591 }
K.SKY_IDS.Dawn = { Bk = 122572086992909, Dn = 95718884252132, Ft = 96687186576818, Lf = 82338172150360, Rt = 117823175012410, Up = 116189220653529 }
K.SKY_IDS.Day = { Bk = 81063718448292, Dn = 133121818908409, Ft = 93460520432707, Lf = 106788626964409, Rt = 108045148793302, Up = 115915952154949 }
K.SKY_IDS.Desert = { Bk = 74645970905443, Dn = 74166512082130, Ft = 95168198475347, Lf = 100479676587709, Rt = 74451480480840, Up = 116716059114659 }
K.SKY_IDS.Dusk = { Bk = 122725156458831, Dn = 123776029045392, Ft = 133987008382217, Lf = 99428390406379, Rt = 96798112993336, Up = 126916762690476 }
K.SKY_IDS.Ember = { Bk = 106460820043316, Dn = 74461170653750, Ft = 108845983447210, Lf = 79834566966882, Rt = 103517957032177, Up = 130183631374987 }
K.SKY_IDS.Golden = { Bk = 131321886796888, Dn = 125606866393261, Ft = 77414074819449, Lf = 117194910904637, Rt = 133214080438465, Up = 117769704025130 }
K.SKY_IDS.Nebula = { Bk = 83151998064052, Dn = 98114949831699, Ft = 71522938740872, Lf = 77907266876459, Rt = 92732757845622, Up = 117922051861892 }
K.SKY_IDS.Night = { Bk = 137181520249916, Dn = 72906315203136, Ft = 99277395820218, Lf = 122414534824171, Rt = 99669887886852, Up = 82955568547252 }
K.SKY_IDS.Royal = { Bk = 136133383004070, Dn = 99450311146918, Ft = 120134899040584, Lf = 108338482524715, Rt = 114051622118846, Up = 110154227569563 }
K.SKY_IDS.Storm = { Bk = 99453863632915, Dn = 75683683583003, Ft = 119740165926967, Lf = 79305697729488, Rt = 113523600913812, Up = 76631395649764 }
K.SKY_IDS.Sunset = { Bk = 109347094328544, Dn = 78711229952192, Ft = 115565049633173, Lf = 125579585990001, Rt = 132284777539497, Up = 120684848991482 }
K.SKY_IDS.Synth = { Bk = 84218249923820, Dn = 106795678103793, Ft = 71284959548075, Lf = 84705226703637, Rt = 136732505951883, Up = 102041897058379 }
K.SKY_IDS.Underwater = { Bk = 109069114612163, Dn = 129225370225669, Ft = 139233158330540, Lf = 109876159773096, Rt = 92541421390112, Up = 132638111739572 }
--SKY_IDS_END
K.SKYMAP = {
	"Day", "Day", "Candy", "Underwater", "Desert", "Arctic", "Ember", "Sunset", "Night", "Golden",
	"Day", "Day", "Synth", "Nebula", "Royal", "Golden", "Dusk", "Day", "Day", "Desert",
	"Night", "Ember", "Dusk", "Night", "Golden", "Dawn", "Day", "Synth", "Night", "Royal",
	"Golden", "Dawn", "Candy", "Underwater", "Desert", "Aurora", "Ember", "Sunset", "Night", "Golden",
	"Storm", "Sunset", "Night", "Nebula", "Sunset", "Dawn", "Day", "Candy", "Underwater", "Desert",
	"Aurora", "Ember", "Dawn", "Nebula", "Dusk", "Storm", "Night", "Synth", "Nebula", "Day",
	"Golden", "Sunset", "Dusk", "Underwater", "Sunset", "Aurora", "Desert", "Dusk", "Dusk", "Nebula",
	"Storm", "Day", "Night", "Nebula",
}
K.THEME_SKY = { Orchard = "Day", Candy = "Candy", Reef = "Underwater", Desert = "Desert", Ice = "Arctic", Fire = "Ember", Zen = "Dusk",
	Space = "Nebula", Clock = "Golden", Garden = "Dawn", Pixel = "Synth", Sky = "Day", Royal = "Royal", Harbour = "Sunset", Club = "Night", NewYear = "Night" }

-- Puts the sky up (and a horizon + far ground); returns the undo function. `lighting` gets the fog keys.
function K.applySky(S, name, lighting)
	local def = K.SKIES[name] or K.SKIES.Day
	local ids = K.SKY_IDS[name]
	local Lighting = game:GetService("Lighting")
	local old = {}
	for _, c in Lighting:GetChildren() do
		if c:IsA("Sky") then old[#old + 1] = c; c.Parent = nil end
	end
	local sky
	if ids then
		sky = Instance.new("Sky")
		for _, f in { "Bk", "Dn", "Ft", "Lf", "Rt", "Up" } do sky["Skybox" .. f] = "rbxassetid://" .. ids[f] end
		sky.CelestialBodiesShown, sky.StarCount = false, 0
		sky.Name = "RevealSky"
		sky.Parent = Lighting
	end
	lighting.FogColor, lighting.FogStart, lighting.FogEnd = def.fog, 140, 520
	local hz = K.prop(S, "Rv_t00_Horizon", 1, { Far = def.far, Near = def.near, Snow = def.snow })
	if hz.part then hz.part.CastShadow = false end
	local base = S.part(V(1, 1400, 1400), CFrame.new(S.O + V(0, -0.85, 0)) * CFrame.Angles(0, 0, math.pi / 2), def.ground, Enum.Material[def.mat], Enum.PartType.Cylinder)
	base.CastShadow = false
	return function()
		if sky then sky:Destroy() end
		for _, c in old do c.Parent = Lighting end
	end
end

return K
