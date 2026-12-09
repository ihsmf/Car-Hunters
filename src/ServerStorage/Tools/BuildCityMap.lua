local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MapConfig = require(Shared:WaitForChild("MapConfig"))
local PartConfig = require(Shared:WaitForChild("PartConfig"))
local CarConfig = require(Shared:WaitForChild("CarConfig"))
local BaseLayout = require(Shared:WaitForChild("BaseLayout"))
local TrafficMath = require(Shared:WaitForChild("TrafficMath"))
local ModelSizes = require(Shared:WaitForChild("ModelSizes"))
local VehicleFactory = require(Shared:WaitForChild("VehicleFactory"))
local Prefabs = require(script.Parent:WaitForChild("MapPrefabs"))
local GarageKit = require(Shared:WaitForChild("GarageKit"))
local GarageStyle = GarageKit.Style
local function GarageBay(slotsFolder, model, bcf, n, topY)
	return GarageKit.Bay(slotsFolder, model, bcf, n, topY)
end

local C = Color3.fromRGB
local M = Enum.Material
local Part, Label = Prefabs.Part, Prefabs.Label
local pick, rr = Prefabs.Pick, Prefabs.RR
local HW = MapConfig.MapHalfWidth -- v31: run zones (narrowed); the plaza and the arenas use PHW
local PHW = MapConfig.PlazaHalfWidth
local KX = HW / PHW -- inner decor / spawn x values scale with the narrowing
local function nx(x)
	return math.floor(x * KX + 0.5)
end
local CYL = Enum.PartType.Cylinder
local TL = MapConfig.TunnelLength
local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2)

local Build = {}

local TYPE_FOLDERS = { "Ground", "Roads", "Sidewalks", "Buildings", "StreetProps", "ZoneGates", "Bases", "TrafficRoutes", "PartSpawnPoints" }
local ALL_SECTIONS = { "World", "Plaza" }
local ZONE_OF = {}
for _, zid in ipairs(MapConfig.ZoneOrder) do
	table.insert(ALL_SECTIONS, string.upper(zid))
	ZONE_OF[string.upper(zid)] = zid
end

local function getRoot()
	local root = Workspace:FindFirstChild("GeneratedMap")
	if not root then
		root = Instance.new("Folder")
		root.Name = "GeneratedMap"
		root.Parent = Workspace
	end
	for _, name in ipairs(TYPE_FOLDERS) do
		if not root:FindFirstChild(name) then
			local f = Instance.new("Folder")
			f.Name = name
			f.Parent = root
		end
	end
	return root
end

local function clearSection(root, section)
	for _, name in ipairs(TYPE_FOLDERS) do
		local sub = root[name]:FindFirstChild(section)
		if sub then
			sub:Destroy()
		end
	end
end

local function newFolders(section)
	local t = {}
	for _, name in ipairs(TYPE_FOLDERS) do
		local f = Instance.new("Folder")
		f.Name = section
		t[name] = f
	end
	return t
end

local function inFootprint(foot, x, z, margin)
	for _, r in ipairs(foot) do
		if x > r.x1 - margin and x < r.x2 + margin and z > r.z1 - margin and z < r.z2 + margin then
			return true
		end
	end
	return false
end

local WHITE = C(240, 240, 245)
local YELLOW = C(255, 205, 40)

-- v32 signs (MapConfig.Signs): padded text lines on a part face. Equal-size lines by default; with `sub` the first line
-- is the big one and the rest share the small size (arch: district name + checkpoint line). Each line is TextScaled
-- but capped at the size the longest line fits at, so nothing is clipped and every line reads at the same size.
-- The part gets attributes SignText ("line / line") and SignTextH (studs, the smallest line) for the checks.
local FACE_W = {
	[Enum.NormalId.Front] = "XY", [Enum.NormalId.Back] = "XY", [Enum.NormalId.Left] = "ZY", [Enum.NormalId.Right] = "ZY",
	[Enum.NormalId.Top] = "XZ", [Enum.NormalId.Bottom] = "XZ",
}
local function SignText(part, face, lines, color, sub)
	local S = MapConfig.Signs
	local ax = FACE_W[face]
	local w, h = part.Size[string.sub(ax, 1, 1)], part.Size[string.sub(ax, 2, 2)]
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Gui"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 24
	gui.LightInfluence = 0
	gui.Parent = part
	-- line boxes (fractions of the inner height) and their text size in studs
	local innerH = h - 2 * S.pad
	local boxes, sizes = {}, {}
	if sub then
		local A = S.arch
		local share = A.nameH / (A.nameH + A.subH)
		boxes[1] = share
		sizes[1] = MapConfig.SignTextSize({ lines[1] }, w, 2 * S.pad + innerH * share)
		local rest = { table.unpack(lines, 2) }
		for i = 2, #lines do
			boxes[i] = (1 - share) / #rest
			sizes[i] = math.min(MapConfig.SignTextSize(rest, w, 2 * S.pad + innerH * (1 - share)), sizes[1] * 0.6)
		end
	else
		local s = MapConfig.SignTextSize(lines, w, h)
		for i = 1, #lines do
			boxes[i], sizes[i] = 1 / #lines, s
		end
	end
	local y = S.pad / h
	local minSize = math.huge
	local first
	for i, t in ipairs(lines) do
		local l = Instance.new("TextLabel")
		l.Name = (i == 1) and "Label" or ("Label" .. i)
		l.BackgroundTransparency = 1
		l.Position = UDim2.fromScale(S.pad / w, y)
		l.Size = UDim2.fromScale(1 - 2 * S.pad / w, innerH / h * boxes[i])
		l.TextColor3 = color or C(255, 255, 255)
		l.Font = Enum.Font.LuckiestGuy
		l.TextScaled = true
		l.TextWrapped = false
		l.Text = t
		local cap = Instance.new("UITextSizeConstraint")
		cap.MaxTextSize = math.clamp(math.floor(sizes[i] * gui.PixelsPerStud), 1, 100)
		cap.Parent = l
		l.Parent = gui
		y = y + innerH / h * boxes[i]
		minSize = math.min(minSize, cap.MaxTextSize / gui.PixelsPerStud)
		first = first or l
	end
	part:SetAttribute("SignText", table.concat(lines, " / "))
	part:SetAttribute("SignTextH", math.floor(minSize * 100) / 100)
	return first
end

-- v32: a low, wide hazard board on two short legs at a MapConfig.HazardSignSpot (beside the crossing, never on the path)
local HAZARD_COLOR = {
	laneChange = C(255, 180, 30), packs = C(255, 210, 40), packsSide = C(255, 210, 40), drift = C(255, 120, 170),
	island = C(90, 210, 120), gust = C(255, 160, 50), barrier = C(255, 200, 40), tug = C(255, 205, 40),
	flood = C(120, 170, 255), bridge = C(60, 170, 230), rush = C(255, 120, 40),
}
local function hazardBoard(ctx, sp, key)
	local f = ctx.f
	local H = MapConfig.Signs.hazard
	local lines = MapConfig.Signs.text[key]
	local ground = sp.flat and 0.8 or 0
	local cf = CFrame.new(sp.x, H.top - H.h / 2, sp.z) * CFrame.Angles(0, sp.yaw, 0)
	local sign = Part(f.StreetProps, "HazardSign", Vector3.new(H.w, H.h, 0.5), cf, HAZARD_COLOR[key] or YELLOW, M.SmoothPlastic)
	sign:SetAttribute("Sign", key)
	local legH = H.top - H.h - ground
	for _, lx in ipairs({ -(H.w / 2 - 1.6), H.w / 2 - 1.6 }) do
		Part(f.StreetProps, "HazardSignLeg", Vector3.new(0.5, legH, 0.4), cf * CFrame.new(lx, -H.h / 2 - legH / 2, 0.45), C(52, 56, 64), M.Metal)
	end
	SignText(sign, Enum.NormalId.Front, lines, C(20, 20, 24))
	SignText(sign, Enum.NormalId.Back, lines, C(20, 20, 24))
	table.insert(ctx.foot, { x1 = sp.x1 - 1, x2 = sp.x2 + 1, z1 = sp.z1 - 1, z2 = sp.z2 + 1 })
	return sign
end

-- nothing tall (lamps, trees, posts) within `d` studs of a crossing line
local function nearCrossing(x, d)
	for _, cx in ipairs(MapConfig.CrossingXs()) do
		if math.abs(x - cx) < d then
			return cx
		end
	end
	return nil
end

-- v23 skyline: background buildings outside the perimeter wall, two depth rows along the whole map (plaza included).
-- Blender models Skyline_* (ModelService installs them by their ModelIds name); a missing one falls back to a plain
-- box tower. Pure scenery: no collision/touch/query, no shadows, tagged "Skyline" with attribute Row (the client
-- drops row 2 on LOW graphics, see Perf).
local SKYLINE = { "Skyline_Office", "Skyline_Apartment", "Skyline_Deco", "Skyline_Parking", "Skyline_Tank", "Skyline_Billboard",
	"Skyline_Stepped", "Skyline_Warehouse", "Skyline_Hotel", "Skyline_Radio" }
-- rows by the INNER edge (towards the playfield) so any footprint stays clear of the wall, tunnels and cranes
-- (tunnel mouths end at |x| 242); the far row is scaled up a little
local SKY_ROWS = { { edge = { 244, 262 }, scale = { 0.8, 1.0 }, gap = { 8, 20 } }, { edge = { 336, 360 }, scale = { 1.1, 1.3 }, gap = { 14, 30 } } }
-- plain box tower filling the given footprint (used when the Blender model is not loaded)
local function skyFallback(parent, pos, size, row, rng, pal)
	local m = Instance.new("Model")
	m.Name = "Skyline_Box"
	local h = (row == 1) and rr(rng, 40, 90) or rr(rng, 70, 140)
	local cf = CFrame.new(pos)
	Part(m, "Backdrop", Vector3.new(size, h, size * 0.8), cf * CFrame.new(0, h / 2, 0), pick(rng, pal.buildings), M.SmoothPlastic, { cast = false })
	for y = 8, h - 6, row == 1 and 8 or 12 do
		Part(m, "BackdropWindows", Vector3.new(size + 0.2, 2.6, size * 0.64), cf * CFrame.new(0, y, 0), C(70, 96, 120), M.Glass, { cast = false, collide = false, t = 0.1 })
	end
	m.Parent = parent
	return m
end
local function buildSkyline(ctx)
	local f = ctx.f
	local rng = TrafficMath.NewRng(MapConfig.Seed + 4242) -- own stream: the rest of the World section stays as it was
	local zS, zE = MapConfig.StartZ, MapConfig.EndZ
	-- keep the road corridors free (traffic loops run on past the tunnel mouths), and the industrial cranes
	-- outside the wall (buildZone: x -(PHW + 40) at mid - 60, x +(PHW + 40) at mid + 60; counterweight reaches 11 out)
	local cranes = { [-1] = {}, [1] = {} }
	for _, zid in ipairs(MapConfig.ZoneOrder) do
		local zone = MapConfig.Zones[zid]
		if zone.style == "industrial" then
			local mid = (zone.zMin + zone.zMax) / 2
			table.insert(cranes[-1], mid - 60)
			table.insert(cranes[1], mid + 60)
		end
	end
	local function blocked(sx, row, z1, z2)
		for _, r in ipairs(MapConfig.Roads) do
			if z2 > r.z - r.width / 2 - 6 and z1 < r.z + r.width / 2 + 6 then
				return true
			end
		end
		if row == 1 then
			for _, cz in ipairs(cranes[sx]) do
				if z2 > cz - 8 and z1 < cz + 8 then
					return true
				end
			end
		end
		return false
	end
	local plazaPal = { buildings = { C(120, 130, 150), C(150, 160, 180), C(170, 160, 150) } }
	for _, sx in ipairs({ -1, 1 }) do
		for row, R in ipairs(SKY_ROWS) do
			local z = zS - 60 + rr(rng, 0, 30)
			while z < zE + 60 do
				local name = pick(rng, SKYLINE)
				local scale = rr(rng, R.scale[1], R.scale[2])
				local info = ModelSizes[name]
				-- footprint side: the larger of w/d, so any of the four 90-degree turns fits the same slot
				local foot = ((info and info.w) and math.max(info.w, info.d or info.w) or 36) * scale
				local zc = z + foot / 2
				local x = sx * (rr(rng, R.edge[1], R.edge[2]) + foot / 2)
				local yaw = math.floor(rng() * 4) * math.pi / 2
				local cf = CFrame.new(x, -1.3, zc) * CFrame.Angles(0, yaw, 0)
				if blocked(sx, row, zc - foot / 2, zc + foot / 2) then
					z = z + 12 -- slide on until the street is passed
				else
					local m = Prefabs.FromTemplate(name, f.Buildings, cf, { scale = scale })
					if not m then
						local zone = MapConfig.ZoneAt(zc)
						local pal = (zone == "plaza") and plazaPal or MapConfig.Zones[zone].palette
						m = skyFallback(f.Buildings, Vector3.new(x, -1.3, zc), math.min(foot, 44), row, rng, pal)
					end
					m:SetAttribute("Row", row)
					CollectionService:AddTag(m, "Skyline")
					for _, d in ipairs(m:GetDescendants()) do
						if d:IsA("BasePart") then
							d.CanCollide, d.CanTouch, d.CanQuery, d.CastShadow = false, false, false, false
						end
					end
					z = zc + foot / 2 + rr(rng, R.gap[1], R.gap[2])
				end
			end
		end
	end
end

local function buildWorld(ctx)
	local f = ctx.f
	local zS, zE = MapConfig.StartZ, MapConfig.EndZ
	for z = zS - 700, zE + 700, 2000 do
		local len = math.min(2000, zE + 700 - z)
		Part(f.Ground, "WorldFloor", Vector3.new(2000, 2, len), CFrame.new(0, -2.2, z + len / 2), C(26, 28, 36), M.Concrete)
	end

	local openings = {}
	for _, r in ipairs(MapConfig.Roads) do
		table.insert(openings, { r.z - r.width / 2, r.z + r.width / 2, r })
	end
	table.sort(openings, function(a, b) return a[1] < b[1] end)

	for _, sx in ipairs({ -1, 1 }) do
		local cursor = zS - 2
		local function seg1(a, b)
			local len = b - a
			if len > 0.5 then
				local zm = (a + b) / 2
				local HW = MapConfig.HalfWidthAt(zm) -- v31: plaza / arenas wide, run districts narrow
				local zone = MapConfig.ZoneAt(zm)
				local col = (zone == "plaza") and C(140, 146, 160) or MapConfig.Zones[zone].palette.curb
				-- brick wall with stone piers, a light cap, a district-coloured band and a hedge strip in front
				local BRICK, STONE = C(158, 78, 60), C(214, 206, 192)
				Part(f.Buildings, "PerimeterWall", Vector3.new(4, 24, len), CFrame.new(sx * (HW + 2), 12, zm), BRICK, M.Brick)
				Part(f.Buildings, "WallCap", Vector3.new(4.8, 1, len), CFrame.new(sx * (HW + 2), 24.5, zm), STONE, M.Slate, { collide = false })
				Part(f.Buildings, "WallBand", Vector3.new(4.4, 1.4, len), CFrame.new(sx * (HW + 2), 5, zm), col, M.SmoothPlastic, { collide = false })
				Part(f.Buildings, "WallPlinth", Vector3.new(4.6, 1.6, len), CFrame.new(sx * (HW + 2), 0.8, zm), STONE, M.Slate, { collide = false })
				local n = math.max(1, math.floor(len / 24))
				for k = 0, n do
					local pz = a + k * len / n
					Part(f.Buildings, "WallPier", Vector3.new(6, 26, 6), CFrame.new(sx * (HW + 2), 13, pz), STONE, M.Slate)
					Part(f.Buildings, "PierCap", Vector3.new(7, 1.2, 7), CFrame.new(sx * (HW + 2), 26.6, pz), C(232, 226, 214), M.Slate, { collide = false })
				end
				if len > 10 then
					Part(f.Buildings, "Hedge", Vector3.new(3, 3.2, len - 8), CFrame.new(sx * (HW - 2.5), 1.6, zm), C(72, 140, 70), M.Grass)
				end
			end
		end
		-- v31: split the wall where the width steps; a short cross wall closes each step
		local function seg(a, b)
			for _, st in ipairs(MapConfig.WidthSteps) do
				if st > a + 0.5 and st < b - 0.5 then
					seg1(a, st)
					a = st
				end
			end
			seg1(a, b)
		end
		for _, st in ipairs(MapConfig.WidthSteps) do
			local w = PHW - HW + 4
			Part(f.Buildings, "PerimeterWall", Vector3.new(w, 24, 4), CFrame.new(sx * (HW + w / 2), 12, st), C(158, 78, 60), M.Brick)
			Part(f.Buildings, "WallCap", Vector3.new(w, 1, 4.8), CFrame.new(sx * (HW + w / 2), 24.5, st), C(214, 206, 192), M.Slate, { collide = false })
		end
		for _, o in ipairs(openings) do
			seg(cursor, o[1])
			cursor = o[2]
			local W = o[3].width
			local z0 = o[3].z
			local zone = MapConfig.Zones[o[3].zone]
			Part(f.Buildings, "TunnelLintel", Vector3.new(4, 16, W), CFrame.new(sx * (HW + 2), 18, z0), zone.palette.curb, M.Concrete)
			for k = 0, 7 do
				Part(f.Buildings, "TunnelHazard", Vector3.new(4.5, 0.9, W / 8), CFrame.new(sx * (HW + 2), 10.4, z0 - W / 2 + (k + 0.5) * W / 8), (k % 2 == 0) and C(255, 196, 40) or C(28, 28, 30), M.SmoothPlastic, { collide = false })
			end
			Part(f.Buildings, "TunnelCeiling", Vector3.new(TL, 2, W + 8), CFrame.new(sx * (HW + 2 + TL / 2), 11, z0), C(22, 22, 28), M.Concrete)
			Part(f.Buildings, "TunnelWallA", Vector3.new(TL, 12, 2), CFrame.new(sx * (HW + 2 + TL / 2), 6, z0 + W / 2 + 1), C(22, 22, 28), M.Concrete)
			Part(f.Buildings, "TunnelWallB", Vector3.new(TL, 12, 2), CFrame.new(sx * (HW + 2 + TL / 2), 6, z0 - W / 2 - 1), C(22, 22, 28), M.Concrete)
			Part(f.Buildings, "TunnelBlocker", Vector3.new(2, 16, W), CFrame.new(sx * (HW - 1), 8, z0), C(255, 255, 255), M.SmoothPlastic, { t = 1, cast = false })
		end
		seg(cursor, zE + 2)
	end
	buildSkyline(ctx)
	local crng = ctx.rng
	for _ = 1, math.floor(44 * MapConfig.DecorationDensity + 10) do
		Prefabs.Cloud(f.StreetProps, Vector3.new(rr(crng, -520, 520), rr(crng, 150, 230), rr(crng, zS - 200, zE + 200)), crng)
	end
	for _, ez in ipairs({ zS - 2, zE + 2 }) do
		Part(f.Buildings, "EndWall", Vector3.new(2 * PHW + 8, 24, 4), CFrame.new(0, 12, ez), C(158, 78, 60), M.Brick)
		Part(f.Buildings, "EndWallCap", Vector3.new(2 * PHW + 8, 1, 4.8), CFrame.new(0, 24.5, ez), C(214, 206, 192), M.Slate, { collide = false })
		for x = -PHW, PHW, 24 do
			Part(f.Buildings, "WallPier", Vector3.new(6, 26, 6), CFrame.new(x, 13, ez), C(214, 206, 192), M.Slate)
			Part(f.Buildings, "PierCap", Vector3.new(7, 1.2, 7), CFrame.new(x, 26.6, ez), C(232, 226, 214), M.Slate, { collide = false })
		end
	end
	local fin = Part(f.Buildings, "EndSign", Vector3.new(120, 14, 1.2), CFrame.new(0, 19, zE - 1.5), C(26, 30, 38), M.SmoothPlastic)
	fin:SetAttribute("Sign", "end")
	SignText(fin, Enum.NormalId.Front, { "END OF THE CITY", MapConfig.Signs.text.checkpoint }, C(255, 210, 60), true) -- v32: the last checkpoint's line
end

