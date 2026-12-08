-- Owner-only test toggles (Settings > OWNER). Every request is re-checked here: owner only (Shared/Owner), known
-- flag, boolean value, rate limited, session ready. Flags live on the session (s.owner), never in the profile.
--   god     GOD MODE: traffic / bosses / rivers never wreck you (TrafficService checks s.owner.god). Progress saves.
--   money   INFINITE MONEY: sandbox, money kept at EconomyConfig.MaxMoney
--   newbie  NEWBIE MODE: sandbox on a brand-new profile (tutorial from step 1, empty garage, starting money)
-- Sandbox: entering snapshots the real profile (deep copy) into s.sandbox.real and swaps s.data for a throw-away
-- copy. DataService saves s.sandbox.real whenever a sandbox is on (autosave, leave, BindToClose, receipts), Robux
-- receipts are credited to it (DonateService), the world leaderboard gets the real collection (LeaderboardService),
-- trades are refused (TradeService). Money and newbie share ONE sandbox:
--   * first one on: loot carried right now is banked into the real profile, then the snapshot is taken
--   * newbie on  -> s.data = fresh new profile (money on top if INFINITE MONEY is on)
--   * newbie off while money stays on -> s.data = a fresh copy of the real profile (still infinite money)
--   * money off while newbie stays on -> the newbie keeps playing with the money it had before the top-up
--   * both off   -> s.data = the real profile exactly as snapshotted (plus receipts credited meanwhile)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Util = require(Shared:WaitForChild("Util"))
local Net = require(Shared:WaitForChild("Net"))
local EconomyConfig = require(Shared:WaitForChild("EconomyConfig"))
local Owner = require(Shared:WaitForChild("Owner"))

local OwnerService = {}
local S

local NAMES = { god = "GOD MODE", money = "INFINITE MONEY", newbie = "NEWBIE MODE" }

function OwnerService.Init(hub)
	S = hub
end

-- the sandbox's fresh data for the current flags (real = the real profile)
local function sandboxData(s, real)
	local d
	if s.owner.newbie then
		d = S.Data.NewProfile(true)
		d.settings = Util.CopyTable(real.settings or d.settings) -- volumes stay the player's own
	else
		d = Util.CopyTable(real)
	end
	return d
end

-- the world after the profile was swapped: cars on the plot, floors / skin / platform, income, jobs, walk speed, HUD
local function rebuild(player, s)
	s.hidden = {}
	s.carried = {}
	s.carriedZones = {}
	s.run = { picked = 0, mult = 1 }
	s.lastLost = nil
	s.boostSig = nil
	S.Income.Recalc(player)
	S.Contracts.Fill(s)
	S.Base.RefreshAll(player)
	S.Shop.ApplyCharacter(player)
	S.Data.Push(player)
end

local function enterSandbox(player, s)
	-- loot in the backpack right now is real: bank it into the real profile (plain, no combo bonus) before the snapshot
	local d = s.data
	for id, n in pairs(s.carried) do
		if n > 0 then
			d.parts[id] = (d.parts[id] or 0) + n
		end
	end
	s.carried = {}
	S.Data.PlayTime(s) -- fold the running playtime into the real profile
	s.sandbox = {
		-- deep copy: code that still holds the old s.data table (a yield in flight) can never change the snapshot.
		-- Only DonateService (receipts), DataService (saveCount, settings) write to it while the sandbox runs
		real = Util.CopyTable(d),
		since = os.clock(),
		realCollection = s.collectionValue or 0,
		refIncome = S.Income.RefIncome(s),
	}
	s.data = sandboxData(s, s.sandbox.real)
	s.sandbox.moneyBefore = s.data.money
	s.playMark = os.clock()
	S.Trade.Cancel(player)
end

local function exitSandbox(player, s)
	local sb = s.sandbox
	local real = sb.real
	local sec = S.Data.SandboxPlay(s, real)
	if sec then
		real.play.sec = sec
	end
	s.sandbox = nil
	s.data = real
	s.playMark = os.clock()
	S.Trade.Cancel(player)
	-- a game pass bought before / during the session (golden car) is granted on the real profile again
	task.spawn(function()
		pcall(S.Donate.RefreshPasses, player)
	end)
end

local function topUp(s)
	if s.sandbox and s.owner and s.owner.money and s.data ~= s.sandbox.real and s.data.money < EconomyConfig.MaxMoney then
		s.data.money = EconomyConfig.MaxMoney
		return true
	end
	return false
end

