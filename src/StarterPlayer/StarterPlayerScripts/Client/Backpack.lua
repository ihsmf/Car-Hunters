-- BACKPACK: right-column button -> panel with every part type: 3D icon, name, rarity and how many you have.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local PartConfig = require(Shared:WaitForChild("PartConfig"))
local CarConfig = require(Shared:WaitForChild("CarConfig"))
local Icons = require(Shared:WaitForChild("Icons"))

local Backpack = {}
local K, UI, P
local cells = {}

local function refresh(_, open)
	if open ~= "backpack" then
		return
	end
	for id, c in pairs(cells) do
		local n = K.store.Banked(id)
		c.count.Text = "x" .. n
		c.icon.ImageTransparency = n > 0 and 0 or 0.6
		c.count.TextColor3 = n > 0 and P.ink or P.grey
	end
end

function Backpack.Start(ui)
	UI = ui
	K = UI.Kit()
	P = K.P
	-- 5th button in the right column
	local holder = K.new("Frame", { Size = UDim2.fromOffset(122, 104), BackgroundTransparency = 1, LayoutOrder = 5 }, K.hud.side)
	K.toy(holder, { Text = "BACKPACK", Image = "backpack", Icon = "🎒", Color = P.orange, Size = UDim2.fromOffset(122, 104), OnClick = function() UI.TogglePanel("backpack") end })

	-- v27: 16 parts = 2 rows of 8 (content 916 x 416: 8 x 106 + 7 x 8 = 904 wide, 2 x 190 + 14 = 394 high).
	-- Scrolls if the list ever grows past 2 rows.
	local p = K.panelShell("backpack", "BACKPACK", 960, 520, P.orange)
	local grid = K.new("ScrollingFrame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6,
		ScrollBarImageColor3 = P.ink, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y,
		ZIndex = 22 }, p.content)
	K.new("UIGridLayout", { CellSize = UDim2.fromOffset(106, 190), CellPadding = UDim2.fromOffset(8, 14), HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder }, grid)
	for i, id in ipairs(PartConfig.Order) do
		local part = PartConfig.Parts[id]
		local rc = CarConfig.Rarities[part.rarity].color
		-- v23: white card, ink outline + shadow, rarity as a top strip (cell 190 = 4 shadow + 6 strip + 180 body)
		local f = K.card(grid, { Accent = rc, AccentTop = true, AccentSize = 6, Radius = 16, LayoutOrder = i, ZIndex = 23 })
		local icon = K.new("ImageLabel", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(88, 88), BackgroundTransparency = 1,
			Image = Icons.Get(id) or "", ScaleType = Enum.ScaleType.Fit, ZIndex = 24 }, f)
		K.text(f, { Text = part.name, TextSize = 16, TextColor3 = P.ink, Outline = false, Position = UDim2.fromOffset(4, 102), Size = UDim2.new(1, -8, 0, 22),
			TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 24 })
		K.text(f, { Text = string.upper(part.rarity), Font = K.BODY, TextSize = 13, TextColor3 = K.lift(rc, -0.3), Position = UDim2.fromOffset(4, 124), Size = UDim2.new(1, -8, 0, 18),
			TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 24 })
		local count = K.text(f, { Text = "x0", TextSize = 24, TextColor3 = P.ink, Outline = false, Position = UDim2.fromOffset(6, 146), Size = UDim2.new(1, -12, 0, 30),
			TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 24 })
		cells[id] = { icon = icon, count = count }
	end
	table.insert(UI.Hooks, refresh)
end

return Backpack
