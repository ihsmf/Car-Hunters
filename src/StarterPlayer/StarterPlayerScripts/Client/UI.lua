-- CAR HUNTERS UI (design: Figma "CAR HUNTERS — Game UI"). Toy buttons, cartoon fonts, no purple.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContentProvider = game:GetService("ContentProvider")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Strings = require(Shared:WaitForChild("Strings"))
local Util = require(Shared:WaitForChild("Util"))
local MapConfig = require(Shared:WaitForChild("MapConfig"))
local PartConfig = require(Shared:WaitForChild("PartConfig"))
local Icons = require(Shared:WaitForChild("Icons"))
local CarConfig = require(Shared:WaitForChild("CarConfig"))
local EconomyConfig = require(Shared:WaitForChild("EconomyConfig"))
local TrapConfig = require(Shared:WaitForChild("TrapConfig"))
local VehicleFactory = require(Shared:WaitForChild("VehicleFactory"))
local RevealFx = require(script.Parent:WaitForChild("RevealFx"))

local T = Strings.T
local C = Color3.fromRGB
local HEAD = Enum.Font.LuckiestGuy
local BODY = Enum.Font.FredokaOne

local P = {
	yellow = C(255, 210, 63), orange = C(255, 138, 31), red = C(255, 59, 59), green = C(52, 208, 88),
	blue = C(46, 168, 255), cyan = C(34, 224, 224), ink = C(27, 31, 42), white = C(255, 255, 255),
	cream = C(255, 246, 224), grey = C(170, 176, 188), muted = C(96, 102, 116),
	-- v23 contours: cards sit on the cream panels as white faces with an ink outline and a tan slab under them,
	-- fields / tracks / counters are recessed into a darker cream inset
	card = C(255, 255, 255), inset = C(236, 228, 210), cardShadow = C(196, 182, 150),
	-- v27 garage: MAX LEVEL buttons and income figures
	gold = C(255, 176, 32), money = C(30, 158, 64),
}
local PART_ICON = {}
for id, p in pairs(PartConfig.Parts) do
	PART_ICON[id] = p.emoji
end
local ZONE_ICON = { city = "🏙️", highway = "🛣️", industrial = "🏭", neon = "🌃", scrapyard = "💀", docks = "🚂", desert = "🏜️", bridge = "🌉",
	airport = "✈️", canyon = "💀", circuit = "🏁", drift = "🌀", storm = "⛈️", rush = "🚦", colosseum = "👑" }
local ZONE_COLOR = { city = P.green, highway = P.blue, industrial = P.red, neon = P.cyan, plaza = P.orange, scrapyard = P.red, docks = P.blue, desert = P.orange,
	bridge = P.cyan, airport = P.blue, canyon = P.red, circuit = P.red, drift = P.cyan, storm = P.blue, rush = P.orange, colosseum = P.yellow }

local UI = {}
local store, actions
local gui, root
local overlay -- v10: pop-ups (reveal, dialogs, checkpoint, trade request, notifications) on one layer scaled like the HUD
local hud, panels = {}, {}
local state = { nearTrap = false, open = nil, sellArm = {} }
local sounds = {}

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props or {}) do
		o[k] = v
	end
	o.Parent = parent
	return o
end
local function corner(o, r)
	return new("UICorner", { CornerRadius = UDim.new(0, r or 16) }, o)
end
local function stroke(o, color, th)
	return new("UIStroke", { Color = color or P.ink, Thickness = th or 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, o)
end
local function lift(c, k)
	return c:Lerp(k > 0 and P.white or C(0, 0, 0), math.abs(k))
end
local function gradient(o, c)
	return new("UIGradient", { Color = ColorSequence.new(lift(c, 0.35), c), Rotation = 90 }, o)
end
local function tween(o, t, props, style, dir)
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end
local function text(parent, props)
	local l = new("TextLabel", {
		BackgroundTransparency = 1, Font = HEAD, TextColor3 = P.white, TextScaled = false, TextSize = 22,
		Size = UDim2.new(1, 0, 0, 28), TextXAlignment = Enum.TextXAlignment.Left,
	}, parent)
	for k, v in pairs(props) do
		if k ~= "Outline" and k ~= "NoFit" then
			l[k] = v
		end
	end
	if props.Outline ~= false and l.Font == HEAD then
		new("UIStroke", { Color = P.ink, Thickness = props.Outline or 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual }, l)
	end
	-- never overflow the frame: fixed-size labels shrink to fit (up to the requested size)
	if l.AutomaticSize == Enum.AutomaticSize.None and not l.TextScaled and props.NoFit ~= true then
		local want = l.TextSize
		l.TextScaled = true
		new("UITextSizeConstraint", { MaxTextSize = want, MinTextSize = math.min(9, want) }, l)
	end
	return l
end
local function clear(f)
	for _, c in ipairs(f:GetChildren()) do
		if not c:IsA("UIListLayout") and not c:IsA("UIGridLayout") and not c:IsA("UIPadding") then
			c:Destroy()
		end
	end
end
local function list(o, dir, gap, ha, va)
	return new("UIListLayout", { FillDirection = dir or Enum.FillDirection.Vertical, Padding = UDim.new(0, gap or 8),
		HorizontalAlignment = ha or Enum.HorizontalAlignment.Left, VerticalAlignment = va or Enum.VerticalAlignment.Top,
		SortOrder = Enum.SortOrder.LayoutOrder }, o)
end

-- Toy button: shadow slab + face with gradient, ink outline, outlined label. Returns api.
local function toy(parent, o)
	local holder = new("Frame", { Name = o.Name or "Toy", BackgroundTransparency = 1, Size = o.Size, Position = o.Position or UDim2.new(),
		AnchorPoint = o.AnchorPoint or Vector2.zero, LayoutOrder = o.LayoutOrder or 0, ZIndex = o.ZIndex or 1 }, parent)
	local depth = o.Depth or 6
	local shadow = new("Frame", { BackgroundColor3 = lift(o.Color, -0.55), Size = UDim2.new(1, 0, 1, -depth), Position = UDim2.fromOffset(0, depth), BorderSizePixel = 0, ZIndex = holder.ZIndex }, holder)
	corner(shadow, o.Radius or 18)
	local face = new("TextButton", { Text = "", AutoButtonColor = false, BackgroundColor3 = P.white, Size = UDim2.new(1, 0, 1, -depth), BorderSizePixel = 0, ZIndex = holder.ZIndex + 1 }, holder)
	corner(face, o.Radius or 18)
	stroke(face, P.ink, 3)
	local grad = gradient(face, o.Color)
	local content = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = face.ZIndex }, face)
	list(content, Enum.FillDirection.Vertical, 0, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	local h = holder.Size.Y.Offset
	local icon
	local imgId = o.Image and Icons.Get(o.Image)
	if imgId then
		-- 3D sticker (Blender render): big, with a clear gap above the label
		content:FindFirstChildOfClass("UIListLayout").Padding = UDim.new(0, 5)
		local sz = math.floor(h * 0.58)
		icon = new("ImageLabel", { Image = imgId, BackgroundTransparency = 1, Size = UDim2.fromOffset(sz, sz), ScaleType = Enum.ScaleType.Fit, ZIndex = face.ZIndex, LayoutOrder = 1 }, content)
	elseif o.Icon then
		icon = text(content, { Text = o.Icon, Font = BODY, TextSize = o.IconSize or math.floor(h * 0.34), Size = UDim2.new(1, 0, 0, math.floor(h * 0.4)), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = face.ZIndex, LayoutOrder = 1 })
	end
	local withIcon = icon ~= nil
	local label = text(content, { Text = o.Text or "", TextSize = o.TextSize or math.floor(h * (withIcon and 0.19 or 0.36)), RichText = true,
		Size = UDim2.new(1, -8, 0, math.floor(h * (withIcon and 0.24 or 0.5))), TextXAlignment = Enum.TextXAlignment.Center, Outline = 2.5, ZIndex = face.ZIndex, LayoutOrder = 2 })
	local sub
	if o.Sub then
		sub = text(content, { Text = o.Sub, Font = BODY, TextSize = o.SubSize or math.floor(h * 0.15), TextColor3 = P.ink, Size = UDim2.new(1, -8, 0, math.floor(h * 0.2)), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = face.ZIndex, LayoutOrder = 3, RichText = true })
	end
	local api = { holder = holder, face = face, label = label, sub = sub, icon = icon, enabled = true, grad = grad, shadow = shadow }
	function api.SetColor(c)
		grad.Color = ColorSequence.new(lift(c, 0.35), c)
		shadow.BackgroundColor3 = lift(c, -0.55)
	end
	function api.SetText(t, s)
		label.Text = t
		if sub and s then
			sub.Text = s
		end
	end
	face.MouseButton1Down:Connect(function()
		face.Position = UDim2.fromOffset(0, depth - 2)
	end)
	local function up()
		face.Position = UDim2.new()
	end
	face.MouseButton1Up:Connect(up)
	face.MouseLeave:Connect(up)
	face.InputEnded:Connect(function(input) -- touch: the finger slid off the button
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			up()
		end
	end)
	face.Activated:Connect(function()
		up()
		if o.OnClick and api.enabled then
			UI.Sfx("click")
			o.OnClick()
		end
	end)
	return api
end

local function pill(parent, txt, color, props)
	local f = new("Frame", { BackgroundColor3 = color, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, props and props.H or 30), BorderSizePixel = 0, LayoutOrder = props and props.LayoutOrder or 0 }, parent)
	corner(f, 30)
	stroke(f, P.ink, 2.5)
	new("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }, f)
	local l = text(f, { Text = txt, TextSize = props and props.TextSize or 18, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), TextXAlignment = Enum.TextXAlignment.Center })
	return f, l
end

local function rarityColor(r)
	return CarConfig.Rarities[r].color
end

-- v27 garage kit ------------------------------------------------------------------------------------------------
-- Mythic (CarConfig prism) fills: pink -> violet -> blue -> teal, left to right
local PRISM = ColorSequence.new({
	ColorSequenceKeypoint.new(0, C(255, 95, 162)), ColorSequenceKeypoint.new(0.34, C(200, 80, 255)),
	ColorSequenceKeypoint.new(0.67, C(91, 140, 255)), ColorSequenceKeypoint.new(1, C(63, 224, 208)),
})
local function isPrism(r)
	return CarConfig.Rarities[r] ~= nil and CarConfig.Rarities[r].prism == true
end
-- a background in the rarity colour (Mythic: the prism gradient)
local function rarityFill(o, r)
	o.BackgroundColor3 = rarityColor(r)
	if isPrism(r) then
		o.BackgroundColor3 = P.white
		new("UIGradient", { Name = "Prism", Color = PRISM }, o)
	end
end

-- flat 24 px UI icons (docs/figma/garage_v27_mock.html, assets/icons/ui_<name>.png, IconIds ui_<name>); without an
-- uploaded id an outlined glyph stands in, so nothing breaks
local UI_GLYPH = { up = "⬆", store = "📦", sell = "$", park = "P", gear = "⚙", wand = "✨", plus = "+", star = "★", star_half = "★", star_empty = "☆", nut = "🔩", close = "X" }
local UI_GLYPH_COLOR = { star = P.yellow, star_half = P.yellow, sell = P.yellow, park = P.blue }
-- uiIcon(parent, name, size, props) -> ImageLabel, set(name)
local function uiIcon(parent, name, size, props)
	local img = new("ImageLabel", { Name = "Icon", BackgroundTransparency = 1, Size = UDim2.fromOffset(size, size), ScaleType = Enum.ScaleType.Fit, Image = "" }, parent)
	for k, v in pairs(props or {}) do
		img[k] = v
	end
	local glyph = text(img, { Name = "Glyph", Text = "", TextSize = math.floor(size * 0.8), Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = img.ZIndex, Outline = 2 })
	local function set(n)
		local id = Icons.Get("ui_" .. n)
		img.Image = id or ""
		glyph.Visible = id == nil
		glyph.Text = UI_GLYPH[n] or "?"
		glyph.TextColor3 = UI_GLYPH_COLOR[n] or P.white
	end
	set(name)
	return img, set
end

-- five stars for a level 0..10 (MaxLevel 10): star i is full at level >= 2i, half at 2i - 1
local function starRow(parent, size, gap, props)
	local f = new("Frame", { Name = "Stars", BackgroundTransparency = 1, Size = UDim2.fromOffset(size * 5 + gap * 4, size) }, parent)
	for k, v in pairs(props or {}) do
		f[k] = v
	end
	list(f, Enum.FillDirection.Horizontal, gap, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	local sets = {}
	for i = 1, 5 do
		local _, set = uiIcon(f, "star_empty", size, { LayoutOrder = i, ZIndex = f.ZIndex })
		sets[i] = set
	end
	return f, function(level)
		for i = 1, 5 do
			sets[i](level >= 2 * i and "star" or (level == 2 * i - 1 and "star_half" or "star_empty"))
		end
	end
end

-- LuckiestGuy sits high in its line box: push the glyphs down a little
local function sink(l, size)
	new("UIPadding", { PaddingTop = UDim.new(0, math.floor(size * 0.12)) }, l)
	return l
end

-- white price chip (or, Round, a count bubble) with an ink outline -> frame, label
local function chip(parent, txt, size, o)
	o = o or {}
	local z = o.ZIndex or 1
	local h = o.H or (size + 8)
	local f = new("Frame", { Name = "Chip", BackgroundColor3 = P.white, BorderSizePixel = 0, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(o.Round and h or 0, h),
		LayoutOrder = o.LayoutOrder or 0, ZIndex = z }, parent)
	corner(f, o.Round and math.floor(h / 2) or 10)
	stroke(f, P.ink, o.Round and 2.5 or 2)
	new("UIPadding", { PaddingLeft = UDim.new(0, 7), PaddingRight = UDim.new(0, 7) }, f)
	list(f, Enum.FillDirection.Horizontal, 0, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	local l = sink(text(f, { Text = txt, TextSize = size, TextColor3 = P.ink, Outline = false, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, h),
		TextXAlignment = Enum.TextXAlignment.Center, ZIndex = z }), size)
	return f, l
end

-- coloured pill with an ink outline and an outlined white label, optional icon in front (rarity badge, gear chip)
local function badge(parent, txt, h, size, o)
	o = o or {}
	local z = o.ZIndex or 1
	local f = new("Frame", { Name = "Badge", BackgroundColor3 = o.Color or P.white, BorderSizePixel = 0, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, h),
		Position = o.Position or UDim2.new(), AnchorPoint = o.AnchorPoint or Vector2.zero, ZIndex = z }, parent)
	if o.Rarity then
		rarityFill(f, o.Rarity)
	end
	corner(f, math.floor(h / 2))
	stroke(f, P.ink, 2.5)
	new("UIPadding", { PaddingLeft = UDim.new(0, o.Pad or 9), PaddingRight = UDim.new(0, o.Pad or 9) }, f)
	list(f, Enum.FillDirection.Horizontal, 3, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	if o.Icon then
		uiIcon(f, o.Icon, o.IconSize or size + 4, { LayoutOrder = 1, ZIndex = z })
	end
	local l = sink(text(f, { Text = txt, TextSize = size, Outline = 2, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, h), LayoutOrder = 2, ZIndex = z }), size)
	return f, l
end

-- htoy(parent, props) -> toy api: a toy button with a row inside (icon, outlined label, white price chip or count
-- bubble); props.Vertical puts the icon above the label. Extra api: SetText(label, chipText|nil), SetIcon(name),
-- SetFlat(bool) (white face + tan slab + ink label: the inactive tab), SetColor(c).
local function htoy(parent, o)
	local t = toy(parent, { Name = o.Name, Text = "", Color = o.Color, Size = o.Size, Position = o.Position, AnchorPoint = o.AnchorPoint, LayoutOrder = o.LayoutOrder,
		ZIndex = o.ZIndex, Depth = o.Depth, Radius = o.Radius, OnClick = o.OnClick })
	t.label.Visible = false
	local z = t.face.ZIndex
	local row = new("Frame", { Name = "Row", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), ZIndex = z }, t.face)
	list(row, o.Vertical and Enum.FillDirection.Vertical or Enum.FillDirection.Horizontal, o.Gap or 8, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	-- shrink icon + label + chip together when a long price ("$1.25M", "LEVEL 2 $600K") would overflow the button
	local rowScale = new("UIScale", { Scale = 1 }, row)
	local rowList = row:FindFirstChildOfClass("UIListLayout")
	local function fitRow()
		local avail = t.face.AbsoluteSize.X - 12
		local s0 = rowScale.Scale
		local natural = rowList.AbsoluteContentSize.X / math.max(s0, 0.01)
		local want = (avail > 0 and natural > 0) and math.clamp(avail / natural, 0.5, 1) or 1
		if math.abs(want - s0) > 0.01 then
			rowScale.Scale = want
		end
	end
	rowList:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(fitRow)
	t.face:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitRow)
	local ts = o.TextSize or 24
	local setIcon
	if o.Icon then
		t.icon, setIcon = uiIcon(row, o.Icon, o.IconSize or math.floor(ts * 1.4), { LayoutOrder = 1, ZIndex = z })
	end
	local lbl = sink(text(row, { Name = "Label", Text = o.Text or "", TextSize = ts, Outline = math.max(2, ts * 0.1), AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, ts + 4), LayoutOrder = 2, ZIndex = z }), ts)
	lbl.Visible = lbl.Text ~= ""
	local lblStroke = lbl:FindFirstChildOfClass("UIStroke")
	local chipF, chipL = chip(row, "", o.ChipSize or math.floor(ts * 0.8), { LayoutOrder = 3, ZIndex = z, Round = o.Bubble, H = o.Bubble and (o.ChipSize or 20) + 16 or nil })
	chipF.Visible = false
	t.text, t.row = lbl, row
	local color, flat = o.Color, false
	local baseSetColor = t.SetColor
	function t.SetColor(c)
		color = c
		if not flat then
			baseSetColor(c)
		end
	end
	function t.SetFlat(on)
		flat = on
		if on then
			t.grad.Color = ColorSequence.new(P.white)
			t.shadow.BackgroundColor3 = P.cardShadow
		else
			baseSetColor(color)
		end
		lbl.TextColor3 = on and P.ink or P.white
		if lblStroke then
			lblStroke.Enabled = not on
		end
	end
	function t.SetText(label, chipText)
		if label then
			lbl.Text = label
			lbl.Visible = label ~= ""
		end
		chipF.Visible = chipText ~= nil
		chipL.Text = chipText or ""
	end
	function t.SetIcon(n)
		if setIcon then
			setIcon(n)
		end
	end
	if o.Chip then
		t.SetText(nil, o.Chip)
	end
	return t
end

-- v23 contours ------------------------------------------------------------------------------------------------
-- card(parent, props) -> content, holder, face, stroke
-- A white face with an ink outline and a tan shadow slab under it (so it reads on the cream panel). Built as a
-- transparent holder (takes Size/Position/AnchorPoint/LayoutOrder/Visible; works inside list and grid layouts,
-- in a grid the cell size wins) with the slab and the face inside; the holder is `Shadow` px taller than Size.
-- props: Size, Position, AnchorPoint, LayoutOrder, ZIndex, Visible, Name, Class ("Frame" / "TextButton"),
--   Color (fill, default P.card), Accent (Color3: left band, or a top strip with AccentTop), AccentSize (8),
--   Radius (14), Stroke (ink thickness 3, 0 = none), StrokeColor, Shadow (4, 0 = none), ShadowColor.
-- With an Accent the face is filled with the accent colour and the returned content frame is the inner body
-- (inset by AccentSize on the accent side); face.BackgroundColor3 then changes the accent.
local function card(parent, o)
	o = o or {}
	local sh = o.Shadow or 4
	local r = o.Radius or 14
	local z = o.ZIndex or 1
	local holder = new("Frame", { Name = o.Name or "Card", BackgroundTransparency = 1, BorderSizePixel = 0, Position = o.Position or UDim2.new(),
		AnchorPoint = o.AnchorPoint or Vector2.zero, LayoutOrder = o.LayoutOrder or 0, ZIndex = z, Visible = o.Visible ~= false }, parent)
	if o.Size then
		holder.Size = UDim2.new(o.Size.X.Scale, o.Size.X.Offset, o.Size.Y.Scale, o.Size.Y.Offset + sh)
	end
	if sh > 0 then
		local slab = new("Frame", { Name = "Shadow", BackgroundColor3 = o.ShadowColor or P.cardShadow, BorderSizePixel = 0, Position = UDim2.fromOffset(0, sh),
			Size = UDim2.new(1, 0, 1, -sh), ZIndex = z }, holder)
		corner(slab, r)
	end
	local face = new(o.Class or "Frame", { Name = "Face", BackgroundColor3 = o.Accent or o.Color or P.card, BorderSizePixel = 0, Size = UDim2.new(1, 0, 1, -sh), ZIndex = z + 1 }, holder)
	if face:IsA("GuiButton") then
		face.AutoButtonColor = false
		if face:IsA("TextButton") then
			face.Text = ""
		end
	end
	corner(face, r)
	local st
	if (o.Stroke or 3) > 0 then
		st = stroke(face, o.StrokeColor or P.ink, o.Stroke or 3)
	end
	local content = face
	if o.Accent then
		-- the body keeps the face's radius: its far corners sit exactly on the face's, the near ones leave a curved band
		local a = o.AccentSize or 8
		content = new("Frame", { Name = "Body", BackgroundColor3 = o.Color or P.card, BorderSizePixel = 0, ZIndex = z + 1,
			Position = o.AccentTop and UDim2.fromOffset(0, a) or UDim2.fromOffset(a, 0), Size = o.AccentTop and UDim2.new(1, 0, 1, -a) or UDim2.new(1, -a, 1, 0) }, face)
		corner(content, r)
	end
	return content, holder, face, st
