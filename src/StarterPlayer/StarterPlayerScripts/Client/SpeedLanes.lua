-- Safe-zone sprint (v26, replaces the old speed lanes): anywhere in the plaza (MapConfig.ZoneAt == "plaza") except on
-- the garage plots, the player runs at 2x their own walk speed (state.walkSpeed, perks and gears included), ramping in
-- and out over 0.25 s, with a slightly wider FOV and a few wind streaks while moving. No boost on the bases and none
-- outside the arch. Also the single owner of Humanoid.WalkSpeed on the client.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MapConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MapConfig"))
local BaseLayout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("BaseLayout"))
local PartConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PartConfig"))
local TrafficMath = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TrafficMath"))

local SpeedLanes = {}
SpeedLanes.Boosting = false

local MULT = 2 -- sprint multiplier in the safe zone
local RAMP = 0.25 -- seconds from 1x to 2x (and back)
local PLOT_MARGIN = 2 -- studs around every garage plot (and its platform) where the boost already stops
local FOV_BASE, FOV_SPRINT = 70, 76

-- v30: the garages stand round the hub at any angle, so each test runs in the garage's own frame
local baseFrames = {}
for i = 1, #MapConfig.BaseCenters do
	baseFrames[i] = BaseLayout.GetBaseCFrame(i)
end

-- is (x, z) on (or right next to) one of the garage plots or their throw platforms?
local function onBasePlot(x, z)
	local hx, hz = BaseLayout.PlotX / 2 + PLOT_MARGIN, BaseLayout.PlotZ / 2 + PLOT_MARGIN
	local t, th = BaseLayout.TrapLocal, BaseLayout.TrapHalf + PLOT_MARGIN
	local pos = Vector3.new(x, 0, z)
	for _, bcf in ipairs(baseFrames) do
		local p = bcf:PointToObjectSpace(pos)
		if (math.abs(p.X) <= hx and math.abs(p.Z) <= hz) or (math.abs(p.X - t.X) <= th and math.abs(p.Z - t.Z) <= th) then
			return true
		end
	end
	return false
end

function SpeedLanes.InSprintZone(pos)
	return MapConfig.ZoneAt(pos.Z) == "plaza" and not onBasePlot(pos.X, pos.Z)
end

-- thin wind streaks left behind the runner (emitted from the root part, not locked to it)
local function makeWind(hrp)
	local e = Instance.new("ParticleEmitter")
	e.Name = "SprintWind"
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(235, 245, 255))
	e.LightEmission = 0.4
	e.LightInfluence = 0.3
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.18), NumberSequenceKeypoint.new(1, 0.02) })
	e.Squash = NumberSequence.new(2.6) -- > 0: taller and thinner, i.e. long along the velocity
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
	e.Orientation = Enum.ParticleOrientation.VelocityParallel
	e.EmissionDirection = Enum.NormalId.Back
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Speed = NumberRange.new(14, 22)
	e.Lifetime = NumberRange.new(0.18, 0.3)
	e.SpreadAngle = Vector2.new(8, 8)
	e.Rate = 0
	e.LockedToPart = false
	e.Parent = hrp
	return e
end

function SpeedLanes.Start(getBaseSpeed)
	local player = Players.LocalPlayer
	local fov = FOV_BASE
	local mult = 1
	local wind, windRoot
	RunService.Heartbeat:Connect(function(dt)
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local cam = Workspace.CurrentCamera
		local moving = false
		if hum and hrp and hum.Health > 0 then
			local pos = hrp.Position
			local inZone = pos.Y < 12 and SpeedLanes.InSprintZone(pos)
			local step = (dt or 0) / RAMP * (MULT - 1)
			if inZone then
				mult = math.min(MULT, mult + step)
			else
				mult = math.max(1, mult - step)
			end
			moving = hum.MoveDirection.Magnitude > 0.1
			local base = getBaseSpeed and getBaseSpeed() or MapConfig.WalkSpeed
			-- v31 heavy loot in both hands (player attribute "Heavy"): slower run, lower jump
			local heavy = player:GetAttribute("Heavy") ~= nil
			local carry = heavy and PartConfig.HeavySpeedMul or 1
			-- v31 Storm: flood water slows (shared clock, MapConfig.Flood); with heavy loot it stacks, but never below
			-- Flood.floor x base. Desert / bridge pushes move the root directly and stay independent of this.
			local water = 1
			if MapConfig.Flood and TrafficMath.FloodBasin(pos.X, pos.Z) and pos.Y < 12 then
				water = TrafficMath.FloodFactor(pos.X, pos.Z, TrafficMath.Now())
			end
			if water < 1 then
				carry = math.max(carry * water, MapConfig.Flood.floor)
			end
			local want = base * mult * carry
			if math.abs(hum.WalkSpeed - want) > 0.01 then
				hum.WalkSpeed = want
			end
			if heavy ~= (hum:GetAttribute("HeavyJump") ~= nil) then
				local useP = hum.UseJumpPower
				if heavy then
					hum:SetAttribute("HeavyJump", useP and hum.JumpPower or hum.JumpHeight)
					if useP then
						hum.JumpPower = hum.JumpPower * PartConfig.HeavyJumpMul
					else
						hum.JumpHeight = hum.JumpHeight * PartConfig.HeavyJumpMul
					end
				else
					local was = hum:GetAttribute("HeavyJump")
					hum:SetAttribute("HeavyJump", nil)
					if useP then
						hum.JumpPower = was
					else
						hum.JumpHeight = was
					end
				end
			end
		else
			mult = 1
		end
		local boost = mult > 1.05
		SpeedLanes.Boosting = boost
		-- wind streaks while sprinting and moving
		if windRoot ~= hrp then -- new character (or none): move the emitter
			if wind then
				wind:Destroy()
			end
			wind, windRoot = nil, nil
			if hrp then
				wind, windRoot = makeWind(hrp), hrp
			end
		end
		if wind then
			local rate = (boost and moving) and math.floor(26 * (mult - 1) / (MULT - 1)) or 0
			if wind.Rate ~= rate then
				wind.Rate = rate
			end
		end
		if cam and cam.CameraType == Enum.CameraType.Custom then
			local kick = boost and moving and player:GetAttribute("Opt_fov") ~= false -- Settings
			local target = kick and (FOV_BASE + (FOV_SPRINT - FOV_BASE) * (mult - 1) / (MULT - 1)) or FOV_BASE
			fov = fov + (target - fov) * math.min(1, (dt or 0) * 5)
			if math.abs(cam.FieldOfView - fov) > 0.01 then -- a camera write re-renders: only when it really moves
				cam.FieldOfView = fov
			end
		end
	end)
end

return SpeedLanes
