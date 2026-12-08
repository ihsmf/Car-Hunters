-- Trading UI: garage menu MORE > TRADE or the "Trade" prompt on a player -> pick a player -> request; incoming request card; two-sided trade window.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local CarConfig = require(Shared:WaitForChild("CarConfig"))
local GearConfig = require(Shared:WaitForChild("GearConfig"))
local PartConfig = require(Shared:WaitForChild("PartConfig"))
local Util = require(Shared:WaitForChild("Util"))
local Icons = require(Shared:WaitForChild("Icons"))
local MapConfig = require(Shared:WaitForChild("MapConfig"))

local TR = {}
local K, UI
local P
local C = Color3.fromRGB
local w = {}
local offer = { cars = {}, money = 0, parts = {} } -- my local draft
local last -- last state from the server
local setupPrompts -- v32 "Trade" prompts (defined below)

local function send()
	local cars = {}
	for uid in pairs(offer.cars) do
		table.insert(cars, uid)
	end
	Net.Get("TradeUpdate"):FireServer({ cars = cars, money = offer.money, parts = offer.parts })
end

local function rc(r)
	return CarConfig.Rarities[r].color
end

---------------------------------------------------------------- player list
local function refreshList()
	K.clear(w.list)
	local any = false
	-- v32: the player picked with the "Trade" prompt comes first, outlined
	local prefer = w.prefer
	w.prefer = nil
	local list = Players:GetPlayers()
	for i, p in ipairs(list) do
		if p == prefer then
			table.remove(list, i)
			table.insert(list, 1, p)
			break
		end
	end
	for _, p in ipairs(list) do
		if p ~= Players.LocalPlayer then
			any = true
			local row = K.card(w.list, { Size = UDim2.new(1, 0, 0, 70), Radius = 16, ZIndex = 23 })
			if p == prefer then
				local st = row:FindFirstChildOfClass("UIStroke") or K.stroke(row, P.yellow, 4)
				st.Color, st.Thickness = P.yellow, 4
			end
			local ok, img = pcall(function()
				return Players:GetUserThumbnailAsync(p.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
			end)
			-- avatar in a recessed round well (the old light grey disc vanished on the white row)
			local face = K.inset(row, { Class = "ImageLabel", Position = UDim2.fromOffset(10, 7), Size = UDim2.fromOffset(56, 56), Image = ok and img or "", Radius = 28, ZIndex = 24 })
			K.text(row, { Text = p.DisplayName, TextSize = 22, TextColor3 = P.ink, Outline = false, Position = UDim2.fromOffset(78, 0), Size = UDim2.new(1, -260, 1, 0), ZIndex = 24 })
			K.toy(row, { Text = "REQUEST", Color = P.green, Size = UDim2.fromOffset(160, 54), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), TextSize = 20, ZIndex = 25,
				OnClick = function()
					Net.Get("TradeRequest"):FireServer(p.UserId)
					UI.TogglePanel(nil)
				end })
		end
	end
	if not any then
		K.text(w.list, { Text = "Nobody else is on this server yet. Invite a friend!", Font = K.BODY, TextSize = 18, TextColor3 = P.muted, Size = UDim2.new(1, 0, 0, 40), ZIndex = 23 })
	end
end

---------------------------------------------------------------- incoming request
local function requestCard(msg)
	if w.request and w.request.Parent then
		w.request:Destroy()
	end
	if UI.IsCinematic() then
		Net.Get("TradeRespond"):FireServer(msg.from, false) -- busy watching a car reveal
		return
	end
	-- v23: shared dialog shell (shadow + blue header strip); w.request is the holder, so destroying it takes everything
	local card, f = K.dialogShell(K.overlay, { Name = "TradeRequest", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -150, 0, 120), Size = UDim2.fromOffset(330, 164),
		Radius = 20, ZIndex = 70, Color = P.blue, HeadH = 44, Title = "TRADE REQUEST", TitleSize = 22 })
	w.request = f
	K.text(card, { Text = msg.name .. " wants to trade with you", Font = K.BODY, TextSize = 16, TextColor3 = P.muted, Position = UDim2.fromOffset(16, 52), Size = UDim2.new(1, -32, 0, 22), ZIndex = 73 })
	local function answer(ok)
		Net.Get("TradeRespond"):FireServer(msg.from, ok)
		f:Destroy()
	end
	K.toy(card, { Text = "ACCEPT", Color = P.green, Size = UDim2.fromOffset(140, 54), Position = UDim2.fromOffset(16, 92), TextSize = 20, ZIndex = 73, OnClick = function() answer(true) end })
	K.toy(card, { Text = "DECLINE", Color = P.red, Size = UDim2.fromOffset(140, 54), Position = UDim2.fromOffset(174, 92), TextSize = 20, ZIndex = 73, OnClick = function() answer(false) end })
	UI.Sfx("ping")
	task.delay(25, function()
		if f.Parent then
			f:Destroy()
		end
	end)
