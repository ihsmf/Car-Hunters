local EconomyConfig = {}

EconomyConfig.StarterParts = { bolts = 2 }
EconomyConfig.CarryCapacity = 20
EconomyConfig.DeathLossFraction = 1.0 -- one hit = whole run lost
EconomyConfig.MaxCars = 200
EconomyConfig.MaxMoney = 1e15
EconomyConfig.StartSlots = 3
EconomyConfig.MaxSlots = 24
EconomyConfig.MaxFloors = 4
EconomyConfig.MaxPlayers = 8

-- bay prices: each floor has its own base price, bays inside a floor get pricier (x1.6)
EconomyConfig.FloorCosts = { [2] = 600000, [3] = 25000000, [4] = 700000000 } -- v22: x1.7 late (cars earn more); v25: x10
EconomyConfig.SlotCosts = {}
do
	local floorBase = { 10000, 120000, 2500000, 40000000 } -- v25: all money x10
	for slot = 4, 24 do
		local floor = math.floor((slot - 1) / 6) + 1
		local i = (slot - 1) % 6 - ((floor == 1) and 3 or 0)
		EconomyConfig.SlotCosts[slot] = math.floor(floorBase[floor] * 1.6 ^ i / 50 + 0.5) * 50
	end
end

-- tuned with tools/econ_sim.py (see docs/ECONOMY.md). minValue = collection value gate (keeps players from rushing)
EconomyConfig.ZoneUnlock = { -- v25: all money x10; v24: neon, canyon, Tier 3 re-tuned for Epic/Legendary x2.4/x3.5; v22: tier 2-3 x1.8 after the income boost; v18: each district ~10-60 min of income away; minValue is a soft check
	highway = { cost = 180000, minValue = 30000 },
	industrial = { cost = 2000000, minValue = 300000 },
	neon = { cost = 15000000, minValue = 1000000 },
	scrapyard = { cost = 30000000, minValue = 1500000 },
	-- Tier 2 needs a rebirth, Tier 3 three rebirths (RebirthService); rebirths keep unlocked districts
	docks = { cost = 270000000, minValue = 2500000, rebirths = 1 },
	desert = { cost = 720000000, minValue = 3500000, rebirths = 1 },
	bridge = { cost = 1600000000, minValue = 4500000, rebirths = 1 },
	airport = { cost = 3600000000, minValue = 5500000, rebirths = 1 },
	canyon = { cost = 1e+10, minValue = 6500000, rebirths = 2 },
	circuit = { cost = 2e+10, minValue = 7500000, rebirths = 3 },
	drift = { cost = 3.5e+10, minValue = 9000000, rebirths = 3 },
	storm = { cost = 6e+10, minValue = 10500000, rebirths = 3 },
	rush = { cost = 1e+11, minValue = 12000000, rebirths = 3 },
	colosseum = { cost = 1.6e+11, minValue = 14000000, rebirths = 3 },
}

EconomyConfig.SellFraction = 0.35
EconomyConfig.DiscoverBonusMult = 3 -- v25: a first-time catch pays 3x the car's value (jackpot feel)
EconomyConfig.IndexTierBonus = 0.05
EconomyConfig.IndexFullBonus = 0.10
EconomyConfig.PityThreshold = 25 -- counted per throw (v27: one car per throw)
EconomyConfig.MaxLuckShift = 0.15 -- all luck sources together
-- v28 roll (CarConfig.RollParts): car rarity = the average rarity of the thrown parts, capped by how many parts went in
EconomyConfig.TierMinParts = { Common = 1, Uncommon = 1, Rare = 3, Epic = 5, Legendary = 8, Mythic = 12 }
-- +-1 tier noise after the average: down with `down`, up with min(upMax, up * luck) (luck = Shop.LuckMult, >= 1)
EconomyConfig.RollNoise = { down = 0.08, up = 0.65, upMax = 0.9 } -- v28 tuned (econ_sim): the owner draft was 0.08 / 0.08 / 0.25

EconomyConfig.ThrowCooldown = 0.8
EconomyConfig.MaxBatch = 500 -- parts per throw: THROW puts in every banked part (rarest first) up to this; one car comes out
EconomyConfig.MergeMaxLevel = 3 -- duplicates level a car up to this; beyond needs upgrades
EconomyConfig.ThrowAnimTime = 5.2
EconomyConfig.ThrowMaxDistance = 45
EconomyConfig.BaseActionDistance = 100
EconomyConfig.PickupRadius = 7
EconomyConfig.PickupCheckInterval = 0.15
EconomyConfig.SpawnProtection = 2.5
EconomyConfig.HitCooldown = 1.0
EconomyConfig.TrafficTickRate = 1 / 30
EconomyConfig.AutosaveInterval = 60
EconomyConfig.TeleportCooldown = 4
EconomyConfig.ActionCooldown = 0.12

-- v31 server events (EventService): one at a time, a new one every `every` s (start to start) lasting `duration` s.
-- Replicated as Workspace attributes EventId / EventEnds (server time): banner + timer for everyone, late joiners too.
--   parts3: ordinary NEW pickups count x3 (within the backpack limit); heavy loot and hot drops are not multiplied
--   luck2:  the normal throw luck parameter x2 (wider +1 tier step, no rarity guarantee)
--   slow:   normal traffic runs at `factor` speed (TrafficMath traffic clock); bosses, falling cars, the ship do not
-- Nothing stacks, nothing already carried is recounted; Hot Drop and paid boosts are unchanged.
EconomyConfig.Events = {
	every = 8 * 60, duration = 3 * 60, firstDelay = 3 * 60, -- v35: more often, the first one sooner
	order = { "parts3", "luck2", "slow" },
	list = {
		parts3 = { name = "x3 PARTS", desc = "New pickups count x3!", kind = "parts", mult = 3 },
		luck2 = { name = "x2 LUCK", desc = "Throw luck x2!", kind = "luck", mult = 2 },
		slow = { name = "SLOW TRAFFIC", desc = "Traffic at half speed!", kind = "traffic", factor = 0.5 },
	},
}

return EconomyConfig
