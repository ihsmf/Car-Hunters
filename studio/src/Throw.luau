-- The shot, start to finish:
--   1. stance: the shooter bends over the head of their lane, bridge hand on the felt, their own cue
--      (tier colours + effects) in hand; practice strokes, slow backswing, strike — the cue slides through the bridge
--   2. flight: the camera chases the ball over the long table; luck grows table by table ("LUCK 11.56X", the same
--      track the server rolled); the rack breaks quietly in the background and its balls run into the pockets
--   3. reveal: the themed scene stays visible behind a full-size collectible showcase.
-- Other players' shots are shown without the camera work.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local RS = game:GetService("ReplicatedStorage")
local C = require(RS.Shared.Config)
local BallArt=require(RS.Shared.BallArt)
local Showcase=require(RS.Shared.RewardShowcase)
local StrikeFX=require(RS.Shared.StrikeFX)
local ShotAura=require(RS.Shared.ShotAura)
local MeshBuilder = require(RS.Shared.MeshBuilder)
local CueFx = require(RS.Shared.CueFx)
local ShotPose = require(RS.Shared.ShotPose)
local Art = require(RS.Shared.Art)
local Fx = RS:WaitForChild("Remotes"):WaitForChild("Fx")
local plr = Players.LocalPlayer
local cam = workspace.CurrentCamera
local T, N = C.Table, #C.Rarities
local zoneLen = T.SegmentLength
local FELT_Y = T.FeltY
local R = ShotPose.Radius
local RR = 0.75 -- rack ball radius
local RACK_Z = T.StartZ + 6
local GOLD = Color3.fromRGB(255, 200, 50)
local rng = Random.new()
local WHITE = Color3.new(1, 1, 1)

plr.CameraMaxZoomDistance = 18 -- players can't zoom out far enough to see past the scenery

local function sfx(k) if _G.PlaySfx then _G.PlaySfx(k) end end
local function tween(o, t, props, style, dir)
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function zoneAt(z) return C.ZoneOf(z - T.StartZ) end

-- Billiard ball: Blender mesh (coloured body + white number spots), plain sphere as a fallback
local function ball(color, size, cf)
	local b = MeshBuilder.Create("Ball", cf or CFrame.new(), { Body = color }, size)
	if not b then
		b = Instance.new("Part")
		b.Shape, b.Size, b.Color, b.Material = Enum.PartType.Ball, Vector3.one * size, color, Enum.Material.SmoothPlastic
		b.Anchored, b.CanCollide = true, false
		if cf then b.CFrame = cf end
	end
	b:SetAttribute("Tint", color)
	b.CastShadow = true
	b.Parent = workspace
	return b
end

local function anchorPart(cf)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.Transparency, p.Size, p.CFrame = true, false, false, 1, Vector3.one * 0.2, cf
	p.Parent = workspace
	return p
end

local function emitter(parent, props)
	local e = Instance.new("ParticleEmitter")
	e.LightEmission, e.Rate = 1, 0
	for k, v in props do e[k] = v end
	e.Parent = parent
	return e
end

local function burst(at, color, n, speed)
	local p = typeof(at) == "Instance" and at or anchorPart(CFrame.new(at))
	local e = emitter(p, {
		Color = ColorSequence.new(color, WHITE), Speed = NumberRange.new((speed or 14) * 0.5, speed or 14),
		Lifetime = NumberRange.new(0.4, 0.9), SpreadAngle = Vector2.new(180, 180), Size = NumberSequence.new(0.7, 0),
		Drag = 3,
	})
	e:Emit(n)
	if p ~= at then task.delay(2, p.Destroy, p) end
end

-- flat expanding ring on the ground / table
local function shockwave(pos, color, size, t)
	local fx = ShotAura.Fx("ShotShock", color, 0.2)
	if fx then -- Blender saw-tooth shock ring (outer radius ~1.18 at scale 1)
		local s1 = size / 2.36
		fx.set(CFrame.new(pos), 0.2)
		fx.alpha(0)
		ShotAura.Animate(fx, t or 0.6, function(a)
			local e = 1 - (1 - a) ^ 4
			fx.set(CFrame.new(pos) * CFrame.Angles(0, a * 1.5, 0), 0.2 + (s1 - 0.2) * e)
			fx.alpha(a ^ 1.5)
		end)
		return
	end
	local ring = Instance.new("Part")
	ring.Shape, ring.Anchored, ring.CanCollide, ring.CanQuery, ring.CastShadow = Enum.PartType.Cylinder, true, false, false, false
	ring.Material, ring.Color, ring.Transparency = Enum.Material.ForceField, color, 0
	ring.Size = Vector3.new(0.3, 1, 1)
	ring.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.pi / 2)
	ring.Parent = workspace
	tween(ring, t or 0.6, { Size = Vector3.new(0.3, size, size), Transparency = 1 }, Enum.EasingStyle.Quart)
	task.delay((t or 0.6) + 0.1, ring.Destroy, ring)
end

local function drop(b, at, quiet)
	if not quiet then sfx("Pocket") end
	burst(b, b:GetAttribute("Tint") or WHITE, quiet and 8 or 25)
	tween(b, 0.45, { Size = Vector3.one * 0.1, CFrame = CFrame.new(at - Vector3.new(0, 1.6, 0)) }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
	task.delay(1, b.Destroy, b)
end

-- ===== Long-table pockets (same positions as the Blender table segment) =====
local pockets = {}
local pocketX = math.abs(workspace.World.LongTable.Table1.PocketCollider.Position.X)
for i = 1, N do
	for _, sx in { -1, 1 } do
		table.insert(pockets, Vector3.new(sx * pocketX, FELT_Y + RR, T.StartZ + (i - 0.5) * zoneLen))
	end
end
local function nearestPocket(pos)
	local best, bd
	for _, p in pockets do
		local d = (p - pos).Magnitude
		if not bd or d < bd then best, bd = p, d end
	end
	return best, bd
end

-- ===== One shared 15-ball rack in the centre: solids, stripes, the black 8 in the middle =====
local SOLIDS = { Color3.fromRGB(250, 200, 30), Color3.fromRGB(30, 80, 200), Color3.fromRGB(220, 40, 40), Color3.fromRGB(110, 40, 170), Color3.fromRGB(255, 120, 20), Color3.fromRGB(20, 140, 70), Color3.fromRGB(130, 30, 30), Color3.fromRGB(18, 18, 20) }
local ORDER = { 1, 9, 2, 10, 8, 3, 11, 4, 12, 5, 13, 6, 14, 7, 15 }
local rack

local function buildRack()
	local list = {}
	local k = 0
	for row = 0, 4 do
		for j = 0, row do
			k += 1
			local n = ORDER[k]
			local b = ball(SOLIDS[(n - 1) % 8 + 1], RR * 2, CFrame.new((j - row / 2) * RR * 2.04, FELT_Y + RR, RACK_Z + row * RR * 1.77) * CFrame.Angles(k, k * 2, 0))
			b.Size = Vector3.one * 0.1
			tween(b, 0.4, { Size = Vector3.one * RR * 2 }, Enum.EasingStyle.Back)
			table.insert(list, b)
		end
	end
	rack = list
end
task.spawn(buildRack)

-- A single rack breaks on contact. Staggered caroms send balls to the two real mouths.
local function breakRack(power)
 local list=rack
 if not list then return end
 rack=nil
 sfx("Break")
 local elapsed=0
 local bodies={}
 for i,ballPart in list do
  local first=ballPart.Position
  local side=first.X<0 and -1 or first.X>0 and 1 or (i%2==0 and -1 or 1)
  local target=pockets[side<0 and 1 or 2]
  local bounce=Vector3.new(side*(T.Width/2-RR),first.Y,RACK_Z+8+(i*7)%18)
  bodies[i]={ball=ballPart,start=first,turn=bounce,target=target,duration=.77+i*.032+(1-power)*.16}
 end
 local conn
 conn=RunService.RenderStepped:Connect(function(dt)
  elapsed+=dt
  local alive=false
  for i,o in bodies do
   if o.done then continue end
   local u=math.clamp((elapsed-i*.005)/o.duration,0,1)
   if u>0 and not o.launched then
    o.launched=true
    if i==3 or i==8 or i==14 then sfx("Ball"..(i==3 and 1 or i==8 and 2 or 3)) end
   end
   if u>=.5 and not o.bounced then
    o.bounced=true
    if i==2 or i==12 then sfx("Cushion") end
   end
   if u>=1 then o.done=true;drop(o.ball,o.target,i~=2 and i~=13)
   else
    alive=true
    local pos=u<.5 and o.start:Lerp(o.turn,2*u) or o.turn:Lerp(o.target,(u-.5)*2)
    o.ball.CFrame=CFrame.new(pos)*CFrame.Angles(u*11,0,u*6)
   end
  end
  if not alive then conn:Disconnect();buildRack() end
 end)
end

-- The rack escorts the cue ball: after the break its 15 balls fan out in front of it and ride along down the long
-- table; near the end they run ahead to the target table and drop into its two pockets one after another, so the
-- cue ball is always the last one in.
local function escortRack(zoneIndex)
	local list = rack
	if not list then return nil end
	rack = nil
	sfx("Break")
	local zc = T.StartZ + (zoneIndex - 0.5) * zoneLen
	local maxZ = T.StartZ + T.Length - RR
	local E = {}
	local balls = {}
	for i, bp in list do
		local row = (i - 1) // 5
		local col = (i - 1) % 5
		balls[i] = { b = bp, from = bp.Position, x = (col - 2) * (T.Width / 2 - 1.2) / 2.2 + (row % 2) * 0.5, ahead = 2.4 + row * 2.1 + (col % 2) * 0.7,
			side = i % 2 == 0 and -1 or 1, dropAt = 0.7 + (i - 1) * 0.016, phase = i * 0.7, done = false }
	end
	local t0 = os.clock()
	function E.Update(t, cueZ)
		local spread = math.clamp((os.clock() - t0) / 0.35, 0, 1)
		for i, o in balls do
			if not o.done then
				local fx, fz = o.x, math.min(cueZ + o.ahead, maxZ)
				local hop = math.abs(math.sin(os.clock() * 7 + o.phase)) * 0.35
				local pos = Vector3.new(fx, FELT_Y + RR + hop, fz)
				pos = o.from:Lerp(pos, spread * spread * (3 - 2 * spread))
				if t >= o.dropAt then
					if not o.run then o.run, o.runFrom = t, pos end
					local k = math.clamp((t - o.run) / 0.07, 0, 1)
					local target = Vector3.new(o.side * pocketX, FELT_Y + RR, zc)
					pos = o.runFrom:Lerp(target, k * k * (3 - 2 * k)) + Vector3.new(0, math.sin(k * math.pi) * 1.2, 0)
					if k >= 1 then
						o.done = true
						drop(o.b, target, i % 4 ~= 1)
						continue
					end
				end
				o.b.CFrame = CFrame.new(pos) * CFrame.Angles(os.clock() * 9 + i, i, os.clock() * 5)
			end
		end
	end
	function E.Finish() -- everything still out drops now (skip / the end of the roll)
		for i, o in balls do
			if not o.done then
				o.done = true
				drop(o.b, Vector3.new(o.side * pocketX, FELT_Y + RR, zc), i % 4 ~= 1)
			end
		end
		task.delay(1.2, buildRack)
	end
	return E
end

-- ===== Screen effects =====
local fxGui = Instance.new("ScreenGui")
fxGui.Name, fxGui.IgnoreGuiInset, fxGui.ResetOnSpawn, fxGui.DisplayOrder = "CinemaFx", true, false, 10
fxGui.ScreenInsets = Enum.ScreenInsets.None -- shot flashes cover the entire scene
fxGui.Parent = plr:WaitForChild("PlayerGui")

local function frame(props)
	local f = Instance.new("Frame")
	f.BorderSizePixel, f.Size = 0, UDim2.fromScale(1, 1)
	for k, v in props do
		if k ~= "Parent" then f[k] = v end
	end
	f.Parent = props.Parent or fxGui
	return f
end
local function label(parent, text, size, color, pos)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency, l.TextScaled, l.FontFace = 1, true, C.UI.Font
	l.Size, l.AnchorPoint, l.Position = size, Vector2.new(0.5, 0.5), pos
	l.Text, l.TextColor3, l.Parent = text, color, parent
	local st = Instance.new("UIStroke")
	st.Thickness, st.Color, st.Parent = 5, C.UI.Ink, l
	local sc = Instance.new("UIScale")
	sc.Scale, sc.Parent = 1, l
	return l, sc
end
local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 60, 60)), ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 230, 40)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(60, 255, 120)), ColorSequenceKeypoint.new(0.75, Color3.fromRGB(60, 160, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 60, 220)),
})