end

-- inset(parent, props) -> a recessed field (counter, money box, slider track, bar track): darker cream, soft ink rim.
-- props: any properties of the instance plus Class ("Frame" / "TextBox" / "TextButton"), Color, Radius (10), Stroke (2).
local function inset(parent, o)
	o = o or {}
	local f = new(o.Class or "Frame", { BackgroundColor3 = o.Color or P.inset, BorderSizePixel = 0 }, parent)
	if f:IsA("GuiButton") then
		f.AutoButtonColor = false
		if f:IsA("TextButton") then
			f.Text = ""
		end
	end
	for k, v in pairs(o) do
		if k ~= "Class" and k ~= "Color" and k ~= "Radius" and k ~= "Stroke" then
			f[k] = v
		end
	end
	corner(f, o.Radius or 10)
	if (o.Stroke or 2) > 0 then
		new("UIStroke", { Color = P.ink, Thickness = o.Stroke or 2, Transparency = 0.35, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, f)
	end
	return f
end

-- room inside a scrolling list / grid so outlines and shadow slabs of the first and last cards never get clipped
local function padding(o, px, right)
	return new("UIPadding", { PaddingTop = UDim.new(0, px or 8), PaddingBottom = UDim.new(0, (px or 8) + 4), PaddingLeft = UDim.new(0, px or 8),
		PaddingRight = UDim.new(0, right or ((px or 8) + 6)) }, o)
end

-- dialogShell(parent, props) -> card, holder, head
-- The pop-up look shared by every dialog: cream body, 5 px ink outline, a dark drop shadow 6 px under it and, with
-- props.Color, a gradient header strip like the panels (props.Title / TitleSize / HeadH). Put the pop-in UIScale on
-- the holder (it carries the shadow too). props: Size, Position, AnchorPoint (centre), ZIndex, Radius (26), Class,
-- Active, Name.
local function dialogShell(parent, o)
	local z = o.ZIndex or 1
	local r = o.Radius or 26
	local holder = new("Frame", { Name = o.Name or "Dialog", BackgroundTransparency = 1, BorderSizePixel = 0, AnchorPoint = o.AnchorPoint or Vector2.new(0.5, 0.5),
		Position = o.Position or UDim2.fromScale(0.5, 0.5), Size = o.Size, ZIndex = z }, parent)
	local slab = new("Frame", { Name = "Shadow", BackgroundColor3 = P.ink, BackgroundTransparency = 0.35, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 6),
		Size = UDim2.fromScale(1, 1), ZIndex = z }, holder)
	corner(slab, r)
	local cardF = new(o.Class or "Frame", { Name = "Card", BackgroundColor3 = P.cream, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = z + 1 }, holder)
	if cardF:IsA("GuiButton") then
		cardF.AutoButtonColor = false
		if cardF:IsA("TextButton") then
			cardF.Text = ""
		end
	end
	if o.Active ~= nil then
		cardF.Active = o.Active
	end
	corner(cardF, r)
	stroke(cardF, P.ink, 5)
	local head
	if o.Color then
		head = new("Frame", { Name = "Head", Size = UDim2.new(1, 0, 0, o.HeadH or 64), BackgroundColor3 = P.white, BorderSizePixel = 0, ZIndex = z + 2 }, cardF)
		corner(head, r)
		stroke(head, P.ink, 5)
		gradient(head, o.Color)
		if o.Title then
			text(head, { Text = o.Title, TextSize = o.TitleSize or 32, Position = UDim2.fromOffset(20, 0), Size = UDim2.new(1, -40, 1, 0), TextXAlignment = Enum.TextXAlignment.Center,
				ZIndex = z + 3, Outline = 3 })
		end
	end
	return cardF, holder, head
end

local function fitCamera(vp, model, angle)
	local cam = vp.CurrentCamera or new("Camera", { FieldOfView = 38 }, vp)
	vp.CurrentCamera = cam
	local size = model:GetExtentsSize()
	local d = math.max(size.X, size.Z, size.Y * 1.6) * 1.3
	local a = angle or math.rad(35)
	local center = Vector3.new(0, size.Y * 0.45, 0)
	cam.CFrame = CFrame.lookAt(center + Vector3.new(math.cos(a) * d, d * 0.38, math.sin(a) * d), center)
end

local function carViewport(parent, def, props)
	local vp = new("ViewportFrame", { BackgroundTransparency = 1, Ambient = C(200, 200, 210), LightColor = C(255, 250, 240), LightDirection = Vector3.new(-1, -2, -1) }, parent)
	for k, v in pairs(props or {}) do
		vp[k] = v
	end
	local m = VehicleFactory.BuildCar(def, { Low = true })
	m:PivotTo(CFrame.new())
	m.Parent = vp
	fitCamera(vp, m)
	return vp, m
end

---------------------------------------------------------------- v28 cartoon kit
-- docs/figma/v28_garage_mycars_desktop.png: navy-ink outlines, a hard dark slab under every shape (no blur), candy
-- gradient buttons with a gloss, white outlined labels with an ink drop shadow, 3D toy icons (IconIds toy_*).
-- Used by the GARAGE (+ car detail) and SETTINGS panels only: the older toy / htoy / card / panelShell keep their
-- look for every other panel. ZIndexBehavior is Sibling, so the small ZIndex values inside a widget only order its
-- own children.
local TextService = game:GetService("TextService")
local V = {
	ink = C(22, 24, 74), shadow = C(11, 12, 46), money = C(125, 255, 79), hint = C(226, 232, 255), well = C(11, 14, 58), dim = C(8, 12, 46),
}
-- candy styles: top colour, bottom colour, slab colour
local CANDY = {
	green = { C(140, 245, 94), C(34, 179, 58), C(17, 122, 43) },
	blue = { C(116, 212, 255), C(31, 123, 255), C(20, 80, 184) },
	orange = { C(255, 201, 85), C(255, 122, 26), C(185, 71, 10) },
	red = { C(255, 128, 128), C(232, 40, 60), C(154, 18, 38) },
	gold = { C(255, 242, 122), C(255, 179, 0), C(184, 116, 0) },
	purple = { C(217, 155, 255), C(138, 60, 255), C(85, 32, 176) },
	grey = { C(232, 236, 245), C(163, 172, 196), C(100, 108, 136) },
	navy = { C(61, 71, 168), C(30, 36, 102), C(11, 12, 46) },
	cyan = { C(120, 240, 244), C(22, 194, 200), C(10, 118, 128) },
	pink = { C(255, 160, 222), C(255, 79, 160), C(170, 30, 104) },
	off = { C(185, 193, 214), C(124, 134, 163), C(84, 91, 120) },
	game = { C(59, 80, 200), C(34, 44, 134), C(17, 22, 82) },
	owner = { C(138, 69, 214), C(74, 31, 138), C(40, 14, 84) },
}
local function inkStroke(o, th)
	return new("UIStroke", { Color = V.ink, Thickness = th or 5, LineJoinMode = Enum.LineJoinMode.Round, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, o)
end
local function grad2(o, a, b, rot)
	return new("UIGradient", { Color = typeof(a) == "ColorSequence" and a or ColorSequence.new(a, b), Rotation = rot or 90 }, o)
end
-- white -> transparent gloss band (alpha a0 at the top, a1 at the bottom)
local function gloss28(parent, pos, size, r, a0, a1)
	local g = new("Frame", { Name = "Gloss", BackgroundColor3 = P.white, BorderSizePixel = 0, Position = pos, Size = size, ZIndex = 1 }, parent)
	corner(g, r)
	new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1 - a0, 1 - a1) }, g)
	return g
end

-- vlabel(parent, props) -> TextLabel, wrapper. White text, ink outline (~13 % of the size) and an ink copy a few px
-- lower (the drop shadow; follows Text / Visible). props: Text, TextSize, Font, Color, Size, Position, AnchorPoint,
-- LayoutOrder, ZIndex, Name, Auto (width follows the text, for list rows), AlignX, Wrapped, Truncate, RichText,
-- NoFit (no shrink-to-fit), Stroke (thickness, 0 = none), Drop (px, 0 = none).
local function vlabel(parent, o)
	local size = o.TextSize or 24
	local font = o.Font or HEAD
	local auto = o.Auto == true
	local h = o.Size and o.Size.Y.Offset or (size + 8)
	local wrap = new("Frame", { Name = o.Name or "Label", BackgroundTransparency = 1, BorderSizePixel = 0, Size = o.Size or UDim2.fromOffset(0, h), Position = o.Position or UDim2.new(),
		AnchorPoint = o.AnchorPoint or Vector2.zero, LayoutOrder = o.LayoutOrder or 0, ZIndex = o.ZIndex or 1,
		AutomaticSize = auto and Enum.AutomaticSize.X or Enum.AutomaticSize.None }, parent)
	local st = o.Stroke or math.max(2.5, size * 0.13)
	local drop = o.Drop or math.clamp(math.floor(size * 0.08 + 0.5), 2, 5)
	local function mk(isDrop)
		local l = new("TextLabel", { Name = isDrop and "Drop" or "Text", BackgroundTransparency = 1, Font = font, Text = o.Text or "", TextSize = size,
			TextColor3 = isDrop and V.ink or (o.Color or P.white), RichText = o.RichText == true, TextWrapped = o.Wrapped == true,
			TextXAlignment = o.AlignX or Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center,
			TextTruncate = o.Truncate and Enum.TextTruncate.AtEnd or Enum.TextTruncate.None, Position = UDim2.fromOffset(0, isDrop and drop or 0),
			Size = auto and UDim2.fromOffset(0, h) or UDim2.fromScale(1, 1), AutomaticSize = auto and Enum.AutomaticSize.X or Enum.AutomaticSize.None,
			ZIndex = isDrop and 1 or 2 }, wrap)
		if st > 0 then
			new("UIStroke", { Color = V.ink, Thickness = st, LineJoinMode = Enum.LineJoinMode.Round, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual }, l)
		end
		if font == HEAD then -- LuckiestGuy sits high in its line box
			new("UIPadding", { PaddingTop = UDim.new(0, math.floor(size * 0.12)) }, l)
		end
		if not auto and o.NoFit ~= true then
			l.TextScaled = true
			new("UITextSizeConstraint", { MaxTextSize = size, MinTextSize = math.min(9, size) }, l)
		end
		return l
	end
	local sh = drop > 0 and mk(true) or nil
	local l = mk(false)
	if sh then
		l:GetPropertyChangedSignal("Text"):Connect(function()
			sh.Text = l.Text
		end)
	end
	l:GetPropertyChangedSignal("Visible"):Connect(function()
		wrap.Visible = l.Visible
	end)
	return l, wrap
end

-- 3D toy icons (IconIds toy_*); without an uploaded id the older flat ui_* icon, else an outlined glyph
local TOY_ID = {
	up = "toy_upgrade", store = "toy_store_box", sell = "toy_sell", park = "toy_park", gear = "toy_gear", wand = "toy_wand", plus = "toy_plus",
	star = "toy_star_full", star_half = "toy_star_half", star_empty = "toy_star_empty", close = "toy_close", coin = "toy_coin", cash = "toy_cash_rate",
	bag = "toy_money_bag", garage = "toy_garage", car = "toy_car_toy", slot = "toy_slot", settings = "toy_settings", shield = "toy_shield",
	sprout = "toy_sprout", eye = "toy_eye", lock = "toy_lock", crown = "toy_crown", trophy = "toy_trophy", sparkle = "toy_sparkle",
}
local TOY_UI = { up = "ui_up", store = "ui_store", sell = "ui_sell", bag = "ui_sell", park = "ui_park", gear = "ui_gear", wand = "ui_wand", plus = "ui_plus",
	star = "ui_star", star_half = "ui_star_half", star_empty = "ui_star_empty", close = "ui_close", coin = "coin", garage = "garage", settings = "settings" }
local TOY_GLYPH = { up = "⬆", store = "📦", sell = "$", bag = "$", coin = "$", cash = "$", park = "P", slot = "P", gear = "⚙", wand = "✨", plus = "+", star = "★",
	star_half = "★", star_empty = "☆", close = "X", garage = "🏠", car = "🚗", settings = "⚙", shield = "🛡", sprout = "🌱", eye = "👁", lock = "🔒",
	crown = "👑", trophy = "🏆", sparkle = "✦", music = "♪" }
local TOY_GLYPH_COLOR = { star = P.yellow, star_half = P.yellow, coin = P.yellow, sparkle = P.yellow, sell = C(125, 255, 79), bag = C(125, 255, 79), park = P.blue }
-- toyIcon(parent, name, size, props) -> ImageLabel, set(name)
local function toyIcon(parent, name, size, props)
	local img = new("ImageLabel", { Name = "Icon", BackgroundTransparency = 1, Size = UDim2.fromOffset(size, size), ScaleType = Enum.ScaleType.Fit, Image = "" }, parent)
	for k, v in pairs(props or {}) do
		img[k] = v
	end
	local glyph = new("TextLabel", { Name = "Glyph", BackgroundTransparency = 1, Font = HEAD, Text = "", TextScaled = true, TextColor3 = P.white, Size = UDim2.fromScale(1, 1),
		Visible = false }, img)
	new("UIStroke", { Color = V.ink, Thickness = math.max(2, math.floor(size * 0.07)), ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual }, glyph)
	local function set(n)
		local id = Icons.Get(TOY_ID[n] or n) or (TOY_UI[n] and Icons.Get(TOY_UI[n])) or nil
		img.Image = id or ""
		glyph.Visible = id == nil
		glyph.Text = TOY_GLYPH[n] or "?"
		glyph.TextColor3 = TOY_GLYPH_COLOR[n] or P.white
	end
	set(name)
	return img, set
end

-- five toy stars for a level 0..10 (star i full at level >= 2i, half at 2i - 1)
local function starRow28(parent, size, gap, props)
	local f = new("Frame", { Name = "Stars", BackgroundTransparency = 1, Size = UDim2.fromOffset(size * 5 + gap * 4, size) }, parent)
	for k, v in pairs(props or {}) do
		f[k] = v
	end
	list(f, Enum.FillDirection.Horizontal, gap, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	local sets = {}
	for i = 1, 5 do
		local _, set = toyIcon(f, "star_empty", size, { LayoutOrder = i })
		sets[i] = set
	end
	return f, function(level)
		for i = 1, 5 do
			sets[i](level >= 2 * i and "star" or (level == 2 * i - 1 and "star_half" or "star_empty"))
		end
	end
end

-- stars on an ink pill -> frame, setLevel
local function starsPill(parent, size, props)
	local pad = math.max(4, math.floor(size * 0.3))
	local f = new("Frame", { Name = "StarsPill", BackgroundColor3 = V.ink, BackgroundTransparency = 0.2, BorderSizePixel = 0, Size = UDim2.fromOffset(size * 5 + 8 + pad * 2, size + pad) }, parent)
	for k, v in pairs(props or {}) do
		f[k] = v
	end
	corner(f, 999)
	local _, set = starRow28(f, size, 2, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
	return f, set
end

-- shrinks a list row (UIScale) so its content never runs past the row's width
local function fitRow(row, layout, minScale)
	local rs = new("UIScale", { Scale = 1 }, row)
	local function fit()
		local avail = row.AbsoluteSize.X
		local natural = layout.AbsoluteContentSize.X
		local want = (avail > 0 and natural > 0) and math.clamp(avail / natural, minScale or 0.5, 1) or 1
		if math.abs(want - rs.Scale) > 0.01 then
			rs.Scale = want
		end
	end
	layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(fit)
	row:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	return rs
end

-- red count badge (white rim + ink ring) -> frame, label
local function countBadge(parent, size, props)
	local ring = new("Frame", { Name = "Count", BackgroundColor3 = V.ink, BorderSizePixel = 0, Size = UDim2.fromOffset(size + 6, size + 6) }, parent)
	for k, v in pairs(props or {}) do
		ring[k] = v
	end
	corner(ring, 999)
	local dot = new("Frame", { BackgroundColor3 = P.white, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size - 6, size - 6) }, ring)
	corner(dot, 999)
	grad2(dot, C(255, 107, 107), C(224, 24, 46))
	new("UIStroke", { Color = P.white, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, dot)
	local l = vlabel(dot, { Text = "", TextSize = math.floor(size * 0.55), Size = UDim2.fromScale(1, 1), AlignX = Enum.TextXAlignment.Center, Drop = 0, Stroke = 2 })
	return ring, l
end

-- 2-row checker strip in ink 22 % (cols cells per row, half of them filled)
local function checker28(parent, w, h, cols, props)
	local f = new("Frame", { Name = "Checker", BackgroundTransparency = 1, Size = UDim2.fromOffset(w, h) }, parent)
	for k, v in pairs(props or {}) do
		f[k] = v
	end
	local cw, rh = w / cols, math.floor(h / 2)
	for row = 0, 1 do
		for col = row, cols - 1, 2 do
			new("Frame", { BackgroundColor3 = V.ink, BackgroundTransparency = 0.78, BorderSizePixel = 0, Position = UDim2.fromOffset(math.floor(col * cw), row * rh),
				Size = UDim2.fromOffset(math.ceil(cw), rh) }, f)
		end
	end
	return f
end

-- candy(parent, props) -> api. Candy button: top->bottom gradient, 5 px ink outline, gloss on the top 42 %, a slab
-- in the darker colour under it; a row inside (toy icon, outlined label, ink price chip). props: Size (the face;
-- the holder is Depth px taller), Position, AnchorPoint, LayoutOrder, ZIndex, Name, Style (CANDY key), Icon,
-- IconSize, Text, TextSize, ChipSize, Chip, Badge (count badge size), Round, Vertical, Gap, Depth, OnClick.
-- api: holder, face, label, SetColor(style), SetText(label|nil, chip|nil), SetIcon(name), SetBadge(text|nil).
local function candy(parent, o)
	local style = CANDY[o.Style] and o.Style or "blue"
	local w, h = o.Size.X.Offset, o.Size.Y.Offset
	local depth = o.Depth or (h >= 60 and 8 or 6)
	local r = o.Round and math.floor(h / 2) or math.min(math.floor(h / 2), o.Radius or 22)
	local holder = new("Frame", { Name = o.Name or "Candy", BackgroundTransparency = 1, Size = UDim2.fromOffset(w, h + depth), Position = o.Position or UDim2.new(),
		AnchorPoint = o.AnchorPoint or Vector2.zero, LayoutOrder = o.LayoutOrder or 0, ZIndex = o.ZIndex or 1 }, parent)
	local press = new("UIScale", {}, holder)
	local slab = new("Frame", { Name = "Slab", BackgroundColor3 = CANDY[style][3], BorderSizePixel = 0, Position = UDim2.fromOffset(0, depth), Size = UDim2.fromOffset(w, h), ZIndex = 1 }, holder)
	corner(slab, r)
	inkStroke(slab, 5)
	local face = new("TextButton", { Name = "Face", Text = "", AutoButtonColor = false, BackgroundColor3 = P.white, BorderSizePixel = 0, Size = UDim2.fromOffset(w, h), ZIndex = 2 }, holder)
	corner(face, r)
	inkStroke(face, 5)
	local grad = grad2(face, CANDY[style][1], CANDY[style][2])
	local gi = math.max(5, math.floor(r * 0.45))
	gloss28(face, UDim2.fromOffset(gi, 3), UDim2.new(1, -2 * gi, 0.42, -3), math.max(4, math.floor(r * 0.6)), 0.8, 0.1)
	local row = new("Frame", { Name = "Row", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -math.min(18, math.floor(h * 0.3)), 1, 0), ZIndex = 2 }, face)
	local layout = list(row, o.Vertical and Enum.FillDirection.Vertical or Enum.FillDirection.Horizontal, o.Gap or math.floor(h * (o.Vertical and 0.02 or 0.12)),
		Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	fitRow(row, layout)
	local ts = o.TextSize or math.floor(h * 0.4)
	local icon, setIcon
	if o.Icon then
		icon, setIcon = toyIcon(row, o.Icon, o.IconSize or math.floor(h * 0.62), { LayoutOrder = 1 })
	end
	local lbl = vlabel(row, { Auto = true, Text = o.Text or "", TextSize = ts, Size = UDim2.fromOffset(0, ts + 8), LayoutOrder = 2 })
	lbl.Visible = lbl.Text ~= ""
	-- price chip: ink 88 %, fully rounded, 75 % of the label size
	local cs = o.ChipSize or math.floor(ts * 0.75)
	local chipF = new("Frame", { Name = "Chip", BackgroundColor3 = V.ink, BackgroundTransparency = 0.12, BorderSizePixel = 0, AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, cs + 12), LayoutOrder = 3, Visible = false }, row)
	corner(chipF, 999)
	new("UIPadding", { PaddingLeft = UDim.new(0, 9), PaddingRight = UDim.new(0, 9) }, chipF)
	local chipL = vlabel(chipF, { Auto = true, Text = "", TextSize = cs, Size = UDim2.fromOffset(0, cs + 12), Drop = 0, Stroke = 0 })
	local api = { holder = holder, face = face, label = lbl, text = lbl, row = row, icon = icon, enabled = true, style = style, slab = slab, grad = grad }
	function api.SetColor(s)
		if CANDY[s] and s ~= api.style then
			api.style = s
			grad.Color = ColorSequence.new(CANDY[s][1], CANDY[s][2])
			slab.BackgroundColor3 = CANDY[s][3]
		end
	end
	function api.SetText(label, chipText)
		if label then
			lbl.Text = label
			lbl.Visible = label ~= ""
		end
		chipF.Visible = chipText ~= nil
		chipL.Text = chipText or ""
	end
	function api.SetIcon(n)
		if setIcon then
			setIcon(n)
		end
	end
	local badgeL
	if o.Badge then
		api.badge, badgeL = countBadge(holder, o.Badge, { Position = UDim2.new(1, -math.floor(o.Badge * 0.74), 0, -math.floor(o.Badge * 0.37)), ZIndex = 5, Visible = false })
	end
	function api.SetBadge(t)
		if api.badge then
			api.badge.Visible = t ~= nil
			badgeL.Text = t or ""
		end
	end
	if o.Chip then
		api.SetText(nil, o.Chip)
	end
	local function up()
		face.Position = UDim2.new()
		if press.Scale < 1 then
			tween(press, 0.16, { Scale = 1 }, Enum.EasingStyle.Back)
		end
	end
	face.MouseButton1Down:Connect(function()
		face.Position = UDim2.fromOffset(0, depth - 2)
		press.Scale = 0.95
	end)
	face.MouseButton1Up:Connect(up)
	face.MouseLeave:Connect(up)
	face.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			up()
		end
	end)
	face.Activated:Connect(function()
		up()
		if o.OnClick and api.enabled then
			UI.Sfx("click")
			o.OnClick()
		end
	end)
	return api
