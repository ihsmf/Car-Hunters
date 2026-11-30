-- The result after a ball drop: the prize stays in the 3D reveal scene (neon, skybox, light) and turns slowly while the
-- camera circles it. Below it: giant animated words only - no panels, frames or backgrounds - the variant, the rarity
-- (pops in with a flash), the ball's name (letter by letter, then a gentle wave), odds and income, TAP TO CONTINUE.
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
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	options.onGui(gui)
	local h = math.max(320, gui.AbsoluteSize.Y)
	local w = math.max(320, gui.AbsoluteSize.X)
	local root = make("Frame", gui, { Name = "Words", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3 })

	-- variant (if any), rarity, name, stats, tap prompt: from the middle of the screen downwards
	local variantLabel
	if variant.name ~= "Normal" then
		variantLabel = label(root, C, string.upper(variant.name), { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.5, 0.06), ZIndex = 5, TextTransparency = 1 })
		make("UIGradient", variantLabel, { Color = ColorSequence.new(rgb(255, 120, 230), rgb(150, 110, 255)) })
		stroke(variantLabel, 3)
	end
	local rarityLabel = label(root, C, string.upper(rarity[1]), { Position = UDim2.fromScale(0.5, 0.6), Size = UDim2.fromScale(0.95, 0.13), ZIndex = 6, TextTransparency = 1 })
	local rarityGrad = make("UIGradient", rarityLabel, { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, accent), ColorSequenceKeypoint.new(0.5, WHITE), ColorSequenceKeypoint.new(1, accent) }) })
	stroke(rarityLabel, 5)
	local rarityScale = make("UIScale", rarityLabel, { Scale = 0.2 })
	local flash = label(root, C, string.upper(rarity[1]), { Position = UDim2.fromScale(0.5, 0.6), Size = UDim2.fromScale(0.95, 0.13), TextColor3 = accent:Lerp(WHITE, 0.5), TextTransparency = 1, ZIndex = 5 })
	local flashScale = make("UIScale", flash, { Scale = 1 })

	local nameSize = math.floor(math.min(h * 0.085, w * 0.92 / math.max(6, #C.DesignName(it) * 0.62)))
	local nameRow, nameLetters = letters(root, C, string.upper(C.DesignName(it)), nameSize, 7)
	nameRow.Position = UDim2.fromScale(0.5, 0.72)
	local glowRow, glowLetters = letters(root, C, string.upper(C.DesignName(it)), nameSize, 6)
	glowRow.Position = UDim2.new(0.5, 0, 0.72, 3)
	for _, g in glowLetters do
		g.l.TextColor3 = accent
		local gr = g.l:FindFirstChildOfClass("UIGradient")
		if gr then gr:Destroy() end
		local st = g.l:FindFirstChildOfClass("UIStroke")
		if st then st:Destroy() end
	end

	local odds = label(root, C, "", { Position = UDim2.fromScale(0.3, 0.82), Size = UDim2.fromScale(0.42, 0.07), TextColor3 = rgb(140, 225, 255), TextTransparency = 1, ZIndex = 6 })
	stroke(odds, 4)
	local income = label(root, C, "$" .. C.Short(C.ItemIncome(it)) .. "/S", { Position = UDim2.fromScale(0.72, 0.82), Size = UDim2.fromScale(0.38, 0.07), TextColor3 = rgb(140, 255, 160), TextTransparency = 1, ZIndex = 6 })
	stroke(income, 4)
	local incomeScale = make("UIScale", income, { Scale = 1 })
	local tap = label(root, C, "TAP TO CONTINUE", { Position = UDim2.fromScale(0.5, 0.92), Size = UDim2.fromScale(0.6, 0.045), TextTransparency = 1, ZIndex = 6 })
	stroke(tap, 3)
	local stars = {}
	for i = 1, 16 do
		local st = label(root, C, "✦", { Size = UDim2.fromOffset(16 + (i % 4) * 8, 16 + (i % 4) * 8), TextColor3 = i % 2 == 0 and WHITE or accent:Lerp(WHITE, 0.35), TextTransparency = 1, ZIndex = 4 })
		stars[i] = { l = st, x = (i % 2 == 0) and (0.04 + (i % 6) * 0.03) or (0.96 - (i % 6) * 0.03), phase = i * 0.137, speed = 0.07 + (i % 4) * 0.025 }
	end
	-- the whole screen is the CONTINUE button
	local button = make("TextButton", root, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Selectable = true, ZIndex = 10 })

	-- viewport fallback when there is no world prize
	local world = options.worldPrize
	local cam = workspace.CurrentCamera
	local viewport, viewportCamera, shown, center, half
	if not world then
		viewport = make("ViewportFrame", gui, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.03), Size = UDim2.fromScale(0.6, 0.42),
			BackgroundTransparency = 1, ZIndex = 2, Ambient = rgb(205, 211, 224), LightColor = rgb(255, 234, 203), LightDirection = V(-0.55, -0.82, -1) })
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
	local fitted = 5
	if viewport then
		for i = 0, 12 do fitted = math.max(fitted, fitReward(half, CFrame.Angles(0.055, -0.62 + 1.24 * i / 12, 0), 1.4, math.tan(math.rad(16)) * 0.91)) end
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
			cam.CFrame = startCam:Lerp(CFrame.lookAt(eye, target - V(0, worldRadius * 1.15, 0)), settle)
			cam.FieldOfView = startFov + (46 - startFov) * settle
		elseif viewport then
			shown:PivotTo(CFrame.Angles(0.055, math.sin(time * 0.55) * 0.52, 0) * CFrame.new(-center))
			viewportCamera.CFrame = CFrame.new(0, 0, fitted)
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
		-- stats
		local s0 = 0.45 + #nameLetters * 0.04 + 0.2
		odds.TextTransparency = 1 - ease((time - s0) / 0.3)
		income.TextTransparency = 1 - ease((time - s0 - 0.1) / 0.3)
		odds:FindFirstChildOfClass("UIStroke").Transparency = odds.TextTransparency
		income:FindFirstChildOfClass("UIStroke").Transparency = income.TextTransparency
		incomeScale.Scale = 1 + 0.05 * math.sin(time * 4)
		local t = math.clamp((time - s0) / 0.92, 0, 1)
		local shownOdds = t >= 1 and finalOdds or finalOdds ^ (1 - (1 - t) ^ 2)
		local value = "1 IN " .. C.FullNumber(shownOdds)
		if odds.Text ~= value then odds.Text = value end
		tap.TextTransparency = time < s0 + 0.5 and 1 or (0.15 + 0.55 * (0.5 + 0.5 * math.sin(time * 4)))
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
		flash.Visible = false
		options.transition(gui, root, flash, viewport, accent)
	end
	if gui.Parent then gui:Destroy() end
end

return Showcase