-- Garage v2: clean showroom. Ground floor is static; floors 2-4 are added by BaseService (GarageFloors).
-- Rule against texture flicker: no two visible faces share a plane; overlays sit >= 0.02 above what they cover.
-- v30: the garage is built at full size in its design frame (BaseLayout.Design) and then shrunk to BaseLayout.Scale
-- around its origin; the throw platform, the terminal and the spawn are added afterwards at full size in front of it.
local function buildBase(ctx, i)
	local f = ctx.f
	local bcf = BaseLayout.GetBaseCFrame(i)
	local model = Instance.new("Model")
	model.Name = string.format("Base%02d", i)
	model:SetAttribute("Index", i)
	local function mk(name, size, off, color, mat, o)
		return Part(model, name, size, bcf * CFrame.new(off), color, mat, o)
	end
	local G = GarageStyle
	local D = BaseLayout.Design
	local PX, PZ = MapConfig.BasePlot.x / 2, MapConfig.BasePlot.z / 2
	local EDGE = D.DeckEdgeX
	local deckW = EDGE + PX -- deck depth along X
	local deckCX = (EDGE - PX) / 2
	local H = D.FloorHeight

	-- floor: polished slab + darker showroom inlay under the deck
	mk("Floor", Vector3.new(PX * 2, 1, PZ * 2), Vector3.new(0, 0, 0), G.floor, M.SmoothPlastic, { refl = 0.04 })
	mk("Inlay", Vector3.new(deckW - 0.88, 0.2, PZ * 2), Vector3.new(deckCX + 0.56, 0.6, 0), G.inlay, M.SmoothPlastic)
	mk("DriveLine", Vector3.new(0.4, 0.2, PZ * 2 - 6), Vector3.new(D.LaneX, 0.6, 0), G.line, M.SmoothPlastic, { collide = false, cast = false })

	local slots = Instance.new("Folder")
	slots.Name = "Slots"
	slots.Parent = model
	for n = 1, BaseLayout.SlotsPerFloor do
		GarageBay(slots, model, bcf, n, 0.7)
	end

	-- shell: charcoal back wall, side fins, white roof deck with black fascia (owner sign lives on it)
	-- walls stop under the roof slab so no faces are shared with it
	mk("BackWall", Vector3.new(2, H - 1, PZ * 2), Vector3.new(-PX + 1, H / 2, 0), G.wall, M.SmoothPlastic)
	for _, s in ipairs({ -1, 1 }) do
		GarageKit.SideWall(mk, deckCX + 1, deckW - 2, 0.5, H, s * (PZ - 0.6), G)
	end
	mk("Roof", Vector3.new(deckW, 1, PZ * 2), Vector3.new(deckCX, H, 0), G.deck, M.SmoothPlastic)
	local fascia = mk("OwnerSign", Vector3.new(1.2, 2.4, PZ * 2 + 0.4), Vector3.new(EDGE + 0.4, H + 0.2, 0), G.frame, M.SmoothPlastic)
	Label(fascia, Enum.NormalId.Right, "FREE GARAGE", C(255, 255, 255))
	local screen = mk("IncomeScreen", Vector3.new(0.4, 2.4, 24), Vector3.new(EDGE + 1.2, H - 2.08, 0), G.frame, M.SmoothPlastic)
	Label(screen, Enum.NormalId.Right, "", C(110, 230, 140))
	for _, z in ipairs({ -PZ + 1, -15, 15, PZ - 1 }) do
		mk("Column", Vector3.new(1.2, H - 1, 1.2), Vector3.new(EDGE - 0.8, H / 2, z), G.frame, M.Metal)
	end
	for _, z in ipairs({ -30, 0, 30 }) do
		local lamp = mk("CeilingLight", Vector3.new(12, 0.24, 1.6), Vector3.new(-31, H - 0.56, z), C(255, 244, 222), M.Neon, { collide = false, cast = false, light = true })
		local sl = Instance.new("SurfaceLight")
		sl.Face = Enum.NormalId.Bottom
		sl.Range = 18
		sl.Brightness = 1.1
		sl.Angle = 100
		sl.Color = C(255, 238, 210)
		sl.Parent = lamp
	end

	-- (v30: no lift any more - the levels are reached in the garage menu, GarageView)
	GarageKit.Dress(model, bcf, 0.5, G, 0.7)

	-- (v11: no drive-in arch / "new cars" sign at the garage entrance; new cars still drive in through the opening)

	-- privacy: invisible walls around the plot; each client makes them solid only for OTHER players' garages
	for _, w in ipairs({
		{ Vector3.new(1, 30, PZ * 2), Vector3.new(PX + 0.5, 15, 0) }, { Vector3.new(1, 30, PZ * 2), Vector3.new(-PX - 0.5, 15, 0) },
		{ Vector3.new(PX * 2, 30, 1), Vector3.new(0, 15, PZ + 0.5) }, { Vector3.new(PX * 2, 30, 1), Vector3.new(0, 15, -PZ - 0.5) },
	}) do
		local pw = mk("PrivacyWall", w[1], w[2], C(255, 255, 255), M.SmoothPlastic, { t = 1, collide = false, cast = false })
		pw.CanQuery = false
		pw:SetAttribute("BaseIndex", i)
	end

	local cars = Instance.new("Folder")
	cars.Name = "Cars"
	cars.Parent = model
	local floors = Instance.new("Folder")
	floors.Name = "Floors"
	floors.Parent = model
	-- forecourt lamps standing on the floor (top 0.5), the arm reaching back over the forecourt (local -X)
	local _, baseYaw = bcf:ToOrientation()
	Prefabs.Lamp(model, bcf:PointToWorldSpace(Vector3.new(PX - 1.5, 0.7, PZ - 3)), 1, C(255, 230, 180), baseYaw + math.pi)
	Prefabs.Lamp(model, bcf:PointToWorldSpace(Vector3.new(PX - 1.5, 0.7, -PZ + 3)), 1, C(255, 230, 180), baseYaw + math.pi)

	-- v30: the whole garage shrinks to the showcase scale around its origin (floors 2-4 do the same in GarageKit)
	BaseLayout.Shrink(model, bcf)

	-- the trap: a clean steel car lift with a magnetic crane
	-- v31: built at the v30 full size (the plinth on the old paving top 0.2, deck top 1.6) around its origin, then
	-- shrunk by BaseLayout.TrapScale onto the garage floor at BaseLayout.TrapLocal (inside the plot, near the walkway)
	local t = BaseLayout.TrapLocal
	local stage = Instance.new("Model")
	local function mkT(name, size, off, color, mat, o)
		return Part(stage, name, size, bcf * CFrame.new(off), color, mat, o)
	end
	-- v13 look: a stepped stage (dark plinth + steel deck), hazard bands on the deck's SIDE faces (never laid on a top
	-- face, so nothing can shimmer), a lamp on every post
	mkT("TrapBase", Vector3.new(21, 0.9, 21), Vector3.new(t.X, 0.55, t.Z), C(40, 42, 48), M.Metal) -- top 1.0, foot in the paving
	mkT("TrapPad", Vector3.new(18, 0.8, 18), Vector3.new(t.X, 1.2, t.Z), C(96, 100, 108), M.DiamondPlate)
	for _, s in ipairs({ -1, 1 }) do
		mkT("TrapEdge", Vector3.new(18.2, 0.5, 0.3), Vector3.new(t.X, 1.25, t.Z + s * 9.05), G.accent, M.SmoothPlastic, { collide = false, cast = false })
		mkT("TrapEdge", Vector3.new(0.3, 0.5, 17.8), Vector3.new(t.X + s * 9.05, 1.25, t.Z), G.accent, M.SmoothPlastic, { collide = false, cast = false })
	end
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			mkT("LiftPost", Vector3.new(1.2, 13, 1.2), Vector3.new(t.X + sx * 9.6, 7, t.Z + sz * 9.6), G.accent2, M.Metal)
			local lamp = mkT("TrapLamp", Vector3.new(0.8, 0.5, 0.8), Vector3.new(t.X + sx * 9.6, 14.7, t.Z + sz * 9.6), C(255, 236, 190), M.Neon, { collide = false, cast = false })
			local pl = Instance.new("PointLight")
			pl.Range, pl.Brightness, pl.Color = 12, 0.8, C(255, 236, 190)
			pl.Parent = lamp
		end
		mkT("LiftBeam", Vector3.new(1, 1, 20.4), Vector3.new(t.X + sx * 9.6, 14, t.Z), G.accent2, M.Metal)
	end
	mkT("CraneBeam", Vector3.new(20.4, 1.2, 1.2), Vector3.new(t.X, 14.2, t.Z), G.frame, M.Metal)
	mkT("CraneCable", Vector3.new(0.2, 3.4, 0.2), Vector3.new(t.X, 12, t.Z), G.frame, M.Metal, { collide = false })
	local magnet = mkT("TrapMagnet", Vector3.new(1.2, 6, 6), Vector3.new(t.X, 9.8, t.Z), C(64, 68, 76), M.Metal, { shape = CYL, collide = false })
	magnet.CFrame = bcf * CFrame.new(t.X, 9.8, t.Z) * UPRIGHT
	local trapSign = mkT("TrapSign", Vector3.new(0.4, 2.4, 12), Vector3.new(t.X + 10.2, 13.2, t.Z), G.frame, M.SmoothPlastic)
	Label(trapSign, Enum.NormalId.Right, "THROW PARTS HERE", G.accent)
	BaseLayout.ShrinkTrap(stage, bcf)
	for _, c in ipairs(stage:GetChildren()) do
		c.Parent = model
	end
	stage:Destroy()

	-- garage terminal (menu), full size beside the platform
	local tm = BaseLayout.TerminalLocal
	mk("Terminal", Vector3.new(2.4, 4.4, 4), Vector3.new(tm.X, 2.3, tm.Z), G.frame, M.SmoothPlastic) -- foot in the paving
	local scr = mk("TerminalScreen", Vector3.new(0.3, 2.4, 3.6), Vector3.new(tm.X + 1.29, 3.4, tm.Z), C(16, 18, 22), M.SmoothPlastic)
	Label(scr, Enum.NormalId.Right, "GARAGE", G.accent)

	local sp = Instance.new("SpawnLocation")
	sp.Name = "Spawn"
	sp.Size = Vector3.new(8, 0.4, 8)
	-- between the garage and the hub, the player looking at the podium (v31: inside the plot) and the garage
	local spPos = bcf:PointToWorldSpace(Vector3.new(BaseLayout.SpawnLocal.X, 0.6, BaseLayout.SpawnLocal.Z))
	local tpPos = bcf:PointToWorldSpace(Vector3.new(t.X, 0.6, t.Z))
	sp.CFrame = CFrame.lookAt(spPos, tpPos)
	sp.Anchored = true
	sp.Neutral = true
	sp.Duration = 0
	sp.Transparency = 1
	sp.CanCollide = false
	sp.Parent = model
	Prefabs.Count = Prefabs.Count + 1

	model.Parent = f.Bases
end

-- a hub stand's frame: on the hub paving, local -Z (the front) towards the hub centre
local function hubCF(cfg, dy)
	return CFrame.new(cfg.x, MapConfig.Hub.top + (dy or 0), cfg.z) * CFrame.Angles(0, cfg.yaw, 0)
end

-- Pit Stop: upgrade shop with a mechanic NPC (NPC itself is spawned by ShopService at runtime)
local function buildShop(ctx)
	local f = ctx.f
	local cfg = MapConfig.Shop
	local cf = hubCF(cfg) -- local -Z = front (towards the hub centre)
	local m = Instance.new("Model")
	m.Name = "PitStopShop"
	local function mk(name, size, off, color, mat, o)
		return Part(m, name, size, cf * CFrame.new(off), color, mat, o)
	end
	-- compact kiosk 12 x 8: walls never share a visible plane, the roof caps them
	local W, D, H = 12, 8, 8.5
	local G = 0.5 -- top of the slab
	local RED, WHITE, DARK2, WOOD = C(214, 52, 44), C(246, 244, 238), C(36, 40, 48), C(150, 104, 62)
	mk("Slab", Vector3.new(20, 0.6, 14), Vector3.new(0, 0.2, -1.5), C(206, 204, 198), M.SmoothPlastic)
	mk("BackWall", Vector3.new(W, H, 0.6), Vector3.new(0, G + H / 2, D / 2 - 0.3), WHITE)
	for _, sx in ipairs({ -1, 1 }) do
		mk("SideWall", Vector3.new(0.6, H, D - 0.6), Vector3.new(sx * (W / 2 - 0.3), G + H / 2, -0.3), WHITE)
		mk("Corner", Vector3.new(0.9, H + 0.4, 0.8), Vector3.new(sx * (W / 2 - 0.25), G + (H + 0.4) / 2, -D / 2 + 0.2), RED)
	end
	mk("Counter", Vector3.new(W - 1.6, 3.6, 1.1), Vector3.new(0, G + 1.8, -D / 2 + 0.75), RED)
	mk("CounterTop", Vector3.new(W - 1.2, 0.3, 1.8), Vector3.new(0, G + 3.75, -D / 2 + 0.7), WOOD, M.Wood)
	mk("Header", Vector3.new(W - 1.6, 1.6, 0.5), Vector3.new(0, G + H - 0.8, -D / 2 + 0.45), DARK2)
	mk("Roof", Vector3.new(W + 1.6, 0.6, D + 2), Vector3.new(0, G + H + 0.3, -0.6), DARK2)
	mk("RoofTrim", Vector3.new(W + 1.8, 0.3, 0.3), Vector3.new(0, G + H + 0.15, -D / 2 - 1.75), C(255, 196, 40))
	-- red/white awning over the counter
	for k = 0, 5 do
		Part(m, "Awning", Vector3.new(W / 6, 0.25, 3.2), cf * CFrame.new(-W / 2 + (k + 0.5) * W / 6, G + H - 1.9, -D / 2 - 1.3) * CFrame.Angles(math.rad(-18), 0, 0),
			(k % 2 == 0) and RED or WHITE, M.SmoothPlastic, { collide = false })
	end
	-- sign on the roof
	local sign = mk("ShopSign", Vector3.new(W - 1, 2.6, 0.5), Vector3.new(0, G + H + 1.9, -D / 2 + 0.6), DARK2)
	Label(sign, Enum.NormalId.Front, "PIT STOP", C(255, 210, 63))
	Label(sign, Enum.NormalId.Back, "PIT STOP", C(255, 210, 63)) -- readable from the lanes too
	-- back shelves with parts for sale
	for k, y in ipairs({ 3.2, 5.6 }) do
		mk("Shelf", Vector3.new(W - 2.4, 0.25, 1.2), Vector3.new(0, G + y, D / 2 - 1.2), WOOD, M.Wood)
		for i = 0, 3 do
			local x = -W / 2 + 2.2 + i * 2.5
			if (i + k) % 2 == 0 then
				Part(m, "ShelfTire", Vector3.new(0.7, 1.5, 1.5), cf * CFrame.new(x, G + y + 0.88, D / 2 - 1.2) * CFrame.Angles(0, math.pi / 2, 0), C(34, 34, 38), M.SmoothPlastic, { shape = CYL, collide = false })
			else
				mk("OilCan", Vector3.new(0.8, 1.2, 0.6), Vector3.new(x, G + y + 0.73, D / 2 - 1.2), ({ C(255, 196, 40), C(40, 120, 200), C(50, 160, 80), RED })[i + 1], M.SmoothPlastic, { collide = false })
			end
		end
	end
	-- warm light inside
	local bulb = mk("KioskLight", Vector3.new(0.4, 0.4, 0.4), Vector3.new(0, G + H - 0.6, 0.5), C(255, 240, 210), M.SmoothPlastic, { collide = false, t = 1 })
	local l = Instance.new("PointLight")
	l.Range = 14
	l.Brightness = 1.3
	l.Color = C(255, 230, 190)
	l.Parent = bulb
	Prefabs.TireStack(m, cf:PointToWorldSpace(Vector3.new(-W / 2 - 1.6, G, -2)), ctx.rng)
	local npcSpot = mk("NpcSpot", Vector3.new(2, 0.2, 2), Vector3.new(0, G + 0.1, 0.4), WHITE, M.SmoothPlastic, { t = 1, collide = false })
	npcSpot:SetAttribute("Yaw", cfg.yaw)
	local prompt = mk("ShopPrompt", Vector3.new(6, 6, 2), Vector3.new(0, 3.5, -D / 2 - 2.4), WHITE, M.SmoothPlastic, { t = 1, collide = false })
	CollectionService:AddTag(prompt, "ShopPrompt")
	m.Parent = f.Buildings
end

-- Golden Magnate donation stall (the animated NPC is spawned by DonateService)
local function buildDonateStall(ctx)
	local f = ctx.f
	local cfg = MapConfig.DonateStall
	local cf = hubCF(cfg)
	local m = Instance.new("Model")
	m.Name = "MagnateStall"
	local function mk(name, size, off, color, mat, o)
		return Part(m, name, size, cf * CFrame.new(off), color, mat, o)
	end
	local GOLD, DEEP, CREAM, WOOD = C(232, 178, 50), C(28, 32, 44), C(250, 240, 214), C(110, 70, 40)
	mk("Rug", Vector3.new(17, 0.12, 12), Vector3.new(0, 0.05, -1.5), C(150, 30, 40), M.Fabric, { collide = false })
	mk("Counter", Vector3.new(14, 4, 3.4), Vector3.new(0, 2.05, -4), WOOD, M.Wood)
	mk("CounterTop", Vector3.new(14.6, 0.5, 4), Vector3.new(0, 4.4, -4), GOLD, M.Metal, { refl = 0.25 })
	mk("BackPanel", Vector3.new(14, 11, 1), Vector3.new(0, 5.55, 4), DEEP, M.SmoothPlastic)
	for _, s in ipairs({ -1, 1 }) do
		mk("Pillar", Vector3.new(1.2, 13.4, 1.2), Vector3.new(s * 7.4, 6.7, 4), GOLD, M.Metal, { refl = 0.2 })
		mk("PillarFront", Vector3.new(1, 11, 1), Vector3.new(s * 7.4, 5.5, -5.6), GOLD, M.Metal, { refl = 0.2 })
	end
	for k = 0, 6 do
		local c = (k % 2 == 0) and GOLD or CREAM
		Part(m, "Canopy", Vector3.new(16 / 7, 0.4, 11), cf * CFrame.new(-8 + (k + 0.5) * 16 / 7, 12.2, -0.8) * CFrame.Angles(math.rad(-10), 0, 0), c, M.SmoothPlastic, { collide = false })
	end
	local sign = mk("StallSign", Vector3.new(16.4, 3, 0.8), Vector3.new(0, 14.9, 4), DEEP, M.SmoothPlastic)
	Label(sign, Enum.NormalId.Front, "GOLDEN MAGNATE", GOLD)
	Label(sign, Enum.NormalId.Back, "GOLDEN MAGNATE", GOLD)
	-- treasure: coin piles and gold bars
	for k = 0, 4 do
		local c = mk("Coins", Vector3.new(0.6, 1.4, 1.4), Vector3.new(-5 + k * 2.4, 5, -4), GOLD, M.Metal, { shape = CYL, refl = 0.3, collide = false })
		c.CFrame = cf * CFrame.new(-5 + k * 2.4, 4.95 + (k % 2) * 0.3, -4) * UPRIGHT
	end
	for k = 0, 2 do
		mk("GoldBar", Vector3.new(2, 0.7, 1), Vector3.new(3.5 + k * 1.5, 0.43 + (k == 1 and 0.7 or 0), 1.5), GOLD, M.Metal, { refl = 0.35 })
	end
	local spot = mk("NpcSpot", Vector3.new(2, 0.2, 2), Vector3.new(0, 0.5, 1.6), CREAM, M.SmoothPlastic, { t = 1, collide = false })
	spot:SetAttribute("Yaw", cfg.yaw)
	local prompt = mk("DonatePrompt", Vector3.new(6, 6, 2), Vector3.new(0, 3.5, -7), CREAM, M.SmoothPlastic, { t = 1, collide = false })
	CollectionService:AddTag(prompt, "DonatePrompt")
	local glow = mk("StallLight", Vector3.new(0.6, 0.6, 0.6), Vector3.new(0, 11.4, -3), C(255, 220, 150), M.Neon, { light = true, collide = false })
	local l = Instance.new("PointLight")
	l.Range = 18
	l.Brightness = 1.6
	l.Color = C(255, 210, 120)
	l.Parent = glow
	m.Parent = f.Buildings
end


-- v23 hub stands --------------------------------------------------------------------------------------------------

-- leaderboard: one screen between two pillars and the top-3 podium 11 studs in front of it (towards the hub centre).
-- Local +Z faces the centre here (the screen is drawn on its Back face).
local function buildLeaderboard(ctx)
	local f = ctx.f
	local lb = MapConfig.Leaderboard
	local lbcf = hubCF(lb) * CFrame.Angles(0, math.pi, 0)
	local lbModel = Instance.new("Model")
	lbModel.Name = "LeaderboardStand"
	local function lp(name, size, off, color, mat, o)
		return Part(lbModel, name, size, lbcf * CFrame.new(off), color, mat, o)
	end
	local LBGOLD, LBDARK = C(232, 178, 50), C(30, 32, 40)
	for _, s in ipairs({ -1, 1 }) do
		lp("LBPillar", Vector3.new(2.2, 20.5, 2.2), Vector3.new(s * 12.1, 10.25, 0), LBDARK, M.Metal) -- flanks the screen (0.1 overlap)
		lp("LBPillarCap", Vector3.new(2.8, 0.6, 2.8), Vector3.new(s * 12, 20.8, 0), LBGOLD, M.Metal)
	end
	lp("LBFrame", Vector3.new(23, 12, 0.4), Vector3.new(0, 13, -0.4), LBGOLD, M.Metal) -- gold rim behind the screen
	local screen = lp("LeaderboardScreen", Vector3.new(22, 11, 0.6), Vector3.new(0, 13, 0), C(12, 14, 20), M.SmoothPlastic)
	screen:SetAttribute("Facing", "Back")
	CollectionService:AddTag(screen, "LeaderboardScreen")
	lp("PodiumBase", Vector3.new(18, 0.6, 7), Vector3.new(0, 0.3, 11), C(236, 232, 224), M.Marble)
	for i, st in ipairs({ { 0, 4.5, LBGOLD }, { -5.5, 3, C(206, 210, 218) }, { 5.5, 2, C(200, 126, 72) } }) do
		local step = lp("PodiumStep" .. i, Vector3.new(5, st[2], 5), Vector3.new(st[1], 0.6 + st[2] / 2, 11), st[3], M.SmoothPlastic)
		Label(step, Enum.NormalId.Back, tostring(i), C(255, 255, 255))
		local spot = lp("StatueSpot" .. i, Vector3.new(2, 0.2, 2), Vector3.new(st[1], 0.7 + st[2], 11), C(255, 255, 255), M.SmoothPlastic, { t = 1, collide = false })
		spot:SetAttribute("Rank", i)
		spot:SetAttribute("Yaw", lb.yaw) -- statues face the hub centre
	end
	lbModel.Parent = f.StreetProps
end

