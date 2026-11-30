-- The result card after a ball drop. The prize stays in the 3D reveal scene (neon, skybox, light) and turns slowly
-- while the camera circles it; a glass card at the bottom shows rarity, name, odds and income. Without a world prize
-- (e.g. the scene failed) the ball is shown in a ViewportFrame instead.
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
local function corner(o, r) make("UICorner", o, { CornerRadius = r or UDim.new(1, 0) }) end
local function buildCard(gui, C, it, accent, rarityName, variantName)
	local deep = rgb(34, 16, 58)
	local holder = make("Frame", gui, { Name = "CardHolder", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.975, 0), BackgroundTransparency = 1, ZIndex = 3 })
	local scale = make("UIScale", holder, { Scale = 0.82 })
	-- sunburst: 16 tapered rays turning around the top centre of the card (the card hides their lower half)
	local burst = make("Frame", holder, { Name = "Burst", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.12), Size = UDim2.fromScale(1.5, 1.5),
		SizeConstraint = Enum.SizeConstraint.RelativeXX, BackgroundTransparency = 1, ZIndex = 1 })
	local rays = {}
	for i = 1, 16 do
		local spoke = make("Frame", burst, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(i % 2 == 0 and 0.05 or 0.08, 1),
			BackgroundTransparency = 1, Rotation = i * 22.5, ZIndex = 1 })
		local ray = make("Frame", spoke, { Size = UDim2.fromScale(1, 0.5), BackgroundColor3 = i % 2 == 0 and WHITE or accent, BorderSizePixel = 0, ZIndex = 1 })
		make("UIGradient", ray, { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.75, 0.55), NumberSequenceKeypoint.new(1, 0.25) }) })
		rays[i] = spoke
	end
	local glow = make("Frame", burst, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.45, 0.45), BackgroundColor3 = accent:Lerp(WHITE, 0.4),
		BackgroundTransparency = 0.5, BorderSizePixel = 0, ZIndex = 2 })
	corner(glow)
	make("UIGradient", glow, { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }), Rotation = 90 })
	-- outer glow ring + body
	local halo = make("Frame", holder, { Name = "Halo", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 22, 1, 22),
		BackgroundColor3 = accent, BackgroundTransparency = 0.7, BorderSizePixel = 0, ZIndex = 3 })
	corner(halo, UDim.new(0, 40))
	local card = make("Frame", holder, { Name = "Card", Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 0.04, BorderSizePixel = 0, ClipsDescendants = true, ZIndex = 4 })
	corner(card, UDim.new(0, 30))
	local bodyGrad = make("UIGradient", card, { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, accent:Lerp(deep, 0.45)), ColorSequenceKeypoint.new(0.5, deep), ColorSequenceKeypoint.new(1, rgb(12, 8, 22)) }) })
	local border = make("UIStroke", card, { Thickness = 3.5, Color = WHITE, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	local borderGrad = make("UIGradient", border, { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, accent), ColorSequenceKeypoint.new(0.35, WHITE), ColorSequenceKeypoint.new(0.65, accent:Lerp(rgb(255, 220, 120), 0.5)), ColorSequenceKeypoint.new(1, accent) }) })
	local gloss = make("Frame", card, { Size = UDim2.new(1, -24, 0.22, 0), Position = UDim2.fromOffset(12, 6), BackgroundColor3 = WHITE, BackgroundTransparency = 0.88, BorderSizePixel = 0, ZIndex = 5 })
	corner(gloss, UDim.new(0, 22))
	make("UIGradient", gloss, { Rotation = 90, Transparency = NumberSequence.new(0.2, 1) })
	local sweep = make("Frame", card, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(-0.3, 0.5), Size = UDim2.new(0, 60, 3, 0), Rotation = 22,
		BackgroundColor3 = WHITE, BackgroundTransparency = 0.7, BorderSizePixel = 0, ZIndex = 9 })
	make("UIGradient", sweep, { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }) })
	-- rarity ribbon with stars (and a variant tag)
	local ribbon = make("Frame", holder, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.02), Size = UDim2.fromScale(0.58, 0.2),
		BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 7 })
	corner(ribbon)
	local ribbonGrad = make("UIGradient", ribbon, { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, accent:Lerp(rgb(40, 20, 60), 0.2)), ColorSequenceKeypoint.new(0.5, accent:Lerp(WHITE, 0.45)), ColorSequenceKeypoint.new(1, accent:Lerp(rgb(40, 20, 60), 0.2)) }) })
	make("UIStroke", ribbon, { Thickness = 2.5, Color = rgb(20, 12, 30), ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	for _, x in { 0.08, 0.92 } do label(ribbon, C, "★", { Position = UDim2.fromScale(x, 0.5), Size = UDim2.fromScale(0.14, 0.9), TextColor3 = rgb(255, 245, 190), ZIndex = 8 }) end
	local rl = label(ribbon, C, string.upper(rarityName), { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.66, 0.66), TextColor3 = WHITE, ZIndex = 8 })
	make("UIStroke", rl, { Thickness = 2, Color = rgb(20, 12, 30) })
	if variantName then
		local tag = make("Frame", holder, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0.8, 0.02), Size = UDim2.fromScale(0.17, 0.13),
			BackgroundColor3 = rgb(255, 90, 200), BorderSizePixel = 0, Rotation = 6, ZIndex = 8 })
		corner(tag)
		make("UIGradient", tag, { Color = ColorSequence.new(rgb(255, 120, 220), rgb(140, 90, 255)) })
		make("UIStroke", tag, { Thickness = 2, Color = rgb(20, 12, 30), ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
		local vl = label(tag, C, string.upper(variantName), { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.85, 0.7), ZIndex = 9 })
		make("UIStroke", vl, { Thickness = 1.5, Color = rgb(20, 12, 30) })
	end
	-- title with a soft glow copy behind it
	local nameGlow = label(card, C, C.DesignName(it), { Position = UDim2.fromScale(0.5, 0.33), Size = UDim2.fromScale(0.92, 0.34), TextColor3 = accent, TextTransparency = 0.55, ZIndex = 5 })
	make("UITextSizeConstraint", nameGlow, { MaxTextSize = 64 })
	local name = label(card, C, C.DesignName(it), { Position = UDim2.fromScale(0.5, 0.32), Size = UDim2.fromScale(0.9, 0.32), ZIndex = 6 })
	make("UIGradient", name, { Rotation = 90, Color = ColorSequence.new(WHITE, accent:Lerp(rgb(255, 230, 150), 0.5)) })
	make("UIStroke", name, { Thickness = 3, Color = rgb(14, 8, 24) })
	make("UITextSizeConstraint", name, { MaxTextSize = 62 })
	-- stat pills with a round icon disc
	local function pill(x, caption, color, icon)
		local p = make("Frame", card, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, 0.6), Size = UDim2.fromScale(0.43, 0.2),
			BackgroundColor3 = color, BackgroundTransparency = 0.82, BorderSizePixel = 0, ZIndex = 5 })
		corner(p)
		make("UIStroke", p, { Thickness = 2, Color = color, Transparency = 0.15, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
		local disc = make("Frame", p, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.11, 0.5), Size = UDim2.fromScale(0.8, 0.8),
			SizeConstraint = Enum.SizeConstraint.RelativeYY, BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = 6 })
		corner(disc)
		make("UIStroke", disc, { Thickness = 2, Color = rgb(14, 8, 24), ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
		label(disc, C, icon, { Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromScale(0.75, 0.75), TextColor3 = rgb(20, 12, 30), ZIndex = 7 })
		label(p, C, caption, { Position = UDim2.fromScale(0.34, 0.5), Size = UDim2.fromScale(0.22, 0.42), TextColor3 = color, ZIndex = 6 })
		local v = label(p, C, "", { Position = UDim2.fromScale(0.72, 0.5), Size = UDim2.fromScale(0.52, 0.62), ZIndex = 6 })
		make("UIStroke", v, { Thickness = 1.8, Color = rgb(14, 8, 24) })
		return v
	end
	local odds = pill(0.265, "ODDS", rgb(130, 215, 255), "%")
	local income = pill(0.735, "INCOME", rgb(130, 255, 160), "$")
	income.Text = "$" .. C.Short(C.ItemIncome(it)) .. "/s"
	-- CONTINUE: gradient pill, pulsing glow ring, shine
	local ring = make("Frame", card, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.85), Size = UDim2.fromScale(0.54, 0.25),
		BackgroundColor3 = accent:Lerp(WHITE, 0.3), BackgroundTransparency = 0.6, BorderSizePixel = 0, ZIndex = 5 })
	corner(ring)
	local button = make("TextButton", card, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.85), Size = UDim2.fromScale(0.5, 0.21),
		BackgroundColor3 = WHITE, BorderSizePixel = 0, Text = "", AutoButtonColor = true, Selectable = true, ClipsDescendants = true, ZIndex = 6 })
	corner(button)
	make("UIGradient", button, { Rotation = 90, Color = ColorSequence.new(rgb(255, 240, 170), accent:Lerp(rgb(255, 170, 50), 0.4)) })
	make("UIStroke", button, { Thickness = 3, Color = rgb(20, 12, 30), ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	label(button, C, "CONTINUE", { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.8, 0.62), TextColor3 = rgb(25, 14, 35), ZIndex = 8 })
	local shine = make("Frame", button, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(-0.3, 0.5), Size = UDim2.new(0, 22, 2, 0), Rotation = 20,
		BackgroundColor3 = WHITE, BackgroundTransparency = 0.4, BorderSizePixel = 0, ZIndex = 7 })
	make("UIGradient", shine, { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }) })
	TweenService:Create(shine, TweenInfo.new(1.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, false, 0.9), { Position = UDim2.fromScale(1.3, 0.5) }):Play()
	-- sparkles running round the card edge + stars rising up the screen edges
	local sparks = {}
	for i = 1, 12 do
		local sp = make("Frame", holder, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(7, 7), Rotation = 45, BorderSizePixel = 0,
			BackgroundColor3 = i % 3 == 0 and WHITE or accent:Lerp(WHITE, 0.3), BackgroundTransparency = 1, ZIndex = 9 })
		corner(sp, UDim.new(0, 2))
		sparks[i] = sp
	end
	local stars = {}
	for i = 1, 14 do
		local st = label(gui, C, "✦", { Size = UDim2.fromOffset(18 + (i % 3) * 8, 18 + (i % 3) * 8), TextColor3 = i % 2 == 0 and WHITE or accent:Lerp(WHITE, 0.4), ZIndex = 2 })
		stars[i] = { l = st, x = (i % 2 == 0) and (0.03 + (i % 5) * 0.025) or (0.97 - (i % 5) * 0.025), phase = i * 0.137, speed = 0.08 + (i % 4) * 0.02 }
	end
	return { holder = holder, card = card, scale = scale, halo = halo, borderGrad = borderGrad, bodyGrad = bodyGrad, ribbonGrad = ribbonGrad,
		odds = odds, button = button, sparks = sparks, stars = stars, rays = rays, burst = burst, glow = glow, sweep = sweep, ring = ring }