end

-- 12 soft diagonal white stripes (8 %): 3 full-size frames with a stepped UIGradient each (no rotated frames to clip)
local function stripes28(parent, r)
	local i = 0
	for _ = 1, 3 do
		local kp = { NumberSequenceKeypoint.new(0, 1) }
		for _ = 1, 4 do
			local a = 0.03 + i * 0.08
			table.insert(kp, NumberSequenceKeypoint.new(a, 1))
			table.insert(kp, NumberSequenceKeypoint.new(a + 0.004, 0.92))
			table.insert(kp, NumberSequenceKeypoint.new(a + 0.03, 0.92))
			table.insert(kp, NumberSequenceKeypoint.new(a + 0.034, 1))
			i = i + 1
		end
		table.insert(kp, NumberSequenceKeypoint.new(1, 1))
		local f = new("Frame", { Name = "Stripes", BackgroundColor3 = P.white, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = 1 }, parent)
		corner(f, r)
		new("UIGradient", { Rotation = 45, Transparency = NumberSequence.new(kp) }, f)
	end
end

-- the title ribbon: gold body (tilted -2 deg) on a slab, notched orange tails behind, checker strip, gloss, toy icon,
-- sparkles at the corners -> { holder, title }
local function ribbon28(parent, title, iconName, fs, maxW)
	local h = fs + 30
	local function measure(size)
		local tw = TextService:GetTextSize(title, size, HEAD, Vector2.new(4000, 400)).X
		local isz = iconName and math.floor(size * 1.3) or 0
		return tw + (iconName and isz + 12 or 0) + 2 * math.floor(h * 0.42), isz
	end
	local bw, isz = measure(fs)
	while maxW and bw > maxW and fs > 16 do
		fs = fs - 2
		bw, isz = measure(fs)
	end
	local holder = new("Frame", { Name = "Ribbon", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(bw, h), Rotation = -2, ZIndex = 10 }, parent)
	-- swallow-tail flags: two halves per side splay apart at the outer end (the notch)
	local tw, th = math.floor(h * 1.05), math.floor(h * 0.4)
	for side = -1, 1, 2 do
		for half = -1, 1, 2 do
			local t = new("Frame", { Name = "Tail", BackgroundColor3 = C(217, 88, 26), BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(side < 0 and 0 or 1, side * math.floor(tw * 0.42), 0, math.floor(h * 0.62) + half * math.floor(th * 0.42)), Size = UDim2.fromOffset(tw, th),
				Rotation = -side * half * 9, ZIndex = 1 }, holder)
			corner(t, 6)
			inkStroke(t, 6)
		end
	end
	local r = math.floor(h * 0.3)
	local slab = new("Frame", { Name = "Slab", BackgroundColor3 = C(196, 92, 14), BorderSizePixel = 0, Position = UDim2.fromOffset(0, 7), Size = UDim2.fromScale(1, 1), ZIndex = 2 }, holder)
	corner(slab, r)
	inkStroke(slab, 7)
	local body = new("Frame", { Name = "Body", BackgroundColor3 = P.white, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = 3 }, holder)
	corner(body, r)
	inkStroke(body, 7)
	grad2(body, C(255, 230, 92), C(255, 154, 31))
	local cell = math.max(4, math.floor(h / 16))
	checker28(body, bw - 2 * r, cell * 2, 16, { Position = UDim2.new(0, r, 1, -(cell * 2 + 5)), ZIndex = 1 })
	gloss28(body, UDim2.fromOffset(r, 4), UDim2.new(1, -2 * r, 0.36, 0), math.floor(r * 0.7), 0.85, 0.05)
	local row = new("Frame", { Name = "Row", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, -4), ZIndex = 2 }, body)
	list(row, Enum.FillDirection.Horizontal, 12, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	if iconName then
		toyIcon(row, iconName, isz, { LayoutOrder = 1 })
	end
	local lbl = vlabel(row, { Auto = true, Text = title, TextSize = fs, Size = UDim2.fromOffset(0, fs + 10), LayoutOrder = 2, Drop = math.clamp(math.floor(fs * 0.09), 3, 5) })
	for i, s in ipairs({ { 30, -16, -18 }, { 22, bw - 4, -14 }, { 16, bw + 6, h - 6 } }) do
		local k = h / 80
		toyIcon(holder, "sparkle", math.floor(s[1] * math.max(k, 0.7)), { Name = "Sparkle" .. i, Position = UDim2.fromOffset(s[2], s[3]), ZIndex = 6 })
	end
	return { holder = holder, title = lbl, h = h }
end

-- shell28(host, props) -> body, holder, ribbon. The v28 pop-up: blue -> violet body (45 deg), 8 px ink outline, a
-- hard slab 12 px under it, 12 diagonal stripes, a top gloss band, the title ribbon over the top edge and a red
-- round close button overhanging the top-right corner. props: W, H, Title, Icon, TitleSize, Compact, OnClose, ZIndex.
local function shell28(host, o)
	local W, H, ph = o.W, o.H, o.Compact
	local r = ph and 34 or 40
	local th = ph and 7 or 8
	local holder = new("Frame", { Name = "Shell", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(W, H), ZIndex = o.ZIndex or 21 }, host)
	local slab = new("Frame", { Name = "Slab", BackgroundColor3 = V.shadow, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 12), Size = UDim2.fromScale(1, 1), ZIndex = 1 }, holder)
	corner(slab, r)
	inkStroke(slab, th)
	local body = new("TextButton", { Name = "Card", Text = "", AutoButtonColor = false, BackgroundColor3 = P.white, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = 2 }, holder)
	corner(body, r)
	inkStroke(body, th)
	grad2(body, C(91, 140, 255), C(123, 63, 242), 45)
	stripes28(body, r)
	gloss28(body, UDim2.fromOffset(16, 10), UDim2.new(1, -32, 0, math.min(90, math.floor(H * 0.14))), r - 10, 0.4, 0)
	local rib = ribbon28(body, o.Title, o.Icon, o.TitleSize or (ph and 34 or 50), W - (ph and 130 or 240))
	rib.holder.Position = UDim2.new(0.5, 0, 0, ph and 0 or -2)
	local cs = ph and 60 or 76
	candy(body, { Name = "Close", Style = "red", Round = true, Text = "X", TextSize = math.floor(cs * 0.5), Size = UDim2.fromOffset(cs, cs), Depth = 6,
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, ph and -14 or -18, 0, ph and 10 or 14), ZIndex = 11, OnClick = o.OnClose })
	return body, holder, rib
end

-- pop-in: 0.85 -> 1.05 -> 1 (Back) and the ribbon drops in from above
local function popIn28(sc, rib, rest)
	sc.Scale = 0.85
	local a = tween(sc, 0.12, { Scale = 1.05 })
	a.Completed:Connect(function(state0)
		if state0 == Enum.PlaybackState.Completed then
			tween(sc, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
		end
	end)
	if rib then
		rib.holder.Position = rest - UDim2.fromOffset(0, 48)
		tween(rib.holder, 0.45, { Position = rest }, Enum.EasingStyle.Back)
	end
end

-- panel28(name, title, icon, w, h, props) -> panels[name] (root, card, content, scale, fit, onOpen): a v28 panel on a
-- blue-tinted dim; props: Compact, Fit (UIScale on a wrapper), TitleSize
local function panel28(name, title, iconName, w, h, o)
	o = o or {}
	local dim = new("TextButton", { Name = name, Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), BackgroundColor3 = V.dim, BackgroundTransparency = 0.42,
		Visible = false, ZIndex = 20 }, root)
	dim.Activated:Connect(function()
		UI.TogglePanel(nil)
	end)
	local host, fit = dim, nil
	if o.Fit then
		host = new("Frame", { Name = "Fit", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(w, h), ZIndex = 20 }, dim)
		fit = new("UIScale", { Scale = o.Fit }, host)
	end
	local body, shell, rib = shell28(host, { W = w, H = h, Title = title, Icon = iconName, Compact = o.Compact, TitleSize = o.TitleSize, OnClose = function()
		UI.TogglePanel(nil)
	end })
	local sc = new("UIScale", {}, shell)
	local rest = rib.holder.Position
	panels[name] = { root = dim, card = body, content = body, scale = sc, fit = fit, ribbon = rib, onOpen = function()
		popIn28(sc, rib, rest)
	end }
	return panels[name]
end

-- the scroll well: navy 45 %, ink outline, rounded
local function well28(parent, pos, size)
	local f = new("Frame", { Name = "Well", BackgroundColor3 = V.well, BackgroundTransparency = 0.55, BorderSizePixel = 0, Position = pos, Size = size, ZIndex = 3 }, parent)
	corner(f, 28)
	inkStroke(f, 5)
	return f
end

---------------------------------------------------------------- sound / toasts
function UI.Sfx(name)
	if name == "soft" then
		name = "step" -- the quiet two-note chime (ElevenLabs) is the one calm "done" sound
	end
	local s = sounds[name]
	if s then
		s:Play()
	end
end
-- two volume groups for the Settings sliders: SFX (every UI/game sound) and Music
local function soundGroup(name, vol)
	local g = SoundService:FindFirstChild(name) or new("SoundGroup", { Name = name, Volume = vol }, SoundService)
	return g
end
UI.SfxGroup = soundGroup("SFX", 0.8)
UI.MusicGroup = soundGroup("Music", 0.5)
local function makeSound(name, id, vol, speed)
	sounds[name] = new("Sound", { Name = "UI_" .. name, SoundId = id, Volume = vol or 0.5, PlaybackSpeed = speed or 1, SoundGroup = UI.SfxGroup }, SoundService)
end

local KIND_COLOR = { good = P.green, error = P.red, warn = P.orange, info = P.blue }
-- Notifications (v10): one queue for every top message. Max 3 on screen, the same text within its lifetime merges
-- into "x2" instead of stacking, items move with their own position tweens (no list-layout snapping), and the
-- whole pill (background, text AND outline) fades before it is destroyed.
-- v16: small pills at the top centre, under the zone banner, max 2 at once
local notes = { items = {}, queue = {}, top = 50 }
local NOTE_H, NOTE_GAP, NOTE_MAX, NOTE_LIFE = 28, 6, 2, 2.8

local function noteY(i)
	-- with a panel open the lane sits above the panel card, so a message never covers the button just pressed
	-- dialogs (confirm, checkpoint) also push the lane to the very top so it never covers their buttons
	-- below the tutorial card on garage steps; with a panel up the banner is hidden and the lane sits at the very top,
	-- above the panel's title
	local top = hud.tutInPanel and 116 or (state.open and 6 or notes.top)
	return top + (i - 1) * (NOTE_H + NOTE_GAP)
end

local function noteLayout()
	for i, it in ipairs(notes.items) do
		tween(it.f, 0.22, { Position = UDim2.new(0.5, 0, 0, noteY(i)) })
	end
end

local noteShow
local function noteRemove(it)
	if it.dead then
		return
	end
	it.dead = true
	for i, x in ipairs(notes.items) do
		if x == it then
			table.remove(notes.items, i)
			break
		end
	end
	tween(it.f, 0.25, { BackgroundTransparency = 1 })
	tween(it.l, 0.25, { TextTransparency = 1 })
	tween(it.stroke, 0.25, { Transparency = 1 })
	for _, st in ipairs(it.l:GetChildren()) do
		if st:IsA("UIStroke") then
			tween(st, 0.25, { Transparency = 1 })
		end
	end
	task.delay(0.27, function()
		it.f:Destroy()
	end)
	noteLayout()
	local nextOne = table.remove(notes.queue, 1)
	while nextOne and (os.clock() - (nextOne.at or 0) > 4 or (state.notesOff and nextOne.kind ~= "error" and nextOne.kind ~= "warn")) do
		nextOne = table.remove(notes.queue, 1) -- stale ("Not enough money" 8 s later helps nobody)
	end
	if nextOne then
		noteShow(nextOne.msg, nextOne.kind, nextOne.n, nextOne.silent)
	end
end

local function noteLabel(it)
	return it.n > 1 and (it.msg .. "   x" .. it.n) or it.msg
end

noteShow = function(msg, kind, n, silent)
	local f = new("TextButton", { Name = "Note", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, noteY(#notes.items + 1) - 10), AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, NOTE_H), BackgroundColor3 = KIND_COLOR[kind] or P.blue, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 50 }, hud.toasts)
	corner(f, 14)
	local st = stroke(f, P.ink, 2)
	st.Transparency = 1
	new("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }, f)
	local l = text(f, { Text = msg, TextSize = 15, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), ZIndex = 51, TextTransparency = 1 })
	local it = { f = f, l = l, stroke = st, msg = msg, kind = kind, n = n or 1, expire = os.clock() + NOTE_LIFE, born = os.clock() }
	l.Text = noteLabel(it)
	table.insert(notes.items, it)
	f.Activated:Connect(function() -- tap a message to hide it right away
		noteRemove(it)
	end)
	tween(f, 0.2, { BackgroundTransparency = 0 })
	tween(l, 0.2, { TextTransparency = 0 })
	tween(st, 0.2, { Transparency = 0 })
	noteLayout()
	if not silent then
		UI.Sfx(kind == "error" and "err" or "ping")
	end
end

-- silent = no ping (e.g. a message that comes with its own sound); notifications can be switched off in Settings
-- (errors still show: the player must know why an action failed)
function UI.Toast(msg, kind, silent)
	msg = tostring(msg)
	if state.notesOff and kind ~= "error" and kind ~= "warn" then
		return
	end
	-- same message already on screen or waiting: count it instead of adding another pill
	for _, it in ipairs(notes.items) do
		if not it.dead and it.msg == msg then
			it.n = it.n + 1
			it.l.Text = noteLabel(it)
			-- refresh, but never longer than 6 s in total and not while others are waiting
			it.expire = #notes.queue > 0 and it.expire or math.min(os.clock() + NOTE_LIFE, it.born + 6)
			return
		end
	end
	for _, q in ipairs(notes.queue) do
		if q.msg == msg then
			q.n = q.n + 1
			return
		end
	end
	if #notes.items >= NOTE_MAX then
		table.insert(notes.queue, { msg = msg, kind = kind, n = 1, at = os.clock(), silent = silent })
		while #notes.queue > 5 do
			table.remove(notes.queue, 1) -- a burst: drop the oldest waiting messages
		end
		-- make room soon: the oldest one leaves early
		local oldest = notes.items[1]
		oldest.expire = math.min(oldest.expire, os.clock() + 0.6)
		return
	end
	noteShow(msg, kind, 1, silent)
end

-- a modal dialog (confirm, checkpoint) is up: the notification lane moves to the very top
-- counted: a confirm over the checkpoint card, or a confirm replacing another one, keeps the flag right
local dialogDepth = 0
function UI.SetDialog(on)
	dialogDepth = math.max(0, dialogDepth + (on and 1 or -1))
	state.dialog = dialogDepth > 0 or nil
	noteLayout()
end

function UI.SetNotificationsEnabled(on)
	if state.notesOff == not on then
		return -- unchanged (called on every settings change)
	end
	state.notesOff = not on
	if not on then
		-- drop waiting messages first (errors/warnings stay), then hide what is on screen
		local keep = {}
		for _, q in ipairs(notes.queue) do
			if q.kind == "error" or q.kind == "warn" then
				table.insert(keep, q)
			end
		end
		notes.queue = keep
		for _, it in ipairs(table.clone(notes.items)) do
			if it.kind ~= "error" and it.kind ~= "warn" then
				noteRemove(it)
			end
		end
	end
end

task.spawn(function()
	while true do
		task.wait(0.1)
		pcall(function()
			local now = os.clock()
			-- no table copy every tick: collect the expired ones first (noteRemove edits notes.items), usually none
			local due
			for _, it in ipairs(notes.items) do
				if state.cine then
					it.expire = math.max(it.expire, now + 0.5) -- hidden during cinematics: keep it for afterwards
				elseif now >= it.expire then
					due = due or {}
					table.insert(due, it)
				end
			end
			if due then
				for _, it in ipairs(due) do
					noteRemove(it)
				end
			end
		end)
	end
end)

function UI.Notify(payload)
	if type(payload) ~= "table" then
		return
	end
	local SILENT = { banked = true, banked2 = true, contractDone = true, contractsDone = true, dailyClaimed = true, chestClaimed = true }
	UI.Toast(T("n_" .. tostring(payload.key), table.unpack(payload.args or {})), payload.kind, SILENT[payload.key])
end

---------------------------------------------------------------- HUD
local function buildHud()
	-- left column (Figma "08 — HUD Left Clean"): no cards, outlined type, real 3D icons
	-- bottom-left corner; on phones lifted above the movement thumbstick
	local UIS = game:GetService("UserInputService")
	local lift = (UIS.TouchEnabled and not UIS.KeyboardEnabled) and 210 or 0
	hud.leftLift = lift
	local colF = new("Frame", { Name = "LeftColumn", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 18, 1, -16 - lift), Size = UDim2.fromOffset(280, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, root)
	list(colF, Enum.FillDirection.Vertical, 12)
	hud.leftCol = colF
	local function outline(l, th)
		new("UIStroke", { Color = P.ink, Thickness = th or 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual }, l)
		return l
	end
	local function icon(parent, name, size, pos)
		local img = new("ImageLabel", { Size = UDim2.fromOffset(size, size), Position = pos or UDim2.new(), BackgroundTransparency = 1, Image = Icons.Get(name) or "", ScaleType = Enum.ScaleType.Fit }, parent)
		if img.Image == "" then -- not uploaded: a plain short word instead
			text(img, { Text = string.upper(string.sub(name, 1, 4)), TextSize = 14, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center })
		end
		return img
	end
	-- money
	local money = new("Frame", { Name = "Money", Size = UDim2.fromOffset(280, 64), BackgroundTransparency = 1, LayoutOrder = 5 }, colF)
	-- v22 coin: soft gold halo behind it (stacked circles fading outwards), a shine sweep every ~4 s,
	-- a spin-bounce whenever money comes in (UI.CoinBounce)
	local halo = new("Frame", { Name = "CoinGlow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(28, 32), Size = UDim2.fromOffset(56, 56),
		BackgroundTransparency = 1, ZIndex = 1 }, money)
	for _, k in ipairs({ { 1.9, 0.94 }, { 1.62, 0.91 }, { 1.38, 0.88 }, { 1.16, 0.84 }, { 0.96, 0.8 } }) do
		local g = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(k[1], k[1]), BackgroundColor3 = C(255, 196, 48),
			BackgroundTransparency = k[2], BorderSizePixel = 0, ZIndex = 1 }, halo)
		new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, g)
	end
	local haloScale = new("UIScale", {}, halo)
	TweenService:Create(haloScale, TweenInfo.new(1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.12 }):Play() -- lives as long as the HUD
	local coin = icon(money, "coin", 56, UDim2.fromOffset(0, 4))
	coin.ZIndex = 2
	hud.coin = coin
	hud.coinScale = new("UIScale", {}, coin)
	local shine = new("Frame", { Name = "Shine", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.8, 0.8),
		BackgroundColor3 = P.white, BorderSizePixel = 0, ZIndex = 3 }, coin)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, shine)
	local shineGrad = new("UIGradient", { Transparency = RevealFx.ShineBand(0.35, 0.14), Rotation = 25 }, shine)
	RevealFx.Sweep(shineGrad, 0.7, 3.4)
	hud.money = text(money, { Position = UDim2.fromOffset(64, 0), Size = UDim2.new(1, -64, 0, 42), TextSize = 40, TextColor3 = P.white, Outline = 3, ZIndex = 3 })
	hud.income = outline(text(money, { Position = UDim2.fromOffset(65, 42), Size = UDim2.new(1, -65, 0, 20), TextSize = 18, Font = BODY, TextColor3 = C(70, 220, 100), ZIndex = 3 }), 2.5)
	hud.moneyScale = new("UIScale", {}, money)
	-- loot carried on this run (only while carrying)
	local bag = new("Frame", { Name = "Carrying", Size = UDim2.fromOffset(280, 28), BackgroundTransparency = 1, Visible = false, LayoutOrder = 3 }, colF)
	hud.bag = bag
	hud.bagText = text(bag, { Text = "", TextSize = 17, TextColor3 = C(255, 80, 70), Size = UDim2.new(1, 0, 0, 20), Outline = 2.5 })
	local bbar = new("Frame", { Position = UDim2.fromOffset(0, 23), Size = UDim2.fromOffset(200, 4), BackgroundColor3 = P.ink, BackgroundTransparency = 0.45, BorderSizePixel = 0 }, bag)
	corner(bbar, 2)
	hud.bagFill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C(255, 80, 70), BorderSizePixel = 0 }, bbar)
	corner(hud.bagFill, 2)
	hud.icon = icon

	-- zone banner + hint
	-- zone banner: top centre (the top-left corner belongs to the Roblox chat); notifications start under it
	local banner = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6), Size = UDim2.fromOffset(240, 38), BackgroundColor3 = P.white, BorderSizePixel = 0 }, root)
	hud.banner = banner
	corner(banner, 14)
	stroke(banner, P.ink, 3.5)
	hud.bannerGrad = gradient(banner, P.orange)
	-- LuckiestGuy draws high in its line box: the label sits 3 px lower so the word looks centred in the plate
	hud.zone = text(banner, { Text = "", TextSize = 26, Position = UDim2.fromOffset(8, 5), Size = UDim2.new(1, -16, 1, -6), TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center, Outline = 3 })
	local hint = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 70), AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 40), BackgroundColor3 = P.white, BorderSizePixel = 0, Visible = false }, root)
	corner(hint, 20)
	stroke(hint, P.ink, 3)
	new("UIPadding", { PaddingLeft = UDim.new(0, 18), PaddingRight = UDim.new(0, 18) }, hint)
	hud.hintFrame = hint
	hud.hint = text(hint, { Text = "", Font = BODY, TextSize = 20, TextColor3 = P.ink, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1) })

	-- side buttons (minimum: 3)
	-- phones: start higher and a bit smaller so the column ends above the jump button
	local touch = (UIS.TouchEnabled and not UIS.KeyboardEnabled)
	local side = new("Frame", { Name = "SideButtons", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, touch and 64 or 100), Size = UDim2.fromOffset(122, 5 * 104 + 48), BackgroundTransparency = 1 }, root)
	if touch then
		new("UIScale", { Scale = 0.8 }, side)
	end
	hud.side = side
	list(side, Enum.FillDirection.Vertical, 12)
	local tpBtn = toy(side, { Text = T("btn_teleport"), Image = "teleport", Icon = "🚀", Color = P.blue, Size = UDim2.fromOffset(122, 104), LayoutOrder = 1, OnClick = function() UI.TogglePanel("teleport") end })
	hud.garageBtn = toy(side, { Text = T("btn_garage"), Image = "garage", Icon = "🏁", Color = P.orange, Size = UDim2.fromOffset(122, 104), LayoutOrder = 2, OnClick = function() UI.TogglePanel("garage") end })
	toy(side, { Text = T("btn_index"), Image = "index", Icon = "🚗", Color = P.green, Size = UDim2.fromOffset(122, 104), LayoutOrder = 3, OnClick = function() UI.TogglePanel("index") end })
	-- on the TELEPORT button itself (as a child of the list it used to push every button down)
	hud.teleportBtn = tpBtn
	hud.newDot = new("Frame", { Size = UDim2.fromOffset(22, 22), Position = UDim2.new(1, -16, 0, -6), BackgroundColor3 = P.red, Visible = false, ZIndex = 5 }, tpBtn.holder)
	corner(hud.newDot, 11)
	stroke(hud.newDot, P.white, 3)

	-- THROW (only near own trap; the PLATFORM card sits above it, buildTrapCard)
	hud.throw = toy(root, { Name = "Throw", Text = T("btn_throw"), Sub = "", Color = P.yellow, Size = UDim2.fromOffset(300, 104),
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -24), OnClick = function()
			-- v27: no menu - all banked parts go in at once (ClientController fades to black and fires the throw)
			if store.BankedTotal() <= 0 then
				UI.Toast(T("n_noPart"), "error")
			elseif actions.Throw then
				actions.Throw()
			end
		end })
	hud.throw.holder.Visible = false

	hud.toasts = new("Frame", { Name = "Notes", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 90 }, overlay) -- items position themselves (UI.Toast)
	hud.flash = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = P.red, BackgroundTransparency = 1, ZIndex = 40, Active = false }, gui)
