-- Docks (client): the vault gate timer over the gate ("GATE OPEN · 18s" green / "GATE SHUT · 30s" red), the
-- ship crossing beacons + countdown ("SHIP INCOMING · 5s", then "SHIP CROSSING - WAIT"), all from replicated
-- attributes (server time) so late joiners see the same numbers. Also the heavy-loot DROP button / G key.
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Strings = require(Shared:WaitForChild("Strings"))

local T = Strings.T
local DocksFx = {}
local K, UI
local GREEN, RED, AMBER = Color3.fromRGB(90, 230, 120), Color3.fromRGB(255, 70, 60), Color3.fromRGB(255, 200, 50)

local function tag(adornee, offset, size)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(size or 240, 48)
	gui.StudsOffsetWorldSpace = offset
	gui.AlwaysOnTop = false
	gui.MaxDistance = 220
	gui.Adornee = adornee
	gui.Parent = adornee
	local l = K.text(gui, { Text = "", TextSize = 32, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, Outline = 3 })
	return l
end

function DocksFx.Start(ui)
	UI = ui
	K = UI.Kit()
	local player = Players.LocalPlayer
	local gateLabel, gateSign, shipLabel, lane
	local beacons = {}
	local lastHorn = 0
	-- heavy loot: DROP button + G
	-- v32: left of the right column's bottom end (CARS), same scale as the column; always above the jump button
	local drop = K.toy(K.root, { Text = T("heavy_drop"), Icon = "⬇️", Color = K.P.orange or K.P.red, Size = UDim2.fromOffset(120, 90), AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.fromOffset(1000, 400), TextSize = 22, OnClick = function()
			Net.Get("HeavyDrop"):FireServer()
		end })
	drop.holder.Visible = false
	local dropScale = K.new("UIScale", {}, drop.holder)
	UI.BindPadWhileVisible(drop.holder, "PadHeavyDrop", Enum.KeyCode.ButtonB, function() -- gamepad: B = DROP
		Net.Get("HeavyDrop"):FireServer()
	end)
	UserInputService.InputBegan:Connect(function(input, gp)
		if not gp and input.KeyCode == Enum.KeyCode.G and player:GetAttribute("Heavy") then
			Net.Get("HeavyDrop"):FireServer()
		end
	end)
	RunService.Heartbeat:Connect(function()
		drop.holder.Visible = player:GetAttribute("Heavy") ~= nil
		if drop.holder.Visible then
			local r = UI.SideRect()
			drop.holder.Position = UDim2.fromOffset(math.floor(r.x0 - 12), math.floor(r.y1))
			dropScale.Scale = r.cs
		end
		local t = Workspace:GetServerTimeNow()
		if not gateSign then
			gateSign = CollectionService:GetTagged("DocksGateSign")[1]
			if gateSign then
				gateLabel = tag(gateSign, Vector3.new(0, 4.5, 0), 280)
			end
		end
		local gate = CollectionService:GetTagged("DocksGate")[1]
		if gateLabel and gate then
			local open = gate:GetAttribute("GateOpen")
			local left = math.max(0, math.ceil((gate:GetAttribute("GateUntil") or t) - t))
			gateLabel.Text = open and T("gate_open", left) or T("gate_shut", left)
			gateLabel.TextColor3 = open and (left <= 5 and ((os.clock() % 0.5 < 0.25) and RED or AMBER) or GREEN) or RED
		end
		if not lane then
			lane = CollectionService:GetTagged("ShipLane")[1]
			local sign = lane and lane.Parent and lane.Parent:FindFirstChild("ShipSign")
			if lane then
				shipLabel = tag(sign or lane, Vector3.new(0, sign and 3.5 or 9, 0), 300)
				beacons = CollectionService:GetTagged("ShipBeacon")
			end
		end
		if lane then
			local st = lane:GetAttribute("ShipState")
			local left = math.max(0, math.ceil((lane:GetAttribute("ShipUntil") or t) - t))
			local alarm = st == "warn" or st == "in" or st == "berth"
			shipLabel.Text = st == "warn" and T("ship_warn", left) or (alarm and T("ship_block")) or ""
			shipLabel.TextColor3 = (os.clock() % 0.5 < 0.25) and RED or AMBER
			local on = alarm and (os.clock() % 0.6 < 0.3)
			for _, b in ipairs(beacons) do
				b.Material = on and Enum.Material.Neon or Enum.Material.SmoothPlastic
				b.Color = on and RED or Color3.fromRGB(90, 40, 30)
			end
			if st == "warn" and os.clock() - lastHorn > 2.5 then
				lastHorn = os.clock()
				local char = player.Character
				local hrp = char and char:FindFirstChild("HumanoidRootPart")
				if hrp and (hrp.Position - lane.Position).Magnitude < 200 then
					UI.Sfx("siren") -- the ship's horn
				end
			end
		end
	end)
end

return DocksFx
