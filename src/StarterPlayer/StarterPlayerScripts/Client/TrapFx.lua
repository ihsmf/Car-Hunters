-- Throw + car reveal cinematic. Visual only: the server already decided the result.
-- v26: VoidStage plays the throw in a black void (podium spin, rarity aura, the car bursts out, void road race), then
-- the headlight reveal over black. The v22 garage-lift cinematic below (classic) stays as
-- the fallback when the void stage fails before the reveal.
-- No transparent neon geometry: light comes from PointLights/SpotLights, sparks/dust from particle emitters,
-- the rarity colour from a Highlight outline, punch from ColorCorrection/Bloom/DepthOfField.
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CarConfig = require(Shared:WaitForChild("CarConfig"))
local BaseLayout = require(Shared:WaitForChild("BaseLayout"))
local PartVisual = require(Shared:WaitForChild("PartVisual"))
local Cine = require(script.Parent:WaitForChild("CineFx"))
local CarPreload = require(script.Parent:WaitForChild("CarPreload"))
local VoidStage = require(script.Parent:WaitForChild("VoidStage"))

local TrapFx = {}
local sfx
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local function play(name)
	if sfx then
		sfx(name)
	end
end

-- showcase hooks set by the controller: Reveal(res, onClosed), HideReveal()
function TrapFx.SetReveal(show, hide)
	TrapFx.Reveal, TrapFx.HideReveal = show, hide
end

function TrapFx.SetSfx(fn)
	sfx = fn
end

-- cinematic mode hook (UI.SetCinematic): hides the HUD, closes panels, blocks prompts + movement
local cinema = function() end
function TrapFx.SetCinematic(fn)
	cinema = fn
end

local function tw(o, t, props, style, dir)
	local x = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	x:Play()
	return x
end

local function anchor(cf)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Transparency = 1
	p.Size = Vector3.one
	p.CFrame = typeof(cf) == "CFrame" and cf or CFrame.new(cf)
	p.Parent = Workspace
	return p
end

local function emitter(parent, o)
	local e = Instance.new("ParticleEmitter")
	e.Texture = o.texture or SPARK
	e.Color = ColorSequence.new(o.c1, o.c2 or o.c1)
	e.LightEmission = o.light or 0.5
	e.Size = NumberSequence.new(o.s1 or 0.6, o.s2 or 0)
	e.Transparency = NumberSequence.new(o.t1 or 0, 1)
	e.Lifetime = NumberRange.new(o.life or 0.6, (o.life or 0.6) * 1.5)
	e.Speed = NumberRange.new(o.speed or 10, (o.speed or 10) * 1.6)
	e.SpreadAngle = o.spread or Vector2.new(180, 180)
	e.Acceleration = o.acc or Vector3.zero
	e.Drag = o.drag or 3
	e.Rate = o.rate or 0
	e.ZOffset = 1
	e.Parent = parent
	return e
end

local function burst(pos, o, count)
	local a = anchor(pos)
	local e = emitter(a, o)
	e:Emit(count)
	task.delay(3, function()
		a:Destroy()
	end)
end

-- dust ring flat on the floor
local function dustRing(pos, color, count)
	local a = anchor(CFrame.new(pos))
	local e = emitter(a, { texture = SMOKE, c1 = color, s1 = 1.8, s2 = 4.5, t1 = 0.35, life = 0.9, speed = 18, spread = Vector2.new(0, 180), drag = 6, light = 0 })
	e.EmissionDirection = Enum.NormalId.Front
	e.Orientation = Enum.ParticleOrientation.FacingCamera
	a.CFrame = CFrame.new(pos) * CFrame.Angles(math.pi / 2, 0, 0)
	e:Emit(count)
	task.delay(2.5, function()
		a:Destroy()
	end)
end

local function findBase(idx)
	local map = Workspace:FindFirstChild("GeneratedMap")
	local bases = map and map:FindFirstChild("Bases")
	return bases and bases:FindFirstChild(string.format("Base%02d", idx), true)
end

-- smooth camera: every frame the camera eases toward camTarget
local camTarget, camConn, camCur
local function camStart(cam)
	camTarget = cam.CFrame
	camCur = cam.CFrame
	camConn = RunService.RenderStepped:Connect(function(dt)
		camCur = camCur:Lerp(camTarget, 1 - math.exp(-dt * 5))
		cam.CFrame = camCur
	end)