end

---------------------------------------------------------------- panels
-- o (optional, v27 garage): HeadH (70), TitleSize (38), TitleX (28), Radius (28), CloseW / CloseH (60 / 64),
-- CloseX / CloseY (14 / -18: how far the X sticks out), CloseIcon (flat close icon instead of the "X" text),
-- PadX / PadTop / PadBottom (22 / 16 / 18 around the content), Fit (an extra UIScale on a wrapper, e.g. a phone panel
-- scaled to the screen width; panels[name].fit)
local function panelShell(name, title, w, h, color, o)
	o = o or {}
	local dim = new("TextButton", { Name = name, Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C(0, 0, 0), BackgroundTransparency = 0.5, Visible = false, ZIndex = 20 }, root)
	dim.Activated:Connect(function() UI.TogglePanel(nil) end)
	local host, fit = dim, nil
	if o.Fit then
		host = new("Frame", { Name = "Fit", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(w, h), ZIndex = 20 }, dim)
		fit = new("UIScale", { Scale = o.Fit }, host)
	end
	local r = o.Radius or 28
	local headH = o.HeadH or 70
	-- v23: the card sits on a dark drop shadow (shell holder carries both, the open/close UIScale goes on it)
	local card, shell = dialogShell(host, { Class = "TextButton", Size = UDim2.fromOffset(w, h), Radius = r, ZIndex = 21 })
	local head = new("Frame", { Size = UDim2.new(1, 0, 0, headH), BackgroundColor3 = P.white, ZIndex = 22 }, card)
	corner(head, r)
	stroke(head, P.ink, 5)
	gradient(head, color)
	local tx = o.TitleX or 28
	text(head, { Text = title, TextSize = o.TitleSize or 38, Position = UDim2.fromOffset(tx, 0), Size = UDim2.new(1, -(tx + 82), 1, 0), ZIndex = 23, Outline = 3 })
	local cw, ch = o.CloseW or 60, o.CloseH or 64
	local closePos = UDim2.new(1, o.CloseX or 14, 0, o.CloseY or -18)
	local function close()
		UI.TogglePanel(nil)
	end
	if o.CloseIcon then
		htoy(card, { Name = "Close", Icon = "close", IconSize = math.floor(cw * 0.58), Gap = 0, Color = P.red, Size = UDim2.fromOffset(cw, ch), AnchorPoint = Vector2.new(1, 0),
			Position = closePos, ZIndex = 24, OnClick = close })
	else
		toy(card, { Text = "X", Color = P.red, Size = UDim2.fromOffset(cw, ch), AnchorPoint = Vector2.new(1, 0), Position = closePos, ZIndex = 24, OnClick = close })
	end
	local px, pt, pb = o.PadX or 22, o.PadTop or 16, o.PadBottom or 18
	local content = new("Frame", { Position = UDim2.fromOffset(px, headH + pt), Size = UDim2.new(1, -2 * px, 1, -(headH + pt + pb)), BackgroundTransparency = 1, ZIndex = 22 }, card)
	local sc = new("UIScale", {}, shell)
	panels[name] = { root = dim, card = card, content = content, scale = sc, fit = fit }
	return panels[name]
end

-- v23: 8 px all round (outer outlines + the shadow slabs of the first / last cards never clip), scrollbar gap on the right
local function scroller(parent, pos, size)
	local s = new("ScrollingFrame", { Position = pos, Size = size, BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 8, ScrollBarImageColor3 = P.ink,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 22 }, parent)
	list(s, Enum.FillDirection.Vertical, 10)
	padding(s, 8, 14)
	return s
end

-- v27 one-button THROW: every banked part goes in (rarest first, up to MaxBatch, like the server), one car comes out.
-- Returns the part count and their summed rarity points
local function throwPoints()
	local total, points = 0, 0
	for i = #PartConfig.Order, 1, -1 do
		local id = PartConfig.Order[i]
		local n = math.min(store.Banked(id), EconomyConfig.MaxBatch - total)
		if n > 0 then
			total = total + n
			points = points + n * PartConfig.Parts[id].points
		end
	end
	return total, points
end

-- PLATFORM card over the THROW button (same near-trap visibility): level + luck, UPGRADE, the odds of the next throw
-- with all banked parts and the pity countdown
local function buildTrapCard()
	local body, holder = card(root, { Name = "TrapCard", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -140), Size = UDim2.fromOffset(400, 96),
		Radius = 18, Accent = P.cyan, Visible = false })
	hud.trapCard = holder
	hud.trapTitle = text(body, { Text = "", TextSize = 19, TextColor3 = P.ink, Outline = false, Position = UDim2.fromOffset(10, 6), Size = UDim2.fromOffset(250, 24) })
	-- recessed track; one coloured share per rarity (resized on refresh, never rebuilt)
	local track = inset(body, { Position = UDim2.fromOffset(10, 34), Size = UDim2.fromOffset(250, 14), Radius = 4 })
	local bar = new("Frame", { Position = UDim2.fromOffset(2, 2), Size = UDim2.new(1, -4, 1, -4), BackgroundTransparency = 1, ClipsDescendants = true }, track)
	list(bar, Enum.FillDirection.Horizontal, 0)
	hud.trapOdds = {}
	for i, r in ipairs(CarConfig.RarityOrder) do
		hud.trapOdds[r] = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = rarityColor(r), BorderSizePixel = 0, LayoutOrder = i, Visible = false }, bar)
	end
	hud.trapChances = text(body, { Text = "", Font = BODY, TextSize = 13, TextColor3 = P.ink, RichText = true, Position = UDim2.fromOffset(10, 50), Size = UDim2.fromOffset(250, 18) })
	-- up to 4 rarities on one line: shrink to fit the 250 px column instead of overflowing
	hud.trapChances.TextScaled = true
	new("UITextSizeConstraint", { MaxTextSize = 13, MinTextSize = 8 }, hud.trapChances)
	hud.trapPity = text(body, { Text = "", Font = BODY, TextSize = 13, TextColor3 = P.orange, Position = UDim2.fromOffset(10, 68), Size = UDim2.fromOffset(250, 18) })
	hud.trapUpgradeBtn = toy(body, { Name = "Upgrade", Text = "UPGRADE", Sub = "", SubSize = 15, TextSize = 19, Color = P.green, Size = UDim2.fromOffset(118, 76),
		Position = UDim2.fromOffset(266, 6), Depth = 5, Radius = 14,
		OnClick = function()
			local st = store.State
			local cost = TrapConfig.NextCost(st and st.trapLevel or 1)
			if not cost then
				UI.Toast(T("n_maxLevel"), "warn")
			elseif store.Money < cost then
				UI.Toast(T("n_noMoney"), "error")
			elseif actions.UpgradeTrap then
				actions.UpgradeTrap()
			end
		end }) -- (the tutorial pulses it)
end

-- the THROW button label + the PLATFORM card (also on money ticks: UPGRADE turns green the moment you can pay)
local function refreshThrowHud()
	local st = store.State
	if not st then
		return
	end
	local ready, points = throwPoints()
	hud.throw.SetText(T("btn_throw"), ready > 0 and string.format("%d parts ready", ready) or T("throw_none"))
	hud.throw.SetColor(ready > 0 and P.yellow or P.grey)
	local show = state.nearTrap and state.open == nil
	hud.trapCard.Visible = show
	if not show then
		return
	end
	local lvl = TrapConfig.Clamp(st.trapLevel or 1)
	local cost = TrapConfig.NextCost(lvl)
	hud.trapTitle.Text = string.format("PLATFORM Lv %d  ·  LUCK x%.2f", lvl, TrapConfig.LuckMult(lvl))
	if cost then
		hud.trapUpgradeBtn.SetText("UPGRADE", "$" .. Util.FormatNumber(cost))
		hud.trapUpgradeBtn.SetColor(store.Money >= cost and P.green or P.grey)
	else
		hud.trapUpgradeBtn.SetText("MAX", "Lv " .. lvl)
		hud.trapUpgradeBtn.SetColor(P.yellow)
	end
	-- the odds of one car from all banked parts, every luck source (st.luckMult) applied
	local chances = CarConfig.ApplyLuck(CarConfig.ChancesForPoints(math.max(points, 1)), tonumber(st.luckMult) or 1)
	local line = {}
	for _, r in ipairs(CarConfig.RarityOrder) do
		local share = ready > 0 and (chances[r] or 0) / 100 or 0
		hud.trapOdds[r].Visible = share > 0
		hud.trapOdds[r].Size = UDim2.new(math.max(share, 0.012), 0, 1, 0)
		if ready > 0 and (chances[r] or 0) > 0 and CarConfig.Rarities[r].index >= 3 then
			table.insert(line, string.format('<font color="#%s">%s %s%%</font>', lift(rarityColor(r), -0.3):ToHex(), T("rarity_" .. r),
				chances[r] >= 10 and string.format("%.0f", chances[r]) or string.format("%.1f", chances[r])))
		end
	end
	hud.trapChances.Text = ready > 0 and (#line > 0 and table.concat(line, "  ") or "Common / Uncommon only - bring rarer parts") or "Bank parts to see your odds"
	local left = EconomyConfig.PityThreshold - (st.pity or 0)
	hud.trapPity.Text = left <= 1 and T("throw_pity_now") or T("throw_pity", left)
end

-- TELEPORT (also unlocks districts)
local function buildTeleport()
	local p = panelShell("teleport", T("tp_title"), 820, 560, P.blue)
	panels.tpGrid = new("ScrollingFrame", { Size = UDim2.new(1, 0, 1, -40), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 8, ScrollBarImageColor3 = P.ink,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 22 }, p.content)
	new("UIGridLayout", { CellSize = UDim2.fromOffset(240, 196), CellPadding = UDim2.fromOffset(16, 18), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }, panels.tpGrid)
	padding(panels.tpGrid, 8, 14) -- 3 x 240 + 2 x 16 = 752 of the 754 px inside: the first row's outlines no longer clip
	text(p.content, { Text = "⚠ " .. T("tp_walk"), Font = BODY, TextSize = 19, TextColor3 = P.red, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), ZIndex = 22 })
end

local function refreshTeleport()
	local st = store.State
	if not st or state.open ~= "teleport" then
		return
	end
	clear(panels.tpGrid)
	local function tile(order, title, icon, color, sub, onClick)
		local f = new("Frame", { BackgroundTransparency = 1, LayoutOrder = order, ZIndex = 22 }, panels.tpGrid)
		local t = toy(f, { Text = title, Icon = icon, Sub = sub, Color = color, Size = UDim2.fromOffset(240, 190), ZIndex = 23, SubSize = 17, OnClick = onClick })
		return t
	end
	tile(0, T("tp_home"), "🏠", P.orange, T("tp_home_desc"), function()
		actions.Teleport("home")
		UI.TogglePanel(nil)
	end)
	for i, zid in ipairs(MapConfig.ZoneOrder) do
		local zone = MapConfig.Zones[zid]
		local open = st.zones[zid] == true
		local prevOpen = i == 1 or st.zones[MapConfig.ZoneOrder[i - 1]] == true
		local req = EconomyConfig.ZoneUnlock[zid]
		local title = string.gsub(zone.name, " DISTRICT", "")
		local needReb = req and (req.rebirths or 0) > (st.rebirths or 0)
		if not open and not prevOpen then
			break -- show only the next district to unlock, the rest stays a surprise
		end
		if open then
			tile(i, title, ZONE_ICON[zid], ZONE_COLOR[zid], T("zone_desc_" .. zid), function()
				actions.Teleport(zid)
				UI.TogglePanel(nil)
			end)
		else
			local can = prevOpen and req and not needReb and store.Money >= req.cost and store.CollectionValue >= req.minValue
			local sub = needReb and string.format(T("n_needRebirth"), req.rebirths)
				or string.format("🔒 $%s  ·  %s $%s", Util.FormatNumber(req.cost), T("zones_value"), Util.FormatNumber(req.minValue))
			local t = tile(i, can and (T("btn_unlock") .. "!") or title, "🔒", can and P.green or P.grey, sub, function()
				-- checked again at the click: income may have paid for it since the panel was drawn
				if prevOpen and req and not needReb and store.Money >= req.cost and store.CollectionValue >= req.minValue then
					actions.Unlock(zid)
				elseif needReb then
					UI.Toast(string.format(T("n_needRebirth"), req.rebirths), "warn")
				elseif prevOpen and store.CollectionValue < req.minValue then
					UI.Toast(T("n_needValue"), "warn")
				elseif prevOpen then
					UI.Toast(T("n_noMoney"), "error")
				else
					UI.Toast(T("n_needPrev"), "warn")
				end
			end)
			if not can then
				t.holder.Size = UDim2.fromOffset(240, 190)
			end
		end
	end
end

-- GARAGE
-- confirmation popup (sell etc.)
local confirmDim
local function closeConfirm()
	if confirmDim then
		confirmDim:Destroy()
		confirmDim = nil
	end
end

function UI.Confirm(title, body, okText, okColor, onOk, def)
	closeConfirm() -- never two dialogs on top of each other
	if state.cine then
		return
	end
	local dim = new("TextButton", { Name = "Confirm", Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C(0, 0, 0), BackgroundTransparency = 0.45, ZIndex = 85 }, overlay)
	-- v23: shared dialog shell (shadow + header strip in the action's colour); the card is a plain Frame as before,
	-- so a tap on it still reaches the dim behind (= KEEP)
	local box, shell = dialogShell(dim, { Size = UDim2.fromOffset(480, def and 416 or 276), ZIndex = 86, Color = okColor or P.red, HeadH = 60, Title = title, TitleSize = 30 })
	local sc = new("UIScale", { Scale = 0.6 }, shell)
	tween(sc, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
	local y = 76
	if def then
		-- the car stands on a white card so it does not melt into the cream
		local stage = card(box, { Position = UDim2.fromOffset(90, 72), Size = UDim2.fromOffset(300, 136), Radius = 18, ZIndex = 87 })
		carViewport(stage, def, { Size = UDim2.fromScale(1, 1), ZIndex = 89 })
		y = 220
	end
	text(box, { Text = body, Font = BODY, TextSize = 20, TextColor3 = P.ink, RichText = true, TextWrapped = true, Position = UDim2.fromOffset(24, y), Size = UDim2.new(1, -48, 0, 70), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 87 })
	local btns = new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -18), Size = UDim2.fromOffset(440, 70), BackgroundTransparency = 1, ZIndex = 87 }, box)
	list(btns, Enum.FillDirection.Horizontal, 16, Enum.HorizontalAlignment.Center)
	toy(btns, { Text = "KEEP", Color = P.grey, Size = UDim2.fromOffset(170, 66), TextSize = 24, LayoutOrder = 1, ZIndex = 88, OnClick = function() dim:Destroy() end })
	toy(btns, { Text = okText, Color = okColor or P.red, Size = UDim2.fromOffset(220, 66), TextSize = 24, LayoutOrder = 2, ZIndex = 88, OnClick = function()
		dim:Destroy()
		onOk()
	end })
	dim.Activated:Connect(function() dim:Destroy() end)
	confirmDim = dim
	UI.SetDialog(true)
	dim.Destroying:Connect(function()
		UI.SetDialog(false)
	end)
end

-- v27 GARAGE (Figma "garage_v27", docs/figma/garage_v27_*.png): header row (income + bays, PARK BEST, SLOT), MY CARS /
-- STORAGE tabs (SELL COMMONS on the storage tab), a 2-column grid of car cards sorted by income, and a detail pop-up
-- per car (UPGRADE, PARK / STORE, GEAR, SELL). Upgrades cost money only. Portrait phones (the 1180 px panel does not
-- fit the scaled screen) get the stacked 374 px layout, scaled up to the screen width.
-- The cards are rebuilt only when the car data changes (or the tab / layout does); money ticks only recolour the
-- buttons and update prices and income figures (garageMoney).
state.garageTab = "parked"
local G = { cards = {}, rays = {} } -- the current garage widgets (rebuilt with the panel when the layout changes)
local GARAGE_VIEWPORTS = 24 -- only the first cards get a 3D preview

local function isCompact()
	return (state.logical and state.logical.X or 1280) < 1200
end
-- the scale that fits a w x h phone pop-up on the (logical) screen
local function fitScale(w, h)
	local L = state.logical or Vector2.new(1280, 760)
	return math.max(0.5, math.min(L.X * 0.96 / w, (L.Y - 28) / h))
end

local function findCar(st, uid)
	for _, c in ipairs(st.cars) do
		if c.uid == uid then
			return c
		end
	end
	return nil
end

local function sortedCars(st)
	local out = table.clone(st.cars)
	local now = store.ServerNow()
	table.sort(out, function(a, b)
		local ia = CarConfig.CarIncome(a, now)
		local ib = CarConfig.CarIncome(b, now)
		if ia ~= ib then
			return ia > ib
		end
		return a.uid < b.uid
	end)
	return out
end

local function freeSlot(st)
	local used, worst, worstInc = {}, nil, nil
	local now = store.ServerNow()
	for _, c in ipairs(st.cars) do
		if c.slot then
			used[c.slot] = true
			local inc = CarConfig.CarIncome(c, now)
			if not worstInc or inc < worstInc then
				worst, worstInc = c.slot, inc
			end
		end
	end
	for i = 1, st.slots do
		if not used[i] then
			return i
		end
	end
	return worst or 1
end

-- the car's upgrade (v27: money only): nil at max level, else the cost and whether it can be paid now
local function upgradeInfo(def, c)
	if c.level >= def.maxLevel then
		return nil
	end
	local ucost = CarConfig.UpgradeCost(def, c.level)
	return ucost, store.Money >= ucost
end

local function money(n)
	return "$" .. Util.FormatNumber(n)
end

local function confirmSell(c)
	local cdef = c and CarConfig.ById[c.typeId]
	if not cdef then
		return
	end
	if cdef.exclusive then
		UI.Toast(T("n_exclusiveKeep"), "warn") -- the server refuses it anyway
		return
	end
	local price = CarConfig.SellPrice(cdef, c.level)
	UI.Confirm("SELL THIS CAR?", string.format("<b>%s</b>  Lv %d\nfor <b>$%s</b>", cdef.name, c.level, Util.FormatNumber(price)), "SELL $" .. Util.FormatNumber(price), P.red, function()
		actions.Sell(c.uid)
	end, cdef)
