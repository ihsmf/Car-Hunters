-- Headlight audit for the car reveal (UI.ShowReveal): which lamps does each car light?
--   lune run tools/headlight_audit.luau [CarHunters.rbxl] [--dump <dir>] [--only id1,id2] [--verbose]
-- Installs every car exactly like tools/model_audit.luau (the real CarStoreTool.InstallMissingEmbedded against the
-- embedded assets), places it in VehicleFactory's Root frame (nose on +X), then runs RevealFx.FindHeadlights from
-- src/ (so edits to RevealFx.lua / HeadlightData.lua need no rebuild) and prints per car:
--   source per side = data (HeadlightData) / finder (score) / mirror / bar / guess
-- --dump writes <dir>/<id>.json (body box, lamps, every visible part with its car-local CFrame, size, mesh and
-- texture ids) for tools/headlight_views.py, which renders front views to read the real lamp positions.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local placePath = "CarHunters.rbxl"
local dumpDir, only, verbose
do
	local i = 1
	while i <= #process.args do
		local a = process.args[i]
		if a == "--dump" then
			dumpDir = process.args[i + 1]
			i += 1
		elseif a == "--verbose" then
			verbose = true
		elseif a == "--only" then
			only = {}
			for id in string.gmatch(process.args[i + 1], "[^,]+") do
				only[id] = true
			end
			i += 1
		else
			placePath = a
		end
		i += 1
	end
end
local CF, V3 = roblox.CFrame, roblox.Vector3

---------------------------------------------------------------- the bits of the engine lune does not have
local function parts(m)
	local t = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(t, d)
		end
	end
	return t
end
local function bbox(m)
	local mn, mx = V3.new(math.huge, math.huge, math.huge), V3.new(-math.huge, -math.huge, -math.huge)
	for _, p in parts(m) do
		local cf, h = p.CFrame, p.Size / 2
		local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
		local e = V3.new(
			math.abs(r.X) * h.X + math.abs(u.X) * h.Y + math.abs(l.X) * h.Z,
			math.abs(r.Y) * h.X + math.abs(u.Y) * h.Y + math.abs(l.Y) * h.Z,
			math.abs(r.Z) * h.X + math.abs(u.Z) * h.Y + math.abs(l.Z) * h.Z
		)
		mn = V3.new(math.min(mn.X, cf.Position.X - e.X), math.min(mn.Y, cf.Position.Y - e.Y), math.min(mn.Z, cf.Position.Z - e.Z))
		mx = V3.new(math.max(mx.X, cf.Position.X + e.X), math.max(mx.Y, cf.Position.Y + e.Y), math.max(mx.Z, cf.Position.Z + e.Z))
	end
	if mn.X == math.huge then
		return CF.new(), V3.new()
	end
	return CF.new((mn + mx) / 2), mx - mn
end
-- lune cannot assign nil to a Ref property: CarStoreTool's "car.PrimaryPart = nil" is rewritten to __clearPrimary(car)
local noPrimary = setmetatable({}, { __mode = "k" })
local function getPivot(m)
	if m:IsA("BasePart") then
		return m.CFrame
	end
	local pp = not noPrimary[m] and m:IsA("Model") and m.PrimaryPart
	if pp then
		return pp.CFrame
	end
	local okp, wp = pcall(function()
		return m.WorldPivot
	end)
	if okp and wp then
		return wp
	end
	return (bbox(m))
end
for _, cls in { "Model", "Folder", "WorldModel" } do
	pcall(roblox.implementMethod, cls, "GetBoundingBox", function(self)
		return bbox(self)
	end)
	pcall(roblox.implementMethod, cls, "GetPivot", getPivot)
	pcall(roblox.implementMethod, cls, "PivotTo", function(self, cf)
		local delta = cf * getPivot(self):Inverse()
		for _, p in parts(self) do
			p.CFrame = delta * p.CFrame
		end
		pcall(function()
			self.WorldPivot = cf
		end)
	end)
	pcall(roblox.implementMethod, cls, "GetScale", function()
		return 1
	end)
	pcall(roblox.implementMethod, cls, "ScaleTo", function() end)
end
roblox.implementMethod("Instance", "WaitForChild", function(self, n)
	return self:FindFirstChild(n)
end)

---------------------------------------------------------------- load the place and run CarStoreTool from its own sources
local game = roblox.deserializePlace(fs.readFile(placePath))
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local emb = SS:FindFirstChild("Embedded")
emb = emb and emb:FindFirstChild("Assets")
if not emb then
	print("[audit] FAIL: no ServerStorage.Embedded.Assets in " .. placePath)
	process.exit(1)
