-- SETTINGS: music + sound-effect volume sliders and on/off switches. Saved in the player's profile
-- (DataService.SanitizeSettings), applied on join. Switches are read by other modules as LocalPlayer attributes
-- "Opt_<name>" (false = off): markers (Markers), guide (Guidance), shake (CineFx), fov (SpeedLanes);
-- notifications go through UI.SetNotificationsEnabled.
-- The experience owner (Shared/Owner) also gets an OWNER section: GOD MODE / INFINITE MONEY / NEWBIE MODE (server
-- switches, OwnerService; shown from state.owner) and HIDE ALL UI (local, OwnerTools). The panel then scrolls.
-- v28 cartoon look (UI.Kit().v28): candy rows, switches and sliders on the blue -> violet panel.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))
local OwnerTools = require(script.Parent:WaitForChild("OwnerTools"))

local Settings = {}
local K, UI, P
local cur = { music = 0.5, sfx = 0.8, markers = true, notes = true, shake = true, fov = true, guide = true }
local loaded = false
local widgets = {}
local saveToken = 0

-- only the basics on screen; guide / shake / fov keep their defaults (on) and still work from saved settings
local SWITCHES = {
	{ "markers", "Map markers" },
	{ "notes", "Notifications" },
}

local function apply()
	UI.MusicGroup.Volume = cur.music
	UI.SfxGroup.Volume = cur.sfx
	local lp = Players.LocalPlayer
	for _, key in ipairs({ "markers", "guide", "notes", "shake", "fov" }) do
		lp:SetAttribute("Opt_" .. key, cur[key])
	end
	UI.SetNotificationsEnabled(cur.notes)
end

-- one save 1 s after the last change (dragging a slider does not spam the server)
local function save()
	saveToken = saveToken + 1
	local token = saveToken
	task.delay(1, function()
		if token == saveToken then
			Net.Get("SaveSettings"):FireServer(cur)
		end
	end)
end

local function refresh()
	for key, wd in pairs(widgets) do
		if wd.fill then
			wd.fill.Size = UDim2.fromScale(cur[key], 1)
			wd.knob.Position = UDim2.new(cur[key], 0, 0.5, 0)
			wd.value.Text = math.floor(cur[key] * 100 + 0.5) .. "%"
		else
			wd.btn.Set(cur[key])
		end
	end
end

-- v28 look (docs/figma/v28_*): the blue -> violet panel with the SETTINGS ribbon, a scroll well, section headers
-- (blue GAME with a checker strip, red OWNER ONLY with the crown) and candy rows: game rows blue, owner rows purple,
-- each with a candy icon badge, a Luckiest title, a Fredoka hint and a candy switch / pink or orange slider
local W = 720
local ROW_H, HEAD_H = 76, 48

-- OWNER section (owner only): key, title, hint, icon, badge style. "hide" is local (OwnerTools), the others are server flags
local OWNER_ROWS = {
	{ "god", "GOD MODE", "Traffic and hazards never wreck you. Progress saves.", "shield", "blue" },
	{ "money", "INFINITE MONEY", "Test mode: nothing is saved while it is on.", "bag", "gold" },
	{ "newbie", "NEWBIE MODE", "Test mode: play a brand-new profile. Real save untouched.", "sprout", "green" },
	{ "hide", "HIDE ALL UI", "H key or the eye (bottom-right) brings it back.", "eye", "pink" },
}
-- game switches: key, title, hint, icon, badge style
local SWITCH_LOOK = {
	markers = { "MAP MARKERS", "Arrows and markers to parts and places", "park", "blue" },
	notes = { "NOTIFICATIONS", "Pop-up messages while you play", "trophy", "gold" },
}
local ownerWidgets = {}
local ownerPending = {} -- key -> value asked for, until the server state answers

local function ownerValue(key)
	if key == "hide" then
		return OwnerTools.IsHidden()
	end
	if ownerPending[key] ~= nil then
		return ownerPending[key]
	end
	local o = K.store.State and K.store.State.owner
	return o ~= nil and o[key] == true
end

local function refreshOwner()
	for key, btn in pairs(ownerWidgets) do
		btn.Set(ownerValue(key))
	end
end

