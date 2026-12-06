-- Offline front / back audit of the store cars in the BUILT place (v29):
--   lune run tools/orient_audit.luau [CarHunters.rbxl] [--json build/orient/cars.json] [--all] [--src src]
-- Runs the real ServerStorage.Tools.CarStoreTool.InstallMissingEmbedded (same harness as tools/model_audit.luau), then
-- for every installed store car re-reads the RAW embedded asset (lamp parts and lights still there) and prints the
-- front / back vote of CarStoreTool.FrontEvidence / FrontScore:
--   id, asset, seat?, FrontSource + Yaw the installer chose, the raw vote along the seat / long side, the vote along
--   the nose the game shows (FrontScore attribute), the cues, and a verdict.
-- Exit 1 when a car's nose has a STRONG contradiction (vote <= -CarStoreTool.StrongVote against the installed front).
-- --json: dumps every doubtful car (seatless, |vote| < strong, or contradicted; --all: every car) in the game frame
-- (+X = nose, Y up, as VehicleFactory.prepareTemplate builds it) for tools/orient_view.py.
-- --src: load CarStoreTool / CarConfig sources from this folder instead of the place (iterate without a rebuild).
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local placePath, jsonPath, all, srcDir = nil, nil, false, nil
do
	local i = 1
	while i <= #process.args do
		local a = process.args[i]
		if a == "--json" then
			jsonPath = process.args[i + 1]
			i += 1
		elseif a == "--src" then
			srcDir = process.args[i + 1]
			i += 1
		elseif a == "--all" then
			all = true
		else
			placePath = a
		end
		i += 1
	end
end
placePath = placePath or "CarHunters.rbxl"
local CF, V3 = roblox.CFrame, roblox.Vector3

---------------------------------------------------------------- the bits of the engine lune does not have (as model_audit)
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
	print("[orient] FAIL: no ServerStorage.Embedded.Assets in " .. placePath)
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
local override = {}
if srcDir then
	override[SS.Tools.CarStoreTool] = srcDir .. "/ServerStorage/Tools/CarStoreTool.lua"
	override[RS.Shared.CarConfig] = srcDir .. "/ReplicatedStorage/Shared/CarConfig.lua"
end
local cache = {}
local function req(m)
	if cache[m] ~= nil then
		return cache[m]
	end
	local env = setmetatable({ script = m, require = req, game = gameProxy, workspace = game:GetService("Workspace") }, { __index = _G })
	for _, k in { "Color3", "Vector3", "Vector2", "CFrame", "UDim2", "UDim", "Enum", "Instance", "ColorSequence", "ColorSequenceKeypoint", "NumberSequence", "NumberSequenceKeypoint", "NumberRange", "Rect", "BrickColor", "TweenInfo", "PhysicalProperties", "Ray", "Font", "Region3", "Faces", "Axes", "Random" } do
		env[k] = roblox[k]
	end
	env.warn = function() end -- model_audit reports install warnings
	env.print = function() end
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
	env.__pos = function(x)
		if typeof(x) == "Instance" then
			return x.CFrame.Position
		end
		return x.Position
	end
	local source = override[m] and fs.readFile(override[m]) or m.Source
	local src = string.gsub(source, "([%w_]+)%.PrimaryPart = nil", "__clearPrimary(%1)")
	src = string.gsub(src, "([%w_]+)%.Position", "__pos(%1)")
	local fn = luau.load(src, { debugName = m.Name, environment = env })
	local res = fn()
	cache[m] = res
	return res
end
req(RS.Shared.CarConfig)
local Tool = req(SS.Tools.CarStoreTool)
if not Tool.FrontEvidence then
	print("[orient] FAIL: CarStoreTool has no FrontEvidence / FrontScore (old place build?)")
	process.exit(1)
end

local installedBefore = {}
local cm = RS:FindFirstChild("CarModels")
for _, m in (cm and cm:GetChildren() or {}) do
	installedBefore[m.Name] = true
end
local ok, err = pcall(Tool.InstallMissingEmbedded)
if not ok then
	print("[orient] FAIL: InstallMissingEmbedded errored: " .. tostring(err))
	process.exit(1)
end

