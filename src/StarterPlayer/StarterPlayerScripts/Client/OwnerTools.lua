-- Owner-only client tools (Settings > OWNER). Only the owner (Shared/Owner) gets any of this; the server re-checks
-- the owner on every owner remote (OwnerService), the client only shows / hides the section.
--   * HIDE ALL UI: purely local. Every ScreenGui of the game is switched off (Enabled = false, the previous value is
--     restored), plus the Roblox player list / chat / backpack / health / emotes. The letterbox bars (CineBars) stay
--     on while a cinematic runs (UI.IsCinematic), so the THROW / WRECKED / PhotoMode screens keep working; the
--     cinematic count (UI.SetCinematic) is never touched. A small faint eye button (bottom-right, the only thing left
--     on screen) or the H key brings the UI back.
--   * the server toggles (GOD MODE / INFINITE MONEY / NEWBIE MODE) go through OwnerTools.Request; when the sandbox
--     profile is swapped the client tutorial forgets its cached progress (Tutorial.Reset).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Owner = require(Shared:WaitForChild("Owner"))

local OwnerTools = {}
OwnerTools.Changed = Instance.new("BindableEvent") -- local switch changed (HIDE ALL UI)

local UI, Tutorial
local hidden = false
local prev = {} -- ScreenGui -> Enabled before hiding
local corePrev = {}
local eyeGui
local conns = {}
local started = false

local CORE = { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Chat, Enum.CoreGuiType.Backpack, Enum.CoreGuiType.Health, Enum.CoreGuiType.EmotesMenu }
local CINE_GUI = "CineBars" -- CineFx letterbox: kept while a cinematic runs
local MAIN_GUI = "MainUI" -- holds the throw vignette, titles and the reveal card: shown while a cinematic runs (UI.SetCinematic
-- already hides the HUD and notifications then), so a THROW / WRECKED never waits behind a hidden screen

function OwnerTools.IsOwner()
	return Owner.Is(Players.LocalPlayer)
end

function OwnerTools.IsHidden()
	return hidden
end

local function playerGui()
	return Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
end

local function hideGui(g)
	if g == eyeGui or not g:IsA("ScreenGui") or g.Name == "TouchGui" then -- (TouchGui: phone thumbstick, keep moving)
		return
	end
	if prev[g] == nil then
		prev[g] = g.Enabled
	end
	g.Enabled = (g.Name == CINE_GUI or g.Name == MAIN_GUI) and prev[g] and UI.IsCinematic() or false
end

function OwnerTools.SetHidden(on)
	on = on == true
	if not started or on == hidden or not OwnerTools.IsOwner() then
		return
	end
	hidden = on
	local pg = playerGui()
	if on then
		pcall(UI.TogglePanel, nil) -- an open panel (Settings) would keep world prompts off behind the hidden screen
		prev = {}
		for _, g in ipairs(pg and pg:GetChildren() or {}) do
			hideGui(g)
		end
		if pg then
			-- a ScreenGui made while hidden (a pop-up module building late) is hidden too
			table.insert(conns, pg.ChildAdded:Connect(function(g)
				if g:IsA("ScreenGui") then
					hideGui(g)
				end
			end))
		end
		-- the letterbox follows the cinematic state (a wreck or a throw while the UI is hidden)
		table.insert(conns, RunService.Heartbeat:Connect(function()
			for g, was in pairs(prev) do
				if (g.Name == CINE_GUI or g.Name == MAIN_GUI) and g.Parent then
					local want = was and UI.IsCinematic() or false
					if g.Enabled ~= want then
						g.Enabled = want
					end
				end
			end
		end))
		corePrev = {}
		for _, t in ipairs(CORE) do
			local ok, was = pcall(StarterGui.GetCoreGuiEnabled, StarterGui, t)
			if ok then
				corePrev[t] = was
				pcall(StarterGui.SetCoreGuiEnabled, StarterGui, t, false)
			end
		end
	else
		for _, c in ipairs(conns) do
			c:Disconnect()
		end
		conns = {}
		for g, was in pairs(prev) do
			if g.Parent then
				g.Enabled = was
			end
		end
		prev = {}
		for t, was in pairs(corePrev) do
			pcall(StarterGui.SetCoreGuiEnabled, StarterGui, t, was)
		end
		corePrev = {}
	end
	if eyeGui then
		eyeGui.Enabled = on
	end
	OwnerTools.Changed:Fire()