end

local function upgradeCar(c)
	local cdef = c and CarConfig.ById[c.typeId]
	if not cdef then
		return
	end
	if c.level >= cdef.maxLevel then
		UI.Toast(T("n_maxLevel"), "warn")
	else
		actions.Upgrade(c.uid, c.level)
	end
end

local function parkOrStore(c)
	local st = store.State
	if c.slot then
		actions.Remove(c.uid)
	elseif st then
		actions.Place(c.uid, freeSlot(st))
	end
end

-- the car stage: rarity soft fill + rarity outline, a white glow, the 3D car (optional), the rarity badge top-left;
-- o: Position, Radius, Stroke, BadgeH, BadgeSize, Viewport, ZIndex
local function previewBox(parent, def, w, h, o)
	local z = o.ZIndex or 24
	local rr = CarConfig.Rarities[def.rarity]
	local f = new("Frame", { Name = "Preview", Position = o.Position, Size = UDim2.fromOffset(w, h), BackgroundColor3 = rr.soft or P.inset, BorderSizePixel = 0, ZIndex = z }, parent)
	corner(f, o.Radius or 14)
	stroke(f, rr.color, o.Stroke or 3)
	local glow = new("Frame", { Name = "Glow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.56), Size = UDim2.fromScale(0.9, 0.72), BackgroundColor3 = P.white,
		BackgroundTransparency = 0.15, BorderSizePixel = 0, ZIndex = z }, f)
	corner(glow, 999)
	new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.2), NumberSequenceKeypoint.new(1, 1) }) }, glow)
	if o.Viewport then
		carViewport(f, def, { Size = UDim2.fromScale(1, 1), ZIndex = z + 1 })
	else
		text(f, { Text = "🚗", Font = BODY, TextSize = math.floor(h * 0.4), Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextTransparency = 0.4, ZIndex = z + 1 })
	end
	local pad = o.BadgeH <= 22 and 3 or 5
	badge(f, string.upper(T("rarity_" .. def.rarity)), o.BadgeH, o.BadgeSize, { Rarity = def.rarity, Position = UDim2.fromOffset(pad, pad), Pad = o.BadgeH <= 22 and 6 or 9, ZIndex = z + 2 })
	return f
end

-- v28 rarity looks: card gradient, showcase fill (centre -> edge), white ray strength, rarity pill; spin = the rays
-- turn (Epic+), sparkle = toy sparkles in the showcase
local RARITY28 = {
	Common = { card = { C(227, 232, 242), C(152, 163, 189) }, show = { P.white, C(185, 195, 217) }, rays = 0, pill = { C(195, 203, 221), C(124, 135, 163) } },
	Uncommon = { card = { C(155, 245, 138), C(34, 168, 71) }, show = { C(240, 255, 232), C(127, 224, 143) }, rays = 0.25, pill = { C(140, 240, 122), C(30, 154, 62) } },
	Rare = { card = { C(134, 214, 255), C(42, 95, 239) }, show = { C(234, 248, 255), C(126, 195, 255) }, rays = 0.3, pill = { C(125, 211, 255), C(30, 98, 255) } },
	Epic = { card = { C(255, 139, 234), C(138, 43, 226) }, show = { C(255, 240, 253), C(231, 156, 255) }, rays = 0.4, pill = { C(255, 123, 234), C(155, 48, 240) }, spin = true },
	Legendary = { card = { C(255, 234, 97), C(255, 143, 0) }, show = { C(255, 253, 232), C(255, 200, 58) }, rays = 0.65, pill = { C(255, 225, 77), C(255, 138, 0) },
		spin = true, sparkle = true },
	Mythic = { card = PRISM, show = { P.white, C(201, 168, 255) }, rays = 0.6, pill = PRISM, spin = true, sparkle = true },
}
local function rar28(r)
	return RARITY28[r] or RARITY28.Common
end
local function seq28(c)
	return typeof(c) == "ColorSequence" and c or ColorSequence.new(c[1], c[2])
end
-- the slab under a fill: its last colour, darker
local function slabOf(c)
	local last = typeof(c) == "ColorSequence" and c.Keypoints[#c.Keypoints].Value or c[2]
	return lift(last, -0.42)
end

-- showcase(parent, def, w, h, props) -> frame. The car stage: rarity fill (a soft radial look from two crossed
-- ellipses), white sunburst rays behind the car (props.Rays: the list the shared spin loop turns, Epic+ only), the
-- 3D car at 88 % (props.Viewport, else the toy car), sparkles (Legendary / Mythic), the rarity pill top-left.
-- props: Position, AnchorPoint, Radius, Stroke, PillH, PillSize, Viewport, Rays
local function showcase(parent, def, w, h, o)
	local rd = rar28(def.rarity)
	local f = new("Frame", { Name = "Showcase", Position = o.Position or UDim2.new(), AnchorPoint = o.AnchorPoint or Vector2.zero, Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = rd.show[2], BorderSizePixel = 0, ZIndex = o.ZIndex or 3 }, parent)
	corner(f, o.Radius or 20)
	inkStroke(f, o.Stroke or 5)
	local clip = new("Frame", { Name = "Clip", BackgroundTransparency = 1, Position = UDim2.fromOffset(5, 5), Size = UDim2.new(1, -10, 1, -10), ClipsDescendants = true, ZIndex = 1 }, f)
	for i, g in ipairs({ { 1.15, 1.25, 0 }, { 0.95, 1.1, 90 } }) do
		local e = new("Frame", { Name = "Glow" .. i, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromScale(g[1], g[2]),
			BackgroundColor3 = rd.show[1], BorderSizePixel = 0, ZIndex = 1 }, clip)
		corner(e, 999)
		new("UIGradient", { Rotation = g[3], Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, i == 1 and 0.1 or 0.35),
			NumberSequenceKeypoint.new(1, 1) }) }, e)
	end
	if rd.rays > 0 then
		local s = math.floor(math.max(w, h) * 1.6)
		local pivot = new("Frame", { Name = "Rays", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52),
			Size = UDim2.fromOffset(s, s), ZIndex = 2 }, clip)
		local a = rd.rays
		for i = 0, 5 do
			local bar = new("Frame", { BackgroundColor3 = P.white, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.new(1, 0, 0, math.floor(h * 0.17)), Rotation = i * 30, ZIndex = 1 }, pivot)
			new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1 - a * 0.4), NumberSequenceKeypoint.new(0.3, 1 - a),
				NumberSequenceKeypoint.new(0.5, 1 - a * 0.5), NumberSequenceKeypoint.new(0.7, 1 - a), NumberSequenceKeypoint.new(1, 1 - a * 0.4) }) }, bar)
		end
		if rd.spin and o.Rays then
			table.insert(o.Rays, pivot)
		end
	end
	if o.Viewport then
		carViewport(f, def, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromScale(0.88, 0.88), ZIndex = 3 })
	else
		local s = math.floor(math.min(w, h) * 0.62)
		toyIcon(f, "car", s, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), ImageTransparency = 0.1, ZIndex = 3 })
	end
	if rd.sparkle then
		toyIcon(f, "sparkle", math.floor(h * 0.17), { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 6), ZIndex = 4 })
		toyIcon(f, "sparkle", math.floor(h * 0.11), { Position = UDim2.new(0, 8, 0.5, -4), ZIndex = 4 })
	end
	local ph = o.PillH or 22
	local pill = new("Frame", { Name = "Rarity", Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(0, ph), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = P.white,
		BorderSizePixel = 0, ZIndex = 5 }, f)
	corner(pill, 999)
	inkStroke(pill, 3)
	new("UIGradient", { Color = seq28(rd.pill), Rotation = typeof(rd.pill) == "ColorSequence" and 0 or 90 }, pill)
	new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, pill)
	vlabel(pill, { Auto = true, Text = string.upper(T("rarity_" .. def.rarity)), TextSize = o.PillSize or 13, Size = UDim2.fromOffset(0, ph), Drop = 0, Stroke = 2 })
	return f
end

---------------------------------------------------------------- detail pop-up
-- one at a time, updated in place by refreshGarage / money ticks / the gear countdown. It sits under the gear chooser
-- (ZIndex 70) and the confirm dialog (85), which open on top of it.
local detail
local function closeDetail()
	if detail then
		local d = detail
		detail = nil
		d.dim:Destroy()
	end
end

