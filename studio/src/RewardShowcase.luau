-- The result after a ball drop: the prize stays in the 3D reveal scene (neon, skybox, light) and turns slowly while the
-- camera circles it. Giant animated words only - no panels, frames or backgrounds: on top the odds "1 IN N" (drops in,
-- counts smoothly from 1 IN 1 up to the real odds, then bursts), under the ball the variant, the rarity (pops in with a
-- flash), the ball's name (letter by letter, then a gentle wave), the income (big, counts up, pulses), TAP TO CONTINUE.
-- Without a world prize (the scene failed) the ball is shown in a ViewportFrame instead.
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")
local Showcase = {}
local WHITE = Color3.new(1, 1, 1)
local rgb = Color3.fromRGB
local V = Vector3.new

local function make(class, parent, properties)
	local obj = Instance.new(class)
	for key, value in properties do obj[key] = value end
	obj.Parent = parent
	return obj
end

local function label(parent, C, message, props)
	local l = make("TextLabel", parent, {
		BackgroundTransparency = 1, Text = message, TextScaled = true, TextColor3 = WHITE, FontFace = C.UI.Font,
		TextWrapped = false, AnchorPoint = Vector2.new(0.5, 0.5),
	})
	for k, v in props do l[k] = v end
	return l
end

local function tween(o, t, props, style, dir)
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

-- Solve the camera distance for each bounding-box corner (viewport fallback).
local function fitReward(half, rotation, aspect, tangentY)
	local tangentX = tangentY * aspect
	local distance = .08
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local pt = rotation:VectorToWorldSpace(V(sx * half.X, sy * half.Y, sz * half.Z))
				distance = math.max(distance, pt.Z + math.max(math.abs(pt.X) / tangentX, math.abs(pt.Y) / tangentY))
			end
		end
	end
	return distance
end

-- the result card: sunburst + glow behind, a moving gradient glass body with a double glowing border, a rarity
-- ribbon with stars, a big glowing title, icon pills, a pulsing CONTINUE; everything shimmers
local INK = rgb(14, 8, 24)

local function stroke(l, t) make("UIStroke", l, { Thickness = t, Color = INK, LineJoinMode = Enum.LineJoinMode.Round }) end

