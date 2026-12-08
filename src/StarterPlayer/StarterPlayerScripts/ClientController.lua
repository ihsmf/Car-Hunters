local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Strings = require(Shared:WaitForChild("Strings"))
local MapConfig = require(Shared:WaitForChild("MapConfig"))
local BaseLayout = require(Shared:WaitForChild("BaseLayout"))
local Util = require(Shared:WaitForChild("Util"))

local Client = script.Parent:WaitForChild("Client")
local Store = require(Client:WaitForChild("StateStore"))
local UI = require(Client:WaitForChild("UI"))
local TrafficRenderer = require(Client:WaitForChild("TrafficRenderer"))
local TrapFx = require(Client:WaitForChild("TrapFx"))
local WorldFx = require(Client:WaitForChild("WorldFx"))
local Guidance = require(Client:WaitForChild("Guidance"))
local CineFx = require(Client:WaitForChild("CineFx"))
local DeathFx = require(Client:WaitForChild("DeathFx"))
local SpeedLanes = require(Client:WaitForChild("SpeedLanes"))
local UIExtra = require(Client:WaitForChild("UIExtra"))
local Markers = require(Client:WaitForChild("Markers"))
local ClientFx = require(Client:WaitForChild("ClientFx"))
local GaragePrompts = require(Client:WaitForChild("GaragePrompts"))
local GarageView = require(Client:WaitForChild("GarageView"))
local GearFx = require(Client:WaitForChild("GearFx"))
local ZoneFx = require(Client:WaitForChild("ZoneFx"))
local BossFx = require(Client:WaitForChild("BossFx"))
local Settings = require(Client:WaitForChild("Settings"))
local Backpack = require(Client:WaitForChild("Backpack"))
local IntroFx = require(Client:WaitForChild("IntroFx"))
local Checkpoint = require(Client:WaitForChild("Checkpoint"))
local Tutorial = require(Client:WaitForChild("Tutorial"))
local JoinFlow = require(Client:WaitForChild("JoinFlow"))
local PhotoMode = require(Client:WaitForChild("PhotoMode"))
local Rewards = require(Client:WaitForChild("Rewards"))
local Trade = require(Client:WaitForChild("Trade"))
local CarPreload = require(Client:WaitForChild("CarPreload"))
local TrapVisuals = require(Client:WaitForChild("TrapVisuals"))
local OwnerTools = require(Client:WaitForChild("OwnerTools"))

local player = Players.LocalPlayer
-- keep the camera close: no flying out over the map edge
player.CameraMaxZoomDistance = 45
player.CameraMinZoomDistance = 6
Strings.SetLocale(player.LocaleId)

-- v27 one-button THROW: the screen fades to black at once and the void cinematic (TrapFx) picks up from the black
-- frame. The hold (one UI.SetCinematic count) ends when TrapFx takes over, when the server refuses the throw (its
-- notify), when the player is wrecked, or after 3 s without an answer
local throwHold -- token of the running hold, nil when none
local THROW_REFUSED = { trapBusy = true, tooFar = true, noPart = true, noBase = true }
local function releaseThrowHold(fadeBack)
	if not throwHold then
		return
	end
	throwHold = nil
	if fadeBack then
		CineFx.Darken(0, 0.3)
		CineFx.Letterbox(false, 0.3)
	end
	UI.SetCinematic(false)
end

