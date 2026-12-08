local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Util = require(Shared:WaitForChild("Util"))
local Net = require(Shared:WaitForChild("Net"))
local PartConfig = require(Shared:WaitForChild("PartConfig"))
local CarConfig = require(Shared:WaitForChild("CarConfig"))
local EconomyConfig = require(Shared:WaitForChild("EconomyConfig"))
local ShopConfig = require(Shared:WaitForChild("ShopConfig"))
local GearConfig = require(Shared:WaitForChild("GearConfig"))
local SkinConfig = require(Shared:WaitForChild("SkinConfig"))

local DataService = {}
local S

local STORE_NAME = "CarHunters_Profiles_v1"
local SCHEMA_VERSION = 9 -- v5: tutorial has 8 steps (unlock the Highway); v6: tuning parts -> gears (refunded);
-- v7: tutorial has 10 steps (platform upgrade, Big Tony, Job Board); v8: all money x10 (v25 economy);
-- v9: Mythic rarity + 6 new parts (an older server must never load and re-save such a profile: it would drop them)
local TUTORIAL_STEPS = 10
local TUTORIAL_DONE = TUTORIAL_STEPS + 1

-- v6 migration: money refunded per old tuning part (Big Tony's stage 1 recipe cost; stage 2 = 10x: two stage 1
-- parts + 8x money; stage 3 was a free drop and is refunded like stage 2)
local TUNE_REFUND_BASE = {
	ecu = 2000, intake = 1500, exhaust = 3000, tires = 2500, aero = 4000, nitro = 10000, turbo = 15000, super = 20000,
}
local TUNE_REFUND_STAGE = { 1, 10, 10 }
local function tuneRefund(itemId)
	if type(itemId) ~= "string" then
		return 0
	end
	local fam, stage = string.match(itemId, "^(%a+)(%d)$")
	local base = fam and TUNE_REFUND_BASE[fam]
	local k = stage and TUNE_REFUND_STAGE[tonumber(stage)]
	return (base and k) and base * k or 0
end
-- v27 migration: the removed "Multi Catch" Pit Stop perk, its price per level (refunded as money)
local MULTI_REFUND = { 60000, 600000, 6000000 }
local LOCK_TIMEOUT = 120
local SERVER_ID = (game.JobId ~= "" and game.JobId) or ("studio-" .. HttpService:GenerateGUID(false))

local store = nil
local sessions = {}

-- v8 economy marker kept in `receipts`: old (v24) servers copy receipts but save schemaVersion 7 without touching
-- money, so the schema number alone cannot tell whether the x10 already ran (v25 -> v24 -> v25 would give x100)
local ECON_MARKER = "econ_v8"
DataService.EconMarker = ECON_MARKER

local function newProfile(isNew)
	local p = {
		schemaVersion = SCHEMA_VERSION,
		money = 0,
		parts = (function()
			local t = {}
			for id in pairs(PartConfig.Parts) do
				t[id] = 0
			end
			return t
		end)(),
		heavy = {}, -- v31 banked heavy loot (PartConfig.Heavy id -> count), used up by the next platform throw
		unlockedZones = { city = true },
		garageSlotCount = EconomyConfig.StartSlots,
		floors = 1,
		cars = {},
		stats = { throws = 0, upgrades = 0, deaths = 0, sold = 0 },
		discovered = {},
		pity = 0,
		saveCount = 0,
		lastSeen = 0,
		tutorial = 0,
		daily = { day = 0, last = 0 },
		play = { day = 0, sec = 0, chests = { false, false, false, false, false } }, -- today's playtime + opened playtime chests (saved: rejoining does not reset them)
		settings = DataService.SanitizeSettings(nil), -- volumes + on/off switches (Settings panel)
		perks = {},
		boosts = {},
		receipts = {},
		contracts = {},
		gears = {}, -- owned, not yet applied gears: { [gearId] = count }
		gearShop = { window = 0, bought = {} }, -- Big Tony's stock window + what was bought in it
		trapLevel = 1, -- throw platform level (TrapService)
		peakIncome = 0, -- best gear-less garage income so far (reset on rebirth)
		peakCarIncome = 0, -- best gear-less single parked car income so far: gear prices (reset on rebirth)
		rebirths = 0,
		tokens = 0,
		tokenPerks = {},
		skins = { classic = true },
		skin = "classic",
	}
	if isNew then
		p.receipts[1] = ECON_MARKER -- born in v8 money units: never runs the x10 migration
		for id, n in pairs(EconomyConfig.StarterParts) do
			p.parts[id] = n
		end
		-- a free Cash Turbo for every new player (older profiles got theirs from the v6 migration): the tutorial's
		-- Big Tony step always has a gear to apply
		if GearConfig.ById.cashturbo then
			p.gears.cashturbo = 1
		end
	end
	return p
