-- CAR HUNTERS UI (design: Figma "CAR HUNTERS — Game UI"). Toy buttons, cartoon fonts, no purple.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Strings = require(Shared:WaitForChild("Strings"))
local Util = require(Shared:WaitForChild("Util"))
local MapConfig = require(Shared:WaitForChild("MapConfig"))
local PartConfig = require(Shared:WaitForChild("PartConfig"))
local Icons = require(Shared:WaitForChild("Icons"))
local CarConfig = require(Shared:WaitForChild("CarConfig"))
local EconomyConfig = require(Shared:WaitForChild("EconomyConfig"))
local VehicleFactory = require(Shared:WaitForChild("VehicleFactory"))
local RevealFx = require(script.Parent:WaitForChild("RevealFx"))
local CineFx = require(script.Parent:WaitForChild("CineFx"))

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
local gui, root, playLayer
local overlay, sceneOverlay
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
	-- the garage view: under its title (MY GARAGE · LEVEL n / m and the income line)
	local top = state.garageView and 100 or (hud.tutInPanel and 116 or (state.open and 6 or notes.top))
	return top + (i - 1) * (NOTE_H + NOTE_GAP)
end

local function noteLayout()
	local i = 0
	for _, it in ipairs(notes.items) do
		local keepVisible = state.hudHidden and it.kind == "pickup"
		it.f.Parent = keepVisible and playLayer or hud.toasts
		if not state.hudHidden or keepVisible then
			i += 1
			local y = keepVisible and (16 + (i - 1) * (NOTE_H + NOTE_GAP)) or noteY(i)
			tween(it.f, 0.22, { Position = UDim2.new(0.5, 0, 0, y) })
		end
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
-- v32 layout (owner feedback "a normal, beautiful and convenient button layout on any screen"):
--   * Roblox topbar row (TopbarUI, physical px, ScreenInsets.TopbarSafeInsets): the money pill right of the Roblox
--     buttons (coin, "$70.6B", "+24.2M/s", VIP tag attached), HIDE UI (owner) at the right end of the row
--   * top centre: zone pill, then the event / HOT DROP banners (UI.TopBanner), the storm gust HUD, the toast lane and
--     the tutorial card, stacked every frame (topStack) and width-capped so they never reach the side columns
--   * left column SHOP / GIFTS / SETTINGS (UI.LeftButton), right column TELEPORT / OPEN GARAGE / CARS, both vertically
--     centred with one shared scale, under the boost pills (top-left) and above the touch thumbstick / jump button
--   * bottom centre: THROW + platform card, the run status row (CARRYING · COMBO · RISK) and the hint line
-- relayout() places everything in logical root units; the numeric check + mockups: scratchpad hud/layout.py
local GuiService = game:GetService("GuiService")
local TextService = game:GetService("TextService")
local LAYOUT = {
	EDGE = 16, LEFT_BTN = 84, LEFT_GAP = 12, RIGHT_W = 150, RIGHT_GAP = 12, PILLS_TOP = 8, PILL_ROW = 30, PILL_GAP = 6,
	ZONE_BOTTOM = 44, BANNER_W = 380, STACK_GAP = 6, RUN_W = 460, RUN_H = 36, HINT_W = 760, PILL_H = 44,
}
LAYOUT.COL_L_H = 3 * LAYOUT.LEFT_BTN + 2 * LAYOUT.LEFT_GAP
LAYOUT.COL_R_H = 100 + 132 + 100 + 2 * LAYOUT.RIGHT_GAP
UI.LAYOUT = LAYOUT
local layoutHooks = {}
local topBanners = {} -- { frame, order }: shown ones stack under the zone pill
local hudTouch = false

-- the money pill grows with its text and shrinks (down to 0.7) when the topbar row is narrow
local function fitTopbar()
	local pill = hud.moneyPill
	if not pill then
		return
	end
	local function width(t, size, font)
		local ok, v = pcall(TextService.GetTextSize, TextService, t, size, font, Vector2.new(2000, 100))
		return ok and v.X or #t * size * 0.6
	end
	local tw = math.max(width(hud.money.Text, 23, HEAD), width(hud.income.Text, 13, BODY))
	local pw = math.ceil(46 + tw + 14)
	pill.Size = UDim2.fromOffset(pw, LAYOUT.PILL_H)
	local vipW = hud.vipTag.Visible and (hud.vipTag.Size.X.Offset - 6) or 0
	local barW = hud.topBar.AbsoluteSize.X
	if barW < 1 then
		return
	end
	local rightW = hud.topRight.AbsoluteSize.X
	local avail = barW - 8 - (rightW > 0 and rightW + 24 or 12)
	hud.topScale.Scale = math.clamp(avail / (pw + vipW), 0.7, 1)
end

-- top centre stack (every frame: the banners come and go): zone pill, banners, gust HUD, toasts, tutorial card
local function topStack()
	local lay = hud.layout
	if not lay then
		return
	end
	local y = LAYOUT.ZONE_BOTTOM + LAYOUT.STACK_GAP
	for _, b in ipairs(topBanners) do
		local f = b.frame
		if f.Visible and f.Parent then
			f.Position = UDim2.new(0.5, 0, 0, y)
			if f.Size.X.Offset ~= lay.bannerW then
				f.Size = UDim2.fromOffset(lay.bannerW, f.Size.Y.Offset)
			end
			y += f.Size.Y.Offset + LAYOUT.STACK_GAP
		end
	end
	-- the storm gust HUD (Hazards: its own ScreenGui in physical px, IgnoreGuiInset) goes under the banners
	local pg = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local gust = pg and pg:FindFirstChild("GustHud")
	local box = gust and gust:FindFirstChildWhichIsA("Frame")
	if box and gust.Enabled then
		local inset = GuiService:GetGuiInset()
		local py = math.floor(inset.Y + y * lay.s + 0.5)
		if box.Position.Y.Offset ~= py then
			box.Position = UDim2.new(0.5, 0, 0, py)
		end
		y += box.AbsoluteSize.Y / lay.s + LAYOUT.STACK_GAP
	end
	if notes.top ~= y then
		notes.top = y
		noteLayout()
	end
	hud.tutTop = y + 2 * (NOTE_H + NOTE_GAP)
	local card = hud.tutCard
	if card and not hud.tutInPanel and card.Position.Y.Offset ~= hud.tutTop then
		card.Position = UDim2.new(0.5, 0, 0, hud.tutTop)
	end
end

local function hudRelayout()
	if not hud.side or not state.logical then
		return
	end
	local L = LAYOUT
	local W, H = state.logical.X, state.logical.Y
	local s = state.scale or 1
	local cam = Workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
	local small = math.min(vp.X, vp.Y) <= 500
	-- Roblox touch controls, physical px from the safe area's bottom / side edges: the jump button (bottom right,
	-- 70 px at 90 px up on small screens, 120 px at 210 px up otherwise) and the thumbstick home spot (its mirror)
	local ctrlTop = small and 90 or 210
	local ctrlSide = small and 95 or 180
	local pillsBottom = L.PILLS_TOP + 2 * (L.PILL_ROW + L.PILL_GAP) - L.PILL_GAP -- two rows of boost pills reserved
	local leftTop, rightTop = pillsBottom + 10, 12
	local bottom = hudTouch and (H - (ctrlTop + 10) / s) or (H - L.EDGE)
	local cs = math.min((bottom - leftTop) / L.COL_L_H, (bottom - rightTop) / L.COL_R_H, (hudTouch and small) and 1.25 or 1)
	cs = math.max(cs, 0.4)
	local hl, hr = L.COL_L_H * cs, L.COL_R_H * cs
	local c = (leftTop + bottom) / 2
	local yl = math.clamp(c - hl / 2, leftTop, math.max(leftTop, bottom - hl))
	local yr = math.clamp(c - hr / 2, rightTop, math.max(rightTop, bottom - hr))
	hud.leftScale.Scale, hud.sideScale.Scale = cs, cs
	hud.leftCol.Position = UDim2.fromOffset(L.EDGE, math.floor(yl))
	hud.side.Position = UDim2.new(1, -L.EDGE, 0, math.floor(yr))
	hud.sideRect = { x0 = W - L.EDGE - L.RIGHT_W * cs, y0 = yr, x1 = W - L.EDGE, y1 = yr + hr, cs = cs }
	local centreW = W - 2 * (L.EDGE + math.max(L.LEFT_BTN, L.RIGHT_W) * cs) - 2 * L.EDGE
	-- bottom lane: on touch screens it stays between the thumbstick and the jump button
	local laneW = hudTouch and (W - 2 * (ctrlSide + 10) / s) or (W - 2 * L.EDGE)
	local hintH = hudTouch and 40 or 20
	local base = 4 + hintH + 6
	hud.layout = {
		s = s, W = W, H = H, cs = cs, centreW = centreW, bannerW = math.floor(math.min(L.BANNER_W, centreW)),
		hintW = math.floor(math.min(L.HINT_W, laneW)), hintH = hintH, hintSize = hudTouch and 18 or 15, base = base,
		runW = math.floor(math.min(L.RUN_W, laneW)), runTop = base + L.RUN_H, pillsW = math.max(160, math.floor(W / 2 - L.BANNER_W / 2 - 2 * L.EDGE)),
	}
	hud.run.Size = UDim2.fromOffset(hud.layout.runW, L.RUN_H)
	hud.run.Position = UDim2.new(0.5, 0, 1, -base)
	hud.throw.holder.Position = UDim2.new(0.5, 0, 1, -base)
	if hud.trapCard then
		hud.trapCard.Position = UDim2.new(0.5, 0, 1, -base - 104 - 12)
	end
	for _, fn in ipairs(layoutHooks) do
		task.spawn(fn, hud.layout)
	end
	topStack()
	fitTopbar()
end

-- other modules: fn(layout) now and after every relayout (layout: s, W, H, cs, hintW, hintH, hintSize, base, runTop, pillsW...)
function UI.OnLayout(fn)
	table.insert(layoutHooks, fn)
	if hud.layout then
		task.spawn(fn, hud.layout)
	end
end

-- a top-centre banner (event, hot drop): stacked under the zone pill while Visible, in `order`
function UI.TopBanner(frame, order)
	frame.AnchorPoint = Vector2.new(0.5, 0)
	table.insert(topBanners, { frame = frame, order = order or 0 })
	table.sort(topBanners, function(a, b)
		return a.order < b.order
	end)
end

-- the topbar row's right end (HIDE UI): children line up right to left
function UI.TopbarRight()
	return hud.topRight
end

-- the right column's rect in root units (DROP sits left of its bottom end)
function UI.SideRect()
	return hud.sideRect or { x0 = 1100, y0 = 100, x1 = 1264, y1 = 456, cs = 1 }
end