local actions = {
	Throw = function()
		if throwHold or TrapFx.IsBusy() or UI.IsCinematic() then
			return
		end
		local token = {}
		throwHold = token
		UI.SetCinematic(true)
		CineFx.Letterbox(true, 0.3)
		CineFx.Darken(1, 0.3)
		Net.Get("Throw"):FireServer()
		task.delay(3, function()
			if throwHold == token then
				releaseThrowHold(true)
			end
		end)
	end,
	Place = function(uid, slot) Net.Get("PlaceCar"):FireServer(uid, slot) end,
	Remove = function(uid) Net.Get("RemoveCar"):FireServer(uid) end,
	Upgrade = function(uid, level) Net.Get("UpgradeCar"):FireServer(uid, level) end,
	BuySlot = function(count) Net.Get("BuySlot"):FireServer(count) end,
	BuyFloor = function(floors) Net.Get("BuyFloor"):FireServer(floors) end,
	Unlock = function(zoneId) Net.Get("UnlockZone"):FireServer(zoneId) end,
	Sell = function(uid) Net.Get("SellCar"):FireServer(uid) end,
	SellMany = function(uids) Net.Get("SellCars"):FireServer(uids) end,
	AutoPark = function() Net.Get("AutoPark"):FireServer() end,
	BuyPerk = function(id) Net.Get("BuyPerk"):FireServer(id) end,
	Donate = function(id) Net.Get("Donate"):FireServer(id) end,
	Claim = function(id) Net.Get("ClaimContract"):FireServer(id) end,
	BuyGear = function(id) Net.Get("BuyGear"):FireServer(id) end,
	ApplyGear = function(carUid, id) Net.Get("ApplyGear"):FireServer(carUid, id) end,
	Rebirth = function() Net.Get("Rebirth"):FireServer() end,
	SetSkin = function(id) Net.Get("SetSkin"):FireServer(id) end,
	TokenPerk = function(id) Net.Get("TokenPerk"):FireServer(id) end,
	UpgradeTrap = function() Net.Get("UpgradeTrap"):FireServer() end,
	Teleport = function(dest)
		Net.Get("Teleport"):FireServer(dest)
		if Store.CarriedTotal() > 0 or player:GetAttribute("Heavy") then
			return -- the server refuses every teleport while carrying (loot goes home on foot) and says why: no whoosh
		end
		UI.Sfx("whoosh")
		CineFx.Flash(Color3.fromRGB(46, 168, 255), 0.2, 0.5)
		CineFx.Zoom(95, 0.12)
		task.delay(0.15, function() CineFx.Zoom(70, 0.4) end)
	end,
}

UI.Init(Store, actions)
CineFx.Init(UI.Gui())
Net.Get("StateUpdate").OnClientEvent:Connect(function(state) Store.Set(state) end)
Net.Get("MoneySync").OnClientEvent:Connect(function(m, inc, val) Store.SetMoney(m, inc, val) end)
IntroFx.Start(UI, CineFx)
Tutorial.Start(UI, CineFx, Guidance)
JoinFlow.Start(UI, CineFx, IntroFx, Tutorial)
TrapFx.SetSfx(UI.Sfx)
TrapFx.SetReveal(UI.ShowReveal, UI.HideReveal)
TrapFx.SetCinematic(UI.SetCinematic)
require(Client:WaitForChild("Perf")).Start() -- adaptive quality (HIGH/MED/LOW) + exhaust LOD
WorldFx.Start(Store)
task.defer(TrafficRenderer.Start)
Guidance.Start()
SpeedLanes.Start(function()
	return Store.State and Store.State.walkSpeed or MapConfig.WalkSpeed
end)
UIExtra.Init(UI)
GarageView.Start(UI, CineFx) -- v30 garage menu mode (HUD GARAGE button + terminal prompt)
ZoneFx.Start()
BossFx.Start(UI, CineFx)
require(Client:WaitForChild("FallFx")).Start(UI) -- highway: cars falling from the sky
require(Client:WaitForChild("DocksFx")).Start(UI) -- docks: vault gate timer, ship crossing, heavy-loot DROP
require(Client:WaitForChild("EventFx")).Start(UI) -- server events banner (x3 Parts / x2 Luck / Slow Traffic)
require(Client:WaitForChild("Hazards")).Start() -- v31 district telegraphs: boom gates + walk lights, turn signals, last-car flags
Checkpoint.Start(UI, CineFx)
Rewards.Start(UI)
local cameraRow = Settings.Start(UI)
OwnerTools.Start(UI, Tutorial) -- owner only: HIDE ALL UI (eye button / H), tutorial reset on a sandbox swap
require(Client:WaitForChild("StudioTest")).Start() -- Studio + owner only: Alt+1..8 test triggers
Trade.Start(UI)
Backpack.Start(UI)
PhotoMode.Start(UI, CineFx, cameraRow)
ClientFx.Init(UI)
Markers.Start(UI.Kit(), UIExtra)
GaragePrompts.Start(UI.Kit(), CineFx)
GearFx.Start() -- auras + countdown tags on cars with a running gear
TrapVisuals.Start(UI, Store, CineFx)
UI.Refresh()