end
local gameProxy = setmetatable({
	GetService = function(_, n)
		return game:GetService(n)
	end,
	GetObjects = function()
		error("offline")
	end,
}, {
	__index = function(_, k)
		return game[k]
	end,
})
local cache = {}
local function req(m)
	if cache[m] ~= nil then
		return cache[m]
	end
	local env = setmetatable({ script = m, require = req, game = gameProxy, workspace = game:GetService("Workspace") }, { __index = _G })
	for _, k in { "Color3", "Vector3", "Vector2", "CFrame", "UDim2", "UDim", "Enum", "Instance", "ColorSequence", "ColorSequenceKeypoint", "NumberSequence", "NumberSequenceKeypoint", "NumberRange", "Rect", "BrickColor", "TweenInfo", "PhysicalProperties", "Ray", "Font", "Region3", "Faces", "Axes", "Random" } do
		env[k] = roblox[k]
	end
	env.warn = function(...)
		print("  warn:", ...)
	end
	env.print = function() end -- CarStoreTool's own progress lines
	env.task = { wait = function() end, spawn = function(f, ...)
		f(...)
	end, delay = function() end, defer = function(f, ...)
		f(...)
	end }
	env.typeof = function(v)
		return typeof(v)
	end
	env.__clearPrimary = function(model)
		noPrimary[model] = true
	end
	-- BasePart.Position has no stored value in lune: read it from the CFrame (only reads occur in these modules)
	env.__pos = function(x)
		if typeof(x) == "Instance" then
			return x.CFrame.Position
		end
		return x.Position
	end
	local src = string.gsub(m.Source, "([%w_]+)%.PrimaryPart = nil", "__clearPrimary(%1)")
	-- (reads only: "x.Position = ..." assignments are left alone)
	src = string.gsub(src, "([%w_]+)%.Position(%s*)(=?)(=?)", function(a, sp, e1, e2)
		if e1 == "=" and e2 ~= "=" then
			return nil
		end
		return "__pos(" .. a .. ")" .. sp .. e1 .. e2
	end)
	local fn = luau.load(src, { debugName = m.Name, environment = env })
	local res = fn()
	cache[m] = res
	return res
end
local CarConfig = req(RS.Shared.CarConfig)
local Tool = req(SS.Tools.CarStoreTool)

-- models that came with the place (Blender / hand-made) are kept as the server would keep them
local installedBefore = {}
local cm = RS:FindFirstChild("CarModels")
for _, m in (cm and cm:GetChildren() or {}) do
	installedBefore[m.Name] = true
end
local ok, err = pcall(Tool.InstallMissingEmbedded)
if not ok then
	print("[audit] FAIL: InstallMissingEmbedded errored: " .. tostring(err))
	process.exit(1)
end
cm = RS:FindFirstChild("CarModels")

---------------------------------------------------------------- RevealFx + HeadlightData from src/
local SRC = "src"
local function module(parent, name, path)
	local old = parent:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local m = roblox.Instance.new("ModuleScript")
	m.Name = name
	m.Source = fs.readFile(path)
	m.Parent = parent
	return m
end
module(RS.Shared, "HeadlightData", SRC .. "/ReplicatedStorage/Shared/HeadlightData.lua")
local clientFolder = roblox.Instance.new("Folder")
clientFolder.Name = "Client"
local RevealFx = req(module(clientFolder, "RevealFx", SRC .. "/StarterPlayer/StarterPlayerScripts/Client/RevealFx.lua"))
local HeadlightData = req(RS.Shared.HeadlightData)

-- VehicleFactory.prepareTemplate's Root frame: bottom centre of the bounding box, yawed so the nose is local +X
local function rootFrame(m)
	local bb, size = bbox(m)
	local alongZ = size.Z > size.X
	local yaw = (alongZ and math.pi / 2 or 0) + math.rad(tonumber(m:GetAttribute("Yaw")) or 0)
	return CF.new(bb.Position.X, bb.Position.Y - size.Y / 2, bb.Position.Z) * CF.Angles(0, yaw, 0)
end

---------------------------------------------------------------- json dump
local serde = require("@lune/serde")
local function v3(v)
	return { v.X, v.Y, v.Z }
end
local function cfArr(c)
	return { c:GetComponents() }
end
local function str(inst, prop)
	local okp, v = pcall(function()
		return inst[prop]
	end)
	if not okp or v == nil then
		return ""
	end
	v = tostring(v)
	if v == "Content(None)" then
		return ""
	end
	return (string.gsub(v, "^Content%((.*)%)$", "%1"))