-- left column button: a square toy with the 3D icon and its label inside the bottom edge -> button api, holder
function UI.LeftButton(iconName, label, color, order, onClick)
	local n = LAYOUT.LEFT_BTN
	local holder = new("Frame", { Name = label, Size = UDim2.fromOffset(n, n), BackgroundTransparency = 1, LayoutOrder = order }, hud.leftButtons)
	local b = toy(holder, { Name = label .. "Btn", Text = "", Color = color, Size = UDim2.fromOffset(n, n), OnClick = onClick })
	hud.icon(b.face, iconName, 52, UDim2.fromOffset((n - 52) / 2, 1)).ZIndex = b.face.ZIndex + 1
	text(b.face, { Text = label, TextSize = 17, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -3), Size = UDim2.new(1, -8, 0, 20),
		TextXAlignment = Enum.TextXAlignment.Center, Outline = 2.5, ZIndex = b.face.ZIndex + 2 })
	return b, holder
end

local function refreshTopbarVisible()
	if hud.topBar then
		hud.topBar.Visible = not state.cine and not state.garageView
	end
end

local function buildTopbar()
	local tg = new("ScreenGui", { Name = "TopbarUI", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 10 })
	local bar = new("Frame", { Name = "Bar", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, tg)
	local inTopbar = pcall(function()
		tg.ScreenInsets = Enum.ScreenInsets.TopbarSafeInsets
	end)
	if not inTopbar then
		-- older clients: the topbar row by hand (the Roblox buttons take the first ~236 px)
		pcall(function()
			tg.ScreenInsets = Enum.ScreenInsets.None
		end)
		local top = GuiService:GetGuiInset().Y
		bar.Position = UDim2.fromOffset(236, 0)
		bar.Size = UDim2.new(1, -236, 0, math.max(top, LAYOUT.PILL_H))
	end
	hud.topGui, hud.topBar = tg, bar
	local pill = new("Frame", { Name = "Money", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0), Size = UDim2.fromOffset(170, LAYOUT.PILL_H),
		BackgroundColor3 = C(16, 18, 24), BackgroundTransparency = 0.25, BorderSizePixel = 0 }, bar)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, pill)
	new("UIStroke", { Color = C(255, 204, 51), Thickness = 1.5, Transparency = 0.35 }, pill)
	hud.moneyPill = pill
	hud.topScale = new("UIScale", {}, pill)
	-- coin: soft gold halo, a shine sweep every ~4 s, a spin-bounce whenever money comes in (UI.CoinBounce)
	local halo = new("Frame", { Name = "CoinGlow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(23, 22), Size = UDim2.fromOffset(34, 34),
		BackgroundTransparency = 1, ZIndex = 1 }, pill)
	for _, k in ipairs({ { 1.3, 0.9 }, { 1.12, 0.85 }, { 0.96, 0.8 } }) do
		local g = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(k[1], k[1]), BackgroundColor3 = C(255, 196, 48),
			BackgroundTransparency = k[2], BorderSizePixel = 0, ZIndex = 1 }, halo)
		new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, g)
	end
	local haloScale = new("UIScale", {}, halo)
	TweenService:Create(haloScale, TweenInfo.new(1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.1 }):Play() -- lives as long as the HUD
	local coin = hud.icon(pill, "coin", 34, UDim2.fromOffset(6, 5))
	coin.ZIndex = 2
	hud.coin = coin
	hud.coinScale = new("UIScale", {}, coin)
	local shine = new("Frame", { Name = "Shine", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.8, 0.8),
		BackgroundColor3 = P.white, BorderSizePixel = 0, ZIndex = 3 }, coin)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, shine)
	local shineGrad = new("UIGradient", { Transparency = RevealFx.ShineBand(0.35, 0.14), Rotation = 25 }, shine)
	RevealFx.Sweep(shineGrad, 0.7, 3.4)
	hud.money = text(pill, { Position = UDim2.fromOffset(46, 2), Size = UDim2.new(1, -52, 0, 25), TextSize = 23, TextColor3 = P.white, Outline = 2.5, ZIndex = 3, NoFit = true })
	hud.moneyScale = new("UIScale", {}, hud.money)
	hud.income = text(pill, { Position = UDim2.fromOffset(47, 26), Size = UDim2.new(1, -52, 0, 15), TextSize = 13, Font = BODY, TextColor3 = C(70, 220, 100), ZIndex = 3, NoFit = true })
	-- VIP: a small gold tag hooked onto the pill's right end
	local vip = new("Frame", { Name = "VIP", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(40, 20),
		BackgroundColor3 = C(255, 196, 48), BorderSizePixel = 0, Visible = false, ZIndex = 4 }, pill)
	corner(vip, 10)
	stroke(vip, P.ink, 2)
	text(vip, { Text = "VIP", TextSize = 13, Size = UDim2.fromScale(1, 1), Position = UDim2.fromOffset(0, 1), TextXAlignment = Enum.TextXAlignment.Center, Outline = 1.5, ZIndex = 5 })
	hud.vipTag = vip
	local right = new("Frame", { Name = "Right", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(0, LAYOUT.PILL_H),
		AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1 }, bar)
	list(right, Enum.FillDirection.Horizontal, 8, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
	hud.topRight = right
	right:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitTopbar)
	bar:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitTopbar)
	vip:GetPropertyChangedSignal("Visible"):Connect(fitTopbar)
end

local function buildHud()
	local UIS = game:GetService("UserInputService")
	hudTouch = UIS.TouchEnabled and not UIS.KeyboardEnabled
	local function icon(parent, name, size, pos)
		local img = new("ImageLabel", { Size = UDim2.fromOffset(size, size), Position = pos or UDim2.new(), BackgroundTransparency = 1, Image = Icons.Get(name) or "", ScaleType = Enum.ScaleType.Fit }, parent)
		if img.Image == "" then -- not uploaded: a plain short word instead
			text(img, { Text = string.upper(string.sub(name, 1, 4)), TextSize = 14, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center })
		end
		return img
	end
	hud.icon = icon
	buildTopbar()

	-- left column: SHOP (UIExtra), GIFTS (Rewards), SETTINGS (Settings) through UI.LeftButton
	local colF = new("Frame", { Name = "LeftColumn", Position = UDim2.fromOffset(LAYOUT.EDGE, 100), Size = UDim2.fromOffset(LAYOUT.LEFT_BTN, LAYOUT.COL_L_H),
		BackgroundTransparency = 1 }, root)
	hud.leftScale = new("UIScale", {}, colF)
	hud.leftCol = colF
	hud.leftButtons = new("Frame", { Name = "Buttons", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, colF)
	list(hud.leftButtons, Enum.FillDirection.Vertical, LAYOUT.LEFT_GAP, Enum.HorizontalAlignment.Center)

	-- run status (only while carrying): "CARRYING 22/40 · COMBO x3 · RISK x2.5" + a thin fill bar
	local run = new("Frame", { Name = "RunStatus", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -30), Size = UDim2.fromOffset(LAYOUT.RUN_W, LAYOUT.RUN_H),
		BackgroundTransparency = 1, Visible = false }, root)
	hud.run = run
	hud.runScale = new("UIScale", {}, run)
	hud.runText = text(run, { Text = "", RichText = true, TextSize = 22, Size = UDim2.new(1, 0, 0, 28), TextXAlignment = Enum.TextXAlignment.Center, Outline = 2.5 })
	local rbar = new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.new(0.6, 0, 0, 5), BackgroundColor3 = P.ink,
		BackgroundTransparency = 0.4, BorderSizePixel = 0 }, run)
	corner(rbar, 3)
	hud.runFill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C(255, 80, 70), BorderSizePixel = 0 }, rbar)
	corner(hud.runFill, 3)

	-- zone banner: top centre, right under the Roblox topbar row; banners, toasts and the tutorial card stack under it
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

	-- right column: TELEPORT, OPEN GARAGE (biggest, gold outline + glow, two-line label), CARS
	local side = new("Frame", { Name = "SideButtons", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -LAYOUT.EDGE, 0, 100), Size = UDim2.fromOffset(LAYOUT.RIGHT_W, LAYOUT.COL_R_H),
		BackgroundTransparency = 1 }, root)
	hud.sideScale = new("UIScale", {}, side)
	hud.side = side
	list(side, Enum.FillDirection.Vertical, LAYOUT.RIGHT_GAP, Enum.HorizontalAlignment.Center)
	local tpBtn = toy(side, { Text = T("btn_teleport"), Image = "teleport", Icon = "🚀", Color = P.blue, Size = UDim2.fromOffset(120, 100), LayoutOrder = 1, OnClick = function() UI.TogglePanel("teleport") end })
	hud.garageBtn = toy(side, { Text = T("btn_openGarage"), Image = "garage", Icon = "🏁", Color = P.orange, Size = UDim2.fromOffset(LAYOUT.RIGHT_W, 132), LayoutOrder = 2, TextSize = 22, OnClick = function()
		-- v30: the garage opens as a menu mode on the player's own garage (GarageView); the old panel is the fallback
		if UI.OnGarageButton then
			UI.OnGarageButton()
		else
			UI.TogglePanel("garage")
		end
	end })
	do
		-- gold outline + a soft gold glow behind the button that breathes slowly (2.8 s period, no blinking)
		local gb = hud.garageBtn
		local GOLD = C(255, 204, 51)
		local st = gb.face:FindFirstChildOfClass("UIStroke")
		if st then
			st.Color = GOLD
			st.Thickness = 4
		end
		-- two-line label ("OPEN" / "GARAGE"): a smaller sticker and a taller label, the text shrinks before it clips
		if gb.icon and gb.icon:IsA("ImageLabel") then
			gb.icon.Size = UDim2.fromOffset(60, 60)
		end
		gb.label.Size = UDim2.new(1, -12, 0, 48)
		gb.label.TextWrapped = true
		gb.label.Text = string.gsub(T("btn_openGarage"), " ", "\n", 1)
		local glow = new("Frame", { Name = "Glow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -3), Size = UDim2.new(1, 14, 1, 8),
			BackgroundColor3 = GOLD, BackgroundTransparency = 0.82, BorderSizePixel = 0, ZIndex = 0 }, gb.holder)
		corner(glow, 24)
		local gs = new("UIStroke", { Color = GOLD, Thickness = 3, Transparency = 0.6 }, glow)
		local info = TweenInfo.new(1.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
		TweenService:Create(glow, info, { BackgroundTransparency = 0.6 }):Play()
		TweenService:Create(gs, info, { Transparency = 0.25 }):Play()
		if gb.icon then
			gb.icon.ZIndex = gb.face.ZIndex + 1
		end
	end
	toy(side, { Text = T("btn_index"), Image = "index", Icon = "🚗", Color = P.green, Size = UDim2.fromOffset(120, 100), LayoutOrder = 3, OnClick = function() UI.TogglePanel("index") end })
	-- on the TELEPORT button itself (as a child of the list it used to push every button down)
	hud.teleportBtn = tpBtn
	hud.newDot = new("Frame", { Size = UDim2.fromOffset(22, 22), Position = UDim2.new(1, -16, 0, -6), BackgroundColor3 = P.red, Visible = false, ZIndex = 5 }, tpBtn.holder)
	corner(hud.newDot, 11)
	stroke(hud.newDot, P.white, 3)
	-- THROW (only near own trap; the PLATFORM card sits above it, buildTrapCard)
	hud.throw = toy(playLayer, { Name = "Throw", Text = T("btn_throw"), Sub = "", Color = P.yellow, Size = UDim2.fromOffset(300, 104),
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -24), OnClick = function()
			-- v27: no menu - all banked parts go in at once (ClientController fades to black and fires the throw)
			if store.BankedTotal() <= 0 then
				UI.Toast(T("n_noPart"), "error")
			elseif actions.Throw then
				actions.Throw()
			end
		end })
	hud.throw.holder.Visible = false
	-- gamepad: X = THROW while the button is on screen
	UI.BindPadWhileVisible(hud.throw.holder, "PadPlatformThrow", Enum.KeyCode.ButtonX, function()
		if store.BankedTotal() <= 0 then
			UI.Toast(T("n_noPart"), "error")
		elseif actions.Throw then
			actions.Throw()
		end
	end)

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

