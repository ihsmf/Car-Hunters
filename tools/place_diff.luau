-- Compare two place files (e.g. the live place downloaded with `roblox_open_cloud.py download-place` vs our last
-- published build) and list what changed: scripts whose Source differs, instances added / removed (by full path),
-- and changed properties on a few common classes. Output: build/place_diff.txt
--   lune run tools/place_diff.luau build/v17_place.rbxl build/live_place.rbxl
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local aPath, bPath = process.args[1], process.args[2]
assert(aPath and bPath, "usage: place_diff.luau OLD.rbxl NEW.rbxl")

local SKIP = { CoreGui = true, CorePackages = true, RobloxPluginGuiService = true, PluginGuiService = true }

local function index(path)
	local game = roblox.deserializePlace(fs.readFile(path))
	local map, counts = {}, {}
	local function walk(inst, prefix)
		local seen = {}
		for _, c in inst:GetChildren() do
			local name = c.Name
			seen[name] = (seen[name] or 0) + 1
			local key = prefix .. "/" .. name .. (seen[name] > 1 and ("#" .. seen[name]) or "") .. " [" .. c.ClassName .. "]"
			map[key] = c
			walk(c, prefix .. "/" .. name .. (seen[name] > 1 and ("#" .. seen[name]) or ""))
		end
	end
	for _, svc in game:GetChildren() do
		if not SKIP[svc.ClassName] then
			map["/" .. svc.Name .. " [" .. svc.ClassName .. "]"] = svc
			walk(svc, "/" .. svc.Name)
		end
	end
	for k in map do
		local top = k:match("^(/[^/]+/[^/%[]+)") or k
		counts[top] = (counts[top] or 0) + 1
	end
	return map, counts
end

local PROPS = { "Position", "Size", "Color", "Material", "Transparency", "Anchored", "CanCollide", "Text", "Value", "Enabled",
	"MeshId", "TextureID", "Texture", "Image", "SoundId", "Volume" }

local function propsOf(inst)
	local out = {}
	for _, p in PROPS do
		local ok, v = pcall(function()
			return (inst :: any)[p]
		end)
		if ok and v ~= nil then
			out[p] = tostring(v)
		end
	end
	return out
end

local A, ca = index(aPath)
local B, cb = index(bPath)
local lines = {}
local function add(s)
	table.insert(lines, s)
end

local scripts, added, removed, changed = {}, {}, {}, {}
for k, b in B do
	local a = A[k]
	if not a then
		table.insert(added, k)
	elseif b:IsA("LuaSourceContainer") then
		local sa, sb = (a :: any).Source, (b :: any).Source
		if sa ~= sb then
			table.insert(scripts, string.format("%s  (%d -> %d chars)", k, #sa, #sb))
		end
	else
		local pa, pb = propsOf(a), propsOf(b)
		for p, v in pb do
			if pa[p] ~= v then
				table.insert(changed, string.format("%s .%s: %s -> %s", k, p, tostring(pa[p]), v))
			end
		end
	end
end
for k in A do
	if not B[k] then
		table.insert(removed, k)
	end
end
table.sort(scripts)
table.sort(added)
table.sort(removed)
table.sort(changed)

-- collapse added/removed under their highest added/removed ancestor
local function collapse(list, other)
	local out = {}
	local set = {}
	for _, k in list do
		set[k:gsub(" %[[^%]]+%]$", "")] = true
	end
	for _, k in list do
		local path = k:gsub(" %[[^%]]+%]$", "")
		local parent = path:match("^(.*)/[^/]+$")
		local covered = false
		while parent and parent ~= "" do
			if set[parent] then
				covered = true
				break
			end
			parent = parent:match("^(.*)/[^/]+$")
		end
		if not covered then
			table.insert(out, k)
		end
	end
	return out
end

add(string.format("OLD %s\nNEW %s\n", aPath, bPath))
add(string.format("== scripts with different Source: %d", #scripts))
for _, s in scripts do
	add("  " .. s)
end
local ad, rm = collapse(added), collapse(removed)
add(string.format("\n== added (top-level of each added subtree): %d (%d instances total)", #ad, #added))
for _, s in ad do
	add("  + " .. s)
end
add(string.format("\n== removed (top-level of each removed subtree): %d (%d instances total)", #rm, #removed))
for _, s in rm do
	add("  - " .. s)
end
add(string.format("\n== changed properties: %d", #changed))
for i, s in changed do
	if i > 400 then
		add("  ... " .. (#changed - 400) .. " more")
		break
	end
	add("  ~ " .. s)
end
add("\n== instance counts per top folder (old -> new, only differences)")
local keys = {}
for k in ca do
	keys[k] = true
end
for k in cb do
	keys[k] = true
end
local sorted = {}
for k in keys do
	table.insert(sorted, k)
end
table.sort(sorted)
for _, k in sorted do
	if (ca[k] or 0) ~= (cb[k] or 0) then
		add(string.format("  %s: %d -> %d", k, ca[k] or 0, cb[k] or 0))
	end
end
fs.writeFile("build/place_diff.txt", table.concat(lines, "\n"))
print(string.format("scripts %d, added %d (%d roots), removed %d (%d roots), changed props %d -> build/place_diff.txt", #scripts,
	#added, #ad, #removed, #rm, #changed))