-- the Epic+ sunburst spin: ONE Heartbeat connection for every card (and the detail pop-up), only while the garage
-- is open; it disconnects itself when the panel closes or nothing spins any more
local raysConn
local function raysStep()
	local dr = detail and detail.rays
	if state.open ~= "garage" or (#G.rays == 0 and not (dr and #dr > 0)) then
		if raysConn then
			raysConn:Disconnect()
			raysConn = nil
		end
		return
	end
	local a = (os.clock() * 22) % 360
	for _, pv in ipairs(G.rays) do
		pv.Rotation = a
	end
	if dr then
		for _, pv in ipairs(dr) do
			pv.Rotation = a
		end
	end
end
local function raysLoop()
	if not raysConn and state.open == "garage" then
		raysConn = RunService.Heartbeat:Connect(raysStep)
	end
end

local function updateDetail(st)
	if not detail then
		return
	end
	local c = findCar(st, detail.uid)
	if not c then
		closeDetail() -- sold
		return
	end
	local d = detail
	local def = CarConfig.ById[c.typeId]
	d.car = c
	d.setStars(c.level)
	d.lv.Text = "LV " .. c.level
	d.earns.Text = "+" .. money(CarConfig.CarIncome(c, store.ServerNow())) .. "/s"
	local worth = CarConfig.SellPrice(def, c.level)
	d.worth.Text = money(worth)
	local tag = UI.GearTag and UI.GearTag(c)
	d.gearTile.Visible = tag ~= nil
	if tag then
		local mult, left = string.match(tag, "^(%S+)%s+(.+)$")
		d.gearLab.Text = "GEAR " .. (mult or "")
		d.gearVal.Text = (left or tag) .. (d.compact and "" or " LEFT")
	end
	if d.compact then
		d.worthTile.Size = UDim2.fromOffset(tag and 159 or 326, 58 + 6)
	end
	local ucost, ok = upgradeInfo(def, c)
	if ucost then
		d.nextLab.Text = "NEXT STAR:"
		d.nextVal.Text = money(ucost)
		d.nextVal.Visible = true
		d.upBtn.SetColor(ok and "blue" or "grey")
		d.upBtn.SetIcon("up")
		d.upBtn.SetText(T("btn_upgrade"), money(ucost))
	else
		d.nextLab.Text = "ALL STARS - MAX LEVEL"
		d.nextVal.Visible = false
		d.upBtn.SetColor("gold")
		d.upBtn.SetIcon("star")
		d.upBtn.SetText("MAX LEVEL", nil)
	end
	d.mainBtn.SetColor(c.slot and "orange" or "green")
	d.mainBtn.SetIcon(c.slot and "store" or "park")
	d.mainBtn.SetText(c.slot and "STORE" or T("btn_place"), nil)
	d.gearBtn.SetColor(tag and "cyan" or "purple")
	d.sellBtn.SetText(T("btn_sell"), (not d.compact) and money(worth) or nil)
end

local function openDetail(uid)
	closeDetail()
	local st = store.State
	if not st or state.cine then
		return
	end
	local car = findCar(st, uid)
	local def = car and CarConfig.ById[car.typeId]
	if not def then
		return
	end
	local ph = G.compact == true
	local W, H = ph and 366 or 780, ph and 670 or 640
	local dim = new("TextButton", { Name = "CarDetail", Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), BackgroundColor3 = V.dim, BackgroundTransparency = 0.4,
		ZIndex = 62 }, overlay)
	local host = new("Frame", { Name = "Fit", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, H) }, dim)
	if ph then
		new("UIScale", { Scale = fitScale(W, H + 12) }, host)
	end
	local box, shell, rib = shell28(host, { W = W, H = H, Title = string.upper(def.name), Icon = "car", TitleSize = ph and 26 or 38, Compact = ph, OnClose = closeDetail })
	popIn28(new("UIScale", {}, shell), rib, rib.holder.Position)
	local d = { dim = dim, uid = uid, car = car, compact = ph, rays = {} }
	-- a stat tile: candy slab, toy icon, small Fredoka label, big outlined value
	local function tile(x, y, w, h, style, icon, label, vsize)
		local holder = new("Frame", { Name = "Tile", BackgroundTransparency = 1, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h + 6), ZIndex = 4 }, box)
		local slab = new("Frame", { BackgroundColor3 = CANDY[style][3], BorderSizePixel = 0, Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 1, -6), ZIndex = 1 }, holder)
		corner(slab, 20)
		inkStroke(slab, 5)
		local face = new("Frame", { BackgroundColor3 = P.white, BorderSizePixel = 0, Size = UDim2.new(1, 0, 1, -6), ZIndex = 2 }, holder)
		corner(face, 20)
		inkStroke(face, 5)
		grad2(face, CANDY[style][1], CANDY[style][2])
		gloss28(face, UDim2.fromOffset(12, 3), UDim2.new(1, -24, 0.4, 0), 12, 0.6, 0.05)
		local is = math.floor(h * 0.78)
		toyIcon(face, icon, is, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0), ZIndex = 2 })
		local tx = 8 + is + 8
		local top = math.floor(h / 2 - (vsize + 20) / 2)
		local lab = vlabel(face, { Text = label, Font = BODY, TextSize = 15, Stroke = 2, Drop = 0, Position = UDim2.fromOffset(tx, top), Size = UDim2.new(1, -tx - 10, 0, 18), ZIndex = 2 })
		local val = vlabel(face, { Text = "", TextSize = vsize, Position = UDim2.fromOffset(tx, top + 16), Size = UDim2.new(1, -tx - 10, 0, vsize + 6), ZIndex = 2 })
		return holder, lab, val
	end
	-- stars on the ink pill + the gold LV chip
	local function levelRow(parent, size, props)
		local row = new("Frame", { Name = "Level", BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, size + 16), ZIndex = 4 }, parent)
		for k, v in pairs(props) do
			row[k] = v
		end
		list(row, Enum.FillDirection.Horizontal, 10, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
		d.setStars = select(2, starsPill(row, size, { LayoutOrder = 1 }))
		local lvF = new("Frame", { Name = "Lv", BackgroundColor3 = P.white, BorderSizePixel = 0, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, size + 4),
			LayoutOrder = 2 }, row)
		corner(lvF, 999)
		inkStroke(lvF, 4)
		grad2(lvF, CANDY.gold[1], CANDY.gold[2])
		new("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }, lvF)
		d.lv = vlabel(lvF, { Auto = true, Text = "", TextSize = math.floor(size * 0.62), Size = UDim2.fromOffset(0, size + 4) })
	end
	-- the NEXT STAR bar (money only since v27)
	local function nextBar(x, y, w, h, ls, vs)
		local bar = new("Frame", { Name = "NextStar", BackgroundColor3 = V.ink, BackgroundTransparency = 0.2, BorderSizePixel = 0, Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(w, h), ZIndex = 4 }, box)
		corner(bar, 999)
		list(bar, Enum.FillDirection.Horizontal, 10, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
		toyIcon(bar, "star", math.floor(h * 0.8), { LayoutOrder = 0 })
		d.nextLab = vlabel(bar, { Auto = true, Text = "", Font = BODY, TextSize = ls, Color = V.hint, Stroke = 0, Drop = 0, Size = UDim2.fromOffset(0, h), LayoutOrder = 1 })
		d.nextVal = vlabel(bar, { Auto = true, Text = "", TextSize = vs, Color = CANDY.gold[1], Size = UDim2.fromOffset(0, h), LayoutOrder = 2 })
	end
	local function onUpgrade()
		upgradeCar(d.car)
	end
	local function onMain()
		parkOrStore(d.car)
	end
	local function onGear()
		if UI.OnGear then
			UI.OnGear(d.car.uid) -- the gear chooser opens on top of this card
		end
	end
	local function onSell()
		confirmSell(d.car)
	end
	if not ph then
		showcase(box, def, 340, 300, { Position = UDim2.fromOffset(30, 66), Radius = 26, PillH = 30, PillSize = 18, Viewport = true, Rays = d.rays, ZIndex = 4 })
		levelRow(box, 40, { Position = UDim2.fromOffset(394, 62) })
		local _, _, earns = tile(394, 128, 356, 66, "green", "cash", "EARNS", 30)
		d.earns = earns
		d.worthTile, _, d.worth = tile(394, 206, 356, 66, "blue", "bag", "WORTH", 30)
		d.gearTile, d.gearLab, d.gearVal = tile(394, 284, 356, 66, "cyan", "gear", "GEAR", 30)
		nextBar(30, 384, 720, 46, 20, 26)
		local function btn(x, y, style, icon, label, onClick)
			return candy(box, { Style = style, Icon = icon, IconSize = 44, Text = label, TextSize = 27, ChipSize = 19, Position = UDim2.fromOffset(x, y),
				Size = UDim2.fromOffset(352, 66), ZIndex = 5, OnClick = onClick })
		end
		d.upBtn = btn(30, 448, "blue", "up", T("btn_upgrade"), onUpgrade)
		d.mainBtn = btn(398, 448, "green", "park", T("btn_place"), onMain)
		d.gearBtn = btn(30, 536, "purple", "gear", T("gears_btn"), onGear)
		d.sellBtn = btn(398, 536, "red", "bag", T("btn_sell"), onSell)
	else
		showcase(box, def, 326, 196, { Position = UDim2.fromOffset(20, 50), Radius = 22, PillH = 26, PillSize = 15, Viewport = true, Rays = d.rays, ZIndex = 4 })
		local holder = new("Frame", { Name = "LevelRow", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 254), Size = UDim2.new(1, 0, 0, 44), ZIndex = 4 }, box)
		list(holder, Enum.FillDirection.Horizontal, 0, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
		levelRow(holder, 28, {})
		local _, _, earns = tile(20, 306, 326, 58, "green", "cash", "EARNS", 28)
		d.earns = earns
		d.worthTile, _, d.worth = tile(20, 374, 159, 58, "blue", "bag", "WORTH", 22)
		d.gearTile, d.gearLab, d.gearVal = tile(187, 374, 159, 58, "cyan", "gear", "GEAR", 22)
		nextBar(20, 444, 326, 38, 16, 21)
		d.upBtn = candy(box, { Style = "blue", Icon = "up", IconSize = 38, Text = T("btn_upgrade"), TextSize = 24, ChipSize = 18, Position = UDim2.fromOffset(20, 494),
			Size = UDim2.fromOffset(326, 60), ZIndex = 5, OnClick = onUpgrade })
		local function small(x, style, icon, label, onClick)
			return candy(box, { Style = style, Icon = icon, IconSize = 36, Text = label, TextSize = 17, Vertical = true, Gap = 0, Position = UDim2.fromOffset(x, 572),
				Size = UDim2.fromOffset(102, 76), Depth = 6, ZIndex = 5, OnClick = onClick })
		end
		d.mainBtn = small(20, "green", "park", T("btn_place"), onMain)
		d.gearBtn = small(132, "purple", "gear", T("gears_btn"), onGear)
		d.sellBtn = small(244, "red", "bag", T("btn_sell"), onSell)
	end
	dim.Activated:Connect(closeDetail)
	detail = d
	UI.SetDialog(true)
	dim.Destroying:Connect(function()
		UI.SetDialog(false)
		if detail and detail.dim == dim then
			detail = nil
		end
	end)
	updateDetail(st)
	raysLoop()
end

---------------------------------------------------------------- cards
-- prices / colours / income of one card (money ticks)
local function updateCard(e, now)
	local c, def = e.car, e.def
	e.income.Text = "+" .. money(CarConfig.CarIncome(c, now)) .. "/s"
	if e.tab ~= "parked" then
		return
	end
	local ucost, ok = upgradeInfo(def, c)
	if ucost then
		e.prim.SetColor(ok and "blue" or "grey")
		e.prim.SetIcon("up")
		e.prim.SetText(T("btn_upgrade"), money(ucost))
	else
		e.prim.SetColor("gold")
		e.prim.SetIcon("star")
		e.prim.SetText("MAX LEVEL", nil)
	end
end

-- v28 card: rarity gradient (45 deg), 6 px ink outline, slab 7 px under it; showcase left (car, rays, rarity pill,
-- stars), name / income chip / gear chip / buttons right (phones: the buttons run along the bottom)
local function buildCard(c, i, tab, withVp)
	local def = CarConfig.ById[c.typeId]
	if not def then
		return
	end
	local ph = G.compact
	local rd = rar28(def.rarity)
	local CW, CH = ph and 328 or 524, ph and 210 or 180
	local r = ph and 22 or 26
	local holder = new("Frame", { Name = "Card", BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromOffset(CW, CH + 7), LayoutOrder = i }, G.grid)
	local slab = new("Frame", { Name = "Slab", BackgroundColor3 = slabOf(rd.card), BorderSizePixel = 0, Position = UDim2.fromOffset(0, 7), Size = UDim2.fromOffset(CW, CH), ZIndex = 1 }, holder)
	corner(slab, r)
	inkStroke(slab, 6)
	local face = new("TextButton", { Name = "Face", Text = "", AutoButtonColor = false, BackgroundColor3 = P.white, BorderSizePixel = 0, Size = UDim2.fromOffset(CW, CH), ZIndex = 2 }, holder)
	corner(face, r)
	inkStroke(face, 6)
	new("UIGradient", { Color = seq28(rd.card), Rotation = 45 }, face)
	gloss28(face, UDim2.fromOffset(r, 5), UDim2.new(1, -2 * r, 0, math.floor(CH * 0.28)), math.floor(r * 0.6), 0.35, 0)
	face.Activated:Connect(function()
		UI.Sfx("click")
		openDetail(c.uid)
	end)
	local e = { car = c, def = def, tab = tab }
	local sx, sy, sw, sh = 12, 12, 196, 156
	if ph then
		sx, sy, sw, sh = 10, 10, 124, 118
	end
	showcase(face, def, sw, sh, { Position = UDim2.fromOffset(sx, sy), PillH = ph and 20 or 22, PillSize = ph and 11 or 13, Viewport = withVp, Rays = G.rays, ZIndex = 3,
		Radius = ph and 18 or 20 })
	local starSize = ph and 18 or 23
	local _, setStars = starsPill(face, starSize, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromOffset(sx + sw / 2, sy + sh - 5), ZIndex = 4 })
	-- the level as stars (drawn once: a level change rebuilds the list)
	setStars(c.level)
	local rx = sx + sw + (ph and 10 or 14)
	local rw = CW - rx - (ph and 10 or 16)
	local ns = ph and 19 or 24
	vlabel(face, { Text = def.name, TextSize = ns, NoFit = true, Truncate = true, Position = UDim2.fromOffset(rx, ph and 8 or 10), Size = UDim2.fromOffset(rw, ns + 10), ZIndex = 4 })
	-- income chip (+ the gear chip: beside it on desktop, under it on phones)
	local info = new("Frame", { Name = "Info", BackgroundTransparency = 1, Position = UDim2.fromOffset(rx, ph and 42 or 46), Size = UDim2.fromOffset(rw, ph and 74 or 46), ZIndex = 4 }, face)
	local infoList = list(info, ph and Enum.FillDirection.Vertical or Enum.FillDirection.Horizontal, ph and 6 or 8, Enum.HorizontalAlignment.Left, ph and Enum.VerticalAlignment.Top or Enum.VerticalAlignment.Center)
	fitRow(info, infoList, 0.6)
	local ih = ph and 38 or 44
	local inc = new("Frame", { Name = "IncomeChip", BackgroundColor3 = V.ink, BackgroundTransparency = 0.28, BorderSizePixel = 0, AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, ih), LayoutOrder = 1 }, info)
	corner(inc, 999)
	new("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 12) }, inc)
	list(inc, Enum.FillDirection.Horizontal, 5, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	toyIcon(inc, "coin", ph and 30 or 34, { LayoutOrder = 1 })
	e.income = vlabel(inc, { Auto = true, Text = "", TextSize = ph and 21 or 27, Color = V.money, Size = UDim2.fromOffset(0, ih), LayoutOrder = 2 })
	-- gear chip while a gear runs (ticked every second by UI.TickGarageGears)
	local tag = UI.GearTag and UI.GearTag(c)
	local gh = ph and 28 or 30
	local gc = new("Frame", { Name = "GearChip", BackgroundColor3 = C(22, 194, 200), BorderSizePixel = 0, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, gh),
		LayoutOrder = 2 }, info)
	corner(gc, 999)
	inkStroke(gc, 3)
	new("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 10) }, gc)
	list(gc, Enum.FillDirection.Horizontal, 4, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	toyIcon(gc, "gear", gh - 4, { LayoutOrder = 1 })
	e.gearLabel = vlabel(gc, { Auto = true, Text = tag or "", TextSize = 15, Size = UDim2.fromOffset(0, gh), Drop = 0, Stroke = 2, LayoutOrder = 2 })
	e.gearChip = gc
	e.gearChip.Visible = tag ~= nil
	-- action row: main candy (UPGRADE / MAX LEVEL / PARK) + the round secondary (STORE box / SELL money bag)
	local bh = 56
	local bx, by, bw = rx, 106, rw - bh - 10
	if ph then
		bx, by, bw = 12, 140, 242
	end
	local secX = bx + bw + 10
	local uid = c.uid
	local function cur()
		local ent = G.cards[uid]
		return ent and ent.car or c
	end
	if tab == "parked" then
		e.prim = candy(face, { Name = "Upgrade", Style = "blue", Icon = "up", IconSize = 35, Text = T("btn_upgrade"), TextSize = 21, ChipSize = 15, Gap = 6, Depth = 7,
			Position = UDim2.fromOffset(bx, by), Size = UDim2.fromOffset(bw, bh), ZIndex = 5, OnClick = function()
				upgradeCar(cur())
			end })
		candy(face, { Name = "Store", Style = "orange", Round = true, Icon = "store", IconSize = 40, Depth = 7, Position = UDim2.fromOffset(secX, by), Size = UDim2.fromOffset(bh, bh),
			ZIndex = 5, OnClick = function()
				actions.Remove(uid)
			end })
	else
		e.prim = candy(face, { Name = "Park", Style = "green", Icon = "park", IconSize = 35, Text = T("btn_place"), TextSize = 23, Gap = 6, Depth = 7,
			Position = UDim2.fromOffset(bx, by), Size = UDim2.fromOffset(bw, bh), ZIndex = 5, OnClick = function()
				local st = store.State
				if st then
					actions.Place(uid, freeSlot(st))
				end
			end })
		candy(face, { Name = "Sell", Style = "red", Round = true, Icon = "bag", IconSize = 40, Depth = 7, Position = UDim2.fromOffset(secX, by), Size = UDim2.fromOffset(bh, bh),
			ZIndex = 5, OnClick = function()
				confirmSell(cur())
			end })
	end
	G.cards[uid] = e
	return e
end

---------------------------------------------------------------- panel
local refreshGarage

local function buyBay()
	local st = store.State
	if not st then
		return
	end
	if not EconomyConfig.SlotCosts[st.slots + 1] then
		UI.Toast("All parking bays are bought!", "warn")
	elseif st.slots + 1 > (st.floors or 1) * 6 then
		actions.BuyFloor(st.floors or 1)
	else
		actions.BuySlot(st.slots)
	end
end

local function sellCommons()
	local st = store.State
	if not st then
		return
	end
	local uids, total = {}, 0
	for _, car in ipairs(st.cars) do
		local def = CarConfig.ById[car.typeId]
		if def and not car.slot and def.rarity == "Common" and #uids < 100 then
			table.insert(uids, car.uid)
			total = total + CarConfig.SellPrice(def, car.level)
		end
	end
	if #uids == 0 then
		UI.Toast("No Common cars in storage", "warn")
		return
	end
	UI.Confirm("SELL " .. #uids .. " CARS?", string.format("All Common cars in storage for <b>$%s</b>.\nParked cars are never sold.", Util.FormatNumber(total)), "SELL ALL", P.red, function()
		actions.SellMany(uids)
	end)
end

-- the empty-state GO THROW!: there is no throw menu any more, the garage closes and the player is sent to the platform
local function goThrow()
	UI.TogglePanel(nil)
	if store.BankedTotal() > 0 then
		UI.Toast("Press THROW at your platform: all your parts go in, one car comes out", "info")
	else
		UI.Toast(T("n_noPart"), "warn")
	end
end

-- v28 layout (docs/figma/v28_garage_mycars_desktop.png). Desktop 1180 x 664: income plaque + PARK BEST + SLOT,
-- MY CARS / STORAGE tabs (+ SELL COMMONS on the right), the scroll well with 2 columns of 524 x 180 cards.
-- Phones 374 x 780: plaque, PARK BEST / SLOT, tabs, SELL COMMONS (storage tab), one column of 328 x 210 cards.
local function buildGarage()
	local ph = isCompact()
	G = { cards = {}, compact = ph, rays = {} }
	local W, H = ph and 374 or 1180, ph and 780 or 664
	G.W, G.H = W, H
	local p = panel28("garage", T("btn_garage"), "garage", W, H, { Compact = ph, Fit = ph and fitScale(W, H + 12) or nil })
	local c = p.card

	-- income plaque: navy pill, the coin overhanging on the left, the bays pill on the right
	local px, py, pw, phh = 40, 62, 508, 74
	if ph then
		px, py, pw, phh = 27, 50, 332, 66
	end
	local plq = new("Frame", { Name = "Income", BackgroundTransparency = 1, Position = UDim2.fromOffset(px, py), Size = UDim2.fromOffset(pw, phh), ZIndex = 4 }, c)
	local pslab = new("Frame", { BackgroundColor3 = V.shadow, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 6), Size = UDim2.fromScale(1, 1), ZIndex = 1 }, plq)
	corner(pslab, 999)
	inkStroke(pslab, 6)
	local pface = new("Frame", { Name = "Face", BackgroundColor3 = P.white, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = 2 }, plq)
	corner(pface, 999)
	inkStroke(pface, 6)
	grad2(pface, C(52, 64, 176), C(20, 24, 80))
	gloss28(pface, UDim2.fromOffset(30, 3), UDim2.new(1, -60, 0.4, 0), 14, 0.22, 0)
	local coinS = ph and 70 or 89
	local coinX = ph and -14 or -18
	toyIcon(plq, "coin", coinS, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, coinX, 0.5, 1), ZIndex = 5 })
	local pillW, pillH = ph and 100 or 124, ph and 46 or 52
	local tx = coinX + coinS + (ph and 4 or 8)
	vlabel(pface, { Text = "INCOME", Font = BODY, TextSize = ph and 12 or 14, Color = V.hint, Stroke = 0, Drop = 0, Position = UDim2.fromOffset(tx, ph and 3 or 4),
		Size = UDim2.fromOffset(120, ph and 14 or 16), ZIndex = 2 })
	local ias = ph and 32 or 44
	G.income = vlabel(pface, { Text = "", TextSize = ias, Color = V.money, Stroke = ph and 4 or 5, Position = UDim2.fromOffset(tx, ph and 14 or 16),
		Size = UDim2.new(1, -tx - pillW - 18, 1, -(ph and 16 or 18)), ZIndex = 2 })
	local bays = new("Frame", { Name = "Bays", BackgroundColor3 = P.white, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, ph and -10 or -12, 0.5, 0),
		Size = UDim2.fromOffset(pillW, pillH), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 3 }, pface)
	corner(bays, 999)
	inkStroke(bays, 4)
	grad2(bays, P.white, C(207, 219, 255))
	new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 12) }, bays)
	list(bays, Enum.FillDirection.Horizontal, 6, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	toyIcon(bays, "park", pillH - 10, { LayoutOrder = 1 })
	G.bays = vlabel(bays, { Auto = true, Text = "", TextSize = ph and 24 or 30, Color = V.ink, Stroke = 0, Drop = 0, Size = UDim2.fromOffset(0, pillH), LayoutOrder = 2 })

	-- PARK BEST + SLOT
	local by = ph and 130 or 62
	local b1x, b1w, b2x, b2w, bh = 568, 280, 868, 270, 70
	if ph then
		b1x, b1w, b2x, b2w, bh = 16, 166, 192, 166, 60
	end
	G.autoBtn = candy(c, { Name = "ParkBest", Style = "green", Icon = "wand", IconSize = ph and 38 or 50, Text = T("btn_autopark"), TextSize = ph and 20 or 30,
		Position = UDim2.fromOffset(b1x, by), Size = UDim2.fromOffset(b1w, bh), ZIndex = 4, OnClick = function()
			local st = store.State
			if st and #st.cars == 0 then
				UI.Toast("No cars yet - throw parts on your platform first", "warn")
			else
				actions.AutoPark()
			end
		end })
	G.slotBtn = candy(c, { Name = "Slot", Style = "blue", Icon = "plus", IconSize = ph and 32 or 40, Text = "SLOT", TextSize = ph and 20 or 30, ChipSize = ph and 15 or 21,
		Position = UDim2.fromOffset(b2x, by), Size = UDim2.fromOffset(b2w, bh), ZIndex = 4, OnClick = buyBay })
	panels.autoBtn, panels.slotBtn = G.autoBtn, G.slotBtn -- (older references)

	-- tabs (gold = active, navy = idle, red count badges) + SELL COMMONS (storage tab only; right of the tabs on
	-- desktop, its own row on phones)
	local tabY = ph and 210 or 156
	local tws = ph and { 166, 166 } or { 250, 260 }
	local txs = ph and { 16, 192 } or { 40, 312 }
	local th = ph and 56 or 60
	G.tabs = {}
	for i, tab in ipairs({ "parked", "storage" }) do
		G.tabs[tab] = candy(c, { Name = tab == "parked" and "TabMyCars" or "TabStorage", Style = "navy", Icon = tab == "parked" and "park" or "store", IconSize = ph and 34 or 40,
			Text = tab == "parked" and "MY CARS" or "STORAGE", TextSize = ph and 20 or 26, Badge = ph and 32 or 38, Position = UDim2.fromOffset(txs[i], tabY),
			Size = UDim2.fromOffset(tws[i], th), ZIndex = 4, OnClick = function()
				if state.garageTab ~= tab then
					state.garageTab = tab
					refreshGarage()
				end
			end })
	end
	panels.garageTabs = G.tabs
	G.sellCommons = candy(c, { Name = "SellCommons", Style = "red", Icon = "bag", IconSize = ph and 36 or 42, Text = "SELL COMMONS", TextSize = ph and 20 or 24,
		Badge = ph and 32 or 38, Position = ph and UDim2.fromOffset(16, 284) or UDim2.fromOffset(1138 - 340, tabY), Size = UDim2.fromOffset(ph and 342 or 340, ph and 52 or 60),
		ZIndex = 4, OnClick = sellCommons })
	panels.sellCommons = G.sellCommons

	-- the scroll well + card grid
	G.wellX = ph and 12 or 34
	G.wellY = ph and 284 or 238
	G.wellY2 = 352 -- phones, under SELL COMMONS
	G.wellW = W - 2 * G.wellX
	G.wellB = ph and 22 or 28
	G.well = well28(c, UDim2.fromOffset(G.wellX, G.wellY), UDim2.fromOffset(G.wellW, H - G.wellY - G.wellB))
	local grid = new("ScrollingFrame", { Name = "Cars", BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 4), Size = UDim2.new(1, 0, 1, -8),
		ScrollBarThickness = ph and 6 or 10, ScrollBarImageColor3 = P.white, ScrollBarImageTransparency = 0.25, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y, ZIndex = 2 }, G.well)
	new("UIGridLayout", { CellSize = UDim2.fromOffset(ph and 328 or 524, (ph and 210 or 180) + 7), CellPadding = UDim2.fromOffset(ph and 0 or 20, ph and 14 or 16),
		SortOrder = Enum.SortOrder.LayoutOrder }, grid)
	new("UIPadding", { PaddingTop = UDim.new(0, ph and 10 or 12), PaddingBottom = UDim.new(0, 14), PaddingLeft = UDim.new(0, ph and 8 or 16) }, grid)
	G.grid = grid
	panels.carList = grid

	-- empty state: the big toy car with a "?" bubble, title, sub line (+ GO THROW! when there is no car at all)
	local empty = new("Frame", { Name = "Empty", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 3 }, G.well)
	new("UIPadding", { PaddingTop = UDim.new(0, ph and 26 or 12) }, empty)
	list(empty, Enum.FillDirection.Vertical, ph and 12 or 10, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Top)
	local as = ph and 150 or 150
	local art = new("Frame", { Name = "Art", BackgroundTransparency = 1, Size = UDim2.fromOffset(as + 40, as), LayoutOrder = 1 }, empty)
	toyIcon(art, "car", as, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
	local q = candy(art, { Name = "Q", Style = "gold", Round = true, Text = "?", TextSize = ph and 34 or 38, Size = UDim2.fromOffset(ph and 56 or 62, ph and 56 or 62), Depth = 5,
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, -4), ZIndex = 3 })
	q.face.Active = false
	G.emptyTitle = vlabel(empty, { Text = "", TextSize = ph and 28 or 38, Wrapped = true, AlignX = Enum.TextXAlignment.Center, Size = UDim2.new(1, -28, 0, ph and 70 or 46),
		LayoutOrder = 2 })
	G.emptySub = vlabel(empty, { Text = "", Font = BODY, TextSize = ph and 18 or 22, Color = V.hint, Stroke = 2, Drop = 0, Wrapped = true, AlignX = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, -28, 0, ph and 48 or 30), LayoutOrder = 3 })
	local gw, gh = ph and 280 or 330, ph and 66 or 72
	local goHolder = new("Frame", { Name = "Go", BackgroundTransparency = 1, Size = UDim2.fromOffset(gw, gh + 12), LayoutOrder = 4 }, empty)
	candy(goHolder, { Name = "GoThrow", Style = "green", Icon = "car", IconSize = ph and 44 or 50, Text = "GO THROW!", TextSize = ph and 28 or 32, Position = UDim2.fromOffset(0, 2),
		Size = UDim2.fromOffset(gw, gh), ZIndex = 2, OnClick = goThrow })
	G.goThrow = goHolder
	G.empty = empty
end

-- drops the cards (and their 3D previews); the next refresh builds them again
local function clearCards()
	if G.grid then
		clear(G.grid)
	end
	G.cards = {}
	G.rays = {}
	G.sig = nil
end

-- money ticks: income figures, button colours and prices (no rebuild)
local function garageMoney()
	local st = store.State
	if not st or state.open ~= "garage" or not G.grid then
		return
	end
	G.income.Text = "+" .. money(store.Income) .. "/s"
	local cost = EconomyConfig.SlotCosts[st.slots + 1]
	local floors = st.floors or 1
	if cost and st.slots + 1 > floors * 6 then
		local fc = EconomyConfig.FloorCosts[floors + 1]
		G.slotBtn.SetColor(fc and store.Money >= fc and "orange" or "grey")
		G.slotBtn.SetText("LEVEL " .. (floors + 1), fc and money(fc) or nil)
	elseif cost then
		G.slotBtn.SetColor(store.Money >= cost and "blue" or "grey")
		G.slotBtn.SetText("SLOT", money(cost))
	else
		G.slotBtn.SetColor("grey")
		G.slotBtn.SetText("SLOT", T("btn_max"))
	end
	local now = store.ServerNow()
	for _, e in pairs(G.cards) do
		updateCard(e, now)
	end
	updateDetail(st)
end

