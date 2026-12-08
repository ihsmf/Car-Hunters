-- v31 server event banner (EventService): name + time left, top-right under the hot drop banner. Read from the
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
	-- v31 review fix: PC under the hot drop banner and above the right column (it starts at 100); on phones the
	-- column starts at 64, so the banner sits left of it (placed every frame while shown: the column scale follows the screen)
	local UIS = game:GetService("UserInputService")
	local touch = UIS.TouchEnabled and not UIS.KeyboardEnabled
	local function place(bar)
		if touch then
			local side = K.hud.side
			local sc = K.hud.sideScale and K.hud.sideScale.Scale or 0.8
			local w = side and side.Size.X.Offset or 140
			bar.Position = UDim2.new(1, -16 - w * sc - 12, 0, 64)
		else
			bar.Position = UDim2.new(1, -16, 0, 58)
		end
	end
	local bar = K.new("Frame", { Name = "EventBanner", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 58), Size = UDim2.fromOffset(380, 36),
		BackgroundColor3 = K.P.blue or K.P.green, Visible = false }, K.root)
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
			place(bar)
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