end
local function camStop()
	if camConn then
		camConn:Disconnect()
		camConn = nil
	end
end

local function effect(class, props)
	local e = Instance.new(class)
	for k, v in pairs(props) do
		e[k] = v
	end
	e.Parent = Lighting
	return e
end

-- one cinematic at a time: later ones wait in a queue
local busy, queue = false, {}
local current -- ctx of the running cinematic

local function check(ctx)
	if ctx.aborted then
		error("aborted", 0)
	end
end

-- the showcase card (UI.ShowReveal); returns once it is closed (or after 15 s)
local function showReveal(res, ctx)
	if not TrapFx.Reveal then
		return
	end
	local shown = false
	TrapFx.Reveal(res, function()
		shown = true
	end)
	local w0 = os.clock()
	while not shown and os.clock() - w0 < 15 do
		task.wait(0.05)
		check(ctx)
	end
	if not shown and TrapFx.HideReveal then
		TrapFx.HideReveal()
	end
end

-- the v22 cinematic on the garage lift (kept as the fallback when the void stage fails)
local function classic(res, baseIndex, ctx, def)
	local k = 1 / math.max(1, res.speed or 1) -- fast trap pass halves every beat
	local function wait(t)
		task.wait(t * k)
		check(ctx)
	end
	local lvl = CarConfig.Rarities[res.rarity].index
	local rc = CarConfig.Rarities[res.rarity].color
	local bcf = BaseLayout.GetBaseCFrame(baseIndex)
	local padPos = bcf:PointToWorldSpace(BaseLayout.TrapLocal) + Vector3.new(0, BaseLayout.TrapDeckY, 0) -- v31: the shrunken podium
	local base = findBase(baseIndex)
	local magnet = base and base:FindFirstChild("TrapMagnet")
	local magnetCF = magnet and magnet.CFrame
	local char = Players.LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local startPos = hrp and (hrp.Position + Vector3.new(0, 2.5, 0)) or (padPos + Vector3.new(14, 8, 0))
	local cam = Cine.Take()
	ctx.camTaken = true
	ctx.cam0 = cam.CFrame
	camStart(cam)
	local side = bcf:VectorToWorldSpace(Vector3.new(0, 0, 1))
	local front = bcf:VectorToWorldSpace(Vector3.new(1, 0, 0)) -- out of the garage, towards the plaza
	local dof = effect("DepthOfFieldEffect", { Name = "TrapDof", FarIntensity = 0, NearIntensity = 0, FocusDistance = 30, InFocusRadius = 20 })
	local cc = effect("ColorCorrectionEffect", { Name = "TrapCC" })
	ctx.dof, ctx.cc = dof, cc

	-- 1) over the shoulder, letterbox
	Cine.Letterbox(true, 0.35)
	camTarget = CFrame.lookAt((startPos + padPos) / 2 + side * 22 + Vector3.new(0, 10, 0), padPos + Vector3.new(0, 2, 0))
	wait(0.3)

	-- 2) the part flies onto the lift
	play("throw")
	local item = PartVisual.Build(res.partId)
	ctx.item = item
	item:PivotTo(CFrame.new(startPos))
	item.Parent = Workspace
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position = Vector3.new(0, 0.7, 0), Vector3.new(0, -0.7, 0)
	a0.Parent, a1.Parent = item.PrimaryPart, item.PrimaryPart
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a0, a1
	trail.Color = ColorSequence.new(Color3.new(1, 1, 1), rc)
	trail.Transparency = NumberSequence.new(0.1, 1)
	trail.Lifetime = 0.3
	trail.LightEmission = 0.4
	trail.Parent = item.PrimaryPart
	local target = padPos + Vector3.new(0, 1.2, 0)
	local flight = 0.6 * k
	local t0 = os.clock()
	while true do
		local a = math.min(1, (os.clock() - t0) / flight)
		item.PrimaryPart.CFrame = CFrame.new(startPos:Lerp(target, a) + Vector3.new(0, math.sin(a * math.pi) * 10, 0)) * CFrame.Angles(a * 10, a * 7, 0)
		if a >= 1 then
			break
		end
		RunService.RenderStepped:Wait()
		check(ctx)
	end
	Cine.Shake(0.8, 0.25)
	burst(target, { c1 = Color3.fromRGB(255, 220, 140), c2 = Color3.fromRGB(255, 140, 40), s1 = 0.5, life = 0.5, speed = 16, acc = Vector3.new(0, -40, 0) }, 30)
	dustRing(padPos, Color3.fromRGB(200, 196, 190), 18)
	play("clank")

	-- 3) the magnet comes down and charges
	camTarget = CFrame.lookAt(padPos + side * 16 + front * 10 + Vector3.new(0, 9, 0), padPos + Vector3.new(0, 3, 0))
	local light = Instance.new("PointLight")
	light.Color = rc
	light.Range = 4
	light.Brightness = 0
	ctx.light, ctx.magnet, ctx.magnetCF = light, magnet, magnetCF
	if magnet then
		light.Parent = magnet
		tw(magnet, 0.5 * k, { CFrame = magnetCF - Vector3.new(0, 5 * BaseLayout.TrapScale, 0) }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	end
	wait(0.45)
	item:Destroy()
	play("charge")
	local spk = anchor(CFrame.new(padPos + Vector3.new(0, 0.4, 0)))
	ctx.spk = spk
	local sparks = emitter(spk, { c1 = Color3.fromRGB(255, 240, 200), c2 = rc, s1 = 0.4, life = 0.5, speed = 14, spread = Vector2.new(35, 35), acc = Vector3.new(0, -30, 0), rate = 25 + lvl * 15 })
	sparks.EmissionDirection = Enum.NormalId.Top
	local smoke = emitter(spk, { texture = SMOKE, c1 = Color3.fromRGB(150, 150, 150), s1 = 2, s2 = 6, t1 = 0.6, life = 1.4, speed = 3, acc = Vector3.new(0, 4, 0), rate = 6, light = 0 })
	tw(light, (0.9 + lvl * 0.2) * k, { Range = 18 + lvl * 4, Brightness = 2 + lvl })
	tw(dof, (0.9 + lvl * 0.2) * k, { FarIntensity = 0.6, FocusDistance = 18, InFocusRadius = 8 })
	local chargeT = (0.9 + lvl * 0.2) * k
	local c0 = os.clock()
	while os.clock() - c0 < chargeT do
		local f = (os.clock() - c0) / chargeT
		Cine.Shake(0.1 + f * 0.25 * lvl, 0.12)
		camTarget = CFrame.lookAt(padPos + side * (16 - f * 5) + front * (10 - f * 3) + Vector3.new(0, 9 - f * 2, 0), padPos + Vector3.new(0, 3, 0))
		task.wait(0.08)
		check(ctx)
	end

	-- 4) climax
	sparks.Enabled = false
	smoke.Enabled = false
	play(lvl >= 4 and "revealBig" or "reveal")
	-- v22 punch: a rarity flash, a quick FOV kick (back to 70 under the blackout) and a glitch pulse for Rare+
	Cine.Flash(rc:Lerp(Color3.new(1, 1, 1), 0.5), 0.25 - lvl * 0.03, 0.45)
	Cine.Zoom(62 - lvl * 2, 0.15, Enum.EasingStyle.Back)
	if lvl >= 3 then
		Cine.Glitch(0.14 + lvl * 0.04, 0.5 + lvl * 0.2)
	end
	cc.Brightness = 0.35
	cc.Contrast = 0.25
	cc.TintColor = rc:Lerp(Color3.new(1, 1, 1), 0.6)
	tw(cc, 0.7, { Brightness = 0, Contrast = 0, TintColor = Color3.new(1, 1, 1) })
	Cine.Shake(1 + lvl * 0.45, 0.6)
	burst(padPos + Vector3.new(0, 3, 0), { c1 = rc, c2 = Color3.new(1, 1, 1), s1 = 0.8, life = 0.9, speed = 22 + lvl * 4, drag = 2 }, 30 + lvl * 20)
	if lvl >= 4 then
		-- hype during the throw; Mythic gets its own shout
		Cine.Title(lvl >= 6 and "MYTHIC!!!" or lvl >= 5 and "INSANE!!" or "WHOA!", rc, lvl >= 6 and 1.3 or 1.1, lvl >= 6 and 170 or 150, 0.28)
	end

	-- 5) blackout: the screen goes fully dark, then the showcase (UI.ShowReveal) on a solid dark backdrop
	Cine.Shake(1.2 + lvl * 0.3, 0.5)
	-- the car must be downloaded + prepared before the showcase (normally done long ago: CarPreload.Ensure ran
	-- when the result arrived); the wait overlaps the climax beat and is capped at 2 s
	local beat0 = os.clock()
	CarPreload.Ready(def, 2)
	local beat = (lvl >= 4 and 0.55 or 0.3) - (os.clock() - beat0)
	if beat > 0 then
		task.wait(beat)
	end
	check(ctx)
	Cine.Darken(1, 0.22)
	task.wait(0.25)
	check(ctx)
	Cine.Zoom(70, 0.05) -- undo the FOV kick while the screen is black
	if magnet then
		magnet.CFrame = magnetCF
		light.Brightness = 0
	end
	dof.FarIntensity = 0
	camStop()
	Cine.Letterbox(false, 0)
	showReveal(res, ctx)
	check(ctx)
