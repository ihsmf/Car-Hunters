-- Cinematic toolkit: camera shake / zoom / takeover, letterbox, darken, flash, glitch, big titles.
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local Cine = {}
local layer, vignette, flash, topBar, botBar, glitchHolder, titleHolder
local cc, blur
local shakes = {}
local scripted = false

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do
		o[k] = v
	end
	o.Parent = parent
	return o
end
local function tw(o, t, props, style, dir)
	local x = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	x:Play()
	return x
end

function Cine.Init(gui)
	layer = new("Frame", { Name = "Cine", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 45 }, gui)
	vignette = new("Frame", { BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 45, BorderSizePixel = 0 }, layer)
	-- letterbox bars on their own full-screen layer: edge to edge on every device (no safe-area / top-bar inset),
	-- under the main UI so titles and the reveal stay on top of them
	local bars = new("ScreenGui", { Name = "CineBars", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 9, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, gui.Parent)
	pcall(function()
		bars.ScreenInsets = Enum.ScreenInsets.None
	end)
	topBar = new("Frame", { BackgroundColor3 = Color3.new(0, 0, 0), Size = UDim2.new(1, 0, 0, 0), BorderSizePixel = 0 }, bars)
	botBar = new("Frame", { BackgroundColor3 = Color3.new(0, 0, 0), AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 0), BorderSizePixel = 0 }, bars)
	glitchHolder = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 48, ClipsDescendants = true }, layer)
	titleHolder = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 49 }, layer)
	flash = new("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 50, BorderSizePixel = 0 }, layer)
	cc = new("ColorCorrectionEffect", { Name = "CineCC" }, Lighting)
	blur = new("BlurEffect", { Name = "CineBlur", Size = 0 }, Lighting)

	RunService:BindToRenderStep("CineShake", Enum.RenderPriority.Camera.Value + 1, function()
		local cam = Workspace.CurrentCamera
		if not cam then
			return
		end
		local now = os.clock()
		local amp = 0
		for i = #shakes, 1, -1 do
			local s = shakes[i]
			local a = (now - s.t0) / s.dur
			if a >= 1 then
				table.remove(shakes, i)
			else
				amp = amp + s.mag * (1 - a) ^ 2
			end
		end
		-- undo last frame's offset if nothing else moved the camera (scriptable cam without tween)
		if Cine._last and cam.CFrame == Cine._last.result then
			cam.CFrame = Cine._last.base
		end
		Cine._last = nil
		if amp > 0.001 then
			local function r()
				return (math.random() * 2 - 1) * amp
			end
			local base = cam.CFrame
			cam.CFrame = base * CFrame.new(r() * 0.25, r() * 0.25, 0) * CFrame.Angles(math.rad(r()), math.rad(r()), math.rad(r() * 1.4))
			Cine._last = { base = base, result = cam.CFrame }
		end
	end)
end

function Cine.Shake(mag, dur)
	if game:GetService("Players").LocalPlayer:GetAttribute("Opt_shake") == false then
		return -- Settings: camera shake off
	end
	table.insert(shakes, { mag = mag, dur = dur or 0.4, t0 = os.clock() })
end

local flashTween
function Cine.Flash(color, from, t)
	if flashTween then
		flashTween:Cancel() -- a new flash restarts cleanly instead of fighting the previous tween
	end
	flash.BackgroundColor3 = color or Color3.new(1, 1, 1)
	flash.BackgroundTransparency = from or 0
	flashTween = tw(flash, t or 0.4, { BackgroundTransparency = 1 })
end

function Cine.Darken(alpha, t)
	tw(vignette, t or 0.3, { BackgroundTransparency = 1 - alpha })
end

-- the screen is (nearly) fully dark right now (e.g. the THROW button already faded it out)
function Cine.IsDark()
	return vignette ~= nil and vignette.BackgroundTransparency < 0.05
end

local StarterGui = game:GetService("StarterGui")
function Cine.Letterbox(on, t)
	local h = on and 0.12 or 0 -- a share of the real screen height: the same look on phones, tablets and PCs
	-- the Roblox chat and player list would sit over the bars: hidden while the bars are up
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, not on)
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, not on)
	end)
	tw(topBar, t or 0.35, { Size = UDim2.new(1, 0, h, 0) })
	tw(botBar, t or 0.35, { Size = UDim2.new(1, 0, h, 0) })
end

local glitchOwner = nil -- the running Cine.Glitch (a Grade call cancels its colour restore)
function Cine.Grade(props, t)
	glitchOwner = nil
	tw(cc, t or 0.3, props)
end

function Cine.Blur(size, t)
	tw(blur, t or 0.3, { Size = size })
end

function Cine.Zoom(fov, t, style)
	local cam = Workspace.CurrentCamera
	if cam then
		tw(cam, t or 0.4, { FieldOfView = fov }, style)
	end
end

