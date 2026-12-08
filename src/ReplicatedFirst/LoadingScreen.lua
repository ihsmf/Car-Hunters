local Players = game:GetService("Players")
local Loading = {}
local screen, status, bar, skip, picker, progressBox, controlled
local DEVICE_ATTRIBUTE = "CHStartupDevice"

local function new(class, parent, props)
	local item = Instance.new(class)
	for key, value in pairs(props) do
		item[key] = value
	end
	item.Parent = parent
	return item
end

local function label(class, parent, words, height, y, size)
	local item = new(class, parent, {
		Text = words, Size = UDim2.new(1, 0, 0, height), Position = UDim2.fromOffset(0, y),
		BackgroundTransparency = 1, TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.LuckiestGuy,
		TextSize = size, TextScaled = true,
	})
	new("UITextSizeConstraint", item, { MaxTextSize = size })
	return item
end

local ink = Color3.fromRGB(14, 20, 32)
local muted = Color3.fromRGB(176, 192, 214)
local white = Color3.fromRGB(246, 249, 255)

local function round(item, radius)
	new("UICorner", item, { CornerRadius = UDim.new(0, radius) })
end

local function block(parent, name, x, y, w, h, color, radius)
	local item = new("Frame", parent, {
		Name = name, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = color, BorderSizePixel = 0,
	})
	if radius then round(item, radius) end
	return item
end

local function deviceIcon(card, profile, accent)
	local icon = new("Frame", card, {
		Name = "DeviceIcon", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 11),
		Size = UDim2.fromOffset(124, 70), BackgroundTransparency = 1,
	})
	local function device(name, x, y, w, h, radius)
		local silhouette = block(icon, name, x, y, w, h, ink, radius)
		block(silhouette, "Screen", 4, 4, w - 8, h - 9, accent, math.max(2, radius - 3))
		block(silhouette, "Reflection", 8, 7, math.floor(w * 0.43), 3, white, 2).BackgroundTransparency = 0.44
		return silhouette
	end
	if profile == "mobile" then
		device("Tablet", 10, 6, 80, 56, 10)
		local phone = device("Phone", 76, 17, 29, 49, 8)
		block(phone, "Speaker", 10, 4, 9, 3, ink, 1)
	else
		device("Monitor", 12, 3, 86, 48, 8)
		block(icon, "Monitor stand", 48, 48, 14, 11, ink, 2)
		block(icon, "Monitor foot", 39, 57, 32, 4, ink, 2)
		device("Laptop", 70, 32, 47, 30, 5)
		block(icon, "Laptop base", 66, 60, 55, 6, ink, 3)
	end
end

local function selectDevice(profile)
	local player = Players.LocalPlayer
	if player:GetAttribute(DEVICE_ATTRIBUTE) then return end
	picker.Visible = false
	progressBox.Visible = true
	status.Text = "STARTING GAME"
	task.delay(45, function()
		if screen and not controlled then
			player:Kick("The game client did not finish starting. Please rejoin.")
		end
	end)
	player:SetAttribute(DEVICE_ATTRIBUTE, profile)
end

local function deviceCard(parent, x, y, w, profile, title, detail, top, bottom)
	local shadow = block(parent, title .. " shadow", x, y + 7, w, 162, Color3.fromRGB(9, 14, 24), 22)
	local card = new("Frame", parent, {
		Name = profile, BorderSizePixel = 0,
		Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, 162), BackgroundColor3 = white,
	})
	round(card, 22)
	local border = new("UIStroke", card, {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Color3.fromRGB(232, 239, 253),
		Thickness = 2, Transparency = 0.48,
	})
	new("UIGradient", card, { Rotation = 90, Color = ColorSequence.new(top, bottom) })
	deviceIcon(card, profile, top:Lerp(Color3.new(1, 1, 1), 0.5))
	local heading = label("TextLabel", card, title, 33, 89, 27)
	heading.TextColor3 = ink
	local info = label("TextLabel", card, detail, 25, 125, 17)
	info.Font = Enum.Font.FredokaOne
	info.TextColor3 = ink
	-- A single input target above every decorative layer.
	local hit = new("TextButton", card, { Name = "Select_" .. profile, Text = "",
		Size = UDim2.fromScale(1, 1), ZIndex = 10, Active = true, BackgroundTransparency = 1, AutoButtonColor = false })
	hit.SelectionGained:Connect(function() border.Transparency = 0 end)
	hit.SelectionLost:Connect(function() border.Transparency = 0.48 end)
	hit.Activated:Connect(function() selectDevice(profile) end)
	return card, shadow, hit