-- Banked parts available at the player's platform.
-- v31: compact card (~25% smaller than v28's 480 x 142): one big "12 PARTS READY" line, one small row of part icons
-- with counts (rarest first, overflow as "+N"), and the rarity forecast as a small secondary line
local TRAP_ROW_MAX = 5
local function buildTrapCard()
	local body, holder = card(playLayer, { Name = "TrapCard", AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -140), Size = UDim2.fromOffset(360, 104), Radius = 14, Visible = false,
		Color = C(34, 37, 42), StrokeColor = C(18, 20, 24), ShadowColor = C(14, 15, 18) })
	hud.trapCard = holder
	hud.trapReady = text(body, { Text = "", TextSize = 28, Outline = 2.5, Position = UDim2.fromOffset(6, 4),
		Size = UDim2.new(1, -12, 0, 32), TextXAlignment = Enum.TextXAlignment.Center })
	-- v31 review fix: banked heavy loot (the next throw uses it): a small chip in the top-left corner (clear of the
	-- centred "N PARTS READY" line), one emoji per heavy part kind
	hud.trapHeavy = new("Frame", { Name = "Heavy", BackgroundColor3 = C(214, 96, 30), Position = UDim2.fromOffset(6, 6), AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 26), Visible = false, BorderSizePixel = 0 }, body)
	corner(hud.trapHeavy, 13)
	new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }, hud.trapHeavy)
	hud.trapHeavyText = text(hud.trapHeavy, { Text = "", Font = BODY, TextSize = 16, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), Outline = 1.5 })
	local row = new("Frame", { Name = "Row", BackgroundTransparency = 1, Position = UDim2.fromOffset(6, 40),
		Size = UDim2.new(1, -12, 0, 30) }, body)
	list(row, Enum.FillDirection.Horizontal, 6, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	hud.trapParts = {}
	local n = #PartConfig.Order
	for i, id in ipairs(PartConfig.Order) do
		local cell = new("Frame", { Name = id, BackgroundTransparency = 1, LayoutOrder = n - i + 1, Visible = false,
			AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 30) }, row)
		list(cell, Enum.FillDirection.Horizontal, 2, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
		new("ImageLabel", { BackgroundTransparency = 1, Image = Icons.Get(id) or "", ScaleType = Enum.ScaleType.Fit,
			Size = UDim2.fromOffset(28, 28), LayoutOrder = 1 }, cell)
		local count = text(cell, { Text = "", Font = HEAD, TextSize = 17, Outline = 2, AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, 22), LayoutOrder = 2 })
		hud.trapParts[id] = { cell = cell, count = count }
	end
	hud.trapMore = text(row, { Text = "", Font = HEAD, TextSize = 17, Outline = 2, TextColor3 = C(184, 192, 202),
		AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 22), LayoutOrder = n + 1, Visible = false })
	hud.trapOdds = text(body, { Text = "", RichText = true, Font = BODY, TextSize = 14, Outline = 1.5, TextColor3 = C(184, 192, 202),
		AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 6, 1, -6), Size = UDim2.new(1, -12, 0, 18),
		TextXAlignment = Enum.TextXAlignment.Center })
end

local function refreshThrowHud()
	local atPlatform = state.nearTrap and state.open == nil and not state.cine and not state.garageView
	hud.throw.holder.Visible = atPlatform
	local total = store.BankedTotal()
	local ready = math.min(total, EconomyConfig.MaxBatch)
	hud.throw.SetText(T("btn_throw"), ready > 0 and string.format("%d parts ready", ready) or T("throw_none"))
	hud.throw.sub.Visible = not state.hudHidden
	hud.throw.SetColor(total > 0 and P.yellow or P.grey)
	hud.trapCard.Visible = atPlatform
	if not atPlatform then
		return
	end
	hud.trapReady.Text = ready > 0 and string.format("%d PARTS READY", ready) or "NO PARTS READY"
	hud.trapReady.TextColor3 = ready > 0 and P.white or C(184, 192, 202)
	-- rarest kinds first; more kinds than fit -> the last slot becomes "+N"
	local kinds = 0
	for _, id in ipairs(PartConfig.Order) do
		if store.Banked(id) > 0 then
			kinds += 1
		end
	end
	local shown = kinds > TRAP_ROW_MAX and TRAP_ROW_MAX - 1 or kinds
	local placed = 0
	for i = #PartConfig.Order, 1, -1 do
		local id = PartConfig.Order[i]
		local n = store.Banked(id)
		local entry = hud.trapParts[id]
		local show = n > 0 and placed < shown
		entry.cell.Visible = show
		if show then
			placed += 1
			entry.count.Text = "x" .. n
		end
	end
	hud.trapMore.Visible = kinds > shown
	hud.trapMore.Text = "+" .. (kinds - shown)
	local heavyTxt = ""
	for _, hid in ipairs(PartConfig.HeavyOrder or {}) do
		local hn = store.State and store.State.heavy and store.State.heavy[hid] or 0
		if hn > 0 then
			heavyTxt = heavyTxt .. PartConfig.Heavy[hid].emoji .. (hn > 1 and ("x" .. hn) or "")
		end
	end
	hud.trapHeavy.Visible = heavyTxt ~= ""
	hud.trapHeavyText.Text = heavyTxt
	-- the parts THROW takes (rarest first, up to MaxBatch) -> CarConfig.ChancesForParts with the player's luck + pity
	local st, counts, left = store.State, {}, EconomyConfig.MaxBatch
	for i = #PartConfig.Order, 1, -1 do
		local id = PartConfig.Order[i]
		local take = math.min(store.Banked(id), left)
		if take > 0 then
			counts[id] = take
			left -= take
		end
	end
	hud.trapOdds.Visible = kinds > 0
	if kinds > 0 then
		local luck, pity = st and st.luckMult, st and st.pity
		local likely = CarConfig.MostLikely(CarConfig.ChancesForParts(counts, luck, pity))
		hud.trapOdds.Text = string.format('Likely: <font color="#%s">%s</font> (not guaranteed)', rarityColor(likely):ToHex(),
			string.upper(T("rarity_" .. likely)))
	end
	hud.trapCard.Size = UDim2.fromOffset(360, kinds > 0 and 104 or 46)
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
			-- v32: locked behind a rebirth -> the tile is a REBIRTH button (no REBIRTH button on the HUD any more)
			if needReb then
				sub = title .. ": " .. sub
			end
			local t = tile(i, can and (T("btn_unlock") .. "!") or (needReb and T("btn_rebirth") or title), needReb and "🔁" or "🔒", can and P.green or (needReb and P.orange or P.grey), sub, function()
				-- checked again at the click: income may have paid for it since the panel was drawn
				if prevOpen and req and not needReb and store.Money >= req.cost and store.CollectionValue >= req.minValue then
					actions.Unlock(zid)
				elseif needReb then
					UI.TogglePanel("rebirth")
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
local G = { cards = {} } -- the current garage widgets (rebuilt with the panel when the layout changes)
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
		d.worthTile.Size = UDim2.fromOffset(tag and 160 or 330, 69)
	end
	local ucost, ok = upgradeInfo(def, c)
	if ucost then
		d.nextLab.Text = "NEXT STAR:"
		d.nextVal.Text = money(ucost)
		d.nextVal.Visible = true
		d.upBtn.SetColor(ok and P.blue or P.grey)
		d.upBtn.SetIcon("up")
		d.upBtn.SetText(T("btn_upgrade"), money(ucost))
	else
		d.nextLab.Text = "ALL STARS - MAX LEVEL"
		d.nextVal.Visible = false
		d.upBtn.SetColor(P.gold)
		d.upBtn.SetIcon("star")
		d.upBtn.SetText("MAX LEVEL", nil)
	end
	d.mainBtn.SetColor(c.slot and P.orange or P.green)
	d.mainBtn.SetIcon(c.slot and "store" or "park")
	d.mainBtn.SetText(c.slot and "STORE" or T("btn_place"), nil)
	d.gearBtn.SetColor(tag and P.cyan or P.yellow)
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
	local W, H = ph and 366 or 680, ph and 680 or 620
	local dim = new("TextButton", { Name = "CarDetail", Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C(0, 0, 0), BackgroundTransparency = 0.45, ZIndex = 62 }, overlay)
	local host = dim
	if ph then
		host = new("Frame", { Name = "Fit", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, H), ZIndex = 62 }, dim)
		new("UIScale", { Scale = fitScale(W, H) }, host)
	end
	local box, shell, head = dialogShell(host, { Class = "TextButton", Size = UDim2.fromOffset(W, H), ZIndex = 63, Color = rarityColor(def.rarity), HeadH = ph and 56 or 64,
		Title = string.upper(def.name), TitleSize = ph and 24 or 32, Radius = ph and 24 or 26 })
	if isPrism(def.rarity) and head then
		local g = head:FindFirstChildOfClass("UIGradient")
		if g then
			g.Color, g.Rotation = PRISM, 0
		end
	end
	local sc = new("UIScale", { Scale = 0.6 }, shell)
	tween(sc, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
	htoy(box, { Name = "Close", Icon = "close", IconSize = ph and 29 or 32, Gap = 0, Color = P.red, Size = ph and UDim2.fromOffset(50, 60) or UDim2.fromOffset(56, 66),
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, ph and 6 or 14, 0, ph and -14 or -16), ZIndex = 68, OnClick = closeDetail })
	local d = { dim = dim, uid = uid, car = car, compact = ph }
	-- a stat tile: white card, icon, small muted label, big value
	local function tile(x, y, w, h, icon, label, vcol, vsize, bg)
		local face, holder = card(box, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), Radius = 18, Shadow = 5, Color = bg, ZIndex = 65 })
		local is = vsize > 28 and (h >= 72 and 44 or 40) or 34
		uiIcon(face, icon, is, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.5, 0), ZIndex = 67 })
		local tx = 12 + is + (vsize > 28 and 12 or 8)
		local lab = text(face, { Text = label, Font = BODY, TextSize = vsize > 28 and 15 or 13, TextColor3 = P.muted, Position = UDim2.fromOffset(tx, h / 2 - (vsize + 18) / 2),
			Size = UDim2.new(1, -tx - 8, 0, 18), ZIndex = 67 })
		local val = sink(text(face, { Text = "", TextSize = vsize, TextColor3 = vcol, Outline = false, Position = UDim2.fromOffset(tx, h / 2 - (vsize + 18) / 2 + 17),
			Size = UDim2.new(1, -tx - 8, 0, vsize + 4), ZIndex = 67 }), vsize)
		return holder, lab, val
	end
	-- the NEXT STAR line (money only since v27)
	local function nextLine(y, ls, vs)
		local row = new("Frame", { Name = "NextStar", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, vs + 6), ZIndex = 66 }, box)
		list(row, Enum.FillDirection.Horizontal, 8, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
		d.nextLab = text(row, { Text = "", Font = BODY, TextSize = ls, TextColor3 = P.muted, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, vs + 6), LayoutOrder = 1, ZIndex = 66 })
		d.nextVal = sink(text(row, { Text = "", TextSize = vs, TextColor3 = P.ink, Outline = false, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, vs + 6), LayoutOrder = 2, ZIndex = 66 }), vs)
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
		previewBox(box, def, 296, 292, { Position = UDim2.fromOffset(22, 82), Radius = 18, Stroke = 4, BadgeH = 32, BadgeSize = 18, Viewport = true, ZIndex = 65 })
		local stars
		stars, d.setStars = starRow(box, 38, 2, { Position = UDim2.fromOffset(336, 84), ZIndex = 66 })
		d.lv = sink(text(box, { Text = "", TextSize = 24, TextColor3 = P.muted, Outline = false, Position = UDim2.fromOffset(336 + stars.Size.X.Offset + 10, 84), Size = UDim2.fromOffset(110, 40), ZIndex = 66 }), 24)
		local _, _, earns = tile(336, 132, 322, 72, "sell", "EARNS", P.money, 32)
		d.earns = earns
		d.worthTile, _, d.worth = tile(336, 216, 322, 72, "store", "WORTH", P.ink, 32)
		d.gearTile, d.gearLab, d.gearVal = tile(336, 300, 322, 72, "gear", "GEAR", P.ink, 32, C(221, 249, 249))
		nextLine(386, 19, 22)
		local btns = new("Frame", { Name = "Buttons", BackgroundTransparency = 1, Position = UDim2.fromOffset(22, 424), Size = UDim2.fromOffset(634, 168), ZIndex = 66 }, box)
		new("UIGridLayout", { CellSize = UDim2.fromOffset(311, 78), CellPadding = UDim2.fromOffset(12, 12), SortOrder = Enum.SortOrder.LayoutOrder }, btns)
		local function btn(order, color, icon, label, onClick)
			local cell = new("Frame", { BackgroundTransparency = 1, LayoutOrder = order, ZIndex = 66 }, btns)
			return htoy(cell, { Color = color, Icon = icon, IconSize = 40, Text = label, TextSize = 28, ChipSize = 20, Gap = 10, Size = UDim2.fromOffset(311, 78), ZIndex = 67, OnClick = onClick })
		end
		d.upBtn = btn(1, P.blue, "up", T("btn_upgrade"), onUpgrade)
		d.mainBtn = btn(2, P.green, "park", T("btn_place"), onMain)
		d.gearBtn = btn(3, P.yellow, "gear", T("gears_btn"), onGear)
		d.sellBtn = btn(4, P.red, "sell", T("btn_sell"), onSell)
	else
		previewBox(box, def, 330, 170, { Position = UDim2.fromOffset(14, 70), Radius = 16, Stroke = 4, BadgeH = 28, BadgeSize = 15, Viewport = true, ZIndex = 65 })
		local srow = new("Frame", { Name = "Level", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 252), Size = UDim2.new(1, 0, 0, 38), ZIndex = 66 }, box)
		list(srow, Enum.FillDirection.Horizontal, 8, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
		d.setStars = select(2, starRow(srow, 34, 2, { LayoutOrder = 1, ZIndex = 66 }))
		d.lv = sink(text(srow, { Text = "", TextSize = 22, TextColor3 = P.muted, Outline = false, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 30), LayoutOrder = 2, ZIndex = 66 }), 22)
		local _, _, earns = tile(14, 298, 330, 70, "sell", "EARNS", P.money, 30)
		d.earns = earns
		d.worthTile, _, d.worth = tile(14, 380, 160, 64, "store", "WORTH", P.ink, 24)
		d.gearTile, d.gearLab, d.gearVal = tile(184, 380, 160, 64, "gear", "GEAR", P.ink, 24, C(221, 249, 249))
		nextLine(456, 16, 19)
		d.upBtn = htoy(box, { Color = P.blue, Icon = "up", IconSize = 38, Text = T("btn_upgrade"), TextSize = 28, ChipSize = 20, Gap = 10, Position = UDim2.fromOffset(14, 490),
			Size = UDim2.fromOffset(330, 74), ZIndex = 67, OnClick = onUpgrade })
		local row = new("Frame", { Name = "Buttons", BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 576), Size = UDim2.fromOffset(330, 82), ZIndex = 66 }, box)
		list(row, Enum.FillDirection.Horizontal, 10)
		local function small(order, color, icon, label, onClick)
			return htoy(row, { Color = color, Icon = icon, IconSize = 34, Text = label, TextSize = 18, Vertical = true, Gap = 2, Size = UDim2.fromOffset(103, 82), LayoutOrder = order,
				ZIndex = 67, OnClick = onClick })
		end
		d.mainBtn = small(1, P.green, "park", T("btn_place"), onMain)
		d.gearBtn = small(2, P.yellow, "gear", T("gears_btn"), onGear)
		d.sellBtn = small(3, P.red, "sell", T("btn_sell"), onSell)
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
		e.prim.SetColor(ok and P.blue or P.grey)
		e.prim.SetIcon("up")
		if G.compact then
			e.prim.SetText(money(ucost), nil)
		else
			e.prim.SetText(T("btn_upgrade"), money(ucost))
		end
	else
		e.prim.SetColor(P.gold)
		e.prim.SetIcon("star")
		e.prim.SetText(G.compact and "MAX" or "MAX LEVEL", nil)
	end
