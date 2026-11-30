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

-- glass card: glow halo, animated rarity border, chip, gradient name, two stat pills, shiny CONTINUE
local function buildCard(gui, C, it, accent, rarityName)
	local holder = make("Frame", gui, { Name = "CardHolder", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.975, 0), BackgroundTransparency = 1, ZIndex = 3 })
	local scale = make("UIScale", holder, { Scale = 0.82 })
	local halo = make("Frame", holder, { Name = "Halo", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 26, 1, 26),
		BackgroundColor3 = accent, BackgroundTransparency = 0.78, BorderSizePixel = 0, ZIndex = 3 })
	make("UICorner", halo, { CornerRadius = UDim.new(0, 40) })
	local card = make("Frame", holder, { Name = "Card", Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 0.06, BorderSizePixel = 0, ZIndex = 4 })
	make("UICorner", card, { CornerRadius = UDim.new(0, 28) })
	make("UIGradient", card, { Rotation = 90, Color = ColorSequence.new(accent:Lerp(rgb(24, 18, 40), 0.72), rgb(12, 10, 22)) })
	local border = make("UIStroke", card, { Thickness = 3, Color = WHITE, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Transparency = 0.05 })
	local borderGrad = make("UIGradient", border, { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, accent), ColorSequenceKeypoint.new(0.5, WHITE), ColorSequenceKeypoint.new(1, accent) }) })
	-- top chip
	local chip = make("Frame", card, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromScale(0.46, 0.2),
		BackgroundColor3 = accent, BorderSizePixel = 0, ZIndex = 6 })
	make("UICorner", chip, { CornerRadius = UDim.new(1, 0) })
	make("UIStroke", chip, { Thickness = 2, Color = rgb(20, 14, 30), ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	make("UIGradient", chip, { Rotation = 90, Color = ColorSequence.new(WHITE, rgb(210, 210, 210)) })
	label(card, C, string.upper(rarityName), { Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromScale(0.42, 0.13), TextColor3 = rgb(25, 18, 35), ZIndex = 7 })
	-- name
	local name = label(card, C, C.DesignName(it), { Position = UDim2.fromScale(0.5, 0.33), Size = UDim2.fromScale(0.9, 0.26), ZIndex = 6 })
	make("UIGradient", name, { Rotation = 90, Color = ColorSequence.new(WHITE, accent:Lerp(WHITE, 0.45)) })
	make("UIStroke", name, { Thickness = 2.5, Color = rgb(14, 10, 24) })
	make("UITextSizeConstraint", name, { MaxTextSize = 46 })
	-- stat pills
	local function pill(x, caption, color)
		local p = make("Frame", card, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, 0.585), Size = UDim2.fromScale(0.42, 0.19),
			BackgroundColor3 = WHITE, BackgroundTransparency = 0.88, BorderSizePixel = 0, ZIndex = 5 })
		make("UICorner", p, { CornerRadius = UDim.new(1, 0) })
		make("UIStroke", p, { Thickness = 1.5, Color = color, Transparency = 0.35, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
		label(p, C, caption, { Position = UDim2.fromScale(0.2, 0.5), Size = UDim2.fromScale(0.3, 0.5), TextColor3 = color, ZIndex = 6 })
		local v = label(p, C, "", { Position = UDim2.fromScale(0.64, 0.5), Size = UDim2.fromScale(0.62, 0.62), ZIndex = 6 })
		make("UIStroke", v, { Thickness = 1.5, Color = rgb(14, 10, 24) })
		return v
	end
	local odds = pill(0.27, "ODDS", rgb(140, 220, 255))
	local income = pill(0.73, "INCOME", rgb(140, 255, 160))
	income.Text = "$" .. C.Short(C.ItemIncome(it)) .. "/s"
	-- continue button with a shine sweep
	local button = make("TextButton", card, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.84), Size = UDim2.fromScale(0.5, 0.21),
		BackgroundColor3 = WHITE, BorderSizePixel = 0, Text = "", AutoButtonColor = true, Selectable = true, ClipsDescendants = true, ZIndex = 6 })
	make("UICorner", button, { CornerRadius = UDim.new(1, 0) })
	make("UIGradient", button, { Rotation = 90, Color = ColorSequence.new(accent:Lerp(WHITE, 0.55), accent:Lerp(rgb(255, 190, 80), 0.25)) })
	make("UIStroke", button, { Thickness = 2.5, Color = rgb(20, 14, 30), ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	label(button, C, "CONTINUE", { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.8, 0.62), TextColor3 = rgb(25, 18, 35), ZIndex = 8 })
	local shine = make("Frame", button, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(-0.3, 0.5), Size = UDim2.new(0, 22, 2, 0), Rotation = 20,
		BackgroundColor3 = WHITE, BackgroundTransparency = 0.45, BorderSizePixel = 0, ZIndex = 7 })
	make("UIGradient", shine, { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }) })
	TweenService:Create(shine, TweenInfo.new(1.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, false, 0.9), { Position = UDim2.fromScale(1.3, 0.5) }):Play()
	-- sparkles running round the card edge
	local sparks = {}
	for i = 1, 10 do
		local s = make("Frame", holder, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(6, 6), Rotation = 45, BorderSizePixel = 0,
			BackgroundColor3 = i % 3 == 0 and WHITE or accent, BackgroundTransparency = 1, ZIndex = 9 })
		make("UICorner", s, { CornerRadius = UDim.new(0, 2) })
		sparks[i] = s
	end
	return { holder = holder, card = card, scale = scale, halo = halo, borderGrad = borderGrad, odds = odds, button = button, sparks = sparks }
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
	local tag = variant.name == "Normal" and rarity[1] or variant.name .. "  •  " .. rarity[1]
	local ui = buildCard(gui, C, it, accent, tag)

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
		local cardH = math.clamp(h * 0.3, 140, 230)
		local cardW = math.min(w * 0.92, cardH * 2.9)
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
		ui.halo.BackgroundTransparency = 0.74 + 0.12 * math.sin(time * 3)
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
		for _, s in ui.sparks do s.Visible = false end
		ui.halo.Visible = false
		options.transition(gui, ui.card, ui.halo, viewport, accent)
	end
	if gui.Parent then gui:Destroy() end
end

return Showcase