end

-- The original void cinematic hands off to the headlight reveal after the road blackout.
local function voidCinematic(res, ctx)
	local cam = Cine.Take()
	ctx.camTaken = true
	ctx.cam0 = cam.CFrame
	ctx.voidUsed = true
	VoidStage.Play(res, ctx, { sfx = play })
	ctx.voidDone = true -- from here on a failure must not replay the throw
	VoidStage.Teardown(ctx, ctx.cam0) -- the bay shot uses the real garage and its lighting
	Cine.Letterbox(false, 0)
	showReveal(res, ctx)
	check(ctx)
end

local function body(res, baseIndex, ctx)
	local def = CarConfig.ById[res.typeId]
	if not def or not baseIndex then
		if def and TrapFx.Reveal then
			CarPreload.Ready(def, 2) -- the showcase car must not pop in late
			check(ctx)
			showReveal(res, ctx)
		end
		return
	end
	local ok, err = pcall(voidCinematic, res, ctx)
	if ok then
		return
	end
	if ctx.aborted or err == "aborted" or ctx.voidDone then
		error(err, 0)
	end
	-- the void stage failed before the reveal: undo it and play the classic cinematic instead
	warn("TrapFx void stage: " .. tostring(err))
	pcall(VoidStage.Teardown, ctx, ctx.cam0)
	camStop()
	Cine.Darken(0, 0.2)
	classic(res, baseIndex, ctx, def)