end

local function buildCard(c, i, tab, withVp)
	local def = CarConfig.ById[c.typeId]
	if not def then
		return
	end
	local ph = G.compact
	local bandH = ph and 8 or 10
	local r = ph and 16 or 20
	-- the face is the rarity band; a white body covers all but the top bandH px (plus a filler so the band keeps a
	-- straight lower edge inside the rounded corners)
	local body, _, face = card(G.grid, { Class = "TextButton", Radius = r, Shadow = 5, Accent = rarityColor(def.rarity), AccentTop = true, AccentSize = bandH, LayoutOrder = i, ZIndex = 23 })
	if isPrism(def.rarity) then
		face.BackgroundColor3 = P.white
		new("UIGradient", { Name = "Prism", Color = PRISM }, face)
	end
	new("Frame", { Name = "Filler", BackgroundColor3 = P.card, BorderSizePixel = 0, Position = UDim2.fromOffset(3, bandH), Size = UDim2.new(1, -6, 0, r), ZIndex = 24 }, face)
	body.ZIndex = 25 -- above the filler
	face.Activated:Connect(function()
		UI.Sfx("click")
		openDetail(c.uid)
	end)
	local e = { car = c, def = def, tab = tab }
	local z = 26
	local prev, setStars
	if not ph then
		prev = previewBox(body, def, 220, 146, { Position = UDim2.fromOffset(12, 10), Radius = 14, Stroke = 3, BadgeH = 26, BadgeSize = 14, Viewport = withVp, ZIndex = z })
		setStars = select(2, starRow(prev, 26, 2, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -4), ZIndex = z + 3 }))
		text(body, { Text = def.name, TextSize = 26, NoFit = true, TextTruncate = Enum.TextTruncate.AtEnd, TextColor3 = P.ink, Outline = false, Position = UDim2.fromOffset(246, 8),
			Size = UDim2.fromOffset(293, 32), ZIndex = z })
		uiIcon(body, "sell", 36, { Position = UDim2.fromOffset(246, 44), ZIndex = z })
		e.income = sink(text(body, { Text = "", TextSize = 36, TextColor3 = P.money, Outline = false, Position = UDim2.fromOffset(288, 42), Size = UDim2.fromOffset(251, 40), ZIndex = z }), 36)
	else
		prev = previewBox(body, def, 146, 100, { Position = UDim2.fromOffset(8, 6), Radius = 12, Stroke = 3, BadgeH = 20, BadgeSize = 11, Viewport = withVp, ZIndex = z })
		setStars = select(2, starRow(prev, 14, 0, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 3, 1, -3), ZIndex = z + 3 }))
		text(body, { Text = def.name, TextSize = 17, NoFit = true, TextTruncate = Enum.TextTruncate.AtEnd, TextColor3 = P.ink, Outline = false, Position = UDim2.fromOffset(8, 110),
			Size = UDim2.fromOffset(146, 22), ZIndex = z })
		uiIcon(body, "sell", 24, { Position = UDim2.fromOffset(8, 136), ZIndex = z })
		e.income = sink(text(body, { Text = "", TextSize = 22, TextColor3 = P.money, Outline = false, Position = UDim2.fromOffset(36, 134), Size = UDim2.fromOffset(118, 28), ZIndex = z }), 22)
	end
	-- the level as stars (drawn once: a level change rebuilds the list)
	setStars(c.level)
	-- gear chip while a gear runs (ticked every second by UI.TickGarageGears)
	local tag = UI.GearTag and UI.GearTag(c)
	if ph then
		-- under the rarity badge (the stars own the bottom edge, the badge the top)
		e.gearChip, e.gearLabel = badge(prev, tag or "", 20, 10, { Color = P.cyan, Icon = "gear", IconSize = 13, Pad = 5, Position = UDim2.fromOffset(3, 27), ZIndex = z + 3 })
	else
		e.gearChip, e.gearLabel = badge(prev, tag or "", 26, 13, { Color = P.cyan, Icon = "gear", IconSize = 18, Pad = 7, Position = UDim2.fromOffset(5, 35), ZIndex = z + 3 })
	end
	e.gearChip.Visible = tag ~= nil
	-- action row: primary (UPGRADE / PARK) + the square secondary (STORE / SELL)
	local bx, by, bw, bh, sw = 246, 94, 219, 70, 64
	if ph then
		bx, by, bw, bh, sw = 8, 168, 84, 62, 56
	end
	local uid = c.uid
	local function cur()
		local ent = G.cards[uid]
		return ent and ent.car or c
	end
	if tab == "parked" then
		e.prim = htoy(body, { Name = "Upgrade", Color = P.blue, Icon = "up", IconSize = ph and 22 or 34, Text = ph and "" or T("btn_upgrade"), TextSize = ph and 17 or 20, ChipSize = 18,
			Gap = ph and 3 or 5, Position = UDim2.fromOffset(bx, by), Size = UDim2.fromOffset(bw, bh), ZIndex = z, OnClick = function() upgradeCar(cur()) end })
		htoy(body, { Name = "Store", Color = P.orange, Icon = "store", IconSize = ph and 36 or 46, Gap = 0, Position = UDim2.fromOffset(bx + bw + (ph and 6 or 10), by), Size = UDim2.fromOffset(sw, bh),
			ZIndex = z, OnClick = function() actions.Remove(uid) end })
	else
		e.prim = htoy(body, { Name = "Park", Color = P.green, Icon = "park", IconSize = ph and 22 or 34, Text = T("btn_place"), TextSize = ph and 17 or 26, Gap = 4,
			Position = UDim2.fromOffset(bx, by), Size = UDim2.fromOffset(bw, bh), ZIndex = z, OnClick = function()
				local st = store.State
				if st then
					actions.Place(uid, freeSlot(st))
				end
			end })
		htoy(body, { Name = "Sell", Color = P.red, Icon = "sell", IconSize = ph and 36 or 46, Gap = 0, Position = UDim2.fromOffset(bx + bw + (ph and 6 or 10), by), Size = UDim2.fromOffset(sw, bh),
			ZIndex = z, OnClick = function() confirmSell(cur()) end })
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