refreshGarage = function()
	local st = store.State
	if not st or state.open ~= "garage" or not G.grid then
		closeDetail()
		if G.sig then
			clearCards() -- frees the 3D previews while the panel is closed
		end
		G.sigTab = nil
		raysStep() -- stops the shared spin loop
		return
	end
	local ph = G.compact
	local parked, stored, commons = 0, 0, 0
	for _, car in ipairs(st.cars) do
		if car.slot then
			parked = parked + 1
		else
			stored = stored + 1
			local def = CarConfig.ById[car.typeId]
			if def and def.rarity == "Common" then
				commons = commons + 1
			end
		end
	end
	local tab = state.garageTab
	G.bays.Text = string.format("%d/%d", parked, st.slots)
	G.autoBtn.SetColor(#st.cars > 0 and "green" or "grey")
	G.tabs.parked.SetBadge(parked > 0 and tostring(parked) or nil)
	G.tabs.storage.SetBadge(stored > 0 and tostring(stored) or nil)
	G.tabs.parked.SetColor(tab == "parked" and "gold" or "navy")
	G.tabs.storage.SetColor(tab == "storage" and "gold" or "navy")
	G.sellCommons.holder.Visible = tab == "storage" and #st.cars > 0
	commons = math.min(commons, 100) -- sellCommons sells at most 100 per press
	G.sellCommons.SetBadge(commons > 0 and tostring(commons) or nil)
	G.sellCommons.SetColor(commons > 0 and "red" or "grey")
	if ph then
		-- phones: SELL COMMONS takes its own row above the well
		local y = G.sellCommons.holder.Visible and G.wellY2 or G.wellY
		G.well.Position = UDim2.fromOffset(G.wellX, y)
		G.well.Size = UDim2.fromOffset(G.wellW, G.H - y - G.wellB)
	end
	local cars = {}
	for _, car in ipairs(sortedCars(st)) do
		if (tab == "parked") == (car.slot ~= nil) and CarConfig.ById[car.typeId] then
			table.insert(cars, car)
		end
	end
	-- rebuild only when what the cards show changed
	local sig = { tab }
	for _, car in ipairs(cars) do
		local g = type(car.gear) == "table" and car.gear or nil
		local active = UI.GearTag and UI.GearTag(car) ~= nil
		table.insert(sig, string.format("%s:%s:%s:%s:%s:%s", tostring(car.uid), tostring(car.typeId), tostring(car.level), tostring(car.slot),
			g and tostring(g.id) .. "/" .. tostring(g.exp) or "-", active and "g" or ""))
	end
	sig = table.concat(sig, "|")
	if sig ~= G.sig then
		clearCards()
		G.sig = sig
		for i, car in ipairs(cars) do
			buildCard(car, i, tab, i <= GARAGE_VIEWPORTS)
		end
		if G.sigTab ~= tab then
			G.grid.CanvasPosition = Vector2.zero -- a new tab starts at the top (an upgrade keeps the scroll)
			G.sigTab = tab
		end
		raysLoop()
	else
		-- same cards: point them at this push's car tables (gear countdowns read them)
		for _, car in ipairs(cars) do
			local e = G.cards[car.uid]
			if e then
				e.car = car
			end
		end
	end
	G.grid.Visible = #cars > 0
	G.empty.Visible = #cars == 0
	if #cars == 0 then
		if #st.cars == 0 then
			G.emptyTitle.Text = "Throw parts to catch your first car!"
			G.emptySub.Text = "Grab parts in the city, then throw them on your trap."
		elseif tab == "storage" then
			G.emptyTitle.Text = "All your cars are parked!"
			G.emptySub.Text = "Cars you STORE wait here."
		else
			G.emptyTitle.Text = "No cars parked yet!"
			G.emptySub.Text = "Open STORAGE and press PARK."
		end
		G.goThrow.Visible = #st.cars == 0
	end
	garageMoney()
end

-- v24: the gear chips' countdowns, every second while the garage is open (no list rebuild)
function UI.TickGarageGears()
	if state.open ~= "garage" then
		return
	end
	for _, e in pairs(G.cards) do
		if e.gearChip then
			local tag = UI.GearTag and UI.GearTag(e.car)
			e.gearChip.Visible = tag ~= nil
			e.gearLabel.Text = tag or ""
		end
	end
	if detail and store.State then
		updateDetail(store.State)
	end
end

-- the screen changed size: phones switch between the desktop and the stacked layout, the phone panel re-fits
local function garageRelayout()
	local p = panels.garage
	if not p then
		return
	end
	if isCompact() ~= G.compact then
		local wasOpen = state.open == "garage"
		closeDetail()
		p.root:Destroy()
		panels.garage = nil
		buildGarage()
		panels.garage.root.Visible = wasOpen
		refreshGarage()
	elseif p.fit then
		p.fit.Scale = fitScale(G.W, G.H + 12)
	end
end

-- CARS index
local function buildIndex()
	local p = panelShell("index", T("index_title"), 900, 580, P.green)
	panels.indexInfo = text(p.content, { Text = "", Font = BODY, TextSize = 19, TextColor3 = P.ink, Size = UDim2.new(1, 0, 0, 26), ZIndex = 22 })
	local s = new("ScrollingFrame", { Position = UDim2.fromOffset(0, 34), Size = UDim2.new(1, 0, 1, -34), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 8,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 22 }, p.content)
	-- 4 x 196 + 3 x 12 = 820 of the 834 px inside the padding; +8 px height for the rarity strip and the shadow slab
	new("UIGridLayout", { CellSize = UDim2.fromOffset(196, 158), CellPadding = UDim2.fromOffset(12, 12), SortOrder = Enum.SortOrder.LayoutOrder }, s)
	padding(s, 8, 14)
	panels.indexGrid = s
	panels.indexCards = {}
end

local function refreshIndex()
	local st = store.State
	if not st or state.open ~= "index" then
		return
	end
	local found, total, _, mult = CarConfig.IndexStats(st.discovered or {})
	panels.indexInfo.Text = T("index_found", found, total) .. "   ·   " .. T("index_bonus", string.format("%.2f", mult)) .. "   ·   " .. T("index_hint")
	for i, def in ipairs(CarConfig.List) do
		local known = st.discovered and st.discovered[def.id]
		local cd = panels.indexCards[def.id]
		if not cd or cd.known ~= known then
			if cd then
				cd.frame:Destroy()
			end
			local rc = rarityColor(def.rarity)
			-- v23: ink outline + shadow; the rarity is a strip along the top
			local f, holder = card(panels.indexGrid, { Color = known and P.card or C(60, 64, 76), Accent = rc, AccentTop = true, Radius = 18, LayoutOrder = i, ZIndex = 23 })
			if known then
				carViewport(f, def, { Size = UDim2.new(1, 0, 1, -44), ZIndex = 24 })
			else
				text(f, { Text = "?", TextSize = 70, Size = UDim2.new(1, 0, 1, -44), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = rc, ZIndex = 24 })
			end
			text(f, { Text = known and def.name or T("index_unknown"), TextSize = 17, TextColor3 = known and P.ink or P.white, Outline = false, AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.new(0, 0, 1, -20), Size = UDim2.new(1, 0, 0, 22), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 24 })
			-- darker rarity tone on the white card (the light Common / Legendary hues washed out); bright on the dark one
			text(f, { Text = string.upper(T("rarity_" .. def.rarity)), Font = BODY, TextSize = 14, TextColor3 = known and lift(rc, -0.3) or rc, AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.new(0, 0, 1, -2), Size = UDim2.new(1, 0, 0, 18), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 24 })
			panels.indexCards[def.id] = { frame = holder, known = known }
		end
	end
end

function UI.TogglePanel(name)
	if name ~= nil and state.cine then
		return -- no menus over a cinematic
	end
	if name ~= nil and state.open == name then
		name = nil
	end
	closeConfirm()
	for n, p in pairs(panels) do
		if type(p) == "table" and p.root and p.scale then
			if n == name then
				p.root.Visible = true
				if p.onOpen then
					p.onOpen() -- v28 panels: pop-in + ribbon drop
				else
					p.scale.Scale = 0.6
					tween(p.scale, 0.28, { Scale = 1 }, Enum.EasingStyle.Back)
				end
			else
				p.root.Visible = false
			end
		end
	end
	state.open = name
	if name then
		UI.Sfx("open")
	end
	hud.banner.Visible = name == nil -- a panel shows its own title; the top lane stays free for the tutorial card
	noteLayout()
	pcall(function() -- world prompts (E/F at the garage, NPCs) only when no panel is open
		game:GetService("ProximityPromptService").Enabled = name == nil and not state.cine
	end)
	UI.Refresh()
end

-- Cinematic mode (THROW fade, car drop, WRECKED screen): the whole HUD hides, open panels close and cannot open,
-- proximity prompts and movement are off. Calls are counted, every SetCinematic(true) has one SetCinematic(false).
local cineDepth = 0
function UI.SetCinematic(on)
	cineDepth = math.max(0, cineDepth + (on and 1 or -1))
	local active = cineDepth > 0
	if (state.cine == true) == active then
		return
	end
	state.cine = active
	root.Visible = not active
	hud.toasts.Visible = not active
	Players.LocalPlayer:SetAttribute("Cinematic", active) -- world helpers (guide beam) hide too
	pcall(function()
		game:GetService("ProximityPromptService").Enabled = not active and state.open == nil
	end)
	if active then
		-- a failing hook must never leave the game half in cinematic mode
		pcall(UI.CloseOverlays)
		pcall(UI.TogglePanel, nil) -- closing is allowed in cinematic mode, opening is not
	end
	pcall(function()
		local pm = require(Players.LocalPlayer:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule"))
		local controls = pm:GetControls()
		if active then
			controls:Disable()
		else
			controls:Enable()
		end
	end)
	if not active then
		pcall(UI.Refresh)
	end
end

function UI.IsCinematic()
	return state.cine == true
end

-- other modules register closers for their own pop-ups (trade request card, confirm dialogs, ...)
UI.Overlays = { closeConfirm, closeDetail }
function UI.CloseOverlays()
	for _, fn in ipairs(UI.Overlays) do
		pcall(fn)
	end
end

---------------------------------------------------------------- reveal
-- v22 "WOW" reveal: build-up (black silhouette hovering over a shaking disc, pulsing "?", energy rings pulled in,
-- the badge climbing the rarity tiers faster and faster) -> impact (flash, the car lights up and drops onto the
-- disc, shockwaves, confetti + stars, box shake, rays spin up) -> name pops letter by letter, income counts up,
-- NEW! stamp slams in last. Longer and bigger the rarer the car (Common ~1.5 s build-up, Legendary ~3.1 s).
local MYSTERY = C(206, 212, 228)
local REVEAL_AMBIENT, REVEAL_LIGHT = C(200, 200, 210), C(255, 250, 240)
local GOLD = C(255, 200, 70)
local CAR_AT = UDim2.fromOffset(350, 236) -- centre of the car in the box
local DISC_AT = UDim2.fromOffset(350, 352)

local function buildReveal()
	-- showcase: blurred world, rarity backdrop with turning rays + light streaks, car spinning on a glowing turntable
	local r = new("TextButton", { Name = "Reveal", Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C(6, 7, 12), BackgroundTransparency = 0, Visible = false, ZIndex = 60 }, overlay)
	local glow = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.48), Size = UDim2.fromScale(1.4, 1.4), BackgroundColor3 = P.yellow, BackgroundTransparency = 0, BorderSizePixel = 0, ZIndex = 60 }, r)
	new("UIAspectRatioConstraint", {}, glow)
	corner(glow, 2000)
	local glowGrad = new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.5, 0.85), NumberSequenceKeypoint.new(1, 1) }), Rotation = 90 }, glow)
	local rays = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromOffset(10, 10), BackgroundTransparency = 1, ZIndex = 60 }, r)
	for k = 0, 11 do
		local ray = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(2000, 60), Rotation = k * 15, BackgroundColor3 = P.yellow, BackgroundTransparency = 0.8, BorderSizePixel = 0, ZIndex = 60 }, rays)
		new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.2), NumberSequenceKeypoint.new(1, 1) }) }, ray)
	end
	-- light streaks sweeping across + floating sparkles
	local streaks, sparks = {}, {}
	for k = 1, 3 do
		local st = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.new(0.5, 0, 0, 6 + k * 3), Rotation = -18, BackgroundColor3 = C(255, 255, 255), BackgroundTransparency = 0.6, BorderSizePixel = 0, ZIndex = 61 }, r)
		new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }) }, st)
		streaks[k] = st
	end
	for k = 1, 26 do
		local sp = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(6, 6), BackgroundColor3 = C(255, 255, 255), BorderSizePixel = 0, ZIndex = 61 }, r)
		corner(sp, 3)
		sparks[k] = { f = sp, x = math.random(), y = math.random(), v = 0.03 + math.random() * 0.06, s = 3 + math.random() * 7 }
	end
	-- Legendary: gold glow along the screen edges (pulses)
	local rim = new("Frame", { Name = "Rim", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 61 }, r)
	local rimEdges = {}
	for _, e in ipairs({
		{ UDim2.fromScale(0, 0), UDim2.new(1, 0, 0, 110), 90, Vector2.zero },
		{ UDim2.fromScale(0, 1), UDim2.new(1, 0, 0, 110), -90, Vector2.new(0, 1) },
		{ UDim2.fromScale(0, 0), UDim2.new(0, 110, 1, 0), 0, Vector2.zero },
		{ UDim2.fromScale(1, 0), UDim2.new(0, 110, 1, 0), 180, Vector2.new(1, 0) },
	}) do
		local f = new("Frame", { AnchorPoint = e[4], Position = e[1], Size = e[2], BackgroundColor3 = GOLD, BorderSizePixel = 0, ZIndex = 61 }, rim)
		new("UIGradient", { Transparency = NumberSequence.new(0, 1), Rotation = e[3] }, f)
		table.insert(rimEdges, f)
	end
	local box = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(700, 640), BackgroundTransparency = 1, ZIndex = 61 }, r)
	local sc = new("UIScale", {}, box)
	local top = text(box, { Text = T("reveal_new"), TextSize = 34, Size = UDim2.new(1, 0, 0, 40), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 62 })
	local badge = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 46), Size = UDim2.fromOffset(330, 54), BackgroundColor3 = P.white, ZIndex = 62 }, box)
	corner(badge, 27)
	stroke(badge, P.ink, 4)
	local badgeGrad = gradient(badge, P.yellow)
	local badgeScale = new("UIScale", {}, badge)
	-- Epic+: a shine stripe runs over the badge (same rounded shape, transparent but for the moving band)
	local badgeShine = new("Frame", { Name = "Shine", Size = UDim2.fromScale(1, 1), BackgroundColor3 = P.white, BorderSizePixel = 0, Visible = false, ZIndex = 62 }, badge)
	corner(badgeShine, 27)
	local badgeShineGrad = new("UIGradient", { Transparency = RevealFx.ShineBand(0.25, 0.1), Rotation = 20 }, badgeShine)
	local rarity = text(badge, { Text = "", TextSize = 36, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 63, Outline = 3 })
	-- turntable: glowing ellipse under the car
	local disc = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = DISC_AT, Size = UDim2.fromOffset(470, 90), BackgroundColor3 = P.yellow, BorderSizePixel = 0, ZIndex = 61 }, box)
	corner(disc, 200)
	new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(0.5, 0.25), NumberSequenceKeypoint.new(1, 0.9) }) }, disc)
	local ring = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = DISC_AT, Size = UDim2.fromOffset(420, 70), BackgroundTransparency = 1, ZIndex = 61 }, box)
	corner(ring, 200)
	local ringStroke = stroke(ring, P.white, 4)
	local vpHolder = new("Frame", { Position = UDim2.fromOffset(40, 106), Size = UDim2.fromOffset(620, 300), BackgroundTransparency = 1, ZIndex = 62 }, box)
	-- the pulsing "?" over the silhouette (TextSize tops out at 100: a UIScale makes it bigger)
	local q = text(box, { Text = "?", TextSize = 100, NoFit = true, AnchorPoint = Vector2.new(0.5, 0.5), Position = CAR_AT, Size = UDim2.fromOffset(120, 120), TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center, Outline = 5, ZIndex = 63, Visible = false })
	local qScale = new("UIScale", { Scale = 1.6 }, q)
	local name = text(box, { Text = "", TextSize = 64, Position = UDim2.fromOffset(0, 410), Size = UDim2.new(1, 0, 0, 70), TextXAlignment = Enum.TextXAlignment.Center, Outline = 4, ZIndex = 62 })
	local nameScale = new("UIScale", {}, name)
	local nameGrad = new("UIGradient", { Enabled = false, Rotation = 12 }, name) -- Epic+: shine sweep over the letters
	local info = text(box, { Text = "", Font = BODY, TextSize = 24, Position = UDim2.fromOffset(0, 482), Size = UDim2.new(1, 0, 0, 30), TextXAlignment = Enum.TextXAlignment.Center, RichText = true, ZIndex = 62 })
	local stamp = text(box, { Text = "NEW!", TextSize = 46, TextColor3 = P.yellow, Rotation = -14, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(600, 120), Size = UDim2.fromOffset(160, 60), TextXAlignment = Enum.TextXAlignment.Center, Outline = 4, ZIndex = 64, Visible = false })
	local stampScale = new("UIScale", {}, stamp)
	local ok = toy(box, { Text = T("btn_awesome"), Color = P.green, Size = UDim2.fromOffset(300, 86), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), ZIndex = 63,
		OnClick = function() UI.HideReveal() end })
	local okScale = new("UIScale", {}, ok.holder)
	-- impact flash over everything
	local flash = new("Frame", { Name = "Flash", Size = UDim2.fromScale(1, 1), BackgroundColor3 = P.white, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 70 }, r)
	panels.reveal = { root = r, rays = rays, box = box, sc = sc, top = top, badge = badge, badgeGrad = badgeGrad, badgeScale = badgeScale, badgeShine = badgeShine,
		badgeShineGrad = badgeShineGrad, rarity = rarity, vpHolder = vpHolder, name = name, nameScale = nameScale, nameGrad = nameGrad, info = info, ok = ok, okScale = okScale,
		glow = glow, glowGrad = glowGrad, disc = disc, ringStroke = ringStroke, streaks = streaks, sparks = sparks, stamp = stamp, stampScale = stampScale,
		q = q, qScale = qScale, flash = flash, rim = rim, rimEdges = rimEdges, closableAt = 0 }
	r.Activated:Connect(function()
		-- tap anywhere closes, but never before the car is revealed (impact + 0.5 s; also eats the tap meant for the throw)
		if os.clock() >= (panels.reveal.closableAt or 0) then
			UI.HideReveal()
		end
	end)
end

-- ends the running reveal session: every connection, tween, particle burst and effect layer goes
local function endReveal(rv)
	local s = rv.sess
	if not s then
		return
	end
	rv.sess = nil
	for _, c in ipairs(s.conns) do
		c:Disconnect()
	end
	for _, x in ipairs(s.tweens) do
		x:Cancel()
	end
	for _, fn in ipairs(s.stops) do
		pcall(fn)
	end
	s.back:Destroy()
	s.front:Destroy()
	rv.flash.BackgroundTransparency = 1
	rv.rim.Visible = false
	rv.box.Position = UDim2.fromScale(0.5, 0.5)
	rv.badge.Rotation = 0
	rv.disc.Position = DISC_AT
end

function UI.HideReveal()
	local rv = panels.reveal
	endReveal(rv)
	if rv.root.Visible then
		rv.root.Visible = false
		clear(rv.vpHolder) -- frees the showcase car
		if rv.blur then
			rv.blur:Destroy()
			rv.blur = nil
		end
		local cb = rv.onClosed
		rv.onClosed = nil
		if cb then
			cb()
		end
	end
end

