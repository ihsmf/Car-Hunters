-- Per-district hazards on the client: level-crossing lights/arms (docks), sandstorm (desert),
-- jet blast behind taxiing planes (airport), rain + lightning (storm).
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MapConfig = require(Shared:WaitForChild("MapConfig"))
local TrafficMath = require(Shared:WaitForChild("TrafficMath"))
local Perf = require(script.Parent:WaitForChild("Perf"))

local ZoneFx = {}
local C = Color3.fromRGB

-- seconds until the next train passes x = 0 on this road (nil if far away)
local function trainNear(roadId, t)
	for _, lane in ipairs(TrafficMath.RoadLanes[roadId] or {}) do
		for k = 1, lane.count do
			local x = TrafficMath.CarX(lane, k, t)
			local half = 75
			-- approaching from its tail side or currently over the crossing
			local ahead = -x * lane.dir
			if math.abs(x) < half + 20 or (ahead > 0 and ahead < lane.speed * 4 + half) then
				return true
			end
		end
	end
	return false
end

local LIGHT_ON, LIGHT_OFF = C(255, 40, 30), C(90, 20, 20)
local function crossings(t)
	local blink = math.floor(t * 2.5) % 2
	local state = {}
	for _, l in ipairs(CollectionService:GetTagged("CrossingLight")) do
		local rid = l:GetAttribute("RoadId")
		if state[rid] == nil then
			state[rid] = trainNear(rid, t)
		end
		local on = state[rid] and (l:GetAttribute("Phase") % 2 == blink)
		local mat = on and Enum.Material.Neon or Enum.Material.SmoothPlastic
		local col = on and LIGHT_ON or LIGHT_OFF
		if l.Material ~= mat or l.Color ~= col then
			l.Color = col
			l.Material = mat
		end
	end
	for _, arm in ipairs(CollectionService:GetTagged("CrossingArm")) do
		local rid = arm:GetAttribute("RoadId")
		local down = state[rid]
		if down == nil then
			down = trainNear(rid, t)
			state[rid] = down
		end
		local base = arm:GetAttribute("BaseCF")
		if not base then
			arm:SetAttribute("BaseCF", arm.CFrame)
			base = arm.CFrame
		end
		local s = arm:GetAttribute("Side")
		local pivot = base * CFrame.new(s * 6, 0, 0)
		local goal = down and pivot * CFrame.new(-s * 6, 0, 0) or pivot * CFrame.Angles(0, 0, -s * math.rad(80)) * CFrame.new(-s * 6, 0, 0)
		local armCF = arm.CFrame
		if (armCF.Position - goal.Position).Magnitude > 0.01 or armCF.LookVector:Dot(goal.LookVector) < 0.99999 or armCF.UpVector:Dot(goal.UpVector) < 0.99999 then
			arm.CFrame = armCF:Lerp(goal, 0.1)
		end
	end
end

local atmo, rain, rainPart
local function ensureWeather()
	if not atmo then
		atmo = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere", Lighting)
		atmo:SetAttribute("BaseDensity", atmo.Density)
		atmo:SetAttribute("BaseHaze", atmo.Haze)
		atmo:SetAttribute("BaseColor", atmo.Color)
	end
	if not rainPart then
		rainPart = Instance.new("Part")
		rainPart.Name = "RainEmitter"
		rainPart.Anchored, rainPart.CanCollide, rainPart.CanQuery, rainPart.CanTouch = true, false, false, false
		rainPart.Transparency = 1
		rainPart.Size = Vector3.new(120, 1, 120)
		rain = Instance.new("ParticleEmitter")
		rain.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		rain.Color = ColorSequence.new(C(190, 210, 230))
		rain.Size = NumberSequence.new(0.12)
		rain.Lifetime = NumberRange.new(0.9, 1.1)
		rain.Speed = NumberRange.new(80, 90)
		rain.EmissionDirection = Enum.NormalId.Bottom
		rain.Rate = 0
		rain.LightInfluence = 0.5
		rain.Transparency = NumberSequence.new(0.3)
		rain.Parent = rainPart
		rainPart.Parent = Workspace.CurrentCamera
	end
