local MapConfig = require(script.Parent.MapConfig)

local BaseLayout = {}

-- v30: every garage (and the cars parked in it) is a half-size showcase. The builders keep building at full size in
-- the DESIGN frame below and then shrink the finished model around the garage origin (BaseLayout.Shrink). Everything
-- else in BaseLayout is in REAL (world-size) studs, garage-local: +X = the open front, towards the hub.
BaseLayout.Scale = 0.5
local S = BaseLayout.Scale

BaseLayout.FloorY = 0.5 -- ground floor deck top; also the height the garage shrinks around, so it stays put
BaseLayout.SlotCount = 24 -- 4 floors x 6 bays
BaseLayout.SlotsPerFloor = 6
BaseLayout.MaxFloors = 4

-- full-size garage numbers, for the builders only (GarageKit, BuildCityMap.buildBase): positions inside the
-- unscaled model, which BaseLayout.Shrink then halves
local Design = {}
BaseLayout.Design = Design
Design.FloorY = BaseLayout.FloorY
Design.FloorHeight = 14
Design.DeckEdgeX = -10 -- front edge of the upper decks (local X)
Design.ElevatorLocal = Vector3.new(-3, 0, 38)
Design.PortalLocal = Vector3.new(52, 0, 20)
Design.BackWallX = -52
Design.LaneX = 14
Design.PlotX, Design.PlotZ = MapConfig.BasePlot.x, MapConfig.BasePlot.z

function BaseLayout.FloorOf(slot)
	return math.floor((slot - 1) / BaseLayout.SlotsPerFloor) + 1
end

-- one row of 6 bays per floor, cars face +X (towards the hub)
function Design.SlotLocal(slot)
	local floor = BaseLayout.FloorOf(slot)
	local col = (slot - 1) % BaseLayout.SlotsPerFloor
	return Vector3.new(-31, (floor - 1) * Design.FloorHeight, -37.5 + col * 15)
end

function Design.FloorTopY(floor)
	return Design.FloorY + (floor - 1) * Design.FloorHeight
end

-- real-size garage numbers (what players, cameras and prompts see)
BaseLayout.FloorHeight = Design.FloorHeight * S
BaseLayout.DeckEdgeX = Design.DeckEdgeX * S
BaseLayout.ElevatorLocal = Design.ElevatorLocal * S
BaseLayout.PortalLocal = Design.PortalLocal * S
BaseLayout.BackWallX = Design.BackWallX * S
BaseLayout.LaneX = Design.LaneX * S
BaseLayout.PlotX, BaseLayout.PlotZ = Design.PlotX * S, Design.PlotZ * S -- the shrunken plot (footprint) size
-- these stand OUTSIDE the shrunken garage at full size (players walk up to them): the throw platform on the forecourt
-- in front of the open side, the garage terminal beside it and the spawn between the platform and the hub
BaseLayout.TrapLocal = Vector3.new(42, 0, 0)
BaseLayout.TrapHalf = 10.5 -- the platform's plinth (the upgrades reach about 12.3 on a diagonal)
BaseLayout.TerminalLocal = Vector3.new(33, 0, 17.5)
BaseLayout.SpawnLocal = Vector3.new(62, 0, 0)

function BaseLayout.SlotLocal(slot)
	return Design.SlotLocal(slot) * S
end

function BaseLayout.FloorTopY(floor)
	return BaseLayout.FloorY + (floor - 1) * BaseLayout.FloorHeight
end

-- v30 ring: local +X (the open front and the platform) looks at the hub centre
function BaseLayout.GetBaseCFrame(index)
	local c = MapConfig.BaseCenters[index]
	local h = MapConfig.Hub
	local yaw = math.atan2(-(h.z - c.z), h.x - c.x)
	return CFrame.new(c.x, 0, c.z) * CFrame.Angles(0, yaw, 0)
end

function BaseLayout.ToWorld(index, localPos)
	return BaseLayout.GetBaseCFrame(index):PointToWorldSpace(localPos)
end

function BaseLayout.SlotCFrame(index, slot)
	local p = BaseLayout.SlotLocal(slot)
	return BaseLayout.GetBaseCFrame(index) * CFrame.new(p.X, BaseLayout.FloorY + p.Y, p.Z)
end

-- shrinks a garage piece built at full size in the design frame of `bcf` (a base model or a runtime floor) around
-- the garage origin at deck height: design point (x, y, z) lands on (x * Scale, FloorY + (y - FloorY) * Scale, z * Scale)
function BaseLayout.Shrink(model, bcf)
	model.WorldPivot = bcf * CFrame.new(0, BaseLayout.FloorY, 0)
	model:ScaleTo(model:GetScale() * S)
end

-- parked cars are shown at the garage's scale; the reveal clone reads ShowcaseScale to scale back to full size
BaseLayout.CarScale = S

return BaseLayout
