-- Boss HUD + effects. THROW TO SURVIVE (arena only): one press throws 2 parts at the monster truck; the hit puts it
-- to sleep for 30 s. The button is grey ("NEED 2 PARTS") with fewer than 2 parts and grey ("BOSS IS SLEEPING") while
-- it sleeps. Over the cab a live "SLEEPING · 30s" tag counts down from the replicated SleepUntil attribute (server
-- time), so late joiners see the same timer; the last 3 s turn amber/red with a wake-up cue.
-- Effects: the thrower winds up (right arm), two parts fly in one arc to the truck's body, sparks at the hit point,
-- light smoke from under the hood while it sleeps. Juggernaut's dash wind-up shows "DASH INCOMING!" over the cab.
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Strings = require(Shared:WaitForChild("Strings"))
local PartConfig = require(Shared:WaitForChild("PartConfig"))
local MapConfig = require(Shared:WaitForChild("MapConfig"))

local T = Strings.T
local BossFx = {}
local K, UI, Cine
local w = {}
local RANGE = 80
local COST = 2
local tags = {} -- boss model -> { gui, label, smoke }

local function partCount(st)
	local n = 0
	for _, id in ipairs(PartConfig.Order) do
		n = n + (st.carried and st.carried[id] or 0) + (st.parts and st.parts[id] or 0)
	end
	return n
end

local function build()
	local root = K.root
	local holder = K.new("Frame", { Name = "BossThrow", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -170), Size = UDim2.fromOffset(300, 150),
		BackgroundTransparency = 1, Visible = false }, root)
	local function press()
		if w.ready then
			w.ready = false -- one press = one request; the server refuses repeats anyway
			Net.Get("BossThrow"):FireServer()
			UI.Sfx("throw")
		else
			UI.Sfx("err")
		end
	end
	w.btn = K.toy(holder, { Text = T("boss_throw"), Sub = T("boss_hint"), Icon = "🔧", Color = K.P.red, Size = UDim2.fromOffset(280, 130), AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 10), TextSize = 30, SubSize = 20, OnClick = press })
	w.holder = holder
	-- v32: just above the bottom run status row (CARRYING · COMBO · RISK)
	UI.OnLayout(function(lay)
		holder.Position = UDim2.new(0.5, 0, 1, -(lay.runTop + 10))
	end)
	UI.BindPadWhileVisible(holder, "PadBossThrow", Enum.KeyCode.ButtonX, press) -- gamepad: X = THROW TO SURVIVE
end

local function nearestBoss(pos)
	local folder = Workspace:FindFirstChild("Bosses")
	if not folder then
		return nil
	end
	local best, bd
	for _, m in ipairs(folder:GetChildren()) do
		if m.PrimaryPart then
			local d = (m.PrimaryPart.Position - pos).Magnitude
			if not bd or d < bd then
				best, bd = m, d
			end
		end
	end
	return best, bd
end

local function bossModel(id)
	local folder = Workspace:FindFirstChild("Bosses")
	return folder and folder:FindFirstChild("Boss_" .. tostring(id))
end

local function sleepLeft(m)
	local u = m:GetAttribute("SleepUntil")
	return u and math.max(0, u - Workspace:GetServerTimeNow()) or nil
end

local function burst(pos, color, n, speed)
	local a = Instance.new("Part")
	a.Anchored, a.CanCollide, a.CanQuery, a.CanTouch = true, false, false, false
	a.Transparency = 1
	a.Size = Vector3.one
	a.CFrame = CFrame.new(pos)
	a.Parent = Workspace
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(color)
	e.LightEmission = 0.6
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 0) })
	e.Speed = NumberRange.new(speed or 10, (speed or 10) * 2.2)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Lifetime = NumberRange.new(0.3, 0.7)
	e.Acceleration = Vector3.new(0, -40, 0)
	e.Rate = 0
	e.Parent = a
	e:Emit(n or 24)
	task.delay(1.5, function()
		a:Destroy()
	end)
end

-- a part-shaped chunk (the PartConfig colour) for the throw
local function chunk(partId)
	local p = Instance.new("Part")
	p.Size = Vector3.new(1.4, 1, 1.8)
	p.Color = PartConfig.Parts[partId] and PartConfig.Parts[partId].color or Color3.new(0.8, 0.8, 0.8)
	p.Material = Enum.Material.Metal
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	return p
end