end

---------------------------------------------------------------- trade window
-- "  ·  x2 INCOME 4:59" for a running gear as TradeService.describe sends it ({ id, left }), else ""
local function gearSuffix(g)
	local gdef = type(g) == "table" and GearConfig.ById[g.id]
	local left = gdef and math.floor(tonumber(g.left) or 0)
	if not gdef or left <= 0 then
		return ""
	end
	return string.format("  ·  %s %d:%02d", GearConfig.Label(gdef), left // 60, left % 60)
end

local function carRow(parent, car, order, selected, onClick, gear)
	local def = CarConfig.ById[car.typeId]
	if not def then
		return
	end
	-- v23: white card (ink outline, rarity band on the left, small shadow); offered = green fill + green outline
	local body, _, b = K.card(parent, { Class = "TextButton", Size = UDim2.new(1, 0, 0, 44), Color = selected and C(220, 250, 226) or P.card, Accent = rc(def.rarity),
		AccentSize = 6, StrokeColor = selected and C(30, 158, 64) or P.ink, Stroke = selected and 4 or 2, Shadow = 3, Radius = 12, LayoutOrder = order, ZIndex = 24 })
	K.text(body, { Text = string.format("%s  Lv%d", def.name, car.level) .. gearSuffix(gear), Font = K.BODY, TextSize = 15, TextColor3 = P.ink, TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -60, 1, 0), ZIndex = 25 })
	K.text(body, { Text = string.upper(string.sub(def.rarity, 1, 4)), Font = K.BODY, TextSize = 12, TextColor3 = K.lift(rc(def.rarity), -0.3), AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -8, 0, 0), Size = UDim2.fromOffset(46, 44), TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 25 })
	if onClick then
		b.Activated:Connect(onClick)
	end
end