end

local function perimeter(t) -- a point on the edge of a rounded rectangle (0..1 around)
	t = t % 1
	if t < 0.35 then return t / 0.35, 0 end
	if t < 0.5 then return 1, (t - 0.35) / 0.15 end
	if t < 0.85 then return 1 - (t - 0.5) / 0.35, 1 end
	return 0, 1 - (t - 0.85) / 0.15
end

function Showcase.Show(options)
	local C, it = options.config, options.item
	local reward = C.Balls[it.id]
	local rarity = C.Rarities[reward.rarity]
	local variant = C.Variants[it.v or 1]
	local accent = rarity[2]:Lerp(rgb(255, 207, 132), 0.3)
	local gui = make("ScreenGui", options.playerGui, {
		Name = "RewardShowcase", ResetOnSpawn = false, DisplayOrder = 11,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	options.onGui(gui)
	local ui = buildCard(gui, C, it, accent, rarity[1], variant.name ~= "Normal" and variant.name or nil)

	local world = options.worldPrize
	local cam = workspace.CurrentCamera
	local viewport, viewportCamera, shown, center, half
	if not world then
		viewport = make("ViewportFrame", gui, { AnchorPoint = Vector2.new(0.5, 0), BackgroundTransparency = 1, ZIndex = 2,
			Ambient = rgb(205, 211, 224), LightColor = rgb(255, 234, 203), LightDirection = V(-0.55, -0.82, -1) })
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

	local fittedDistance = 5
	local function layout()
		local pixels = gui.AbsoluteSize
		local w, h = math.max(pixels.X, 1), math.max(pixels.Y, 1)
		local cardH = math.clamp(h * 0.38, 170, 260)
		local cardW = math.min(w * 0.94, cardH * 2.7)
		ui.holder.Size = UDim2.fromOffset(cardW, cardH)
		if viewport then
			local top = math.floor(h * 0.02)
			local viewH = math.max(1, h * 0.95 - cardH - top)
			local viewW = math.min(w * 0.96, viewH * 1.5)
			viewport.Position = UDim2.new(0.5, 0, 0, top)
			viewport.Size = UDim2.fromOffset(viewW, viewH)
			local aspect = math.max(0.08, viewW / viewH)
			fittedDistance = 0
			for i = 0, 12 do
				fittedDistance = math.max(fittedDistance, fitReward(half, CFrame.Angles(0.055, -0.62 + 1.24 * i / 12, 0), aspect, math.tan(math.rad(16)) * 0.91))
			end
		end
	end
	layout()
	local resize = gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	-- entrance: the card springs up
	ui.holder.Position = UDim2.new(0.5, 0, 1.25, 0)
	tween(ui.holder, 0.55, { Position = UDim2.new(0.5, 0, 0.975, 0) }, Enum.EasingStyle.Back)
	tween(ui.scale, 0.55, { Scale = 1 }, Enum.EasingStyle.Back)

	local done = false
	local advance = ui.button.Activated:Connect(function() done = true end)
	local accept = UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and (input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.KeypadEnter) then done = true end
	end)
	local previous = GuiService.SelectedObject
	if UserInputService:GetLastInputType().Name:match("^Gamepad") then GuiService.SelectedObject = ui.button end
	gui.Destroying:Once(function()
		if GuiService.SelectedObject == ui.button then GuiService.SelectedObject = (previous and previous.Parent) and previous or nil end
		accept:Disconnect()
		advance:Disconnect()
		resize:Disconnect()
	end)
	local started = os.clock()
	local finalOdds = math.max(1, C.BallOdds(it))
	local startCam = cam.CFrame
	local startFov = cam.FieldOfView
	while not done and not options.cancelled() and gui.Parent do
		local time = os.clock() - started
		local settle = 1 - (1 - math.clamp(time / 0.8, 0, 1)) ^ 3
		if world and world.Parent then
			-- the prize turns in place; the camera eases into a slow close orbit, the ball sits above the card
			world:PivotTo(worldPivot * CFrame.Angles(0, time * 0.7, 0))
			local a = time * 0.22
			local dist = 2.9 + worldRadius * 2.6
			local target = worldPivot.Position
			local eye = target + V(math.sin(a) * dist, worldRadius * 0.55, math.cos(a) * dist)
			local look = CFrame.lookAt(eye, target - V(0, worldRadius * 0.75, 0))
			cam.CFrame = startCam:Lerp(look, settle)
			cam.FieldOfView = startFov + (44 - startFov) * settle
		elseif viewport then
			local rotation = CFrame.Angles(0.055, math.sin(time * 0.55) * 0.52 - 0.23 * (1 - settle), 0)
			shown:PivotTo(rotation * CFrame.new(-center))
			viewportCamera.CFrame = CFrame.new(0, 0, fittedDistance * (1 + 0.27 * (1 - settle)))
		end
		ui.borderGrad.Rotation = (time * 90) % 360
		ui.halo.BackgroundTransparency = 0.66 + 0.16 * math.sin(time * 3)
		ui.bodyGrad.Offset = Vector2.new(0, 0.08 * math.sin(time * 0.9))
		ui.ribbonGrad.Offset = Vector2.new(math.sin(time * 1.6) * 0.35, 0)
		local spin = time * 14 + 120 * (1 - settle)
		for i, r in ui.rays do r.Rotation = i * 22.5 + spin end
		ui.glow.BackgroundTransparency = 0.45 + 0.2 * math.sin(time * 2.4)
		ui.burst.Size = UDim2.fromScale(1.5 * settle, 1.5 * settle)
		local sw = (time % 2.6) / 2.6
		ui.sweep.Position = UDim2.fromScale(-0.3 + 1.6 * sw, 0.5)
		ui.ring.Size = UDim2.fromScale(0.52 + 0.04 * (0.5 + 0.5 * math.sin(time * 4)), 0.23 + 0.04 * (0.5 + 0.5 * math.sin(time * 4)))
		ui.ring.BackgroundTransparency = 0.45 + 0.4 * (0.5 + 0.5 * math.sin(time * 4))
		for _, st in ui.stars do
			local y = 1.05 - ((time * st.speed + st.phase) % 1.1)
			st.l.Position = UDim2.fromScale(st.x + 0.01 * math.sin(time * 2 + st.phase * 9), y)
			st.l.TextTransparency = 0.2 + 0.6 * (0.5 + 0.5 * math.sin(time * 3 + st.phase * 20))
		end
		for i, s in ui.sparks do
			local px, py = perimeter(time * 0.12 + i / #ui.sparks)
			s.Position = UDim2.fromScale(px, py)
			s.BackgroundTransparency = 0.15 + 0.6 * (0.5 + 0.5 * math.sin(time * 4 + i))
		end
		local t = math.clamp(time / 0.92, 0, 1)
		local shownOdds = t >= 1 and finalOdds or finalOdds ^ (1 - (1 - t) ^ 2)
		local value = "1 in " .. C.FullNumber(shownOdds)
		if ui.odds.Text ~= value then ui.odds.Text = value end
		options.renderStep:Wait()
	end
	if done and not options.cancelled() and gui.Parent and options.transition then
		for _, sp in ui.sparks do sp.Visible = false end
		for _, st in ui.stars do st.l.Visible = false end
		ui.halo.Visible = false
		ui.burst.Visible = false
		options.transition(gui, ui.card, ui.halo, viewport, accent)
	end
	if gui.Parent then gui:Destroy() end
end

return Showcase
