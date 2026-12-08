-- One light chase shot after startup assets are ready, followed by the existing tutorial choice.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local MapConfig = require(Shared:WaitForChild("MapConfig"))
local CarConfig = require(Shared:WaitForChild("CarConfig"))
local VehicleFactory = require(Shared:WaitForChild("VehicleFactory"))
local JoinPreload = require(script.Parent:WaitForChild("JoinPreload"))
local CarPreload = require(script.Parent:WaitForChild("CarPreload"))

local Join = {}
local UI, Cine, K, Intro, Tutorial

local function playerCamera(cam)
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and humanoid then
		local aim = root.Position + Vector3.new(0, 2.5, 0)
		local look = root.CFrame.LookVector
		local direction = Vector3.new(look.X, 0, look.Z)
		if direction.Magnitude < 0.01 then direction = Vector3.new(0, 0, -1) end
		cam.CameraSubject = humanoid
		cam.CFrame = CFrame.lookAt(aim - direction.Unit * 12 + Vector3.new(0, 3.5, 0), aim)
		cam.Focus = CFrame.new(aim)
	end
end

-- Stay on the broad paved apron and go under the run-start arch through its wide centre.
local function chase(cam, props)
	local character = Players.LocalPlayer.Character
	local human = character and character:FindFirstChildOfClass("Humanoid")
	if not human then return end
	local car = VehicleFactory.BuildCar(CarConfig.ById.mazta_rx7, { Low = true })
	car.Parent = props
	for _, item in ipairs(car:GetDescendants()) do
		if item:IsA("BasePart") then
			item.Anchored, item.CanCollide, item.CanQuery, item.CanTouch = true, false, false, false
		end
	end
	local apron = MapConfig.RunApron
	local h = 0.5
	local a = Vector3.new(-apron.half * 0.66, h, apron.z1 + 11)
	local b = Vector3.new(-apron.half * 0.23, h, apron.z1 + 9)
	local c = Vector3.new(-0.6, h, apron.z1 + 20)
	local d = Vector3.new(0, h, apron.z2 - 2)
	local function shot(t)
		local s = 1 - t
		local pos = a * s ^ 3 + b * (3 * s ^ 2 * t) + c * (3 * s * t ^ 2) + d * t ^ 3
		local tangent = ((b - a) * s ^ 2 + (c - b) * (2 * s * t) + (d - c) * t ^ 2).Unit
		local side = Vector3.new(-tangent.Z, 0, tangent.X)
		car:PivotTo(CFrame.new(pos) * CFrame.Angles(0, math.atan2(-tangent.Z, tangent.X), 0))
		local rise = t ^ 2
		local eye = pos - tangent * (16 + rise * 9) + side * (4 * (1 - t)) + Vector3.new(0, 3.7 + rise * 9, 0)
		local aim = pos + tangent * 4 + Vector3.new(0, 2.1, 0)
		cam.CFrame = CFrame.lookAt(eye, aim)
		cam.Focus = CFrame.new(aim)
	end
	cam.FieldOfView = 65
	shot(0)
	JoinPreload.Hide()
	Cine.Darken(0, 0.23)
	UI.Sfx("drive")
	local start, title = os.clock(), false
	while Players.LocalPlayer.Character == character and human.Health > 0 do
		local t = math.min(1, (os.clock() - start) / 3.5)
		shot(t)
		if t >= 0.65 and not title then
			title = true
			Cine.Title("RUSH HOUR: DODGE & ROLL FOR CARS", Color3.fromRGB(255, 210, 63), 1.3, 96, 0.25)
		end
		if t >= 1 then break end
		RunService.RenderStepped:Wait()
	end
end

-- the centred question card; resolves to true (YES) or false (SKIP)
local function ask()
	local P = K.P
	local choice
	-- v23 layers: 82 (over the checkpoint card 78 and WelcomeBack 80, under Confirm 85)
	local dim = K.new("Frame", { Name = "TutorialAsk", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 82 }, K.sceneOverlay)
	-- v23: shared dialog shell (drop shadow + orange header strip with the welcome line)
	local card, shell = K.dialogShell(dim, { Position = UDim2.fromScale(0.5, 0.55), Size = UDim2.fromOffset(560, 300), ZIndex = 83, Color = P.orange, HeadH = 56,
		Title = "WELCOME TO RUSH HOUR: DODGE & ROLL FOR CARS!", TitleSize = 20 })
	K.text(card, { Text = "NEED A TUTORIAL?", TextSize = 46, Position = UDim2.fromOffset(0, 66), Size = UDim2.new(1, 0, 0, 54), TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 86, Outline = 3 })
	K.text(card, { Text = "A short video shows how to grab parts, catch cars, use gears and earn money.", Font = K.BODY, TextSize = 17, TextColor3 = P.muted, TextWrapped = true,
		Position = UDim2.fromOffset(40, 124), Size = UDim2.new(1, -80, 0, 44), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 86 })
	K.toy(card, { Text = "YES", Color = P.green, Size = UDim2.fromOffset(220, 74), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(0.5, -12, 1, -22), TextSize = 32,
		ZIndex = 86, OnClick = function() choice = true end })
	K.toy(card, { Text = "SKIP", Color = P.grey, Size = UDim2.fromOffset(220, 74), AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0.5, 12, 1, -22), TextSize = 32,
		ZIndex = 86, OnClick = function() choice = false end })
	local sc = K.new("UIScale", { Scale = 0.6 }, shell)
	K.tween(sc, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
	while choice == nil and dim.Parent do
		task.wait()
	end
	dim:Destroy()
	return choice == true
end

local function run(st, playIntro)
	local cam = Cine.Take()
	Cine.Darken(1, 0)
	local props = Instance.new("Folder")
	props.Name = "JoinScene"
	props.Parent = Workspace
	if playIntro then
		local ok, err = pcall(chase, cam, props)
		if not ok then warn("[JoinFlow] " .. tostring(err)) end
	end
	Cine.Darken(1, 0)
	props:Destroy()
	Cine.ClearText()
	playerCamera(cam)
	Cine.Release(0.12)
	JoinPreload.Hide()
	Cine.Darken(0, 0.24)
	if st and (st.tutorial or 0) == 0 then
		if ask() then
			Intro.Play(st)
		else
			Tutorial.Skip()
		end
	end
end

function Join.Start(ui, cine, intro, tutorial)
	UI, Cine, Intro, Tutorial = ui, cine, intro, tutorial
	K = UI.Kit()
	task.spawn(function()
		local ok, err = pcall(function()
			local playIntro = JoinPreload.Wait(function() return K.store.State end, K.gui)
			run(K.store.State, playIntro)
		end)
		if not ok then
			warn("[JoinFlow] " .. tostring(err))
			JoinPreload.Hide()
			Cine.Release(0.2)
			Cine.Darken(0, 0.2)
		end
		CarPreload.Start()
		UI.SetCinematic(false)
	end)
end

return Join