-- 301428 -> 301,428 (huge odds keep the exact digits from C.FullNumber)
local function grouped(s) return (s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")) end

-- one text line of single letters (each can be animated); returns the frame and the letter labels
local function letters(parent, C, text, size, zIndex)
	local row = make("Frame", parent, { AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.XY, ZIndex = zIndex })
	make("UIListLayout", row, { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 0) })
	local list = {}
	for i, ch in utf8.codes(text) do
		local c = utf8.char(ch)
		local holder = make("Frame", row, { BackgroundTransparency = 1, LayoutOrder = i, Size = UDim2.fromOffset(c == " " and size * 0.32 or size * 0.62, size * 1.1), ZIndex = zIndex })
		local l = make("TextLabel", holder, { BackgroundTransparency = 1, Text = c, FontFace = C.UI.Font, TextSize = size, TextColor3 = WHITE,
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), AutomaticSize = Enum.AutomaticSize.XY, TextTransparency = 1, ZIndex = zIndex })
		if c ~= " " then
			make("UIGradient", l, { Rotation = 90, Color = ColorSequence.new(WHITE, rgb(255, 214, 110)) })
			stroke(l, math.max(2, size * 0.06))
			l:FindFirstChildOfClass("UIStroke").Transparency = 1
		end
		holder.AutomaticSize = Enum.AutomaticSize.X
		list[#list + 1] = { l = l, h = holder, blank = c == " " }
	end
	return row, list
end

function Showcase.Show(options)
	local C, it = options.config, options.item
	local reward = C.Balls[it.id]
	local rarity = C.Rarities[reward.rarity]
	local variant = C.Variants[it.v or 1]
	local accent = rarity[2]:Lerp(rgb(255, 207, 132), 0.15)
	local gui = make("ScreenGui", options.playerGui, {
		Name = "RewardShowcase", ResetOnSpawn = false, DisplayOrder = 11, IgnoreGuiInset = true,
		ScreenInsets = Enum.ScreenInsets.None, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	options.onGui(gui)
	local vs = workspace.CurrentCamera.ViewportSize
	local h = math.max(320, gui.AbsoluteSize.Y > 0 and gui.AbsoluteSize.Y or vs.Y)
	local w = math.max(320, gui.AbsoluteSize.X > 0 and gui.AbsoluteSize.X or vs.X)
	local root = make("Frame", gui, { Name = "Words", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3 })
	local world = options.worldPrize
	-- without the 3D scene (Skip): the game blurs (Throw), a deep tint of the rarity colour fades over it, light rays
	-- turn behind a big ball on a glowing halo
	local halo, haloRays
	-- the whole screen (edge to edge, past the notches) dims softly: a little in the 3D scene, more after Skip
	local DIM = world and 0.38 or 0.6
	local dim = make("Frame", root, { Name = "Dim", Size = UDim2.new(1, 600, 1, 600), Position = UDim2.fromOffset(-300, -300), BackgroundColor3 = WHITE, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 1 })
	make("UIGradient", dim, { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, rgb(12, 6, 30)),
		ColorSequenceKeypoint.new(0.45, accent:Lerp(rgb(12, 6, 30), world and 0.8 or 0.55)), ColorSequenceKeypoint.new(1, rgb(8, 4, 20)) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, world and 0.35 or 0.1), NumberSequenceKeypoint.new(1, 0) }) })
	if not world then
		haloRays = make("Frame", root, { Name = "Rays", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.345), Size = UDim2.fromOffset(h * 1.3, h * 1.3), BackgroundTransparency = 1, ZIndex = 1 })
		for i = 1, 12 do
			local ray = make("Frame", haloRays, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0, h * 0.07, 1, 0),
				Rotation = i * 15, BackgroundColor3 = i % 2 == 0 and accent or accent:Lerp(WHITE, 0.5), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 1 })
			make("UIGradient", ray, { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }) })
		end
		halo = {}
		for k, r in { { 0.62, 0.8 }, { 0.48, 0.65 }, { 0.36, 0.5 } } do
			halo[k] = { f = make("Frame", root, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.345), Size = UDim2.fromOffset(h * r[1], h * r[1]),
				BackgroundColor3 = accent:Lerp(WHITE, 0.2 * k), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 1 }), t = r[2] }
			make("UICorner", halo[k].f, { CornerRadius = UDim.new(1, 0) })
		end
	end

	-- variant (if any), rarity, name, stats, tap prompt: from the middle of the screen downwards
	local variantLabel
	if variant.name ~= "Normal" then
		variantLabel = label(root, C, string.upper(variant.name) .. "  x" .. variant.mult, { Position = UDim2.fromScale(0.5, world and 0.485 or 0.575), Size = UDim2.fromScale(0.5, 0.075), ZIndex = 8, TextTransparency = 1 })
		make("UIGradient", variantLabel, { Rotation = 90, Color = ColorSequence.new(rgb(255, 170, 240), rgb(190, 120, 255)) })
		stroke(variantLabel, 5)
	end
	local rarityLabel = label(root, C, string.upper(rarity[1]), { Position = UDim2.fromScale(0.5, (world and 0.565 or 0.665)), Size = UDim2.fromScale(0.95, world and 0.11 or 0.13), ZIndex = 6, TextTransparency = 1 })
	local rarityGrad = make("UIGradient", rarityLabel, { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, accent), ColorSequenceKeypoint.new(0.5, WHITE), ColorSequenceKeypoint.new(1, accent) }) })
	stroke(rarityLabel, 7)
	local rarityScale = make("UIScale", rarityLabel, { Scale = 0.2 })
	local flash = label(root, C, string.upper(rarity[1]), { Position = UDim2.fromScale(0.5, (world and 0.565 or 0.665)), Size = UDim2.fromScale(0.95, world and 0.11 or 0.13), TextColor3 = accent:Lerp(WHITE, 0.5), TextTransparency = 1, ZIndex = 5 })
	local flashScale = make("UIScale", flash, { Scale = 1 })

	local nameSize = math.floor(math.min(math.min(h, w * 0.62) * 0.072, w * 0.92 / math.max(6, #C.DesignName(it) * 0.62)))
	local nameRow, nameLetters = letters(root, C, string.upper(C.DesignName(it)), nameSize, 7)
	local NAME_Y = world and 0.665 or 0.77
	nameRow.Position = UDim2.fromScale(0.5, NAME_Y)
	local glowRow, glowLetters = letters(root, C, string.upper(C.DesignName(it)), nameSize, 6)
	glowRow.Position = UDim2.new(0.5, 0, NAME_Y, 3)
	for _, g in glowLetters do
		g.l.TextColor3 = accent
		local gr = g.l:FindFirstChildOfClass("UIGradient")
		if gr then gr:Destroy() end
		local st = g.l:FindFirstChildOfClass("UIStroke")
		if st then st:Destroy() end
	end

	-- the odds: huge on top of the screen. A small "CHANCE" caption, the counter, a glow copy and a burst copy
	local ODDS_Y = world and 0.105 or 0.09
	local oddsCaption = label(root, C, "CHANCE", { Position = UDim2.fromScale(0.5, 0.025), Size = UDim2.fromScale(0.4, 0.045), TextColor3 = rgb(200, 240, 255), TextTransparency = 1, ZIndex = 6 })
	stroke(oddsCaption, 2)
	local oddsGlow = label(root, C, "", { Position = UDim2.new(0.5, 0, ODDS_Y, 5), Size = UDim2.fromScale(0.96, 0.12), TextColor3 = rgb(60, 170, 255), TextTransparency = 1, ZIndex = 5 })
	local odds = label(root, C, "", { Position = UDim2.fromScale(0.5, ODDS_Y), Size = UDim2.fromScale(0.96, 0.12), TextColor3 = WHITE, TextTransparency = 1, ZIndex = 7 })
	local oddsGrad = make("UIGradient", odds, { Rotation = 20, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, rgb(110, 220, 255)),
		ColorSequenceKeypoint.new(0.45, rgb(110, 220, 255)), ColorSequenceKeypoint.new(0.5, WHITE), ColorSequenceKeypoint.new(0.55, rgb(110, 220, 255)),
		ColorSequenceKeypoint.new(1, rgb(170, 140, 255)) }) })
	stroke(odds, 6)
	local oddsScale = make("UIScale", odds, { Scale = 1 })
	local oddsGlowScale = make("UIScale", oddsGlow, { Scale = 1 })
	local oddsBurst = label(root, C, "", { Position = UDim2.fromScale(0.5, ODDS_Y), Size = UDim2.fromScale(0.96, 0.12), TextColor3 = rgb(200, 240, 255), TextTransparency = 1, ZIndex = 4 })
	local oddsBurstScale = make("UIScale", oddsBurst, { Scale = 1 })
	-- the income: big under the name, counts up, then pulses with a shine
	local incomeValue = C.ItemIncome(it)
	local INCOME_Y = world and 0.775 or 0.875
	local income = label(root, C, "", { Position = UDim2.fromScale(0.5, INCOME_Y), Size = UDim2.fromScale(0.8, world and 0.095 or 0.1), TextColor3 = WHITE, TextTransparency = 1, ZIndex = 6 })
	local incomeGrad = make("UIGradient", income, { Rotation = 90, Color = ColorSequence.new(rgb(190, 255, 170), rgb(60, 220, 110)) })
	stroke(income, 5)
	local incomeScale = make("UIScale", income, { Scale = 1 })
	local tap = label(root, C, "TAP TO CONTINUE", { Position = UDim2.fromScale(0.5, world and 0.925 or 0.955), Size = UDim2.fromScale(0.6, 0.05), TextTransparency = 1, ZIndex = 6 })
	stroke(tap, 3)
	-- explicit sizes from the screen height (fitted to the width): big, crisp, the same on every device
	local H = math.min(h, w * 0.62)
	local function px(l, size, sample)
		local n = math.max(4, utf8.len(sample or l.Text) or 4)
		local sz = math.floor(math.min(size, w * 0.94 / (n * 0.62)))
		l.TextScaled, l.TextSize = false, sz
		l.Size = UDim2.new(1, 0, 0, math.floor(sz * 1.3))
	end
	if variantLabel then px(variantLabel, H * 0.06) end
	px(rarityLabel, H * 0.11); px(flash, H * 0.11)
	px(oddsCaption, H * 0.04)
	local oddsSample = "1 IN " .. string.upper(C.Short(math.max(1, C.BallOdds(it))))
	for _, l in { odds, oddsGlow, oddsBurst } do px(l, H * 0.10, oddsSample) end
	px(income, H * 0.075, "+$" .. C.Short(incomeValue) .. "/S")
	px(tap, H * 0.04)
	-- the layout from the real line heights: the odds on top, the words stacked up from the bottom, the ball in the
	-- band that is left between them (nothing overlaps on any screen)
	local gap = math.max(3, H * 0.012)
	local function hl(l) return l.TextSize * 0.55 end
	local yCap = math.max(8, h * 0.02) + hl(oddsCaption)
	local yOdds = yCap + hl(oddsCaption) + gap * 0.5 + hl(odds)
	local yTap = h - math.max(10, h * 0.025) - hl(tap)
	local yInc = yTap - hl(tap) - gap - hl(income)
	local yName = yInc - hl(income) - gap - nameSize * 0.6
	local yRar = yName - nameSize * 0.6 - gap - hl(rarityLabel)
	local yVar = variantLabel and (yRar - hl(rarityLabel) - gap * 0.5 - hl(variantLabel)) or nil
	local bandTop = yOdds + hl(odds) + gap
	local bandBottom = (yVar and yVar - hl(variantLabel) or yRar - hl(rarityLabel)) - gap
	local ballPx = math.max(60, math.min(bandBottom - bandTop, w * 0.5))
	local yBall = (bandTop + bandBottom) / 2
	local BALL_K = ballPx / (h * 0.46) -- the halo was sized for a ball of 0.46 h
	oddsCaption.Position = UDim2.new(0.5, 0, 0, yCap)
	ODDS_Y, INCOME_Y = yOdds / h, yInc / h
	for _, l in { odds, oddsBurst } do l.Position = UDim2.new(0.5, 0, 0, yOdds) end
	oddsGlow.Position = UDim2.new(0.5, 0, 0, yOdds + 5)
	income.Position = UDim2.new(0.5, 0, 0, yInc)
	tap.Position = UDim2.new(0.5, 0, 0, yTap)
	nameRow.Position, glowRow.Position = UDim2.new(0.5, 0, 0, yName), UDim2.new(0.5, 0, 0, yName + 3)
	rarityLabel.Position, flash.Position = UDim2.new(0.5, 0, 0, yRar), UDim2.new(0.5, 0, 0, yRar)
	if variantLabel then variantLabel.Position = UDim2.new(0.5, 0, 0, yVar) end
	if haloRays then haloRays.Position = UDim2.new(0.5, 0, 0, yBall) end
	for _, g in halo or {} do g.f.Position = UDim2.new(0.5, 0, 0, yBall) end
	local stars = {}
	for i = 1, 16 do
		local st = label(root, C, "✦", { Size = UDim2.fromOffset(16 + (i % 4) * 8, 16 + (i % 4) * 8), TextColor3 = i % 2 == 0 and WHITE or accent:Lerp(WHITE, 0.35), TextTransparency = 1, ZIndex = 4 })
		stars[i] = { l = st, x = (i % 2 == 0) and (0.04 + (i % 6) * 0.03) or (0.96 - (i % 6) * 0.03), phase = i * 0.137, speed = 0.07 + (i % 4) * 0.025 }
	end
	-- the whole screen is the CONTINUE button
	local button = make("TextButton", root, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Selectable = true, ZIndex = 10 })

	-- viewport fallback when there is no world prize
	local cam = workspace.CurrentCamera
	local viewport, viewportCamera, shown, center, half
	if not world then
		viewport = make("ViewportFrame", gui, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, yBall), Size = UDim2.fromOffset(ballPx, ballPx), BackgroundTransparency = 1, ZIndex = 4, Ambient = rgb(205, 211, 224), LightColor = rgb(255, 234, 203), LightDirection = V(-0.55, -0.82, -1) })
		viewportCamera = make("Camera", viewport, { FieldOfView = 32 })
		viewport.CurrentCamera = viewportCamera
		pcall(function() shown = options.ballArt.Make(it, 1) end)
		if not shown then
			local model = make("Model", viewport, {})
			local ball = make("Part", model, { Size = Vector3.one, Color = variant.color or reward.body, Shape = Enum.PartType.Ball, Anchored = true })
			model.PrimaryPart = ball
			shown = model
		else
			shown.Parent = viewport
		end
		local bounds, size = shown:GetBoundingBox()
		center = shown:GetPivot():PointToObjectSpace(bounds.Position)
		half = size * 0.5
	end
	local worldPivot, worldRadius
	if world then
		local _, size = world:GetBoundingBox()
		worldPivot = world:GetPivot()
		worldRadius = math.max(size.X, size.Y, size.Z) * 0.5
	end
	-- 3D light rays fanning out behind the prize in the rarity colour (removed with the gui)
	local rays = {}
	if world then
		local rayFolder = Instance.new("Folder")
		rayFolder.Name = "PrizeRays"
		rayFolder.Parent = world.Parent or workspace
		gui.Destroying:Once(function() rayFolder:Destroy() end)
		for i = 1, 12 do
			local r = Instance.new("Part")
			r.Anchored, r.CanCollide, r.CanQuery, r.CanTouch, r.CastShadow = true, false, false, false, false
			r.Material, r.Color, r.Transparency = Enum.Material.Neon, i % 2 == 0 and accent or accent:Lerp(WHITE, 0.5), 1
			r.Size = V(0.15, 0.15, 1)
			r.Parent = rayFolder
			rays[i] = r
		end
	end
	local confetti, confettiFired = {}, false
	local fitted = 5
	if viewport then
		for i = 0, 12 do fitted = math.max(fitted, fitReward(half, CFrame.Angles(0.055, -0.62 + 1.24 * i / 12, 0), 1, math.tan(math.rad(16)) * 0.86)) end
	end

	local done = false
	local advance = button.Activated:Connect(function() done = true end)
	local accept = UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and (input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.KeypadEnter) then done = true end
	end)
	local previous = GuiService.SelectedObject
	if UserInputService:GetLastInputType().Name:match("^Gamepad") then GuiService.SelectedObject = button end
	gui.Destroying:Once(function()
		if GuiService.SelectedObject == button then GuiService.SelectedObject = (previous and previous.Parent) and previous or nil end
		accept:Disconnect()
		advance:Disconnect()
	end)
	local started = os.clock()
	local finalOdds = math.max(1, C.BallOdds(it))
	local startCam = cam.CFrame
	local startFov = cam.FieldOfView
	local function ease(x) x = math.clamp(x, 0, 1); return 1 - (1 - x) ^ 3 end
	local function back(x) x = math.clamp(x, 0, 1); local c = 2.2; return 1 + (c + 1) * (x - 1) ^ 3 + c * (x - 1) ^ 2 end
	while not done and not options.cancelled() and gui.Parent do
		local time = os.clock() - started
		local settle = ease(time / 0.8)
		if world and world.Parent then
			-- the prize turns in place; the camera eases into a slow close orbit, the ball sits in the upper half
			world:PivotTo(worldPivot * CFrame.Angles(0, time * 0.7, 0))
			local a = time * 0.22
			local dist = 2.9 + worldRadius * 2.9
			local target = worldPivot.Position
			local eye = target + V(math.sin(a) * dist, worldRadius * 0.5, math.cos(a) * dist)
			cam.CFrame = startCam:Lerp(CFrame.lookAt(eye, target - V(0, worldRadius * 0.55, 0)), settle)
			cam.FieldOfView = startFov + (46 - startFov) * settle
		elseif viewport then
			shown:PivotTo(CFrame.Angles(0.055, time * 0.9, 0) * CFrame.new(-center))
			local pop = back(time / 0.5)
			viewportCamera.CFrame = CFrame.new(0, 0.04 * math.sin(time * 2) * fitted, fitted / math.max(0.05, pop))
			viewport.ImageTransparency = 1 - ease(time / 0.25)
		end
		local fade = ease(time / 0.5)
		dim.BackgroundTransparency = 1 - DIM * fade
		if haloRays then
			haloRays.Rotation = time * 12
			for _, ray in haloRays:GetChildren() do ray.BackgroundTransparency = 1 - 0.32 * fade * (0.8 + 0.2 * math.sin(time * 2)) end
			for k, g in halo do
				local pulse = 1 + 0.04 * math.sin(time * 3 + k)
				local d = h * BALL_K * (0.36 + 0.13 * (3 - k)) * pulse * (0.4 + 0.6 * back(time / 0.5))
				g.f.Size = UDim2.fromOffset(d, d)
				g.f.BackgroundTransparency = 1 - (1 - g.t) * fade
			end
		end
		-- variant + rarity: pop in with an overshoot and a flash behind
		if variantLabel then
			variantLabel.TextTransparency = 1 - ease((time - 0.05) / 0.3)
			variantLabel.Rotation = math.sin(time * 3) * 4
		end
		local r = back((time - 0.15) / 0.45)
		rarityScale.Scale = math.max(0.01, r)
		rarityLabel.TextTransparency = 1 - ease((time - 0.15) / 0.2)
		rarityLabel:FindFirstChildOfClass("UIStroke").Transparency = rarityLabel.TextTransparency
		rarityGrad.Offset = Vector2.new(math.sin(time * 1.4) * 0.6, 0)
		local f = math.clamp((time - 0.3) / 0.6, 0, 1)
		flash.TextTransparency = f > 0 and (0.2 + 0.8 * f) or 1
		flashScale.Scale = 1 + 0.6 * f
		-- the name: letters drop in one after another with a bounce, then a gentle wave
		for i, L in nameLetters do
			if not L.blank then
				local t0 = 0.45 + i * 0.04
				local k = back((time - t0) / 0.35)
				local wave = math.sin(time * 3 - i * 0.45) * nameSize * 0.06 * ease((time - t0 - 0.4) / 0.5)
				L.l.Position = UDim2.new(0.5, 0, 0.5, (1 - k) * -nameSize * 1.4 + wave)
				L.l.TextTransparency = 1 - ease((time - t0) / 0.15)
				L.l:FindFirstChildOfClass("UIStroke").Transparency = L.l.TextTransparency
				local G = glowLetters[i]
				G.l.Position = L.l.Position + UDim2.fromOffset(0, 4)
				G.l.TextTransparency = 1 - 0.55 * (1 - L.l.TextTransparency) * (0.7 + 0.3 * math.sin(time * 4 + i))
			end
		end
		-- the odds on top: drop in at 1 IN 1, count smoothly up to the real odds (fast, then slowing on the last
		-- digits), each new value punches the scale; at the end a burst copy flies out and the shine sweeps
		local o0, OD = 0.1, 2.6
		local drop = back((time - o0) / 0.4)
		odds.Position = UDim2.new(0.5, 0, 0, yOdds + (1 - drop) * -h * 0.15)
		odds.TextTransparency = 1 - ease((time - o0) / 0.2)
		odds:FindFirstChildOfClass("UIStroke").Transparency = odds.TextTransparency
		oddsCaption.TextTransparency = 1 - 0.85 * ease((time - o0 - 0.2) / 0.3)
		oddsCaption:FindFirstChildOfClass("UIStroke").Transparency = oddsCaption.TextTransparency
		local ct = math.clamp((time - o0 - 0.25) / OD, 0, 1)
		local ce = 1 - (1 - ct) ^ 3
		local shownOdds = ct >= 1 and finalOdds or math.max(1, finalOdds ^ ce)
		local value = "1 IN " .. (shownOdds < 1e6 and grouped(C.FullNumber(shownOdds)) or string.upper(C.Short(shownOdds)))
		if odds.Text ~= value then
			odds.Text, oddsGlow.Text, oddsBurst.Text = value, value, value
			if ct < 1 then oddsScale.Scale = 1.06 end
		end
		local finished = time - o0 - 0.25 - OD
		if finished >= 0 and not confettiFired then -- the counter lands: confetti bursts from the number
			confettiFired = true
			local cols = { accent, WHITE, rgb(255, 214, 110), rgb(140, 225, 255), rgb(255, 120, 230) }
			for i = 1, 46 do
				local c = make("Frame", root, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(7 + i % 5 * 2, 4 + i % 3 * 3),
					BackgroundColor3 = cols[i % #cols + 1], BorderSizePixel = 0, ZIndex = 8, Position = UDim2.fromScale(0.5, ODDS_Y) })
				local a = math.random() * math.pi * 2
				local sp = 300 + math.random() * 700
				confetti[i] = { f = c, x = w * 0.5, y = h * ODDS_Y, vx = math.cos(a) * sp, vy = math.sin(a) * sp * 0.6 - 250, r = math.random() * 360, vr = (math.random() - 0.5) * 900, t0 = time }
			end
		end
		for _, cf in confetti do
			local dt = 1 / 60
			cf.vy += 1400 * dt
			cf.vx *= 0.985
			cf.x += cf.vx * dt
			cf.y += cf.vy * dt
			cf.r += cf.vr * dt
			cf.f.Position = UDim2.fromOffset(cf.x, cf.y)
			cf.f.Rotation = cf.r
			cf.f.BackgroundTransparency = math.clamp((time - cf.t0 - 1.2) / 0.8, 0, 1)
		end
		if world and world.Parent then
			local base = worldPivot.Position
			local vis = ease((time - 0.2) / 0.8)
			for i, r in rays do
				local a = (i / #rays) * math.pi * 2 + time * 0.25
				local len = (worldRadius * 6 + 4) * (0.8 + 0.2 * math.sin(time * 2 + i))
				local away = (base - cam.CFrame.Position).Unit
				local right = away:Cross(V(0, 1, 0)).Unit
				local up = right:Cross(away).Unit
				local d = right * math.cos(a) + up * math.sin(a)
				local c = base + away * (worldRadius * 1.5) + d * (worldRadius * 0.8 + len / 2)
				r.Size = V(0.12 + worldRadius * 0.12, 0.12 + worldRadius * 0.12, len)
				r.CFrame = CFrame.lookAt(c, c + d)
				r.Transparency = 1 - 0.55 * vis
			end
		end
		if finished >= 0 then
			local b = math.clamp(finished / 0.6, 0, 1)
			oddsScale.Scale = 1 + 0.35 * math.sin(math.min(1, finished / 0.35) * math.pi) * (1 - b) + 0.03 * math.sin(time * 3)
			oddsBurstScale.Scale = 1 + 0.9 * ease(b)
			oddsBurst.TextTransparency = 0.1 + 0.9 * b
		else
			oddsScale.Scale = 1 + (oddsScale.Scale - 1) * 0.8
		end
		oddsGrad.Offset = Vector2.new(((time * 0.6) % 2) - 1, 0)
		oddsGlowScale.Scale = oddsScale.Scale * (1.03 + 0.02 * math.sin(time * 5))
		oddsGlow.TextTransparency = 1 - 0.5 * (1 - odds.TextTransparency) * (0.7 + 0.3 * math.sin(time * 4))
		-- the income under the name: rises in, counts up, then a steady heartbeat pulse
		local s0 = 0.45 + #nameLetters * 0.04 + 0.15
		local rise = back((time - s0) / 0.4)
		income.Position = UDim2.new(0.5, 0, 0, yInc + (1 - rise) * h * 0.06)
		income.TextTransparency = 1 - ease((time - s0) / 0.25)
		income:FindFirstChildOfClass("UIStroke").Transparency = income.TextTransparency
		local it2 = math.clamp((time - s0) / 1.2, 0, 1)
		local shownIncome = it2 >= 1 and incomeValue or incomeValue * (1 - (1 - it2) ^ 3)
		local itext = "+$" .. C.Short(shownIncome) .. "/S"
		if income.Text ~= itext then income.Text = itext end
		local beat = (time * 1.6) % 1
		incomeScale.Scale = (it2 >= 1 and 1 + 0.08 * math.exp(-beat * 7) or 1) * (0.6 + 0.4 * rise)
		incomeGrad.Offset = Vector2.new(0, 0.15 * math.sin(time * 2.5))
		tap.TextTransparency = time < s0 + 0.8 and 1 or (0.15 + 0.55 * (0.5 + 0.5 * math.sin(time * 4)))
		tap:FindFirstChildOfClass("UIStroke").Transparency = tap.TextTransparency
		for _, st in stars do
			local y = 1.05 - ((time * st.speed + st.phase) % 1.1)
			st.l.Position = UDim2.fromScale(st.x + 0.01 * math.sin(time * 2 + st.phase * 9), y)
			st.l.TextTransparency = 0.2 + 0.6 * (0.5 + 0.5 * math.sin(time * 3 + st.phase * 20))
		end
		options.renderStep:Wait()
	end
	if done and not options.cancelled() and gui.Parent and options.transition then
		for _, st in stars do st.l.Visible = false end
		flash.Visible, oddsGlow.Visible, oddsBurst.Visible = false, false, false
		options.transition(gui, root, flash, viewport, accent)
	end
	if gui.Parent then gui:Destroy() end
end

return Showcase
