local ContentProvider = game:GetService("ContentProvider")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Manifest = require(Shared:WaitForChild("StartupManifest"))
local Icons = require(Shared:WaitForChild("Icons"))
local IconIds = require(Shared:WaitForChild("IconIds"))
local Loading = require(ReplicatedFirst:WaitForChild("LoadingScreen"))
local CarPreload = require(script.Parent:WaitForChild("CarPreload"))
local Perf = require(script.Parent:WaitForChild("Perf"))

local JoinPreload = {}
local BATCH = 32
local SERVER_TIMEOUT = 60
local ASSET_BUDGET = { mobile = 0.8, computer = 1.6 }
local REQUEST_TIMEOUT = 22

local function modelsPresent(expected, folder)
	for name, count in pairs(expected) do
		local model = folder and folder:FindFirstChild(name)
		if not model or #model:GetDescendants() < count then
			return false
		end
	end
	return true
end

local function rootsIfReady(expected, map)
	if not map then return end
	for name, count in pairs(expected.map) do
		local folder = map:FindFirstChild(name)
		if not folder or Manifest.MapCount(folder) < count then
			return
		end
	end
	local cars = ReplicatedStorage:FindFirstChild("CarModels")
	local parts = ReplicatedStorage:FindFirstChild("PartModels")
	if modelsPresent(expected.cars, cars) and modelsPresent(expected.parts, parts) then
		local roots = { map }
		if cars then table.insert(roots, cars) end
		if parts then table.insert(roots, parts) end
		return roots
	end
end

local PROPERTIES = {
	MeshPart = { "MeshId", "TextureID" },
	SpecialMesh = { "MeshId", "TextureId" },
	SurfaceAppearance = { "ColorMap", "NormalMap", "RoughnessMap", "MetalnessMap" },
	MaterialVariant = { "ColorMap", "NormalMap", "RoughnessMap", "MetalnessMap" },
	Decal = { "Texture" },
	Texture = { "Texture" },
	ParticleEmitter = { "Texture" },
	Trail = { "Texture" },
	Beam = { "Texture" },
	ImageLabel = { "Image" },
	ImageButton = { "Image" },
	Sound = { "SoundId" },
	Animation = { "AnimationId" },
	Sky = { "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp", "SunTextureId", "MoonTextureId" },
}

local function assetKey(id)
	local number = id:match("^rbxassetid://(%d+)$") or id:match("^https?://[%w.]+/asset/%?id=(%d+)$")
	return number and "rbxassetid://" .. number or id
end

local function withinStartupArea(item, profile)
	local owner = item:IsA("BasePart") and item or item:FindFirstAncestorWhichIsA("BasePart")
	if not owner then return true end
	local position = owner.Position
	-- v30: the spawn sits on the ring road, so 130 covers the whole hub and the garages either side of it
	return (position - profile.spawn).Magnitude <= 130 or (position - profile.chase).Magnitude <= 100
end

local function collect(roots, profile)
	local ids, seen = {}, {}
	local function add(id)
		if type(id) == "string" and id ~= "" and id ~= "rbxassetid://0" then
			id = assetKey(id)
			if not seen[id] then
				seen[id] = true
				table.insert(ids, id)
			end
		end
	end
	for _, root in ipairs(roots) do
		for i, item in ipairs(root:GetDescendants()) do
			local properties = PROPERTIES[item.ClassName]
			if properties and (not profile or root ~= profile.map or withinStartupArea(item, profile)) then
				for _, property in ipairs(properties) do
					-- A quick load only needs the visible base texture of a PBR asset.
					if not profile or root ~= profile.map or item.ClassName ~= "SurfaceAppearance" or property == "ColorMap" then
						local ok, id = pcall(function() return item[property] end)
						if ok then add(id) end
					end
				end
			end
			if i % 1200 == 0 then task.wait() end
		end
	end
	if profile then
		for _, key in ipairs({ "coin", "backpack", "garage", "teleport", "settings", "shop", "jobs", "gift", "index" }) do
			add(Icons.Get(key))
		end
	else
		for key in pairs(IconIds) do add(Icons.Get(key)) end
	end
	return ids
end

local loaded = {}
local active = {}

local function fetch(batch)
	local request = { done = false, started = os.clock() }
	for _, id in ipairs(batch) do active[id] = request end
	task.spawn(function()
		local pending = {}
		for _, id in ipairs(batch) do pending[id] = true end
		local ok = pcall(function()
			ContentProvider:PreloadAsync(batch, function(id, result)
				id = assetKey(id)
				if pending[id] and result == Enum.AssetFetchStatus.Success then loaded[id] = true end
			end)
		end)
		for _, id in ipairs(batch) do
			if ok and not loaded[id] then
				local success, state = pcall(ContentProvider.GetAssetFetchStatus, ContentProvider, id)
				loaded[id] = success and state == Enum.AssetFetchStatus.Success or nil
			end
			active[id] = nil
		end
		request.done = true
	end)
	return request
end

local function waitFor(request)
	while not request.done and os.clock() - request.started < REQUEST_TIMEOUT do
		task.wait(0.1)
	end
	return request.done
end