function UI.ShowReveal(res, onClosed)
	local rv = panels.reveal
	local def = CarConfig.ById[res.typeId]
	if not def then
		return
	end
	-- a reveal still running: end it first; whoever waited for that one is told it closed
	endReveal(rv)
	local prev = rv.onClosed
	rv.onClosed = onClosed
	if prev and prev ~= onClosed then
		task.spawn(prev)
	end
	local rc = rarityColor(res.rarity)
	local lvl = CarConfig.Rarities[res.rarity].index
	local prism = CarConfig.Rarities[res.rarity].prism == true -- v27 Mythic: the scene cycles through the rainbow
	local shakeK = Players.LocalPlayer:GetAttribute("Opt_shake") == false and 0 or 1
	-- build-up: Common 1.5 s, Uncommon 1.9, Rare 2.3, Epic 2.7, Legendary 3.1 (a faster trap pass trims it a little)
	local buildT = math.max(1, (1.1 + 0.4 * lvl) / math.sqrt(math.max(1, res.speed or 1)))
	local carName = string.upper(def.name)
	local income = CarConfig.IncomeAt(def, 1)
	local rest = {}
	table.insert(rest, (res.merged and string.format("Merged into your copy - now Lv %d", res.merged))
		or (res.sold and string.format("Garage full - sold for $%s", Util.FormatNumber(res.sold)))
		or (res.slot and T("reveal_placed", res.slot)) or T("reveal_stored"))
	if res.isNew and res.bonus and res.bonus > 0 then
		table.insert(rest, T("reveal_first", Util.FormatNumber(res.bonus)))
	end
	if res.pityUsed then
		table.insert(rest, T("reveal_pity"))
	end
	local function infoText(v)
		local parts = { string.format('<font color="#34D058">+%s/s</font>', Util.FormatNumber(v)) }
		for _, l in ipairs(rest) do
			table.insert(parts, l)
		end
		return table.concat(parts, "  ·  ")
	end

	local s = { conns = {}, tweens = {}, stops = {}, t0 = os.clock(), tint = MYSTERY }
	s.back = new("Frame", { Name = "FxBack", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 61 }, rv.box)
	s.front = new("Frame", { Name = "FxFront", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 66 }, rv.box)
	rv.sess = s
	local function live()
		return rv.sess == s
	end
	local function stw(o, t, props, style, dir)
		local x = tween(o, t, props, style, dir)
		table.insert(s.tweens, x)
		return x
	end
	local function later(d, fn)
		task.delay(d, function()
			if live() then
				fn()
			end
		end)
	end
	-- the whole scene takes the colour of the current tier (neutral silver while it is still "?")
	local function tint(c)
		s.tint = c
		for _, ray in ipairs(rv.rays:GetChildren()) do
			ray.BackgroundColor3 = c
		end
		rv.glow.BackgroundColor3 = c
		rv.disc.BackgroundColor3 = c
		rv.ringStroke.Color = lift(c, 0.4)
		rv.badgeGrad.Color = ColorSequence.new(lift(c, 0.35), c)
		rv.q.TextColor3 = lift(c, 0.55)
	end

	-- reset everything a previous reveal may have left
	rv.top.Text = "WHAT DID YOU CATCH?"
	rv.rarity.Text = "?  ?  ?"
	rv.badgeScale.Scale = 1
	rv.badge.Rotation = 0
	rv.badgeShine.Visible = false
	rv.name.Text = carName
	rv.name.MaxVisibleGraphemes = 0
	rv.name.TextColor3 = rc
	rv.nameScale.Scale = 1
	rv.nameGrad.Enabled = false
	rv.info.Text = ""
	rv.info.TextTransparency = 1
	rv.stamp.Visible = false
	rv.stampScale.Scale = 1
	rv.ok.holder.Visible = false
	rv.okScale.Scale = 1
	rv.q.Visible = true
	rv.qScale.Scale = 1.6
	rv.flash.BackgroundColor3 = P.white
	rv.flash.BackgroundTransparency = 1
	rv.rim.Visible = false
	rv.glow.BackgroundTransparency = 0.55
	rv.closableAt = math.huge
	for _, sp in ipairs(rv.sparks) do
		sp.f.BackgroundColor3 = P.white
	end
	tint(MYSTERY)

	-- the car: a black silhouette until the impact (ImageColor3 black hides even neon parts)
	clear(rv.vpHolder)
	rv.vpHolder.Position = UDim2.fromOffset(40, 51)
	local vp, model = carViewport(rv.vpHolder, def, { Size = UDim2.fromScale(1, 1), ZIndex = 62 })
	vp.ImageColor3 = C(0, 0, 0)
	vp.Ambient = C(0, 0, 0)
	vp.LightColor = C(0, 0, 0)
	-- safety: CarPreload has normally downloaded this car already; the impact waits (max 0.8 s) if it has not
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync({ model })
		end)
		s.modelReady = true
	end)
	if not rv.blur then
		rv.blur = new("BlurEffect", { Name = "RevealBlur", Size = 0 }, game:GetService("Lighting"))
		tween(rv.blur, 0.35, { Size = 22 })
	end
	rv.root.Visible = true
	rv.shownAt = os.clock()
	rv.sc.Scale = 0.2
	stw(rv.sc, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
	UI.Sfx("charge")

	-- per frame: rays, glow, streaks, sparks, turntable, hover/drop, shakes
	local rayAngle, camA = 0, math.rad(35)
	table.insert(s.conns, RunService.RenderStepped:Connect(function(dt)
		local now = os.clock()
		local t = now - s.t0
		local imp = s.impact
		local f = imp and 1 or math.clamp(t / buildT, 0, 1)
		local since = imp and (now - imp) or 0
		local base = 18 + lvl * 4
		rayAngle = (rayAngle + (imp and (base + 900 * math.exp(-since * 2.5)) or (10 + f * 110)) * dt) % 360
		rv.rays.Rotation = rayAngle
		local g = imp and (1.3 + math.sin(t * 2) * 0.05) or (1.2 + f * 0.1 + math.sin(t * (6 + f * 8)) * (0.02 + f * 0.04))
		rv.glow.Size = UDim2.fromScale(g, g)
		for k, st in ipairs(rv.streaks) do
			local ph = ((t * (0.35 + k * 0.12)) + k * 0.33) % 1.6 - 0.3
			st.Position = UDim2.fromScale(ph, 0.25 + k * 0.18)
		end
		local rise = imp and (1 + lvl * 0.3) or (0.6 + f * 2.5) -- sparkles get sucked up during the build-up
		for _, sp in ipairs(rv.sparks) do
			sp.y = sp.y - sp.v * dt * rise
			if sp.y < -0.05 then
				sp.y, sp.x = 1.05, math.random()
			end
			sp.f.Position = UDim2.fromScale(sp.x + math.sin(t + sp.s) * 0.01, sp.y)
			sp.f.Size = UDim2.fromOffset(sp.s, sp.s)
			sp.f.BackgroundTransparency = 0.2 + 0.6 * math.abs(math.sin(t * 3 + sp.s))
		end
		if rv.stamp.Visible then
			rv.stamp.Rotation = -14 + math.sin(t * 4) * 4
		end
		-- turntable: slow while hidden, a fast spin on impact that settles
		camA = camA + (imp and (0.9 + 2.6 * math.exp(-since * 1.8)) or 0.35) * dt
		if model.Parent then
			fitCamera(vp, model, camA)
		end
		-- hover (trembling more and more) -> drop onto the disc with a bounce
		local x, y
		if imp then
			local a = math.clamp(since / 0.55, 0, 1)
			x, y = 0, -55 * (1 - TweenService:GetValue(a, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out))
		else
			local j = f * f * 5 * shakeK
			x, y = (math.random() - 0.5) * j, -55 + math.sin(t * 3) * 5 + (math.random() - 0.5) * j
		end
		rv.vpHolder.Position = UDim2.fromOffset(40 + x, 106 + y)
		local dj = imp and 0 or f * (4 + lvl) * shakeK
		rv.disc.Position = UDim2.fromOffset(350 + (math.random() - 0.5) * dj, 352 + (math.random() - 0.5) * dj * 0.5)
		if rv.q.Visible then
			rv.qScale.Scale = 1.6 * (1 + (0.08 + f * 0.1) * math.sin(t * (5 + f * 12)))
		end
		-- box shake after the impact (and a small kick for the NEW! stamp)
		local bm = imp and (10 + lvl * 3) * math.exp(-since * 7) or 0
		if s.kickAt then
			bm = bm + 6 * math.exp(-(now - s.kickAt) * 9)
		end
		bm = bm * shakeK
		rv.box.Position = UDim2.new(0.5, (math.random() - 0.5) * 2 * bm, 0.5, (math.random() - 0.5) * 2 * bm)
		if s.badgeAt then
			local e = now - s.badgeAt
			rv.badge.Rotation = math.sin(e * 50) * 8 * math.exp(-e * 8) * shakeK
		end
		if rv.rim.Visible then
			local p = 0.15 + 0.3 * (0.5 + 0.5 * math.sin(t * 3.2))
			for _, e in ipairs(rv.rimEdges) do
				e.BackgroundTransparency = p
				if prism then
					e.BackgroundColor3 = Color3.fromHSV((t * 0.3 + 0.5) % 1, 0.65, 1)
				end
			end
		end
		if prism and imp then
			tint(Color3.fromHSV((t * 0.3) % 1, 0.7, 1))
		end
	end))

	-- energy rings pulled into the car, faster towards the impact
	task.spawn(function()
		while live() and not s.impact do
			local f = math.clamp((os.clock() - s.t0) / buildT, 0, 1)
			RevealFx.Implode(s.front, { pos = CAR_AT, color = s.tint, dur = 0.6 - f * 0.2, thick = 4 + f * 6, from = Vector2.new(620, 620), to = Vector2.new(40, 40) })
			task.wait(math.max(0.12, 0.42 - f * 0.3))
		end
	end)

	-- timeline
	task.spawn(function()
		-- 1) tier climb: two "?" ticks, then every rarity below the real one, each tick faster; the real one lands on impact
		local steps = { false, false }
		for i = 1, lvl - 1 do
			table.insert(steps, CarConfig.RarityOrder[i])
		end
		local ratio, m = 0.78, #steps
		local first = (buildT - 0.2) * (1 - ratio) / (1 - ratio ^ m)
		task.wait(0.2)
		for j, step in ipairs(steps) do
			if not live() then
				return
			end
			rv.rarity.Text = step and string.upper(T("rarity_" .. step)) or "?  ?  ?"
			tint(step and rarityColor(step) or MYSTERY)
			rv.badgeScale.Scale = 1.18
			stw(rv.badgeScale, 0.12, { Scale = 1 })
			UI.Sfx("click")
			task.wait(first * ratio ^ (j - 1))
		end
		local w0 = os.clock()
		while live() and not s.modelReady and os.clock() - w0 < 0.8 do
			task.wait(0.05)
		end
		if not live() then
			return
		end

		-- 2) impact
		s.impact = os.clock()
		rv.closableAt = s.impact + 0.5
		tint(rc)
		for _, sp in ipairs(rv.sparks) do
			sp.f.BackgroundColor3 = math.random() < 0.5 and rc or P.white
		end
		rv.top.Text = res.isNew and T("reveal_new") or T("reveal_got")
		UI.Sfx(lvl >= 4 and "revealBig" or "reveal")
		rv.flash.BackgroundTransparency = 0
		stw(rv.flash, 0.5, { BackgroundTransparency = 1 })
		rv.q.Visible = false
		stw(vp, 0.35, { ImageColor3 = P.white, Ambient = REVEAL_AMBIENT, LightColor = REVEAL_LIGHT })
		stw(rv.glow, 0.3, { BackgroundTransparency = 0 })
		rv.rarity.Text = "★ " .. string.upper(T("rarity_" .. res.rarity)) .. " ★"
		rv.badgeScale.Scale = 2
		stw(rv.badgeScale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
		s.badgeAt = os.clock()
		-- shockwaves: two flat rings across the turntable, a round one from the car for Epic+
		RevealFx.Shockwave(s.back, { pos = DISC_AT, from = Vector2.new(120, 24), to = Vector2.new(1100, 230), dur = 0.75, color = rc, thick = 12 })
		RevealFx.Shockwave(s.back, { pos = DISC_AT, from = Vector2.new(80, 16), to = Vector2.new(820, 170), dur = 0.7, color = P.white, thick = 7, delay = 0.09 })
		if lvl >= 4 then
			RevealFx.Shockwave(s.front, { pos = CAR_AT, from = Vector2.new(60, 60), to = Vector2.new(900, 900), dur = 0.8, color = lift(rc, 0.4), thick = 9, delay = 0.16 })
		end
		table.insert(s.stops, RevealFx.Burst(s.front, { at = CAR_AT, colors = { rc, P.white, lift(rc, 0.5), P.yellow }, count = RevealFx.Count(), power = 0.85 + lvl * 0.08 }))
		if lvl >= 4 then
			-- Epic / Legendary: shine sweeps over the name and the badge
			rv.name.TextColor3 = P.white
			rv.nameGrad.Color = prism
					and ColorSequence.new({ -- Mythic: a rainbow band slides over the letters
						ColorSequenceKeypoint.new(0, C(255, 90, 130)), ColorSequenceKeypoint.new(0.25, C(255, 200, 70)),
						ColorSequenceKeypoint.new(0.5, C(120, 255, 140)), ColorSequenceKeypoint.new(0.75, C(90, 200, 255)),
						ColorSequenceKeypoint.new(1, C(200, 90, 255)),
					})
				or ColorSequence.new({
					ColorSequenceKeypoint.new(0, rc), ColorSequenceKeypoint.new(0.42, rc), ColorSequenceKeypoint.new(0.5, P.white),
					ColorSequenceKeypoint.new(0.58, rc), ColorSequenceKeypoint.new(1, rc),
				})
			rv.nameGrad.Enabled = true
			table.insert(s.tweens, RevealFx.Sweep(rv.nameGrad, 0.9, 1.1))
			rv.badgeShine.Visible = true
			table.insert(s.tweens, RevealFx.Sweep(rv.badgeShineGrad, 0.9, 1.1))
		end
		if lvl >= 5 then
			-- Legendary: gold rim glow + a second, golden flash with its own burst
			rv.rim.Visible = true
			for _, e in ipairs(rv.rimEdges) do
				e.BackgroundColor3 = prism and rc or GOLD -- a Mythic reveal recoloured the rim every frame
			end
			later(0.35, function()
				local fc = prism and rc or GOLD
				rv.flash.BackgroundColor3 = fc
				rv.flash.BackgroundTransparency = 0.15
				stw(rv.flash, 0.6, { BackgroundTransparency = 1 })
				RevealFx.Shockwave(s.front, { pos = CAR_AT, from = Vector2.new(80, 80), to = Vector2.new(1000, 1000), dur = 0.9, color = fc, thick = 12 })
				local burstCols = prism and { C(255, 90, 130), C(255, 200, 70), C(120, 255, 140), C(90, 200, 255), C(200, 90, 255), P.white }
					or { GOLD, P.white, P.yellow }
				table.insert(s.stops, RevealFx.Burst(s.front, { at = CAR_AT, colors = burstCols, count = RevealFx.Count(prism and 0.8 or 0.5), power = 1.1 }))
				UI.Sfx("combo")
			end)
		end
		later(0.5, function()
			-- AWESOME bounces in (a tap anywhere closes from now on too)
			rv.ok.holder.Visible = true
			rv.okScale.Scale = 0
			stw(rv.okScale, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)
		end)

		-- 3) the name pops in letter by letter
		task.wait(0.12)
		if not live() then
			return
		end
		UI.Sfx("fanfare")
		rv.nameScale.Scale = 1.3
		stw(rv.nameScale, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)
		local n = utf8.len(carName) or #carName
		local per = math.clamp(0.5 / math.max(n, 1), 0.025, 0.06)
		for i = 1, n do
			rv.name.MaxVisibleGraphemes = i
			task.wait(per)
			if not live() then
				return
			end
		end
		rv.name.MaxVisibleGraphemes = -1

		-- 4) info line fades in, income counts up
		rv.info.Text = infoText(0)
		stw(rv.info, 0.25, { TextTransparency = 0 })
		local c0, dur = os.clock(), 0.7
		while true do
			local a = math.min(1, (os.clock() - c0) / dur)
			rv.info.Text = infoText(math.floor(income * (1 - (1 - a) ^ 3) + 0.5))
			if a >= 1 then
				break
			end
			task.wait(1 / 30)
			if not live() then
				return
			end
		end
		UI.Sfx("ping")

		-- 5) NEW! stamp slams in last
		if res.isNew then
			task.wait(0.1)
			if not live() then
				return
			end
			rv.stamp.Visible = true
			rv.stampScale.Scale = 3
			stw(rv.stampScale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
			later(0.12, function()
				UI.Sfx("clank")
				s.kickAt = os.clock()
				RevealFx.Shockwave(s.front, { pos = UDim2.fromOffset(600, 120), from = Vector2.new(60, 40), to = Vector2.new(320, 220), dur = 0.45, color = P.yellow, thick = 6 })
			end)
		end
	end)
end

-- coin spin-bounce: a small hop on every income tick, a big wobble for anything larger (bank, sale, discovery)
local coinTweens = {}
function UI.CoinBounce(gain)
	local img, sc = hud.coin, hud.coinScale
	if not img or not sc then
		return
	end
	for _, x in ipairs(coinTweens) do
		x:Cancel()
	end
	table.clear(coinTweens)
	local big = (gain or 0) > math.max((store.Income or 0) * 2.5, 1)
	sc.Scale = big and 1.32 or 1.1
	img.Rotation = big and -24 or -7
	table.insert(coinTweens, tween(sc, big and 0.45 or 0.3, { Scale = 1 }, Enum.EasingStyle.Back))
	table.insert(coinTweens, tween(img, big and 0.7 or 0.4, { Rotation = 0 }, Enum.EasingStyle.Elastic))
end

---------------------------------------------------------------- refresh
local function refreshHud()
	local st = store.State
	hud.money.Text = "$" .. Util.FormatNumber(store.Money)
	hud.income.Text = "+" .. Util.FormatNumber(store.Income) .. " / sec"
	local carried = store.CarriedTotal()
	hud.bag.Visible = carried > 0
	if carried > 0 then
		local cap = st.carryCap or EconomyConfig.CarryCapacity
		local risk = st.run and st.run.risk or 1
		hud.bagText.Text = string.format("CARRYING  %d / %d", carried, cap) .. (risk > 1 and string.format("   RISK x%s", risk) or "")
		hud.bagFill.Size = UDim2.fromScale(math.clamp(carried / cap, 0, 1), 1)
	end
	hud.throw.holder.Visible = state.nearTrap and state.open == nil
	refreshThrowHud()
	-- "can unlock" dot on TELEPORT
	local dot = false
	for i, zid in ipairs(MapConfig.ZoneOrder) do
		local req = EconomyConfig.ZoneUnlock[zid]
		if req and (req.rebirths or 0) <= (st.rebirths or 0) and not st.zones[zid] and st.zones[MapConfig.ZoneOrder[i - 1]] and store.Money >= req.cost and store.CollectionValue >= req.minValue then
			dot = true
		end
	end
	hud.newDot.Visible = dot
	hud.canUnlock = dot
end

-- the single next goal after the tutorial: { title, body } (shown by Tutorial's objective card)
local function refreshHint()
	local st = store.State
	local goal
	if store.CarriedTotal() > 0 then
		goal = { "BANK YOUR LOOT", "Run home to the plaza, or reach the district CHECKPOINT to save it" }
	elseif store.BankedTotal() > 0 and state.nearTrap then
		goal = { "THROW YOUR PARTS", "Press THROW: all your parts go in, one car comes out" }
	end
	-- (v13: no "unlock the next district" card after the tutorial - the tutorial asks for the Highway once)
	hud.nextGoal = goal
	hud.hintFrame.Visible = false
end

UI.Hooks = {}

function UI.Refresh()
	if not store.State then
		return
	end
	for _, fn in ipairs(UI.Hooks) do
		fn(store.State, state.open)
	end
	refreshHud()
	refreshHint()
	refreshGarage()
	refreshIndex()
	refreshTeleport()
end

function UI.SetZoneName(zoneId)
	if hud.lastZone == zoneId then
		return
	end
	hud.lastZone = zoneId
	hud.zone.Text = string.upper(T("zone_" .. zoneId))
	local c = ZONE_COLOR[zoneId] or P.orange
	hud.bannerGrad.Color = ColorSequence.new(lift(c, 0.35), c)
end

function UI.SetNearTrap(v)
	if state.nearTrap ~= v then
		state.nearTrap = v
		refreshHud()
	end
end

function UI.FlashFrame()
	return hud.flash
end

function UI.Gui()
	return gui
end

function UI.Init(storeModule, actionTable)
	store, actions = storeModule, actionTable
	local player = Players.LocalPlayer
	gui = new("ScreenGui", { Name = "MainUI", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 10 })
	pcall(function()
		gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	end)
	root = new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, gui)
	local uiScale = new("UIScale", {}, root)
	-- above the Cine layer (45), same scale as the HUD: nothing of a pop-up can fall off a phone screen
	overlay = new("Frame", { Name = "Overlay", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 60 }, gui)
	local ovScale = new("UIScale", {}, overlay)
	local function rescale()
		local vp = gui.AbsoluteSize.Magnitude > 0 and gui.AbsoluteSize or (Workspace.CurrentCamera and Workspace.CurrentCamera.ViewportSize) or Vector2.new(1280, 720)
		local s = math.clamp(math.min(vp.Y / 760, vp.X / 1240), 0.5, 1.2)
		uiScale.Scale, ovScale.Scale = s, s
		root.Size = UDim2.fromScale(1 / s, 1 / s)
		overlay.Size = UDim2.fromScale(1 / s, 1 / s)
		-- the logical screen (what the panels are laid out in); the garage picks its desktop / phone layout from it
		state.logical = Vector2.new(vp.X / s, vp.Y / s)
		garageRelayout()
	end
	rescale()
	if Workspace.CurrentCamera then
		Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)
	-- ElevenLabs SFX when uploaded (SoundIds), otherwise Roblox built-in sounds
	local SoundIds = require(Shared:WaitForChild("SoundIds"))
	local FALLBACK = {
		click = { "rbxasset://sounds/button.wav", 0.35 }, open = { "rbxasset://sounds/swoosh.wav", 0.25, 1.3 },
		err = { "rbxasset://sounds/uuhhh.mp3", 0.3, 1.2 }, ping = { "rbxasset://sounds/electronicpingshort.wav", 0.45, 1.2 },
		throw = { "rbxasset://sounds/swoosh.wav", 0.6, 1.4 }, clank = { "rbxasset://sounds/clickfast.wav", 0.6, 0.6 },
		charge = { "rbxasset://sounds/electronicpingshort.wav", 0.3, 0.5 }, reveal = { "rbxasset://sounds/Rocket shot.wav", 0.6, 0.8 },
		revealBig = { "rbxasset://sounds/Rocket shot.wav", 0.8, 0.6 }, land = { "rbxasset://sounds/collide.wav", 0.8, 0.6 },
		drive = { "rbxasset://sounds/swoosh.wav", 0.4, 0.6 }, pickup = { "rbxasset://sounds/electronicpingshort.wav", 0.5, 1.5 },
		pickupBig = { "rbxasset://sounds/electronicpingshort.wav", 0.6, 1.1 }, bank = { "rbxasset://sounds/victory.wav", 0.35, 1.3 },
		bankCombo = { "rbxasset://sounds/victory.wav", 0.5 }, combo = { "rbxasset://sounds/electronicpingshort.wav", 0.5, 1.8 },
		cash = { "rbxasset://sounds/victory.wav", 0.5, 1.2 }, siren = { "rbxasset://sounds/electronicpingshort.wav", 0.2, 0.9 },
		crash = { "rbxasset://sounds/collide.wav", 0.9, 0.8 }, wrecked = { "rbxasset://sounds/uuhhh.mp3", 0.5 },
		airbag = { "rbxasset://sounds/Rocket shot.wav", 0.5, 1.6 }, whoosh = { "rbxasset://sounds/swoosh.wav", 0.6, 0.8 },
		fanfare = { "rbxasset://sounds/victory.wav", 0.5 }, hit = { "rbxasset://sounds/collide.wav", 0.9, 0.8 },
		boom = { "rbxasset://sounds/Rocket shot.wav", 0.7, 0.7 },
		step = { "rbxasset://sounds/electronicpingshort.wav", 0.18, 1.6 }, -- tutorial step: soft and short
	}
	for name, fb in pairs(FALLBACK) do
		local id = SoundIds[name]
		if id and id > 0 then
			makeSound(name, "rbxassetid://" .. id, name == "step" and 0.35 or fb[2] + 0.15, 1)
		else
			makeSound(name, fb[1], fb[2], fb[3])
		end
	end
	if SoundIds.ambience and SoundIds.ambience > 0 then
		local amb = new("Sound", { Name = "Ambience", SoundId = "rbxassetid://" .. SoundIds.ambience, Volume = 0.25, Looped = true, SoundGroup = UI.MusicGroup }, SoundService)
		amb:Play()
	end
	-- relaxing background music (ElevenLabs), looped; its volume is the Music slider (Settings)
	if SoundIds.music and SoundIds.music > 0 then
		local music = new("Sound", { Name = "Music", SoundId = "rbxassetid://" .. SoundIds.music, Volume = 0.6, Looped = true, SoundGroup = UI.MusicGroup }, SoundService)
		music:Play()
	end
	buildHud()
	buildTrapCard()
	buildTeleport()
	buildGarage()
	buildIndex()
	buildReveal()
	gui.Parent = player:WaitForChild("PlayerGui")
	UI.SetZoneName("plaza")

	local lastMoney = 0
	store.Changed.Event:Connect(UI.Refresh)
	store.MoneyChanged.Event:Connect(function()
		if store.Money > lastMoney then
			hud.moneyScale.Scale = 1.08
			tween(hud.moneyScale, 0.2, { Scale = 1 })
			if lastMoney > 0 then -- not the first sync after joining
				UI.CoinBounce(store.Money - lastMoney)
			end
		end
		lastMoney = store.Money
		refreshHud()
		garageMoney() -- open garage: prices / button colours only
	end)
	UI.Refresh()
end

-- toolkit for the other UI modules (UIExtra, Markers, Minimap)
function UI.Kit()
	return {
		new = new, toy = toy, text = text, corner = corner, stroke = stroke, gradient = gradient, list = list, clear = clear,
		tween = tween, pill = pill, lift = lift, panelShell = panelShell, scroller = scroller, carViewport = carViewport,
		card = card, inset = inset, padding = padding, dialogShell = dialogShell,
		-- v28 cartoon kit (garage + settings)
		v28 = { panel = panel28, candy = candy, label = vlabel, icon = toyIcon, well = well28, checker = checker28, stroke = inkStroke, grad = grad2,
			gloss = gloss28, fitScale = fitScale, CANDY = CANDY, V = V },
		P = P, HEAD = HEAD, BODY = BODY, root = root, gui = gui, overlay = overlay, hud = hud, panels = panels, state = state, store = store,
		actions = actions, PART_ICON = PART_ICON, confirm = UI.Confirm,
	}
end

return UI
