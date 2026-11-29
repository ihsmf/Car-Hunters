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
	function P.slot(slot, props) -- change only the colour pieces of one palette slot (e.g. glass, water)
		if not m then return end
		for _, p in { m, table.unpack(m:GetChildren()) } do
			if p:IsA("BasePart") and p:GetAttribute("Slot") == slot then
				for kk, v in props do p[kk] = v end
			end
		end
	end
	P.at(CFrame.identity)
	return P
end

-- ===== prize =====
function K.prize(S, pos, rot, scale)
	S.prize:PivotTo(CFrame.new(S.O + pos) * (rot or CFrame.identity))
	if scale then S.prize:ScaleTo(math.max(0.01, scale)) end
end

-- ===== simple parts and effects =====
function K.ground(S, color, material, d, y)
	return S.part(V(1, d or 90, d or 90), CFrame.new(S.O + V(0, (y or 0) - 0.5, 0)) * CFrame.Angles(0, 0, math.pi / 2), color, material or Enum.Material.Grass, Enum.PartType.Cylinder)
end

function K.water(S, y, d, color, transparency)
	local p = S.part(V(0.4, d or 90, d or 90), CFrame.new(S.O + V(0, y or 0, 0)) * CFrame.Angles(0, 0, math.pi / 2), color or Color3.fromRGB(60, 150, 210), Enum.Material.Glass, Enum.PartType.Cylinder)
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

return K