local function parkBest()
	local st = store.State
	if st and #st.cars == 0 then
		UI.Toast("No cars yet - throw parts on your platform first", "warn")
	else
		actions.AutoPark()
	end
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

local function buildGarage()
	local ph = isCompact()
	G = { cards = {}, compact = ph }
	local W, H = ph and 374 or 1180, ph and 786 or 680
	local p = panelShell("garage", T("btn_garage"), W, H, P.orange, ph and {
		HeadH = 60, TitleSize = 30, TitleX = 20, Radius = 24, CloseIcon = true, CloseW = 52, CloseH = 62, CloseX = 4, CloseY = -14,
		PadX = 10, PadTop = 12, PadBottom = 12, Fit = fitScale(W, H),
	} or { CloseIcon = true })
	local c = p.content
	local cw = W - (ph and 20 or 44)
	local ch = H - (ph and 84 or 104)
	G.cw, G.ch = cw, ch

	-- income card: coin + income per second, bays chip on the right
	local incH = ph and 64 or 80
	local inc = card(c, { Name = "Income", Size = UDim2.fromOffset(ph and cw or cw - 270 - 250 - 28, incH), Radius = 18, Shadow = 5, ZIndex = 23 })
	uiIcon(inc, "sell", ph and 42 or 58, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, ph and 10 or 16, 0.5, 0), ZIndex = 24 })
	local bays = inset(c, { Name = "Bays", AutomaticSize = Enum.AutomaticSize.X, AnchorPoint = Vector2.new(1, 0.5), Size = UDim2.fromOffset(0, ph and 40 or 54), Radius = ph and 12 or 14, ZIndex = 24 })
	bays.Parent = inc
	bays.Position = UDim2.new(1, ph and -8 or -12, 0.5, 0)
	new("UIPadding", { PaddingLeft = UDim.new(0, ph and 6 or 10), PaddingRight = UDim.new(0, ph and 9 or 14) }, bays)
	list(bays, Enum.FillDirection.Horizontal, ph and 5 or 8, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	uiIcon(bays, "park", ph and 28 or 40, { LayoutOrder = 1, ZIndex = 25 })
	G.bays = sink(text(bays, { Text = "", TextSize = ph and 22 or 32, TextColor3 = P.ink, Outline = false, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, ph and 30 or 40),
		LayoutOrder = 2, ZIndex = 25 }), ph and 22 or 32)
	local ix = ph and 58 or 86
	G.income = sink(text(inc, { Text = "", TextSize = ph and 34 or 52, TextColor3 = P.money, Outline = false, Position = UDim2.fromOffset(ix, 0), Size = UDim2.new(1, -ix - (ph and 100 or 150), 1, 0),
		ZIndex = 24 }), ph and 34 or 52)

	-- PARK BEST + SLOT
	local rowY = ph and 76 or 0
	local bw1, bw2, bh = 270, 250, 86
	local x1, x2 = cw - 250 - 14 - 270, cw - 250
	if ph then
		bw1 = (cw - 10) / 2
		bw2, bh, x1, x2 = bw1, 66, 0, bw1 + 10
	end
	G.autoBtn = htoy(c, { Name = "ParkBest", Color = P.green, Icon = "wand", IconSize = ph and 32 or 46, Text = T("btn_autopark"), TextSize = ph and 20 or 30, Gap = ph and 6 or 10,
		Position = UDim2.fromOffset(x1, rowY), Size = UDim2.fromOffset(bw1, bh), ZIndex = 23, OnClick = parkBest })
	G.slotBtn = htoy(c, { Name = "Slot", Color = P.blue, Icon = "plus", IconSize = ph and 26 or 36, Text = "BAY", TextSize = ph and 20 or 28, ChipSize = ph and 16 or 24, Gap = ph and 6 or 8,
		Position = UDim2.fromOffset(x2, rowY), Size = UDim2.fromOffset(bw2, bh), ZIndex = 23, OnClick = buyBay })
	panels.autoBtn, panels.slotBtn = G.autoBtn, G.slotBtn -- (older references)

	-- tabs (+ SELL COMMONS: storage tab only; on the right on desktop, its own row on phones)
	local tabY = ph and 148 or 94
	local tw, th = ph and (cw - 10) / 2 or 270, ph and 62 or 68
	G.tabs = {}
	for i, tab in ipairs({ "parked", "storage" }) do
		G.tabs[tab] = htoy(c, { Name = tab == "parked" and "TabMyCars" or "TabStorage", Color = P.orange, Icon = tab == "parked" and "park" or "store", IconSize = ph and 26 or 34,
			Text = tab == "parked" and "MY CARS" or "STORAGE", TextSize = ph and 18 or 26, ChipSize = ph and 15 or 20, Bubble = true, Gap = ph and 6 or 10,
			Position = UDim2.fromOffset((i - 1) * (tw + (ph and 10 or 12)), tabY), Size = UDim2.fromOffset(tw, th), ZIndex = 23, OnClick = function()
				if state.garageTab ~= tab then
					state.garageTab = tab
					refreshGarage()
				end
			end })
	end
	panels.garageTabs = G.tabs
	G.sellCommons = htoy(c, { Name = "SellCommons", Color = P.red, Icon = "sell", IconSize = ph and 32 or 36, Text = "SELL COMMONS", TextSize = ph and 22 or 24, ChipSize = ph and 15 or 20,
		Bubble = true, Gap = 8, Position = ph and UDim2.fromOffset(0, 216) or UDim2.fromOffset(cw - 300, tabY), Size = UDim2.fromOffset(ph and cw or 300, th), ZIndex = 23,
		OnClick = sellCommons })
	panels.sellCommons = G.sellCommons

	-- the card grid
	G.gridY = ph and 216 or 170
	local grid = new("ScrollingFrame", { Name = "Cars", BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(0, G.gridY), Size = UDim2.fromOffset(cw, ch - G.gridY),
		ScrollBarThickness = ph and 6 or 8, ScrollBarImageColor3 = P.ink, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y,
		ZIndex = 22 }, c)
	new("UIGridLayout", { CellSize = UDim2.fromOffset(ph and 162 or 553, (ph and 252 or 184) + 5), CellPadding = UDim2.fromOffset(ph and 10 or 16, ph and 9 or 13),
		SortOrder = Enum.SortOrder.LayoutOrder }, grid)
	new("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 10), PaddingLeft = UDim.new(0, ph and 1 or 2) }, grid)
	G.grid = grid
	panels.carList = grid

	-- empty state: bay art + line + sub line (+ GO THROW! when there is no car at all)
	local empty = new("Frame", { Name = "Empty", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, G.gridY), Size = UDim2.fromOffset(cw, ch - G.gridY), Visible = false, ZIndex = 22 }, c)
	new("UIPadding", { PaddingTop = UDim.new(0, ph and 24 or 6) }, empty)
	list(empty, Enum.FillDirection.Vertical, ph and 12 or 14, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Top)
	local aw, ah = ph and 300 or 420, ph and 107 or 150
	local art = new("ImageLabel", { Name = "Art", BackgroundTransparency = 1, Size = UDim2.fromOffset(aw, ah), Image = Icons.Get("ui_empty_bay") or "", ScaleType = Enum.ScaleType.Fit,
		LayoutOrder = 1, ZIndex = 23 }, empty)
	if art.Image == "" then -- not uploaded: a plain recessed bay
		inset(art, { Position = UDim2.fromScale(150 / 420, 4 / 150), Size = UDim2.fromScale(250 / 420, 140 / 150), Radius = 22, Stroke = 4, ZIndex = 23 })
	end
	local qs = ph and 46 or 64
	text(art, { Text = "?", TextSize = qs, NoFit = true, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(275 / 420, 0.42), Size = UDim2.fromOffset(qs, qs + 8),
		TextXAlignment = Enum.TextXAlignment.Center, Outline = ph and 4 or 5, ZIndex = 25 })
	G.emptyTitle = sink(text(empty, { Text = "", TextSize = ph and 30 or 38, TextColor3 = P.ink, Outline = false, TextWrapped = true, Size = UDim2.new(1, -12, 0, ph and 70 or 46),
		TextXAlignment = Enum.TextXAlignment.Center, LayoutOrder = 2, ZIndex = 23 }), ph and 30 or 38)
	G.emptySub = text(empty, { Text = "", Font = BODY, TextSize = ph and 18 or 22, TextColor3 = P.muted, TextWrapped = true, Size = UDim2.new(1, -12, 0, ph and 46 or 28),
		TextXAlignment = Enum.TextXAlignment.Center, LayoutOrder = 3, ZIndex = 23 })
	local goHolder = new("Frame", { Name = "Go", BackgroundTransparency = 1, Size = UDim2.fromOffset(ph and 280 or 330, ph and 82 or 88), LayoutOrder = 4, ZIndex = 23 }, empty)
	htoy(goHolder, { Name = "GoThrow", Color = P.yellow, Icon = "nut", IconSize = ph and 40 or 44, Text = "GO THROW!", TextSize = ph and 28 or 32, Gap = 10, Position = UDim2.fromOffset(0, 4),
		Size = UDim2.fromOffset(ph and 280 or 330, ph and 78 or 84), ZIndex = 24, OnClick = goThrow })
	G.goThrow = goHolder
	G.empty = empty
end