-- third-person wind-up: the right arm swings back then forward (Motor6D.Transform, set after the animator each step)
local function windUp(char, dur)
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local sh = char and (char:FindFirstChild("RightShoulder", true) or char:FindFirstChild("Right Shoulder", true))
	if not hum or not sh or not sh:IsA("Motor6D") then
		return
	end
	local r15 = hum.RigType == Enum.HumanoidRigType.R15
	local t0 = os.clock()
	local conn
	conn = RunService.Stepped:Connect(function()
		local a = (os.clock() - t0) / dur
		if a >= 1 or not sh.Parent then
			conn:Disconnect()
			return
		end
		-- 0..0.6 raise and pull back, 0.6..1 snap forward
		local ang = a < 0.6 and (a / 0.6) * 2.6 or 2.6 * (1 - (a - 0.6) / 0.4) - 0.6 * ((a - 0.6) / 0.4)
		sh.Transform = r15 and CFrame.Angles(ang, 0, 0) or CFrame.Angles(0, 0, ang)
	end)
end

local function hitPoint(m)
	local root = m and m.PrimaryPart
	if not root then
		return nil
	end
	return root.CFrame * Vector3.new(0, (m:GetAttribute("Height") or 10) * 0.55, 0)
end

local function throwFx(ev)
	local plr = Players:GetPlayerByUserId(ev.by or 0)
	local char = plr and plr.Character
	local hand = char and (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm"))
	local m = bossModel(ev.boss)
	local flight = math.max(0.3, (ev.hit or 0) - Workspace:GetServerTimeNow())
	local wind = math.min(0.35, flight * 0.45)
	windUp(char, wind + 0.25)
	local pieces = {}
	for i, id in ipairs(ev.parts or {}) do
		local p = chunk(id)
		p.Parent = Workspace
		pieces[i] = p
	end
	local t0 = os.clock()
	local from
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local el = os.clock() - t0
		local to = hitPoint(m) or ev.to + Vector3.new(0, 6, 0)
		if el < wind then
			-- held in the hand during the wind-up
			local at = hand and hand.Position or ev.from + Vector3.new(0, 2, 0)
			for i, p in ipairs(pieces) do
				p.CFrame = CFrame.new(at + Vector3.new(0, 0.3 + i * 0.5, 0))
			end
			return
		end
		from = from or (hand and hand.Position or ev.from + Vector3.new(0, 2, 0))
		local a = math.min(1, (el - wind) / math.max(0.15, flight - wind))
		for i, p in ipairs(pieces) do
			local side = (i - 1.5) * 1.6 * math.sin(a * math.pi)
			local dir = (to - from)
			local right = dir.Magnitude > 0.1 and dir.Unit:Cross(Vector3.yAxis) or Vector3.xAxis
			p.CFrame = CFrame.new(from:Lerp(to, a) + Vector3.new(0, math.sin(a * math.pi) * 10, 0) + right * side) * CFrame.Angles(a * 9 + i, a * 7, 0)
		end
		if a >= 1 then
			conn:Disconnect()
			for _, p in ipairs(pieces) do
				p:Destroy()
			end
		end
	end)
end

local function sleepFx(ev)
	local m = bossModel(ev.boss)
	local at = hitPoint(m) or ev.pos + Vector3.new(0, 6, 0)
	burst(at, Color3.fromRGB(255, 214, 90), 40, 18) -- sparks
	burst(at, Color3.fromRGB(255, 255, 230), 12, 8)
	UI.Sfx("clank")
	task.delay(0.15, function()
		UI.Sfx("crash")
	end)
end