end
local function dump(def, m, pivot, found)
	local inv = pivot:Inverse()
	local partsOut = {}
	local lampPart = {}
	for i, lamp in found.lamps do
		for _, p in lamp.parts do
			lampPart[p] = i
		end
	end
	for _, p in parts(m) do
		if p.Transparency < 0.98 and p.Name ~= "Root" then
			local e = {
				name = p.Name, class = p.ClassName, cf = cfArr(inv * p.CFrame), size = v3(p.Size),
				color = { p.Color.R, p.Color.G, p.Color.B }, material = tostring(p.Material):gsub("Enum.Material.", ""), transparency = p.Transparency,
				lamp = lampPart[p], nameScore = RevealFx.NameScore(p.Name),
			}
			if p:IsA("MeshPart") then
				e.mesh = str(p, "MeshContent")
				if e.mesh == "" then
					e.mesh = str(p, "MeshId")
				end
				e.texture = str(p, "TextureContent")
				if e.texture == "" then
					e.texture = str(p, "TextureID")
				end
				local okI, init = pcall(function()
					return p.InitialSize
				end)
				if okI and init then
					e.initialSize = v3(init)
				end
			end
			if p.ClassName == "Part" or p.ClassName == "Seat" or p.ClassName == "VehicleSeat" then
				e.shape = tostring(p.Shape):gsub("Enum.PartType.", "")
			end
			local sm = p:FindFirstChildWhichIsA("SpecialMesh")
			if sm then
				e.special = { type = tostring(sm.MeshType):gsub("Enum.MeshType.", ""), mesh = str(sm, "MeshId"), texture = str(sm, "TextureId"),
					scale = v3(sm.Scale), offset = v3(sm.Offset) }
			end
			local sa = p:FindFirstChildWhichIsA("SurfaceAppearance")
			if sa then
				e.texture = e.texture ~= "" and e.texture or str(sa, "ColorMap")
			end
			table.insert(partsOut, e)
		end
	end
	local lamps = {}
	for i, l in found.lamps do
		lamps[i] = { focus = v3(l.focus), source = l.source, score = l.score }
	end
	return serde.encode("json", {
		id = def.id, name = def.name, rarity = def.rarity, frontSign = found.frontSign, center = v3(found.center), size = v3(found.size),
		lamps = lamps, parts = partsOut, asset = m:GetAttribute("StoreAssetId"),
	})
end

---------------------------------------------------------------- audit
local count = { data = 0, finder = 0, mirror = 0, bar = 0, guess = 0 }
local cars = Tool.AllCars()
local weak = {}
for _, def in cars do
	if not only or only[def.id] then
		local m = cm and cm:FindFirstChild(def.id)
		if not (m and m:FindFirstChildWhichIsA("BasePart", true)) then
			print(string.format("[headlights] %-22s %-9s NO MODEL (procedural car: guess)", def.id, def.rarity))
			count.guess += 1
		else
			local pivot = rootFrame(m)
			local okF, found = pcall(RevealFx.FindHeadlights, m, pivot, def.id)
			if not okF then
				print(string.format("[headlights] %-22s ERROR %s", def.id, tostring(found)))
				count.guess += 1
			else
				local function side(l)
					if l.source == "finder" then
						return string.format("finder(%.1f, %d parts)", l.score, #l.parts)
					end
					return l.source
				end
				local a, b = found.lamps[1], found.lamps[2]
				-- one line per car: the worse of the two sides decides the bucket
				local rank = { data = 1, finder = 2, bar = 3, mirror = 4, guess = 5 }
				local worst = rank[a.source] >= rank[b.source] and a.source or b.source
				count[worst] += 1
				local low = (a.source == "finder" and a.score < 5) or (b.source == "finder" and b.score < 5)
				if worst == "guess" or worst == "mirror" or worst == "bar" or low then
					table.insert(weak, def.id)
				end
				local fr = RevealFx.ToFraction(a.focus, found.center, found.size, found.frontSign)
				local fl = RevealFx.ToFraction(b.focus, found.center, found.size, found.frontSign)
				print(string.format("[headlights] %-22s %-9s front %s  R %-22s L %-22s  R=(%.2f,%.2f,%.2f) L=(%.2f,%.2f,%.2f)%s", def.id, def.rarity,
					found.frontSign > 0 and "+X" or "-X", side(a), side(b), fr.X, fr.Y, fr.Z, fl.X, fl.Y, fl.Z, low and "  LOW" or ""))
				if verbose then
					for i, l in found.lamps do
						for _, p in l.parts do
							print(string.format("      lamp%d %s [%s %s t%.2f]", i, p:GetFullName(), tostring(p.Material), tostring(p.Color), p.Transparency))
						end
					end
					for _, p in found.common do
						print(string.format("      bar   %s [%s %s t%.2f] %s", p:GetFullName(), tostring(p.Material), tostring(p.Color), p.Transparency, tostring(p.Size)))
					end
				end
				if dumpDir then
					fs.writeFile(dumpDir .. "/" .. def.id .. ".json", dump(def, m, pivot, found))
				end
			end
		end
	end
end
local n = 0
for _ in HeadlightData do
	n += 1
end
print(string.format("[headlights] %d cars: data %d, finder %d, bar %d, mirror %d, guess %d  (HeadlightData entries: %d)", #cars, count.data,
	count.finder, count.bar, count.mirror, count.guess, n))
print("[headlights] weak (guess / mirror / bar / finder score < 5): " .. table.concat(weak, " "))
