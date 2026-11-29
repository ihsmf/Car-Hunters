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
	local goal, snap = camFn(dt)
	cameraBase = (snap or not cameraBase) and goal or cameraBase:Lerp(goal, 1 - math.exp(-dt * 12))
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
	tween(viewport,.34,{ImageTransparency=.35},Enum.EasingStyle.Sine)
	pause(.25)
	if context.cancelled then return end
	-- The scenes are thousands of studs apart. Match-cut under the light while keeping the same prize on-screen.
	if context.stage then context.stage.Parent=nil end
 if context.restoreLighting then context.restoreLighting() end
	local home=homePose(context,0)
	if not home then return end
	cam.CFrame=home
	cam.FieldOfView=math.clamp((context.homeFov or 70)+7,30,93)
	tween(veil,.44,{BackgroundTransparency=1},Enum.EasingStyle.Sine)
	tween(viewport,.40,{ImageTransparency=1,Size=UDim2.fromOffset(viewport.AbsoluteSize.X*.64,viewport.AbsoluteSize.Y*.64)},Enum.EasingStyle.Sine)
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
	if stagePrize and stagePrize.Parent then
		for _, obj in stagePrize:GetDescendants() do
			if obj:IsA("BasePart") then obj.LocalTransparencyModifier=1 end
			if obj:IsA("ParticleEmitter") then obj.Enabled=false; obj:Clear() end
		end
	end
	-- These subtle world-only effects leave colour and exposure untouched.
	tween(blur, .36, {Size=7})
	Showcase.Show({
		config=C, item=it, ballArt=BallArt, renderStep=RunService.RenderStepped,
		playerGui=fxGui.Parent,
		onGui=function(g) context.card=g end,
		cancelled=function() return context.cancelled end,
        transition=function(...) returnToPlayer(context,...) end,
	})
	context.card=nil
	context.presented=true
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
	-- signature shot: the aura charges up through the windup and explodes on contact (ShotAura)
	local auraFx = ShotAura.Start({ start = start, dir = ShotPose.Dir, root = root, accent = accent, mine = mine,
		tier = payload.dragon and 0.6 or math.clamp(((payload.cue or 1) - 1) / math.max(1, #C.Cues - 1), 0, 1) })
	local back, blend, charge = 0, 0, 0
	local hidden = false
	local started = false
	local conn

	local function revealReal()
		if real and real.Parent then real:SetAttribute("LocalCueHidden", nil) end
	end
	local function cleanup()
		if conn then conn:Disconnect(); conn = nil end
		if resetPose and char and char.Parent then resetPose() end
		if not auraFx.released then auraFx.Stop() end
		revealReal()
		if appearance and not appearance.Parent then appearance:Destroy() end
		prop:Destroy()
		shot.cleanPose = nil
	end
	shot.cleanPose = cleanup
	if animate then
		conn = RunService.PreSimulation:Connect(function()
			if char.Parent and hum.Health > 0 and started then animate(back, blend) end
		end)
	end
	if mine then
		-- four shots blended smoothly: a low hero angle from the table up at the player, a wide orbit while the
		-- aura builds, a dive behind the cue for the implosion, an extreme close-up on the tip for the hit
		local mid=start-ShotPose.Dir*4.1
		local a0=math.atan2(-3.1,side*8.8)
		local function sm(x) x=math.clamp(x,0,1) return x*x*(3-2*x) end
		camFn = function()
			local t = math.clamp((workspace:GetServerTimeNow() - payload.started) / W,0,1)
			local h=sm(t/.24)
			local heroEye=start+Vector3.new(side*(2.6-1.2*h),0.9+0.5*h,1.9+0.6*h)
			local heroAt=mid+Vector3.new(0,2.2+0.3*h,0)
			local o=sm((t-.2)/.42)
			local a=a0-side*.85*o
			local r=9.4-1.6*o
			local orbitEye=mid+Vector3.new(math.cos(a)*r,4.6-1.2*o,math.sin(a)*r)
			local orbitAt=mid+Vector3.new(0,.6,0)
			local diveEye=start+Vector3.new(side*3.75,1.43,-4.8)
			local diveAt=start-ShotPose.Dir*.32
			local closeEye=start+Vector3.new(side*1.5,0.6,-2.3)
			local w1,w2,w3=sm((t-.2)/.12),sm((t-.62)/.16),sm((t-.86)/.07)
			local eye=heroEye:Lerp(orbitEye,w1):Lerp(diveEye,w2):Lerp(closeEye,w3)
			local at=heroAt:Lerp(orbitAt,w1):Lerp(diveAt,w2):Lerp(start,w3)
			cam.FieldOfView=(50+10*w1-12*w2-10*w3)*(1-0.06*math.sin(t*math.pi*8)*w1*(1-w2))
			return CFrame.lookAt(eye,at)
		end
	end
	local function place(release)
		if not appearance then return end
		local cf = ShotPose.Cue(start, back)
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
		back, blend, charge = ShotPose.Timeline(t,W,power)
		local u = math.clamp(t / W, 0, 1)
		auraFx.Update(u)
		if mine then -- time stops: the world drains of colour while the shot charges, almost grey in the implosion
			local f = math.clamp(u / 0.2, 0, 1)
			f = f * f * (3 - 2 * f)
			local storm, implode = auraFx.storm or 0, auraFx.implode or 0
			cc.Saturation = -0.45 * f - 0.47 * implode
			cc.Contrast = 0.1 * f + 0.15 * storm + 0.1 * implode
			cc.Brightness = -0.06 * storm - 0.06 * implode
			cc.TintColor = WHITE:Lerp(accent, 0.12 * storm * (1 - implode))
			hardShake(auraFx.shake or 0)
		end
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
	back, blend, charge = -.30, 1, .16
	if not hidden and appearance then
		if real and real.Parent then real:SetAttribute("LocalCueHidden", true) end
		appearance.Parent = prop
	end
	place(1)
	local tip = start - ShotPose.Dir * R
	sfx("Hit")
	auraFx.Release()
	if mine then -- impact frame (a flash of stark black-and-white), then the colour snaps back over-saturated
		cc.Saturation, cc.Contrast, cc.Brightness, cc.TintColor = -1, 1.2, 0.15, WHITE
		task.delay(0.08, function()
			cc.Saturation, cc.Contrast, cc.Brightness = 0.5, 0.1, 0.08
			tween(cc, 0.8, { Saturation = 0, Contrast = 0, Brightness = 0 })
		end)
		shockwave(start - Vector3.new(0, 0.9, 0), accent, 22, 0.45)
		task.delay(0.1, function() shockwave(start - Vector3.new(0, 0.9, 0), WHITE, 34, 0.6) end)
		hardShake(0.6)
	end
	StrikeFX.Contact(tip,ShotPose.Dir,accent,power,payload.cue)
	burst(tip,WHITE,16,6)
	burst(start,accent:Lerp(WHITE,.22),18+math.floor(power*18),12+power*6)
	if mine then
		doFlash(accent:Lerp(WHITE,.7),.35,.22)
		hardShake(.12)
		shot.contactView=cam.CFrame
		shot.contactFov=cam.FieldOfView
		skipBtn.Visible=true
	end
	task.spawn(function()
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
	local rot, lastX, lastZ = CFrame.new(), x, start.Z
	if mine then
		camFn = function()
			local bp = b.Position
			local elapsed=workspace:GetServerTimeNow()-p.impactAt
            local mix=math.clamp((elapsed-.38)/.74,0,1)
            local offset=Vector3.new(0,13,-14):Lerp(Vector3.new(0,6,-13),mix)
            local pursuit=CFrame.lookAt(bp+offset,bp+Vector3.new(0,0,11))
            if elapsed<.46 and context.contactView then
                local f=math.clamp(elapsed/.46,0,1)
                local ease=f*f*(3-2*f)
                cam.FieldOfView=(context.contactFov or 40)+(76-(context.contactFov or 40))*ease
                return context.contactView:Lerp(pursuit,ease)
            end
            return pursuit
		end
	end
	repeat
		local t = mine and skip and 1 or math.clamp((workspace:GetServerTimeNow() - p.impactAt) / roll, 0, 1)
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
			breakRack(math.max(power, 0.3))
		end
		if mine then -- live luck: grows smoothly between the server's per-table values as the ball moves
			luckTarget = math.max(luckTarget, C.LuckAt(1, math.min(z - T.StartZ, dist))) -- the tables' fixed ranges
			luckStep(skip and 99 or nil)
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
				doFlash(tbl[2], 0.35, 0.35)
				cam.FieldOfView = 90
				tween(cam, 0.5, { FieldOfView = 80 }, Enum.EasingStyle.Quart)
				tween(cc, 0.3, { TintColor = tbl[2]:Lerp(WHITE, 0.75) })
				showBanner("TABLE " .. zn .. "  " .. string.upper(tbl[1]) .. "  LUCK ×" .. string.format("%.2g", C.TableGain(zn)), tbl[2])
				sfx("Click")
			end
		end
		RunService.RenderStepped:Wait()
	until t >= 1 or context.cancelled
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
		local t = mine and skip and 1 or math.clamp((workspace:GetServerTimeNow() - p.impactAt - roll) / A.Slide, 0, 1)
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
	end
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