end

-- always runs, also when the cinematic errored half-way: nothing may stay hidden, dark or scripted
local function cleanup(ctx)
	-- the void first: Lighting back, stage gone, the camera out of the void (also when aborted)
	local okV, errV = pcall(VoidStage.Teardown, ctx, ctx.cam0)
	if not okV then
		warn("TrapFx void teardown: " .. tostring(errV))
	end
	if ctx.magnet and ctx.magnetCF then
		ctx.magnet.CFrame = ctx.magnetCF
	end
	for _, k in ipairs({ "item", "spk", "dof", "cc", "light" }) do
		if ctx[k] then
			pcall(function()
				ctx[k]:Destroy()
			end)
		end
	end
	if TrapFx.HideReveal then
		pcall(TrapFx.HideReveal)
	end
	camStop()
	Cine.Letterbox(false, 0.2)
	if not ctx.aborted then -- aborted = the player was wrecked: DeathFx owns the camera and the screen now
		Cine.Darken(0, 0.3)
		if ctx.camTaken then
			Cine.Release(0.3)
		end
	elseif ctx.voidUsed then
		Cine.Darken(0, 0.2) -- the void's blackout must not hide the wreck
	end
end

-- stop the running cinematic right away (the player got wrecked); queued ones are dropped
function TrapFx.Abort()
	queue = {}
	if current then
		current.aborted = true
	end
end

function TrapFx.Play(res, baseIndex)
	if busy then
		table.insert(queue, { res, baseIndex })
		return
	end
	busy = true
	pcall(cinema, true)
	task.spawn(function()
		local ctx = {}
		current = ctx
		local ok, err = pcall(body, res, baseIndex, ctx)
		if not ok and err ~= "aborted" then
			warn("TrapFx: " .. tostring(err))
		end
		local ok2, err2 = pcall(cleanup, ctx)
		if not ok2 then
			warn("TrapFx cleanup: " .. tostring(err2))
		end
		current = nil
		local nextOne = table.remove(queue, 1)
		busy = false
		if nextOne then
			TrapFx.Play(nextOne[1], nextOne[2]) -- holds its own cinematic count before ours is released
		end
		pcall(cinema, false)
	end)
end

function TrapFx.IsBusy()
	return busy
end

return TrapFx