end
DataService.NewProfile = newProfile

local function toCount(v, maxV)
	if type(v) == "number" and v == v and v >= 0 and v ~= math.huge then
		return math.min(math.floor(v), maxV)
	end
	return 0
end

local function sanitize(raw)
	if type(raw) ~= "table" then
		return newProfile(true)
	end
	local p = newProfile(false)

	p.money = math.min(toCount(raw.money, EconomyConfig.MaxMoney), EconomyConfig.MaxMoney)
	if type(raw.parts) == "table" then
		for id in pairs(PartConfig.Parts) do
			p.parts[id] = toCount(raw.parts[id], 1e6)
		end
	end
	if type(raw.heavy) == "table" then
		for id in pairs(PartConfig.Heavy) do
			local n = toCount(raw.heavy[id], 1000)
			p.heavy[id] = n > 0 and n or nil
		end
	end
	if type(raw.unlockedZones) == "table" then
		for _, id in ipairs(require(Shared.MapConfig).ZoneOrder) do
			if raw.unlockedZones[id] == true then
				p.unlockedZones[id] = true
			end
		end
	end
	p.unlockedZones.city = true
	local slots = toCount(raw.garageSlotCount, EconomyConfig.MaxSlots)
	p.garageSlotCount = Util.Clamp(slots, EconomyConfig.StartSlots, EconomyConfig.MaxSlots)
	-- v4: multi-storey garage, 6 bays per floor (old profiles get the floors their bays need)
	local floors = toCount(raw.floors, EconomyConfig.MaxFloors)
	p.floors = Util.Clamp(math.max(floors, math.ceil(p.garageSlotCount / 6)), 1, EconomyConfig.MaxFloors)

	local migrate = (tonumber(raw.schemaVersion) or 0) < 6
	local refund = 0
	local seenUid, seenSlot = {}, {}
	local now = os.time()
	if type(raw.cars) == "table" then
		for _, c in ipairs(raw.cars) do
			if #p.cars >= EconomyConfig.MaxCars then
				break
			end
			if type(c) == "table" and CarConfig.LegacyIds[c.typeId] then
				c.typeId = CarConfig.LegacyIds[c.typeId]
			end
			if type(c) == "table" and type(c.uid) == "string" and #c.uid >= 8 and #c.uid <= 64
				and not seenUid[c.uid] and CarConfig.ById[c.typeId] then
				seenUid[c.uid] = true
				local level = Util.Clamp(toCount(c.level, CarConfig.MaxLevel), 1, CarConfig.MaxLevel)
				local slot = nil
				if Util.IsInt(c.parkedSlot) and c.parkedSlot >= 1 and c.parkedSlot <= p.garageSlotCount and not seenSlot[c.parkedSlot] then
					slot = c.parkedSlot
					seenSlot[slot] = true
				end
				if migrate and type(c.tune) == "table" then
					for _, itemId in pairs(c.tune) do
						refund = refund + tuneRefund(itemId)
					end
				end
				local gear = nil
				if type(c.gear) == "table" and GearConfig.ById[c.gear.id] and type(c.gear.exp) == "number" and c.gear.exp == c.gear.exp
					and c.gear.exp > now and c.gear.exp <= now + 86400 then
					gear = { id = c.gear.id, exp = math.floor(c.gear.exp) }
				end
				table.insert(p.cars, { uid = c.uid, typeId = c.typeId, level = level, parkedSlot = slot, gear = gear, benched = c.benched == true or nil })
			end
		end
	end
	if type(raw.stats) == "table" then
		p.stats.throws = toCount(raw.stats.throws, 1e9)
		p.stats.upgrades = toCount(raw.stats.upgrades, 1e9)
		p.stats.deaths = toCount(raw.stats.deaths, 1e9)
		p.stats.sold = toCount(raw.stats.sold, 1e9)
	end
	if type(raw.discovered) == "table" then
		for rawId, v in pairs(raw.discovered) do
			local id = CarConfig.LegacyIds[rawId] or rawId
			if v == true and CarConfig.ById[id] then
				p.discovered[id] = true
			end
		end
	end
	for _, c in ipairs(p.cars) do
		p.discovered[c.typeId] = true
	end
	p.pity = math.min(toCount(raw.pity, 1e6), EconomyConfig.PityThreshold)
	p.stats.contracts = type(raw.stats) == "table" and toCount(raw.stats.contracts, 1e9) or 0
	p.stats.peakIncome = type(raw.stats) == "table" and toCount(raw.stats.peakIncome, 1e15) or 0
	if type(raw.perks) == "table" then
		for _, def in ipairs(ShopConfig.Perks) do
			local v = toCount(raw.perks[def.id], def.max)
			if v > 0 then
				p.perks[def.id] = v
			end
		end
	end
	if type(raw.boosts) == "table" then
		for _, id in ipairs({ "income", "luck" }) do
			local t = toCount(raw.boosts[id], 4e9)
			if t > os.time() then
				p.boosts[id] = t
			end
		end
	end
	if type(raw.receipts) == "table" then
		for _, r in ipairs(raw.receipts) do
			if type(r) == "string" and #r <= 80 and #p.receipts < 100 then
				table.insert(p.receipts, r)
			end
		end
	end
	local KINDS = { bank_part = true, combo = true, speed = true, throw = true, road = true, hotdrop = true, bank_rarity = true, catch_rarity = true }
	if type(raw.contracts) == "table" then
		for _, c in ipairs(raw.contracts) do
			if #p.contracts < 5 and type(c) == "table" and KINDS[c.kind] and type(c.reward) == "table"
				and PartConfig.Parts[c.reward.part] and Util.IsInt(c.n) and c.n >= 1 and c.n <= 20
				and (CarConfig.Rarities[c.rarity] or (c.kind ~= "bank_rarity" and c.kind ~= "catch_rarity")) then
				table.insert(p.contracts, {
					id = tostring(c.id), kind = c.kind, progress = math.min(toCount(c.progress, 20), c.n), n = c.n,
					part = PartConfig.Parts[c.part] and c.part or nil, zone = type(c.zone) == "string" and c.zone or nil,
					rarity = CarConfig.Rarities[c.rarity] and c.rarity or nil,
					mult = tonumber(c.mult), seconds = tonumber(c.seconds), ready = c.ready == true or nil,
					reward = { money = toCount(c.reward.money, 1e12), part = c.reward.part, n = math.clamp(toCount(c.reward.n, 4), 1, 4) },
				})
			end
		end
	end
	if type(raw.gears) == "table" then
		for _, def in ipairs(GearConfig.List) do
			local v = toCount(raw.gears[def.id], 999)
			if v > 0 then
				p.gears[def.id] = v
			end
		end
	end
	if type(raw.gearShop) == "table" and type(raw.gearShop.bought) == "table" then
		local w = toCount(raw.gearShop.window, 1e9)
		if w == GearConfig.WindowAt(now) then -- an old window is reset anyway
			p.gearShop.window = w
			for _, def in ipairs(GearConfig.List) do
				local v = toCount(raw.gearShop.bought[def.id], 99)
				if v > 0 then
					p.gearShop.bought[def.id] = v
				end
			end
		end
	end
	p.trapLevel = math.clamp(toCount(raw.trapLevel, 10), 1, 10)
	p.peakIncome = toCount(raw.peakIncome, 1e15)
	p.peakCarIncome = toCount(raw.peakCarIncome, 1e15)
	if type(raw.pendingNotice) == "table" and (raw.pendingNotice.key == "tuneRefund" or raw.pendingNotice.key == "gearWelcome" or raw.pendingNotice.key == "multiRefund") then
		p.pendingNotice = { key = raw.pendingNotice.key, amount = toCount(raw.pendingNotice.amount, 1e12) }
	end
	if type(raw.pendingNotice2) == "table" and raw.pendingNotice2.key == "multiRefund" then
		p.pendingNotice2 = { key = "multiRefund", amount = toCount(raw.pendingNotice2.amount, 1e12) }
	end
	-- v6: tuning is gone. Every owned / installed tuning part is refunded as money, plus one free Cash Turbo gear
	if migrate then
		if type(raw.tuning) == "table" then
			for id, n in pairs(raw.tuning) do
				refund = refund + tuneRefund(id) * toCount(n, 999)
			end
		end
		refund = math.min(refund, EconomyConfig.MaxMoney)
		p.money = math.min(p.money + refund, EconomyConfig.MaxMoney)
		p.gears.cashturbo = math.min((p.gears.cashturbo or 0) + 1, 999)
		p.pendingNotice = { key = refund > 0 and "tuneRefund" or "gearWelcome", amount = refund }
	end
	p.rebirths = toCount(raw.rebirths, 1000)
	p.tokens = toCount(raw.tokens, 1e6)
	if type(raw.tokenPerks) == "table" then
		for _, def in ipairs(SkinConfig.TokenPerks) do
			local v = toCount(raw.tokenPerks[def.id], def.max)
			if v > 0 then
				p.tokenPerks[def.id] = v
			end
		end
	end
	if type(raw.skins) == "table" then
		for id, v in pairs(raw.skins) do
			if v == true and SkinConfig.ById[id] then
				p.skins[id] = true
			end
		end
	end
	if type(raw.skin) == "string" and SkinConfig.ById[raw.skin] then
		p.skin = raw.skin
	end
	p.saveCount = toCount(raw.saveCount, 1e12)
	p.lastSeen = toCount(raw.lastSeen, 4e9)
	local rawVersion = tonumber(raw.schemaVersion) or 0
	p.tutorial = toCount(raw.tutorial, TUTORIAL_DONE)
	if rawVersion < 5 and p.tutorial >= 8 then
		p.tutorial = 9 -- finished the old 7-step tutorial: no new step, no second reward
	end
	if rawVersion < 7 then
		-- v7: the 8-step tutorial (done = 9) became 10 steps. Finished stays finished (no second reward); old step 7
		-- (checkpoint) / 8 (Highway) are the new steps 9 / 10; steps 1-6 keep their number
		if p.tutorial >= 9 then
			p.tutorial = TUTORIAL_DONE
		elseif p.tutorial >= 7 then
			p.tutorial = p.tutorial + 2
		end
	end
	local hasMarker = false
	for _, r in ipairs(p.receipts) do
		if r == ECON_MARKER then
			hasMarker = true
			break
		end
	end
	if rawVersion < 8 and not hasMarker then
		-- v8 (v25 economy): car income, values and every price went x10, so saved money and income peaks follow once.
		-- Guarded by the "econ_v8" receipts marker (old servers keep receipts but rewrite schemaVersion), so it never
		-- runs twice
		p.money = math.min(p.money * 10, EconomyConfig.MaxMoney)
		p.peakIncome = math.min(p.peakIncome * 10, 1e15)
		p.peakCarIncome = math.min(p.peakCarIncome * 10, 1e15)
		p.stats.peakIncome = math.min(p.stats.peakIncome * 10, 1e15)
		for _, c in ipairs(p.contracts) do
			c.reward.money = math.min(c.reward.money * 10, 1e12)
		end
		if p.pendingNotice and p.pendingNotice.amount then
			p.pendingNotice.amount = math.min(p.pendingNotice.amount * 10, 1e12) -- the v6 refund was added before the x10
		end
	end
	if not hasMarker then
		table.insert(p.receipts, 1, ECON_MARKER) -- profile is now in v8 units (migrated above, or already v8)
	end
	-- v27: Multi Catch is gone (one car per throw). Saved levels are refunded once at their Pit Stop prices (v8 units,
	-- after the x10 above). The perk is not copied into the profile (ShopConfig has no "multi" any more), so the next
	-- save drops it together with the refunded money: the refund cannot run twice
	local multi = type(raw.perks) == "table" and toCount(raw.perks.multi, #MULTI_REFUND) or 0
	if multi > 0 then
		local refund = 0
		for lvl = 1, multi do
			refund = refund + MULTI_REFUND[lvl]
		end
		p.money = math.min(p.money + refund, EconomyConfig.MaxMoney)
		if p.pendingNotice and p.pendingNotice.key == "multiRefund" then
			p.pendingNotice.amount = (tonumber(p.pendingNotice.amount) or 0) + refund
		elseif p.pendingNotice then
			-- another migration notice is already queued: still say where the money came from
			p.pendingNotice2 = { key = "multiRefund", amount = refund }
		else
			p.pendingNotice = { key = "multiRefund", amount = refund }
		end
	end
	p.settings = DataService.SanitizeSettings(raw.settings)
	if type(raw.play) == "table" then
		-- dense array of booleans (a sparse table would not save in a DataStore)
		local chests = { false, false, false, false, false }
		if type(raw.play.chests) == "table" then
			for i = 1, 5 do
				chests[i] = raw.play.chests[i] == true or raw.play.chests[tostring(i)] == true
			end
		end
		p.play = { day = toCount(raw.play.day, 1e7), sec = toCount(raw.play.sec, 86400), chests = chests }
	end
	if type(raw.daily) == "table" then
		p.daily = { day = math.clamp(toCount(raw.daily.day, 7), 0, 7), last = toCount(raw.daily.last, 1e6) }
	end
	if raw.tutorial == nil and p.stats.throws > 0 then
		p.tutorial = TUTORIAL_DONE -- players from before the tutorial existed
	end
	return p
end
DataService.Sanitize = sanitize

local function keyFor(userId)
	return "P_" .. tostring(userId)
end

local function acquire(userId)
	local key = keyFor(userId)
	local lastErr = "unknown"
	for attempt = 1, 5 do
		local lockedByOther = false
		local loaded = nil
		local ok, err = pcall(function()
			store:UpdateAsync(key, function(old)
				lockedByOther = false
				loaded = nil
				if type(old) == "table" then
					local lock = old.lock
					if type(lock) == "table" and lock.id ~= SERVER_ID and os.time() - (tonumber(lock.time) or 0) < LOCK_TIMEOUT then
						lockedByOther = true
						return nil
					end
					loaded = old.data
					old.lock = { id = SERVER_ID, time = os.time() }
					return old
				end
				return { lock = { id = SERVER_ID, time = os.time() } }
			end)
		end)
		if ok then
			if lockedByOther then
				lastErr = "locked"
				task.wait(6)
			else
				return true, loaded
			end
		else
			lastErr = tostring(err)
			if RunService:IsStudio() then
				return false, "studio"
			end
			task.wait(math.min(2 ^ attempt, 8))
		end
	end
	return false, lastErr
end

function DataService.Init(hub)
	S = hub
end

function DataService.Start()
	local ok, res = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = res
	else
		warn("[CarHunters] DataStore unavailable:", res)
	end
	task.spawn(function()
		while true do
			task.wait(EconomyConfig.AutosaveInterval)
			for player, s in pairs(sessions) do
				if s.ready and not s.ephemeral and not s.saving then
					task.spawn(DataService.Save, player, false)
				end
			end
		end
	end)
end

function DataService.Get(player)
	return sessions[player]
end

function DataService.GetRoot(player)
	local char = player.Character
	if not char then
		return nil
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if hum and hum.Health > 0 and hrp then
		return hrp, hum
	end
	return nil
end

function DataService.Notify(player, key, args, kind)
	if player.Parent then
		Net.Get("Notify"):FireClient(player, { key = key, args = args or {}, kind = kind or "info" })
	end
end

function DataService.RateLimit(player, key, interval)
	local s = sessions[player]
	if not s then
		return false
	end
	local now = os.clock()
	if now - (s.rl[key] or 0) < interval then
		return false
	end
	s.rl[key] = now
	return true
end

function DataService.Load(player)
	local s = {
		player = player, ready = false, carried = {}, hidden = {}, rl = {}, income = 0, collectionValue = 0,
		moneyFrac = 0, busy = false, protectedUntil = 0, lastHit = 0, baseIndex = nil, joinedAt = os.clock(), chests = {},
		ephemeral = false, loadFailed = false, playMark = os.clock(),
	}
	sessions[player] = s

	if not store then
		s.ephemeral = true
		s.data = newProfile(true)
		DataService.Notify(player, "studioNoSave", nil, "warn")
		return s
	end

	local ok, raw = acquire(player.UserId)
	if ok and type(raw) == "table" and (tonumber(raw.schemaVersion) or 0) > SCHEMA_VERSION then
		-- this server is older than the save: sanitize() would drop cars / parts it does not know, then autosave
		sessions[player] = nil
		player:Kick("This server is outdated. Please rejoin to get the newest version - your progress is safe.")
		return nil
	elseif ok then
		s.data = sanitize(raw)
		s.locked = true
	elseif raw == "locked" then
		sessions[player] = nil
		player:Kick("Your data is open on another server. Please rejoin in a minute.")
		return nil
	elseif raw == "studio" then
		s.ephemeral = true
		s.data = newProfile(true)
		DataService.Notify(player, "studioNoSave", nil, "warn")
	else
		-- live game: never let anyone play on a profile that cannot be saved (all progress would be lost)
		warn("[CarHunters] Profile load failed for", player.Name, raw)
		sessions[player] = nil
		player:Kick("Roblox could not load your save right now. Please rejoin in a minute - your progress is safe.")
		return nil
	end
	return s
end

-- today's playtime in seconds (rolls over at 00:00 UTC: new day = new chests)
function DataService.PlayTime(s)
	local d = s.data
	local today = math.floor(os.time() / 86400)
	local now = os.clock()
	if type(d.play) ~= "table" or d.play.day ~= today then
		d.play = { day = today, sec = 0, chests = { false, false, false, false, false } } -- time since the last mark still counts for the new day
	end
	d.play.sec = d.play.sec + (now - (s.playMark or now))
	s.playMark = now
	return d.play.sec
end

-- the profile that is saved: the real one, also while the owner plays in a sandbox (OwnerService: INFINITE MONEY /
-- NEWBIE MODE swap s.data for a throw-away copy and keep the real profile in s.sandbox.real)
function DataService.RealData(s)
	return s.sandbox and s.sandbox.real or s.data
end

-- seconds played inside the sandbox count for the real profile's playtime (same UTC day only)
function DataService.SandboxPlay(s, real)
	local sb = s.sandbox
	local today = math.floor(os.time() / 86400)
	if sb and type(real.play) == "table" and real.play.day == today then
		return math.min(86400, real.play.sec + math.max(0, os.clock() - (sb.since or os.clock())))
	end
	return nil
end

local function snapshot(s, mergeCarried)
	DataService.PlayTime(s) -- fold the running playtime into the saved number
	if s.sandbox then
		-- sandbox: never write the sandbox data. The real profile as it was when the sandbox started (loot carried
		-- then was banked into it; Robux purchases since are credited to it), carried sandbox loot is not merged
		local real = s.sandbox.real
		local d = Util.CopyTable(real)
		local sec = DataService.SandboxPlay(s, real)
		if sec then
			d.play.sec = sec
		end
		d.schemaVersion = SCHEMA_VERSION
		d.saveCount = (d.saveCount or 0) + 1
		d.lastSeen = os.time()
		return d
	end
	local d = Util.CopyTable(s.data)
	if mergeCarried then
		for id, n in pairs(s.carried) do
			d.parts[id] = (d.parts[id] or 0) + n
		end
	end
	d.schemaVersion = SCHEMA_VERSION
	d.saveCount = (d.saveCount or 0) + 1
	d.lastSeen = os.time()
	return d
end

function DataService.Save(player, release)
	local s = sessions[player]
	if not s or not s.data or s.ephemeral or not store or not s.locked then
		return false
	end
	local waited = 0
	while s.saving and waited < 10 do
		task.wait(0.1)
		waited = waited + 0.1
	end
	s.saving = true
	-- carried loot is saved as banked on every save, so a server crash never loses it
	local snap = snapshot(s, true)
	local key = keyFor(player.UserId)
	local success, stolen = false, false
	for attempt = 1, 3 do
		local ok, err = pcall(function()
			store:UpdateAsync(key, function(old)
				stolen = false
				if type(old) == "table" and type(old.lock) == "table" and old.lock.id ~= SERVER_ID
					and os.time() - (tonumber(old.lock.time) or 0) < LOCK_TIMEOUT then
					stolen = true -- another server owns this profile now: writing would overwrite its progress
					return nil
				end
				local out = { data = snap }
				if not release then
					out.lock = { id = SERVER_ID, time = os.time() }
				end
				return out
			end)
		end)
		if ok and not stolen then
			success = true
			break
		elseif ok and stolen then
			break
		end
		warn("[CarHunters] Save failed (" .. attempt .. "):", err)
		task.wait(2 ^ attempt)
	end
	s.saving = false
	if success then
		DataService.RealData(s).saveCount = snap.saveCount
		s.lastSaved = os.time()
	elseif stolen then
		warn("[CarHunters] Profile of", player.Name, "is locked by another server - this session stops saving")
		s.locked = false
		if player.Parent and not release then
			player:Kick("Your save was opened on another server. Please rejoin.")
		end
	end
	return success
end

function DataService.SaveAll()
	local pending = 0
	for player, s in pairs(sessions) do
		if s.ready and not s.ephemeral then
			pending = pending + 1
			task.spawn(function()
				DataService.Save(player, true)
				pending = pending - 1
			end)
		end
	end
	local t = 0
	while pending > 0 and t < 25 do
		task.wait(0.2)
		t = t + 0.2
	end
end

function DataService.Unload(player)
	sessions[player] = nil
end

function DataService.BuildState(s)
	local d = s.data
	local now = os.time()
	local cars = {}
	for _, c in ipairs(d.cars) do
		local g = GearConfig.Active(c.gear, now) and c.gear
		table.insert(cars, {
			uid = c.uid, typeId = c.typeId, level = c.level, slot = c.parkedSlot,
			gear = g and { id = g.id, exp = g.exp, left = g.exp - now } or nil,
		})
	end
	local shop = S.Gears.ShopWindow(d)
	return {
		money = d.money,
		parts = Util.CopyTable(d.parts),
		heavy = Util.CopyTable(d.heavy or {}), -- v31: banked heavy loot (the next platform throw uses it)
		carried = Util.CopyTable(s.carried),
		carryCap = S.Shop.CarryCap(s),
		zones = Util.CopyTable(d.unlockedZones),
		slots = d.garageSlotCount,
		floors = d.floors,
		cars = cars,
		stats = Util.CopyTable(d.stats),
		baseIndex = s.baseIndex,
		income = s.income,
		collectionValue = s.collectionValue,
		ephemeral = s.ephemeral,
		discovered = Util.CopyTable(d.discovered),
		pity = d.pity,
		indexMult = s.indexMult or 1,
		perks = Util.CopyTable(d.perks),
		boosts = { income = math.max(0, (d.boosts.income or 0) - os.time()), luck = math.max(0, (d.boosts.luck or 0) - os.time()) },
		passes = Util.CopyTable(s.passes or {}),
		contracts = Util.CopyTable(d.contracts),
		gears = Util.CopyTable(d.gears),
		gearShop = { window = shop.window, bought = Util.CopyTable(shop.bought) },
		peakIncome = d.peakIncome,
		peakCarIncome = d.peakCarIncome,
		trapLevel = d.trapLevel,
		luckMult = S.Shop.LuckMult(s) * (S.Events and S.Events.Mult("luck") or 1), -- v31: x2 Luck event in the odds preview
		gearMults = { speed = S.Gears.PlayerMult(s, "speed"), luck = S.Gears.PlayerMult(s, "luck") },
		serverTime = now,
		tutorial = d.tutorial,
		settings = Util.CopyTable(d.settings or DataService.SanitizeSettings(nil)),
		daily = { day = d.daily.day, last = d.daily.last, today = math.floor(os.time() / 86400) },
		chests = Util.CopyTable(d.play and d.play.chests or {}),
		sessionTime = DataService.PlayTime(s), -- today's playtime
		rebirths = d.rebirths,
		tokens = d.tokens,
		tokenPerks = Util.CopyTable(d.tokenPerks),
		skins = Util.CopyTable(d.skins),
		skin = d.skin,
		walkSpeed = S.Shop.WalkSpeed(s),
		pickupRadius = S.Shop.PickupRadius(s),
		airbagIn = S.Shop.AirbagReadyIn(s),
		-- owner toggles (OwnerService; session only, never saved): only the owner's state carries them
		owner = s.owner and { god = s.owner.god == true, money = s.owner.money == true, newbie = s.owner.newbie == true } or nil,
		run = { picked = s.run and s.run.picked or 0, mult = s.run and s.run.mult or 1, firstAt = s.run and s.run.firstAt, risk = s.run and s.run.risk or 1 },
	}
end

-- player settings (Settings panel): volumes 0..1 and on/off switches; anything unknown is dropped
local SETTING_FLAGS = { "markers", "notes", "shake", "fov", "guide" }
function DataService.SanitizeSettings(raw)
	raw = type(raw) == "table" and raw or {}
	local function vol(v, def)
		v = tonumber(v)
		if not v or v ~= v then
			return def
		end
		return math.clamp(math.floor(v * 100 + 0.5) / 100, 0, 1)
	end
	local out = { music = vol(raw.music, 0.5), sfx = vol(raw.sfx, 0.8) }
	for _, k in ipairs(SETTING_FLAGS) do
		out[k] = raw[k] ~= false
	end
	return out
end

function DataService.SaveSettings(player, t)
	local s = sessions[player]
	if not s or not s.ready or type(t) ~= "table" or not DataService.RateLimit(player, "settings", 0.5) then
		return
	end
	s.data.settings = DataService.SanitizeSettings(t) -- saved with the next autosave; no state push needed
	if s.sandbox then
		s.sandbox.real.settings = DataService.SanitizeSettings(t) -- volumes are not part of the sandbox
	end
end

-- tutorial progress: only moves forward; finishing (not skipping) pays a small reward once
DataService.TutorialSteps = TUTORIAL_STEPS
function DataService.Tutorial(player, step)
	local s = sessions[player]
	if not s or not s.ready or not DataService.RateLimit(player, "tut", 0.3) then
		return
	end
	local d = s.data
	if step == "skip" then
		d.tutorial = DataService.TutorialSteps + 1
	elseif type(step) == "number" and step % 1 == 0 and step > d.tutorial and step <= DataService.TutorialSteps + 1 then
		local finished = step == DataService.TutorialSteps + 1 and d.tutorial < step
		d.tutorial = step
		if finished then
			d.money = math.min(d.money + 5000, EconomyConfig.MaxMoney) -- v25: x10
			DataService.Notify(player, "tutDone", { 5000 }, "good")
		end
	else
		return
	end
	DataService.Push(player)
end

function DataService.Push(player)
	local s = sessions[player]
	if not s or s.pushQueued then
		return
	end
	s.pushQueued = true
	task.defer(function()
		s.pushQueued = false
		if player.Parent and s.data then
			Net.Get("StateUpdate"):FireClient(player, DataService.BuildState(s))
		end
	end)
end

return DataService
