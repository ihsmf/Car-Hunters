-- v31 server event banner (EventService): name + time left; v32: top centre, first banner under the zone pill
-- (UI.TopBanner stacks it with the HOT DROP banner and caps its width). Read from the
-- Workspace attributes EventId / EventEnds (server time), so late joiners see the running event and its timer.
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EconomyConfig = require(Shared:WaitForChild("EconomyConfig"))

local EventFx = {}
local COLORS = { parts = Color3.fromRGB(52, 208, 88), luck = Color3.fromRGB(170, 90, 255), traffic = Color3.fromRGB(60, 160, 255) }

function EventFx.Start(ui)
	local K = ui.Kit()
	local bar = K.new("Frame", { Name = "EventBanner", Size = UDim2.fromOffset(380, 34), BackgroundColor3 = K.P.blue or K.P.green, Visible = false }, K.root)
	ui.TopBanner(bar, 1)
	K.corner(bar, 14)
	K.stroke(bar, K.P.ink, 3)
	local label = K.text(bar, { Text = "", TextSize = 20, Size = UDim2.new(1, -12, 1, 0), Position = UDim2.fromOffset(6, 0), TextXAlignment = Enum.TextXAlignment.Center })
	local shown
	RunService.Heartbeat:Connect(function()
		local id = Workspace:GetAttribute("EventId")
		local def = id and EconomyConfig.Events.list[id]
		local left = def and (Workspace:GetAttribute("EventEnds") or 0) - Workspace:GetServerTimeNow() or 0
		local on = def ~= nil and left > 0
		bar.Visible = on
		if on then
			local s = math.ceil(left)
			label.Text = string.format("⚡ %s  ·  %d:%02d", def.name, s // 60, s % 60)
			bar.BackgroundColor3 = COLORS[def.kind] or bar.BackgroundColor3
			if shown ~= id then
				shown = id
				ui.Toast(string.format("EVENT: %s - %s", def.name, def.desc), "good")
				ui.Sfx("fanfare")
			end
		else
			shown = nil
		end
	end)
end

return EventFx
