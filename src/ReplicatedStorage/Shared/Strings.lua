local Strings = {}

local en = {
	hud_money = "Money", hud_income = "Income", hud_zone = "District", hud_carry = "Backpack",
	zone_plaza = "Safe Plaza", zone_city = "City", zone_highway = "Highway",
	zone_industrial = "Industrial", zone_neon = "Night", zone_scrapyard = "Scrapyard Arena",
	zone_docks = "Docks", zone_desert = "Desert", zone_bridge = "Bridges", zone_airport = "Airport", zone_canyon = "Canyon Arena",
	zone_circuit = "Circuit", zone_drift = "Drift", zone_storm = "Storm", zone_rush = "Rush Hour", zone_colosseum = "Colosseum",
	part_bolts = "Bolts", part_tire = "Tire", part_engine = "Engine", part_turbo = "Turbo", part_core = "Energy Core", part_plugs = "Spark Plugs", part_filter = "Air Filter", part_gearbox = "Gearbox", part_intercooler = "Intercooler", part_chip = "Quantum Chip",
	part_brake_kit = "Brake Kit", part_radiator = "Radiator", part_nitro_tank = "Nitro Tank", part_v12_block = "V12 Block", part_quantum_core = "Quantum Core", part_plasma_turbine = "Plasma Turbine",
	rarity_Common = "Common", rarity_Uncommon = "Uncommon", rarity_Rare = "Rare", rarity_Epic = "Epic", rarity_Legendary = "Legendary", rarity_Mythic = "Mythic",
	btn_throw = "THROW!", btn_garage = "GARAGE", btn_zones = "TELEPORT", btn_index = "CARS", btn_close = "X",
	btn_teleport = "TELEPORT", btn_go = "GO!", btn_continue = "CONTINUE", tp_title = "TELEPORT", tp_home = "MY GARAGE",
	tp_home_desc = "Safe zone. Bank loot, throw parts.", tp_walk = "Carrying loot? Run it home on foot!",
	hud_risky = "RISKY LOOT %d / %d", wrecked = "WRECKED!", wrecked_lost = "LOST: %s", wrecked_safe = "Cars, money and banked parts are safe",
	wrecked_back = "Back in %d...",
	btn_place = "PARK", btn_remove = "REMOVE", btn_upgrade = "UPGRADE", btn_unlock = "UNLOCK", btn_max = "MAX",
	btn_buyslot = "+ BAY", btn_sell = "SELL", btn_sure = "SURE?", btn_autopark = "PARK BEST",
	throw_none = "No parts yet",
	throw_pity = "Epic+ guaranteed in %d throws (5+ parts)", throw_pity_now = "Next throw (5+ parts): Epic+ guaranteed!",
	garage_title = "MY GARAGE", garage_slots = "Parking", garage_cars = "My Cars",
	garage_empty = "No cars yet. Grab parts in the city and throw them on your trap!",
	car_level = "Lv %d", car_income = "+%s/s", car_parked = "Bay %d", car_stored = "Storage",
	reveal_new = "NEW CAR!", reveal_got = "YOU GOT", reveal_first = "FIRST DISCOVERY  +$%s",
	reveal_placed = "Parked in bay %d", reveal_stored = "Garage full - sent to storage", reveal_pity = "Lucky guarantee!",
	index_title = "CAR COLLECTION", index_found = "%d / %d discovered", index_bonus = "Income bonus x%s",
	index_hint = "Complete a rarity row: +5% income. Complete all: +10% more.", index_unknown = "???",
	zones_title = "City Map", zones_open = "Unlocked", zones_locked = "Locked", zones_need_prev = "Unlock previous first",
	zones_cost = "Price", zones_value = "Collection value", zones_done = "Every district is open. You rule the streets!",
	zone_desc_city = "Calm streets. Bolts and tires.", zone_desc_highway = "Fast lanes. Tires, engines, turbos.",
	zone_desc_industrial = "Heavy trucks. Engines and turbos.", zone_desc_neon = "Night racers. Turbos and cores.",
	zone_desc_scrapyard = "BOSS: Crusher the monster truck. Throw parts to scare it!",
	zone_desc_docks = "Freight trains cross the docks. Watch the lights!", zone_desc_desert = "Three-lane highway + sandstorms.",
	zone_desc_bridge = "Narrow bridges over a deep river. Don't fall!", zone_desc_airport = "Taxiing jets. Stay out of the blast!",
	zone_desc_canyon = "BOSS: Juggernaut. Faster, wider, angrier.",
	zone_desc_circuit = "Race cars at 110 studs/s. Gears drop here.", zone_desc_drift = "Cars weave between lanes. Gears drop.",
	zone_desc_storm = "Night storm, low visibility. Gears drop.", zone_desc_rush = "Everything, everywhere, all at once.",
	zone_desc_colosseum = "FINAL BOSS: Titan. Jackpot gear loot.",
	n_needRebirth = "Needs %d rebirth(s) first.", n_gearDrop = "GEAR DROP: %s!",
	n_nothingToThrow = "Nothing to throw!", n_bossStunned = "Direct hit! One more to scare it off!", n_bossScared = "Boss knocked out! Reward: %s",
	n_rebirthNotYet = "Not ready to rebirth yet.", n_reborn = "REBIRTH %d! +%d tokens, income bonus up!", n_noTokens = "Not enough rebirth tokens.",
	n_skinOn = "Garage skin: %s", btn_rebirth = "REBIRTH", rebirth_title = "REBIRTH", rebirth_go = "REBIRTH NOW",
	rebirth_need = "Unlock %s and have $%s", rebirth_lose = "You lose: money, cars, parts, jobs (gears are kept)",
	rebirth_keep = "You keep: districts, garage levels and bays, Golden Magnat GT, index, skins, Pit Stop upgrades, platform level, passes, tokens",
	rebirth_gain = "You get: +100%% income per rebirth (now x%s) and rebirth tokens", rebirth_tokens = "TOKENS: %d", rebirth_shop = "TOKEN SHOP",
	skin_equip = "EQUIP", skin_on = "ON", skin_bonus = "+%d%% income",
	boss_throw = "THROW TO SURVIVE", boss_hint = "2 PARTS → 30s STUN", boss_empty = "NEED 2 PARTS", boss_fleeing = "Boss is fleeing!",
	boss_asleep = "BOSS IS SLEEPING", boss_sleep_tag = "SLEEPING · %ds", boss_wake = "WAKING UP · %ds", boss_dash = "DASH INCOMING!",
	n_bossNeedParts = "Need 2 parts to throw!", n_bossAsleep = "It's already asleep!", n_bossSleep = "Direct hit! The boss sleeps for %ds",
	n_bossDazed = "It smashed into the wall! Dazed!",
	n_noPart = "No parts to throw - grab some in the City first.", n_trapBusy = "The trap is busy - one moment.",
	n_tooFar = "Get closer to your garage.", n_storageFull = "Car storage is full. Sell some cars.",
	n_dataFail = "Your data failed to load. Progress will NOT be saved this session.",
	n_studioNoSave = "Studio test without API access: progress is not saved.",
	n_carryFull = "Backpack full! Head back to the plaza.", n_picked = "+1 %s",
	n_banked = "Loot secured!", n_lost = "WRECKED! Lost %d carried part(s).", n_carryWalk = "You carry loot - run it home on foot!",
	n_tpWait = "Teleport recharging...", n_teleported = "Whoosh!",
	n_hit = "Ouch! Watch the traffic!", n_zoneLocked = "This district is locked.",
	n_zoneUnlocked = "District unlocked: %s!", n_upgraded = "Upgraded to level %d!",
	n_slotBought = "Parking bay %d unlocked!", n_noMoney = "Not enough money.",
	n_maxLevel = "Already max level.", n_slow = "Too fast - slow down.", n_busy = "Please wait...",
	n_starter = "Here's a free bolt to get you going!", n_noBase = "No garage assigned.", n_stale = "Out of date - try again.",
	n_needPrev = "Unlock the previous district first.", n_needValue = "Collection value too low.",
	n_full = "Server is full.", n_moved = "Car moved.", n_removed = "Car unparked.",
	n_sold = "Sold %s for $%s", n_soldMany = "Sold %d cars for $%s", n_riskOn = "RISK x%s - cross %s to cash in!", n_tutDone = "Tutorial complete! +$%s", n_dailyClaimed = "Day %d reward: +$%s and parts!", n_chestClaimed = "%d-minute chest: +$%s and parts!", n_tradeBusy = "That player is busy right now.", n_tradeSent = "Trade request sent to %s", n_tradeDeclined = "%s declined the trade.", n_tradeInvalid = "You don't have that to offer.", n_tradeUphill = "You can't give items to a player with more rebirths.", n_exclusiveKeep = "This car is yours forever - it can't be sold.", n_autoParked = "Best cars parked!",
	n_needFloor = "Buy the next level first (▲ in your garage).", n_fillFloor = "Buy all bays on this level first.", n_floorBuilt = "Level %d built!",
	n_trapUp = "PLATFORM Lv %d! Luck x%s", n_perkBought = "%s upgraded to Lv %d!", n_donateThanks = "Thank you! %s is yours!", n_donateOff = "This item is not available right now.",
	n_hotDropMine = "HOT DROP! +%d %s - now run home!", n_contractDone = "Job done! +$%s", n_contractsDone = "%d jobs done! +$%s", n_modelReport = "[Studio] 3D models: %d map models, %d real cars, %d missing",
	n_contractReady = "Job done! Reach the safe zone to get paid.", n_claimInPlaza = "Claim jobs in the safe zone", n_seeTony = "Walk up to Big Tony first.",
	n_gearBought = "Bought %s!", n_gearApplied = "%s on! %s", n_gearExpired = "%s ran out.", n_noStock = "%s is sold out - new gears soon!",
	n_gearNearTony = "Walk up to Big Tony to buy gears.", n_tuneRefund = "Tuning is now GEARS: refunded $%s + a free gear!",
	n_gearWelcome = "NEW: Gears at Big Tony! Here's a free Cash Turbo.",
	n_multiRefund = "Multi Catch is gone - every THROW now makes one car from all your parts. Refunded $%s!",
	n_gearInTrade = "That car is in a trade", n_gearMax = "You can hold at most 5 of each gear", gears_ownMax = "You own: %d/%d",
	gears_title = "BIG TONY'S GEARS", gears_hint = "Gears boost one car for a while. Buy here, then APPLY them to any car you own.",
	gears_far = "Walk up to Big Tony on the plaza to buy gears.", gears_restock = "NEW GEARS IN %s", gears_minutes = "%d MIN", gears_aura = "Aura",
	gears_buy = "BUY", gears_soldout = "SOLD OUT", gears_soldoutBtn = "SOLD OUT", gears_soldoutToast = "Sold out - new gears soon!",
	gears_noMoney = "Not enough money.", gears_stock = "In stock: %d", gears_own = "You own: %d", gears_oneCar = "Boosts this car",
	gears_whileParked = "Works while parked", gears_apply = "APPLY", gears_replace = "REPLACE", gears_buyFirst = "Buy this gear first.",
	gears_noGear = "No gear", gears_replaceTitle = "REPLACE GEAR?", gears_replaceBody = "<b>%s</b> still runs for %s.\nReplace it with <b>%s</b>?",
	gears_replaceOk = "REPLACE", gears_storage = "park it to work", gears_noneOwned = "You have no gears yet. Buy gears at Big Tony on the plaza.",
	gears_goTony = "BIG TONY'S GEARS", gears_now = "Now:", gears_pickCar = "APPLY %s", gears_pickGear = "GEAR FOR %s", gears_board = "GEARS",
	gears_btn = "GEAR", gears_none = "none",
	jobs_title = "JOBS", jobs_claim = "CLAIM", jobs_claimAll = "CLAIM ALL", jobs_working = "IN PROGRESS", jobs_goSafe = "CLAIM IN SAFE ZONE", jobs_reward = "Reward:",
	jobs_hint = "Finish jobs on the road - rewards are claimed automatically in the safe zone.", jobs_none = "No jobs right now - new ones arrive soon.",
	jobs_ready = "READY - paid in the safe zone", jobs_hud = "JOBS - paid in the safe zone", btn_jobs = "JOBS",
	shop_tab_perks = "UPGRADES", shop_tab_garage = "GARAGE", map_tony = "BIG TONY",
	n_banked2 = "Banked %d parts (+%d combo bonus, x%s) +$%s",
	n_sandboxNoBuy = "Owner test mode is on: turn off INFINITE MONEY and NEWBIE MODE to buy.",
	n_ownerOn = "%s ON", n_ownerOff = "%s OFF", n_ownerBusy = "Wait for the throw to finish.",
	n_ownerSandboxOn = "Test mode: nothing you do now is saved. Your real save is safe.",
	n_ownerSandboxOff = "Test mode off: your real save is back.",
	shop_title = "PIT STOP", shop_buy = "BUY", shop_max = "MAX", shop_lv = "Lv %d/%d",
	donate_title = "GOLDEN MAGNATE", donate_boost = "BOOSTS", donate_pack = "PACKS", donate_pass = "PASSES", donate_owned = "OWNED",
	contracts_title = "JOBS", combo = "COMBO x%s", combo_hint = "Run home to bank!", speed_bonus = "Speed bonus: %ds",
	hot_drop = "HOT DROP", hot_drop_in = "Hot Drop incoming: %s in %ds", hot_drop_taken = "%s grabbed the Hot Drop!",
	hot_drop_called = "%s called a Hot Drop!", airbag = "AIRBAG SAVED YOU!", map_base = "MY GARAGE", map_shop = "PIT STOP",
	map_donate = "MAGNATE", map_contracts = "JOB BOARD", btn_magnate = "SHOP",
	c_bank_part = "Bring home %d %s from %s", c_combo = "Bank a run with combo x%s", c_speed = "Bank a run within %ds",
	c_throw = "Throw %d parts into the trap", c_bank_rarity = "Bring home %d %s parts", c_catch_rarity = "Catch a %s car or better", c_road = "Grab %d road crates", c_hotdrop = "Grab a Hot Drop",
	lb_title = "TOP INCOME / SEC", free_garage = "FREE GARAGE", garage_of = "%s's Garage",
	locked_sign = "LOCKED", income_sign = "INCOME",
}

Strings.Tables = { en = en }
Strings.Lang = "en"

function Strings.SetLocale()
	Strings.Lang = "en"
end

function Strings.T(key, ...)
	local s = en[key] or key
	if select("#", ...) > 0 then
		local ok, res = pcall(string.format, s, ...)
		if ok then
			return res
		end
	end
	return s
end

return Strings