-- Golden Magnat GT (game pass "golden_car") on a gold turntable: spotlight, name plate and Buy prompt towards the centre
local function buildMagnatPodium(ctx)
	local f = ctx.f
	local cfg = MapConfig.MagnatPodium
	local x, z, top = cfg.x, cfg.z, MapConfig.Hub.top
	local front = Vector3.new(-math.sin(cfg.yaw), 0, -math.cos(cfg.yaw)) -- towards the hub centre
	local def = CarConfig.ById.golden_magnat_gt
	local SCALE = 0.85 -- the Blender stand is 24 wide: a bit smaller so it fits the ring
	local standTop = top + 1.37 * SCALE -- turntable top of the Blender CarStand (pivot + 1.37)
	local stand = Prefabs.FromTemplate("CarStand", f.StreetProps, CFrame.new(x, top, z) * CFrame.Angles(0, cfg.yaw - math.pi, 0),
		{ scale = SCALE, colors = { Accent = C(232, 178, 50), Metal = C(60, 52, 40) } })
	if not stand then
		Part(f.StreetProps, "Podium", Vector3.new(1.2, 17, 17), CFrame.new(x, top + 0.6, z) * UPRIGHT, C(40, 36, 30), M.Metal, { shape = CYL })
		Part(f.StreetProps, "PodiumRim", Vector3.new(1.0, 17.6, 17.6), CFrame.new(x, top + 0.5, z) * UPRIGHT, C(232, 178, 50), M.Metal, { shape = CYL, collide = false })
		standTop = top + 1.2
	end
	if def then
		local car = VehicleFactory.BuildCar(def)
		car.Name = "MagnatShowcar"
		car:PivotTo(CFrame.new(x, standTop + 3, z) * CFrame.Angles(0, cfg.yaw + math.pi / 2 + 0.5, 0))
		local ccf, csize = car:GetBoundingBox()
		car:PivotTo(car:GetPivot() - Vector3.new(0, (ccf.Position.Y - csize.Y / 2) - (standTop + 0.02), 0))
		for _, d in ipairs(car:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
			end
		end
		car.Parent = f.StreetProps
	end
	local lamp = Part(f.StreetProps, "MagnatLight", Vector3.new(1, 1, 1), CFrame.new(x, 15, z), C(0, 0, 0), M.SmoothPlastic, { collide = false, t = 1 })
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Bottom
	spot.Angle = 60
	spot.Range = 20
	spot.Brightness = 3
	spot.Color = C(255, 220, 140)
	spot.Parent = lamp
	-- plate in front of the stand (clear of the turntable), facing the hub centre
	local pp0 = Vector3.new(x, 0, z) + front * 11.8
	local pcf = CFrame.new(pp0.X, top + 3.2, pp0.Z) * CFrame.Angles(0, cfg.yaw, 0)
	local plate = Part(f.StreetProps, "MagnatPlate", Vector3.new(11.8, 3.2, 0.3), pcf, C(26, 22, 16), M.SmoothPlastic, { collide = false })
	for _, sx in ipairs({ -1, 1 }) do
		Part(f.StreetProps, "MagnatPlatePost", Vector3.new(0.6, 6, 0.6), pcf * CFrame.new(sx * 6.2, -0.4, 0), C(255, 200, 80), M.Metal)
	end
	Label(plate, Enum.NormalId.Front, "GOLDEN MAGNAT GT", C(255, 210, 90))
	Label(plate, Enum.NormalId.Back, "GOLDEN MAGNAT GT", C(255, 210, 90))
	-- walk-up prompt (client: UIExtra opens the game-pass purchase)
	local pq = pp0 + front * 1.5
	local pp = Part(f.StreetProps, "MagnatPrompt", Vector3.new(2, 2, 2), CFrame.new(pq.X, top + 2.8, pq.Z), C(0, 0, 0), M.SmoothPlastic, { collide = false, t = 1 })
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Buy (game pass)"
	prompt.ObjectText = "Golden Magnat GT"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = pp
	Prefabs.Count = Prefabs.Count + 1
end

-- Tony's Gears (v24): a gear shop under a "TONY'S GEARS" sign with a cog on top. Shop counter in front (Tony stands
-- behind it), shelves of gear props along both side walls, and the big GEARS board on the back wall: GearBoard (header,
-- the client draws "NEW GEARS IN m:ss") with six GearSlot cards (attribute Index = GearConfig.List order; the client
-- draws each card's icon, boost, stock and price for the local player). Tony himself is spawned by MechanicService on
-- TonySpot (Yaw = looks out at the visitors); TonyPrompt carries the talk prompt.
-- Footprint (stand frame, local -Z = front towards the hub centre, centre on ring r 45): floor x -9..9, z -7..6, roof
-- x -9.5..9.5, z -7.6..6.2 -> every corner stays inside the paving (r 52.5) and the front outside the brick ring (30.5).
local function buildTonyGarage(ctx)
	local f = ctx.f
	local cfg = MapConfig.Tony
	local cf = hubCF(cfg) -- local -Z = the open front
	local m = Instance.new("Model")
	m.Name = "TonyGarage"
	local function mk(name, size, off, color, mat, o)
		return Part(m, name, size, cf * CFrame.new(off), color, mat, o)
	end
	local NAVY, STEEL, RED, YEL, FLOOR, WALL = C(30, 36, 58), C(56, 60, 70), C(200, 30, 36), C(255, 196, 40), C(92, 96, 104), C(236, 232, 224)
	local GOLDM, WOOD = C(232, 178, 50), C(150, 104, 62)
	local W, H = 18, 12 -- floor x -9..9; walls up to H above the floor top (0.4)
	local ZF, ZB = -7, 6 -- floor front / back edge
	local FT = 0.4 -- floor top
	mk("BayFloor", Vector3.new(W, 0.5, ZB - ZF), Vector3.new(0, 0.15, (ZF + ZB) / 2), FLOOR, M.SmoothPlastic)
	-- hazard band on the floor's front SIDE face (never on a top face, so nothing shimmers)
	for k = 0, 8 do
		mk("BayHazard", Vector3.new(W / 9, 0.4, 0.12), Vector3.new(-W / 2 + (k + 0.5) * W / 9, 0.15, ZF - 0.05), (k % 2 == 0) and YEL or C(28, 28, 30), M.SmoothPlastic, { collide = false, cast = false })
	end
	mk("BackWall", Vector3.new(W, H, 0.8), Vector3.new(0, FT + H / 2, ZB - 0.4), WALL) -- inner face z 5.2
	for _, sx in ipairs({ -1, 1 }) do
		mk("SideWall", Vector3.new(0.8, H, 8), Vector3.new(sx * (W / 2 - 0.4), FT + H / 2, 1.6), WALL) -- z -2.4..5.6: open front corners
		mk("FrontPost", Vector3.new(0.9, H, 0.9), Vector3.new(sx * (W / 2 - 0.45), FT + H / 2, ZF + 0.6), NAVY, M.Metal)
		mk("WallStripe", Vector3.new(0.96, 0.8, 8.16), Vector3.new(sx * (W / 2 - 0.4), 6.2, 1.6), RED, M.SmoothPlastic, { collide = false }) -- 0.08 proud of both wall faces
	end
	mk("Roof", Vector3.new(W + 1, 0.6, 13.8), Vector3.new(0, FT + H + 0.3, -0.7), NAVY)
	local signZ = ZF + 0.2
	local sign = mk("TonySign", Vector3.new(W - 1, 2.6, 0.5), Vector3.new(0, FT + H + 2.2, signZ), NAVY)
	Label(sign, Enum.NormalId.Front, "TONY'S GEARS", YEL)
	Label(sign, Enum.NormalId.Back, "TONY'S GEARS", YEL)
	mk("SignTrim", Vector3.new(W - 0.6, 0.3, 0.7), Vector3.new(0, FT + H + 0.75, signZ), YEL, M.SmoothPlastic, { collide = false })
	-- a big cog standing on the sign (thicker than the sign, so no face lines up with it)
	local cogY = FT + H + 3.5 + 1.0
	local cogCF = cf * CFrame.new(0, cogY, signZ)
	Part(m, "SignCog", Vector3.new(0.8, 3.2, 3.2), cogCF * CFrame.Angles(0, math.pi / 2, 0), GOLDM, M.Metal, { shape = CYL })
	Part(m, "SignCogHub", Vector3.new(1.0, 1.2, 1.2), cogCF * CFrame.Angles(0, math.pi / 2, 0), NAVY, M.Metal, { shape = CYL })
	for k = 0, 7 do
		Part(m, "SignCogTooth", Vector3.new(0.7, 0.7, 0.6), cogCF * CFrame.Angles(0, 0, k * math.pi / 4) * CFrame.new(0, 1.75, 0), GOLDM, M.Metal)
	end

	-- the GEARS board on the back wall (back face 0.03 inside the wall), gold frame bars, six slot cards
	local BZ = 5.2 - 0.12 -- board centre: z 4.93..5.23
	local board = mk("GearBoard", Vector3.new(14.8, 8.5, 0.3), Vector3.new(0, 7.15, BZ), C(36, 44, 70), M.SmoothPlastic)
	CollectionService:AddTag(board, "GearBoard")
	local FZ = 5.03 -- frame bars z 4.83..5.23: 0.1 proud of the board face
	mk("BoardFrame", Vector3.new(15.4, 0.3, 0.4), Vector3.new(0, 11.55, FZ), GOLDM, M.Metal)
	mk("BoardFrame", Vector3.new(15.4, 0.3, 0.4), Vector3.new(0, 2.75, FZ), GOLDM, M.Metal)
	for _, sx in ipairs({ -1, 1 }) do
		mk("BoardFrame", Vector3.new(0.3, 8.5, 0.4), Vector3.new(sx * 7.55, 7.15, FZ), GOLDM, M.Metal)
	end
	-- slot order as the visitors read it (they look along +Z, so their left is +X): 1 2 3 on top, 4 5 6 below
	local cols, rows = { 4.9, 0, -4.9 }, { 7.9, 4.6 }
	for i = 1, 6 do
		local x, y = cols[(i - 1) % 3 + 1], rows[math.floor((i - 1) / 3) + 1]
		local slot = mk("GearSlot" .. i, Vector3.new(4.6, 3.0, 0.2), Vector3.new(x, y, 4.87), C(255, 248, 228), M.SmoothPlastic) -- face 0.16 proud of the board
		slot:SetAttribute("Index", i)
		CollectionService:AddTag(slot, "GearSlot")
	end
	local boardLamp = mk("BoardLight", Vector3.new(0.4, 0.4, 0.4), Vector3.new(0, 10.6, 3.2), C(255, 240, 210), M.SmoothPlastic, { collide = false, t = 1 })
	local bl = Instance.new("PointLight")
	bl.Range, bl.Brightness, bl.Color = 12, 1.1, C(255, 236, 200)
	bl.Parent = boardLamp

	-- shop counter across the front; Tony stands behind it
	local CZ = -4.6
	local counter = mk("ShopCounter", Vector3.new(9, 3.2, 1.6), Vector3.new(0, FT + 1.6, CZ), NAVY, M.SmoothPlastic)
	Label(counter, Enum.NormalId.Front, "GEAR SHOP", YEL)
	mk("CounterTop", Vector3.new(9.6, 0.3, 2.0), Vector3.new(0, FT + 3.35, CZ), WOOD, M.Wood)
	local TOP = FT + 3.5 -- counter top surface

	-- gear props (y0 = the surface they stand on; each one sinks 0.02 into it)
	local UP = CFrame.Angles(0, 0, math.pi / 2) -- cylinders stand up
	local function at(x, y, z)
		return cf * CFrame.new(x, y, z)
	end
	local function nitroCan(x, y0, z)
		Part(m, "PropNitroCan", Vector3.new(1.0, 0.55, 0.55), at(x, y0 + 0.48, z) * UP, C(40, 120, 230), M.Metal)
		Part(m, "PropNitroBand", Vector3.new(0.3, 0.71, 0.71), at(x, y0 + 0.5, z) * UP, WALL, M.SmoothPlastic, { collide = false })
		Part(m, "PropNitroCap", Vector3.new(0.2, 0.3, 0.3), at(x, y0 + 1.04, z) * UP, STEEL, M.Metal, { collide = false })
	end
	local function clover(x, y0, z)
		Part(m, "PropCloverBase", Vector3.new(0.12, 0.7, 0.7), at(x, y0 + 0.04, z) * UP, C(60, 64, 72), M.SmoothPlastic, { collide = false })
		Part(m, "PropCloverStem", Vector3.new(0.12, 0.62, 0.12), at(x, y0 + 0.4, z), C(40, 140, 60), M.SmoothPlastic, { collide = false })
		for _, d in ipairs({ { 0.18, 0 }, { -0.18, 0 }, { 0, 0.18 }, { 0, -0.18 } }) do
			Part(m, "PropCloverLeaf", Vector3.new(0.4, 0.4, 0.4), at(x, y0 + 0.78 + d[2], z + d[1]), C(60, 200, 90), M.SmoothPlastic, { shape = Enum.PartType.Ball, collide = false })
		end
	end
	local function coinStack(x, y0, z, n)
		for k = 0, n - 1 do
			local j = (k % 2 == 0) and 0.04 or -0.04 -- a slightly messy stack: no side lines up
			Part(m, "PropCoin", Vector3.new(0.14, 0.7 - k * 0.01, 0.7 - k * 0.01), at(x + j, y0 + 0.05 + k * 0.14, z - j) * UP, GOLDM, M.Metal, { collide = false })
		end
	end
	local function moneyBag(x, y0, z)
		Part(m, "PropBag", Vector3.new(0.9, 0.9, 0.9), at(x, y0 + 0.42, z), C(214, 180, 110), M.Fabric, { shape = Enum.PartType.Ball })
		Part(m, "PropBagNeck", Vector3.new(0.36, 0.38, 0.38), at(x, y0 + 0.93, z) * UP, C(214, 180, 110), M.Fabric, { collide = false })
		Part(m, "PropBagTie", Vector3.new(0.12, 0.46, 0.46), at(x, y0 + 0.86, z) * UP, GOLDM, M.Metal, { collide = false })
	end
	local function rocket(x, y0, z)
		Part(m, "PropRocket", Vector3.new(0.7, 0.5, 0.5), at(x, y0 + 0.6, z) * UP, WALL, M.SmoothPlastic, { collide = false })
		Part(m, "PropRocketNose", Vector3.new(0.5, 0.5, 0.5), at(x, y0 + 0.95, z), RED, M.SmoothPlastic, { shape = Enum.PartType.Ball, collide = false })
		for k = 0, 2 do -- three fins carry it (they stand on the shelf)
			local a = k * math.pi * 2 / 3
			Part(m, "PropRocketFin", Vector3.new(0.08, 0.62, 0.42), at(x, y0 + 0.29, z) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, 0.3), RED, M.SmoothPlastic, { collide = false })
		end
	end
	local function goldEngine(x, y0, z)
		Part(m, "PropEngine", Vector3.new(0.9, 0.8, 1.3), at(x, y0 + 0.38, z), GOLDM, M.Metal, { refl = 0.2 })
		for _, dz in ipairs({ -0.35, 0, 0.35 }) do
			Part(m, "PropEngineHead", Vector3.new(0.5, 0.3, 0.22), at(x, y0 + 0.92, z + dz), C(255, 214, 90), M.Metal, { collide = false })
		end
	end
	-- on the counter: nitro cans, a cash register, a golden engine on show
	nitroCan(-3.75, TOP - 0.02, CZ - 0.35)
	nitroCan(-2.95, TOP - 0.02, CZ - 0.35)
	nitroCan(-3.35, TOP - 0.02, CZ + 0.35)
	goldEngine(-1.6, TOP - 0.02, CZ)
	mk("Register", Vector3.new(1.4, 0.9, 1.0), Vector3.new(3.4, TOP + 0.43, CZ + 0.2), STEEL, M.SmoothPlastic, { collide = false })
	mk("RegisterScreen", Vector3.new(1.0, 0.5, 0.14), Vector3.new(3.4, TOP + 1.1, CZ + 0.55), C(80, 220, 120), M.SmoothPlastic, { collide = false })

	-- shelves along both side walls (uprights at z -1.7 / 4.3, boards end inside them), stocked with gear props
	local SX = 7.4 -- shelf centre x (uprights 6.7..8.1, clear of the wall stripe at 8.12)
	local BOARDS = { 1.0, 2.4, 3.8 } -- board centres above the floor top
	local stock = {
		[1] = { function(x, y, z) nitroCan(x, y, z) end, function(x, y, z) clover(x, y, z) end, function(x, y, z) coinStack(x, y, z, 5) end },
		[-1] = { function(x, y, z) moneyBag(x, y, z) end, function(x, y, z) rocket(x, y, z) end, function(x, y, z) goldEngine(x, y, z) end },
	}
	for _, sx in ipairs({ 1, -1 }) do
		for _, z in ipairs({ -1.7, 4.3 }) do
			mk("ShelfUpright", Vector3.new(1.4, 4.8, 0.2), Vector3.new(sx * SX, FT + 2.4, z), WOOD, M.Wood)
		end
		for b, by in ipairs(BOARDS) do
			mk("ShelfBoard", Vector3.new(1.3, 0.15, 5.9), Vector3.new(sx * SX, FT + by, 1.3), WOOD, M.Wood)
			local y0 = FT + by + 0.075 - 0.02
			for _, z in ipairs({ -0.6, 1.3, 3.2 }) do
				stock[sx][b](sx * SX, y0, z)
			end
		end
	end

	Prefabs.TireStack(m, cf:PointToWorldSpace(Vector3.new(W / 2 + 1.8, 0, -4.5)), ctx.rng)
	local bulb = mk("BayLight", Vector3.new(0.4, 0.4, 0.4), Vector3.new(0, H - 0.4, 0.5), C(255, 240, 210), M.SmoothPlastic, { collide = false, t = 1 })
	local l = Instance.new("PointLight")
	l.Range, l.Brightness, l.Color = 18, 1.3, C(255, 232, 196)
	l.Parent = bulb
	-- Tony stands behind the counter, looking out at the visitors
	local spotCF = cf * CFrame.new(0, 0.5, -2.6)
	local spot = Part(m, "TonySpot", Vector3.new(2, 0.2, 2), spotCF, WALL, M.SmoothPlastic, { t = 1, collide = false })
	spot:SetAttribute("Yaw", cfg.yaw)
	local tp = mk("TonyPrompt", Vector3.new(8, 6, 3), Vector3.new(0, 3.5, -7.6), WALL, M.SmoothPlastic, { t = 1, collide = false })
	CollectionService:AddTag(tp, "TonyPrompt")
	m.Parent = f.StreetProps
end

-- facing helpers (yaw for CFrame.Angles(0, yaw, 0)): benches are sat looking along local +Z, stands look along -Z
local function yawLookingPlusZ(dx, dz)
	return math.atan2(dx, dz)
end

-- the round hub: layered paving discs, a low ring curb, the fountain island, the stands, decor between them
local function buildHub(ctx, deco)
	local f = ctx.f
	local hub = MapConfig.Hub
	local HX, HZ, R = hub.x, hub.z, hub.r
	local function disc(name, r, top, color, mat)
		-- cylinders lie along X: UPRIGHT stands them up; 0.5 thick, top face at `top`
		return Part(f.Ground, name, Vector3.new(0.5, 2 * r, 2 * r), CFrame.new(HX, top - 0.25, HZ) * UPRIGHT, color, mat, { shape = CYL, cast = false })
	end
	-- every layer's top is >= 0.1 above the one below (promenade paving top 0.2): no shared planes, no flicker
	disc("HubBorder", R, 0.32, C(118, 114, 110), M.Slate)
	disc("HubPaving", R - 1.5, hub.top, C(226, 220, 206), M.Pavement)
	disc("HubBrickRing", 30.5, hub.top + 0.1, C(172, 92, 72), M.Brick) -- inside every stand
	disc("HubInner", 29, hub.top + 0.2, C(214, 208, 196), M.Pavement)
	disc("HubInnerRing", hub.island + 2.5, hub.top + 0.3, C(150, 146, 140), M.Slate)
	-- fountain island: raised slate drum with a grass top
	local IT = hub.top + 1.3 -- island top
	Part(f.Ground, "IslandDrum", Vector3.new(1.2, 2 * hub.island, 2 * hub.island), CFrame.new(HX, IT - 0.6, HZ) * UPRIGHT, C(120, 116, 112), M.Slate, { shape = CYL })
	Part(f.Ground, "IslandGrass", Vector3.new(0.3, 2 * hub.island - 1.2, 2 * hub.island - 1.2), CFrame.new(HX, IT - 0.05, HZ) * UPRIGHT, C(96, 176, 84), M.Grass, { shape = CYL, cast = false })
	if not Prefabs.FromTemplate("TrophyFountain", f.Buildings, CFrame.new(HX, IT, HZ)) then
		local fc = CFrame.new(HX, IT, HZ)
		Part(f.Buildings, "FountainRim", Vector3.new(1.6, 18, 18), fc * CFrame.new(0, 0.8, 0) * UPRIGHT, C(228, 222, 212), M.Marble, { shape = CYL })
		Part(f.Buildings, "FountainWater", Vector3.new(0.3, 16.4, 16.4), fc * CFrame.new(0, 1.55, 0) * UPRIGHT, C(110, 196, 240), M.Glass, { shape = CYL, t = 0.25, collide = false, cast = false })
		Part(f.Buildings, "FountainTier", Vector3.new(4, 6, 6), fc * CFrame.new(0, 3, 0) * UPRIGHT, C(240, 236, 228), M.Marble, { shape = CYL })
		Part(f.Buildings, "FountainBowl", Vector3.new(0.8, 9, 9), fc * CFrame.new(0, 5.2, 0) * UPRIGHT, C(232, 178, 50), M.Metal, { shape = CYL })
		Part(f.Buildings, "FountainTrophy", Vector3.new(1.6, 4, 1.6), fc * CFrame.new(0, 7.6, 0), C(232, 178, 50), M.Metal, { refl = 0.3 })
	end
	-- low ring curb along the edge, open at the four axis passages (decor only: you can walk across it)
	local N = 48
	for k = 0, N - 1 do
		local deg = (k + 0.5) * 360 / N
		local off = deg % 90
		if off > 12 and off < 78 then
			local a = math.rad(deg)
			local curbH = (k % 2 == 0) and 0.35 or 0.43 -- alternate heights: neighbours never share a top face
			Part(f.Ground, "HubCurb", Vector3.new(1, curbH, 2 * math.pi * (R - 0.6) / N + 0.1),
				CFrame.new(HX + (R - 0.6) * math.cos(a), 0.315 + curbH / 2, HZ + (R - 0.6) * math.sin(a)) * CFrame.Angles(0, -a, 0),
				C(232, 226, 214), M.Slate, { collide = false, cast = false })
		end
	end

	buildShop(ctx)
	buildDonateStall(ctx)
	buildLeaderboard(ctx)
	buildMagnatPodium(ctx)
	buildTonyGarage(ctx)

	-- lamps flank each passage, arm reaching inwards
	for _, axis in ipairs({ 0, 90, 180, 270 }) do
		for _, d in ipairs({ -9, 9 }) do
			local a = math.rad(axis + d)
			deco.lamp(HX + (R - 2.4) * math.cos(a), HZ + (R - 2.4) * math.sin(a), math.pi - a, hub.top)
		end
	end
	-- benches round the fountain, looking out at the stands
	for k = 0, 3 do
		local a = math.rad(45 + k * 90)
		deco.bench(HX + 18 * math.cos(a), HZ + 18 * math.sin(a), yawLookingPlusZ(math.cos(a), math.sin(a)), hub.top + 0.2)
	end
	-- the free ring slots (v25: also the old Job Board slot): a tree bed with a bench looking at the fountain
	for _, g in ipairs(MapConfig.HubGardens) do
		local a = math.rad(g.angle)
		local c = Vector3.new(g.x, 0, g.z)
		Part(f.StreetProps, "TreeBed", Vector3.new(1.2, 11, 11), CFrame.new(c.X, hub.top + 0.5, c.Z) * UPRIGHT, C(214, 206, 192), M.Slate, { shape = CYL })
		Part(f.StreetProps, "TreeBedSoil", Vector3.new(0.3, 9.8, 9.8), CFrame.new(c.X, hub.top + 1.05, c.Z) * UPRIGHT, C(96, 176, 84), M.Grass, { shape = CYL, collide = false, cast = false })
		Prefabs.Tree(f.StreetProps, Vector3.new(c.X, hub.top + 1.1, c.Z), ctx.rng, "tree")
		Prefabs.Bush(f.StreetProps, c + Vector3.new(0, hub.top + 1.1, 0) + Vector3.new(-math.sin(a), 0, math.cos(a)) * 3, ctx.rng)
		Prefabs.Bush(f.StreetProps, c + Vector3.new(0, hub.top + 1.1, 0) - Vector3.new(-math.sin(a), 0, math.cos(a)) * 3, ctx.rng)
		local b = c - Vector3.new(math.cos(a), 0, math.sin(a)) * 7.5
		deco.bench(b.X, b.Z, yawLookingPlusZ(-math.cos(a), -math.sin(a)), hub.top)
	end
	-- (v31 rebrand: no "CAR HUNTERS PLAZA" welcome sign over the passage towards the arch any more)