-- the cab tag + hood smoke, made once per boss and driven from its attributes
local function tagFor(m)
	local t = tags[m]
	if t then
		return t
	end
	local root = m.PrimaryPart
	local gui = Instance.new("BillboardGui")
	gui.Name = "SleepTag"
	gui.Size = UDim2.fromOffset(260, 56)
	gui.StudsOffsetWorldSpace = Vector3.new(0, (m:GetAttribute("Height") or 10) + 8.5, 0) -- above the Blender "Zzz"
	gui.AlwaysOnTop = true
	gui.MaxDistance = 260
	gui.Enabled = false
	gui.Adornee = root
	local label = K.text(gui, { Text = "", TextSize = 36, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, Outline = 3 })
	gui.Parent = root
	local hood = Instance.new("Attachment")
	hood.Position = Vector3.new((m:GetAttribute("HalfL") or 8) * 0.6, (m:GetAttribute("Height") or 10) * 0.45, 0)
	hood.Parent = root
	local smoke = Instance.new("ParticleEmitter")
	smoke.Color = ColorSequence.new(Color3.fromRGB(200, 200, 205))
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 5) })
	smoke.Speed = NumberRange.new(2, 5)
	smoke.Lifetime = NumberRange.new(1.4, 2.2)
	smoke.Acceleration = Vector3.new(0, 4, 0)
	smoke.Rate = 10
	smoke.Enabled = false
	smoke.Parent = hood
	t = { gui = gui, label = label, smoke = smoke, lastSec = -1 }
	tags[m] = t
	m.Destroying:Connect(function()
		tags[m] = nil
	end)
	return t
end

local function updateTags()
	local folder = Workspace:FindFirstChild("Bosses")
	if not folder then
		return
	end
	for _, m in ipairs(folder:GetChildren()) do
		if m.PrimaryPart then
			local t = tagFor(m)
			local left = sleepLeft(m)
			local mode = m:GetAttribute("Mode")
			if left then
				local sec = math.ceil(left)
				local late = left <= 3
				t.gui.Enabled = true
				t.smoke.Enabled = true
				t.label.Text = late and T("boss_wake", sec) or T("boss_sleep_tag", sec)
				t.label.TextColor3 = late and ((os.clock() % 0.5 < 0.25) and Color3.fromRGB(255, 70, 60) or Color3.fromRGB(255, 190, 60)) or Color3.fromRGB(150, 220, 255)
				if late and sec ~= t.lastSec then
					t.lastSec = sec
					UI.Sfx("siren") -- wake-up cue, once per second for the last 3 s
				end
			elseif mode == "windup" then
				t.gui.Enabled = true
				t.smoke.Enabled = false
				t.label.Text = T("boss_dash")
				t.label.TextColor3 = (os.clock() % 0.3 < 0.15) and Color3.fromRGB(255, 70, 60) or Color3.fromRGB(255, 210, 63)
			else
				t.gui.Enabled = false
				t.smoke.Enabled = false
				t.lastSec = -1
			end
		end
	end
end

function BossFx.Start(ui, cine)
	UI = ui
	K = UI.Kit()
	Cine = cine
	build()
	Net.Get("BossFx").OnClientEvent:Connect(function(ev)
		if ev.event == "throw" then
			throwFx(ev)
		elseif ev.event == "sleep" then
			sleepFx(ev)
		elseif ev.event == "daze" then
			burst(ev.pos + Vector3.new(0, 4, 0), Color3.fromRGB(255, 220, 80), 30, 14)
			burst(ev.pos + Vector3.new(0, 2, 0), Color3.fromRGB(190, 170, 140), 30, 8)
			UI.Sfx("crash")
		elseif ev.event == "smash" then
			UI.Sfx("crash")
		end
	end)
	local lastShow = false
	RunService.Heartbeat:Connect(function()
		updateTags()
		local char = Players.LocalPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local st = K.store.State
		local show = false
		if hrp and st then
			local zone = MapConfig.Zones[MapConfig.ZoneAt(hrp.Position.Z)]
			if zone and zone.arena then
				local boss, d = nearestBoss(hrp.Position)
				if boss and d < RANGE then
					show = true
					local asleep = sleepLeft(boss) ~= nil or boss:GetAttribute("Mode") == "sleep" -- parts in flight: already booked
					local enough = partCount(st) >= COST
					w.ready = enough and not asleep
					w.btn.SetColor(w.ready and K.P.red or K.P.grey)
					w.btn.SetText(asleep and T("boss_asleep") or T("boss_throw"), (asleep or enough) and T("boss_hint") or T("boss_empty"))
				end
			end
		end
		if show ~= lastShow then
			lastShow = show
			w.holder.Visible = show
			if show then
				w.holder.Size = UDim2.fromOffset(200, 100)
				TweenService:Create(w.holder, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(300, 150) }):Play()
				UI.Sfx("siren")
			end
		end
	end)
end

return BossFx