end

local function buildPicker(parent)
	local picker = new("Frame", parent, {
		Name = "DevicePicker", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(656, 310), BackgroundTransparency = 1,
	})
	local scale = new("UIScale", picker, {})
	local title = label("TextLabel", picker, "RUSH HOUR: DODGE & ROLL FOR CARS", 52, 0, 40)
	title.TextColor3 = Color3.fromRGB(255, 210, 63)
	local prompt = label("TextLabel", picker, "CHOOSE YOUR DEVICE", 35, 60, 27)
	prompt.TextColor3 = muted
	local _, _, mobileHit = deviceCard(picker, 0, 124, 318, "mobile", "MOBILE / TABLET", "QUICK LOAD",
		Color3.fromRGB(125, 225, 255), Color3.fromRGB(63, 152, 235))
	local computer, computerShadow, computerHit = deviceCard(picker, 338, 124, 318, "computer", "COMPUTER", "FULL LOAD",
		Color3.fromRGB(255, 216, 105), Color3.fromRGB(249, 146, 54))
	mobileHit.NextSelectionRight, computerHit.NextSelectionLeft = computerHit, mobileHit
	mobileHit.NextSelectionDown, computerHit.NextSelectionUp = computerHit, mobileHit
	local function fit()
		local size = parent.AbsoluteSize
		if size.X <= 0 or size.Y <= 0 then return end
		local stacked = size.X < 560 and size.Y > size.X
		local width, height = stacked and 318 or 656, stacked and 480 or 310
		picker.Size = UDim2.fromOffset(width, height)
		computer.Position = UDim2.fromOffset(stacked and 0 or 338, stacked and 302 or 124)
		computerShadow.Position = computer.Position + UDim2.fromOffset(0, 7)
		scale.Scale = math.clamp(math.min((size.X - 36) / width, (size.Y - 28) / height), 0.1, 1)
	end
	local fitConnection = parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	picker.Destroying:Connect(function() fitConnection:Disconnect() end)
	fit()
	return picker
end

function Loading.Show()
	if screen then return end
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	if screen then return end
	screen = new("ScreenGui", playerGui, {
		Name = "StartupLoading", ResetOnSpawn = false, DisplayOrder = 120,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.None, ClipToDeviceSafeArea = false,
	})
	local backdrop = new("Frame", screen, {
		Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(16, 19, 25), BorderSizePixel = 0,
	})
	local box = new("Frame", backdrop, {
		Visible = false,
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(0.86, 0, 0, 252), BackgroundTransparency = 1,
	})
	progressBox = box
	picker = buildPicker(backdrop)
	new("UISizeConstraint", box, { MaxSize = Vector2.new(460, 252) })
	local title = label("TextLabel", box, "RUSH HOUR: DODGE & ROLL FOR CARS", 59, 0, 30)
	title.TextColor3 = Color3.fromRGB(255, 210, 63)
	status = label("TextLabel", box, "CONNECTING", 42, 69, 22)
	local track = new("Frame", box, {
		Size = UDim2.new(1, 0, 0, 8), Position = UDim2.fromOffset(0, 123),
		BackgroundColor3 = Color3.fromRGB(52, 57, 68), BorderSizePixel = 0,
	})
	bar = new("Frame", track, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = title.TextColor3, BorderSizePixel = 0 })
	skip = label("TextButton", box, "ENTER WITHOUT INTRO", 45, 154, 21)
	skip.Visible = false
	skip.BackgroundTransparency = 0
	skip.BackgroundColor3 = Color3.fromRGB(50, 62, 78)
	round(skip, 10)
end

function Loading.Device()
	Loading.Show()
	controlled = true
	local player = Players.LocalPlayer
	local changed = player:GetAttributeChangedSignal(DEVICE_ATTRIBUTE)
	local selectedDevice = player:GetAttribute(DEVICE_ATTRIBUTE)
	while not selectedDevice do
		changed:Wait()
		selectedDevice = player:GetAttribute(DEVICE_ATTRIBUTE)
	end
	if picker then
		picker:Destroy()
		picker = nil
	end
	progressBox.Visible = true
	return selectedDevice
end

function Loading.Progress(words, fraction)
	status.Text = words
	bar.Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1)
end

function Loading.Continue(onContinue)
	local signal = skip.Activated:Connect(onContinue)
	skip.Visible = true
	return function()
		signal:Disconnect()
		skip.Visible = false
	end
end

function Loading.Hide()
	if screen then
		screen:Destroy()
		screen = nil
	end
end

return Loading
