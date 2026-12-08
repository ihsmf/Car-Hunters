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
-- v31 podium: the throw platform stands INSIDE the plot, on the forecourt strip in front of the garage, near the
-- walkway (+X edge) and pushed to the -Z side (the cars come in on the +Z side, the terminal stands at +Z). One rule
-- for every base. It is built at full size around its own origin (design numbers: plinth +-10.5, deck top 1.6 over
-- the old paving top 0.2) and shrunk by TrapScale with BaseLayout.ShrinkTrap, like the garage with Shrink.
BaseLayout.TrapScale = 0.65
BaseLayout.TrapDesignHalf = 10.5 -- the full-size plinth (the upgrades reach about 12.3 on a diagonal)
BaseLayout.TrapDesignGroundY = 0.2 -- the stage was designed standing on the plaza paving (top 0.2)
BaseLayout.TrapGroundY = 0.5 -- it now stands on the garage floor slab (top 0.5)
BaseLayout.TrapHalf = BaseLayout.TrapDesignHalf * BaseLayout.TrapScale -- ~6.8: the real plinth half size
BaseLayout.TrapReach = 13.2 * BaseLayout.TrapScale -- ~8.6: the real upgrade reach (level 4 corner pylons, 12.2 + 1)
do
	local reach, margin = BaseLayout.TrapReach, 2.6
	-- the +X edge of the plot minus the reach and a margin; the -Z edge plus the reach and a wider margin (neighbour side)
	BaseLayout.TrapLocal = Vector3.new(BaseLayout.PlotX / 2 - reach - 1.5, 0, -BaseLayout.PlotZ / 2 + reach + margin)
end
-- a height on the full-size stage (design y, paving at 0.2) -> real height over the base origin
function BaseLayout.TrapY(designY)
	return BaseLayout.TrapGroundY + (designY - BaseLayout.TrapDesignGroundY) * BaseLayout.TrapScale
end
BaseLayout.TrapDeckY = BaseLayout.TrapY(1.6) -- the real deck top (where the part lands and the car is shown)
BaseLayout.ThrowShowRadius = 24 -- the THROW button / platform card show within this flat distance of the podium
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

-- v31: the podium's design frame (full size, ground at TrapDesignGroundY) and its real frame (ground at TrapGroundY)
function BaseLayout.TrapFrames(bcf)
	local t = BaseLayout.TrapLocal
	return bcf * CFrame.new(t.X, BaseLayout.TrapDesignGroundY, t.Z), bcf * CFrame.new(t.X, BaseLayout.TrapGroundY, t.Z)
end

-- shrinks podium pieces built at full size around bcf * CFrame.new(TrapLocal.X, y, TrapLocal.Z) (the v30 numbers)
-- to TrapScale, standing on the garage floor. `model` must be a Model.
function BaseLayout.ShrinkTrap(model, bcf)
	local from, to = BaseLayout.TrapFrames(bcf)
	model.WorldPivot = from
	model:ScaleTo(model:GetScale() * BaseLayout.TrapScale)
	model:PivotTo(to)
end

-- where a full-size design CFrame of the podium ends up after ShrinkTrap
function BaseLayout.TrapMapCF(bcf, cf)
	local from, to = BaseLayout.TrapFrames(bcf)
	local rel = from:ToObjectSpace(cf)
	return to * CFrame.new(rel.Position * BaseLayout.TrapScale) * rel.Rotation
end

-- parked cars are shown at the garage's scale; the reveal clone reads ShowcaseScale to scale back to full size
BaseLayout.CarScale = S

return BaseLayout