local function buildWindow()
	local p = K.panelShell("trade", "TRADE", 960, 620, P.blue)
	local c = p.content
	w.window = p
	-- v23: both sides are the same white card (ink outline + shadow) with recessed wells for the car lists, the money
	-- field, the part steppers and the partner's extras; inner width 426 px
	local function side(pos)
		local f = K.card(c, { Position = pos, Size = UDim2.new(0.5, -8, 1, -94), Radius = 18, ZIndex = 22 })
		K.new("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 8) }, f)
		return f
	end
	local function well(parent, y, h)
		return K.inset(parent, { Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, h), Radius = 12, ZIndex = 24 })
	end
	-- left: my side
	local mine = side(UDim2.new())
	K.text(mine, { Text = "YOUR OFFER", TextSize = 22, TextColor3 = P.ink, Outline = false, Size = UDim2.new(1, 0, 0, 26), ZIndex = 24 })
	K.text(mine, { Text = "Tap cars to add / remove (max 8)", Font = K.BODY, TextSize = 13, TextColor3 = P.muted, Position = UDim2.fromOffset(0, 26), Size = UDim2.new(1, 0, 0, 18), ZIndex = 24 })
	w.myCars = K.scroller(well(mine, 48, 128), UDim2.new(), UDim2.fromScale(1, 1))
	-- money
	K.text(mine, { Text = "MONEY", TextSize = 18, TextColor3 = P.ink, Outline = false, Position = UDim2.fromOffset(0, 189), Size = UDim2.fromOffset(64, 24), ZIndex = 24 })
	w.moneyBox = K.inset(mine, { Class = "TextBox", Text = "0", PlaceholderText = "0", ClearTextOnFocus = false, Font = K.BODY, TextSize = 18, TextColor3 = P.ink,
		Position = UDim2.fromOffset(66, 185), Size = UDim2.fromOffset(140, 32), Radius = 8, ZIndex = 24 })
	w.moneyBox.FocusLost:Connect(function()
		local v = tonumber((string.gsub(w.moneyBox.Text, "[^%d]", ""))) or 0
		offer.money = math.clamp(v, 0, K.store.Money)
		send()
	end)
	for i, add in ipairs({ 1000, 10000, 100000 }) do
		K.toy(mine, { Text = "+" .. Util.FormatNumber(add), Color = P.yellow, Size = UDim2.fromOffset(66, 34), Position = UDim2.fromOffset(212 + (i - 1) * 72, 184), TextSize = 14, ZIndex = 25,
			OnClick = function()
				offer.money = math.min(offer.money + add, K.store.Money)
				send()
			end })
	end
	-- parts steppers: rows of five in their own well; two rows show, the rest scroll (v27: 16 parts)
	local rowsN = math.ceil(#PartConfig.Order / 5)
	local steps = K.new("ScrollingFrame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6,
		ScrollBarImageColor3 = P.ink, CanvasSize = UDim2.fromOffset(0, rowsN * 84 + 4), ScrollingDirection = Enum.ScrollingDirection.Y, ZIndex = 24 },
		well(mine, 226, 174))
	w.partRows = {}
	for i, id in ipairs(PartConfig.Order) do
		local x, y = 3 + ((i - 1) % 5) * 82, 4 + math.floor((i - 1) / 5) * 84
		local img = K.new("ImageLabel", { Position = UDim2.fromOffset(x + 22, y), Size = UDim2.fromOffset(36, 36), BackgroundTransparency = 1, Image = Icons.Get(id) or "", ZIndex = 25 }, steps)
		local n = K.text(steps, { Text = "0", TextSize = 17, TextColor3 = P.ink, Outline = false, Position = UDim2.fromOffset(x, y + 36), Size = UDim2.fromOffset(80, 18), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 25 })
		K.toy(steps, { Text = "-", Color = P.red, Size = UDim2.fromOffset(36, 30), Position = UDim2.fromOffset(x + 2, y + 54), TextSize = 20, ZIndex = 26, OnClick = function()
			offer.parts[id] = math.max(0, (offer.parts[id] or 0) - 1)
			send()
		end })
		K.toy(steps, { Text = "+", Color = P.green, Size = UDim2.fromOffset(36, 30), Position = UDim2.fromOffset(x + 42, y + 54), TextSize = 20, ZIndex = 26, OnClick = function()
			offer.parts[id] = math.min(K.store.Banked(id), (offer.parts[id] or 0) + 1)
			send()
		end })
		w.partRows[id] = n
		img.ImageTransparency = 0
	end
	-- right: their side (same card, same wells)
	local theirs = side(UDim2.new(0.5, 8, 0, 0))
	w.theirTitle = K.text(theirs, { Text = "THEIR OFFER", TextSize = 22, TextColor3 = P.ink, Outline = false, Size = UDim2.new(1, 0, 0, 26), ZIndex = 24 })
	w.theirCars = K.scroller(well(theirs, 48, 236), UDim2.new(), UDim2.fromScale(1, 1))
	local extra = well(theirs, 292, 108)
	w.theirExtra = K.text(extra, { Text = "", Font = K.BODY, TextSize = 17, TextColor3 = P.ink, RichText = true, TextWrapped = true, Position = UDim2.fromOffset(12, 8),
		Size = UDim2.new(1, -24, 1, -16), TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 25 })
	-- bottom bar
	w.status = K.text(c, { Text = "", Font = K.BODY, TextSize = 18, TextColor3 = P.ink, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -24), Size = UDim2.new(0.5, 0, 0, 30), ZIndex = 23 })
	w.cancel = K.toy(c, { Text = "CANCEL", Color = P.red, Size = UDim2.fromOffset(170, 64), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -250, 1, 0), TextSize = 22, ZIndex = 24, OnClick = function()
		Net.Get("TradeCancel"):FireServer()
	end })
	w.ready = K.toy(c, { Text = "READY", Color = P.green, Size = UDim2.fromOffset(230, 64), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 0, 1, 0), TextSize = 26, ZIndex = 24, OnClick = function()
		Net.Get("TradeReady"):FireServer(not (last and last.readyMe))
	end })
