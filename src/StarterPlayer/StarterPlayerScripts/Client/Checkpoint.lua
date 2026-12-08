-- Checkpoint choice card: SAVE & GO HOME (bank now, teleport to the garage) or RISK IT (next district, bigger multiplier).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local MapConfig = require(Shared:WaitForChild("MapConfig"))
local Util = require(Shared:WaitForChild("Util"))
local Strings = require(Shared:WaitForChild("Strings"))
local PartConfig = require(Shared:WaitForChild("PartConfig"))

local T = Strings.T
local CP = {}
local K, UI, Cine
local P
local C = Color3.fromRGB
local open

local function zoneName(z)
	return z and T("zone_" .. z) or ""
end

local function close()
	if open then
		open:Destroy()
		open = nil
		UI.SetDialog(false)
	end
end

local function fmtMult(m)
	return (m % 1 == 0) and string.format("x%d", m) or string.format("x%.1f", m)
end

local function show(o)
	close()
	UI.Sfx("ping")
	local dim = K.new("Frame", { Name = "Checkpoint", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C(0, 0, 0), BackgroundTransparency = 0.55, ZIndex = 78 }, K.overlay) -- v23 layers: under WelcomeBack (80) / JoinFlow (82) / Confirm (85)
	open = dim
	UI.SetDialog(true)
	-- the server only accepts the choice near the checkpoint and within 60 s: the card goes away before that
	local char = Players.LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local from, t0 = hrp and hrp.Position, os.clock()
	task.spawn(function()
		while open == dim do
			task.wait(0.5)
			local h = Players.LocalPlayer.Character and Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
			if open == dim and (os.clock() - t0 > 55 or not h or (from and (h.Position - from).Magnitude > 50)) then
				close()
				UI.Toast("Checkpoint closed - come back to choose again", "warn")
			end
		end
	end)
	-- v23: shared dialog shell (drop shadow, gradient header strip like the panels instead of a flat yellow block)
	local card, shell, head = K.dialogShell(dim, { Size = UDim2.fromOffset(760, 420), Radius = 28, ZIndex = 81, Color = P.yellow, HeadH = 70 })
	local sc = K.new("UIScale", { Scale = 0.6 }, shell)
	K.tween(sc, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	K.text(head, { Text = o.mid and (string.upper(zoneName(o.zone)) .. " - HALF WAY") or (string.upper(zoneName(o.zone)) .. " CLEARED!"), TextSize = 36, Position = UDim2.fromOffset(28, 0), Size = UDim2.new(1, -56, 1, 0), ZIndex = 83, Outline = 3 })
	local banked = math.floor(o.carried * o.combo * o.risk + 0.5)
	K.text(card, { Text = string.format("You carry <b>%d parts</b>  ·  combo %s  ·  risk %s", o.carried, fmtMult(o.combo), fmtMult(o.risk)), Font = K.BODY, TextSize = 19, TextColor3 = P.ink,
		RichText = true, Position = UDim2.fromOffset(28, 84), Size = UDim2.new(1, -56, 0, 26), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 82 })
	-- v31 review fix: the heavy part in your hands is part of the loot too (no lone "0 parts")
	local heavyDef = o.heavy and PartConfig.Heavy[o.heavy]
	local heavyTxt = heavyDef and string.format("+ %s %s", heavyDef.emoji, heavyDef.name) or nil
	if heavyTxt then
		K.text(card, { Text = heavyTxt, Font = K.BODY, TextSize = 16, TextColor3 = C(196, 84, 20), Position = UDim2.fromOffset(28, 106), Size = UDim2.new(1, -56, 0, 17),
			TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 82 })
	end
	-- v31 docks: a rare heavy part behind the timed gate next to this checkpoint (save now, or risk it for the part)
	if o.prize and o.prize.id and not o.heavy then
		local def = PartConfig.Heavy[o.prize.id]
		local line = K.text(card, { Text = "", Font = K.BODY, TextSize = 16, TextColor3 = P.red, RichText = true, Position = UDim2.fromOffset(28, 106), Size = UDim2.new(1, -56, 0, 17),
			TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 82 })
		task.spawn(function()
			while open == dim and line.Parent do
				local left = math.max(0, math.ceil((o.prize.untilT or 0) - workspace:GetServerTimeNow()))
				local gate = o.prize.open and string.format("gate closes in <b>%ds</b>", left) or string.format("gate opens in <b>%ds</b> (or the back way, through traffic)", left)
				line.Text = string.format("%s <b>%s</b> behind the TIMED GATE nearby: %s", def and def.emoji or "", def and string.upper(def.name) or "RARE PART", gate)
				if left <= 0 then
					o.prize.open = not o.prize.open
					o.prize.untilT = workspace:GetServerTimeNow() + (o.prize.open and MapConfig.Docks.gateOpen or MapConfig.Docks.gateClosed)
				end
				task.wait(0.25)
			end
		end)
	end
	-- two big choice cards
	local function choice(x, color, title, lines, btnText, enabled, onPick)
		-- white card with ink outline + shadow, the choice colour as a top strip (grey when not possible)
		local f = K.card(card, { Position = UDim2.fromOffset(x, 124), Size = UDim2.fromOffset(340, 270), Accent = enabled and color or P.grey, AccentTop = true, AccentSize = 10,
			Radius = 22, ZIndex = 82 })
		K.text(f, { Text = title, TextSize = 28, TextColor3 = enabled and color or P.grey, Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 34), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 84, Outline = 2 })
		K.text(f, { Text = lines, Font = K.BODY, TextSize = 17, TextColor3 = P.ink, RichText = true, TextWrapped = true, Position = UDim2.fromOffset(18, 48), Size = UDim2.new(1, -36, 0, 110),
			TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 83 })
		K.toy(f, { Text = btnText, Color = enabled and color or P.grey, Size = UDim2.fromOffset(290, 72), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), TextSize = 24, ZIndex = 84,
			OnClick = function()
				if enabled then
					close()
					onPick()
				end
			end })
	end
	choice(28, P.green, "SAVE", string.format("Bank your loot now and teleport home.\n\n<b>+%d parts</b>%s safe in your garage.", banked, heavyTxt and (" <b>" .. heavyTxt .. "</b>") or ""), "SAVE & GO HOME", true, function()
		UI.QuietBankUntil = os.clock() + 4 -- the bank that follows plays one soft sound, not a fanfare stack
		Net.Get("CheckpointChoice"):FireServer("save")
	end)
	local riskText, can
	if o.mid then
		-- v31 Rush half-way: stay for the last section, the RISK PRIZE parts behind it open
		local after = math.floor(o.carried * o.combo * o.nextRisk + 0.5)
		riskText = string.format("Cross the last road for a <b>RISK PRIZE</b> part (one tier higher).\nLoot becomes <b>%s</b> (%d parts)\n<font color=\"#D6342C\">one hit = lose everything</font>", fmtMult(o.nextRisk), after)
		can = true
	elseif not o.nextZone then
		riskText, can = "This is the last district. Bank your loot!", false
	elseif not o.nextOpen then
		riskText, can = string.format("Unlock <b>%s</b> first\n($%s in TELEPORT).", zoneName(o.nextZone), Util.FormatNumber(o.price or 0)), false
	else
		local after = math.floor(o.carried * o.combo * o.nextRisk + 0.5)
		riskText = string.format("Jump to <b>%s</b> and cross it.\nLoot becomes <b>%s</b> (%d parts)\n<font color=\"#D6342C\">one hit = lose everything</font>", zoneName(o.nextZone), fmtMult(o.nextRisk), after)
		can = true
	end
	choice(392, P.red, "RISK IT", riskText, o.mid and "RISK FOR THE PRIZE" or "RISK & CONTINUE", can, function()
		Net.Get("CheckpointChoice"):FireServer("risk")
	end)
	K.toy(card, { Text = "X", Color = P.red, Size = UDim2.fromOffset(60, 64), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 14, 0, -18), ZIndex = 85, OnClick = close })
end

function CP.Start(ui, cine)
	UI = ui
	K = UI.Kit()
	P = K.P
	Cine = cine
	table.insert(UI.Overlays, close) -- wrecked while the card is up: the card goes away
	Net.Get("CheckpointOffer").OnClientEvent:Connect(show)
	Net.Get("CheckpointFx").OnClientEvent:Connect(function(fx)
		if fx.choice == "risk" then
			Cine.Flash(Color3.fromRGB(255, 80, 60), 0.3, 0.6)
			Cine.Title(fx.mid and ("RISK " .. fmtMult(fx.risk) .. " - PRIZE OPEN") or ("RISK " .. fmtMult(fx.risk)), Color3.fromRGB(255, 90, 70), 1.2, 110, 0.35)
			UI.Sfx("whoosh")
		else
			Cine.Flash(Color3.fromRGB(80, 220, 120), 0.2, 0.5) -- (the bank sound already played: no second chime)
		end
	end)
end

return CP
