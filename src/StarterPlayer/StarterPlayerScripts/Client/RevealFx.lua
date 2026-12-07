-- Reveal effects used by the car showcase (UI.ShowReveal): shockwave rings, contracting
-- energy rings, confetti + star bursts with gravity, flashes and shine sweeps, white smoke puffs, and the
-- headlight finder (each car's own lamps: HeadlightData, else a scored search of its parts).
-- Every effect lives inside a parent frame the caller owns: destroying that frame ends it (rings destroy themselves
-- when their tween ends, a burst disconnects its RenderStepped as soon as its layer is gone or every piece is dead).
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- optional shared data (a missing module must not break the reveal)
local function shared(name)
	local ok, mod = pcall(function()
		local folder = ReplicatedStorage:WaitForChild("Shared", 5)
		return require(folder:WaitForChild(name, 5))
	end)
	return ok and mod or nil
end
local HeadlightData = shared("HeadlightData") -- car id -> { R, L } lamp positions (fractions of the body box)
local Icons = shared("Icons")

local RevealFx = {}
local WHITE = Color3.new(1, 1, 1)

-- quality level from Client/Perf (another module); missing or failing = HIGH
local perfMod
function RevealFx.Level()
	if perfMod == nil then
		perfMod = false
		local m = script.Parent:FindFirstChild("Perf")
		if m then
			local ok, P = pcall(require, m)
			if ok and type(P) == "table" and type(P.Level) == "function" then
				perfMod = P
			end
		end
	end
	if perfMod then
		local ok, l = pcall(perfMod.Level)
		if ok and (l == "HIGH" or l == "MED" or l == "LOW") then
			return l
		end
	end
	return "HIGH"
end

-- confetti pieces for one burst at the current quality (scale: share of the full burst)
function RevealFx.Count(scale)
	local l = RevealFx.Level()
	local n = l == "LOW" and 12 or l == "MED" and 25 or 40
	return math.max(3, math.floor(n * (scale or 1) + 0.5))
end

local function make(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do
		o[k] = v
	end
	o.Parent = parent
	return o
end

local function ring(parent, o, size)
	local f = make("Frame", { Name = "FxRing", AnchorPoint = Vector2.new(0.5, 0.5), Position = o.pos or UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size.X, size.Y), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = o.z or 1 }, parent)
	make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, f)
	local st = make("UIStroke", { Color = o.color or WHITE, Thickness = o.thick or 8, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, f)
	return f, st
end

local function later(parent, delay, fn)
	if delay and delay > 0 then
		task.delay(delay, function()
			if parent.Parent then -- the layer is still up
				fn()
			end
		end)
	else
		fn()
	end
end

-- expanding ring (UIStroke circle / ellipse) that thins out and fades
-- o = { pos = UDim2, from = Vector2 px, to = Vector2 px, dur, color, thick, z, delay }
function RevealFx.Shockwave(parent, o)
	later(parent, o.delay, function()
		local from = o.from or Vector2.new(40, 40)
		local to = o.to or Vector2.new(600, 600)
		local f, st = ring(parent, o, from)
		st.Transparency = o.alpha or 0
		local info = TweenInfo.new(o.dur or 0.6, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
		TweenService:Create(f, info, { Size = UDim2.fromOffset(to.X, to.Y) }):Play()
		local t = TweenService:Create(st, info, { Transparency = 1, Thickness = 0 })
		t.Completed:Connect(function()
			f:Destroy()
		end)
		t:Play()
	end)
end

-- energy ring pulled inward (build-up): starts big and faint, shrinks onto the point and brightens
-- o = { pos, from = Vector2, to = Vector2, dur, color, thick, z }
function RevealFx.Implode(parent, o)
	local from = o.from or Vector2.new(560, 560)
	local f, st = ring(parent, o, from)
	st.Thickness = 1
	st.Transparency = 0.95
	local to = o.to or Vector2.new(30, 30)
	local info = TweenInfo.new(o.dur or 0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	TweenService:Create(f, info, { Size = UDim2.fromOffset(to.X, to.Y) }):Play()
	local t = TweenService:Create(st, info, { Transparency = 0.1, Thickness = o.thick or 6 })
	t.Completed:Connect(function()
		f:Destroy()
	end)
	t:Play()
end

-- full-size flash that fades out; o = { color, from, dur, z, corner }
function RevealFx.Flash(parent, o)
	o = o or {}
	local f = make("Frame", { Name = "FxFlash", Size = UDim2.fromScale(1, 1), BackgroundColor3 = o.color or WHITE, BackgroundTransparency = o.from or 0,
		BorderSizePixel = 0, ZIndex = o.z or 1 }, parent)
	if o.corner then
		make("UICorner", { CornerRadius = UDim.new(0, o.corner) }, f)
	end
	local t = TweenService:Create(f, TweenInfo.new(o.dur or 0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 })
	t.Completed:Connect(function()
		f:Destroy()
	end)
	t:Play()
end

-- shine sweep: a UIGradient's Offset runs from -1 to 1 over `dur`, then waits `pause`; repeats until cancelled
-- or the gradient is destroyed. Returns a handle with :Cancel() (like a tween, so tween lists can hold it).
function RevealFx.Sweep(gradient, dur, pause)
	dur, pause = dur or 0.8, pause or 1
	local handle = { alive = true }
	local current
	function handle.Cancel()
		handle.alive = false
		if current then
			current:Cancel()
			current = nil
		end
	end
	task.spawn(function()
		while handle.alive and gradient.Parent do
			gradient.Offset = Vector2.new(-1, 0)
			current = TweenService:Create(gradient, TweenInfo.new(dur, Enum.EasingStyle.Linear), { Offset = Vector2.new(1, 0) })
			current:Play()
			task.wait(dur + pause)
		end
		current = nil
	end)
	return handle
end

-- transparency curve of a shine band (transparent everywhere but a soft stripe in the middle)
function RevealFx.ShineBand(peak, width)
	local w = width or 0.12
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(math.max(0.001, 0.5 - w), 1), NumberSequenceKeypoint.new(0.5, peak or 0.3),
		NumberSequenceKeypoint.new(math.min(0.999, 0.5 + w), 1), NumberSequenceKeypoint.new(1, 1),
	})
end

local STARS = { "★", "✦" }

-- confetti + star burst with gravity. o = { at = UDim2 origin, count, colors = { Color3 }, power, z, spread (radians, nil = all round) }
-- Returns stop(): removes every piece at once (also happens by itself when the layer is destroyed).
function RevealFx.Burst(parent, o)
	o = o or {}
	local n = o.count or RevealFx.Count()
	local at = o.at or UDim2.fromScale(0.5, 0.5)
	local colors = o.colors or { WHITE }
	local power = o.power or 1
	local pieces = {}
	for i = 1, n do
		local c = colors[(i - 1) % #colors + 1]
		local star = i % 3 == 0
		local g
		if star then
			local sz = math.random(18, 30)
			g = make("TextLabel", { BackgroundTransparency = 1, Text = STARS[math.random(1, #STARS)], Font = Enum.Font.FredokaOne, TextSize = sz, TextColor3 = c,
				AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(sz, sz), Position = at, ZIndex = o.z or 1 }, parent)
		else
			g = make("Frame", { BackgroundColor3 = c, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(10, 6),
				Position = at, ZIndex = o.z or 1 }, parent)
		end
		local a = o.spread and (-math.pi / 2 + (math.random() - 0.5) * o.spread) or math.random() * math.pi * 2
		local sp = (260 + math.random() * 420) * power
		table.insert(pieces, {
			g = g, star = star, x = 0, y = 0, vx = math.cos(a) * sp, vy = math.sin(a) * sp - 220 * power,
			rot = math.random() * 360, vr = (math.random() - 0.5) * 900, w = math.random(8, 14), h = math.random(4, 7),
			ph = math.random() * 6, life = 1.1 + math.random() * 0.8, t = 0,
		})
	end
	local conn
	local function stop()
		if conn then
			conn:Disconnect()
			conn = nil
		end
		for _, p in ipairs(pieces) do
			p.g:Destroy()
		end
		table.clear(pieces)
	end
	conn = RunService.RenderStepped:Connect(function(dt)
		if not parent.Parent then
			stop()
			return
		end
		dt = math.min(dt, 1 / 20)
		local alive = 0
		local drag = math.exp(-dt * 1.6)
		for _, p in ipairs(pieces) do
			if p.t < p.life then
				p.t = p.t + dt
				alive = alive + 1
				p.vx = p.vx * drag
				p.vy = p.vy * drag + 1100 * dt
				p.x = p.x + p.vx * dt
				p.y = p.y + p.vy * dt
				p.rot = p.rot + p.vr * dt
				local g = p.g
				g.Position = UDim2.new(at.X.Scale, at.X.Offset + p.x, at.Y.Scale, at.Y.Offset + p.y)
				g.Rotation = p.rot
				local fade = math.clamp((p.t / p.life - 0.65) / 0.35, 0, 1)
				if p.star then
					g.TextTransparency = fade
				else
					-- flutter: the strip turns over (its width swings through zero)
					g.Size = UDim2.fromOffset(math.max(1, p.w * math.abs(math.cos(p.ph + p.t * 9))), p.h)
					g.BackgroundTransparency = fade
				end
				if p.t >= p.life then
					g.Visible = false
				end
			end
		end
		if alive == 0 then
			stop()
		end
	end)
	return stop
end

-- White smoke puffs around a screen point (the lit headlight: the close-up camera looks straight at it).
-- o = { at = UDim2, count, from (px), to (px), dur, z, alpha }. The puffs grow, drift up and out, turn and fade;
-- each one destroys itself when its tween ends, and all of them go with the parent frame.
local SMOKE_FALLBACK = "rbxasset://textures/particles/smoke_main.dds"
function RevealFx.SmokeImage()
	return (Icons and Icons.Get("fx_smoke")) or SMOKE_FALLBACK
end

function RevealFx.Smoke(parent, at, o)
	o = o or {}
	local level = RevealFx.Level()
	local n = o.count or (level == "LOW" and 6 or level == "MED" and 8 or 10)
	local image = RevealFx.SmokeImage()
	local from, to = o.from or 40, o.to or 220
	for i = 1, n do
		local delay = (i - 1) * (o.stagger or 0.06)
		later(parent, delay, function()
			local s0 = from * (0.7 + math.random() * 0.6)
			local s1 = to * (0.65 + math.random() * 0.55)
			local dx = (math.random() - 0.5) * 2 * (o.spread or 150)
			local dy = -(50 + math.random() * (o.rise or 150))
			local puff = make("ImageLabel", { Name = "FxSmoke", BackgroundTransparency = 1, Image = image, ImageColor3 = WHITE,
				ImageTransparency = o.alpha or (0.15 + math.random() * 0.2), AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(at.X.Scale, at.X.Offset + dx * 0.12, at.Y.Scale, at.Y.Offset + dy * 0.1),
				Size = UDim2.fromOffset(s0, s0), Rotation = math.random(0, 359), ZIndex = o.z or 63 }, parent)
			local dur = (o.dur or 1.5) * (0.8 + math.random() * 0.4)
			local spin = (math.random() < 0.5 and -1 or 1) * (40 + math.random() * 80)
			TweenService:Create(puff, TweenInfo.new(dur, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
				Size = UDim2.fromOffset(s1, s1), Rotation = puff.Rotation + spin,
				Position = UDim2.new(at.X.Scale, at.X.Offset + dx, at.Y.Scale, at.Y.Offset + dy),
			}):Play()
			local fade = TweenService:Create(puff, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { ImageTransparency = 1 })
			fade.Completed:Connect(function()
				puff:Destroy()
			end)
			fade:Play()
		end)
	end
end

-- Real white smoke at the lamps of a car in the world (the hero shot on the player's own garage car).
-- `points` are car-local (relative to `pivot`), `forward` = the nose in car-local space, `scale` = 1 for a 14-stud car
-- (puffs grow 1 -> 5 studs). Every Attachment is added to `into` (the caller's cleanup list, UI.HideReveal) BEFORE it
-- is parented, so nothing can be left behind. Returns `into`.
function RevealFx.WorldSmoke(holder, pivot, points, forward, scale, into)
	into = into or {}
	if not (holder and holder:IsA("BasePart")) then
		return into
	end
	scale = scale or 1
	for _, p in ipairs(points) do
		local att = Instance.new("Attachment")
		att.Name = "RevealSmoke"
		table.insert(into, att)
		att.Parent = holder
		-- the attachment's +X looks out of the lamp (along the car's nose), +Y stays up
		local at = pivot * p
		att.WorldCFrame = CFrame.fromMatrix(at, pivot:VectorToWorldSpace(forward).Unit, pivot.UpVector)
		local pe = Instance.new("ParticleEmitter")
		pe.Name = "RevealSmoke"
		pe.Texture = SMOKE_FALLBACK
		pe.Color = ColorSequence.new(WHITE)
		pe.LightEmission = 0.2
		pe.LightInfluence = 0.6
		pe.Size = NumberSequence.new(1 * scale, 5 * scale)
		pe.Transparency = NumberSequence.new(0.4, 1)
		pe.Lifetime = NumberRange.new(1.2, 2)
		pe.Rate = RevealFx.Level() == "LOW" and 8 or 16
		pe.Speed = NumberRange.new(1.5 * scale, 3 * scale)
		pe.SpreadAngle = Vector2.new(25, 25)
		pe.EmissionDirection = Enum.NormalId.Right
		pe.Acceleration = Vector3.new(0, 1.2 * scale, 0)
		pe.Drag = 1.5
		pe.Rotation = NumberRange.new(0, 360)
		pe.RotSpeed = NumberRange.new(-40, 40)
		pe.Parent = att
	end
	return into
end

---------------------------------------------------------------- headlight finder
-- Every car has its own headlights. Order of trust:
--   1. HeadlightData[id] (hand-placed from front-view renders, fractions of the body box)
--   2. a scored finder: name + material + colour + transparency + position + size, best cluster per side,
--      focus = the cluster's FRONT FACE
--   3. a guess on the body's front face (the caller raycasts it back onto the body)
-- Coordinates are car-local (relative to the model's pivot = VehicleFactory's Root, nose on +X).
-- frontSign flips the nose to -X when the names say so (head-named parts at -X / tail-named at +X).
local function lname(n)
	return (string.gsub(string.lower(n), "[^%w]", ""))
end
local function tokens(n)
	local t = {}
	for w in string.gmatch(string.lower(n), "%a+") do
		t[w] = true
	end
	return t
end
local function anyIn(n, list)
	for _, k in ipairs(list) do
		if string.find(n, k, 1, true) then
			return true
		end
	end
	return false
end
local STRONG = { "headl", "headlamp", "drl", "projector", "lowbeam", "highbeam", "frontlamp", "frontlight", "lightf", "flight",
	"daylight", "runninglight", "headson" }
local WEAK = { "lamp", "light", "lens", "glass", "beam" }
local REJECT = { "tail", "brake", "rear", "reverse", "indicator", "blinker", "signal", "interior", "dash", "headrest", "headliner",
	"seat", "window", "windshield", "windscreen", "socket", "casing", "carbon", "paint", "plate", "mirror", "wheel", "tire", "tyre",
	"redglass", "turn", "side", "roof", "cabin", "inside", "taillight", "stop" }
local BODY_SKIP = { "wheel", "tire", "tyre", "rim", "mirror", "spoiler", "wing", "hubcap", "caliper", "rotor", "underglow" }
local HEADISH = { "headl", "headlamp", "drl", "frontlamp", "frontlight", "lowbeam", "highbeam" }
local TAILISH = { "tail", "brake", "rearlight", "rearlamp", "reverse" }

function RevealFx.NameScore(name)
	local n, tk = lname(name), tokens(name)
	if anyIn(n, REJECT) then
		return nil
	end
	if anyIn(n, STRONG) or tk.hl or tk.hll or tk.hlr or tk.head or tk.drl then
		return 3
	end
	if anyIn(n, WEAK) then
		return 1
	end
	return 0
end

-- the part's rendered box in car-local space: centre + half extents along the car axes
local function localBox(part, inv)
	local cf, size = part.CFrame, part.Size
	local mesh = part:FindFirstChildWhichIsA("SpecialMesh")
	if mesh then
		if mesh.MeshType ~= Enum.MeshType.FileMesh then
			size = size * mesh.Scale
		end
		cf = cf * CFrame.new(mesh.Offset)
	end
	local l = inv * cf
	local h = size / 2
	local r, u, k = l.RightVector, l.UpVector, l.LookVector
	local e = Vector3.new(
		math.abs(r.X) * h.X + math.abs(u.X) * h.Y + math.abs(k.X) * h.Z,
		math.abs(r.Y) * h.X + math.abs(u.Y) * h.Y + math.abs(k.Y) * h.Z,
		math.abs(r.Z) * h.X + math.abs(u.Z) * h.Y + math.abs(k.Z) * h.Z
	)
	return l.Position, e
end

local function vmin(a, b)
	return Vector3.new(math.min(a.X, b.X), math.min(a.Y, b.Y), math.min(a.Z, b.Z))
end
local function vmax(a, b)
	return Vector3.new(math.max(a.X, b.X), math.max(a.Y, b.Y), math.max(a.Z, b.Z))
end
-- wheels, mirrors, spoilers (or a part inside a "Wheels" / "Mirror" group) do not count for the body box
local function skipped(part, model)
	local o = part
	for _ = 1, 8 do
		if not o or o == model then
			return false
		end
		if anyIn(lname(o.Name), BODY_SKIP) then
			return true
		end
		o = o.Parent
	end
	return false
end

local function visible(part)
	return part:IsA("BasePart") and part.Transparency < 0.98 and part.Name ~= "Root"
end

local function colourScore(c)
	local r, g, b = c.R, c.G, c.B
	if r > 0.45 and g < 0.33 and b < 0.33 then
		return nil -- red: a tail light
	end
	local lo = math.min(r, g, b)
	if lo > 0.68 then
		return 2 -- white / near white
	end
	if r > 0.75 and g > 0.7 and b > 0.4 and b < g then
		return 2 -- pale yellow
	end
	if b > 0.75 and r > 0.55 and g > 0.6 then
		return 2 -- pale blue
	end
	if r > 0.7 and g > 0.3 and g < 0.7 and b < 0.3 then
		return -1 -- amber (indicator)
	end
	return 0
end

-- body box (car-local) without wheels / mirrors / spoilers, and the nose direction
function RevealFx.BodyBox(model, pivot)
	local inv = pivot:Inverse()
	local mn, mx = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
	local all = {}
	for _, part in ipairs(model:GetDescendants()) do
		if visible(part) then
			local pos, e = localBox(part, inv)
			local skip = skipped(part, model)
			table.insert(all, { part = part, pos = pos, e = e, skip = skip })
			if not skip then
				mn, mx = vmin(mn, pos - e), vmax(mx, pos + e)
			end
		end
	end
	if mn.X == math.huge then
		return Vector3.zero, Vector3.one, 1, all
	end
	-- the nose vote uses positions relative to the body centre
	local center, size = (mn + mx) / 2, mx - mn
	local vote = 0
	for _, it in ipairs(all) do
		local n = lname(it.part.Name)
		local dx = it.pos.X - center.X
		if not it.skip and math.abs(dx) > size.X * 0.15 then
			if anyIn(n, HEADISH) and not anyIn(n, { "headrest", "headliner" }) then
				vote += dx > 0 and 1 or -1
			elseif anyIn(n, TAILISH) then
				vote -= dx > 0 and 1 or -1
			end
		end
	end
	-- the installer already puts the nose on +X (CarStoreTool front vote): only a clear majority turns it around
	return center, size, vote <= -3 and -1 or 1, all
end

-- fractions of the body box (front-relative: f forward, u up, r = car's right) <-> car-local point
function RevealFx.FromFraction(frac, center, size, frontSign)
	return center + Vector3.new(frontSign * frac.X * size.X, frac.Y * size.Y, frontSign * frac.Z * size.Z)
end
function RevealFx.ToFraction(p, center, size, frontSign)
	local d = p - center
	return Vector3.new(frontSign * d.X / size.X, d.Y / size.Y, frontSign * d.Z / size.Z)
end

local function gapBetween(a, b)
	local d = (a.pos - b.pos)
	local g = Vector3.new(math.abs(d.X) - a.e.X - b.e.X, math.abs(d.Y) - a.e.Y - b.e.Y, math.abs(d.Z) - a.e.Z - b.e.Z)
	return math.max(g.X, g.Y, g.Z, 0)
end

-- small, lamp-coloured parts whose box holds (or nearly holds) the point `p`: at most two, the smallest first
local function lensAt(all, p, size)
	local pad = size.X * 0.02
	local hits = {}
	for _, it in ipairs(all) do
		local e = it.e
		local d = p - it.pos
		if not it.skip and math.abs(d.X) <= e.X + pad and math.abs(d.Y) <= e.Y + pad and math.abs(d.Z) <= e.Z + pad
			and e.X * 2 < size.X * 0.25 and e.Y * 2 < size.Y * 0.3 and e.Z * 2 < size.Z * 0.35
			and RevealFx.NameScore(it.part.Name) and colourScore(it.part.Color) then
			table.insert(hits, { part = it.part, v = e.X * e.Y * e.Z })
		end
	end
	table.sort(hits, function(a, b)
		return a.v < b.v
	end)
	local out = {}
	for i = 1, math.min(2, #hits) do
		out[i] = hits[i].part
	end
	return out
end

-- Pure analysis (no rendering): used by HeadlightRig and by tools/headlight_audit.luau.
-- Returns { frontSign, center, size (body box), lamps = { [1] = right, [2] = left }, common = { parts } }
-- lamp = { focus (car-local), parts = { BasePart }, score, source = "data" | "finder" | "mirror" | "bar" | "guess" }
-- [1] is the car's RIGHT lamp = the one on the viewer's LEFT in the front close-up (lit first).
function RevealFx.FindHeadlights(model, pivot, id)
	local center, size, frontSign, all = RevealFx.BodyBox(model, pivot)
	local L, H, W = size.X, size.Y, size.Z
	local sides = { {}, {} }
	local common = {}
	for _, it in ipairs(all) do
		local part = it.part
		local ns = not it.skip and RevealFx.NameScore(part.Name)
		local cs = ns and colourScore(part.Color)
		if ns and cs then
			local score = ns + cs
			local optic = part.Material == Enum.Material.Neon or part.Material == Enum.Material.Glass
			local clear = part.Transparency >= 0.05 and part.Transparency <= 0.9
			if optic then
				score += 2
			end
			if part.Reflectance > 0.3 then
				score += 1
			end
			if clear then
				score += 1
			end
			-- colour alone is not a lamp (white body panels, chrome): a lamp-like name, material or glass is needed
			if ns == 0 and not optic and not clear then
				score = 0
			end
			if string.find(lname(part.Name), "fog", 1, true) then
				score -= 2
			end
			local f = frontSign * (it.pos.X - center.X)
			local h = (it.pos.Y - (center.Y - H / 2)) / H
			local r = frontSign * (it.pos.Z - center.Z)
			local e = it.e
			if score >= 3 and f > 0.25 * L and h >= 0.22 and h <= 0.78 and e.X * 2 < 0.32 * L and e.Y * 2 < 0.4 * H then
				local entry = { part = part, pos = it.pos, e = e, score = score, f = f }
				if math.abs(r) > 0.12 * W and math.abs(r) < 0.55 * W and e.Z * 2 < 0.45 * W then
					table.insert(sides[r > 0 and 1 or 2], entry)
				elseif math.abs(r) <= 0.12 * W and e.Z * 2 > 0.35 * W and e.Z * 2 <= 1.04 * W then
					table.insert(common, entry)
				end
			end
		end
	end

	local gap = math.max(0.25, L * 0.07)
	local function bestCluster(list)
		table.sort(list, function(a, b)
			if a.score ~= b.score then
				return a.score > b.score
			end
			return a.f > b.f
		end)
		local used, best = {}, nil
		for i, seed in ipairs(list) do
			if not used[i] then
				used[i] = true
				local members = { seed }
				local grew = true
				while grew do
					grew = false
					for j, o in ipairs(list) do
						if not used[j] then
							for _, m in ipairs(members) do
								if gapBetween(m, o) < gap then
									used[j] = true
									table.insert(members, o)
									grew = true
									break
								end
							end
						end
					end
				end
				local cs = seed.score + math.min(2, 0.5 * (#members - 1))
				if not best or cs > best.score then
					best = { members = members, score = cs }
				end
			end
		end
		return best
	end
	-- the front face of a cluster: the furthest point along the nose, centred on the cluster
	local function frontFace(members)
		local mn, mx = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
		for _, m in ipairs(members) do
			mn, mx = vmin(mn, m.pos - m.e), vmax(mx, m.pos + m.e)
		end
		local c = (mn + mx) / 2
		return Vector3.new(frontSign > 0 and mx.X or mn.X, c.Y, c.Z)
	end

	local lamps = {}
	local data = HeadlightData and id and HeadlightData[id]
	for i = 1, 2 do
		local cl = bestCluster(sides[i])
		local lamp = { parts = {}, score = 0 }
		if cl then
			lamp.focus, lamp.score, lamp.source = frontFace(cl.members), cl.score, "finder"
			for _, m in ipairs(cl.members) do
				table.insert(lamp.parts, m.part)
			end
		end
		local frac = data and (i == 1 and data.R or data.L)
		if frac then
			local p = RevealFx.FromFraction(frac, center, size, frontSign)
			-- keep the finder's meshes only when they sit on the hand-placed lamp; else the small part(s) right
			-- there (the lamp's own housing / lens mesh) light up, else the textured front is shown (UI.ShowReveal)
			if not (lamp.focus and (lamp.focus - p).Magnitude < L * 0.12) then
				lamp.parts = lensAt(all, p, size)
			end
			lamp.focus, lamp.source = p, "data"
		end
		lamps[i] = lamp
	end
	local commonParts = {}
	for _, c in ipairs(common) do
		table.insert(commonParts, c.part)
	end
	for i = 1, 2 do
		local lamp, other = lamps[i], lamps[3 - i]
		if not lamp.focus then
			local side = i == 1 and 1 or -1
			if #common > 0 then
				local face = frontFace(common)
				local half = 0
				for _, c in ipairs(common) do
					half = math.max(half, math.abs(c.pos.Z - center.Z) + c.e.Z)
				end
				-- a bar curves back towards its ends: the lamps sit a little behind its front-most point
				local depth = 0
				for _, c in ipairs(common) do
					depth = math.max(depth, c.e.X)
				end
				lamp.focus = Vector3.new(face.X - frontSign * depth * 0.6, face.Y, center.Z + frontSign * side * half * 0.8)
				lamp.source, lamp.shared = "bar", true
			elseif other.focus and other.source ~= "guess" then
				lamp.focus = Vector3.new(other.focus.X, other.focus.Y, 2 * center.Z - other.focus.Z)
				lamp.source = "mirror"
			else
				lamp.focus = center + Vector3.new(frontSign * L * 0.5, H * 0.05, frontSign * side * W * 0.31)
				lamp.source = "guess"
			end
		end
	end
	return { frontSign = frontSign, center = center, size = size, lamps = lamps, common = commonParts }
end

local function copyLens(part, parent)
	local lens = part:Clone()
	if not lens then
		return
	end
	for _, child in ipairs(lens:GetChildren()) do
		if child:IsA("SpecialMesh") then
			child.TextureId = ""
		else
			child:Destroy()
		end
	end
	if lens:IsA("MeshPart") then
		lens.TextureID = ""
	end
	lens.Anchored, lens.CanCollide, lens.CanTouch, lens.CanQuery = true, false, false, false
	lens.Material, lens.Color, lens.Transparency = Enum.Material.Neon, Color3.fromRGB(225, 241, 255), 1
	lens.Parent = parent
	return { part = lens, alpha = 0.08 }
end

-- Builds the lit lens copies (Neon, hidden until lit) in `parent` (the "Headlights" viewport).
-- The model sits at its pivot = identity (UI.ShowReveal), so car-local = viewport world.
-- Returns lamps ({ focus, surfaces, shared, source }), the shared light-bar surfaces, and the analysis.
function RevealFx.HeadlightRig(model, parent, scene, id)
	local pivot = model:GetPivot()
	local found = RevealFx.FindHeadlights(model, pivot, id)
	local commonSurfaces = {}
	local anyShared = found.lamps[1].shared or found.lamps[2].shared
	if anyShared then
		for _, part in ipairs(found.common) do
			local surface = copyLens(part, parent)
			if surface then
				table.insert(commonSurfaces, surface)
			end
		end
	end
	local lamps = {}
	for i, lamp in ipairs(found.lamps) do
		local surfaces = {}
		for _, part in ipairs(lamp.parts) do
			local surface = copyLens(part, parent)
			if surface then
				table.insert(surfaces, surface)
			end
		end
		local focus = pivot * lamp.focus
		if lamp.source == "guess" and scene then
			-- no lens anywhere: put the target on the body's real front surface
			local out = pivot:VectorToWorldSpace(Vector3.new(found.frontSign * found.size.X * 0.25, 0, 0))
			local hit = scene:Raycast(focus + out, -out * 2.5)
			if hit then
				focus = hit.Position
			end
		end
		lamps[i] = { focus = focus, local_ = lamp.focus, surfaces = surfaces, shared = lamp.shared and #commonSurfaces > 0,
			source = lamp.source, score = lamp.score }
	end
	return lamps, commonSurfaces, found
end

return RevealFx