end

-- server toggles: god / money / newbie (OwnerService re-checks everything)
function OwnerTools.Request(key, on)
	if OwnerTools.IsOwner() then
		Net.Get("OwnerToggle"):FireServer(key, on == true)
	end
end

-- the faint eye in the bottom-right corner: the only element left while the UI is hidden
local function buildEye()
	eyeGui = Instance.new("ScreenGui")
	eyeGui.Name = "OwnerEye"
	eyeGui.ResetOnSpawn = false
	eyeGui.DisplayOrder = 100
	eyeGui.Enabled = false
	local btn = Instance.new("TextButton")
	btn.Name = "ShowUI"
	btn.Text = ""
	btn.AutoButtonColor = false
	btn.AnchorPoint = Vector2.new(1, 1)
	btn.Position = UDim2.new(1, -14, 1, -14)
	btn.Size = UDim2.fromOffset(44, 44)
	btn.BackgroundColor3 = Color3.new(0, 0, 0)
	btn.BackgroundTransparency = 0.8
	btn.Parent = eyeGui
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = btn
	-- eye: a white almond outline with a round pupil
	local lid = Instance.new("Frame")
	lid.AnchorPoint = Vector2.new(0.5, 0.5)
	lid.Position = UDim2.fromScale(0.5, 0.5)
	lid.Size = UDim2.fromOffset(26, 14)
	lid.BackgroundTransparency = 1
	lid.Parent = btn
	local lc = Instance.new("UICorner")
	lc.CornerRadius = UDim.new(0.5, 0)
	lc.Parent = lid
	local ls = Instance.new("UIStroke")
	ls.Color = Color3.new(1, 1, 1)
	ls.Thickness = 2
	ls.Transparency = 0.45
	ls.Parent = lid
	local pupil = Instance.new("Frame")
	pupil.AnchorPoint = Vector2.new(0.5, 0.5)
	pupil.Position = UDim2.fromScale(0.5, 0.5)
	pupil.Size = UDim2.fromOffset(8, 8)
	pupil.BackgroundColor3 = Color3.new(1, 1, 1)
	pupil.BackgroundTransparency = 0.45
	pupil.Parent = lid
	local pc = Instance.new("UICorner")
	pc.CornerRadius = UDim.new(0.5, 0)
	pc.Parent = pupil
	btn.MouseEnter:Connect(function()
		btn.BackgroundTransparency = 0.55
	end)
	btn.MouseLeave:Connect(function()
		btn.BackgroundTransparency = 0.8
	end)
	btn.Activated:Connect(function()
		OwnerTools.SetHidden(false)
	end)
	eyeGui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

function OwnerTools.Start(ui, tutorial)
	if started or not Owner.Is(Players.LocalPlayer) then
		return -- nobody else gets any of this
	end
	started = true
	UI, Tutorial = ui, tutorial
	buildEye()
	UserInputService.InputBegan:Connect(function(input, gp)
		if not gp and input.KeyCode == Enum.KeyCode.H then
			OwnerTools.SetHidden(not hidden)
		end
	end)
	-- the sandbox swapped the profile (NEWBIE MODE / INFINITE MONEY on or off): the tutorial starts over from the state
	local store = UI.Kit().store
	local lastKey
	local function onState()
		local o = store.State and store.State.owner
		local key = o and ((o.newbie and "n" or "-") .. (o.money and "m" or "-")) or "--"
		if lastKey ~= nil and key ~= lastKey and Tutorial and Tutorial.Reset then
			Tutorial.Reset()
		end
		lastKey = key
	end
	store.Changed.Event:Connect(onState)
	onState()
end

return OwnerTools
