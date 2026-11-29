-- CUE HUNTERS signature shot: "Rack Halo + Runway Ignition" (client). From pressing SHOOT until the cue ball rolls:
--   0.00-0.30  a rune ring opens under the player, an energy pillar in the cue's colour rises
--   0.10-0.45  the 15 balls of a rack appear as glowing spirits and orbit the player like planets
--   0.45-0.70  they fly in front of the cue ball and snap into a spectral triangle rack
--   0.45-0.85  (own shot) the long table's edges ignite in a wave, world by world in each world's colour, up to the
--              table this shot will reach - you see how far it goes before you hit
--   release    the spectral rack breaks outward like a real break shot, the ring bursts, the runway fades
-- Intensity grows with the cue tier. Everything is local, short-lived and removed by Stop().
local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local C = require(RS.Shared.Config)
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

local function part(folder, size, color, shape)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Material, p.Color, p.Size = Enum.Material.Neon, color, size
	if shape then p.Shape = shape end
	p.Parent = folder
	return p
end

-- o = { start = cue-ball position, dir = shot direction (unit), root = HumanoidRootPart or nil, accent = Color3,
--       tier = 0..1, mine = bool, dist = studs the ball will travel }
function A.Start(o)
	local folder = Instance.new("Folder")
	folder.Name = "ShotAura"
	folder.Parent = workspace
	local k = math.clamp(o.tier or 0, 0, 1)
	local accent = o.accent or WHITE
	local feet = o.root and (o.root.Position - V(0, 2.9, 0)) or (o.start - o.dir * 6 - V(0, 2.5, 0))
	local S = { folder = folder, released = false }

	-- 1) rune ring under the player (Blender "AuraRing"; a neon disc ring if the mesh is missing)
	local ring = MeshBuilder.Create("AuraRing", CFrame.new(feet + V(0, 0.06, 0)), { Glow = accent }, 1)
	if ring then
		ring.Parent = folder
	else
		ring = part(folder, V(0.1, 9, 9), accent, Enum.PartType.Cylinder)
		ring.CFrame = CFrame.new(feet + V(0, 0.06, 0)) * CFrame.Angles(0, 0, math.pi / 2)
		ring.Transparency = 0.35
	end
	local ringBase = ring.Size
	ring.Size = ringBase * 0.05
	-- 2) energy pillar: flames rising around the player in the cue colour
	local pillar = part(folder, V(4, 0.2, 4), accent)
	pillar.Transparency = 1
	pillar.CFrame = CFrame.new(feet + V(0, 0.2, 0))
	local flames = Instance.new("ParticleEmitter")
	flames.Color = ColorSequence.new(accent:Lerp(WHITE, 0.5), accent)
	flames.LightEmission, flames.Rate = 1, 0
	flames.Lifetime, flames.Speed = NumberRange.new(0.5, 0.9), NumberRange.new(6, 10 + 10 * k)
	flames.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9 + k), NumberSequenceKeypoint.new(1, 0) })
	flames.Transparency = NumberSequence.new(0.2, 1)
	flames.SpreadAngle, flames.EmissionDirection = Vector2.new(6, 6), Enum.NormalId.Top
	flames.Shape, flames.ShapeStyle = Enum.ParticleEmitterShape.Cylinder, Enum.ParticleEmitterShapeStyle.Surface
	flames.Parent = pillar
	local glow = Instance.new("PointLight")
	glow.Color, glow.Range, glow.Brightness, glow.Parent = accent, 14, 0, pillar
	-- 3) the 15 rack spirits
	local spirits = {}
	local right = o.dir:Cross(V(0, 1, 0)).Unit
	for i = 1, 15 do
		local b = part(folder, V(0.9, 0.9, 0.9), RACK[i], Enum.PartType.Ball)
		b.Transparency = 1
		local trail = Instance.new("Trail")
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Position, a1.Position, a0.Parent, a1.Parent = V(0, 0.3, 0), V(0, -0.3, 0), b, b
		trail.Attachment0, trail.Attachment1, trail.Lifetime, trail.LightEmission = a0, a1, 0.25, 1
		trail.Color, trail.Transparency = ColorSequence.new(RACK[i], WHITE), NumberSequence.new(0.3, 1)
		trail.Parent = b
		-- rack slot: row r (1..5), position c in the row; the apex points at the table
		local r = 1
		while r * (r + 1) / 2 < i do r += 1 end
		local c = i - (r - 1) * r / 2
		local slot = o.start + o.dir * (2.4 + (r - 1) * 0.8) + right * ((c - (r + 1) / 2) * 0.92) + V(0, 0.15, 0)
		spirits[i] = { p = b, a = i * math.pi * 2 / 15, h = 1 + (i % 5) * 0.7, slot = slot, v = Vector3.zero }
	end
	-- 4) runway: the long table's edges light up to the reached table (own shot only)
	local strips = {}
	if o.mine and o.dist then
		local T = C.Table
		local reach = math.clamp(math.ceil(o.dist / T.SegmentLength), 1, #C.Tables)
		for z = 1, reach do
			local col = C.Tables[z][2]
			for _, s in { -1, 1 } do
				local p = part(folder, V(0.3, 0.18, T.SegmentLength - 2), col)
				p.CFrame = CFrame.new(s * (T.Width / 2 - 0.9), T.FeltY + 0.75, T.StartZ + (z - 0.5) * T.SegmentLength)
				p.Transparency = 1
				table.insert(strips, { p = p, at = (z - 1) / math.max(1, reach) })
			end
		end
		S.reach = reach
	end

	function S.Update(u) -- u = 0..1 over the windup
		local open = smooth(seg(u, 0, 0.3))
		ring.Size = ringBase * (0.05 + 0.95 * open) * (1 + 0.04 * math.sin(u * 40))
		ring.CFrame = CFrame.new(feet + V(0, 0.06, 0)) * CFrame.Angles(0, u * (2 + 4 * k), 0) * (ring:IsA("MeshPart") and CFrame.identity or CFrame.Angles(0, 0, math.pi / 2))
		flames.Rate = (20 + 60 * k) * open
		glow.Brightness = (1 + 3 * k) * open
		local gather = smooth(seg(u, 0.45, 0.7))
		local centre = o.root and o.root.Position or feet + V(0, 3, 0)
		for i, s in spirits do
			local appear = smooth(seg(u, 0.1 + i * 0.012, 0.25 + i * 0.012))
			local a = s.a + u * (5 + 3 * k)
			local orbit = centre + V(math.cos(a) * (3.4 + k), s.h - 1.5 + math.sin(a * 2) * 0.4, math.sin(a) * (3.4 + k))
			s.p.Position = orbit:Lerp(s.slot, gather)
			s.p.Transparency = 1 - 0.85 * appear
		end
		for _, st in strips do -- the ignition wave runs toward the horizon
			local lit = smooth(seg(u, 0.45 + st.at * 0.35, 0.5 + st.at * 0.35))
			st.p.Transparency = 1 - 0.75 * lit
		end
	end

	function S.Release() -- the cue hits: the spectral rack breaks, the ring bursts
		if S.released then return end
		S.released = true
		flames:Emit(40 + math.floor(60 * k))
		for _, s in spirits do
			local out = (s.p.Position - o.start)
			out = V(out.X, 0, out.Z)
			s.v = (out.Magnitude > 0.01 and out.Unit or o.dir) * (14 + 10 * math.random()) + V(0, 4 + 4 * math.random(), 0)
		end
		TweenService:Create(ring, TweenInfo.new(0.5, Enum.EasingStyle.Quad), { Size = ringBase * 1.8, Transparency = 1 }):Play()
		TweenService:Create(glow, TweenInfo.new(0.6), { Brightness = 0 }):Play()
		flames.Rate = 0
		local t0 = os.clock()
		task.spawn(function()
			while folder.Parent and os.clock() - t0 < 1.6 do
				local dt = 1 / 60
				for _, s in spirits do
					s.v += V(0, -30, 0) * dt
					s.p.Position += s.v * dt
					s.p.Transparency = math.min(1, s.p.Transparency + dt * 0.9)
				end
				for _, st in strips do st.p.Transparency = math.min(1, st.p.Transparency + dt * 0.5) end
				task.wait()
			end
			S.Stop()
		end)
	end

	function S.Stop()
		if folder.Parent then folder:Destroy() end
	end

	return S
end

return A