function OwnerService.Toggle(player, key, on)
	if not Owner.Is(player) then
		return -- not the owner: silently ignored (the client never shows the section)
	end
	if type(key) ~= "string" or not Owner.Flags[key] or type(on) ~= "boolean" then
		return
	end
	local s = S.Data.Get(player)
	if not s or not s.ready or not s.data or not S.Data.RateLimit(player, "owner", 0.4) then
		return
	end
	s.owner = s.owner or { god = false, money = false, newbie = false }
	if s.owner[key] == on then
		S.Data.Push(player) -- already so: just re-sync the switch
		return
	end
	if key == "god" then
		s.owner.god = on
		player:SetAttribute("OwnerGod", on or nil) -- client: stop reporting traffic hits
		S.Data.Notify(player, on and "ownerOn" or "ownerOff", { NAMES[key] }, on and "good" or "info")
		S.Data.Push(player)
		return
	end
	if s.busy then
		S.Data.Notify(player, "ownerBusy", nil, "warn") -- a throw holds s.data until it lands
		S.Data.Push(player)
		return
	end
	local wasSandbox = s.sandbox ~= nil
	s.owner[key] = on
	local wantSandbox = s.owner.money or s.owner.newbie
	if wantSandbox and not wasSandbox then
		enterSandbox(player, s)
		S.Data.Notify(player, "ownerSandboxOn", nil, "warn")
	elseif not wantSandbox and wasSandbox then
		exitSandbox(player, s)
		S.Data.Notify(player, "ownerSandboxOff", nil, "good")
	elseif key == "newbie" then
		-- newbie switched inside a running sandbox (money stays on): a fresh newbie / a fresh copy of the real profile
		s.data = sandboxData(s, s.sandbox.real)
		s.sandbox.moneyBefore = s.data.money
		s.playMark = os.clock()
	elseif key == "money" and on then
		s.sandbox.moneyBefore = s.data.money
	elseif key == "money" and not on then
		s.data.money = math.min(s.sandbox.moneyBefore or 0, EconomyConfig.MaxMoney) -- the newbie's own money again
	end
	topUp(s)
	S.Data.Notify(player, on and "ownerOn" or "ownerOff", { NAMES[key] }, on and "good" or "info")
	rebuild(player, s)
end

-- Studio-only test triggers (Alt+1..4 in StudioTest.lua): never run in a live server
OwnerService.Tests = {
	bosssleep = function(p)
		S.Boss.Throw(p, true)
	end,
	fall = function(p)
		S.Falling.Force(p)
	end,
	gate = function()
		S.Docks.Test()
	end,
	event = function()
		S.Events.ForceNext()
	end,
	barrier = function() -- v31: industrial boom gate drops in 2.5 s
		require(Shared:WaitForChild("TrafficMath")).TestBarrier(2.5)
	end,
	gust = function() -- v31: desert wind gust in 3.5 s (full warning first)
		require(Shared:WaitForChild("TrafficMath")).TestGust(3.5)
	end,
	bridge = function() -- v31: the south drawbridge leaf starts to blink in 1 s, then clears and lifts
		require(Shared:WaitForChild("TrafficMath")).TestBridge(1)
	end,
	drift = function() -- v31: every inner drift-lane car with a clear outer lane drifts in 2.5 s (arc from +0.5 s)
		require(Shared:WaitForChild("TrafficMath")).TestDrift(2.5)
	end,
	tug = function() -- v31: the airport baggage tug reaches the middle crossing in 4 s
		require(Shared:WaitForChild("TrafficMath")).TestTug(4)
	end,
	flood = function() -- v31: the storm lowlands start to flood (WARN) in 1 s
		require(Shared:WaitForChild("TrafficMath")).TestFlood(1)
	end,
	rushfall = function(p) -- v31: a falling car on the Rush drop yard near the player
		S.Falling.ForceRush(p)
	end,
}
function OwnerService.StudioTest(player, key, arg)
	if not RunService:IsStudio() or not Owner.Is(player) or type(key) ~= "string" then
		return
	end
	local h = OwnerService.Tests[key]
	if h and S.Data.RateLimit(player, "studioTest", 0.5) then
		h(player, arg)
	end
end

function OwnerService.Start()
	-- (the OwnerToggle remote is wired in ServerBootstrap)
	-- INFINITE MONEY: keep the sandbox topped up (spending is refilled within a second)
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in ipairs(Players:GetPlayers()) do
				local s = S.Data.Get(player)
				if s and s.ready and topUp(s) then
					Net.Get("MoneySync"):FireClient(player, s.data.money, s.income, s.collectionValue)
				end
			end
		end
	end)
end

return OwnerService