end

local function partsLine(parts)
	local out = {}
	for _, id in ipairs(PartConfig.Order) do
		if parts and (parts[id] or 0) > 0 then
			table.insert(out, parts[id] .. " " .. (PartConfig.Parts[id] and PartConfig.Parts[id].name or id))
		end
	end
	return #out > 0 and table.concat(out, ", ") or "no parts"
end

local function renderState(msg)
	last = msg
	if K.state.open ~= "trade" then
		if UI.IsCinematic() then
			w.pendingOpen = true
		elseif UI.IsGarageMode() then
			-- the garage menu mode allows no panels: close it, the window opens as it ends (UI.Hooks below)
			w.pendingOpen = true
			if UI.GarageViewClose then
				pcall(UI.GarageViewClose, "trade")
			end
		else
			UI.TogglePanel("trade")
		end
	end
	-- my cars: every car I own, offered ones highlighted
	offer.cars = {}
	local myGear = {} -- running gears of my offered cars (they move with the car)
	for _, c in ipairs(msg.mine.cars) do
		offer.cars[c.uid] = true
		myGear[c.uid] = c.gear
	end
	offer.money = msg.mine.money or 0
	offer.parts = msg.mine.parts or {}
	K.clear(w.myCars)
	local st = K.store.State
	for i, car in ipairs(st and st.cars or {}) do
		local sel = offer.cars[car.uid]
		carRow(w.myCars, car, sel and i or i + 1000, sel, function()
			if offer.cars[car.uid] then
				offer.cars[car.uid] = nil
			else
				local n = 0
				for _ in pairs(offer.cars) do
					n = n + 1
				end
				if n >= 8 then
					UI.Toast("Max 8 cars per trade", "warn")
					return
				end
				offer.cars[car.uid] = true
			end
			send()
		end, myGear[car.uid])
	end
	w.moneyBox.Text = tostring(offer.money)
	for id, n in pairs(w.partRows) do
		n.Text = tostring(offer.parts[id] or 0) .. " / " .. K.store.Banked(id)
	end
	w.theirTitle.Text = string.upper(msg.partner) .. " OFFERS"
	K.clear(w.theirCars)
	for i, car in ipairs(msg.theirs.cars) do
		carRow(w.theirCars, car, i, false, nil, car.gear)
	end
	if #msg.theirs.cars == 0 then
		K.text(w.theirCars, { Text = "No cars", Font = K.BODY, TextSize = 15, TextColor3 = P.muted, Size = UDim2.new(1, 0, 0, 30), ZIndex = 24 })
	end
	w.theirExtra.Text = string.format("<b>$%s</b>\n%s", Util.FormatNumber(msg.theirs.money or 0), partsLine(msg.theirs.parts))
	if msg.countdown then
		w.status.Text = string.format("Both ready - trading in %d...", math.ceil(msg.countdown))
		task.delay(1, function()
			if last == msg and msg.countdown and msg.countdown > 1 then
				msg.countdown = msg.countdown - 1
				renderState(msg)
			end
		end)
	elseif msg.readyMe and not msg.readyThem then
		w.status.Text = "Waiting for " .. msg.partner .. "..."
	elseif msg.readyThem then
		w.status.Text = msg.partner .. " is READY"
	else
		w.status.Text = "Make your offer, then press READY"
	end
	w.ready.SetText(msg.readyMe and "UNREADY" or "READY", nil)
	w.ready.SetColor(msg.readyMe and P.orange or P.green)
end

---------------------------------------------------------------- v32: "Trade" prompt on other players
-- client-side prompts on the other characters; only while both stand in the safe zone, never over a panel,
-- a cinematic, the garage view or a live trade
local function zoneOf(char)
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	return hrp and MapConfig.ZoneAt(hrp.Position.Z)
end