-- a slab under a frame (same shape, darker colour, ink outline)
local function slabbed(parent, props, colors, radius, depth, strokeW)
	local K8 = K.v28
	local holder = K.new("Frame", { BackgroundTransparency = 1, BorderSizePixel = 0 }, parent)
	for k, v in pairs(props) do
		holder[k] = v
	end
	local slab = K.new("Frame", { Name = "Slab", BackgroundColor3 = colors[3], BorderSizePixel = 0, Position = UDim2.fromOffset(0, depth), Size = UDim2.new(1, 0, 1, -depth), ZIndex = 1 }, holder)
	K.corner(slab, radius)
	K8.stroke(slab, strokeW or 5)
	local face = K.new("Frame", { Name = "Face", BackgroundColor3 = P.white, BorderSizePixel = 0, Size = UDim2.new(1, 0, 1, -depth), ZIndex = 2 }, holder)
	K.corner(face, radius)
	K8.stroke(face, strokeW or 5)
	K8.grad(face, colors[1], colors[2])
	return face, holder, slab
end

local function header(parent, order, style, title, icon)
	local K8 = K.v28
	local face = slabbed(parent, { Name = "Header", Size = UDim2.new(1, -6, 0, HEAD_H + 6), LayoutOrder = order }, K8.CANDY[style], 18, 6)
	K8.gloss(face, UDim2.fromOffset(14, 3), UDim2.new(1, -28, 0.42, 0), 10, 0.6, 0.05)
	local x = 18
	if icon then
		K8.icon(face, icon, 50, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, -2), ZIndex = 2 })
		x = 64
	end
	K8.label(face, { Text = title, TextSize = 26, Position = UDim2.fromOffset(x, 0), Size = UDim2.fromOffset(300, HEAD_H), ZIndex = 2 })
	K8.checker(face, 180, 14, 12, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -18, 0.5, 0), ZIndex = 2 })
end

-- a candy row -> face
local function row(parent, order, owner, icon, iconStyle, title, hint)
	local K8 = K.v28
	local face = slabbed(parent, { Name = "Row", Size = UDim2.new(1, -6, 0, ROW_H + 6), LayoutOrder = order }, owner and K8.CANDY.owner or K8.CANDY.game, 24, 6)
	K8.gloss(face, UDim2.fromOffset(18, 3), UDim2.new(1, -36, 0.36, 0), 12, 0.25, 0)
	-- the icon badge: a little candy square
	local bs = 58
	local badge = slabbed(face, { Name = "IconBadge", Position = UDim2.fromOffset(10, math.floor((ROW_H - bs) / 2) - 2), Size = UDim2.fromOffset(bs, bs + 4), ZIndex = 2 },
		K8.CANDY[iconStyle], 16, 4, 4)
	K8.icon(badge, icon, 46, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 2 })
	K8.label(face, { Text = title, TextSize = 24, Position = UDim2.fromOffset(82, hint and 7 or 0), Size = UDim2.new(1, -230, 0, hint and 34 or ROW_H), ZIndex = 2 })
	if hint then
		K8.label(face, { Text = hint, Font = K.BODY, TextSize = 15, Color = K8.V.hint, Stroke = 1.5, Drop = 0, Position = UDim2.fromOffset(82, 42), Size = UDim2.new(1, -230, 0, 20),
			ZIndex = 2 })
	end
	return face
end