---------------------------------------------------------------- game frame dump (VehicleFactory.prepareTemplate, unscaled)
local function gameFrame(m)
	local bb, size = bbox(m)
	local alongZ = size.Z > size.X
	local yaw = (alongZ and math.pi / 2 or 0) + math.rad(tonumber(m:GetAttribute("Yaw")) or 0)
	local root = CF.new(bb.Position.X, bb.Position.Y - size.Y / 2, bb.Position.Z) * CF.Angles(0, yaw, 0)
	local out = {}
	local function v(x)
		return { x.X, x.Y, x.Z }
	end
	local function assetNum(s)
		s = tostring(s or "")
		return tonumber(string.match(s, "rbxassetid://(%d+)") or string.match(s, "[?&]id=(%d+)") or "")
	end
	for _, p in parts(m) do
		if p.Transparency < 0.99 then
			local rel = root:Inverse() * p.CFrame
			local c = p.Color
			-- the mesh, so tools/orient_view.py can draw the real shape: MeshPart (fit to Size) or a FileMesh
			local mesh, fit, scale, offset = nil, false, nil, nil
			if p:IsA("MeshPart") then
				for _, prop in { "MeshContent", "MeshId" } do
					local okp, val = pcall(function()
						return p[prop]
					end)
					if okp and not mesh then
						mesh = assetNum(val)
					end
				end
				fit = true
			else
				local sm = p:FindFirstChildWhichIsA("SpecialMesh")
				if sm and sm.MeshType.Name == "FileMesh" then
					mesh, scale, offset = assetNum(sm.MeshId), v(sm.Scale), v(sm.Offset)
				end
			end
			table.insert(out, {
				mesh = mesh,
				fit = fit,
				ms = scale,
				mo = offset,
				n = p.Name,
				c = { c.R, c.G, c.B },
				t = p.Transparency,
				m = p.Material.Name,
				p = v(rel.Position),
				x = v(rel.RightVector),
				y = v(rel.UpVector),
				z = v(-rel.LookVector),
				s = v(p.Size),
			})
		end
	end
	return out
end

---------------------------------------------------------------- the vote per car
local strong = Tool.StrongVote
local cars = Tool.AllCars()
cm = RS:FindFirstChild("CarModels")
local bad, doubtful, dump = 0, {}, {}
for _, def in cars do
	local m = cm and cm:FindFirstChild(def.id)
	local asset = m and tonumber(m:GetAttribute("StoreAssetId"))
	if not m or installedBefore[def.id] or not asset then
		print(string.format("[orient] skip %-22s (%s)", def.id, m and "place model" or "not installed"))
		continue
	end
	-- the raw asset, picked like Install does (top model with the seat + sibling wheels)
	local objs = {}
	for _, c in (Tool.Embedded(asset) or {}):GetChildren() do
		table.insert(objs, c:Clone())
	end
	local car, seat, holder = Tool.PickCar(objs)
	if holder ~= car then
		for _, o in holder:GetChildren() do
			if o ~= car and (o.Name == "Wheels" or string.find(string.lower(o.Name), "wheel", 1, true)) then
				o.Parent = car
			end
		end
	end
	local axis = Tool.FrontAxis(car, seat)
	local raw = Tool.FrontScore(Tool.FrontEvidence(car), axis)
	local nose = tonumber(m:GetAttribute("FrontScore")) or 0
	local src = m:GetAttribute("FrontSource") or "?"
	local yaw = m:GetAttribute("Yaw") or 0
	local verdict
	if nose <= -strong then
		verdict = "CONTRADICTION"
		bad += 1
	elseif nose < 0 then
		verdict = "doubt (weakly reversed)"
	elseif nose == 0 then
		verdict = "doubt (no signal)"
	elseif nose < strong then
		verdict = "ok (weak)"
	else
		verdict = "ok"
	end
	local isDoubt = not seat or math.abs(nose) < strong or nose <= -strong
	if isDoubt then
		table.insert(doubtful, def.id)
	end
	if jsonPath and (all or isDoubt) then
		dump[def.id] = {
			asset = asset,
			seat = seat ~= nil,
			source = src,
			yaw = yaw,
			score = nose,
			cues = m:GetAttribute("FrontCues") or "",
			parts = gameFrame(m),
		}
	end
	print(string.format("[orient] %-4s %-22s asset %-16s %-7s front=%-7s yaw=%-3d raw %+5.1f nose %+5.1f  %-24s %s",
		nose <= -strong and "FAIL" or "", def.id, tostring(asset), seat and "seat" or "no-seat", src, yaw, raw, nose, verdict,
		m:GetAttribute("FrontCues") or ""))
	holder:Destroy()
end
if jsonPath then
	fs.writeFile(jsonPath, serde.encode("json", dump))
end
print(string.format("[orient] doubtful (check build/orient/<id>.png): %s", table.concat(doubtful, ", ")))
print(string.format("[orient] %d store cars, %d doubtful, %d strong contradictions", #cars, #doubtful, bad))
process.exit(bad == 0 and 0 or 1)