local flash = frame({ BackgroundColor3 = WHITE, BackgroundTransparency = 1, ZIndex = 5 })
local luckLabel, luckScale = label(fxGui, "", UDim2.fromScale(0.94, 0.075), C.UI.Title, UDim2.fromScale(0.5, 0.06)) -- wide: luck is written in full digits
luckLabel.Visible, luckLabel.ZIndex = false, 6
local luckGrad = Instance.new("UIGradient")
luckGrad.Color, luckGrad.Enabled, luckGrad.Parent = RAINBOW, false, luckLabel
local banner, bannerScale = label(fxGui, "", UDim2.fromScale(0.6, 0.07), WHITE, UDim2.fromScale(0.5, 0.2))
banner.Visible, banner.ZIndex = false, 6

local cc = Instance.new("ColorCorrectionEffect")
cc.Parent = Lighting
local blur = Instance.new("BlurEffect")
blur.Size, blur.Parent = 0, Lighting

local function doFlash(color, strength, t)
	flash.BackgroundColor3, flash.BackgroundTransparency = color, 1 - (strength or 0.8)
	tween(flash, t or 0.5, { BackgroundTransparency = 1 })
end
local function pop(sc, from)
	sc.Scale = from or 1.8
	tween(sc, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
end
local function showBanner(text, color)
	banner.Text, banner.TextColor3, banner.Visible = text, color, true
	banner.TextTransparency, banner.UIStroke.Transparency = 0, 0
	pop(bannerScale, 0.3)
	task.delay(1.2, function()
		if banner.Text == text then
			tween(banner, 0.4, { TextTransparency = 1 })
			tween(banner.UIStroke, 0.4, { Transparency = 1 })
		end
	end)
end

-- Skip during the roll = fast-forward ×8: dark edges, speed streaks, blur, a pulsing "»» ×8"; returns stop()
local function fastForward()
	local root = frame({ Name = "FastForward", BackgroundTransparency = 1, ZIndex = 4 })
	for _, e in { { UDim2.fromScale(1, .34), UDim2.fromScale(0, 0), 90 }, { UDim2.fromScale(1, .34), UDim2.fromScale(0, .66), -90 },
		{ UDim2.fromScale(.28, 1), UDim2.fromScale(0, 0), 0 }, { UDim2.fromScale(.28, 1), UDim2.fromScale(.72, 0), 180 } } do
		local f = frame({ Parent = root, Size = e[1], Position = e[2], BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, ZIndex = 4 })
		local g = Instance.new("UIGradient")
		g.Rotation, g.Transparency = e[3], NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
		g.Parent = f
		tween(f, .25, { BackgroundTransparency = 0 })
	end
	local tag, tagScale = label(root, "»» ×8", UDim2.fromScale(.2, .07), WHITE, UDim2.fromScale(.85, .14))
	tag.ZIndex, tag.Rotation = 6, -4
	local grad = Instance.new("UIGradient")
	grad.Color, grad.Parent = RAINBOW, tag
	tween(blur, .2, { Size = 9 })
	tween(cc, .2, { Contrast = .28, Saturation = -.25, Brightness = -.04 })
	tween(cam, .25, { FieldOfView = math.min(cam.FieldOfView + 14, 100) }, Enum.EasingStyle.Quart)
	sfx("Spin")
	task.delay(.12, sfx, "Spin")
	local alive = true
	task.spawn(function() -- speed streaks rushing out of the centre + the tag's pulse
		local n = 0
		while alive and root.Parent do
			n += 1
			if n % 6 == 0 then pop(tagScale, 1.25) end
			grad.Offset = Vector2.new(math.sin(os.clock() * 4) * .5, 0)
			for _ = 1, 3 do
				local a = math.random() * math.pi * 2
				local d0 = .18 + math.random() * .12
				local s = frame({ Parent = root, Size = UDim2.fromScale(.004, .09 + math.random() * .1), AnchorPoint = Vector2.new(.5, .5),
					Position = UDim2.fromScale(.5 + math.cos(a) * d0, .5 + math.sin(a) * d0 * 1.6), Rotation = math.deg(a) + 90,
					BackgroundColor3 = WHITE, BackgroundTransparency = .35, ZIndex = 5 })
				tween(s, .22, { Position = UDim2.fromScale(.5 + math.cos(a) * .75, .5 + math.sin(a) * 1.2), BackgroundTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				task.delay(.25, s.Destroy, s)
			end
			task.wait(.04)
		end
	end)
	return function()
		if not alive then return end
		alive = false
		for _, f in root:GetDescendants() do
			if f:IsA("Frame") then tween(f, .25, { BackgroundTransparency = 1 }) end
			if f:IsA("TextLabel") then tween(f, .25, { TextTransparency = 1 }); tween(f.UIStroke, .25, { Transparency = 1 }) end
		end
		tween(cc, .3, { Contrast = 0, Saturation = 0, Brightness = 0 })
		task.delay(.3, root.Destroy, root)
	end
end

-- Skip button (bottom-right, only during your own cinematic)
local skip = false
local skipBtn = Instance.new("TextButton")
skipBtn.Size, skipBtn.AnchorPoint, skipBtn.Position = UDim2.fromOffset(170, 60), Vector2.new(1, 1), UDim2.new(1, -30, 1, -30)
skipBtn.BackgroundColor3, skipBtn.Text, skipBtn.FontFace, skipBtn.TextSize = C.UI.Title, "Skip", C.UI.Font, 27
skipBtn.TextColor3, skipBtn.Visible, skipBtn.ZIndex, skipBtn.AutoButtonColor = C.UI.Ink, false, 8, true
Instance.new("UICorner", skipBtn).CornerRadius = UDim.new(0, 24)
local skipStroke = Instance.new("UIStroke")
skipStroke.Thickness, skipStroke.Color, skipStroke.ApplyStrokeMode, skipStroke.Parent = 4, C.UI.Ink, Enum.ApplyStrokeMode.Border, skipBtn
local gloss = Instance.new("Frame")
	gloss.Name, gloss.Size, gloss.Position = "EnamelHighlight", UDim2.new(.56,0,0,3), UDim2.fromOffset(11,4)
	gloss.BorderSizePixel, gloss.BackgroundColor3, gloss.BackgroundTransparency = 0, Color3.new(1,1,1), .35
	gloss.ZIndex, gloss.Parent = skipBtn.ZIndex + 1, skipBtn
	Instance.new("UICorner", gloss).CornerRadius = UDim.new(1,0)
skipBtn.Parent = fxGui
skipBtn.Activated:Connect(function() skip = true end)
-- ===== Camera =====
local shake = 0
local function hardShake(a) shake = math.max(shake, a * (_G.ShakeScale or 1)) end -- Settings: camera shake on/off
local camFn -- function(dt) -> CFrame, or nil when the default camera is in control
local cinema = false
local cameraBase
local cameraTime = 0
local activeShot
RunService:BindToRenderStep("CinemaCam", Enum.RenderPriority.Camera.Value + 1, function(dt)
	if not cinema or not camFn then return end
	local goal, snap, rate = camFn(dt) -- rate: how fast the camera glides to its goal (the shot's cinema is floatier)
	cameraBase = (snap or not cameraBase) and goal or cameraBase:Lerp(goal, 1 - math.exp(-dt * (rate or 12)))
	cameraTime += dt
	cam.CFrame = cameraBase
	if shake > .01 and (_G.ShakeScale or 1) > 0 then
		local offset = Vector3.new(math.noise(cameraTime * 39, 1), math.noise(cameraTime * 42, 9), 0)
		cam.CFrame *= CFrame.new(offset * math.min(shake, .30))
		shake *= math.exp(-dt * 14)
	end
	local p = cam.CFrame.Position
	local bound = p.Z >= 78 and 32 or 99
	cam.CFrame = CFrame.new(math.clamp(p.X,-bound,bound),math.clamp(p.Y,.7,p.Z>=78 and 41 or 30),math.clamp(p.Z,-22,6078)) * cam.CFrame.Rotation
end)

local function setCinema(on, homeFov)
	cinema = on
 cameraBase, shake = nil, 0
	_G.ThrowBusy = on
	if _G.SetHudVisible then _G.SetHudVisible(not on) end
	luckLabel.Visible = on
	skipBtn.Visible = false
	if on then
		skip = false
		cam.CameraType = Enum.CameraType.Scriptable
	else
		camFn = nil
		cam.CameraType = Enum.CameraType.Custom
		cam.FieldOfView = homeFov or 70
		flash.BackgroundTransparency = 1
		tween(blur, 0.4, { Size = 0 })
		tween(cc, 0.6, { TintColor = WHITE, Saturation = 0, Brightness = 0, Contrast = 0 })
	end
end

local function clearShotEffects()
	shake, cameraBase, camFn = 0, nil, nil
	tween(flash, 0, {BackgroundTransparency=1})
	tween(blur, 0, {Size=0})
	tween(cc, 0, {TintColor=WHITE,Saturation=0,Brightness=0,Contrast=0})
	tween(cam, 0, {FieldOfView=cam.FieldOfView})
	luckLabel.Visible = false
	banner.Visible = false
end

local function homePose(context, progress)
	local char = plr.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return nil end
	local pivot = root.Position + Vector3.new(0,2.15,0)
	local offset = context.homeOffset or Vector3.new(5,4.5,-10)
	if offset.Magnitude < 4 then offset=Vector3.new(1,3.5,-7.5) end
	local exit = Vector3.new(-offset.Z*.40,2.2,offset.X*.40)
	local eye = pivot + offset + exit*(1-progress)
	local filter = RaycastParams.new()
	filter.FilterType=Enum.RaycastFilterType.Exclude
	filter.FilterDescendantsInstances={char}
	filter.RespectCanCollide=true
	local hit=workspace:Raycast(pivot,eye-pivot,filter)
	if hit then eye=pivot+(eye-pivot).Unit*math.max(.45,hit.Distance-.45) end
	return CFrame.lookAt(eye,pivot)
end

local function returnToPlayer(context, _, card, aura, viewport, tint)
	local function pause(seconds)
		local start=os.clock()
		while not context.cancelled and os.clock()-start < seconds do RunService.RenderStepped:Wait() end
	end
	local veil=Instance.new("Frame")
	veil.Name="ReturnLight"
	veil.BorderSizePixel=0
	veil.Size=UDim2.fromScale(1,1)
	veil.BackgroundColor3=tint:Lerp(WHITE,.78)
	veil.BackgroundTransparency=1
	veil.ZIndex=1
	veil.Parent=fxGui
 context.returnVeil=veil
	aura.Visible=false
	local fadeProps={Frame="BackgroundTransparency",TextLabel="TextTransparency",TextButton="TextTransparency",UIStroke="Transparency"}
	tween(card,.24,{BackgroundTransparency=1})
	for _, node in card:GetDescendants() do
		local property=fadeProps[node.ClassName]
		if property then tween(node,.22,{[property]=1}) end
		if node:IsA("TextButton") then tween(node,.22,{BackgroundTransparency=1}); node.Active=false end
	end
	tween(veil,.27,{BackgroundTransparency=.02},Enum.EasingStyle.Sine)
	if viewport then tween(viewport,.34,{ImageTransparency=.35},Enum.EasingStyle.Sine) end
	pause(.25)
	if context.cancelled then return end
	-- The scenes are thousands of studs apart. Match-cut under the light while keeping the same prize on-screen.
	if context.stage then context.stage.Parent=nil end
 if context.restoreLighting then context.restoreLighting() end
	-- straight home: the player lands at their own base (the client owns its character, the move replicates)
	local base = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("Base" .. tostring(context.slot or 0))
	local spawnPoint = base and base:FindFirstChild("SpawnPoint")
	local myChar = plr.Character
	local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
	if spawnPoint and myRoot and not myRoot.Anchored then
		myChar:PivotTo(spawnPoint.CFrame * CFrame.new(0, 3, 0))
		myRoot.AssemblyLinearVelocity = Vector3.zero
	end
	local home=homePose(context,0)
	if not home then return end
	cam.CFrame=home
	cam.FieldOfView=math.clamp((context.homeFov or 70)+7,30,93)
	tween(veil,.44,{BackgroundTransparency=1},Enum.EasingStyle.Sine)
	if viewport then tween(viewport,.40,{ImageTransparency=1,Size=UDim2.fromOffset(viewport.AbsoluteSize.X*.64,viewport.AbsoluteSize.Y*.64)},Enum.EasingStyle.Sine) end
	tween(blur,.47,{Size=0},Enum.EasingStyle.Sine)
	local begun=os.clock()
	repeat
		local u=math.clamp((os.clock()-begun)/.62,0,1)
		local eased=1-(1-u)^3
		local shot=homePose(context,eased)
		if not shot or context.cancelled then break end
		cam.CFrame=shot
		cam.FieldOfView=(context.homeFov or 70)+7*(1-eased)
		if u>=1 then break end
		RunService.RenderStepped:Wait()
	until false
 veil:Destroy()
 context.returnVeil=nil
end

local function presentReward(it, context, stagePrize, restoreLighting)
	if context.presented or context.cancelled then return end
	clearShotEffects()
 context.restoreLighting=restoreLighting
	skipBtn.Visible = false
	local worldPrize = stagePrize and stagePrize.Parent and stagePrize or nil
	-- the prize stays in the lit 3D scene (no blur on it); only the viewport fallback gets the soft blur
	if not worldPrize then tween(blur, .36, {Size=7}) end
	Showcase.Show({
		worldPrize=worldPrize,
		config=C, item=it, ballArt=BallArt, renderStep=RunService.RenderStepped,
		playerGui=fxGui.Parent,
		onGui=function(g) context.card=g end,
		cancelled=function() return context.cancelled end,
        transition=function(...) returnToPlayer(context,...) end,
	})
	context.card=nil
	context.presented=true
end

-- ===== Void Strike helpers =====
-- The void: everything near the shot spot is switched off for the shooter (LocalTransparencyModifier) and an
-- inside-out black neon dome surrounds them, so only the glowing player is left on screen.
local VOID_R = 42 -- the whole shot happens inside: the highest jumps (+off), the arcing camera at 13 + J/2 studs
local voidParts
task.defer(function() -- one pass over the world in the background: the parts around the (fixed) shot spot
	local spot = ShotPose.Ball(1)
	local list, n = {}, 0
	for _, d in workspace:GetDescendants() do
		n += 1
		if n % 2500 == 0 then task.wait() end
		if d:IsA("BasePart") and (d.Position - spot).Magnitude < VOID_R + 8 + d.Size.Magnitude * 0.5 then
			list[#list + 1] = d
		end
	end
	voidParts = list
end)

local function enterVoid(center, char, extra)
	local undo, guis, names = {}, {}, {}
	local open = true
	local dome = MeshBuilder.Create("ShotVoid", CFrame.new(center), nil, VOID_R * 2)
	if dome then -- fades in like the world dimming around the player
		dome.CastShadow = false
		dome.Transparency = 1
		dome.Parent = workspace
		tween(dome, 0.5, { Transparency = 0 }, Enum.EasingStyle.Sine)
	end
	local function hide(p)
		if p.LocalTransparencyModifier < 1 then
			undo[#undo + 1] = { p, p.LocalTransparencyModifier }
			p.LocalTransparencyModifier = 1
		end
		for _, g in p:GetChildren() do
			if (g:IsA("SurfaceGui") or g:IsA("BillboardGui")) and g.Enabled then guis[#guis + 1] = g; g.Enabled = false end
		end
	end
	task.delay(dome and 0.42 or 0, function() -- switch the surroundings off once the dome is (almost) opaque
		if not open then return end
		for _, p in voidParts or {} do
			if p.Parent and not (char and p:IsDescendantOf(char)) then hide(p) end
		end
		for _, pl in Players:GetPlayers() do
			local c = pl.Character
			if c and c ~= char then
				for _, d in c:GetDescendants() do if d:IsA("BasePart") then hide(d) end end
				local h = c:FindFirstChildOfClass("Humanoid") -- no name tags floating in the dark
				if h and h.DisplayDistanceType ~= Enum.HumanoidDisplayDistanceType.None then
					names[#names + 1] = { h, h.DisplayDistanceType }
					h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
				end
			end
		end
		for _, p in extra or {} do if p and p.Parent then hide(p) end end
		-- every billboard that draws on top of the dome (signs, labels) goes dark too
		for _, g in workspace:GetDescendants() do
			if g:IsA("BillboardGui") and g.Enabled and g.AlwaysOnTop and not (char and g:IsDescendantOf(char)) then guis[#guis + 1] = g; g.Enabled = false end
		end
	end)
	-- black fog just outside the dome: nothing of the world shows even at the edges of the frame
	local fog = { Lighting.FogColor, Lighting.FogStart, Lighting.FogEnd }
	Lighting.FogColor, Lighting.FogStart, Lighting.FogEnd = Color3.new(0, 0, 0), VOID_R * 1.1, VOID_R * 1.5
	return function() -- leave the void (under the impact flash)
		if not open then return end
		open = false
		if dome then
			tween(dome, 0.35, { Size = dome.Size * 3, Transparency = 1 }, Enum.EasingStyle.Quad)
			task.delay(0.4, dome.Destroy, dome)
		end
		for _, e in undo do if e[1].Parent then e[1].LocalTransparencyModifier = e[2] end end
		for _, g in guis do if g.Parent then g.Enabled = true end end
		for _, e in names do if e[1].Parent then e[1].DisplayDistanceType = e[2] end end
		Lighting.FogColor, Lighting.FogStart, Lighting.FogEnd = fog[1], fog[2], fog[3]
	end
end

-- The cue ball assembles from eight shell octants (Blender "ShotOctant") and a swarm of shards around a growing core.
local OCTANTS = {}
for i = 0, 3 do OCTANTS[#OCTANTS + 1] = CFrame.Angles(0, i * math.pi / 2, 0) end
for i = 0, 3 do OCTANTS[#OCTANTS + 1] = CFrame.Angles(math.pi, 0, 0) * CFrame.Angles(0, i * math.pi / 2, 0) end
local function assembly(center, gold, accent)
	local folder = Instance.new("Folder")
	folder.Name = "BallAssembly"
	folder.Parent = workspace
	local shellColor = gold and GOLD or Color3.fromRGB(250, 248, 240)
	local seam = gold and Color3.fromRGB(255, 210, 110) or accent:Lerp(WHITE, 0.5)
	local rnd = Random.new()
	local pieces = {}
	for i, r in OCTANTS do
		local base = CFrame.new(center) * r
		local p = MeshBuilder.Create("ShotOctant", base, { Shell = shellColor, Glow = seam }, R * 2)
		local off
		if p then
			p.CastShadow = false
			p.Parent = folder
			off = base:ToObjectSpace(p.CFrame)
		else -- no mesh: a small ball segment stand-in
			p = Instance.new("Part")
			p.Shape, p.Size, p.Color, p.Material = Enum.PartType.Ball, Vector3.one * R, shellColor, Enum.Material.SmoothPlastic
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
			p.Parent = folder
			off = CFrame.new(r:VectorToWorldSpace(Vector3.new(1, 1, 1).Unit * R * 0.5))
		end
		local d = rnd:NextUnitVector()
		pieces[i] = { p = p, r = r, off = off, dir = Vector3.new(d.X, math.abs(d.Y) * 0.8 + 0.3, d.Z).Unit, spin = rnd:NextUnitVector(), delay = (i - 1) * 0.035 }
	end
	local shards = {}
	for i = 1, 14 do
		local q = Instance.new("Part")
		q.Size = Vector3.one * rnd:NextNumber(0.18, 0.34)
		q.Material, q.Color = Enum.Material.Neon, i % 3 == 0 and WHITE or seam
		q.Anchored, q.CanCollide, q.CanQuery, q.CanTouch, q.CastShadow = true, false, false, false, false
		q.Transparency = 1
		q.Parent = folder
		local d = rnd:NextUnitVector()
		shards[i] = { p = q, dir = d, r = rnd:NextNumber(4, 8), a = rnd:NextNumber(0, 6.28) }
	end
	local core = Instance.new("Part")
	core.Shape, core.Material, core.Color, core.Size = Enum.PartType.Ball, Enum.Material.Neon, seam, Vector3.one * 0.1
	core.Anchored, core.CanCollide, core.CanQuery, core.CanTouch, core.CastShadow = true, false, false, false, false
	core.Parent = folder
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Parent = seam, 10, 0, core
	local A = {}
	function A.Update(a) -- 0..1
		local now = os.clock()
		for _, pc in pieces do
			local t = math.clamp((a - pc.delay) / 0.72, 0, 1)
			local e = 1 - (1 - t) ^ 3
			local ang = (1 - e) * 5
			local out = CFrame.Angles(0, ang, 0):VectorToWorldSpace(pc.dir) * (7 * (1 - e))
			local spin = CFrame.fromAxisAngle(pc.spin, (1 - e) * 9)
			pc.p.CFrame = CFrame.new(center + out) * spin * pc.r * pc.off
			pc.p.Transparency = t <= 0 and 1 or 0
		end
		for i, sh in shards do
			local t = math.clamp((a - 0.1 - i * 0.02) / 0.6, 0, 1)
			local e = 1 - (1 - t) ^ 2
			local ang = sh.a + (1 - e) * 6
			sh.p.CFrame = CFrame.new(center + CFrame.Angles(0, ang, 0):VectorToWorldSpace(sh.dir) * sh.r * (1 - e)) * CFrame.Angles(now * 3, now * 2, 0)
			sh.p.Transparency = (t > 0 and t < 1) and 0 or 1
		end
		local g = math.clamp(a / 0.9, 0, 1)
		core.Size = Vector3.one * (0.1 + R * 1.6 * g) * (1 + 0.1 * math.sin(now * 30))
		core.CFrame = CFrame.new(center)
		light.Brightness = 5 * g
	end
	function A.Finish()
		burst(center, seam, 30, 10)
		shockwave(center - Vector3.new(0, R, 0), seam, 9, 0.35)
		folder:Destroy()
	end
	function A.Stop() if folder.Parent then folder:Destroy() end end
	return A
end

-- a ghost of the avatar left behind in the air (anime afterimage): neon force-field copies of its parts that fade
local function afterimage(char, color, lite)
	if not char then return end
	local ghost = Instance.new("Folder")
	ghost.Name = "Afterimage"
	ghost.Parent = workspace
	local n = 0
	for _, p in char:GetDescendants() do
		if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" and p.Transparency < 0.9 and p.Size.Magnitude < 8 then
			n += 1
			if lite and n % 2 == 0 then continue end
			local ok, g = pcall(function() return p:Clone() end)
			if ok and g then
				g:ClearAllChildren()
				g.Anchored, g.CanCollide, g.CanQuery, g.CanTouch, g.CastShadow, g.Massless = true, false, false, false, false, true
				g.Material, g.Color, g.Transparency = Enum.Material.ForceField, color, 0.1
				if g:IsA("MeshPart") then g.TextureID = "" end
				g.CFrame = p.CFrame
				g.Parent = ghost
				tween(g, 0.38, { Transparency = 1, Size = g.Size * 1.08 })
			end
		end
	end
	task.delay(0.42, ghost.Destroy, ghost)
end

-- glowing cracks on the floor where the cue ball was struck, with stone chips
local function groundCracks(at, color, k)
	local folder = Instance.new("Folder")
	folder.Name = "ShotCracks"
	folder.Parent = workspace
	local rnd = Random.new()
	local crack = ShotAura.Fx("ShotCrack", color, 0.2, folder)
	local arms = crack and 0 or 6 + math.floor(6 * k)
	if crack then
		local cf = CFrame.new(at) * CFrame.Angles(0, rnd:NextNumber(0, 6.28), 0)
		local s1 = (2.5 + 3.5 * k) / 3
		crack.set(cf, 0.2)
		crack.alpha(0)
		ShotAura.Animate(crack, 1.8, function(a)
			crack.set(cf, 0.2 + (s1 - 0.2) * (1 - (1 - math.min(1, a / 0.12)) ^ 3))
			crack.alpha(math.clamp((a - 0.4) / 0.6, 0, 1))
		end)
	end
	for i = 1, arms do
		local a = (i / arms) * math.pi * 2 + rnd:NextNumber(-0.2, 0.2)
		local p = at
		local len = 2.5 + 3.5 * k
		for j = 1, 3 do
			a += rnd:NextNumber(-0.5, 0.5)
			local step = len / 3 * rnd:NextNumber(0.7, 1.2)
			local q = p + Vector3.new(math.cos(a), 0, math.sin(a)) * step
			local c = Instance.new("Part")
			c.Anchored, c.CanCollide, c.CanQuery, c.CanTouch, c.CastShadow = true, false, false, false, false
			c.Material, c.Color = Enum.Material.Neon, j == 1 and WHITE or color
			c.Size = Vector3.new(0.16 * (4 - j) / 2, 0.05, (q - p).Magnitude + 0.1)
			c.CFrame = CFrame.lookAt((p + q) / 2, q)
			c.Parent = folder
			task.delay(0.6 + j * 0.1, function() if c.Parent then tween(c, 0.9, { Transparency = 1 }) end end)
			p = q
		end
	end
	for _ = 1, 8 + math.floor(10 * k) do
		local chip = Instance.new("Part")
		chip.Anchored, chip.CanCollide, chip.CanQuery, chip.CanTouch, chip.CastShadow = true, false, false, false, false
		chip.Material, chip.Color = Enum.Material.Slate, Color3.fromRGB(60, 55, 70)
		chip.Size = Vector3.one * rnd:NextNumber(0.15, 0.35)
		chip.CFrame = CFrame.new(at)
		chip.Parent = folder
		local d = rnd:NextUnitVector()
		local to = at + Vector3.new(d.X, math.abs(d.Y) + 0.6, d.Z) * rnd:NextNumber(2, 5)
		tween(chip, 0.3, { CFrame = CFrame.new(to) * CFrame.Angles(rnd:NextNumber(0, 6), rnd:NextNumber(0, 6), 0) }).Completed:Once(function()
			if chip.Parent then tween(chip, 0.4, { Position = Vector3.new(to.X, at.Y, to.Z), Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In) end
		end)
	end
	task.delay(2, folder.Destroy, folder)
end

-- The same timeline poses the real avatar on every client. Contact releases the cue ball.
local function windup(start, mine, payload, shot)
	local def = CueFx.Def(payload.cue, payload.dragon)
	local W = payload.impactAt - payload.started
	local approach = ShotPose.ApproachTime(W)
	local who = Players:GetPlayerByUserId(payload.uid)
	local char = who and who.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local real = char and char:FindFirstChild("Cue")
	local animate, resetPose
	if root and hum and hum.Health > 0 then animate, resetPose = ShotPose.Animator(char, payload.slot, payload.stance) end
	local key = Art.CueKey(payload.cue, payload.dragon)
	local prop = anchorPart(CFrame.new(start))
	local appearance = Art.Native(key, prop.CFrame, C.CueScale)
	local native = appearance ~= nil
	if not appearance then appearance = Art.Fallback(key, prop.CFrame, C.CueScale) end
	local side = payload.slot % 2 == 0 and -1 or 1
	local power = math.clamp(payload.power or .4,0,1)
	local accent = C.CueAuraColors[payload.dragon and 31 or payload.cue] or def.inlay
	local drawEnergy = StrikeFX.Draw(prop,accent,C.CueScale,power,payload.cue)
	local style = ShotAura.Style(payload.cue, payload.dragon) -- each cue: its own jump, flips, twists, element and signatures
	do -- pre-warm the Blender FX meshes far below the hall, so the first slash / burst never hitches mid-flip
		for _, n in { "ShotSlash", "ShotShock", "ShotCrown", "ShotBurst", "ShotCrack", "ShotBolt" } do
			local fx = ShotAura.Fx(n, accent, 0.1)
			if fx then fx.set(CFrame.new(0, -500, 0)); fx.alpha(0.98); task.delay(1, fx.p.Destroy, fx.p) end
		end
	end
	local auraFx = ShotAura.Start({ start = start, dir = ShotPose.Dir, root = root, char = char, accent = accent, mine = mine, style = style })
	local cueBall = shot.ball
	if cueBall then cueBall.LocalTransparencyModifier = 1 end -- it is assembled from pieces first
	local build = assembly(start, payload.gold, accent)
	local built = false
	local back, blend, charge, lift, swing, spin = 0, 0, 0, 0, 0, 0
	local flip, tuck, fp, ex = 0, 0, 0, nil
	local bodyP -- S.Body input of the current frame (kept through the follow-through)
	local lockedCue -- the cue CFrame locked into the solved right hand (R15), from the last pose
	local meta = ShotPose.Moves[style.move] or ShotPose.Moves[11] -- this cue's own move
	local bodyPos
	local hidden = false
	local started = false
	local conn
	local leaveVoid
	local beats = {}
	local chargeSound
	if mine and C.Sounds.AuraBuild then -- one long power-up that builds through the whole windup to the hit
		chargeSound = Instance.new("Sound")
		chargeSound.SoundId, chargeSound.Looped, chargeSound.Volume = C.Sounds.AuraBuild, false, 0.75
		chargeSound.PlaybackSpeed = math.clamp(6 / math.max(1, W), 1, 1.6) -- the short shot plays it faster
		chargeSound.SoundGroup = game:GetService("SoundService"):FindFirstChild("SFX")
		chargeSound.Parent = game:GetService("SoundService")
		chargeSound:Play()
	end
	local mid = start - ShotPose.Dir * 4.1
	local stanceCf = typeof(payload.stance) == "CFrame" and payload.stance or (root and root.CFrame) or CFrame.new(mid)
	local feetY = mid.Y - 2.8
	do -- the floor under the stance (the props of the move stand on it)
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		rp.FilterDescendantsInstances = { char, prop }
		local hit = workspace:Raycast(stanceCf.Position, Vector3.new(0, -12, 0), rp)
		if hit then feetY = hit.Position.Y end
	end
	local moveFx = ShotAura.MoveFx({ move = style.move, accent = accent, stance = stanceCf, ball = start, feetY = feetY,
		jump = style.jump, char = char, root = root, lite = not mine, legend = style.legend })
	-- the cue sweeps a glowing disc while the player spins: a neon trail from tip to butt
	local cueTrail
	do
		local half = ShotPose.CueLength * 0.5
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Position, a1.Position = Vector3.new(0, half, 0), Vector3.new(0, -half * 0.6, 0) -- tip .. butt
		a0.Parent, a1.Parent = prop, prop
		cueTrail = Instance.new("Trail")
		cueTrail.Attachment0, cueTrail.Attachment1 = a0, a1
		cueTrail.Lifetime, cueTrail.LightEmission, cueTrail.FaceCamera = 0.28, 1, false
		cueTrail.Color = ColorSequence.new(accent:Lerp(WHITE, 0.5), accent)
		cueTrail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
		cueTrail.Enabled = false
		cueTrail.Parent = prop
	end
	if mine then
		-- the screen goes black for a blink; under it the void goes up around the player, then the veil lifts
		leaveVoid = enterVoid(mid + Vector3.new(0, 4, 0), char, rack)
	end

	local function revealReal()
		if real and real.Parent then real:SetAttribute("LocalCueHidden", nil) end
	end
	local function cleanup()
		if conn then conn:Disconnect(); conn = nil end
		if mine then ShotAura.Focus = nil end
		if resetPose and char and char.Parent then resetPose() end
		if not auraFx.released then auraFx.Stop(); moveFx.stop() end
		if leaveVoid then leaveVoid() end
		if chargeSound then chargeSound:Destroy(); chargeSound = nil end
		build.Stop()
		if cueBall and cueBall.Parent then cueBall.LocalTransparencyModifier = 0 end
		if shot.voidVeil and shot.voidVeil.Parent then shot.voidVeil:Destroy() end
		if shot.cineFx then shot.cineFx(); shot.cineFx = nil end
		revealReal()
		if appearance and not appearance.Parent then appearance:Destroy() end
		prop:Destroy()
		shot.cleanPose = nil
	end
	shot.cleanPose = cleanup
	if animate then
		conn = RunService.PreSimulation:Connect(function()
			if not (char.Parent and hum.Health > 0 and started) then return end
			local ok, res = pcall(animate, back, blend, lift, swing, spin, flip, tuck, ex, bodyP)
			if ok then
				lockedCue = typeof(res) == "CFrame" and res or nil -- the cue sits in the solved hand (place() uses it)
			else -- never freeze in a broken pose: back to normal, the cue follows the timeline alone
				warn("Shot pose failed:", res)
				if conn then conn:Disconnect(); conn = nil end
				lockedCue = nil
				pcall(resetPose)
			end
		end)
		-- watchdog: whatever happens, the avatar is released shortly after the shot's recovery
		task.delay(math.max(0, payload.impactAt - workspace:GetServerTimeNow()) + ShotPose.Recovery + 1.5, function()
			if conn then cleanup() end
		end)
	end
	if mine then
		-- the shot's cinema: four framings blended by smoothsteps, a floaty glide between them (rate 5-8), never closer
		-- than ~6 studs to the ball and never under FOV 50:
		--   opening  3/4 front shot of the player lighting up
		--   air      a wide tracking shot that slowly ARCS round the player (moves that circle pull it further round),
		--            from a low hero angle that looks up more the higher they fly; a touch of handheld drift
		--   wind-up  low 3/4 from behind, framing the player above and the ball below
		--   strike   a slow low dolly to the cue tip and the ball, depth of field racks focus from the player to the ball
		local function sm(x) x=math.clamp(x,0,1) return x*x*(3-2*x) end
		local fromView = cam.CFrame -- the gameplay view: the cinema eases out of it, no cut
		local jump = style.jump
		local dof = Instance.new("DepthOfFieldEffect")
		dof.FarIntensity, dof.NearIntensity, dof.InFocusRadius, dof.FocusDistance = 0, 0, 10, 12
		dof.Parent = Lighting
		local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
		local bloom0 = bloom and bloom.Intensity
		local swingDir = meta.axis == "yaw" and 1 or -1
		local t0 = os.clock()
		shot.cineFx = function() -- restored when the shot ends
			if dof.Parent then tween(dof, 0.5, { FarIntensity = 0 }); task.delay(0.6, dof.Destroy, dof) end
			if bloom and bloom0 then tween(bloom, 0.6, { Intensity = bloom0 }) end
		end
		camFn = function()
			local el = workspace:GetServerTimeNow() - payload.started
			local u = ShotPose.Progress(el, W)
			local ct = os.clock() - t0
			-- the framing follows the body: moves that travel (dash, orbit, portal, ramp) stay in frame
			local cl = math.max(lift, 0)
			local bp = bodyPos or mid
			local flat = mid:Lerp(Vector3.new(bp.X, mid.Y, bp.Z), 0.85)
			local body = flat + Vector3.new(0, 1.2 + cl, 0)
			local w1, w2, w3 = sm((u - .10) / .12), sm((u - .58) / .12), sm((u - .82) / .16)
			local openEye, openAt = mid + Vector3.new(side * 7, 3, 6.4), mid + Vector3.new(0, 1.6, 1.6)
			-- the arc: up to ~50 degrees round the player through the flight (more for the circling moves)
			local arc = side * swingDir * (0.25 + 0.6 * sm((u - .12) / .5)) * (meta.axis == "yaw" and 1.5 or 1)
			local r = 13 + 0.5 * jump
			local airOff = CFrame.Angles(0, arc, 0):VectorToWorldSpace(Vector3.new(side * r, 0, 1.8))
			local airEye = flat + airOff + Vector3.new(0, 1.8 + cl * 0.5, 0) -- below the body: looking up at the flight
			local airAt = flat + Vector3.new(0, 1.4 + cl * 0.95, 1)
			local windEye = flat + Vector3.new(side * 6.4, 2.6 + cl * 0.45, -8.6)
			local windAt = (body + start) / 2
			local push = sm((u - .84) / .16)
			local strikeEye = start + Vector3.new(side * (3.6 - 0.3 * push), 1.7, -5.0 + 0.4 * push)
			local strikeAt = start + Vector3.new(0, 0.5, -0.9)
			local eye = openEye:Lerp(airEye, w1):Lerp(windEye, w2):Lerp(strikeEye, w3)
			local at = openAt:Lerp(airAt, w1):Lerp(windAt, w2):Lerp(strikeAt, w3)
			cam.FieldOfView = 56 - 1.5 * w2 - 4 * w3 + 2 * math.sin(math.clamp((u - .12) / .48, 0, 1) * math.pi)
			-- handheld drift (very small) + a lean into the spins
			local drift = CFrame.Angles(math.noise(ct * 0.6, 3) * 0.012, math.noise(ct * 0.5, 7) * 0.016, 0)
			local roll = math.sin(spin or 0) * 0.035 * w1 * (1 - w2)
			local shotView = CFrame.lookAt(eye, at) * drift * CFrame.Angles(0, 0, roll)
			-- depth of field: the focus rides on the player, then racks to the ball for the strike
			local focus = (eye - body).Magnitude + ((eye - start).Magnitude - (eye - body).Magnitude) * w3
			dof.FocusDistance = focus
			dof.InFocusRadius = 9 - 3 * w3
			dof.FarIntensity = 0.32 * sm(el / 0.8)
			if bloom and bloom0 then bloom.Intensity = bloom0 + 0.25 * sm((u - .1) / .2) + 0.35 * sm((u - .8) / .2) end
			local ease = sm(el / 0.8)
			local rate = 5 + 4 * w3 -- floaty in the air, firmer for the strike
			return ease >= 1 and shotView or fromView:Lerp(shotView, ease), nil, rate
		end
	end
	local function place(release)
		if not appearance then return end
		-- the cue rides with the body (the same jump + spin Delta as the avatar)
		local cf = lockedCue or ShotPose.Delta(stanceCf, lift, spin, flip, ex) * ShotPose.CuePose(start, back, 0, swing)
		if ex and ex.hide then cf = CFrame.new(0, -500, 0) end -- vanished with the body (teleport, portal, shadow)
		prop.CFrame=cf
		drawEnergy(cf,workspace:GetServerTimeNow(),charge,release or 0)
		if native then
			local template = RS.ImportedArt:FindFirstChild(key)
			appearance.CFrame = cf * CFrame.new((template:GetAttribute("Center") or Vector3.zero) * C.CueScale)
		else
			appearance:PivotTo(cf)
			Art.PoseCue(appearance,os.clock(),charge)
		end
	end
	if appearance then appearance.Parent = nil end
	while not shot.cancelled and workspace:GetServerTimeNow() < payload.impactAt do
		local t = workspace:GetServerTimeNow() - payload.started
		back, blend, charge, lift, swing, spin, flip, tuck, fp, ex, bodyP = ShotPose.Timeline(t,W,power,style)
		lift, swing, spin, flip, tuck, fp = lift or 0, swing or 0, spin or 0, flip or 0, tuck or 0, fp or 0
		local u = ShotPose.Progress(t, W)
		bodyPos = (ShotPose.Delta(stanceCf, lift, spin, flip, ex) * stanceCf).Position
		if mine then ShotAura.Focus = bodyPos end
		auraFx.Update(u, lift)
		moveFx.update(u, os.clock(), { ex = ex, lift = lift })
		if u >= .12 and not beats.jump then
			beats.jump = true
			sfx("Jump")
			local feet = mid - Vector3.new(0, 2.8, 0)
			shockwave(feet + Vector3.new(0, .1, 0), accent, 12 + 10 * style.k, .45) -- the take-off kicks a ring off the floor
			if mine then hardShake(.1 + .15 * style.k) end
		end
		-- the move's main rotation (meta.axis): the cue sweeps a light disc, afterimages trail the body and every half
		-- turn a Blender blade of light cuts the plane of the rotation
		local turns = math.abs(meta.turns or 0)
		local airborne = fp > 0.001 and fp < 0.999 and not (ex and ex.hide)
		cueTrail.Enabled = ((u > .16 and u < .60) or u > .86) and not (ex and ex.hide)
		local body = bodyPos
		if airborne and (meta.ghosts or (style.k >= .1 and turns > 0)) then -- afterimages every 1/6 turn
			local n = math.floor(fp * 6 * math.max(turns, 1))
			if n > (beats.ghost or 0) then
				beats.ghost = n
				afterimage(char, style.legend and Color3.fromHSV((n / 12) % 1, .7, 1) or accent, not mine)
			end
		end
		local halves = math.floor(fp * 2 * turns + 0.001)
		if airborne and turns > 0 and halves > (beats.half or 0) then
			beats.half = halves
			local col = style.legend and Color3.fromHSV((halves / 8) % 1, .7, 1) or accent:Lerp(WHITE, .25)
			local plane
			if meta.axis == "roll" then
				plane = CFrame.fromMatrix(body, stanceCf.LookVector, Vector3.yAxis) * CFrame.Angles(ex and ex.roll or 0, 0, 0)
			elseif meta.axis == "spin" or meta.axis == "yaw" then
				plane = CFrame.fromMatrix(body, Vector3.yAxis, stanceCf.RightVector) * CFrame.Angles(spin + (ex and (ex.yaw + ex.orbit) or 0), 0, 0)
			else
				plane = CFrame.fromMatrix(body, stanceCf.RightVector, Vector3.yAxis) * CFrame.Angles(-flip, 0, 0)
			end
			local blade = ShotAura.Fx("ShotSlash", col, 0.6)
			if blade then
				local s1 = 1.1 + 0.9 * style.k
				ShotAura.Animate(blade, .42, function(a2, fx)
					local e = 1 - (1 - a2) ^ 3
					fx.set(plane * CFrame.Angles(-e * 2.2, 0, 0), 0.6 + (s1 - 0.6) * e)
					fx.alpha(a2 ^ 1.4)
				end)
			end
			burst(body, accent:Lerp(WHITE, .3), 6 + math.floor(14 * style.k), 14)
			if halves % 2 == 1 then sfx("Spin") end -- one whoosh per full turn
			if mine then hardShake(.05 + .08 * style.k) end
		end
		-- the strike: one big blade of light along the cue's whip down to the ball
		if u >= .87 and not beats.slash then
			beats.slash = true
			local blade = ShotAura.Fx("ShotSlash", style.legend and Color3.fromHSV(os.clock() % 1, .7, 1) or accent, 1)
			if blade then
				local plane = CFrame.fromMatrix(body + ShotPose.Dir * 0.6, stanceCf.RightVector, Vector3.yAxis)
				local s1 = 1.3 + 0.9 * style.k
				ShotAura.Animate(blade, .34, function(a2, fx)
					local e = 1 - (1 - a2) ^ 2
					fx.set(plane * CFrame.Angles(-0.6 - e * 1.4, 0, 0), s1 * (0.8 + 0.2 * e))
					fx.alpha(math.clamp((a2 - .35) / .65, 0, 1) ^ 1.2)
				end)
			end
			sfx("Spin")
		end
		if u >= .31 and not beats.assemble then beats.assemble = true; sfx("Assemble") end
		local a = math.clamp((u - .30) / .48, 0, 1)
		if not built then
			build.Update(a)
			if a >= 1 then
				built = true
				build.Finish()
				if cueBall and cueBall.Parent then cueBall.LocalTransparencyModifier = 0 end
				if mine then doFlash(WHITE, .18, .12) end
			end
		end
		if mine then hardShake(auraFx.shake or 0) end
		started = t >= 0
		if t >= approach then
			if not hidden then
				hidden = true
				if real and real.Parent then real:SetAttribute("LocalCueHidden", true) end
				if appearance then appearance.Parent = prop; CueFx.Apply(prop,payload.cue,def,C.CueScale) end
			end
			place()
		end
		if hum and (not char.Parent or hum.Health <= 0) then
			cleanup()
			while workspace:GetServerTimeNow() < payload.impactAt do RunService.RenderStepped:Wait() end
			return
		end
		RunService.RenderStepped:Wait()
	end
	if shot.cancelled then cleanup(); return end
	if not built then
		built = true
		build.Finish()
		if cueBall and cueBall.Parent then cueBall.LocalTransparencyModifier = 0 end
	end
	back, blend, charge, lift, swing, spin = -.30, 1, .16, 0, 0, 0
	flip, tuck, ex = 0, 0, nil
	if not hidden and appearance then
		if real and real.Parent then real:SetAttribute("LocalCueHidden", true) end
		appearance.Parent = prop
	end
	place(1)
	local tip = start - ShotPose.Dir * R
	sfx("Hit")
	sfx("Impact")
	if chargeSound then -- the power-up fades under the impact instead of cutting off
		local cs = chargeSound
		chargeSound = nil
		tween(cs, 0.35, { Volume = 0 }).Completed:Once(function() cs:Destroy() end)
	end
	auraFx.Release()
	moveFx.release()
	if shot.cineFx then local f = shot.cineFx; shot.cineFx = nil; task.delay(0.3, f) end -- focus pulls back for the chase
	if mine then -- impact frame (stark black-and-white), the white flash covers leaving the void, colour snaps back
		cc.Saturation, cc.Contrast, cc.Brightness, cc.TintColor = -1, 1.2, 0.15, WHITE
		doFlash(WHITE, .65, .32)
		task.delay(0.06, function() if leaveVoid then leaveVoid() end end)
		task.delay(0.08, function()
			cc.Saturation, cc.Contrast, cc.Brightness = 0.45, 0.1, 0.06
			tween(cc, 0.8, { Saturation = 0, Contrast = 0, Brightness = 0 })
		end)
		task.delay(0.1, function()
			shockwave(start - Vector3.new(0, 0.9, 0), accent, 22, 0.45)
			shockwave(start - Vector3.new(0, 0.9, 0), WHITE, 34, 0.6)
		end)
		hardShake(0.35 + 0.3 * style.k)
		if style.legend then -- Legend: a rainbow strobe, six colour waves and the biggest shake in the game
			for i = 1, 6 do
				task.delay(0.1 + i * 0.09, function()
					local c = Color3.fromHSV((i / 6) % 1, 0.8, 1)
					doFlash(c, .4, .12)
					shockwave(start - Vector3.new(0, 0.9, 0), c, 30 + i * 9, 0.55)
				end)
			end
			task.delay(0.12, function()
				cc.TintColor = Color3.fromRGB(255, 200, 255)
				tween(cc, 1.2, { TintColor = WHITE })
			end)
			hardShake(1.2)
		end
	end
	groundCracks(start - Vector3.new(0, R - 0.02, 0), accent, style.k)
	do -- the landing happens on the contact frame: the feet hit the floor as the tip hits the ball
		sfx("Land")
		local feet = mid - Vector3.new(0, 2.8, 0)
		local sz = 0.55 + 0.45 * style.k
		shockwave(feet + Vector3.new(0, .1, 0), accent, 18 * sz, .5)
		if style.k >= .3 then task.delay(.08, function() shockwave(feet + Vector3.new(0, .15, 0), WHITE, 26 * sz, .6) end) end
		burst(feet + Vector3.new(0, .4, 0), accent:Lerp(WHITE, .4), 10 + math.floor(24 * style.k), 12)
		local floorY = start.Y - R + 0.02
		ShotAura.Pop("ShotCrown", accent, CFrame.new(start.X, floorY, start.Z), 0.4, 1.8 + 1.6 * style.k, .55, .6)
		ShotAura.Pop("ShotCrown", accent:Lerp(WHITE, .4), CFrame.new(feet.X, feet.Y, feet.Z), 0.5, 1.4 + 1.2 * style.k, .5, -.6)
	end
	StrikeFX.Contact(tip,ShotPose.Dir,accent,power,payload.cue)
	burst(tip,WHITE,16,6)
	burst(start,accent:Lerp(WHITE,.22),18+math.floor(power*18),12+power*6)
	if mine then
		hardShake(.12)
		shot.contactView=cam.CFrame
		shot.contactFov=cam.FieldOfView
		skipBtn.Visible=true
	end
	task.spawn(function()
		task.wait(0.06 + 0.08 * style.k) -- hit-stop: the pose holds on the contact frame for a beat
		local t0 = os.clock()
		repeat
			local release
			back,blend,release=ShotPose.FollowThrough(os.clock()-t0)
			charge=0
			place(release)
			RunService.RenderStepped:Wait()
		until blend <= 0 or not root or not root.Parent or shot.cancelled
		cleanup()
	end)
end

-- ===== The shot =====
local function setLuck(v) -- the number is written every frame while the ball rolls
	luckLabel.Text = "LUCK ×" .. C.LuckText(v)
	luckGrad.Enabled = v >= 5
	luckLabel.TextColor3 = v >= 5 and WHITE or C.UI.Title
end
-- The shown luck never jumps: it counts up ×1.00, ×1.01, ×1.02 ... towards the target. The further behind and the
-- bigger the luck, the faster it climbs (multiplicative speed), so huge values still arrive in a couple of seconds.
local luckShown, luckTarget, luckClock = 1, 1, os.clock()
local function luckStep(dt)
	local now = os.clock()
	dt, luckClock = dt or math.min(0.1, now - luckClock), now
	if luckShown >= luckTarget then return true end
	local gap = math.log10(luckTarget / luckShown)
	local rate = 0.35 + 1.6 * gap + 0.25 * math.log10(luckShown + 1)
	luckShown = math.min(luckTarget, math.max(luckShown + 0.01, luckShown * (1 + rate * dt)))
	setLuck(luckShown)
	return luckShown >= luckTarget
end
local function showLuck(v, lucky) -- a new target (a table was crossed): pop, the number keeps counting up
	luckTarget = math.max(luckTarget, v)
	pop(luckScale, lucky and 1.8 or 1.25)
end

local function playThrow(p, context)
	local slot, dist, tid = p.slot, p.dist, p.tid
	local it = { id = p.id, section=p.section,design=p.design,v=p.v }
	local ch = C.Balls[it.id]
	local rcol = C.Rarities[ch.rarity][2]
	local mine = p.uid == plr.UserId
	local full = p.full
	local A = C.AnimOf(full)
	if mine then _G.ShotReadyAt = p.started + C.ThrowTime(dist, p.full) + C.ThrowCooldown end
	local x = 0
	local start = ShotPose.Ball(slot)
	local b = ball(p.gold and GOLD or WHITE, R * 2, CFrame.new(start))
	context.ball = b
	context.slot = slot
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position, a0.Parent, a1.Parent = Vector3.new(0, 0.7, 0), Vector3.new(0, -0.7, 0), b, b
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1, trail.LightEmission = a0, a1, 1
	trail.Lifetime, trail.Transparency, trail.Parent = 0.6, NumberSequence.new(0.1, 1), b
	local aura = emitter(b, {
		Speed = NumberRange.new(1, 3), SpreadAngle = Vector2.new(180, 180), Lifetime = NumberRange.new(0.3, 0.6),
		Size = NumberSequence.new(0.9, 0), Transparency = NumberSequence.new(0.2, 1),
	})
	if p.gold then -- Golden Ball pass: gold sparkles
		emitter(b, {
			Color = ColorSequence.new(GOLD, WHITE), Rate = 25, Speed = NumberRange.new(0.5, 1.5), SpreadAngle = Vector2.new(180, 180),
			Lifetime = NumberRange.new(0.4, 0.8), Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0.35), NumberSequenceKeypoint.new(1, 0) }),
		})
	end
	local function themeAt(z)
		local tbl = C.Tables[zoneAt(z)]
		trail.Color = ColorSequence.new(p.gold and GOLD or WHITE, tbl[2])
		aura.Color = ColorSequence.new(tbl[2], WHITE)
		return tbl
	end
	themeAt(start.Z)
	local luckyAt = {}
	for _, k in p.lucky do luckyAt[k] = true end

	if mine then
		local character=plr.Character
		local root=character and character:FindFirstChild("HumanoidRootPart")
		if root then context.homeOffset=cam.CFrame.Position-(root.Position+Vector3.new(0,2.15,0)) end
		context.homeFov=cam.FieldOfView
		setCinema(true)
		luckShown, luckTarget, luckClock = 1, 1, os.clock() -- table luck: x1.00 at the start of the long table
		setLuck(1)
		pop(luckScale, 1.25)
	end
	local power = math.clamp(dist / T.Length, 0, 1)
	windup(start, mine, p, context)
 if context.cancelled then return end
	aura.Rate = 40
	do -- a long comet tail in the cue's aura colour for the first second of the roll
		local accent = C.CueAuraColors[p.dragon and 31 or p.cue] or WHITE
		trail.Lifetime, trail.WidthScale = 1.1, NumberSequence.new(1.6, 0.2)
		trail.Color = ColorSequence.new(WHITE, accent)
		local comet = emitter(b, { Color = ColorSequence.new(WHITE, accent), Rate = 60, Speed = NumberRange.new(0.5, 2), SpreadAngle = Vector2.new(180, 180),
			Lifetime = NumberRange.new(0.4, 0.8), Size = NumberSequence.new(0.8, 0) })
		task.delay(1.1, function()
			comet.Rate = 0
			if not b.Parent then return end
			trail.Lifetime, trail.WidthScale = 0.6, NumberSequence.new(1)
			themeAt(b.Position.Z)
		end)
	end

	-- 2. Flight over the tables
	local roll = C.RollTime(dist, full)
	local zone = math.clamp(math.ceil(dist / zoneLen), 1, N)
	local endZ = math.clamp(T.StartZ + dist, start.Z + 4, T.StartZ + T.Length - R) -- same zone as the server picked
	local impactZ = RACK_Z - R - RR
	local aimAtRack = rack ~= nil and endZ >= impactZ
	local broke, lastZone = false, 1
	local escort
	local rot, lastX, lastZ = CFrame.new(), x, start.Z
	-- the roll and the slide run on this clock: the server's, or ×8 once Skip is pressed (own shot)
	local clock, clockAt, rate, ff = workspace:GetServerTimeNow() - p.impactAt, os.clock(), 1, nil
	local function tick()
		local now = os.clock()
		local dt = math.min(.1, now - clockAt)
		clockAt = now
		if mine and skip and not context.cancelled then
			if not ff then ff = fastForward(); context.ff = ff end
			rate = math.min(8, rate + dt * 50)
			clock += dt * rate
		else
			clock = workspace:GetServerTimeNow() - p.impactAt
		end
		return clock, dt
	end
	if mine then
		camFn = function()
			local bp = b.Position
			local elapsed=clock
            local mix=math.clamp((elapsed-.38)/.74,0,1)
            local offset=Vector3.new(0,13,-14):Lerp(Vector3.new(0,6,-13),mix)
            local pursuit=CFrame.lookAt(bp+offset,bp+Vector3.new(0,0,11))
            if elapsed<.6 and context.contactView then -- a soft pull back from the strike to the chase
                local f=math.clamp(elapsed/.6,0,1)
                local ease=f*f*(3-2*f)
                cam.FieldOfView=(context.contactFov or 40)+(76-(context.contactFov or 40))*ease
                return context.contactView:Lerp(pursuit,ease)
            end
            return pursuit
		end
	end
	repeat
		local el, dt = tick()
		local t = math.clamp(el / roll, 0, 1)
		local seconds=t*roll
        local approachEnd=math.min(endZ,impactZ+1)
        local z
        if not aimAtRack then
            z=start.Z+(endZ-start.Z)*(1-(1-t)^2)
        elseif seconds<.24 then
            z=start.Z+(impactZ-start.Z)*seconds/.24
        elseif seconds<.72 then
            z=impactZ+(approachEnd-impactZ)*(seconds-.24)/.48
        else
            local exit=math.clamp((seconds-.72)/(roll-.72),0,1)
            z=approachEnd+(endZ-approachEnd)*(1-(1-exit)^2)
        end
        local ballX=0
        local step = Vector3.new(ballX - lastX, 0, z - lastZ)
		if step.Magnitude > 0 then
			rot = CFrame.fromAxisAngle(Vector3.yAxis:Cross(step.Unit), step.Magnitude / R) * rot
		end
		lastX, lastZ = ballX, z
		b.CFrame = CFrame.new(ballX, start.Y, z) * rot
		if aimAtRack and not broke and z >= impactZ then
			broke = true
			escort = escortRack(zone)
			if not escort then breakRack(math.max(power, 0.3)) end
		end
		if escort then escort.Update(t, z) end
		if mine then -- live luck: grows smoothly between the server's per-table values as the ball moves
			luckTarget = math.max(luckTarget, C.LuckAt(1, math.min(z - T.StartZ, dist))) -- the tables' fixed ranges
			luckStep(ff and dt * rate or nil)
		end
		local zn = zoneAt(z)
		if zn ~= lastZone then -- entering a new table: the luck of the table just crossed is added
			local crossed = zn - 1
			lastZone = zn
			local tbl = themeAt(z)
			aura.Rate = 40 + zn
            aura.SpreadAngle=Vector2.new(38+(zn%5)*22,45+(zn%4)*26)
            aura.Acceleration=Vector3.new(0,2+(zn%7)*1.5,0)
            trail.Lifetime=.28+zn*.006
			if mine and p.track[crossed] then pop(luckScale, 1.25) end
			if mine and (full or zn == zone) then -- the short version only announces the final table
				doFlash(tbl[2], ff and 0.18 or 0.35, ff and 0.15 or 0.35)
				if not ff then
					cam.FieldOfView = 90
					tween(cam, 0.5, { FieldOfView = 80 }, Enum.EasingStyle.Quart)
				end
				tween(cc, 0.3, { TintColor = tbl[2]:Lerp(WHITE, 0.75) })
				showBanner("TABLE " .. zn .. "  " .. string.upper(tbl[1]) .. "  LUCK ×" .. string.format("%.2g", C.TableGain(zn)), tbl[2])
				sfx("Click")
			end
		end
		RunService.RenderStepped:Wait()
	until t >= 1 or context.cancelled
	if escort then escort.Finish() end
 if context.cancelled then return end
	local tableL = C.LuckAt(1, dist)
	local finalL = math.min(C.MaxLuck, tableL * (p.luck0 or 1)) -- the cue multiplies the table luck when the ball drops
	if mine then
		luckShown, luckTarget = finalL, finalL
		setLuck(finalL)
		if (p.luck0 or 1) > 1 and not skip then
			showBanner("CUE BONUS  ×" .. C.LuckText(p.luck0), C.UI.Title)
		end
		pop(luckScale, 1.3)
	end

	-- Follow the ball into the pocket while keeping the stage exposed.
	local side = slot%2==0 and 1 or -1
	local pocket = Vector3.new(side * pocketX, start.Y, T.StartZ + (zone - 0.5) * zoneLen)
	if mine then
		camFn = function()
			return CFrame.lookAt(pocket + Vector3.new(-side * 8, 7, -9), pocket)
		end
		tween(cam, A.Slide, { FieldOfView = 34 }, Enum.EasingStyle.Sine)
		tween(blur, A.Slide, { Size = full and 6 or 2 })
	end
	local from = b.Position
	repeat
		local el = tick()
		local t = math.clamp((el - roll) / A.Slide, 0, 1)
		b.CFrame = CFrame.new(from:Lerp(pocket, t * t * (3 - 2 * t))) * rot
		RunService.RenderStepped:Wait()
	until t >= 1 or context.cancelled
 if context.cancelled then return end
	b:SetAttribute("Tint", rcol)
	drop(b, pocket)
	shockwave(pocket - Vector3.new(0, 0.9, 0), rcol, 12, 0.5)

	if not mine then
		if _G.Toast then _G.Toast(C.ItemName(it) .. "  " .. C.Rarities[ch.rarity][1], rcol) end
		return
	end
	-- stay on the pocket while the ball sinks in (burst, shockwave), then cut to the scene under a short black veil
	local cut = frame({ Name = "SceneCut", BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, ZIndex = 8 })
	context.sceneCut = cut
	if not skip then
		local hold = os.clock()
		while os.clock() - hold < (full and 0.9 or 0.55) and not skip and not context.cancelled do RunService.RenderStepped:Wait() end
		tween(cut, 0.22, { BackgroundTransparency = 0 }).Completed:Wait()
	elseif ff then -- fast-forwarded: a beat on the drop in the rarity colour, then a quick fade to black
		doFlash(rcol, .45, .4)
		task.wait(.32)
		ff()
		if not context.cancelled then tween(cut, 0.16, { BackgroundTransparency = 0 }).Completed:Wait() end
	end
	if context.ff then context.ff(); context.ff = nil end
	clearShotEffects()
	task.delay(0.12, function() if cut.Parent then tween(cut, 0.35, { BackgroundTransparency = 1 }) end end)
	task.delay(1.2, function() if cut.Parent then cut:Destroy() end end)
	if not skip then
		local Scenes = require(RS.Shared.RevealScenes)
		local ctx = {
			skipped=function() return skip or context.cancelled end,
			sound=sfx, shake=function() end,
			flash=function(color,strength,seconds) doFlash(color,math.min(.22,strength),math.min(.26,seconds)) end,
			ballOdds=C.BallOdds(it),
			stage=function(folder) context.stage=folder end,
			present=function(prize,restore) presentReward(it,context,prize,restore) end,
		}
		local play = it.section == #C.Tables and Scenes.Finale or Scenes.Play
		local ok, err = pcall(play, it, ctx)
		if not ok then warn("Reveal scene failed:", err) end
		if context.stage then context.stage:Destroy(); context.stage=nil end
	end
	if not context.presented and not context.cancelled then
		if context.card then context.card:Destroy(); context.card=nil end
		presentReward(it,context)
	end
end

local function clearShot(context)
 if context.death then context.death:Disconnect() end
	if context.cleanPose then context.cleanPose() end
	if context.ball and context.ball.Parent then context.ball:Destroy() end
	if context.card then context.card:Destroy() end
	if context.stage then context.stage:Destroy() end
    if context.returnVeil then context.returnVeil:Destroy() end
	if context.ff then context.ff(); context.ff = nil end
	if context.sceneCut and context.sceneCut.Parent then context.sceneCut:Destroy() end
	if activeShot == context then
		setCinema(false,context.homeFov)
		activeShot = nil
	end
end

plr.CharacterRemoving:Connect(function()
	if activeShot then
		activeShot.cancelled = true
		skip = true
	end
end)

Fx.OnClientEvent:Connect(function(kind, p)
	if kind ~= "Throw" then return end
	local mine = p.uid == plr.UserId
	if mine and activeShot then return end
	if not mine and workspace:GetServerTimeNow() > p.impactAt + C.ThrowTime(p.dist, p.full) then return end
	local context = {}
	if mine then
        activeShot = context
        local char = plr.Character
        local humanoid = char and char:FindFirstChildOfClass("Humanoid")
        if humanoid and humanoid.Health > 0 then
            context.death = humanoid.Died:Once(function()
                context.cancelled, skip = true, true
            end)
        else
            activeShot = nil
            return
        end
    end
	local ok, err = xpcall(playThrow, debug.traceback, p, context)
	if not ok then
		warn("Shot animation failed:", err)
		if mine and not context.cancelled then
			pcall(function()
				if context.card then context.card:Destroy(); context.card=nil end
				presentReward({id=p.id,section=p.section,design=p.design,v=p.v},context)
			end)
		end
	end
	-- On success, the observer's pocket animation owns its ball until the drop finishes.
	if ok and not context.cancelled then context.ball = nil end
	if ok and context.cleanPose and not context.cancelled then context.cleanPose = nil end
	clearShot(context)
end)