-- candy on/off switch: green with the knob right (ON), grey with the knob left (OFF) -> api.Set(on)
local function toggle(parent, onClick)
	local K8 = K.v28
	local w, h, depth = 128, 58, 6
	local holder = K.new("Frame", { Name = "Toggle", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, -2),
		Size = UDim2.fromOffset(w, h + depth), ZIndex = 3 }, parent)
	local slab = K.new("Frame", { Name = "Slab", BackgroundColor3 = K8.CANDY.off[3], BorderSizePixel = 0, Position = UDim2.fromOffset(0, depth), Size = UDim2.fromOffset(w, h), ZIndex = 1 }, holder)
	K.corner(slab, h / 2)
	K8.stroke(slab, 5)
	local face = K.new("TextButton", { Name = "Face", Text = "", AutoButtonColor = false, BackgroundColor3 = P.white, BorderSizePixel = 0, Size = UDim2.fromOffset(w, h), ZIndex = 2 }, holder)
	K.corner(face, h / 2)
	K8.stroke(face, 5)
	local grad = K8.grad(face, K8.CANDY.off[1], K8.CANDY.off[2])
	K8.gloss(face, UDim2.fromOffset(14, 3), UDim2.new(1, -28, 0.42, -3), 10, 0.7, 0.1)
	local ks = h - 14
	local knob = K.new("Frame", { Name = "Knob", BackgroundColor3 = P.white, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, h / 2, 0.5, 0),
		Size = UDim2.fromOffset(ks, ks), ZIndex = 3 }, face)
	K.corner(knob, ks)
	K8.stroke(knob, 5)
	K8.grad(knob, P.white, Color3.fromRGB(205, 214, 238))
	local lbl = K8.label(face, { Text = "OFF", TextSize = 22, AlignX = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(h - 8, 0), Size = UDim2.fromOffset(w - h, h), ZIndex = 2 })
	local api = { holder = holder, face = face }
	local first = true
	function api.Set(on)
		local c = on and K8.CANDY.green or K8.CANDY.off
		grad.Color = ColorSequence.new(c[1], c[2])
		slab.BackgroundColor3 = c[3]
		lbl.Text = on and "ON" or "OFF"
		lbl.Parent.Position = UDim2.fromOffset(on and 8 or h - 8, 0)
		local pos = on and UDim2.new(1, -h / 2, 0.5, 0) or UDim2.new(0, h / 2, 0.5, 0)
		if first then
			knob.Position = pos
		else
			K.tween(knob, 0.18, { Position = pos }, Enum.EasingStyle.Back)
		end
		first = false
	end
	face.MouseButton1Down:Connect(function()
		face.Position = UDim2.fromOffset(0, depth - 2)
	end)
	local function up()
		face.Position = UDim2.new()
	end
	face.MouseButton1Up:Connect(up)
	face.MouseLeave:Connect(up)
	face.Activated:Connect(function()
		up()
		UI.Sfx("click")
		onClick()
	end)
	return api
end