end

local lastBolt = 0
local RAIN_RATE = { HIGH = 900, MED = 450, LOW = 180 }
local cur -- the atmosphere values this script last wrote (lerped here, written only when they really change)
local function weather(zid, t, camPos)
	ensureWeather()
	local d0, h0, c0 = atmo:GetAttribute("BaseDensity"), atmo:GetAttribute("BaseHaze"), atmo:GetAttribute("BaseColor")
	local wantD, wantH, wantC = d0, h0, c0
	local rate = 0
	if not cur then
		cur = { d = atmo.Density, h = atmo.Haze, c = atmo.Color }
	end
	if zid == "desert" then
		-- v31: warm tint only, no dust: nothing may hide the traffic (the gusts are shown by the wind vanes)
		wantC = c0:Lerp(C(214, 170, 110), 0.35)
	elseif zid == "storm" then
		-- v31: lighter haze so the beacons and the traffic stay readable through the storm
		wantD, wantH, wantC = d0 + 0.15, h0 + 1.2, c0:Lerp(C(90, 100, 116), 0.6)
		rate = RAIN_RATE[Perf.Level()] or 900
		if t - lastBolt > 6 + (t % 5) then
			lastBolt = t
			local cc = Lighting:FindFirstChild("BoltFlash") or Instance.new("ColorCorrectionEffect", Lighting)
			cc.Name = "BoltFlash"
			cc.Brightness = 0.6
			task.spawn(function()
				for _ = 1, 10 do
					task.wait(0.03)
					cc.Brightness = cc.Brightness * 0.7
				end
				cc.Brightness = 0
			end)
		end
	end
	if math.abs(wantD - cur.d) > 0.001 then
		cur.d = cur.d + (wantD - cur.d) * 0.05
		atmo.Density = cur.d
	end
	if math.abs(wantH - cur.h) > 0.005 then
		cur.h = cur.h + (wantH - cur.h) * 0.05
		atmo.Haze = cur.h
	end
	local dc = math.max(math.abs(wantC.R - cur.c.R), math.abs(wantC.G - cur.c.G), math.abs(wantC.B - cur.c.B))
	if dc > 0.002 then
		cur.c = cur.c:Lerp(wantC, 0.05)
		atmo.Color = cur.c
	end
	if rain.Rate ~= rate then
		rain.Rate = rate
	end
	if rate > 0 then
		rainPart.CFrame = CFrame.new(camPos + Vector3.new(0, 40, 0))
	end
end

-- planes push players standing in their exhaust
local function jetBlast(t, hrp)
	local pos = hrp.Position
	local ri = TrafficMath.RoadAtZ(pos.Z, 24)
	local road = ri and MapConfig.Roads[ri]
	if not road or road.kinds[1] ~= "plane" then
		return
	end
	for _, lane in ipairs(TrafficMath.RoadLanes[ri]) do
		for k = 1, lane.count do
			local x = TrafficMath.CarX(lane, k, t)
			local behind = (x - pos.X) * lane.dir -- >0 when the player is behind the plane
			if behind > 18 and behind < 60 and math.abs(pos.Z - lane.z) < 14 then
				local push = Vector3.new(-lane.dir * 70, 18, 0) * (1 - (behind - 18) / 42)
				hrp.AssemblyLinearVelocity = hrp.AssemblyLinearVelocity:Lerp(push, 0.25)
			end
		end
	end
end

function ZoneFx.Start()
	RunService.Heartbeat:Connect(function()
		local cam = Workspace.CurrentCamera
		if not cam then
			return
		end
		local t = TrafficMath.Now() -- v31: traffic clock (Slow Traffic event)
		local camPos = cam.CFrame.Position
		local zid = MapConfig.ZoneAt(camPos.Z)
		if zid == "docks" then
			crossings(t)
		end
		weather(zid, t, camPos)
		local char = Players.LocalPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if hrp and zid == "airport" then
			jetBlast(t, hrp)
		end
	end)
end

return ZoneFx