-- RGB-split glitch: horizontal slices + red/cyan bars + grade flicker
-- "impact" pulse: short colour/contrast flicker + shake (no overlay bars, nothing drawn over the scene)
function Cine.Glitch(dur, power)
	power = power or 1
	task.spawn(function()
		local t0 = os.clock()
		local flip = false
		local tint0, con0 = cc.TintColor, cc.Contrast
		local mine = {}
		glitchOwner = mine
		while os.clock() - t0 < dur and glitchOwner == mine do
			flip = not flip
			cc.TintColor = flip and Color3.fromRGB(255, 225, 225) or Color3.fromRGB(225, 245, 255)
			cc.Contrast = 0.15 * power
			Cine.Shake(0.4 * power, 0.08)
			task.wait(0.06)
		end
		if glitchOwner == mine then -- a later Cine.Grade (death screen) took over: leave its colours alone
			glitchOwner = nil
			cc.TintColor, cc.Contrast = tint0, con0
		end
	end)
end

-- Big punchy title. Only one at a time: a new title replaces the one on screen (they used to draw on top of each other).
local currentTitle
function Cine.Title(text, color, dur, sizePx, yScale)
	if currentTitle and currentTitle.Parent then
		currentTitle:Destroy()
	end
	local holder = new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, yScale or 0.4),
		Size = UDim2.fromOffset(1000, sizePx or 140), ZIndex = 49, Rotation = -3 }, titleHolder)
	local shadow = new("TextLabel", { BackgroundTransparency = 1, Font = Enum.Font.LuckiestGuy, Text = text, TextScaled = true,
		TextColor3 = Color3.fromRGB(27, 31, 42), TextTransparency = 0.35, Size = UDim2.fromScale(1, 1), Position = UDim2.fromOffset(6, 8), ZIndex = 49 }, holder)
	local main = new("TextLabel", { BackgroundTransparency = 1, Font = Enum.Font.LuckiestGuy, Text = text, TextScaled = true,
		TextColor3 = color, Size = UDim2.fromScale(1, 1), ZIndex = 50 }, holder)
	new("UIStroke", { Color = Color3.fromRGB(27, 31, 42), Thickness = 6 }, main)
	new("UIGradient", { Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.45), color), Rotation = 90 }, main)
	currentTitle = holder
	local sc = new("UIScale", { Scale = 2.2 }, holder)
	tw(sc, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	task.delay(dur or 1.5, function()
		if not holder.Parent then
			return
		end
		tw(sc, 0.2, { Scale = 0.7 })
		tw(main, 0.2, { TextTransparency = 1 })
		tw(shadow, 0.2, { TextTransparency = 1 })
		for _, st in ipairs(main:GetChildren()) do
			if st:IsA("UIStroke") then
				tw(st, 0.2, { Transparency = 1 })
			end
		end
		task.wait(0.22)
		holder:Destroy()
	end)
	return holder
end

-- one subtitle per line (yScale): a new line replaces the old one at the same height, other lines stay
local currentSubs = {}
function Cine.Sub(text, color, dur, yScale)
	local slot = yScale or 0.56
	local old = currentSubs[slot]
	if old and old.Parent then
		old:Destroy()
	end
	local l = new("TextLabel", { BackgroundTransparency = 1, Font = Enum.Font.LuckiestGuy, Text = text, TextScaled = true, TextColor3 = color,
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, yScale or 0.56), Size = UDim2.fromOffset(1100, 44), ZIndex = 50, TextTransparency = 1 }, titleHolder)
	new("UITextSizeConstraint", { MaxTextSize = 34 }, l) -- long lines shrink instead of running off the screen
	new("UIStroke", { Color = Color3.fromRGB(27, 31, 42), Thickness = 3 }, l)
	currentSubs[slot] = l
	tw(l, 0.25, { TextTransparency = 0 })
	task.delay(dur or 1.5, function()
		if l.Parent then
			tw(l, 0.25, { TextTransparency = 1 })
			task.wait(0.3)
			l:Destroy()
		end
	end)
	return l
end

-- Camera takeover helpers
-- removes every title / subtitle at once (a skipped cinematic must not leave long captions on screen)
function Cine.ClearText()
	if currentTitle and currentTitle.Parent then
		currentTitle:Destroy()
	end
	for k, l in pairs(currentSubs) do
		if l.Parent then
			l:Destroy()
		end
		currentSubs[k] = nil
	end
end

function Cine.Take()
	local cam = Workspace.CurrentCamera
	scripted = true
	cam.CameraType = Enum.CameraType.Scriptable
	return cam
end

function Cine.Move(cf, t, style)
	local cam = Workspace.CurrentCamera
	return tw(cam, t, { CFrame = cf }, style or Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
end

function Cine.Release(t)
	local cam = Workspace.CurrentCamera
	scripted = false
	cam.CameraType = Enum.CameraType.Custom
	Cine.Zoom(70, t or 0.4)
end

function Cine.IsScripted()
	return scripted
end

function Cine.Reset(t)
	t = t or 0.4
	Cine.Darken(0, t)
	Cine.Letterbox(false, t)
	Cine.Grade({ Saturation = 0, Contrast = 0, Brightness = 0, TintColor = Color3.new(1, 1, 1) }, t)
	Cine.Blur(0, t)
end

return Cine
