-- Highway falling cars (client): a red ring on the asphalt with an outline that shrinks onto it over the warning
-- time, the traffic car dropping from the sky, then the impact: dust, a short flash and a crack mark. Timed from the
-- server's impact time (FallingCar.hit, server clock), so every client lands it at the same moment the server
-- checks the ring. Purely visual: the server decides who is wrecked.
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local MapConfig = require(Shared:WaitForChild("MapConfig"))
local VehicleFactory = require(Shared:WaitForChild("VehicleFactory"))

local FallFx = {}
local UI
local RED = Color3.fromRGB(255, 50, 40)
local DROP = 120 -- studs above the road the car starts from

local function anchorPart(cf)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Transparency = 1
	p.Size = Vector3.one
	p.CFrame = cf
	p.Parent = Workspace
	return p
end

local function ring(holder, radius, inner, transp, color)
	local a = Instance.new("CylinderHandleAdornment")
	a.Adornee = holder
	a.CFrame = CFrame.Angles(math.pi / 2, 0, 0) -- cylinder axis along local Z -> up
	a.Height = 0.15
	a.Radius = radius
	a.InnerRadius = inner
	a.Color3 = color or RED
	a.Transparency = transp
	a.ZIndex = 1
	a.Parent = holder
	return a
end

local function dust(pos, radius)
	local a = anchorPart(CFrame.new(pos + Vector3.new(0, 1, 0)))
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(Color3.fromRGB(190, 180, 160))
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 9) })
	e.Speed = NumberRange.new(radius * 2, radius * 3.5)
	e.SpreadAngle = Vector2.new(85, 10)
	e.EmissionDirection = Enum.NormalId.Top
	e.Lifetime = NumberRange.new(0.7, 1.3)
	e.Drag = 4
	e.Rate = 0
	e.Parent = a
	e:Emit(40)
	local flash = Instance.new("PointLight")
	flash.Color = Color3.fromRGB(255, 230, 180)
	flash.Range = radius * 4
	flash.Brightness = 8
	flash.Parent = a
	task.delay(0.12, function()
		flash.Enabled = false
	end)
	Debris:AddItem(a, 2)
	-- crack mark on the asphalt, fades out
	local crack = Instance.new("Part")
	crack.Anchored, crack.CanCollide, crack.CanQuery, crack.CanTouch = true, false, false, false
	crack.Shape = Enum.PartType.Cylinder
	crack.Size = Vector3.new(0.05, radius * 1.6, radius * 1.6)
	crack.CFrame = CFrame.new(pos + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	crack.Color = Color3.fromRGB(28, 28, 30)
	crack.Material = Enum.Material.Slate
	crack.Transparency = 0.25
	crack.Parent = Workspace
	Debris:AddItem(crack, 6)
end

local function onFall(ev)
	local pos = ev.pos
	local radius = ev.radius or MapConfig.FallingCars.radius
	local hitAt = ev.hit
	local warn = ev.warn or MapConfig.FallingCars.warn
	local holder = anchorPart(CFrame.new(pos))
	local fill = ring(holder, radius, 0, 0.72)
	local edge = ring(holder, radius, radius - 0.5, 0.1)
	local outline = ring(holder, radius * 2.4, radius * 2.4 - 0.6, 0.15, Color3.fromRGB(255, 120, 60))
	local car
	local ok, m = pcall(VehicleFactory.BuildTraffic, ev.kind or "sedan", MapConfig.TrafficColors[math.random(1, #MapConfig.TrafficColors)], 1)
	if ok and m and m.PrimaryPart then
		car = m
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") then
				d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
			end
		end
		m:PivotTo(CFrame.new(pos + Vector3.new(0, DROP, 0)))
		m.Parent = Workspace
	end
	local yaw = math.random() * math.pi * 2
	local landed = false
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local left = hitAt - Workspace:GetServerTimeNow()
		local a = math.clamp(1 - left / warn, 0, 1)
		if not landed then
			local r = radius * (2.4 - 1.4 * a)
			outline.Radius = r
			outline.InnerRadius = math.max(0, r - 0.6)
			fill.Transparency = 0.72 - 0.25 * a + ((os.clock() % 0.25 < 0.12) and 0.08 or 0)
			if car then
				-- accelerating fall: the car meets the road exactly at the impact time
				local h = DROP * (1 - a * a)
				car:PivotTo(CFrame.new(pos + Vector3.new(0, h, 0)) * CFrame.Angles(0.3 * (1 - a), yaw + a * 0.8, 0.2 * (1 - a)))
			end
		end
		if left <= 0 and not landed then
			landed = true
			dust(pos, radius)
			if UI then
				UI.Sfx("crash")
			end
			edge.Transparency = 0
			fill.Transparency = 0.4
			outline:Destroy()
		end
		if landed and left < -0.6 then
			conn:Disconnect()
			holder:Destroy()
			if car then
				car:Destroy()
			end
		end
	end)
end

function FallFx.Start(ui)
	UI = ui
	Net.Get("FallingCar").OnClientEvent:Connect(onFall)
end

return FallFx