-- drops the cards (and their 3D previews); the next refresh builds them again
local function clearCards()
	if G.grid then
		clear(G.grid)
	end
	G.cards = {}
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
		G.slotBtn.SetColor(fc and store.Money >= fc and P.orange or P.grey)
		G.slotBtn.SetText("LEVEL " .. (floors + 1), fc and money(fc) or nil)
	elseif cost then
		G.slotBtn.SetColor(store.Money >= cost and P.blue or P.grey)
		G.slotBtn.SetText("BAY", money(cost))
	else
		G.slotBtn.SetColor(P.grey)
		G.slotBtn.SetText("BAY", T("btn_max"))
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
	G.autoBtn.SetColor(#st.cars > 0 and P.green or P.grey)
	G.tabs.parked.SetText(nil, tostring(parked))
	G.tabs.storage.SetText(nil, tostring(stored))
	G.tabs.parked.SetFlat(tab ~= "parked")
	G.tabs.storage.SetFlat(tab ~= "storage")
	G.sellCommons.holder.Visible = tab == "storage" and #st.cars > 0
	commons = math.min(commons, 100) -- sellCommons sells at most 100 per press
	G.sellCommons.SetText(nil, tostring(commons))
	G.sellCommons.SetColor(commons > 0 and P.red or P.grey)
	if ph then
		-- phones: SELL COMMONS takes its own row above the grid
		local y = G.sellCommons.holder.Visible and 284 or 216
		G.grid.Position = UDim2.fromOffset(0, y)
		G.grid.Size = UDim2.fromOffset(G.cw, G.ch - y)
		G.empty.Position = G.grid.Position
		G.empty.Size = G.grid.Size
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
		p.fit.Scale = fitScale(374, 786)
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

local coreBefore = {}
local coreTypes = { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Chat, Enum.CoreGuiType.Backpack,
	Enum.CoreGuiType.Health, Enum.CoreGuiType.EmotesMenu }

local garageCoreTypes = { [Enum.CoreGuiType.PlayerList] = true, [Enum.CoreGuiType.Backpack] = true, [Enum.CoreGuiType.Health] = true,
	[Enum.CoreGuiType.EmotesMenu] = true }
local function refreshCoreGui()
	if state.cine or state.hudHidden or state.garageView then
		for _, kind in ipairs(coreTypes) do
			if not (state.cine or state.hudHidden) and not garageCoreTypes[kind] then
				continue -- the garage menu keeps the chat
			end
			if coreBefore[kind] == nil then
				local ok, enabled = pcall(StarterGui.GetCoreGuiEnabled, StarterGui, kind)
				if ok then
					coreBefore[kind] = enabled
					pcall(StarterGui.SetCoreGuiEnabled, StarterGui, kind, false)
				end
			end
		end
	else
		for kind, enabled in pairs(coreBefore) do
			pcall(StarterGui.SetCoreGuiEnabled, StarterGui, kind, enabled)
		end
		table.clear(coreBefore)
	end
end

local function refreshWorldPrompts()
	game:GetService("ProximityPromptService").Enabled = state.open == nil and not state.cine and not state.hudHidden and not state.garageView
end

function UI.SetHUDHidden(on)
	state.hudHidden = on
	Players.LocalPlayer:SetAttribute("HudHidden", on or nil) -- (client-local) the gust HUD hides with the rest
	refreshCoreGui()
	noteLayout()
	refreshWorldPrompts()
	refreshThrowHud()
end

-- v31: a HUD panel shown inside the garage menu mode (GarageView BACKPACK / OTHER CARS). The panels live under `root`,
-- which garage mode hides, so the panel's dim is reparented to the GarageView layer while it is shown and put back
-- when it closes (X, background tap, UI.TogglePanel(nil), the garage view closing). Camera and controls are untouched.
local garageHosted -- { name, p, parent, z, onClose }
local function restoreGaragePanel()
	local h = garageHosted
	if not h then
		return
	end
	garageHosted = nil
	h.p.root.Visible = false
	h.p.root.ZIndex = h.z
	h.p.root.Parent = h.parent
	if state.open == h.name then
		state.open = nil
	end
	if h.onClose then
		task.defer(h.onClose)
	end
end

-- name: a panelShell name; host: the GarageView layer; onClose: called once after it closed -> true when shown
function UI.ShowPanelInGarage(name, host, onClose)
	local p = panels[name]
	if not (state.garageView and not state.cine and host and type(p) == "table" and p.root and p.scale) then
		return false
	end
	restoreGaragePanel()
	closeConfirm()
	garageHosted = { name = name, p = p, parent = p.root.Parent, z = p.root.ZIndex, onClose = onClose }
	p.root.ZIndex = 60
	p.root.Parent = host
	p.root.Visible = true
	p.scale.Scale = 0.6
	tween(p.scale, 0.28, { Scale = 1 }, Enum.EasingStyle.Back)
	state.open = name
	UI.Sfx("open")
	UI.Refresh() -- the panel hooks fill it (they look at state.open)
	return true
end

function UI.GaragePanelOpen()
	return garageHosted ~= nil and garageHosted.name or nil
end

function UI.TogglePanel(name)
	if name ~= nil and (state.cine or state.hudHidden or state.garageView) then
		return -- no menus over a cinematic or the garage menu mode (it has its own cards)
	end
	if name ~= nil and state.open == name then
		name = nil
	end
	closeConfirm()
	restoreGaragePanel()
	for n, p in pairs(panels) do
		if type(p) == "table" and p.root and p.scale then
			if n == name then
				p.root.Visible = true
				p.scale.Scale = 0.6
				tween(p.scale, 0.28, { Scale = 1 }, Enum.EasingStyle.Back)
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
	refreshWorldPrompts()
	UI.Refresh()
end

-- World-space labels and touch controls are outside the main HUD frames.
local sceneConnections = {}
local sceneHidden = {}

local function hideSceneHud(item)
	if item:IsA("BillboardGui") or (item:IsA("ScreenGui") and item.Name == "TouchGui") then
		if sceneHidden[item] == nil then
			sceneHidden[item] = item.Enabled
		end
		item.Enabled = false
	end
end

local function setSceneHudHidden(active)
	if active then
		local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
		for _, parent in ipairs({ Workspace, playerGui }) do
			table.insert(sceneConnections, parent.DescendantAdded:Connect(hideSceneHud))
			for _, item in ipairs(parent:GetDescendants()) do
				hideSceneHud(item)
			end
		end
	else
		for _, connection in ipairs(sceneConnections) do
			connection:Disconnect()
		end
		table.clear(sceneConnections)
		for item, enabled in pairs(sceneHidden) do
			if item.Parent then
				item.Enabled = enabled
			end
		end
		table.clear(sceneHidden)
	end
end

-- Startup, throw, and wreck can overlap. Only the last release brings gameplay UI back.
local cineDepth = 0
function UI.SetCinematic(on)
	if on and UI.GarageViewClose then
		pcall(UI.GarageViewClose, "cinematic") -- reveal, trap catch, wreck, film mode...: the garage menu closes first
	end
	cineDepth = math.max(0, cineDepth + (on and 1 or -1))
	local active = cineDepth > 0
	if (state.cine == true) == active then
		return
	end
	state.cine = active
	root.Visible = not active
	playLayer.Visible = not active
	overlay.Visible = not active
	sceneOverlay.Visible = active
	refreshTopbarVisible()
	Players.LocalPlayer:SetAttribute("Cinematic", active)
	refreshWorldPrompts()
	refreshCoreGui()
	setSceneHudHidden(active)
	if active then
		pcall(UI.CloseOverlays)
		pcall(UI.TogglePanel, nil)
	end
	task.defer(function()
		pcall(function()
			local pm = require(Players.LocalPlayer:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule"))
			local controls = pm:GetControls()
			if UI.IsCinematic() then
				controls:Disable()
			else
				controls:Enable()
			end
		end)
	end)
	if not active then
		pcall(UI.Refresh)
	end
end

function UI.IsCinematic()
	return state.cine == true
end

-- v30 garage menu mode (GarageView): the HUD, the play layer, world billboards, touch controls, the player list and
-- world prompts go away; overlays (toasts, confirm, gear picker) stay. A cinematic closes the garage view before it
-- takes over (UI.SetCinematic), so the two never share setSceneHudHidden.
function UI.SetGarageMode(on)
	on = on == true
	if (state.garageView == true) == on then
		return
	end
	if on then
		pcall(UI.CloseOverlays)
		pcall(UI.TogglePanel, nil)
	end
	if not on then
		restoreGaragePanel() -- a BACKPACK / OTHER CARS panel shown in the garage goes back under root, closed
	end
	state.garageView = on or nil
	Players.LocalPlayer:SetAttribute("GarageView", on or nil) -- Guidance hides its beam meanwhile
	pcall(noteLayout) -- the notification lane moves under / back above the garage title
	if not state.cine then
		root.Visible = not on
		playLayer.Visible = not on
		setSceneHudHidden(on)
	end
	refreshTopbarVisible()
	refreshCoreGui()
	refreshWorldPrompts()
	pcall(refreshThrowHud)
	if not on then
		pcall(UI.Refresh)
	end
end

function UI.IsGarageMode()
	return state.garageView == true
end

-- other modules register closers for their own pop-ups (trade request card, confirm dialogs, ...)
UI.Overlays = { closeConfirm, closeDetail }
function UI.CloseOverlays()
	for _, fn in ipairs(UI.Overlays) do
		pcall(fn)
	end
end

---------------------------------------------------------------- reveal
local function buildReveal(uiScale)
	local revealGui = new("ScreenGui", { Name = "RevealUI", ResetOnSpawn = false, ScreenInsets = Enum.ScreenInsets.None,
		ClipToDeviceSafeArea = false, ZIndexBehavior = gui.ZIndexBehavior, DisplayOrder = gui.DisplayOrder + 1 })
	local backdrop = new("Frame", { Name = "Reveal", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
		Visible = false, Active = true, ZIndex = 60 }, revealGui)
	local stage = new("Frame", { Name = "Stage", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C(0, 0, 0),
		BorderSizePixel = 0, ZIndex = 60 }, backdrop)
	local stats = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 64 }, backdrop)
	local shade = new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.44),
		BackgroundColor3 = C(9, 12, 18), BorderSizePixel = 0, ZIndex = 64 }, stats)
	new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.45, 0.15), NumberSequenceKeypoint.new(1, 0.05),
	}) }, shade)
	local header = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.055),
		Size = UDim2.fromOffset(680, 138), BackgroundTransparency = 1, ZIndex = 65 }, stats)
	local footer = new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.965),
		Size = UDim2.fromOffset(680, 180), BackgroundTransparency = 1, ZIndex = 65 }, stats)
	local headScale = new("UIScale", { Scale = uiScale.Scale }, header)
	local footScale = new("UIScale", { Scale = uiScale.Scale }, footer)
	local function fit()
		local size = backdrop.AbsoluteSize
		local s = math.min(uiScale.Scale, size.X * 0.94 / 680, size.Y / 650)
		headScale.Scale, footScale.Scale = s, s
	end
	uiScale:GetPropertyChangedSignal("Scale"):Connect(fit)
	backdrop:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	local top = text(header, { Text = "", TextSize = 26, Size = UDim2.new(1, 0, 0, 30),
		TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 65 })
	local badge = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 36),
		Size = UDim2.fromOffset(320, 52), BorderSizePixel = 0, ZIndex = 65 }, header)
	corner(badge, 16)
	stroke(badge, P.ink, 3)
	local badgeGrad = gradient(badge, P.blue)
	local rarity = text(badge, { Text = "", TextSize = 38, Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center, Outline = 3, ZIndex = 66 })
	local name = text(footer, { Text = "", TextSize = 56, Size = UDim2.new(1, 0, 0, 60),
		TextXAlignment = Enum.TextXAlignment.Center, Outline = 4, ZIndex = 65 })
	local income = text(footer, { Text = "", TextSize = 36, TextColor3 = C(137, 255, 139), Position = UDim2.fromOffset(0, 60),
		Size = UDim2.new(1, 0, 0, 38), TextXAlignment = Enum.TextXAlignment.Center, Outline = 3, ZIndex = 65 })
	local info = text(footer, { Text = "", Font = BODY, TextSize = 22, TextWrapped = true, Position = UDim2.fromOffset(0, 100),
		Size = UDim2.new(1, 0, 0, 26), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 65 })
	toy(footer, { Text = T("btn_continue"), Color = P.green, Size = UDim2.fromOffset(248, 49), TextSize = 25,
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), ZIndex = 66, OnClick = function() UI.HideReveal() end })
	panels.reveal = { root = backdrop, stats = stats, stage = stage, top = top, rarity = rarity,
		badgeGrad = badgeGrad, name = name, income = income, info = info }
	return revealGui
