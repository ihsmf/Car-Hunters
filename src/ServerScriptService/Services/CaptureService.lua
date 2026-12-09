local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local PartConfig = require(Shared:WaitForChild("PartConfig"))
local CarConfig = require(Shared:WaitForChild("CarConfig"))
local BaseLayout = require(Shared:WaitForChild("BaseLayout"))
local EconomyConfig = require(Shared:WaitForChild("EconomyConfig"))

local Capture = {}
local S
local rng = Random.new()

function Capture.Init(hub)
	S = hub
end

-- v28: counts = { partId = n }; rarity = average part rarity, capped by the part count (CarConfig.RollParts)
function Capture.Roll(counts, r1, r2, pity, luck, r3, bias)
	return CarConfig.RollParts(counts, pity or 0, r1, r2, luck, r3, bias)
end

-- one car from a throw of `counts` parts, with pity + luck; records discovery. Returns rarity, def, isNew, bonus, pityUsed
-- (pityUsed = the pity floor lifted this car)
local function rollOne(s, counts, bias)
	local d = s.data
	-- luck widens the +1 tier step (perks, tokens, Lucky Hour, platform, gears; capped x3); v31: x2 Luck event
	local luck = S.Shop.LuckMult(s) * (S.Events and S.Events.Mult("luck") or 1)
	local rarity, def, pityUsed =
		Capture.Roll(counts, rng:NextNumber(), rng:NextNumber(), d.pity, luck, rng:NextNumber(), bias)
	-- pity resets only when an Epic+ actually drops: a throw too small for Epic keeps it for the next one
	if CarConfig.IsHighTier(rarity) then
		d.pity = 0
	else
		d.pity = d.pity + 1
	end
	local isNew = not d.discovered[def.id]
	local bonus = 0
	if isNew then
		d.discovered[def.id] = true
		bonus = CarConfig.DiscoverBonus(def)
		d.money = math.min(d.money + bonus, EconomyConfig.MaxMoney)
	end
	return rarity, def, isNew, bonus, pityUsed
end
Capture.RollOne = rollOne

-- throw checks (session, not busy, has a base, standing at the platform); returns the session or nil
local function canThrow(player)
	local s = S.Data.Get(player)
	if not s or not s.ready then
		return nil
	end
	if s.busy then
		S.Data.Notify(player, "trapBusy", nil, "warn")
		return nil
	end
	if not s.baseIndex then
		S.Data.Notify(player, "noBase", nil, "error")
		return nil
	end
	local hrp = S.Data.GetRoot(player)
	if not hrp then
		return nil
	end
	local trap = BaseLayout.ToWorld(s.baseIndex, BaseLayout.TrapLocal)
	local flat = Vector3.new(hrp.Position.X - trap.X, 0, hrp.Position.Z - trap.Z)
	if flat.Magnitude > EconomyConfig.ThrowMaxDistance then
		S.Data.Notify(player, "tooFar", nil, "warn")
		return nil
	end
	return s
end

-- the best copy of a model the player owns (highest level)
local function bestCopy(d, typeId)
	local best
	for _, c in ipairs(d.cars) do
		if c.typeId == typeId and (not best or c.level > best.level) then
			best = c
		end
	end
	return best
end

-- v27 one-button throw: every banked part goes in (rarest first, up to MaxBatch) and ONE car comes out; v28: its rarity
-- is the average rarity of those parts (expensive cars need enough parts, EconomyConfig.TierMinParts).
-- A duplicate merges into the best copy (+1 level up to MergeMaxLevel), else it is stored; a full storage sells it. Always answered with ThrowResult (the void cinematic + reveal card)
function Capture.Throw(player)
	if not S.Data.RateLimit(player, "throw", EconomyConfig.ThrowCooldown) then
		S.Data.Notify(player, "trapBusy", nil, "warn") -- the client holds a black screen until it hears back
		return
	end
	local s = canThrow(player)
	if not s then
		return
	end
	local d = s.data
	local plan, total, bestPart = {}, 0, nil
	for i = #PartConfig.Order, 1, -1 do
		local id = PartConfig.Order[i]
		local n = math.min(d.parts[id] or 0, EconomyConfig.MaxBatch - total)
		if n > 0 then
			plan[id] = n
			total = total + n
			bestPart = bestPart or id
		end
	end
	if total == 0 then
		S.Data.Notify(player, "noPart", nil, "error")
		return
	end
	s.busy = true
	for id, n in pairs(plan) do
		S.Inventory.SpendBanked(player, id, n)
	end
	-- v31 heavy loot: one of each banked heavy part steers the car style inside the rolled rarity
	local bias, heavyIds = S.Heavy.PeekBias(s)
	local rarity, def, isNew, bonus, pityUsed = rollOne(s, plan, bias)
	local heavyUsed = S.Heavy.SpendBias(s, heavyIds, rarity)
	local r = { partId = bestPart, typeId = def.id, rarity = rarity, isNew = isNew, bonus = bonus }
	if rarity == "Legendary" or rarity == "Mythic" then
		-- v35: the whole server hears about a big catch (shown after the reveal has had time to play)
		local who, carName = player.DisplayName, def.name
		task.delay(4, function()
			for _, p in ipairs(game:GetService("Players"):GetPlayers()) do
				if p ~= player then
					S.Data.Notify(p, "rareCatch", { who, rarity:upper(), carName }, "good")
				end
			end
		end)
	end
	local copy = not isNew and bestCopy(d, def.id)
	local showcaseCar
	if copy and copy.level < EconomyConfig.MergeMaxLevel then
		copy.level = copy.level + 1
		r.merged = copy.level
		showcaseCar = copy
	elseif #d.cars < EconomyConfig.MaxCars then
		r.uid = HttpService:GenerateGUID(false)
		showcaseCar = { uid = r.uid, typeId = def.id, level = 1 }
		table.insert(d.cars, showcaseCar)
	else
		-- storage full: pay out the car's sell value instead
		r.sold = CarConfig.SellPrice(def, 1)
		d.money = math.min(d.money + r.sold, EconomyConfig.MaxMoney)
	end
	d.stats.throws = d.stats.throws + total
	S.Cars.ParkBest(s)
	if r.uid then
		r.slot = showcaseCar.parkedSlot
	end
	S.Income.Recalc(player)
	local animTime = S.Shop.ThrowCooldown(s)
	if r.uid then
		-- Keep the assigned bay reserved during the throw.
		s.hidden[r.uid] = os.clock() + animTime + 0.1
		task.delay(animTime + 0.15, function()
			s.hidden[r.uid] = nil
			if player.Parent then
				S.Base.RefreshAll(player)
			end
		end)
	end
	S.Base.RefreshAll(player)
	Net.Get("ThrowResult"):FireClient(player, {
		partId = r.partId, typeId = r.typeId, uid = r.uid, rarity = r.rarity, slot = r.slot, isNew = r.isNew, bonus = r.bonus,
		merged = r.merged, sold = r.sold, pityUsed = pityUsed, parts = total, plan = plan, heavy = heavyUsed, -- plan: the void throw shows these parts
		showcaseUid = showcaseCar and showcaseCar.uid, showcaseSlot = showcaseCar and showcaseCar.parkedSlot,
		showcaseIncome = showcaseCar and CarConfig.CarIncome(showcaseCar),
		animTime = animTime, speed = EconomyConfig.ThrowAnimTime / animTime,
	})
	S.Data.Push(player)
	S.Contracts.Progress(player, "throw", total)
	S.Contracts.Progress(player, "catch", 1, { rarity })
	task.delay(animTime + 0.15, function()
		s.busy = false
	end)
end

return Capture