local function preload(ids, report)
	report = report or Loading.Progress
	local complete = 0
	for _, id in ipairs(ids) do if loaded[id] then complete += 1 end end
	for pass = 1, 2 do
		report(pass == 1 and "LOADING ASSETS" or "RETRYING ASSETS", complete / math.max(#ids, 1))
		for first = 1, #ids, BATCH do
			local batch, pending = {}, {}
			for i = first, math.min(first + BATCH - 1, #ids) do
				local id = ids[i]
				if not loaded[id] then
					table.insert(pending, id)
					if active[id] and not waitFor(active[id]) then
						return false
					end
					if not loaded[id] then table.insert(batch, id) end
				end
			end
			if #batch > 0 and not waitFor(fetch(batch)) then return false end
			for _, id in ipairs(pending) do if loaded[id] then complete += 1 end end
			report(pass == 1 and "LOADING ASSETS" or "RETRYING ASSETS", complete / math.max(#ids, 1))
		end
		if complete == #ids then return true end
	end
	return false
end

local function spawnReady(state)
	local char = Players.LocalPlayer.Character
	local human = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	-- The server spawns the character after assigning the base and loading the profile.
	-- The cosmetic catalogue and exact map counts only gate the optional intro.
	return state ~= nil and human ~= nil and human.Health > 0 and root ~= nil
end

local function mobileRootsIfReady(expected, map, state)
	local ground = map and map:FindFirstChild("Ground")
	local apron = ground and ground:FindFirstChild("RunApron")
	local storage = ReplicatedStorage:FindFirstChild("CarModels")
	local hero = storage and storage:FindFirstChild("mazta_rx7")
	local heroCount = expected.cars.mazta_rx7
	local char = Players.LocalPlayer.Character
	local playerRoot = char and char:FindFirstChild("HumanoidRootPart")
	if not apron or not playerRoot or (heroCount and (not hero or #hero:GetDescendants() < heroCount)) then
		return
	end

	local roots = { map }
	local selected = {}
	if hero and heroCount then selected.mazta_rx7 = heroCount end
	for _, car in ipairs(state.cars or {}) do
		local count = car.slot and expected.cars[car.typeId]
		if count then selected[car.typeId] = count end
	end
	if not modelsPresent(selected, storage) then return end
	for id in pairs(selected) do table.insert(roots, storage:FindFirstChild(id)) end
	return roots, { map = map, spawn = playerRoot.Position, chase = apron.Position }, selected
end

local function preloadWorld(mobile, state, mainGui, report)
	local deadline = os.clock() + SERVER_TIMEOUT
	local roots, profile, warmed, encoded, manifest
	repeat
		local raw = ReplicatedStorage:GetAttribute(Manifest.Attribute)
		if raw and raw ~= encoded then
			encoded = raw
			local ok, data = pcall(HttpService.JSONDecode, HttpService, raw)
			if ok then manifest = data end
		end
		if manifest then
			local map = Workspace:FindFirstChild("GeneratedMap")
			if mobile then
				roots, profile, warmed = mobileRootsIfReady(manifest, map, state)
			else
				roots = rootsIfReady(manifest, map)
				warmed = manifest.cars
			end
		end
		if not roots then task.wait(0.5) end
	until roots or os.clock() >= deadline
	if not roots then return false end
	report("CHECKING ASSETS", 0)
	if not mobile then table.insert(roots, mainGui) end
	table.insert(roots, game:GetService("Lighting"))
	table.insert(roots, game:GetService("MaterialService"))
	table.insert(roots, game:GetService("SoundService"))
	if not preload(collect(roots, profile), report) then return false end
	CarPreload.UseStartupCache(warmed)
	return true
end

function JoinPreload.Wait(getState, mainGui)
	local device = Loading.Device()
	local mobile = device == "mobile"
	Perf.SetDeviceProfile(device)
	CarPreload.Ensure({ "mazta_rx7" })
	Loading.Progress("CONNECTING TO SERVER", 0)
	local deadline = os.clock() + SERVER_TIMEOUT
	local lastStateRequest = -math.huge
	while not spawnReady(getState()) do
		if os.clock() >= deadline then
			Players.LocalPlayer:Kick("The server did not finish loading your character. Please rejoin.")
			return false
		end
		if not getState() and os.clock() - lastStateRequest >= 3 then
			lastStateRequest = os.clock()
			local folder = ReplicatedStorage:FindFirstChild("Remotes")
			local remote = folder and folder:FindFirstChild("RequestInitialState")
			if remote then remote:FireServer() end
		end
		task.wait(0.2)
	end

	CarPreload.Ensure({ "mazta_rx7" })
	local function introReady()
		local map = Workspace:FindFirstChild("GeneratedMap")
		local ground = map and map:FindFirstChild("Ground")
		return ground and ground:FindFirstChild("RunApron") and CarPreload.IsReady("mazta_rx7")
	end
	local finished, inForeground = false, true
	Loading.Progress(mobile and "PREPARING QUICK LOAD" or "RECEIVING MAP AND CATALOGUE", 0)
	task.defer(function()
		local ok, err = pcall(preloadWorld, mobile, getState(), mainGui, function(words, progress)
			if inForeground then Loading.Progress(words, progress) end
		end)
		if not ok then warn("[JoinPreload] " .. tostring(err)) end
		finished = true
	end)
	local enterNow = false
	local disconnect = Loading.Continue(function() enterNow = true end)
	local untilTime = os.clock() + ASSET_BUDGET[device]
	while not introReady() and not finished and not enterNow and os.clock() < untilTime do
		task.wait(0.1)
	end
	inForeground = false
	disconnect()
	return not enterNow and spawnReady(getState()) and not not introReady()
end

function JoinPreload.Hide()
	Loading.Hide()
end

return JoinPreload