end

local function revealBay(res)
	local index = store.State and store.State.baseIndex
	local slot = res.showcaseSlot or res.slot
	local uid = res.showcaseUid or res.uid
	if not (index and slot and uid) then
		return nil
	end
	local map = Workspace:FindFirstChild("GeneratedMap")
	local bases = map and map:FindFirstChild("Bases")
	local base = bases and bases:FindFirstChild(string.format("Base%02d", index), true)
	local cars = base and base:FindFirstChild("Cars")
	local bay = cars and cars:FindFirstChild("Car_" .. slot)
	if bay and bay:GetAttribute("CarUid") == uid then
		return bay
	end
	return nil
end

local function cloneForReveal(bay, def)
	local model = bay and bay:Clone() or VehicleFactory.BuildCar(def, { Low = true })
	for _, child in ipairs(model:GetDescendants()) do
		if child:IsA("LayerCollector") or child:IsA("ParticleEmitter") or child:IsA("Trail") or child:IsA("Beam")
			or child:IsA("Light") or child:IsA("Sound") or child:IsA("LuaSourceContainer") then
			child:Destroy()
		elseif child:IsA("BasePart") then
			child.CanCollide, child.CanTouch = false, false
			child.CanQuery = child.Transparency < 0.95
		end
	end
	-- the pivot must be VehicleFactory's Root (nose on local +X): lamp positions are measured in that frame
	if not model.PrimaryPart and model:FindFirstChild("Root") then
		model.PrimaryPart = model.Root
	end
	-- v30: garage cars are parked at half size (BaseService sets ShowcaseScale): back to full size, which the reveal's
	-- framing and headlight fractions are measured for
	local shown = model:GetAttribute("ShowcaseScale")
	if type(shown) == "number" and shown > 0 and math.abs(shown - 1) > 1e-3 then
		model:ScaleTo(model:GetScale() / shown)
		model:SetAttribute("ShowcaseScale", nil)
		local h = model:GetAttribute("Height")
		if type(h) == "number" then
			model:SetAttribute("Height", h / shown)
		end
	end
	model:PivotTo(CFrame.new())
	return model
end

-- the garage panel's car actions, shared with the garage menu mode (GarageView)
UI.GarageHelpers = {
	freeSlot = freeSlot, upgradeInfo = upgradeInfo, upgradeCar = upgradeCar, parkOrStore = parkOrStore, confirmSell = confirmSell,
	sellCommons = sellCommons, parkBest = parkBest, buyBay = buyBay, findCar = findCar, sortedCars = sortedCars, money = money,
	rarityColor = rarityColor, isPrism = isPrism, PRISM = PRISM, uiIcon = uiIcon, starRow = starRow, htoy = htoy, badge = badge,
	cloneCar = function(model, def)
		return cloneForReveal(model, def)
	end,
}

function UI.HideReveal()
	local rv = panels.reveal
	local session = rv.session
	if not session then
		return
	end
	rv.session = nil
	if session.sync then
		session.sync:Disconnect()
		CineFx.Darken(1, 0)
	end
	for _, motion in ipairs(session.tweens) do
		motion:Cancel()
	end
	-- world smoke on the player's garage car (everything else lives in rv.stage and goes with clear())
	for _, fx in ipairs(session.fx) do
		pcall(fx.Destroy, fx)
	end
	table.clear(session.fx)
	rv.root.Visible = false
	clear(rv.stage)
	session.onClosed()
end