function setupPrompts()
	local prompts = {} -- [Player] = ProximityPrompt
	local function drop(p)
		if prompts[p] then
			prompts[p]:Destroy()
			prompts[p] = nil
		end
	end
	local function attach(p, char)
		drop(p)
		local hrp = char:WaitForChild("HumanoidRootPart", 10)
		if not hrp or p.Character ~= char or not p.Parent then
			return
		end
		local pp = Instance.new("ProximityPrompt")
		pp.Name = "TradePrompt"
		pp.ActionText = "Trade"
		pp.ObjectText = p.DisplayName
		pp.HoldDuration = 0.5
		pp.MaxActivationDistance = 10
		pp.RequiresLineOfSight = false
		pp.Enabled = false
		pp.Parent = hrp
		pp.Triggered:Connect(function()
			if pp.Enabled and UI.OpenTradeList then
				UI.OpenTradeList(p)
			end
		end)
		prompts[p] = pp
	end
	local function watch(p)
		if p == Players.LocalPlayer then
			return
		end
		p.CharacterAdded:Connect(function(char)
			task.spawn(attach, p, char)
		end)
		if p.Character then
			task.spawn(attach, p, p.Character)
		end
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(drop)
	for _, p in ipairs(Players:GetPlayers()) do
		watch(p)
	end
	task.spawn(function()
		while true do
			task.wait(0.25)
			local free = last == nil and K.state.open == nil and not K.state.hudHidden and not UI.IsCinematic() and not UI.IsGarageMode()
			local here = free and zoneOf(Players.LocalPlayer.Character) == "plaza"
			for p, pp in pairs(prompts) do
				local on = here and pp.Parent ~= nil and zoneOf(p.Character) == "plaza"
				if pp.Enabled ~= on then
					pp.Enabled = on
				end
			end
		end
	end)
end

function TR.Start(ui)
	UI = ui
	K = UI.Kit()
	P = K.P
	-- the garage view does not open over a live trade (GarageView.CanOpen)
	UI.IsTradeLive = function()
		return last ~= nil
	end
	-- v31: no HUD button any more; trade requests still pop up and open the window (UI.OpenTradeList opens the list)
	-- target (optional): the player to put first (the "Trade" prompt on other players)
	UI.OpenTradeList = function(target)
		w.prefer = target
		if not last and target and K.state.open == "tradeList" then
			task.spawn(refreshList) -- already open: re-sort instead of closing it
			return
		end
		UI.TogglePanel(last and "trade" or "tradeList") -- a live trade reopens its window
	end
	local lp = K.panelShell("tradeList", "TRADE WITH", 640, 520, P.blue)
	w.list = K.scroller(lp.content, UDim2.new(), UDim2.fromScale(1, 1))
	buildWindow()
	local wasOpen
	table.insert(UI.Hooks, function(_, open)
		-- build the player list once per opening (it fetches avatars; rebuilding on every state change flickered)
		if open == "tradeList" and wasOpen ~= "tradeList" then
			wasOpen = open
			task.spawn(refreshList)
		end
		-- closing the live trade window (X / background / another panel) cancels the trade for both players;
		-- a cinematic closing it sets pendingOpen first and keeps the trade
		if wasOpen == "trade" and open ~= "trade" and last ~= nil and not w.pendingOpen and not UI.IsCinematic() then
			Net.Get("TradeCancel"):FireServer()
		end
		wasOpen = open
		-- a trade that started during a cinematic or the garage view opens its window afterwards
		if w.pendingOpen and open == nil and not UI.IsCinematic() and not UI.IsGarageMode() then
			w.pendingOpen = false
			task.defer(function()
				if last ~= nil and K.state.open ~= "trade" then
					UI.TogglePanel("trade")
				end
			end)
		end
	end)
	table.insert(UI.Overlays, function()
		if last ~= nil then
			w.pendingOpen = true -- the trade window comes back after the cinematic
		end
		if w.request and w.request.Parent then
			w.request:Destroy()
		end
	end)
	setupPrompts()
	Net.Get("TradeEvent").OnClientEvent:Connect(function(msg)
		if msg.type == "request" then
			requestCard(msg)
		elseif msg.type == "state" then
			renderState(msg)
		elseif msg.type == "closed" then
			last = nil
			w.pendingOpen = false
			if K.state.open == "trade" then
				UI.TogglePanel(nil)
			end
			if msg.reason == "done" then
				UI.Sfx("fanfare")
				UI.Toast("Trade complete!", "good")
			else
				UI.Toast(msg.reason or "Trade cancelled", "warn")
			end
		end
	end)
end

return TR