local function slider(parent, order, key, title, icon, iconStyle, fillA, fillB)
	local K8 = K.v28
	local r = row(parent, order, false, icon, iconStyle, title, nil)
	-- recessed navy track, candy fill, big white knob; a wide invisible hit box so the knob is easy to grab
	local track = K.new("Frame", { Name = "Track", BackgroundColor3 = Color3.fromRGB(13, 17, 64), BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 290, 0.5, 0), Size = UDim2.new(1, -290 - 104, 0, 24), ZIndex = 3 }, r)
	K.corner(track, 12)
	K8.stroke(track, 4)
	local fill = K.new("Frame", { Name = "Fill", Size = UDim2.fromScale(cur[key], 1), BackgroundColor3 = P.white, BorderSizePixel = 0, ZIndex = 1 }, track)
	K.corner(fill, 12)
	K8.grad(fill, fillA, fillB)
	local knob = K.new("Frame", { Name = "Knob", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(cur[key], 0, 0.5, 0), Size = UDim2.fromOffset(42, 42),
		BackgroundColor3 = P.white, BorderSizePixel = 0, ZIndex = 2 }, track)
	K.corner(knob, 21)
	K8.stroke(knob, 5)
	K8.grad(knob, P.white, Color3.fromRGB(205, 214, 238))
	local hit = K.new("TextButton", { Name = "Hit", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 44, 0, 56), ZIndex = 3 }, track)
	local value = K8.label(r, { Text = "", TextSize = 24, AlignX = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(80, 36), ZIndex = 3 })
	widgets[key] = { fill = fill, knob = knob, value = value }
	local dragging = false
	local function setFrom(x)
		local a = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
		cur[key] = math.floor(a * 100 + 0.5) / 100
		apply()
		refresh()
		save()
	end
	hit.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			setFrom(input.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			setFrom(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
end

local function build()
	-- SETTINGS button: 4th in the left button row (same style as SHOP / JOBS / GIFTS)
	local brow = K.hud.leftCol:FindFirstChild("Buttons")
	local holder = K.new("Frame", { Size = UDim2.fromOffset(66, 94), BackgroundTransparency = 1, LayoutOrder = 4 }, brow)
	local b = K.toy(holder, { Text = "", Color = P.grey, Size = UDim2.fromOffset(66, 66), OnClick = function() UI.TogglePanel("settings") end })
	K.hud.icon(b.face, "settings", 54, UDim2.fromOffset(6, 3)).ZIndex = b.face.ZIndex + 1
	K.text(holder, { Text = "SETTINGS", TextSize = 15, Position = UDim2.fromOffset(-6, 72), Size = UDim2.new(1, 12, 0, 20), TextXAlignment = Enum.TextXAlignment.Center, Outline = 2.5 })

	-- GAME header + 4 rows fit without scrolling (well 462 px); the owner gets the OWNER ONLY section too and the
	-- well scrolls
	local K8 = K.v28
	local owner = OwnerTools.IsOwner()
	local H = owner and 700 or 560
	local function fit()
		return math.min(1, K8.fitScale(W, H + 12))
	end
	local p = K8.panel("settings", "SETTINGS", "settings", W, H, { Fit = fit() })
	K.gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		task.defer(function()
			p.fit.Scale = fit()
		end)
	end)
	local well = K8.well(p.card, UDim2.fromOffset(28, 66), UDim2.fromOffset(W - 56, H - 66 - 30))
	local c = K.new("ScrollingFrame", { Name = "Rows", Position = UDim2.fromOffset(0, 4), Size = UDim2.new(1, 0, 1, -8), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 8, ScrollBarImageColor3 = P.white, ScrollBarImageTransparency = 0.25, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y, ZIndex = 2 }, well)
	K.list(c, Enum.FillDirection.Vertical, 12)
	K.new("UIPadding", { PaddingTop = UDim.new(0, 12), PaddingBottom = UDim.new(0, 16), PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, owner and 14 or 8) }, c)

	header(c, 1, "blue", "GAME", nil)
	slider(c, 2, "music", "MUSIC", "music", "pink", Color3.fromRGB(255, 138, 216), Color3.fromRGB(255, 79, 160))
	slider(c, 3, "sfx", "SOUND EFFECTS", "sparkle", "orange", Color3.fromRGB(255, 211, 106), Color3.fromRGB(255, 138, 26))
	for i, s in ipairs(SWITCHES) do
		local key = s[1]
		local look = SWITCH_LOOK[key] or { string.upper(s[2]), nil, "sparkle", "blue" }
		local r = row(c, 3 + i, false, look[3], look[4], look[1], look[2])
		widgets[key] = {
			btn = toggle(r, function()
				cur[key] = not cur[key]
				apply()
				refresh()
				save()
			end),
		}
	end
	if owner then
		header(c, 10, "red", "OWNER ONLY", "crown")
		for i, ownerRow in ipairs(OWNER_ROWS) do
			local key = ownerRow[1]
			local r = row(c, 10 + i, true, ownerRow[4], ownerRow[5], ownerRow[2], ownerRow[3])
			ownerWidgets[key] = toggle(r, function()
				local want = not ownerValue(key)
				if key == "hide" then
					OwnerTools.SetHidden(want)
				else
					ownerPending[key] = want
					OwnerTools.Request(key, want)
					-- no answer (refused / lost): show the server's state again
					task.delay(3, function()
						if ownerPending[key] == want then
							ownerPending[key] = nil
							refreshOwner()
						end
					end)
				end
				refreshOwner()
			end)
		end
		OwnerTools.Changed.Event:Connect(refreshOwner)
		K.store.Changed.Event:Connect(function()
			-- the server's answer arrived (a refused switch falls back after 3 s, above)
			local o = K.store.State and K.store.State.owner
			for k, v in pairs(ownerPending) do
				if o and (o[k] == true) == v then
					ownerPending[k] = nil
				end
			end
			refreshOwner()
		end)
		refreshOwner()
	end
	refresh()
end

function Settings.Start(ui)
	UI = ui
	K = UI.Kit()
	P = K.P
	build()
	apply()
	-- the saved settings arrive with the first state from the server
	local function load()
		local st = K.store.State
		if not loaded and st and type(st.settings) == "table" then
			loaded = true
			for k, v in pairs(st.settings) do
				-- guide / shake / fov have no switch any more: always on (an old saved "false" would be stuck)
				if cur[k] ~= nil and type(v) == type(cur[k]) and k ~= "guide" and k ~= "shake" and k ~= "fov" then
					cur[k] = v
				end
			end
			apply()
			refresh()
		end
	end
	K.store.Changed.Event:Connect(load)
	load()
end

return Settings