Net.Get("HotDrop").OnClientEvent:Connect(function(info) UIExtra.OnHotDrop(info) end)
Net.Get("PickupFx").OnClientEvent:Connect(function(info) ClientFx.Pickup(info) end)
Net.Get("BankFx").OnClientEvent:Connect(function(info) ClientFx.Bank(info) end)
Net.Get("DonateFx").OnClientEvent:Connect(function(buyer, key) ClientFx.Donate(buyer, key) end)

Net.Get("Notify").OnClientEvent:Connect(function(payload)
	if payload and (payload.key == "lost" or payload.key == "picked" or payload.key == "banked2" or payload.key == "banked") then
		return -- shown by the WRECKED screen
	end
	if payload and THROW_REFUSED[payload.key] then
		releaseThrowHold(true) -- the throw was refused: fade back in
	end
	UI.Notify(payload)
end)
local deathHeld = false
Net.Get("HitFx").OnClientEvent:Connect(function(dir, kind)
	if kind == "airbag" then
		ClientFx.Airbag(dir or Vector3.new(1, 0, 0))
		return
	end
	local lost = Store.State and Util.CopyTable(Store.State.carried) or {}
	GarageView.Close("death") -- before anything else touches the camera
	TrapFx.Abort()
	UI.CloseOverlays() -- first: a live trade marks itself to reopen, so closing its panel does not cancel it
	UI.TogglePanel(nil)
	UI.HideReveal()
	if not deathHeld then -- the WRECKED screen hides the HUD like any cinematic; released on respawn
		deathHeld = true
		UI.SetCinematic(true)
	end
	if throwHold then
		CineFx.Darken(0, 0.2) -- the THROW fade must not hide the wreck (DeathFx keeps the letterbox)
		releaseThrowHold(false)
	end
	DeathFx.Play(dir or Vector3.new(1, 0, 0), lost, UI.Sfx)
end)
Net.Get("ThrowResult").OnClientEvent:Connect(function(res)
	local idx = Store.State and Store.State.baseIndex
	if res and res.typeId then
		CarPreload.Ensure({ res.typeId }) -- top priority: ready long before the blackout reveal
	end
	TrapFx.Play(res, idx) -- takes its own cinematic count first, so releasing the THROW hold shows no HUD flicker
	releaseThrowHold(false)
end)
player.CharacterAdded:Connect(function()
	GarageView.Close("respawn")
	DeathFx.Recover()
	if deathHeld then
		deathHeld = false
		UI.SetCinematic(false)
	end
end)

task.spawn(function()
	while true do
		task.wait(0.2)
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local st = Store.State
		if hrp then
			UI.SetZoneName(MapConfig.ZoneAt(hrp.Position.Z))
			local near = false
			if st and st.baseIndex then
				local trap = BaseLayout.ToWorld(st.baseIndex, BaseLayout.TrapLocal)
				near = Vector3.new(hrp.Position.X - trap.X, 0, hrp.Position.Z - trap.Z).Magnitude <= BaseLayout.ThrowShowRadius
			end
			UI.SetNearTrap(near and not CineFx.IsScripted())
		end
	end
end)
