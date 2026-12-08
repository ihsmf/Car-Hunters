-- Studio-only test triggers for the owner (never active in a live server; OwnerService re-checks IsStudio + owner):
--   Alt+1 falling car at your position   Alt+2 boss sleep (test throw, no parts spent)
--   Alt+3 docks gate timer restart       Alt+4 start the next server event (repeat to cycle)
--   Alt+5 industrial boom gate drops in 2.5 s (both barrier roads shift together)
--   Alt+6 desert wind gust in 3.5 s (vanes + countdown first)
--   Alt+7 south drawbridge leaf blinks in 1 s, then clears and lifts
--   Alt+8 drift district: inner-lane cars drift in 2.5 s (pink arc preview from 0.5 s)
--   Alt+9 airport: the baggage tug reaches the middle crossing in 4 s (lane lamps + signals first)
--   Alt+0 storm: the lowlands start to flood in 1 s (beacons flash, water rises; slows only)
--   Alt+- rush: a car falls on the Rush drop yard near you (ring 1.6 s first)
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Owner = require(Shared:WaitForChild("Owner"))

local StudioTest = {}
local KEYS = { [Enum.KeyCode.One] = "fall", [Enum.KeyCode.Two] = "bosssleep", [Enum.KeyCode.Three] = "gate", [Enum.KeyCode.Four] = "event", [Enum.KeyCode.Five] = "barrier", [Enum.KeyCode.Six] = "gust", [Enum.KeyCode.Seven] = "bridge", [Enum.KeyCode.Eight] = "drift", [Enum.KeyCode.Nine] = "tug", [Enum.KeyCode.Zero] = "flood", [Enum.KeyCode.Minus] = "rushfall" }

function StudioTest.Start()
	if not RunService:IsStudio() or not Owner.Is(Players.LocalPlayer) then
		return
	end
	UserInputService.InputBegan:Connect(function(input, gp)
		local key = KEYS[input.KeyCode]
		if key and not gp and UserInputService:IsKeyDown(Enum.KeyCode.LeftAlt) then
			Net.Get("StudioTest"):FireServer(key)
		end
	end)
end

return StudioTest