end

local function buildPlaza(ctx)
	local f = ctx.f
	local P = MapConfig.Plaza
	local zS, zE = MapConfig.StartZ, MapConfig.EntryZ
	local len = zE - zS
	local zm = (zS + zE) / 2
	local hub = MapConfig.Hub
	local ring = MapConfig.GarageRing
	local road = MapConfig.RunRoad
	Part(f.Ground, "PlazaGround", Vector3.new(2 * PHW, 2, len), CFrame.new(0, -1, zm), P.ground, M.Grass)
	-- v30 safe-zone floor: one round paved square round the hub (the ring road, the platforms and the garage fronts).
	-- A slate rim disc (top 0.07) under a stone disc (top 0.135) under light warm stone pavers (top 0.2) whose 0.25-stud
	-- joints show the stone below (no coplanar overlays -> no flicker). Pavers sit only where they fit whole inside the
	-- disc, under neither the hub discs nor the run road.
	local R = ring.paved
	local STONE1, STONE2, BORDER = C(214, 206, 192), C(200, 192, 178), C(120, 116, 110)
	local function disc(name, r, top, color, mat)
		return Part(f.Ground, name, Vector3.new(0.5, 2 * r, 2 * r), CFrame.new(hub.x, top - 0.25, hub.z) * UPRIGHT, color, mat, { shape = CYL, cast = false })
	end
	disc("PavingRim", R + 1.5, 0.07, BORDER, M.Slate)
	disc("PavingBase", R, 0.135, STONE2, M.Pavement)
	local TILE = 12
	local n = math.floor(R / TILE)
	for i = -n, n - 1 do
		for j = -n, n - 1 do
			local cx, cz = hub.x + (i + 0.5) * TILE, hub.z + (j + 0.5) * TILE
			local far = math.sqrt((math.abs(cx - hub.x) + TILE / 2) ^ 2 + (math.abs(cz - hub.z) + TILE / 2) ^ 2)
			local underHub = (cx - hub.x) ^ 2 + (cz - hub.z) ^ 2 <= (hub.r - 9.5) ^ 2
			local underRoad = math.abs(cx) + TILE / 2 <= road.halfWidth and cz - TILE / 2 >= road.z1
			if far <= R - 0.5 and not underHub and not underRoad then
				local col = ((i + j) % 2 == 0) and STONE1 or STONE2
				Part(f.Ground, "Paving", Vector3.new(TILE - 0.25, 0.4, TILE - 0.25), CFrame.new(cx, 0, cz), col, M.Pavement, { cast = false })
			end
		end
	end

	-- v30 run road: one wide asphalt road from the hub's north edge to the run apron (top 0.3, like the apron), with
	-- stone curbs, white edge lines, a dashed centre line and arrows pointing at the arch
	do
		local hw, rlen, rzm = road.halfWidth, road.z2 - road.z1, (road.z1 + road.z2) / 2
		local WHITE_ = C(245, 245, 245)
		Part(f.Roads, "RunRoad", Vector3.new(2 * hw, 0.6, rlen), CFrame.new(0, 0, rzm), P.floor, M.Asphalt, { cast = false })
		for _, s in ipairs({ -1, 1 }) do
			Part(f.Roads, "RunRoadCurb", Vector3.new(1.2, 0.5, rlen), CFrame.new(s * (hw + 0.6), 0.2, rzm), C(214, 206, 192), M.Slate, { cast = false })
			Part(f.Roads, "EdgeLine", Vector3.new(0.5, 0.1, rlen - 2), CFrame.new(s * (hw - 1.4), 0.33, rzm), WHITE_, M.SmoothPlastic, { collide = false, cast = false })
		end
		for z = road.z1 + 4, road.z2 - 8, 14 do
			Part(f.Roads, "Dash", Vector3.new(0.4, 0.1, 6), CFrame.new(0, 0.33, z + 3), WHITE_, M.SmoothPlastic, { collide = false, cast = false })
		end
		-- arrows: a shaft and a chevron head (tip on +Z, towards the arch) per lane, every 40 studs
		for z = road.z1 + 16, road.z2 - 14, 40 do
			for _, x in ipairs({ -hw / 2, hw / 2 }) do
				Part(f.Roads, "Arrow", Vector3.new(0.7, 0.1, 6), CFrame.new(x, 0.33, z), WHITE_, M.SmoothPlastic, { collide = false, cast = false })
				-- the two arms cross the shaft and each other: three different tops (0.38 / 0.44 / 0.5), no shared faces
				for _, s in ipairs({ -1, 1 }) do
					local ah, ay = s < 0 and 0.16 or 0.22, s < 0 and 0.36 or 0.39
					Part(f.Roads, "Arrow", Vector3.new(0.7, ah, 3.4), CFrame.new(x + s * 1.05, ay, z + 2.1) * CFrame.Angles(0, -s * math.rad(35), 0), WHITE_, M.SmoothPlastic, { collide = false, cast = false })
				end
			end
		end
	end

	for i = 1, MapConfig.BaseCount do
		buildBase(ctx, i)
	end

	-- entry (v26): the Blender finish arch (truss towers at x +-40, checkered banner, start lights) stands IN the entry
	-- fence line, so the fence opening is the arch itself. The run apron leads from the run road through it, the
	-- checkered start line lies under it at the safe-zone edge (EntryZ).
	local az = MapConfig.ArchZ
	local function tpl(name, cf, fallback)
		local m = Prefabs.FromTemplate(name, f.Buildings, cf)
		if not m and fallback then
			fallback()
		end
		return m
	end
	tpl("FinishArch", CFrame.new(0, 0.2, az) * CFrame.Angles(0, math.pi, 0), function()
		for _, s in ipairs({ -1, 1 }) do
			Part(f.Buildings, "ArchPillar", Vector3.new(3, 24, 3), CFrame.new(s * 40, 12, az), C(52, 56, 64), M.Metal)
		end
		Part(f.Buildings, "ArchBeam", Vector3.new(83, 3, 3), CFrame.new(0, 24, az), C(26, 30, 38), M.SmoothPlastic)
		Prefabs.Checker(f.Buildings, CFrame.new(0, 20.4, az), 80, 2.4, 2.8)
	end)
	-- sign sits on top of the arch (mesh top ~27.6): bottom at 28.0, nothing intersects it.
	-- Front (-Z) looks at the plaza: RUN START; Back (+Z) greets the runners coming home: SAFE ZONE
	local archSign = Part(f.Buildings, "ArchSign", Vector3.new(40, 4.4, 0.8), CFrame.new(0, 30.2, az), C(20, 24, 34), M.SmoothPlastic)
	Label(archSign, Enum.NormalId.Front, "RUN START", C(255, 210, 63))
	Label(archSign, Enum.NormalId.Back, "SAFE ZONE", C(255, 255, 255))
	for _, s in ipairs({ -1, 1 }) do
		Part(f.Buildings, "ArchSignFoot", Vector3.new(1.2, 0.4, 0.8), CFrame.new(s * 16, 27.8, az), C(40, 44, 52), M.Metal)
	end

	-- run apron: one wide paved slab from the run road through the arch onto the city grass (top 0.3: 0.1 above the
	-- plaza pavers, 0.3 above the grass), a slate border (top 0.42) and the checkered start line under the arch
	do
		local ap = MapConfig.RunApron
		local AH, alen, azm = ap.half, ap.z2 - ap.z1, (ap.z1 + ap.z2) / 2
		Part(f.Ground, "RunApron", Vector3.new(2 * AH, 0.6, alen), CFrame.new(0, 0, azm), C(184, 176, 164), M.Pavement, { cast = false })
		for _, s in ipairs({ -1, 1 }) do
			Part(f.Ground, "RunApronEdge", Vector3.new(1, 0.3, alen), CFrame.new(s * (AH - 0.56), 0.27, azm), C(120, 116, 110), M.Slate, { cast = false })
		end
		-- the edges between the side borders (0.06 inside the slab and clear of the side borders: no shared faces);
		-- the road end (z1) only beside the run road, stopping at its curbs
		Part(f.Ground, "RunApronEdge", Vector3.new(2 * AH - 2.12, 0.3, 1), CFrame.new(0, 0.27, ap.z2 - 0.56), C(120, 116, 110), M.Slate, { cast = false })
		for _, s in ipairs({ -1, 1 }) do
			Part(f.Ground, "RunApronEdge", Vector3.new(23.74, 0.3, 1), CFrame.new(s * 35.07, 0.27, ap.z1 + 0.56), C(120, 116, 110), M.Slate, { cast = false })
		end
		-- start line: dark band (top 0.4) with white squares (top 0.5), 2 rows, inside the tower feet (+-37.5)
		local SW, n = 74, 48
		Part(f.Ground, "StartLine", Vector3.new(SW + 0.12, 0.2, 3.12), CFrame.new(0, 0.3, MapConfig.EntryZ + 1.5), C(28, 30, 36), M.SmoothPlastic, { collide = false, cast = false })
		for i = 0, n - 1 do
			for row = 0, 1 do
				if (i + row) % 2 == 0 then
					Part(f.Ground, "StartLineSquare", Vector3.new(SW / n, 0.2, 1.5), CFrame.new(-SW / 2 + (i + 0.5) * SW / n, 0.4, MapConfig.EntryZ + 0.75 + row * 1.5), C(245, 245, 245), M.SmoothPlastic, { collide = false, cast = false })
				end
			end
		end
	end

	local deco = {}
	-- lamps: the arm reaches along local +X; y = floor top
	function deco.lamp(x, z, yaw, y)
		y = y or 0.2
		if not Prefabs.FromTemplate("StreetLamp", f.StreetProps, CFrame.new(x, y, z) * CFrame.Angles(0, yaw or 0, 0)) then
			Prefabs.Lamp(f.StreetProps, Vector3.new(x, y + 0.2, z), 1, C(255, 228, 180), yaw or 0)
		end
	end
	function deco.planter(x, z)
		if not Prefabs.FromTemplate("Planter", f.StreetProps, CFrame.new(x, 0.2, z)) then
			Prefabs.Tree(f.StreetProps, Vector3.new(x, 0.4, z), ctx.rng, "palm")
		end
	end
	-- benches are sat looking along local +Z; y = floor top
	function deco.bench(x, z, yaw, y)
		y = y or 0.2
		if not Prefabs.FromTemplate("Bench", f.StreetProps, CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0)) then
			Prefabs.Bench(f.StreetProps, Vector3.new(x, y + 0.2, z), yaw)
		end
	end

	-- the round hub in the middle of the garages (v23)
	buildHub(ctx, deco)

	-- v30 ring road: a lamp between every two neighbouring garages (not in the road gap), the arm reaching towards the
	-- hub, and a tree with a bush on the grass behind, between the garages
	local angles = {}
	for _, a in ipairs(ring.angles) do
		table.insert(angles, a)
	end
	table.sort(angles)
	for k = 1, #angles do
		local a0, a1 = angles[k], angles[k % #angles + 1] + (k == #angles and 360 or 0)
		if a1 - a0 < ring.gap - 1 then
			local a = math.rad((a0 + a1) / 2)
			local dir = Vector3.new(math.cos(a), 0, math.sin(a))
			local lp = Vector3.new(hub.x, 0, hub.z) + dir * (R - 12)
			deco.lamp(lp.X, lp.Z, math.pi - a)
			local tp = Vector3.new(hub.x, 0, hub.z) + dir * (ring.radius + 10)
			Prefabs.Tree(f.StreetProps, Vector3.new(tp.X, 0, tp.Z), ctx.rng, "tree") -- on the grass (top 0)
			Prefabs.Bush(f.StreetProps, Vector3.new(tp.X, 0, tp.Z) - dir * 7, ctx.rng)
		end
	end
	-- lamps along the run road beyond the paving (the platforms of bases 1-2 stand beside it on the paving), the arm
	-- reaching over the road
	for z = hub.z + R + 2.5, road.z2 - 6, 24 do
		for _, s in ipairs({ -1, 1 }) do
			local x = s * (road.halfWidth + 3.5)
			local onPaving = (x - hub.x) ^ 2 + (z - hub.z) ^ 2 < (R - 1) ^ 2
			deco.lamp(x, z, s < 0 and 0 or math.pi, onPaving and 0.2 or 0)
		end
	end
end

local function buildGate(ctx, gate, zone)
	local f = ctx.f
	local pal = zone.palette
	local gz = gate.z
	local gw = MapConfig.GateHalfWidth
	local len = HW - gw - 2
	local A = MapConfig.Signs.arch
	for _, s in ipairs({ -1, 1 }) do
		Part(f.ZoneGates, "Fence", Vector3.new(len, 10, 4), CFrame.new(s * (gw + 2 + len / 2), 5, gz), pal.curb, M.Metal)
		Part(f.ZoneGates, "FenceCap", Vector3.new(len, 0.6, 4.4), CFrame.new(s * (gw + 2 + len / 2), 10.3, gz), C(52, 56, 64), M.Metal, { collide = false })
		Part(f.ZoneGates, "GatePillar", Vector3.new(4, A.y + A.h / 2, 5), CFrame.new(s * (gw + 2), (A.y + A.h / 2) / 2, gz), C(30, 34, 46), M.Metal)
	end
	-- v32: two lines that fit the beam: the district name big, the checkpoint line (its pad is just before the gate)
	-- small; the arena gates name the boss arena (no second banner behind the gate)
	local beam = Part(f.ZoneGates, "GateBeam", Vector3.new(2 * gw + 8, A.h, 5), CFrame.new(0, A.y, gz), C(20, 22, 32), M.Metal)
	beam:SetAttribute("Sign", "arch")
	local name = zone.arena and (zone.name .. " - BOSS") or zone.name
	SignText(beam, Enum.NormalId.Front, { name, MapConfig.Signs.text.checkpoint }, pal.accent, true)
	SignText(beam, Enum.NormalId.Back, { zone.name }, pal.accent)
	local barrier = Part(f.ZoneGates, "GateBarrier_" .. zone.id, Vector3.new(2 * gw, 20, 1.5), CFrame.new(0, 10, gz), C(214, 52, 44), M.SmoothPlastic)
	barrier:SetAttribute("ZoneId", zone.id)
	CollectionService:AddTag(barrier, "ZoneGate")
	Label(barrier, Enum.NormalId.Front, "LOCKED", C(255, 255, 255))
	Label(barrier, Enum.NormalId.Back, "LOCKED", C(255, 255, 255))
end

local function buildEntryFence(ctx, zone)
	local f = ctx.f
	local pal = zone.palette
	local ez = MapConfig.EntryZ
	local ow = MapConfig.EntryHalfWidth
	local len = HW - ow
	for _, s in ipairs({ -1, 1 }) do
		Part(f.ZoneGates, "EntryFence", Vector3.new(len, 8, 3), CFrame.new(s * (ow + len / 2), 4, ez + 1.5), pal.curb, M.Metal)
		Part(f.ZoneGates, "EntryFenceCap", Vector3.new(len, 0.5, 3.4), CFrame.new(s * (ow + len / 2), 8.2, ez + 1.5), C(52, 56, 64), M.Metal, { collide = false })
		-- v26: a stone post closes the fence against each arch tower foot (feet end at |x| 42.5; the post overlaps
		-- it by 0.1 and hides the fence end, its top 9.6 clears the fence cap)
		Part(f.ZoneGates, "EntryPost", Vector3.new(3.6, 9.6, 4.2), CFrame.new(s * 44.2, 4.8, ez + 1.5), C(214, 206, 192), M.Slate)
		Part(f.ZoneGates, "EntryPostCap", Vector3.new(4.2, 0.6, 4.8), CFrame.new(s * 44.2, 9.9, ez + 1.5), C(232, 226, 214), M.Slate, { collide = false })
	end
end

-- v31 Industrial: boom gates stop the traffic (TrafficMath barrier schedule) and walk lights at the crossing show
-- READY / WALK / HURRY / STOP with a countdown (client Hazards animates both from the shared traffic clock)
local function buildBarrier(ctx, road, pal)
	local f = ctx.f
	local b = road.barrier
	local W, z0, M_ = road.width, road.z, road.median
	local YEL, DARK = C(255, 200, 40), C(30, 30, 34)
	-- crossing box: yellow edges, hatched kerb marks; stop lines across each approach
	for _, sx in ipairs({ -1, 1 }) do
		Part(f.Roads, "CrossingEdge", Vector3.new(0.6, 0.12, W - 1), CFrame.new(b.x + sx * b.half, 0.26, z0), YEL, M.SmoothPlastic, { collide = false, cast = false })
	end
	for _, side in ipairs({ -1, 1 }) do
		local dir = (side == -1) and 1 or -1 -- cars on this side drive towards +x * dir
		local stopX = b.x - dir * (b.half + b.gap)
		local zc = z0 + side * (M_ / 2 + road.laneWidth * road.lanesPerSide / 2)
		local laneSpan = road.laneWidth * road.lanesPerSide
		Part(f.Roads, "StopLine", Vector3.new(0.9, 0.12, laneSpan - 0.6), CFrame.new(stopX, 0.26, zc), C(245, 245, 245), M.SmoothPlastic, { collide = false, cast = false })
		-- gate post on the outer sidewalk, arm over this side's lanes (pivot at the post, rotates up about the x axis)
		local gx = stopX - dir * 1.2
		local pz = z0 + side * (W / 2 + 1.6)
		Part(f.StreetProps, "BoomPost", Vector3.new(1.6, 4.2, 1.6), CFrame.new(gx, 0.8 + 2.1, pz), C(240, 190, 40), M.Metal)
		Part(f.StreetProps, "BoomPostCap", Vector3.new(2.2, 0.5, 2.2), CFrame.new(gx, 5.25, pz), DARK, M.Metal, { collide = false })
		Part(f.StreetProps, "BoomCounterweight", Vector3.new(1.2, 1.4, 2.4), CFrame.new(gx, 4.2, pz + side * 1.8), DARK, M.Metal, { collide = false })
		local arm = Instance.new("Model")
		arm.Name = "BoomArm"
		local len = laneSpan + 1
		local pivot = CFrame.new(gx, 4.4, pz)
		local nseg = 6
		local root
		for k = 0, nseg - 1 do
			local seg = Part(arm, "ArmStripe", Vector3.new(0.5, 0.7, len / nseg), pivot * CFrame.new(0, 0, -side * (k + 0.5) * len / nseg), (k % 2 == 0) and C(220, 40, 40) or C(245, 245, 245), M.SmoothPlastic, { collide = false })
			root = root or seg
		end
		Part(arm, "ArmTipLamp", Vector3.new(0.7, 0.7, 0.7), pivot * CFrame.new(0, 0.6, -side * (len - 0.4)), C(255, 60, 40), M.SmoothPlastic, { collide = false, cast = false })
		local hub = Part(arm, "ArmPivot", Vector3.new(0.8, 0.8, 0.8), pivot, DARK, M.Metal, { collide = false })
		arm.PrimaryPart = hub
		arm:SetAttribute("RoadId", road.id)
		arm:SetAttribute("Side", side)
		arm.Parent = f.StreetProps
		CollectionService:AddTag(arm, "BoomArm")
		-- walk light on this sidewalk, facing the far kerb (read it from across the road), and one more facing the
		-- sidewalk behind it
		local lx = b.x - side * math.max(b.half + 1.6, MapConfig.Signs.zebraHalf + MapConfig.Signs.clear + 1) -- v32: off the approach
		local lz = z0 + side * (W / 2 + 3.2)
		Part(f.StreetProps, "WalkLightPole", Vector3.new(0.5, 9, 0.5), CFrame.new(lx, 0.8 + 4.5, lz), C(52, 56, 64), M.Metal)
		local head = Part(f.StreetProps, "WalkLightHead", Vector3.new(3.4, 4.2, 0.8), CFrame.lookAt(Vector3.new(lx, 8.6, lz), Vector3.new(lx, 8.6, z0)), C(24, 24, 28), M.Metal)
		head:SetAttribute("RoadId", road.id)
		CollectionService:AddTag(head, "WalkLight")
		Part(f.StreetProps, "WalkLightVisor", Vector3.new(3.6, 0.3, 1.2), head.CFrame * CFrame.new(0, 2.2, -0.5), C(24, 24, 28), M.Metal, { collide = false })
	end
	-- (v32: the GATE STOPS TRAFFIC sign is one of the road's hazard signs, MapConfig.RoadSigns)
end

-- v31: a sign before a hazard road (seen from the path up to the crossing). v32: beside the crossing, low and wide,
-- one per crossing (MapConfig.RoadSigns / HazardSignSpot; the spot avoids every hazard footprint)
local function hazardSign(ctx, road, cx, key)
	return hazardBoard(ctx, MapConfig.HazardSignSpot(road, cx), key)
end

-- v31 Desert: concrete cover blocks (MapConfig.Gust.blocks, the same list the push reads) and wind vanes on the
-- sidewalks: an arrow that turns to the coming gust + a wind sock (Client Hazards animates both, countdown included)
local function buildGustProps(ctx, zone)
	local f = ctx.f
	local g = MapConfig.Gust
	for _, b in ipairs(g.blocks) do
		local y0 = 0.8 -- sidewalk / median top
		local cf = CFrame.new(b.x, y0 + b.h / 2, b.z)
		local blk = Prefabs.FromTemplate("R_CoverBlock", f.StreetProps, CFrame.new(b.x, y0, b.z)) -- Blender (make_rush.py)
		if not blk then
			blk = Part(f.StreetProps, "CoverBlock", Vector3.new(b.w, b.h, b.d), cf, C(176, 170, 160), M.Concrete)
			for _, s in ipairs({ -1, 1 }) do
				Part(f.StreetProps, "CoverStripe", Vector3.new(b.w + 0.1, 0.6, 0.1), cf * CFrame.new(0, b.h / 2 - 0.6, s * (b.d / 2 + 0.03)), C(255, 190, 40), M.SmoothPlastic, { collide = false, cast = false })
			end
		end
		table.insert(ctx.foot, { x1 = b.x - b.w / 2 - 1, x2 = b.x + b.w / 2 + 1, z1 = b.z - b.d / 2 - 1, z2 = b.z + b.d / 2 + 1 })
	end
	for _, rid in ipairs(zone.roads) do
		local road = MapConfig.Roads[rid]
		for _, s in ipairs({ -1, 1 }) do
			for _, x in ipairs({ -40, 54 }) do
				local z = road.z + s * (road.width / 2 + 4.5)
				Part(f.StreetProps, "WindVanePole", Vector3.new(0.5, 11, 0.5), CFrame.new(x, 0.8 + 5.5, z), C(52, 56, 64), M.Metal)
				local vane = Instance.new("Model")
				vane.Name = "WindVane"
				local top = CFrame.new(x, 11.6, z)
				local hub = Part(vane, "VaneHub", Vector3.new(0.9, 0.9, 0.9), top, C(40, 40, 46), M.Metal, { collide = false })
				-- arrow along +Z from the hub (the client turns it): shaft + two head bars, white with a black edge
				local arrow = Instance.new("Model")
				arrow.Name = "WindArrow"
				Part(arrow, "ArrowShaft", Vector3.new(0.5, 0.9, 6), top * CFrame.new(0, 1.6, 0), C(250, 250, 250), M.SmoothPlastic, { collide = false })
				for _, k in ipairs({ -1, 1 }) do
					Part(arrow, "ArrowHead", Vector3.new(0.5, 0.9, 3), top * CFrame.new(0, 1.6, 2.6) * CFrame.Angles(0, k * math.rad(40), 0) * CFrame.new(0, 0, -1.2), C(250, 250, 250), M.SmoothPlastic, { collide = false })
				end
				arrow.PrimaryPart = Part(arrow, "ArrowPivot", Vector3.new(0.4, 0.4, 0.4), top * CFrame.new(0, 1.6, 0), C(40, 40, 46), M.Metal, { collide = false, t = 1 })
				arrow.Parent = vane
				-- wind sock: four tapering bands, red / white, hanging from the hub along +Z
				local sock = Instance.new("Model")
				sock.Name = "WindSock"
				for i = 0, 3 do
					local r = 1.5 - i * 0.25
					Part(sock, "SockBand", Vector3.new(1.4, r, r), top * CFrame.new(0, -0.6, 0.8 + i * 1.4) * CFrame.Angles(0, math.pi / 2, 0), (i % 2 == 0) and C(230, 60, 40) or C(245, 245, 245), M.Fabric, { collide = false, shape = CYL })
				end
				sock.PrimaryPart = Part(sock, "SockPivot", Vector3.new(0.4, 0.4, 0.4), top * CFrame.new(0, -0.6, 0), C(40, 40, 46), M.Metal, { collide = false, t = 1 })
				sock.Parent = vane
				vane.PrimaryPart = hub
				vane.Parent = f.StreetProps
				CollectionService:AddTag(vane, "WindVane")
			end
		end
	end
end

-- v31 Bridge: the middle bridge = two drawbridge leaves (hinged at the banks) and a safe island between them. Each leaf
-- is a Model tagged BridgeLeaf (pivot on the hinge, flat at rest); the client lifts it on the shared schedule
-- (TrafficMath.BridgeState) and shows the signals; the side bridges stay put (the long way round).
local function buildDrawbridge(ctx, riv)
	local f = ctx.f
	local B = MapConfig.Bridge
	local x, w = B.x, B.w
	local YEL, DARK = C(255, 200, 40), C(28, 28, 32)
	-- island: a solid concrete pier, deck level, with a SAFE marking and posts
	local isl = Part(f.Roads, "SafeIsland", Vector3.new(w + 6, 14, B.island), CFrame.new(x, -6.6, B.zc), C(176, 172, 164), M.Concrete)
	local mark = Part(f.Roads, "SafeIslandMark", Vector3.new(w - 2, 0.1, B.island - 3), CFrame.new(x, 0.45, B.zc), C(60, 190, 90), M.SmoothPlastic, { collide = false, cast = false })
	Label(mark, Enum.NormalId.Top, "SAFE ISLAND", C(255, 255, 255))
	for _, sx in ipairs({ -1, 1 }) do
		Part(f.Roads, "IslandRail", Vector3.new(0.4, 0.4, B.island), CFrame.new(x + sx * (w / 2 + 2.8), 3.2, B.zc), C(240, 240, 240), M.Metal, { collide = false })
		-- review fix: island guards (invisible walls) along both sides and across the 3-stud ledges beside each leaf end
		Part(f.Roads, "IslandGuard", Vector3.new(0.4, 5, B.island), CFrame.new(x + sx * (w / 2 + 2.8), 2.9, B.zc), C(240, 240, 240), M.SmoothPlastic, { t = 1 })
		for _, sz in ipairs({ -1, 1 }) do
			Part(f.Roads, "IslandGuard", Vector3.new(2.8, 5, 0.4), CFrame.new(x + sx * (w / 2 + 1.4), 2.9, B.zc + sz * (B.island / 2 - 0.2)), C(240, 240, 240), M.SmoothPlastic, { t = 1 })
		end
		for _, sz in ipairs({ -1, 1 }) do
			Part(f.Roads, "IslandPost", Vector3.new(0.6, 3, 0.6), CFrame.new(x + sx * (w / 2 + 2.8), 1.9, B.zc + sz * (B.island / 2 - 0.5)), C(240, 240, 240), M.Metal)
		end
	end
	isl:SetAttribute("SafeIsland", true)
	for i, sp in ipairs(B.spans) do
		local L = sp.z2 - sp.z1
		local hinge = CFrame.new(x, -0.1, sp.hinge)
		local leaf = Instance.new("Model")
		leaf.Name = "BridgeLeaf"
		local pivot = Part(leaf, "LeafHinge", Vector3.new(w, 1.2, 1.2), hinge, C(60, 62, 70), M.Metal, { shape = CYL, collide = false })
		pivot.CFrame = hinge * CFrame.Angles(0, 0, 0)
		local at = function(dz, y)
			return hinge * CFrame.new(0, y or 0, sp.dir * dz)
		end
		local deck = Prefabs.FromTemplate("R_BridgeLeaf", leaf, hinge * CFrame.Angles(0, (sp.dir > 0) and 0 or math.pi, 0), { scale = L / 25 }) -- Blender (make_rush.py)
		if deck then
			-- review fix: the Blender rails / posts never collide (as in the fallback): a lifting leaf must not shove
			-- anyone on the bank
			for _, d in ipairs(deck:GetDescendants()) do
				if d:IsA("BasePart") and (d.Name == "White" or d.Name == "Metal") then
					d.CanCollide = false
				end
			end
		else
			Part(leaf, "LeafDeck", Vector3.new(w, 1, L), at(L / 2), C(150, 104, 62), M.Wood)
			for _, sx in ipairs({ -1, 1 }) do
				Part(leaf, "LeafRail", Vector3.new(0.4, 0.4, L), at(L / 2, 3.3) * CFrame.new(sx * (w / 2 - 0.2), 0, 0), C(240, 240, 240), M.Metal, { collide = false })
				for dz = 1, L - 1, 6 do
					Part(leaf, "LeafPost", Vector3.new(0.4, 3, 0.4), at(dz, 2) * CFrame.new(sx * (w / 2 - 0.2), 0, 0), C(240, 240, 240), M.Metal, { collide = false })
				end
			end
		end
		-- hazard stripes across the tip and the hinge end (the client blinks them) + two tip beacons
		for _, dz in ipairs({ 0.8, L - 0.8 }) do
			for k = 0, 7 do
				Part(leaf, "LeafStripe", Vector3.new(w / 8, 0.12, 1.4), at(dz, 0.46) * CFrame.new(-w / 2 + (k + 0.5) * w / 8, 0, 0), (k % 2 == 0) and YEL or DARK, M.SmoothPlastic, { collide = false, cast = false })
			end
		end
		for _, sx in ipairs({ -1, 1 }) do
			Part(leaf, "LeafLamp", Vector3.new(0.9, 0.9, 0.9), at(L - 0.6, 3.9) * CFrame.new(sx * (w / 2 - 0.2), 0, 0), C(255, 150, 30), M.SmoothPlastic, { collide = false, cast = false })
		end
		-- review fix: end rails on the bank and on the island side of the leaf; the client makes them solid from
		-- lifting until the leaf is down again, so nobody walks onto or up a raised leaf
		for _, gz in ipairs({ sp.hinge - sp.dir * 0.7, sp.hinge + sp.dir * (L + 0.7) }) do
			local gate = Part(f.StreetProps, "LeafGate", Vector3.new(w, 4, 0.5), CFrame.new(x, 0.4 + 2, gz), C(255, 200, 40), M.SmoothPlastic, { t = 1, collide = false })
			gate:SetAttribute("Span", i)
			CollectionService:AddTag(gate, "LeafGate")
		end
		leaf.PrimaryPart = pivot
		leaf:SetAttribute("Span", i)
		leaf.Parent = f.Roads
		CollectionService:AddTag(leaf, "BridgeLeaf")
		-- signals at both ends of the leaf, facing whoever is about to step on: one on the bank, one on the island
		for _, e in ipairs({ { z = sp.hinge - sp.dir * 2.5, face = -sp.dir }, { z = (sp.dir > 0) and (sp.z2 + 2) or (sp.z1 - 2), face = sp.dir } }) do
			local hx = x + math.max(w / 2 + 1.6, MapConfig.Signs.zebraHalf + MapConfig.Signs.clear + 0.6) -- v32: off the approach
			Part(f.StreetProps, "BridgeSignalPole", Vector3.new(0.5, 9, 0.5), CFrame.new(hx, 0.4 + 4.5, e.z), C(52, 56, 64), M.Metal)
			local head = Part(f.StreetProps, "BridgeSignalHead", Vector3.new(3.4, 4.2, 0.8), CFrame.lookAt(Vector3.new(hx, 8.4, e.z), Vector3.new(hx, 8.4, e.z + e.face * 10)), C(24, 24, 28), M.Metal)
			head:SetAttribute("Span", i)
			CollectionService:AddTag(head, "BridgeSignal")
		end
	end
	-- sign on the south bank, read before the river (v32: beside the bridge path, low and wide)
	hazardBoard(ctx, MapConfig.HazardSignSpot(nil, x, riv.z1 - 2), "bridge")
end

local buildRail, buildRiver, buildArena -- forward
local function buildRoad(ctx, road, pal, zid)
	local f = ctx.f
	if road.rail then
		return buildRail(ctx, road, pal)
	end
	zid = MapConfig.Zones[zid].style
	local W, z0, len = road.width, road.z, TrafficMath.Length
	local M_ = road.median
	local rid = road.id
	Part(f.Roads, "Road" .. rid, Vector3.new(len, 0.4, W), CFrame.new(0, 0, z0), pal.road, M.Asphalt)
	for _, s in ipairs({ -1, 1 }) do
		Part(f.Roads, "EdgeLine", Vector3.new(len, 0.1, 0.5), CFrame.new(0, 0.24, z0 + s * (W / 2 - 0.8)), WHITE, M.SmoothPlastic, { collide = false, cast = false })
		Part(f.Roads, "MedianLine", Vector3.new(len, 0.1, 0.35), CFrame.new(0, 0.24, z0 + s * (M_ / 2 + 0.5)), YELLOW, M.SmoothPlastic, { collide = false, cast = false })
		Part(f.Sidewalks, "Sidewalk", Vector3.new(2 * HW, 1.6, MapConfig.SidewalkWidth), CFrame.new(0, 0, z0 + s * (W / 2 + MapConfig.SidewalkWidth / 2)), pal.sidewalk, M.Concrete)
		if road.lanesPerSide >= 2 then
			local zl = z0 + s * (M_ / 2 + road.laneWidth)
			for x = -HW + 6, HW - 6, 14 do
				Part(f.Roads, "Dash", Vector3.new(6, 0.1, 0.4), CFrame.new(x, 0.24, zl), WHITE, M.SmoothPlastic, { collide = false, cast = false })
			end
		end
	end
	Part(f.Sidewalks, "Median", Vector3.new(2 * HW, 1.6, M_), CFrame.new(0, 0, z0), pal.curb, M.Concrete)
	local top = (zid == "neon") and C(50, 40, 90) or ((zid == "industrial") and C(130, 120, 100) or C(96, 160, 90))
	Part(f.Sidewalks, "MedianTop", Vector3.new(2 * HW - 4, 0.1, M_ - 1.4), CFrame.new(0, 0.85, z0), top, (zid == "city" or zid == "highway") and M.Grass or M.Concrete)

	for ri, lane in ipairs(TrafficMath.RoadLanes[rid]) do
		for _, x in ipairs({ -HW + 25, -nx(75), nx(75), HW - 25 }) do
			for _, s in ipairs({ -1, 1 }) do
				Part(f.Roads, "Arrow", Vector3.new(3.5, 0.1, 0.5), CFrame.new(x, 0.24, lane.z + s * 0.9) * CFrame.Angles(0, math.atan2(-s * 1.8, -3 * lane.dir), 0), WHITE, M.SmoothPlastic, { collide = false, cast = false })
			end
		end
		local sx = TrafficMath.MinX * lane.dir
		local a = Part(f.TrafficRoutes, string.format("Road%02d_Lane%d_Start", rid, ri), Vector3.new(1, 1, 1), CFrame.new(sx, 1, lane.z), C(255, 255, 255), M.SmoothPlastic, { t = 1, collide = false })
		local b = Part(f.TrafficRoutes, string.format("Road%02d_Lane%d_End", rid, ri), Vector3.new(1, 1, 1), CFrame.new(-sx, 1, lane.z), C(255, 255, 255), M.SmoothPlastic, { t = 1, collide = false })
		for _, n in ipairs({ a, b }) do
			n:SetAttribute("RoadId", rid)
			n:SetAttribute("Dir", lane.dir)
			n:SetAttribute("Speed", math.floor(lane.speed * 10) / 10)
		end
	end
	for _, x in ipairs({ -HW * 0.5, 0, HW * 0.5 }) do
		for _, s in ipairs({ -1, 1 }) do
			local zs = z0 + s * (M_ / 2 + 1.6)
			while math.abs(zs - z0) < W / 2 - 1 do
				Part(f.Roads, "Zebra", Vector3.new(7, 0.12, 1.6), CFrame.new(x, 0.25, zs), WHITE, M.SmoothPlastic, { collide = false, cast = false })
				zs = zs + s * 3.2
			end
		end
	end
	-- v32: this road's hazard signs (built last, MapConfig.RoadSigns): kerb props keep out of their x range on their
	-- sidewalk (s = +1 far, -1 near) so nothing stands in front of them
	local mySigns = {}
	for _, rs in ipairs(MapConfig.RoadSigns()) do
		if rs.road == road then
			table.insert(mySigns, MapConfig.HazardSignSpot(road, rs.cx))
		end
	end
	local function signAt(px, s, margin)
		for _, sp in ipairs(mySigns) do
			if ((s > 0) == sp.far) and px > sp.x1 - margin and px < sp.x2 + margin then
				return sp
			end
		end
		return nil
	end
	local v = 1
	for x = -(HW - 30), HW - 30, 60 do
		for _, s in ipairs({ -1, 1 }) do
			-- v32: no lamp pole on a crossing approach or in front of the arch ahead (the middle crossing keeps 24 clear)
			-- (moved to the traffic-light side) and none in front of a hazard sign on the far sidewalk
			local lx = x + s * 30
			local cx = nearCrossing(lx, 24)
			if cx and (cx == 0 or math.abs(lx - cx) < MapConfig.Signs.zebraHalf + MapConfig.Signs.clear + 1) then
				local d = (cx == 0) and 24 or (MapConfig.Signs.zebraHalf + MapConfig.Signs.clear + 1)
				lx = cx - MapConfig.SignSide(cx, road) * d
			end
			local sp = signAt(lx, s, 3)
			if sp then
				lx = (math.abs(sp.x1 - 3 - lx) < math.abs(sp.x2 + 3 - lx)) and (sp.x1 - 3.5) or (sp.x2 + 3.5)
			end
			Prefabs.Lamp(f.StreetProps, Vector3.new(lx, 0.8, z0 + s * (W / 2 + 1.6)), v, pal.accent, (s < 0) and (-math.pi / 2) or (math.pi / 2))
		end
		v = v % 3 + 1
	end
	for x = -(HW - 20), HW - 20, 50 do
		local onCrossing = nearCrossing(x, 12) -- v31: keep the islands free; v32: every crossing's median
		if ctx.rng() < MapConfig.DecorationDensity + 0.15 and not (road.barrier and math.abs(x - road.barrier.x) < 16) and not onCrossing then
			if zid == "neon" then
				Prefabs.Lamp(f.StreetProps, Vector3.new(x, 0.8, z0), 3, pal.accent2, 0)
			elseif zid == "industrial" or zid == "highway" then
				Prefabs.Barrier(f.StreetProps, Vector3.new(x, 0.8, z0), 0, (zid == "highway") and C(190, 192, 200) or C(240, 190, 40))
			else
				Prefabs.Tree(f.StreetProps, Vector3.new(x, 0.8, z0), ctx.rng, "tree")
			end
		end
	end
	local lights = {}
	for _, x in ipairs(MapConfig.CrossingXs()) do
		if road.barrier and math.abs(x - road.barrier.x) < 16 then
			continue -- v31: the barrier crossing has its own walk lights
		end
		-- v32: off the crossing approach, on the other side from the hazard sign (MapConfig.TrafficLightSpots)
		for _, tl in ipairs(MapConfig.TrafficLightSpots(road, x)) do
			Prefabs.TrafficLight(f.StreetProps, Vector3.new(tl.x, 0.8, tl.z), tl.yaw)
			table.insert(lights, tl.x)
		end
	end
	local function nearLight(px)
		for _, lx in ipairs(lights) do
			if math.abs(px - lx) < 4 then
				return true
			end
		end
		return false
	end
	local srng = ctx.rng
	for x = -(HW - 10), HW - 10, 65 do
		for _, s in ipairs({ -1, 1 }) do
			local px = x + rr(srng, -8, 8)
			if math.abs(px) > 12 and math.abs(math.abs(px) - HW * 0.5) > 10 and not nearLight(px) and not signAt(px, s, 2) then
				local pz = z0 + s * (W / 2 + 4.8)
				local roll = srng()
				if zid == "city" or zid == "highway" then
					if roll < 0.4 then
						Prefabs.Hydrant(f.StreetProps, Vector3.new(px, 0.8, pz))
					elseif roll < 0.75 then
						Prefabs.Bin(f.StreetProps, Vector3.new(px, 0.8, pz), pal.accent2)
					end
				elseif zid == "industrial" then
					if roll < 0.6 then
						Prefabs.Cone(f.StreetProps, Vector3.new(px, 0.8, pz))
					end
				elseif roll < 0.5 then
					Prefabs.Bin(f.StreetProps, Vector3.new(px, 0.8, pz), pal.accent)
				end
			end
		end
	end
	if zid == "city" then
		for _, s in ipairs({ -1, 1 }) do
			Prefabs.BusStop(f.StreetProps, Vector3.new(s * (HW - 15), 0.8, z0 + s * (W / 2 + 4)), (s < 0) and math.pi or 0, pal.accent2)
		end
	elseif zid == "highway" then
		Prefabs.Gantry(f.StreetProps, -(HW - 35), z0, W, "NEXT EXIT  >>  INDUSTRIAL", pal.accent)
		Prefabs.Gantry(f.StreetProps, HW - 35, z0, W, "<<  CITY CENTER", pal.accent)
	elseif zid == "industrial" then
		for x = -(HW - 30), HW - 30, 80 do
			for _, c in ipairs({ { x + 20, z0 + M_ / 2 - 1.2 }, { x - 20, z0 - M_ / 2 + 1.2 } }) do
				if not (road.barrier and math.abs(c[1] - road.barrier.x) < 12) then -- v31: keep the crossing clear
					Prefabs.Cone(f.StreetProps, Vector3.new(c[1], 0.8, c[2]))
				end
			end
		end
	elseif zid == "neon" then
		for x = -(HW - 30), HW - 30, 80 do
			Prefabs.Lamp(f.StreetProps, Vector3.new(x, 0.8, z0), 2, C(255, 200, 140), 0)
		end
	end
	if road.barrier then
		buildBarrier(ctx, road, pal)
	end
	-- v32: the hazard / kerb signs of this road, one readable board per crossing at most (MapConfig.RoadSigns)
	for _, rs in ipairs(MapConfig.RoadSigns()) do
		if rs.road == road then
			hazardSign(ctx, road, rs.cx, rs.key)
		end
	end
	if road.packs then
		-- review fix: the full crossing is only safe at x = 0; every crossing gets a painted WAIT box on the median and
		-- the side zebras a STOP ON THE MEDIAN / LOOK AGAIN sign (v32: that sign replaces the small LOOK AGAIN boards)
		for _, cx in ipairs(MapConfig.CrossingXs()) do
			local box = Part(f.StreetProps, "WaitBox", Vector3.new(9, 0.12, M_ - 2), CFrame.new(cx, 0.92, z0), C(255, 210, 40), M.SmoothPlastic, { collide = false, cast = false })
			SignText(box, Enum.NormalId.Top, { "WAIT HERE" }, C(20, 20, 24))
		end
	end
	if road.drift then
		-- v31 Drift: low concrete barriers along both edges of the wide median (gaps at the crossings and every 30
		-- studs to step in); inner lanes never weave and drift outwards, so behind them nothing can reach you
		local cuts = { -HW * 0.5, 0, HW * 0.5 }
		for xs = -HW + 6, HW - 28, 30 do
			local a, b = xs, xs + 22
			for _, cx in ipairs(cuts) do
				if cx + 6 > a and cx - 6 < b then
					if cx - 6 - a > cx + 6 - b then -- keep the longer piece
						b = cx - 6
					else
						a = cx + 6
					end
				end
			end
			if b - a >= 6 then
				for _, s in ipairs({ -1, 1 }) do
					Part(f.StreetProps, "InnerBarrier", Vector3.new(b - a, 2.2, 0.9), CFrame.new((a + b) / 2, 0.8 + 1.1, z0 + s * (M_ / 2 - 0.6)), C(196, 196, 200), M.Concrete)
					Part(f.StreetProps, "InnerBarrierStripe", Vector3.new(b - a, 0.4, 0.95), CFrame.new((a + b) / 2, 0.8 + 1.8, z0 + s * (M_ / 2 - 0.6)), C(255, 90, 140), M.SmoothPlastic, { collide = false, cast = false })
				end
			end
		end
	end
	if road.island then
		-- v31 City: a SAFE refuge on the median at every crossing: green paint with a white border, SAFE painted on
		-- it and a bollard at each corner; no car's hit box reaches the median (MapConfig.Validate). v32: no SAFE
		-- board on a pole (it stood between the player and the road); each overlay sits 0.08 above what it covers
		local top = 0.9
		local iz = M_ - 1.4
		for _, x in ipairs(MapConfig.CrossingXs()) do
			Part(f.StreetProps, "SafeIslandBorder", Vector3.new(13, 0.1, iz), CFrame.new(x, top + 0.03, z0), WHITE, M.SmoothPlastic, { collide = false, cast = false })
			local paint = Part(f.StreetProps, "SafeIsland", Vector3.new(12, 0.12, iz - 1), CFrame.new(x, top + 0.1, z0), C(60, 190, 90), M.SmoothPlastic, { collide = false, cast = false })
			SignText(paint, Enum.NormalId.Top, { "SAFE" }, WHITE)
			for _, sx in ipairs({ -1, 1 }) do
				for _, sz in ipairs({ -1, 1 }) do
					local bx, bz = x + sx * 5.6, z0 + sz * (iz / 2 - 0.6)
					local tpl = Prefabs.FromTemplate("R_Bollard", f.StreetProps, CFrame.new(bx, top, bz)) -- Blender (make_rush.py)
					if not tpl then
						Part(f.StreetProps, "Bollard", Vector3.new(3, 0.9, 0.9), CFrame.new(bx, top + 1.5, bz) * CFrame.Angles(0, 0, math.pi / 2), C(250, 250, 250), M.SmoothPlastic, { shape = Enum.PartType.Cylinder })
						Part(f.StreetProps, "BollardBand", Vector3.new(0.6, 0.95, 0.95), CFrame.new(bx, top + 2.2, bz) * CFrame.Angles(0, 0, math.pi / 2), C(60, 190, 90), M.SmoothPlastic, { shape = Enum.PartType.Cylinder, collide = false })
						Part(f.StreetProps, "BollardCap", Vector3.new(0.3, 1, 1), CFrame.new(bx, top + 3.05, bz) * CFrame.Angles(0, 0, math.pi / 2), C(255, 205, 40), M.SmoothPlastic, { shape = Enum.PartType.Cylinder, collide = false })
					end
				end
			end
		end
	end
	if zid == "highway" then
		for _, s in ipairs({ -1, 1 }) do
			local x = s * nx(75)
			Part(f.Buildings, "OverpassDeck", Vector3.new(14, 2, W + 28), CFrame.new(x, 16, z0), C(150, 154, 162), M.Concrete)
			Part(f.Buildings, "OverpassRailA", Vector3.new(0.6, 1.4, W + 28), CFrame.new(x - 6.7, 17.7, z0), C(190, 192, 198), M.Metal, { collide = false })
			Part(f.Buildings, "OverpassRailB", Vector3.new(0.6, 1.4, W + 28), CFrame.new(x + 6.7, 17.7, z0), C(190, 192, 198), M.Metal, { collide = false })
			for _, k in ipairs({ -1, 1 }) do
				Part(f.Buildings, "OverpassPillar", Vector3.new(6, 15, 6), CFrame.new(x, 7.5, z0 + k * (W / 2 + 12)), C(130, 134, 142), M.Concrete)
			end
		end
	end
end

local function placeBlock(ctx, blk, pal, zid)
	local f = ctx.f
	local zidFull = zid
	zid = MapConfig.Zones[zid].style
	local rng = ctx.rng
	local zA, zB = blk[1], blk[2]
	local depth = zB - zA
	-- v26: the first city block (z 84..126, right behind the arch) is the run start: buildings stay at the sides,
	-- no decor in the middle (|x| < 66) and the path starts where the run apron ends
	local runStart = zA <= MapConfig.EntryZ + 10
	local function clearSpot(x)
		return not (runStart and math.abs(x) < 66)
	end
	local rows = {}
	local rd = math.max(0, math.min(34, (depth - 24) / 2))
	if rd >= 12 then
		rows = { { dir = 1, edge = zA }, { dir = -1, edge = zB } }
	elseif depth >= 40 then
		rd = math.min(24, depth - 20)
		rows = { { dir = 1, edge = zB, back = true } }
	end
	local arche = Prefabs.Archetypes[zid]
	for _, row in ipairs(rows) do
		for _, side in ipairs({ -1, 1 }) do
			local cursor = HW - 10
			local guard = 0
			while guard < 12 do
				guard = guard + 1
				local a = pick(rng, arche)
				local w = rr(rng, a[2], a[3])
				-- v32: never up to the side zebra (x = HW/2): its walkway leads into the block, not into a wall
				if cursor - w < math.max(nx(94), HW * 0.5 + MapConfig.Signs.zebraHalf + 8) then break end
				local d = a[1] == "billboard" and 8 or math.max(12, rd - rr(rng, 0, 3))
				local h = rr(rng, a[4], a[5])
				local cx = side * (cursor - w / 2)
				local zc, yaw
				if row.back then
					zc = row.edge - d / 2
					yaw = 0
				elseif row.dir == 1 then
					zc = row.edge + d / 2
					yaw = 0
				else
					zc = row.edge - d / 2
					yaw = math.pi
				end
				local cf = CFrame.new(cx, 0, zc) * CFrame.Angles(0, yaw, 0)
				local model = Instance.new("Model")
				model.Name = a[1]
				Prefabs.Building(a[1], model, cf, w, d, h, pal, rng)
				model.Parent = f.Buildings
				table.insert(ctx.foot, { x1 = cx - w / 2, x2 = cx + w / 2, z1 = zc - d / 2, z2 = zc + d / 2 })
				cursor = cursor - w - rr(rng, 4, 8)
			end
		end
	end

	local pathCol = (zid == "neon") and C(44, 36, 78) or ((zid == "industrial") and C(150, 142, 128) or pal.sidewalk)
	local pA = runStart and math.max(zA, MapConfig.RunApron.z2) or zA
	Part(f.Ground, "BlockPath", Vector3.new(26, 0.12, zB - pA), CFrame.new(0, 0.06, (pA + zB) / 2), pathCol, M.Concrete, { collide = false })
	for _, s in ipairs({ -1, 1 }) do
		Part(f.Ground, "BlockPathEdge", Vector3.new(0.8, 0.16, zB - pA), CFrame.new(s * 13.4, 0.08, (pA + zB) / 2), C(250, 246, 238), M.Concrete, { collide = false, cast = false })
	end
	if depth > 50 and not runStart then
		if zid == "city" or zid == "highway" then
			for _, s in ipairs({ -1, 1 }) do
				Prefabs.FlowerBed(f.StreetProps, Vector3.new(s * 22, 0, zA + depth * 0.3), 6, 10, rng)
				Prefabs.Hedge(f.StreetProps, CFrame.new(s * 70, 0, zA + depth * 0.65) * CFrame.Angles(0, math.pi / 2, 0), 14)
				table.insert(ctx.foot, { x1 = s * 70 - 1.5, x2 = s * 70 + 1.5, z1 = zA + depth * 0.65 - 7, z2 = zA + depth * 0.65 + 7 })
				table.insert(ctx.foot, { x1 = s * 22 - 3, x2 = s * 22 + 3, z1 = zA + depth * 0.3 - 5, z2 = zA + depth * 0.3 + 5 })
			end
		elseif zid == "industrial" then
			local fx = rr(rng, 40, 70) * (rng() < 0.5 and -1 or 1)
			local fz = zA + depth * 0.5
			Prefabs.Forklift(f.StreetProps, Vector3.new(fx, 0, fz), rr(rng, 0, math.pi * 2))
			table.insert(ctx.foot, { x1 = fx - 6, x2 = fx + 6, z1 = fz - 6, z2 = fz + 6 })
			for k = 1, 3 do
				local px, pz = -fx + rr(rng, -10, 10), zA + depth * (0.25 + k * 0.15)
				Prefabs.Pallet(f.StreetProps, Vector3.new(px, 0, pz), rr(rng, 0, 1), rng)
				table.insert(ctx.foot, { x1 = px - 3, x2 = px + 3, z1 = pz - 3, z2 = pz + 3 })
			end
		end
	end
	-- car atmosphere: parked cars and tire stacks off the main path
	if depth > 38 and zid ~= "neon" then
		for _, sx in ipairs({ -1, 1 }) do
			local px, pz = sx * rr(rng, 48, 58), zA + depth * 0.5
			if clearSpot(px) and not inFootprint(ctx.foot, px, pz, 6) then
				local kinds = (zid == "industrial") and { "pickup", "truck", "service" } or nil
				Prefabs.ParkedCar(f.StreetProps, CFrame.new(px, 0.15, pz) * CFrame.Angles(0, math.pi / 2 + (rng() < 0.5 and math.pi or 0), 0), rng, kinds)
				table.insert(ctx.foot, { x1 = px - 5, x2 = px + 5, z1 = pz - 10, z2 = pz + 10 })
			end
			local tx, tz = sx * rr(rng, 30, 40), zA + depth * rr(rng, 0.2, 0.8)
			if clearSpot(tx) and not inFootprint(ctx.foot, tx, tz, 4) then
				Prefabs.TireStack(f.StreetProps, Vector3.new(tx, 0, tz), rng)
				table.insert(ctx.foot, { x1 = tx - 3, x2 = tx + 3, z1 = tz - 3, z2 = tz + 3 })
			end
		end
	end
	local rngd = MapConfig.DecorationDensity
	local n = math.floor(depth / 14 * rngd)
	for _ = 1, n do
		local x = rr(rng, 14, nx(85)) * (rng() < 0.5 and -1 or 1) -- v31 review fix: buildings start at nx(94)
		local z = rr(rng, zA + 6, zB - 6)
		if not clearSpot(x) or inFootprint(ctx.foot, x, z, 3) then -- v31 review fix: never in a hazard / prop footprint
			continue
		elseif zid == "neon" then
			Prefabs.Lamp(f.StreetProps, Vector3.new(x, 0.4, z), 3, C(255, 200, 140), 0)
		elseif zid == "industrial" then
			Prefabs.Barrel(f.StreetProps, Vector3.new(x, 0.4, z), pick(rng, { C(200, 70, 50), C(70, 110, 190) }))
		else
			Prefabs.Tree(f.StreetProps, Vector3.new(x, 0.4, z), rng, (zid == "highway") and "palm" or "tree")
		end
	end
	for _ = 1, math.floor(depth / 45) do
		local bx = rr(rng, 16, 70) * (rng() < 0.5 and -1 or 1)
		local bz = rr(rng, zA + 10, zB - 10)
		if clearSpot(bx) and not inFootprint(ctx.foot, bx, bz, 3) then
			Prefabs.Bench(f.StreetProps, Vector3.new(bx, 0, bz), rr(rng, 0, math.pi * 2))
		end
	end
	if zid == "city" and depth > 60 and not runStart then
		Prefabs.Kiosk(f.StreetProps, Vector3.new(rr(rng, 18, 40) * (rng() < 0.5 and -1 or 1), 0, (zA + zB) / 2), 0, pick(rng, pal.buildings), "SNACKS")
	end
	-- v32: only between two roads (never right after the gate arch or in front of the next one) and off hazard footprints
	local zoneCfg = MapConfig.Zones[zidFull]
	local between = zA > zoneCfg.zMin + 1 and zB < zoneCfg.zMax - 1
	local bz = (zA + zB) / 2
	local inHazard = false
	for _, h in ipairs(MapConfig.HazardRects()) do
		if h.x1 < 18 and h.x2 > -18 and h.z1 < bz + 2 and h.z2 > bz - 2 then
			inHazard = true
		end
	end
	if zid == "neon" and between and not inHazard then
		local zc = bz
		-- v32: narrower and higher, text padded inside the board; the traffic lights / lamps stand outside its sight lines
		local BW, BY, BH = 32, 18.4, 4.4
		for _, sx in ipairs({ -1, 1 }) do
			Part(f.StreetProps, "BannerPost", Vector3.new(1.2, BY + BH / 2, 1.2), CFrame.new(sx * (BW / 2 + 0.6), (BY + BH / 2) / 2, zc), C(52, 56, 64), M.Metal)
		end
		local ban = Part(f.StreetProps, "Banner", Vector3.new(BW, BH, 0.5), CFrame.new(0, BY, zc), C(30, 34, 44), M.SmoothPlastic)
		ban:SetAttribute("Sign", "banner")
		SignText(ban, Enum.NormalId.Front, { "NIGHT RACERS ONLY" }, C(255, 170, 60))
		SignText(ban, Enum.NormalId.Back, { "DRIVE SAFE" }, C(255, 255, 255))
		table.insert(ctx.foot, { x1 = -BW / 2 - 1.5, x2 = BW / 2 + 1.5, z1 = zc - 1.5, z2 = zc + 1.5 })
	end
end

local function genSpawnPoints(ctx, zid, blocks, roads)
	local f = ctx.f
	local rng = ctx.rng
	local pal = MapConfig.Zones[zid].palette
	local counts = PartConfig.PointCounts[zid]
	local placed = {}
	local idc = 0
	local function addPoint(x, y, z, risk)
		idc = idc + 1
		local p = Part(f.PartSpawnPoints, string.format("SP_%s_%s_%02d", zid, risk, idc), Vector3.new(2, 0.4, 2), CFrame.new(x, y + 0.2, z), C(255, 255, 255), M.SmoothPlastic, { t = 1, collide = false })
		p:SetAttribute("ZoneId", zid)
		p:SetAttribute("Risk", risk)
		table.insert(placed, { x = x, z = z })
	end
	local function farFromOthers(x, z, minD)
		for _, p in ipairs(placed) do
			local dx, dz = p.x - x, p.z - z
			if dx * dx + dz * dz < minD * minD then return false end
		end
		return true
	end

	local xs = { -(HW - 30), -nx(90), nx(90), HW - 30 }
	local rcount = 0
	for _, r in ipairs(roads) do
		for _, x in ipairs(xs) do
			if rcount < counts.risky then
				addPoint(x + rr(rng, -12, 12), MapConfig.SidewalkTopY, r.z, "risky")
				rcount = rcount + 1
			end
		end
	end

	for _, rp in ipairs(ctx.riverPoints or {}) do
		addPoint(rp.X, rp.Y, rp.Z, "risky") -- loot in the middle of the narrow side bridges
	end

	-- scrap crates right on the traffic lanes: the best loot, the worst place to stand
	local nRoad = counts.road or 0
	for ri, r in ipairs(roads) do
		local lanes = TrafficMath.RoadLanes[r.id]
		-- v34: the remainder goes to the deeper roads, so every crate in PointCounts is placed
		local per = math.floor(nRoad / #roads) + ((#roads - ri) < (nRoad % #roads) and 1 or 0)
		for k = 1, per do
			local lane = lanes[(k - 1) % #lanes + 1]
			addPoint(rr(rng, -(HW - 40), HW - 40), MapConfig.RoadTopY, lane.z, "road")
		end
	end

	local safe = 0
	if zid == "city" then
		for k = 1, 4 do
			addPoint(-60 + (k - 1) * 40 + rr(rng, -6, 6), 0, MapConfig.EntryZ + 18 + rr(rng, 0, 26), "safe")
			safe = safe + 1
		end
	end
	local tries = 0
	while safe < counts.safe and tries < 600 do
		tries = tries + 1
		local blk = blocks[math.floor(rng() * #blocks) + 1]
		local x = rr(rng, -(HW - 30), HW - 30)
		local z = rr(rng, blk[1] + 5, blk[2] - 5)
		if not inFootprint(ctx.foot, x, z, 5) and farFromOthers(x, z, 24) then
			addPoint(x, 0, z, "safe")
			safe = safe + 1
		end
	end
end

-- Docks: two railway tracks with a level crossing (lights blink client-side when a train comes)
buildRail = function(ctx, road, pal)
	local f = ctx.f
	local W, z0, len = road.width, road.z, TrafficMath.Length
	local GRAVEL, SLEEPER, RAIL = C(120, 112, 104), C(86, 62, 44), C(170, 174, 182)
	Part(f.Roads, "RailBed", Vector3.new(len, 0.4, W), CFrame.new(0, 0, z0), GRAVEL, M.Slate)
	for _, lane in ipairs(TrafficMath.RoadLanes[road.id]) do
		for x = -len / 2 + 2, len / 2 - 2, 4 do
			Part(f.Roads, "Sleeper", Vector3.new(1.2, 0.2, 7), CFrame.new(x, 0.3, lane.z), SLEEPER, M.Wood, { collide = false, cast = false })
		end
		for _, s in ipairs({ -1, 1 }) do
			Part(f.Roads, "Rail", Vector3.new(len, 0.3, 0.4), CFrame.new(0, 0.55, lane.z + s * 2.6), RAIL, M.Metal, { collide = false })
		end
	end
	for _, s in ipairs({ -1, 1 }) do
		Part(f.Sidewalks, "Sidewalk", Vector3.new(2 * HW, 1.6, MapConfig.SidewalkWidth), CFrame.new(0, 0, z0 + s * (W / 2 + MapConfig.SidewalkWidth / 2)), pal.sidewalk, M.Concrete)
	end
	-- crossing planks + signals where the running lanes / paths cross
	Part(f.Roads, "CrossingPlanks", Vector3.new(28, 0.3, W), CFrame.new(0, 0.36, z0), C(150, 104, 62), M.Wood)
	for _, x in ipairs({ -HW * 0.5, 0, HW * 0.5 }) do
		for _, s in ipairs({ -1, 1 }) do
			local px, pz = x + s * 16, z0 + s * (W / 2 + 2.5)
			Part(f.StreetProps, "SignalPost", Vector3.new(0.6, 9, 0.6), CFrame.new(px, 5.3, pz), C(240, 240, 240), M.Metal)
			Part(f.StreetProps, "CrossBuck", Vector3.new(4, 0.6, 0.2), CFrame.new(px, 9.2, pz) * CFrame.Angles(0, 0, math.rad(35)), C(255, 255, 255), M.SmoothPlastic, { collide = false })
			Part(f.StreetProps, "CrossBuck", Vector3.new(4, 0.6, 0.2), CFrame.new(px, 9.2, pz) * CFrame.Angles(0, 0, math.rad(-35)), C(255, 255, 255), M.SmoothPlastic, { collide = false })
			for k, dx in ipairs({ -0.7, 0.7 }) do
				local l = Part(f.StreetProps, "CrossingLight", Vector3.new(0.8, 0.8, 0.4), CFrame.new(px + dx, 7.4, pz - s * 0.4), C(90, 20, 20), M.SmoothPlastic, { collide = false })
				l:SetAttribute("RoadId", road.id)
				l:SetAttribute("Phase", k)
				CollectionService:AddTag(l, "CrossingLight")
			end
			local arm = Part(f.StreetProps, "CrossingArm", Vector3.new(12, 0.5, 0.4), CFrame.new(px - s * 6.5, 3.4, pz), C(255, 255, 255), M.SmoothPlastic, { collide = false })
			arm:SetAttribute("RoadId", road.id)
			arm:SetAttribute("Side", s)
			CollectionService:AddTag(arm, "CrossingArm")
		end
	end
end

-- Bridge district: deep water between the roads, three bridges; falling in = wrecked
buildRiver = function(ctx, riv, pal)
	local f = ctx.f
	local len = riv.z2 - riv.z1
	local zc = (riv.z1 + riv.z2) / 2
	Part(f.Ground, "RiverBed", Vector3.new(2 * PHW, 2, len), CFrame.new(0, -14, zc), C(60, 80, 90), M.Slate)
	Part(f.Ground, "RiverWater", Vector3.new(2 * PHW, 6, len), CFrame.new(0, -6.2, zc), C(50, 140, 200), M.Glass, { collide = false, t = 0.25 })
	local kill = Part(f.Ground, "RiverKill", Vector3.new(2 * PHW, 2, len - 2), CFrame.new(0, -7, zc), C(0, 0, 0), M.SmoothPlastic, { t = 1 })
	kill.CanCollide = false
	kill.CanTouch = true
	CollectionService:AddTag(kill, "KillZone")
	for _, s in ipairs({ -1, 1 }) do
		Part(f.Ground, "RiverBank", Vector3.new(2 * PHW, 9, 2), CFrame.new(0, -4.5, zc + s * (len / 2 + 1)), C(150, 140, 126), M.Concrete)
	end
	for _, b in ipairs(riv.bridges) do
		if b.lift and MapConfig.Bridge then
			buildDrawbridge(ctx, riv)
			continue
		end
		Part(f.Roads, "BridgeDeck", Vector3.new(b.w, 1, len + 6), CFrame.new(b.x, -0.1, zc), C(150, 104, 62), M.Wood)
		for _, s in ipairs({ -1, 1 }) do
			Part(f.Roads, "BridgeRail", Vector3.new(0.4, 0.4, len + 6), CFrame.new(b.x + s * (b.w / 2 - 0.2), 3.2, zc), C(240, 240, 240), M.Metal, { collide = false })
			for z = riv.z1 - 2, riv.z2 + 2, 8 do
				Part(f.Roads, "BridgePost", Vector3.new(0.4, 3, 0.4), CFrame.new(b.x + s * (b.w / 2 - 0.2), 1.9, z), C(240, 240, 240), M.Metal, { collide = false })
			end
			Part(f.Roads, "BridgePier", Vector3.new(b.w, 14, 2), CFrame.new(b.x, -7.6, zc + s * len / 4), C(130, 130, 136), M.Concrete)
		end
	end
	table.insert(ctx.foot, { x1 = -HW, x2 = HW, z1 = riv.z1 - 4, z2 = riv.z2 + 4 })
	ctx.riverPoints = {}
	for _, b in ipairs(riv.bridges) do
		if b.x ~= 0 then
			table.insert(ctx.riverPoints, Vector3.new(b.x, 0.4, zc))
		end
	end
end

-- Boss arena: open ground with cover; the truck is driven by BossService
buildArena = function(ctx, zid)
	local HW = PHW -- v31: the arenas keep their full width (BossService reads HalfX)
	local f = ctx.f
	local zone = MapConfig.Zones[zid]
	local pal = zone.palette
	local rng = ctx.rng
	local zc = (zone.zMin + zone.zMax) / 2
	local center = Part(f.StreetProps, "ArenaCenter", Vector3.new(4, 1, 4), CFrame.new(0, 0.5, zc), C(255, 255, 255), M.SmoothPlastic, { t = 1, collide = false })
	center:SetAttribute("ZoneId", zid)
	center:SetAttribute("Boss", zone.boss)
	center:SetAttribute("HalfX", HW - 8)
	center:SetAttribute("HalfZ", (zone.zMax - zone.zMin) / 2 - 8)
	CollectionService:AddTag(center, "Arena")
	-- dirt track ring + start/finish ramps for show
	Part(f.Ground, "ArenaDirt", Vector3.new(2 * HW - 20, 0.1, zone.zMax - zone.zMin - 20), CFrame.new(0, 0.05, zc), pal.ground:Lerp(C(90, 70, 50), 0.35), M.Ground, { collide = false, cast = false })
	-- show dressing from the Blender arena kit (blender/make_arena.py): bleachers + floodlights around the edge, a big
	-- screen at the far end, tyre walls, scrap piles, jump ramps, fire barrels and the boss skull at the entrance.
	-- Every model faces +X; placed first so the boss covers and loot points keep clear of them.
	local zMin, zMax = zone.zMin, zone.zMax
	local function face(x, z, tx, tz) -- yaw that turns a model's +X towards (tx, tz)
		return CFrame.new(x, 0, z) * CFrame.Angles(0, math.atan2(-(tz - z), tx - x), 0)
	end
	local function deco(name, cf, fw, fd)
		if Prefabs.FromTemplate(name, f.StreetProps, cf) then
			local p = cf.Position
			table.insert(ctx.foot, { x1 = p.X - fw, x2 = p.X + fw, z1 = p.Z - fd, z2 = p.Z + fd })
			return true
		end
	end
	if zid ~= "colosseum" then -- the colosseum has its own stone stands
		for z = zMin + 40, zMax - 40, 32 do
			for _, s in ipairs({ -1, 1 }) do
				deco("A_Bleachers", face(s * (HW - 10), z, 0, z), 6, 13)
			end
		end
	end
	for _, sx in ipairs({ -1, 1 }) do
		for _, zz in ipairs({ zMin + 14, zc, zMax - 14 }) do
			deco("A_FloodLight", face(sx * (HW - 3), zz, 0, zc), 3, 3)
		end
		for z = zMin + 30, zMax - 30, 16 do
			if math.abs(z - zc) > 12 then
				deco("A_TireWall", face(sx * (HW - 22), z, 0, z), 2, 7)
			end
		end
		deco("A_FireBarrel", CFrame.new(sx * (HW - 26), 0, zMin + 22), 2, 2)
		deco("A_FireBarrel", CFrame.new(sx * (HW - 26), 0, zMax - 22), 2, 2)
		deco("A_Ramp", face(sx * 70, zc + sx * 30, 0, zc + sx * 30), 8, 5)
		deco("A_CarPile", face(sx * 110, zc - sx * 40, 0, zc), 7, 7)
	end
	local screenModel = Prefabs.FromTemplate("A_Jumbotron", f.StreetProps, face(0, zMax - 12, 0, zc))
	if screenModel then
		table.insert(ctx.foot, { x1 = -12, x2 = 12, z1 = zMax - 18, z2 = zMax - 6 })
		for _, d in ipairs(screenModel:GetDescendants()) do
			if d:IsA("BasePart") and string.match(d.Name, "^Screen") then
				Label(d, Enum.NormalId.Right, zone.name .. "  BOSS", pal.accent, C(10, 10, 16))
			end
		end
	end
	for _, sx in ipairs({ -1, 1 }) do
		deco("A_Skull", face(sx * 38, zMin + 10, 0, zMin - 20), 5, 4)
	end

	local covers = 0
	local tries = 0
	while covers < 14 and tries < 200 do
		tries = tries + 1
		local x = rr(rng, -(HW - 30), HW - 30)
		local z = rr(rng, zone.zMin + 30, zone.zMax - 30)
		if math.abs(x) > 14 and not inFootprint(ctx.foot, x, z, 10) then
			covers = covers + 1
			local w, d, h
			if zone.style == "industrial" then
				w, d, h = 20, 8, 8.6
				Part(f.Buildings, "ScrapContainer", Vector3.new(w, h, d), CFrame.new(x, h / 2, z) * CFrame.Angles(0, rng() < 0.5 and 0 or math.pi / 2, 0), pick(rng, pal.buildings), M.Metal)
			elseif zone.style == "highway" then
				w, d, h = rr(rng, 12, 20), rr(rng, 10, 16), rr(rng, 8, 16)
				Part(f.Buildings, "CanyonRock", Vector3.new(w, h, d), CFrame.new(x, h / 2 - 1, z) * CFrame.Angles(0, rng() * math.pi, 0), pick(rng, pal.buildings), M.Rock)
			else
				w, d, h = 6, 6, 18
				Part(f.Buildings, "Column", Vector3.new(h, w, w), CFrame.new(x, h / 2, z) * UPRIGHT, C(236, 226, 204), M.Marble, { shape = CYL })
				Part(f.Buildings, "ColumnCap", Vector3.new(8, 1.2, 8), CFrame.new(x, h + 0.6, z), C(220, 206, 176), M.Marble)
			end
			table.insert(ctx.foot, { x1 = x - w / 2 - 2, x2 = x + w / 2 + 2, z1 = z - w / 2 - 2, z2 = z + w / 2 + 2 })
		end
	end
	if zid == "colosseum" then
		for _, s in ipairs({ -1, 1 }) do
			for k = 0, 5 do
				Part(f.Buildings, "Stand", Vector3.new(8, 4 + k * 4, zone.zMax - zone.zMin), CFrame.new(s * (HW - 6 - k * 8), 2 + k * 2, zc), C(214 - k * 6, 196 - k * 6, 160 - k * 6), M.Concrete)
			end
		end
	end
	-- (v32: the gate arch names the boss arena; the banner right behind it overlapped the arch from the approach)
	-- loot: many safe-ish points + a rich centre
	local counts = PartConfig.PointCounts[zid] or { safe = 16, risky = 8 }
	local idc = 0
	local placed = 0
	tries = 0
	while placed < counts.safe + counts.risky and tries < 800 do
		tries = tries + 1
		local x = rr(rng, -(HW - 20), HW - 20)
		local z = rr(rng, zone.zMin + 18, zone.zMax - 18)
		if not inFootprint(ctx.foot, x, z, 4) then
			placed = placed + 1
			idc = idc + 1
			local risk = placed <= counts.safe and "safe" or "risky"
			local p = Part(f.PartSpawnPoints, string.format("SP_%s_%s_%02d", zid, risk, idc), Vector3.new(2, 0.4, 2), CFrame.new(x, 0.2, z), C(255, 255, 255), M.SmoothPlastic, { t = 1, collide = false })
			p:SetAttribute("ZoneId", zid)
			p:SetAttribute("Risk", risk)
			table.insert(ctx.foot, { x1 = x - 6, x2 = x + 6, z1 = z - 6, z2 = z + 6 })
		end
	end
end

-- Docks extras (MapConfig.Docks; DocksService runs the gate, the prize and the ship):
--   vault: fenced yard by the checkpoint, timed gate on its west side (see-through bars, the prize visible behind
--          it), rear opening at the east end of its south fence onto the truck road (the long way round)
--   canal: west half only, railings on both quays with one gangway; the container ship berths across the gangway
local function buildDocksExtras(ctx, zone, pal)
	local f = ctx.f
	local D = MapConfig.Docks
	local v = D.vault
	local x1, x2 = v.x1, v.x2
	local z1, z2 = zone.zMax - v.zFromMax1, zone.zMax - v.zFromMax2
	local zm = (z1 + z2) / 2
	local FENCE, POST, H = C(150, 156, 164), C(60, 64, 72), 10
	local function fence(name, a, b, alongX, at)
		local len = b - a
		if len <= 0.5 then
			return
		end
		local mid = (a + b) / 2
		local cf = alongX and CFrame.new(mid, H / 2, at) or CFrame.new(at, H / 2, mid)
		local size = alongX and Vector3.new(len, H, 0.6) or Vector3.new(0.6, H, len)
		Part(f.StreetProps, name, size, cf, FENCE, M.DiamondPlate, { t = 0.35 })
		local capSize = alongX and Vector3.new(len, 0.5, 0.9) or Vector3.new(0.9, 0.5, len)
		Part(f.StreetProps, name .. "Cap", capSize, cf * CFrame.new(0, H / 2, 0), POST, M.Metal, { collide = false })
	end
	Part(f.Ground, "VaultFloor", Vector3.new(x2 - x1, 0.2, z2 - z1), CFrame.new((x1 + x2) / 2, 0.12, zm), C(96, 100, 108), M.Concrete, { collide = false, cast = false })
	fence("VaultFence", x1, x2, true, z2) -- north
	fence("VaultFence", z1, z2, false, x2) -- east
	fence("VaultFence", x1, x2 - v.rearW, true, z1) -- south, rear opening at its east end
	fence("VaultFence", z1, zm - v.gateW / 2, false, x1) -- west, around the gate
	fence("VaultFence", zm + v.gateW / 2, z2, false, x1)
	for _, gz in ipairs({ zm - v.gateW / 2 - 0.8, zm + v.gateW / 2 + 0.8 }) do
		Part(f.StreetProps, "VaultGatePost", Vector3.new(1.6, H + 4, 1.6), CFrame.new(x1, (H + 4) / 2, gz), POST, M.Metal)
	end
	-- the gate: one invisible blocker + see-through bars, moved as a model (DocksService lifts it to open)
	local gate = Instance.new("Model")
	gate.Name = "DocksGate"
	local block = Part(gate, "Blocker", Vector3.new(1, H, v.gateW), CFrame.new(x1, H / 2, zm), C(255, 255, 255), M.SmoothPlastic, { t = 1 })
	gate.PrimaryPart = block
	local look = Prefabs.FromTemplate("R_VaultGate", gate, CFrame.new(x1, 0, zm)) -- Blender bars (blender/make_rush.py)
	if look then
		for _, d in ipairs(look:GetDescendants()) do
			if d:IsA("BasePart") then
				d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
			end
		end
	else
		for k = 0, 7 do
			local bz = zm - v.gateW / 2 + (k + 0.5) * v.gateW / 8
			Part(gate, "GateBar", Vector3.new(0.4, H, 0.4), CFrame.new(x1, H / 2, bz), C(214, 52, 44), M.Metal, { collide = false })
		end
		for _, y in ipairs({ 1, H - 1 }) do
			Part(gate, "GateRail", Vector3.new(0.5, 0.8, v.gateW), CFrame.new(x1, y, zm), C(255, 200, 40), M.Metal, { collide = false })
		end
	end
	gate.Parent = f.StreetProps
	CollectionService:AddTag(gate, "DocksGate")
	local sign = Part(f.StreetProps, "VaultSign", Vector3.new(1.2, 3.4, v.gateW + 3), CFrame.new(x1, H + 5.6, zm), C(255, 200, 40), M.SmoothPlastic)
	sign:SetAttribute("Sign", "vault")
	SignText(sign, Enum.NormalId.Left, { "RARE PART", "TIMED GATE" }, C(28, 28, 32))
	SignText(sign, Enum.NormalId.Right, { "RARE PART", "TIMED GATE" }, C(28, 28, 32))
	CollectionService:AddTag(sign, "DocksGateSign")
	local rear = Part(f.StreetProps, "VaultRearSign", Vector3.new(v.rearW, 2.4, 0.6), CFrame.new(x2 - v.rearW / 2, H + 1.8, z1), C(60, 150, 220), M.SmoothPlastic)
	SignText(rear, Enum.NormalId.Front, { "BACK WAY IN" }, C(255, 255, 255))
	SignText(rear, Enum.NormalId.Back, { "BACK WAY IN" }, C(255, 255, 255))
	local spot = Part(f.StreetProps, "VaultPedestal", Vector3.new(5, 2, 5), CFrame.new((x1 + x2) / 2 + 4, 1, zm), C(40, 44, 52), M.Metal)
	CollectionService:AddTag(spot, "DocksPrizeSpot")
	table.insert(ctx.foot, { x1 = x1 - 4, x2 = x2 + 4, z1 = z1 - 4, z2 = z2 + 4 })

	-- canal + gangway + beacons; the ship sails along -X..xEnd at the canal's z
	local cn = D.canal
	local cz = zone.zMin + cn.zFromMin
	local xa, xb = -HW - 6, cn.xEnd
	Part(f.Ground, "ShipCanal", Vector3.new(xb - xa, 0.2, 2 * cn.halfW), CFrame.new((xa + xb) / 2, 0.14, cz), C(40, 110, 170), M.SmoothPlastic, { collide = false, cast = false })
	local ca, cb = cn.crossX - cn.crossW / 2, cn.crossX + cn.crossW / 2
	for _, s in ipairs({ -1, 1 }) do
		local qz = cz + s * (cn.halfW + 0.6)
		Part(f.StreetProps, "QuayEdge", Vector3.new(xb - xa, 0.5, 1.2), CFrame.new((xa + xb) / 2, 0.25, qz), C(200, 190, 60), M.Concrete, { collide = false, cast = false })
		for _, seg in ipairs({ { xa, ca }, { cb, xb } }) do
			Part(f.StreetProps, "QuayRail", Vector3.new(seg[2] - seg[1], 3.6, 0.5), CFrame.new((seg[1] + seg[2]) / 2, 1.8, qz), C(230, 230, 236), M.Metal, { t = 0.2 })
		end
		local beacon = Part(f.StreetProps, "ShipBeacon", Vector3.new(1.4, 1.4, 1.4), CFrame.new(cn.crossX + s * (cn.crossW / 2 + 1), 5.2, qz), C(90, 40, 30), M.SmoothPlastic)
		Part(f.StreetProps, "ShipBeaconPole", Vector3.new(0.5, 4.5, 0.5), CFrame.new(cn.crossX + s * (cn.crossW / 2 + 1), 2.25, qz), C(60, 64, 72), M.Metal)
		CollectionService:AddTag(beacon, "ShipBeacon")
	end
	Part(f.StreetProps, "QuayEnd", Vector3.new(1.2, 3.6, 2 * cn.halfW + 2.4), CFrame.new(xb + 0.6, 1.8, cz), C(150, 150, 156), M.Concrete)
	Part(f.Roads, "Gangway", Vector3.new(cn.crossW, 0.4, 2 * cn.halfW + 1.2), CFrame.new(cn.crossX, 0.3, cz), C(150, 104, 62), M.Wood)
	local lane = Part(f.StreetProps, "ShipLane", Vector3.new(2, 1, 2), CFrame.new(cn.crossX, 0.5, cz), C(255, 255, 255), M.SmoothPlastic, { t = 1, collide = false })
	lane:SetAttribute("OutX", xa - D.ship.len)
	lane:SetAttribute("BerthX", cn.crossX + 4)
	CollectionService:AddTag(lane, "ShipLane")
	local warnSign = Part(f.StreetProps, "ShipSign", Vector3.new(cn.crossW, 2.6, 0.5), CFrame.new(cn.crossX, 7.6, cz - cn.halfW - 0.6), C(255, 200, 40), M.SmoothPlastic)
	SignText(warnSign, Enum.NormalId.Front, { "SHIP CROSSING" }, C(28, 28, 32))
	SignText(warnSign, Enum.NormalId.Back, { "SHIP CROSSING" }, C(28, 28, 32))
	table.insert(ctx.foot, { x1 = xa, x2 = xb + 4, z1 = cz - cn.halfW - 4, z2 = cz + cn.halfW + 4 })
end

-- v31 Airport: the baggage tug lane across the apron (MapConfig.Tug): dashed yellow edges, chevrons along the centre
-- (tagged TugLamp, attribute S = path distance: the client lights them ahead of the tug), signals on both sidewalks at
-- each walking path (tagged TugSignal, attribute CrossX), and the tug + 4 trailer models (tagged TugUnit, attribute
-- Unit; the client drives them on TrafficMath.TugUnits and hides unused trailers). Nothing else is built on the lane.
local function tugModel(f, i)
	local TG = MapConfig.Tug
	local dim = (i == 0) and TG.tug or TG.trailer
	local m = Instance.new("Model")
	m.Name = (i == 0) and "BaggageTug" or ("BagTrailer" .. i)
	local base = Part(m, "Base", Vector3.new(dim.L, 0.4, dim.W), CFrame.new(0, 0.7, 0), C(40, 42, 48), M.Metal, { collide = false })
	base.PivotOffset = CFrame.new(0, -0.7, 0) -- the model pivot = ground centre, +X = forward
	m.PrimaryPart = base
	local tpl = Prefabs.FromTemplate((i == 0) and "R_BaggageTug" or "R_BagTrailer", m, CFrame.new(), { scale = 1 }) -- Blender (make_rush.py)
	if tpl then
		base.Transparency = 1
	else
		if i == 0 then
			Part(m, "TugBody", Vector3.new(dim.L, 2.2, dim.W), CFrame.new(0, 2, 0), C(255, 200, 40), M.SmoothPlastic, { collide = false })
			Part(m, "TugCab", Vector3.new(3, 2, dim.W - 0.6), CFrame.new(-1.2, 4.1, 0), C(60, 64, 72), M.Glass, { collide = false, t = 0.2 })
			Part(m, "TugBeacon", Vector3.new(0.8, 0.6, 0.8), CFrame.new(-1.2, 5.4, 0), C(255, 140, 30), M.Neon, { collide = false, light = true })
			Part(m, "TugStripe", Vector3.new(dim.L + 0.05, 0.4, dim.W + 0.05), CFrame.new(0, 1.4, 0), C(28, 28, 32), M.SmoothPlastic, { collide = false })
		else
			Part(m, "TrailerBed", Vector3.new(dim.L, 0.5, dim.W), CFrame.new(0, 1.5, 0), C(90, 96, 106), M.Metal, { collide = false })
			local col = ({ C(230, 70, 50), C(60, 120, 220), C(70, 170, 100), C(240, 180, 40) })[i]
			Part(m, "Bags", Vector3.new(dim.L - 1.2, 1.8, dim.W - 1), CFrame.new(0, 2.65, 0), col, M.Fabric, { collide = false })
			Part(m, "TrailerRail", Vector3.new(dim.L, 0.3, dim.W), CFrame.new(0, 3.7, 0), C(200, 202, 206), M.Metal, { collide = false })
			Part(m, "Hitch", Vector3.new(TG.hitch + 0.6, 0.3, 0.3), CFrame.new(dim.L / 2 + TG.hitch / 2, 1, 0), C(30, 30, 34), M.Metal, { collide = false })
		end
		for _, wx in ipairs({ -dim.L / 2 + 1.2, dim.L / 2 - 1.2 }) do
			for _, wz in ipairs({ -1, 1 }) do
				Part(m, "Wheel", Vector3.new(0.7, 1.4, 1.4), CFrame.new(wx, 0.7, wz * (dim.W / 2 - 0.2)) * CFrame.Angles(0, math.pi / 2, 0), C(24, 24, 26), M.SmoothPlastic,
					{ collide = false, shape = Enum.PartType.Cylinder })
			end
		end
	end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
		end
	end
	m:PivotTo(CFrame.new(TG.path[1].X, 0.05, TG.path[1].Y))
	m:SetAttribute("Unit", i)
	CollectionService:AddTag(m, "TugUnit")
	m.Parent = f.StreetProps
	return m
end

local function buildTugLane(ctx)
	local f = ctx.f
	local TG = MapConfig.Tug
	local half = TG.tug.W / 2 + 2.2 -- the painted lane covers the hit box, trailer corners in the corner cut included
	for gi, g in ipairs(TG.seg) do
		local yaw = math.atan2(-g.u.Y, g.u.X)
		local nrm = Vector2.new(-g.u.Y, g.u.X)
		-- dashed yellow edges, inside the walls only
		local k = 0
		while k < g.len do
			local mid = g.a + g.u * (k + 1.5)
			if math.abs(mid.X) < HW - 2 then
				for _, sd in ipairs({ -1, 1 }) do
					local p = mid + nrm * (sd * half)
					Part(f.Ground, "TugLaneDash", Vector3.new(3, 0.1, 0.45), CFrame.new(p.X, 0.16, p.Y) * CFrame.Angles(0, yaw, 0), YELLOW, M.SmoothPlastic, { collide = false, cast = false })
				end
			end
			k = k + 6
		end
		-- chevrons along the centre pointing the way it drives (the lamps)
		k = 6
		while k < g.len - 2 do
			local c = g.a + g.u * k
			if math.abs(c.X) < HW - 4 then
				for _, sd in ipairs({ -1, 1 }) do
					local cf = CFrame.new(c.X, 0.18, c.Y) * CFrame.Angles(0, yaw, 0) * CFrame.new(-0.8, 0, sd * 0.9) * CFrame.Angles(0, sd * math.rad(40), 0)
					local bar = Part(f.Ground, "TugLamp", Vector3.new(2.6, 0.12, 0.55), cf, C(255, 205, 40), M.SmoothPlastic, { collide = false, cast = false })
					bar:SetAttribute("S", g.s0 + k)
					CollectionService:AddTag(bar, "TugLamp")
				end
			end
			k = k + 10
		end
		if gi == 2 then
			table.insert(ctx.foot, { x1 = math.min(g.a.X, g.a.X + g.u.X * g.len) - half, x2 = math.max(g.a.X, g.a.X + g.u.X * g.len) + half, z1 = TG.zA - half - 1, z2 = TG.zB + half + 1 })
		end
	end
	table.insert(ctx.foot, { x1 = -HW, x2 = HW, z1 = TG.zA - half - 1, z2 = TG.zA + half + 1 })
	table.insert(ctx.foot, { x1 = -HW, x2 = HW, z1 = TG.zB - half - 1, z2 = TG.zB + half + 1 })
	-- signals on both sidewalks at each walking path (the safe places to watch from)
	for _, cx in ipairs(TG.signs) do
		local sx = cx + ((cx == 0) and 21 or 10) -- v32: off the crossing approach (zebra + 6), clear of the traffic light
		for _, e in ipairs({ { z = TG.b1 - 1.6, face = -1 }, { z = TG.b2 + 1.6, face = 1 } }) do
			Part(f.StreetProps, "TugSignalPole", Vector3.new(0.5, 8, 0.5), CFrame.new(sx, 0.8 + 4, e.z), C(52, 56, 64), M.Metal)
			local head = Part(f.StreetProps, "TugSignalHead", Vector3.new(3.4, 4.2, 0.8), CFrame.lookAt(Vector3.new(sx, 8.6, e.z), Vector3.new(sx, 8.6, e.z + e.face * 10)), C(24, 24, 28), M.Metal)
			head:SetAttribute("CrossX", cx)
			CollectionService:AddTag(head, "TugSignal")
		end
	end
	for i = 0, TG.trailers[2] do
		tugModel(f, i)
	end
end

-- v31 Storm: flood basins (MapConfig.Flood). A darker mud patch with a yellow / black border and FLOOD ZONE painted on
-- it, a water slab (tagged FloodWater; the client raises it on TrafficMath.FloodState) and beacons on posts round it
-- (tagged FloodBeacon; the client flashes the lamp and shows FLOOD IN n / FLOODED / DRAINING). Nothing else is built
-- on a basin; the water never collides (it only slows, client walk speed).
local function floodBeacon(f, pos)
	local m = Instance.new("Model")
	m.Name = "FloodBeacon"
	local tpl = Prefabs.FromTemplate("R_FloodBeacon", m, CFrame.new(pos)) -- Blender (make_rush.py)
	local lamp
	if tpl then
		lamp = tpl:FindFirstChild("Glow", true) -- the lamp mesh (its look name)
	end
	if not lamp then
		if tpl then
			tpl:Destroy()
		end
		Part(m, "BeaconPost", Vector3.new(0.5, 6, 0.5), CFrame.new(pos + Vector3.new(0, 3, 0)), C(52, 56, 64), M.Metal)
		for k = 0, 2 do
			Part(m, "BeaconBand", Vector3.new(0.6, 0.5, 0.6), CFrame.new(pos + Vector3.new(0, 1 + k * 0.6, 0)), C(255, 205, 40), M.SmoothPlastic, { collide = false })
		end
		-- depth marks: the water climbs past them
		lamp = Part(m, "Lamp", Vector3.new(1.3, 1.3, 1.3), CFrame.new(pos + Vector3.new(0, 6.6, 0)), C(120, 170, 255), M.SmoothPlastic, { collide = false })
	end
	lamp.Name = "BeaconLamp"
	m.PrimaryPart = lamp
	CollectionService:AddTag(m, "FloodBeacon")
	m.Parent = f.StreetProps
	return m
end

local function buildFloodBasins(ctx)
	local f = ctx.f
	local FL = MapConfig.Flood
	for i, b in ipairs(FL.basins) do
		local w, d = b.x2 - b.x1, b.z2 - b.z1
		local cx, cz = (b.x1 + b.x2) / 2, (b.z1 + b.z2) / 2
		Part(f.Ground, "FloodBasin", Vector3.new(w, 0.1, d), CFrame.new(cx, 0.14, cz), C(70, 66, 58), M.Mud, { collide = false, cast = false })
		-- border: yellow / black dashes round the edge (shape, not only colour)
		local n = 0
		local function dash(px, pz, alongX)
			n = n + 1
			Part(f.Ground, "FloodEdge", alongX and Vector3.new(2, 0.1, 0.6) or Vector3.new(0.6, 0.1, 2), CFrame.new(px, 0.2, pz), (n % 2 == 0) and C(255, 205, 40) or C(28, 28, 32), M.SmoothPlastic, { collide = false, cast = false })
		end
		for x = b.x1 + 1, b.x2 - 1, 2 do
			dash(x, b.z1, true)
			dash(x, b.z2, true)
		end
		for z = b.z1 + 1, b.z2 - 1, 2 do
			dash(b.x1, z, false)
			dash(b.x2, z, false)
		end
		local word = Part(f.Ground, "FloodWord", Vector3.new(math.min(w - 4, 24), 0.1, 5), CFrame.new(cx, 0.22, b.z1 + 4), C(70, 66, 58), M.SmoothPlastic, { collide = false, cast = false, t = 1 })
		SignText(word, Enum.NormalId.Top, { "FLOOD ZONE", "WATER SLOWS YOU" }, C(255, 205, 40))
		local water = Part(f.StreetProps, "FloodWater", Vector3.new(w, 1, d), CFrame.new(cx, -2, cz), C(70, 120, 190), M.Glass, { collide = false, cast = false, t = 0.35 })
		water:SetAttribute("Basin", i)
		CollectionService:AddTag(water, "FloodWater")
		-- v32: the edge-middle beacons stand off the walking path (a basin on the direct path keeps x 0 clear)
		local mx = (math.abs(cx) < MapConfig.Signs.pathHalf + 3) and (MapConfig.Signs.pathHalf + 3.6) or cx
		for _, p in ipairs({ { b.x1, b.z1 }, { b.x2, b.z1 }, { b.x1, b.z2 }, { b.x2, b.z2 }, { mx, b.z1 }, { mx, b.z2 } }) do
			local px = p[1]
			local near = MapConfig.Signs.zebraHalf + MapConfig.Signs.clear + 1
			local c = nearCrossing(px, near) -- and none on a side crossing's approach: along the edge, away from it
			if c then
				px = c + ((px >= c) and near or -near)
			end
			floodBeacon(f, Vector3.new(px, 0, p[2]))
		end
		table.insert(ctx.foot, { x1 = b.x1 - 2, x2 = b.x2 + 2, z1 = b.z1 - 2, z2 = b.z2 + 2 })
	end
end

-- v31 Rush: section 1 the DROP YARD (falling cars, MapConfig.FallingCars.rush), the half-way SAVE / RISK pad between
-- the pack road and the drift road (CheckpointService, attribute Mid), and the RISK PRIZE spots behind the drift road
-- (PartSpawn risk "prize", only for RISK takers)
local function buildRushExtras(ctx, zone)
	local f = ctx.f
	local fc = MapConfig.FallingCars.rush
	local z0 = zone.zMin
	local RED, DARKC = C(214, 52, 44), C(28, 28, 32)
	-- drop yard: red / white dashed border where the rings can land (radius included), words on the ground
	local ya, yb = z0 + fc.zFrom - fc.radius, z0 + fc.zTo + fc.radius
	local n = 0
	for x = -fc.half - fc.radius + 1, fc.half + fc.radius - 1, 4 do
		for _, z in ipairs({ ya, yb }) do
			n = n + 1
			Part(f.Ground, "DropYardEdge", Vector3.new(2, 0.1, 0.7), CFrame.new(x, 0.18, z), (n % 2 == 0) and RED or WHITE, M.SmoothPlastic, { collide = false, cast = false })
		end
	end
	for _, sx in ipairs({ -1, 1 }) do
		for z = ya + 1, yb - 1, 4 do
			n = n + 1
			Part(f.Ground, "DropYardEdge", Vector3.new(0.7, 0.1, 2), CFrame.new(sx * (fc.half + fc.radius), 0.18, z), (n % 2 == 0) and RED or WHITE, M.SmoothPlastic, { collide = false, cast = false })
		end
	end
	local word = Part(f.Ground, "DropYardWord", Vector3.new(30, 0.1, 4), CFrame.new(-40, 0.2, ya + 2.6), C(0, 0, 0), M.SmoothPlastic, { collide = false, cast = false, t = 1 })
	SignText(word, Enum.NormalId.Top, { "DROP YARD", "WATCH THE RED RINGS" }, RED)
	hazardBoard(ctx, MapConfig.HazardSignSpot(nil, 0, z0 + 10.5), "rush") -- v32: beside the path before the yard
	table.insert(ctx.foot, { x1 = -fc.half - fc.radius, x2 = fc.half + fc.radius, z1 = ya, z2 = yb })
	-- half-way checkpoint: between the two roads
	local rA, rB = MapConfig.Roads[zone.roads[1]], MapConfig.Roads[zone.roads[2]]
	local cz = ((rA.z + rA.width / 2) + (rB.z - rB.width / 2)) / 2
	local trig = Part(f.StreetProps, "CheckpointTrigger", Vector3.new(2 * HW - 12, 8, 3), CFrame.new(0, 4, cz), C(255, 255, 255), M.SmoothPlastic, { t = 1, collide = false })
	trig.CanTouch = true
	trig:SetAttribute("ZoneId", zone.id)
	trig:SetAttribute("Mid", true)
	CollectionService:AddTag(trig, "Checkpoint")
	for k = 0, 39 do
		local x = -HW + 6 + (k + 0.5) * (2 * HW - 12) / 40
		Part(f.StreetProps, "CheckpointStripe", Vector3.new((2 * HW - 12) / 40, 0.12, 2), CFrame.new(x, 0.3, cz), (k % 2 == 0) and RED or WHITE, M.SmoothPlastic, { collide = false, cast = false })
	end
	for _, sx in ipairs({ -1, 1 }) do
		Part(f.StreetProps, "CheckpointPost", Vector3.new(1.6, 15.6, 1.6), CFrame.new(sx * 17.7, 7.8, cz), C(40, 44, 52), M.Metal)
	end
	-- v32: two short lines that fit the board
	local cb = Part(f.StreetProps, "CheckpointSign", Vector3.new(34, 4, 1.2), CFrame.new(0, 13.6, cz), C(255, 120, 40), M.SmoothPlastic)
	cb:SetAttribute("Sign", "halfway")
	SignText(cb, Enum.NormalId.Front, MapConfig.Signs.text.halfway, DARKC)
	SignText(cb, Enum.NormalId.Back, MapConfig.Signs.text.halfway, DARKC)
	table.insert(ctx.foot, { x1 = -HW, x2 = HW, z1 = cz - 3, z2 = cz + 3 })
	-- RISK PRIZE spots behind the drift road, on plinths with a sign
	local pz = (rB.z + rB.width / 2 + MapConfig.SidewalkWidth + zone.zMax - 8) / 2
	for i, px in ipairs({ -50, 0, 50 }) do
		Part(f.StreetProps, "PrizePlinth", Vector3.new(6, 0.6, 6), CFrame.new(px, 0.3, pz), C(255, 120, 40), M.SmoothPlastic)
		local p = Part(f.PartSpawnPoints, string.format("SP_%s_prize_%02d", zone.id, i), Vector3.new(2, 0.4, 2), CFrame.new(px, 0.8, pz), C(255, 255, 255), M.SmoothPlastic, { t = 1, collide = false })
		p:SetAttribute("ZoneId", zone.id)
		p:SetAttribute("Risk", "prize")
		-- v32: a readable board (text >= 1.2 studs) behind the plinth, seen over the drift road's sign across the road
		local board = Part(f.StreetProps, "PrizeBoard", Vector3.new(8.6, 2.2, 0.3), CFrame.new(px, 8.6, pz + 3.4), C(255, 120, 40), M.SmoothPlastic, { collide = false })
		board:SetAttribute("Sign", "prize")
		Part(f.StreetProps, "PrizePost", Vector3.new(0.4, 7.5, 0.4), CFrame.new(px, 3.75, pz + 3.55), C(52, 56, 64), M.Metal)
		SignText(board, Enum.NormalId.Front, { "RISK PRIZE" }, DARKC)
		SignText(board, Enum.NormalId.Back, { "RISK PRIZE" }, DARKC)
		table.insert(ctx.foot, { x1 = px - 5, x2 = px + 5, z1 = pz - 5, z2 = pz + 5 })
	end
end

local function buildZone(ctx, zid)
	local f = ctx.f
	local zone = MapConfig.Zones[zid]
	local pal = zone.palette
	local gate = MapConfig.GateOfZone(zid)
	local zStart = gate and gate.z or MapConfig.EntryZ
	local zEnd = MapConfig.EndZ
	for _, g in ipairs(MapConfig.Gates) do
		if g.z > zStart then
			zEnd = g.z
			break
		end
	end
	local sty = zone.style
	local ground = (sty == "industrial" or sty == "neon" or zone.arena) and M.Concrete or M.Grass
	if zid == "desert" or zid == "canyon" or zid == "colosseum" then
		ground = M.Sand
	end
	local riv = MapConfig.River.zone == zid and MapConfig.River or nil
	local function groundSeg(a, b)
		if b - a > 0.5 then
			Part(f.Ground, "Ground_" .. zid, Vector3.new(2 * PHW, 2, b - a), CFrame.new(0, -1, (a + b) / 2), pal.ground, ground)
		end
	end
	if riv then
		groundSeg(zStart, riv.z1)
		groundSeg(riv.z2, zEnd)
	else
		groundSeg(zStart, zEnd)
	end

	if gate then
		buildGate(ctx, gate, zone)
	else
		buildEntryFence(ctx, zone)
	end
	-- checkpoint at the far end: SAVE & GO HOME or RISK IT (CheckpointService)
	do
		local cz = zone.zMax - 5
		local HW = zone.arena and PHW or HW -- v31: arenas keep the full width
		local trig = Part(f.StreetProps, "CheckpointTrigger", Vector3.new(2 * HW - 12, 8, 3), CFrame.new(0, 4, cz), C(255, 255, 255), M.SmoothPlastic, { t = 1, collide = false })
		trig.CanTouch = true
		trig:SetAttribute("ZoneId", zid)
		CollectionService:AddTag(trig, "Checkpoint")
		for k = 0, 39 do
			local x = -HW + 6 + (k + 0.5) * (2 * HW - 12) / 40
			Part(f.StreetProps, "CheckpointStripe", Vector3.new((2 * HW - 12) / 40, 0.12, 2), CFrame.new(x, 0.3, cz), (k % 2 == 0) and C(255, 200, 40) or C(28, 28, 32), M.SmoothPlastic, { collide = false, cast = false })
		end
		-- v32: no board over the pad any more (it stacked under the next gate's arch and a traffic light cut it): the
		-- gate arch 13 studs on (or the END sign) carries CHECKPOINT · SAVE OR RISK under the district name. Short
		-- yellow-capped posts mark the pad ends, off the path.
		for _, sx in ipairs({ -1, 1 }) do
			Part(f.StreetProps, "CheckpointPost", Vector3.new(1.6, 3.6, 1.6), CFrame.new(sx * 17.7, 1.8, cz), C(40, 44, 52), M.Metal)
			Part(f.StreetProps, "CheckpointPostCap", Vector3.new(1.9, 0.5, 1.9), CFrame.new(sx * 17.7, 3.85, cz), C(255, 200, 40), M.SmoothPlastic, { collide = false })
		end
	end

	if zone.arena then
		buildArena(ctx, zid)
		return
	end

	local roads = {}
	for _, rid in ipairs(zone.roads) do
		local r = MapConfig.Roads[rid]
		table.insert(roads, r)
		buildRoad(ctx, r, pal, zid)
	end
	if riv then
		buildRiver(ctx, riv, pal)
	end

	if zid == "docks" then
		buildDocksExtras(ctx, zone, pal)
	end
	if MapConfig.Gust and zid == MapConfig.Gust.zone then
		buildGustProps(ctx, zone)
	end
	if MapConfig.Tug and zid == MapConfig.Tug.zone then
		buildTugLane(ctx)
	end
	if MapConfig.Flood and zid == MapConfig.Flood.zone then
		buildFloodBasins(ctx)
	end
	if zid == "rush" and MapConfig.FallingCars.rush then
		buildRushExtras(ctx, zone)
	end
	local blocks = MapConfig.ZoneBlocks(zid)
	for _, blk in ipairs(blocks) do
		if not (riv and blk[1] < riv.z2 and blk[2] > riv.z1) then
			placeBlock(ctx, blk, pal, zid)
		end
	end

	if not gate then -- v32: a gated district's name is on its arch (the extra board was a redundant small sign)
		Prefabs.DistrictSign(f.StreetProps, Vector3.new(-45, 0, blocks[1][1] + 10), zone.name, pal.accent2 or pal.accent, 0)
	end
	if sty == "industrial" then
		Prefabs.Crane(f.Buildings, Vector3.new(-(PHW + 40), 0, (zone.zMin + zone.zMax) / 2 - 60), 0, pal.accent2)
		Prefabs.Crane(f.Buildings, Vector3.new(PHW + 40, 0, (zone.zMin + zone.zMax) / 2 + 60), math.pi, pal.accent)
	end
	genSpawnPoints(ctx, zid, blocks, roads)
end

function Build.Build(opts)
	opts = opts or {}
	local seed = opts.seed or MapConfig.Seed
	local sections = opts.sections or ALL_SECTIONS
	local root = getRoot()
	local started = os.clock()
	Prefabs.Count = 0
	Prefabs.TemplateUse = { placed = 0, missing = {} }
	local summary = {}
	for idx, section in ipairs(sections) do
		clearSection(root, section)
		local ctx = { f = newFolders(section), rng = TrafficMath.NewRng(seed + idx * 1009), foot = {} }
		local before = Prefabs.Count
		if section == "World" then
			buildWorld(ctx)
		elseif section == "Plaza" then
			buildPlaza(ctx)
		elseif ZONE_OF[section] then
			buildZone(ctx, ZONE_OF[section])
		else
			warn("[BuildCityMap] unknown section:", section)
		end
		for _, name in ipairs(TYPE_FOLDERS) do
			ctx.f[name].Parent = root[name]
		end
		summary[section] = Prefabs.Count - before
	end
	root:SetAttribute("MapVersion", MapConfig.Version)
	-- how many Blender templates were available: a map built while models were missing is rebuilt once they are there
	local props = game:GetService("ServerStorage"):FindFirstChild("BuilderAssets")
	props = props and props:FindFirstChild("Props")
	root:SetAttribute("Templates", props and #props:GetChildren() or 0)
	local missing = {}
	for n in pairs(Prefabs.TemplateUse.missing) do
		table.insert(missing, n)
	end
	print(string.format("[Models] %d Blender models placed on the map%s", Prefabs.TemplateUse.placed,
		#missing > 0 and (" - procedural fallback for: " .. table.concat(missing, ", ")) or ""))
	if not opts.quiet then
		local parts = {}
		for _, s in ipairs(sections) do
			table.insert(parts, s .. "=" .. tostring(summary[s]))
		end
		print(string.format("[BuildCityMap] done in %.2fs, seed=%d, parts: %s (total %d)", os.clock() - started, seed, table.concat(parts, ", "), Prefabs.Count))
	end
	return summary
end

return Build