function UI.ShowReveal(res, onClosed)
	-- the whole timeline in seconds. The headlight part runs a little slower than v28
	-- (was: lead-in 0.12, lamp fade 0.12, hold 0.37, pan 0.28, stage/car fade 0.42/0.38, hero 0.56, stats 0.5)
	local TIME = {
		leadIn = 0.3, -- black screen before the first lamp
		flickerOn = 0.05, -- each lamp flickers: on ...
		flickerOff = 0.06, -- ... off ...
		lampOn = 0.25, -- ... then fades in to full
		hold = 0.7, -- a lit lamp stays on screen, with a gentle push-in ...
		pushIn = 0.82, -- ... to this share of the close-up distance
		pan = 0.5, -- camera pan from the first lamp to the second (Quad InOut)
		stageFade = 0.55, -- black stage -> the real garage (player's own car)
		carFade = 0.55, -- showroom car fade-in (no garage car)
		hero = 0.7, -- camera move to the hero shot
		stats = 0.65, -- name / rarity / income appear this long after the hero move starts
	}
	local def = CarConfig.ById[res.typeId]
	if not def then
		onClosed()
		return
	end
	UI.HideReveal()

	local rv = panels.reveal
	local rc = rarityColor(res.rarity)
	local outcome = (res.merged and string.format("MERGED  ·  LEVEL %d", res.merged))
		or (res.sold and string.format("SOLD  ·  +$%s", Util.FormatNumber(res.sold)))
		or (res.slot and T("reveal_placed", res.slot)) or T("reveal_stored")
	local info = { outcome }
	if res.isNew and res.bonus and res.bonus > 0 then
		table.insert(info, T("reveal_first", Util.FormatNumber(res.bonus)))
	end
	if res.pityUsed then
		table.insert(info, T("reveal_pity"))
	end
	-- v31 review fix: a banked heavy part steered the car style ("Sport Engine steered the roll")
	if res.heavy and res.heavy[1] then
		local names = {}
		for _, hid in ipairs(res.heavy) do
			local hd = PartConfig.Heavy[hid]
			if hd then
				table.insert(names, hd.name)
			end
		end
		if #names > 0 then
			table.insert(info, table.concat(names, " + ") .. " steered the roll")
		end
	end
	rv.top.Text = res.isNew and T("reveal_new") or T("reveal_got")
	rv.rarity.Text = string.upper(T("rarity_" .. res.rarity))
	rv.badgeGrad.Color = ColorSequence.new(lift(rc, 0.35), rc)
	rv.name.Text = string.upper(def.name)
	rv.info.Text = table.concat(info, "  ·  ")
	rv.income.Text = "+$" .. Util.FormatNumber(res.showcaseIncome or CarConfig.IncomeAt(def, res.merged or 1)) .. " / SEC"
	rv.stats.Visible = false
	rv.stage.BackgroundTransparency = 0

	local bay = revealBay(res)
	local session = { onClosed = onClosed, tweens = {}, fx = {} }
	rv.session = session
	-- per-session smoke layer: HideReveal clears the stage, so delayed puffs of a closed reveal never appear
	local smokeLayer = new("Frame", { Name = "SmokeLayer", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 63 }, rv.stage)
	local function move(o, seconds, props, style, dir)
		table.insert(session.tweens, tween(o, seconds, props, style or Enum.EasingStyle.Sine, dir))
	end
	local model = cloneForReveal(bay, def)
	local cf, size = model:GetBoundingBox()
	local center = cf.Position
	local cam = new("Camera", { FieldOfView = 42 }, rv.stage)
	local function viewport(name, z)
		return new("ViewportFrame", { Name = name, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
			CurrentCamera = cam, Ambient = C(189, 192, 207), LightColor = C(255, 234, 212),
			LightDirection = Vector3.new(-1, -2, -1), ZIndex = z }, rv.stage)
	end
	local display = viewport("Showroom", 61)
	display.ImageTransparency = 1
	local scene = new("WorldModel", {}, display)
	model.Parent = scene
	local optics = viewport("Headlights", 62)
	-- each car's own lamps (HeadlightData, else the scored finder, else a guess on the nose)
	local okRig, lamps, common, rig = pcall(RevealFx.HeadlightRig, model, optics, scene, def.id)
	if not okRig then
		warn("[Reveal] headlight finder failed for", def.id, lamps)
		lamps = {}
		for i, side in ipairs({ 1, -1 }) do
			local p = center + Vector3.new(size.X * 0.46, -size.Y * 0.12, side * size.Z * 0.31)
			lamps[i] = { focus = p, local_ = p, surfaces = {} }
		end
		common, rig = {}, { frontSign = 1 }
	end
	common = common or {}
	local fs = rig.frontSign -- the nose: +1 = local +X (VehicleFactory), -1 = a model that is still reversed
	local crop = new("Frame", { Name = "OpticsCloseUp", Size = UDim2.fromScale(0.46, 0.34),
		Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5),
		ClipsDescendants = true, BackgroundTransparency = 1, ZIndex = 61 }, rv.stage)
	local function setCrop(view, active)
		view.Parent = active and crop or rv.stage
		view.AnchorPoint = active and Vector2.new(0.5, 0.5) or Vector2.zero
		view.Position = active and UDim2.fromScale(0.5, 0.5) or UDim2.fromScale(0, 0)
		view.Size = active and UDim2.fromScale(1 / 0.46, 1 / 0.34) or UDim2.fromScale(1, 1)
	end

	-- close-up straight at a lamp from in front of the nose, slightly outward; k < 1 = pushed in
	local function closeup(focus, k)
		k = k or 1
		local back = math.max(2.4, size.X * 0.26) * k
		return CFrame.lookAt(focus + Vector3.new(fs * back, size.Y * 0.08 * k, (focus.Z - center.Z) * 0.11), focus)
	end
	cam.CFrame = closeup(lamps[1].focus)
	local aspect = rv.root.AbsoluteSize.X / math.max(1, rv.root.AbsoluteSize.Y)
	local distance = math.max(8, size.Y * 1.8, size.Z * (1.22 / math.clamp(aspect, 0.4, 1.7)))
	local finalAim = center + Vector3.new(fs * size.X * 0.16, 0, 0)
	local hero = CFrame.lookAt(finalAim + Vector3.new(fs * (size.X * 0.5 + distance), size.Y * 0.3, 0), finalAim)
	rv.root.Visible = true

	local function alive()
		return rv.session == session
	end
	-- switches one lamp on / off: its lens copies, or (a lamp drawn only in the body texture) the car itself in the crop
	local function light(lamp, on, seconds)
		for _, surface in ipairs(lamp.shared and common or lamp.surfaces) do
			local goal = on and surface.alpha or 1
			if seconds then
				move(surface.part, seconds, { Transparency = goal })
			else
				surface.part.Transparency = goal
			end
		end
		if lamp.textured then
			local goal = on and 0.2 or 1
			if seconds then
				move(display, seconds, { ImageTransparency = goal })
			else
				display.ImageTransparency = goal
			end
		end
	end

	-- first the LEFT lamp (on the viewer's left = the car's right), then the RIGHT one, then the whole car
	local function timeline()
		task.wait(TIME.leadIn)
		for i, lamp in ipairs(lamps) do
			if not alive() then
				return
			end
			if i == 2 then
				display.ImageTransparency = 1
				for _, surface in ipairs(common) do
					surface.part.Transparency = 1
				end
				move(cam, TIME.pan, { CFrame = closeup(lamp.focus) }, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
				task.wait(TIME.pan)
				if not alive() then
					return
				end
			end
			if lamp.shared then
				setCrop(optics, true)
			elseif #lamp.surfaces == 0 then
				-- Some Store cars have the entire front, including the lenses, in one texture.
				-- Show the original texture at the car's surface instead of floating proxy lights.
				lamp.textured = true
				setCrop(display, true)
				display.Ambient = C(70, 78, 91)
			end
			-- a short flicker (on, off), then the lamp fades in to full and white smoke rolls out of it
			UI.Sfx("click")
			light(lamp, true)
			task.wait(TIME.flickerOn)
			if not alive() then
				return
			end
			light(lamp, false)
			task.wait(TIME.flickerOff)
			if not alive() then
				return
			end
			light(lamp, true, TIME.lampOn)
			RevealFx.Smoke(smokeLayer, UDim2.fromScale(0.5, 0.5), { z = 63 }) -- the close-up looks straight at the lamp
			move(cam, TIME.hold, { CFrame = closeup(lamp.focus, TIME.pushIn) })
			task.wait(TIME.hold)
		end
		if not alive() then
			return
		end

		setCrop(optics, false)
		setCrop(display, false)
		display.ImageTransparency = 1
		display.Ambient = C(189, 192, 207)
		for _, surface in ipairs(common) do
			surface.part.Transparency = surface.alpha
		end
		local realCamera = Workspace.CurrentCamera
		if bay and bay.Parent and realCamera then
			local pivot = bay:GetPivot()
			-- the clone was framed at full size; the garage car is parked smaller (ShowcaseScale): shrink the offsets
			local k = bay:GetAttribute("ShowcaseScale") or 1
			local function sync()
				realCamera.FieldOfView = cam.FieldOfView
				local c = cam.CFrame
				realCamera.CFrame = pivot * (c - c.Position + c.Position * k)
			end
			sync()
			session.sync = RunService.PreRender:Connect(sync)
			CineFx.Darken(0, 0)
			move(rv.stage, TIME.stageFade, { BackgroundTransparency = 1 })
			-- real white smoke at the garage car's own lamps (car-local = the clone's world: its pivot is the origin)
			local holder = bay.PrimaryPart or bay:FindFirstChildWhichIsA("BasePart", true)
			RevealFx.WorldSmoke(holder, pivot, { lamps[1].focus * k, lamps[2].focus * k }, Vector3.new(fs, 0, 0),
				math.clamp(size.X / 14, 0.6, 1.6) * k, session.fx)
		else
			-- the showroom car lives in a ViewportFrame (no particles there): the lamp smoke puffs carry over
			new("Part", { Anchored = true, Size = Vector3.new(size.X * 1.1, 0.38, size.Z * 1.5),
				Position = Vector3.new(center.X, center.Y - size.Y * 0.5 - 0.19, center.Z), Color = C(48, 53, 61),
				Material = Enum.Material.Metal }, scene)
			move(display, TIME.carFade, { ImageTransparency = 0 })
		end
		move(cam, TIME.hero, { CFrame = hero })
		UI.Sfx(CarConfig.Rarities[res.rarity].index >= 4 and "revealBig" or "reveal")
		task.wait(TIME.stats)
		if alive() then
			rv.stats.Visible = true
		end
	end

	task.spawn(function()
		local ok, err = xpcall(timeline, debug.traceback)
		if ok or not alive() then
			return
		end
		warn("[Reveal] timeline failed:", err)
		-- fall back to the plain end state so the reveal can still be read and closed (Continue -> UI.HideReveal)
		local recovered = pcall(function()
			if session.sync then
				session.sync:Disconnect()
				session.sync = nil
				CineFx.Darken(1, 0)
			end
			for _, motion in ipairs(session.tweens) do
				motion:Cancel()
			end
			for _, fx in ipairs(session.fx) do
				pcall(fx.Destroy, fx)
			end
			table.clear(session.fx)
			setCrop(optics, false)
			setCrop(display, false)
			display.Ambient = C(189, 192, 207)
			display.ImageTransparency = 0
			rv.stage.BackgroundTransparency = 0
			cam.CFrame = hero
			rv.stats.Visible = true
		end)
		if not recovered then
			UI.HideReveal()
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
-- v32 run status: one row at the bottom centre while carrying (replaces the left CARRYING line and the floating combo)
local lastMult = 1
local function refreshRun()
	local st = store.State
	local carried = store.CarriedTotal()
	hud.run.Visible = carried > 0 and state.open == nil
	if carried <= 0 then
		lastMult = 1
		return
	end
	local cap = st.carryCap or EconomyConfig.CarryCapacity
	local run = st.run or {}
	local mult, risk = run.mult or 1, run.risk or 1
	local parts = { string.format("CARRYING %d/%d", carried, cap) }
	if mult > 1 then
		table.insert(parts, string.format('<font color="#FFD23F">%s</font>', T("combo", tostring(mult))))
	end
	if risk > 1 then
		table.insert(parts, string.format('<font color="#FF6A5A">RISK x%s</font>', tostring(risk)))
	end
	hud.runText.Text = table.concat(parts, "  ·  ")
	hud.runFill.Size = UDim2.fromScale(math.clamp(carried / cap, 0, 1), 1)
	if mult > lastMult then
		hud.runScale.Scale = 1.15
		tween(hud.runScale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
		UI.Sfx("combo")
	end
	lastMult = mult
end

local function refreshHud()
	local st = store.State
	hud.money.Text = "$" .. Util.FormatNumber(store.Money)
	hud.income.Text = "+" .. Util.FormatNumber(store.Income) .. "/s"
	hud.vipTag.Visible = st.passes ~= nil and st.passes.vip == true
	fitTopbar()
	refreshRun()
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
	local playGui = new("ScreenGui", { Name = "PlayUI", ResetOnSpawn = false, ZIndexBehavior = gui.ZIndexBehavior,
		DisplayOrder = gui.DisplayOrder - 1, ScreenInsets = gui.ScreenInsets })
	playLayer = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, playGui)
	local playScale = new("UIScale", {}, playLayer)
	-- above the Cine layer (45), same scale as the HUD: nothing of a pop-up can fall off a phone screen
	overlay = new("Frame", { Name = "Overlay", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 60 }, gui)
	local ovScale = new("UIScale", {}, overlay)
	sceneOverlay = new("Frame", { Name = "SceneOverlay", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
		Visible = false, ZIndex = 60 }, gui)
	local sceneScale = new("UIScale", {}, sceneOverlay)
	local function rescale()
		local vp = gui.AbsoluteSize.Magnitude > 0 and gui.AbsoluteSize or (Workspace.CurrentCamera and Workspace.CurrentCamera.ViewportSize) or Vector2.new(1280, 720)
		local s = math.clamp(math.min(vp.Y / 760, vp.X / 1240), 0.5, 1.2)
		uiScale.Scale, ovScale.Scale, playScale.Scale, sceneScale.Scale = s, s, s, s
		root.Size = UDim2.fromScale(1 / s, 1 / s)
		overlay.Size = root.Size
		sceneOverlay.Size = root.Size
		playLayer.Size = root.Size
		-- the logical screen (what the panels are laid out in); the garage picks its desktop / phone layout from it
		state.logical = Vector2.new(vp.X / s, vp.Y / s)
		state.scale = s
		garageRelayout()
		hudRelayout()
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
	hud.topGui.Parent = player:WaitForChild("PlayerGui")
	hudRelayout()
	RunService.Heartbeat:Connect(topStack) -- banners / gust HUD come and go: restack (only writes on a change)
	buildTeleport()
	buildGarage()
	buildIndex()
	local revealGui = buildReveal(uiScale)
	gui.Parent = player:WaitForChild("PlayerGui")
	playGui.Parent = gui.Parent
	revealGui.Parent = gui.Parent
	UI.SetCinematic(true) -- released by JoinFlow after the camera reaches the player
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
-- v31 gamepad: binds `key` to fn through ContextActionService only while `obj` is visible (unbound otherwise)
function UI.BindPadWhileVisible(obj, name, key, fn)
	local CAS = game:GetService("ContextActionService")
	local bound = false
	local function sync()
		local want = obj.Visible and obj.Parent ~= nil
		if want == bound then
			return
		end
		bound = want
		if want then
			CAS:BindAction(name, function(_, inputState)
				if inputState == Enum.UserInputState.Begin then
					fn()
				end
				return Enum.ContextActionResult.Sink
			end, false, key)
		else
			CAS:UnbindAction(name)
		end
	end
	obj:GetPropertyChangedSignal("Visible"):Connect(sync)
	obj.AncestryChanged:Connect(sync)
	sync()
end

-- the right column's bottom edge in root (logical) units (kept for older callers; see UI.SideRect)
function UI.SideBottom()
	return UI.SideRect().y1
end

function UI.Kit()
	return {
		new = new, toy = toy, text = text, corner = corner, stroke = stroke, gradient = gradient, list = list, clear = clear,
		tween = tween, pill = pill, lift = lift, panelShell = panelShell, scroller = scroller, carViewport = carViewport,
		card = card, inset = inset, padding = padding, dialogShell = dialogShell,
		P = P, HEAD = HEAD, BODY = BODY, root = root, gui = gui, overlay = overlay, sceneOverlay = sceneOverlay, hud = hud, panels = panels, state = state, store = store,
		actions = actions, PART_ICON = PART_ICON, confirm = UI.Confirm,
	}
end

return UI
