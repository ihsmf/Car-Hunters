local MapConfig = require(script.Parent.MapConfig)

local M = {}

M.Length = 2 * (MapConfig.MapHalfWidth + MapConfig.TunnelLength)
M.MinX = -(MapConfig.MapHalfWidth + MapConfig.TunnelLength)
M.VisibleHalfX = MapConfig.MapHalfWidth + 30

local function newRng(seed)
	local s = (math.floor(seed) % 2147483646) + 1
	return function()
		s = (s * 16807) % 2147483647
		return s / 2147483647
	end
end
M.NewRng = newRng

M.Lanes = {}
M.RoadLanes = {}

for ri, road in ipairs(MapConfig.Roads) do
	local rng = newRng(MapConfig.Seed + ri * 7919)
	local lanes = {}
	local lps, lw, med = road.lanesPerSide, road.laneWidth, road.median
	for _, side in ipairs({ -1, 1 }) do
		for i = 1, lps do
			local zoff
			if side == -1 then
				zoff = -(med / 2) - lw * (i - 0.5)
			else
				zoff = (med / 2) + lw * (i - 0.5)
			end
			local dir = (side == -1) and 1 or -1
			local speed = road.speed[1] + (road.speed[2] - road.speed[1]) * rng()
			local spacing = road.spacing[1] + (road.spacing[2] - road.spacing[1]) * rng()
			local loop = road.loop or M.Length -- trains/planes run a long loop so they show up rarely
			local n = road.count or math.max(2, math.floor(loop / spacing + 0.5))
			local S = loop / n
			local offsets, kinds, colors = {}, {}, {}
			for k = 1, n do
				offsets[k] = (k - 1) * S + (rng() * 2 - 1) * 0.18 * S
				kinds[k] = road.kinds[math.floor(rng() * #road.kinds) + 1]
				colors[k] = math.floor(rng() * #MapConfig.TrafficColors) + 1
			end
			local lane = {
				road = ri, index = #M.Lanes + 1, side = side, dir = dir, z = road.z + zoff,
				speed = speed, count = n, spacing = S, offsets = offsets, kinds = kinds,
				colors = colors, phase = rng() * loop, loop = loop,
			}
			if road.weave then
				lane.weaveA = road.weave
				lane.weaveW = 2 * math.pi / (2.2 + rng() * 1.6)
				lane.weavePh = {}
				for k = 1, n do
					lane.weavePh[k] = rng() * 2 * math.pi
				end
			end
			local sg = MapConfig.Surge
			if sg then
				local period = sg.period[1] + (sg.period[2] - sg.period[1]) * rng()
				lane.surgeW = 2 * math.pi / period
				lane.surgeA = (road.surge or sg.amp) * speed / lane.surgeW
				lane.surgePhase = rng() * 2 * math.pi
			end
			table.insert(lanes, lane)
			table.insert(M.Lanes, lane)
		end
	end
	M.RoadLanes[ri] = lanes
end

-- v31 Slow Traffic event: traffic runs on its own clock tau(t) = t - offset - (1 - factor) * (time spent inside the
-- current slow window), continuous whenever the speed changes. Server and clients read ONE replicated string attribute
-- on Workspace ("TrafficClock" = "offset,from,until,factor"), so every car stays exactly where the server has it.
-- Bosses, falling cars and the ship do not use this clock.
M.Clock = { offset = 0, from = 0, untilT = 0, factor = 1 }
local clockStr
local function readClock()
	local str = workspace:GetAttribute("TrafficClock")
	if str ~= clockStr then
		clockStr = str
		local a, b, c, d = string.match(str or "", "^([%-%d%.]+),([%-%d%.]+),([%-%d%.]+),([%-%d%.]+)$")
		local cl = M.Clock
		if a then
			cl.offset, cl.from, cl.untilT, cl.factor = tonumber(a), tonumber(b), tonumber(c), tonumber(d)
		else
			cl.offset, cl.from, cl.untilT, cl.factor = 0, 0, 0, 1
		end
	end
end

-- traffic time for server time t
function M.TrafficTime(t)
	local cl = M.Clock
	local inside = math.clamp(t - cl.from, 0, math.max(0, cl.untilT - cl.from))
	return t - cl.offset - (1 - cl.factor) * inside
end

-- traffic time now (use this instead of GetServerTimeNow() for car positions)
function M.Now()
	readClock()
	return M.TrafficTime(workspace:GetServerTimeNow())
end

-- server: run traffic at `factor` from `from` until `untilT` (server times). The previous window is folded into the
-- offset first, so the clock never jumps; ending a window early = calling this with untilT = now.
function M.SetSlow(from, untilT, factor)
	readClock()
	local cl = M.Clock
	local now = workspace:GetServerTimeNow()
	if cl.from <= now and now < cl.untilT then
		cl.untilT = now -- cut the running window at now
	end
	cl.offset = cl.offset + (1 - cl.factor) * math.max(0, cl.untilT - cl.from)
	cl.from, cl.untilT, cl.factor = from, untilT, factor
	clockStr = string.format("%.4f,%.4f,%.4f,%.4f", cl.offset, cl.from, cl.untilT, cl.factor)
	workspace:SetAttribute("TrafficClock", clockStr)
end

-- server: end the running slow window at server time t (a little in the future, so every client has the new
-- attribute before the clock bends; no jump). No-op when no window is running or it already ends by t.
function M.EndSlowAt(t)
	readClock()
	local cl = M.Clock
	if cl.untilT > t and cl.from < cl.untilT then
		cl.untilT = math.max(t, cl.from)
		clockStr = string.format("%.4f,%.4f,%.4f,%.4f", cl.offset, cl.from, cl.untilT, cl.factor)
		workspace:SetAttribute("TrafficClock", clockStr)
	end
end

function M.CarX(lane, k, t)
	local surge = lane.surgeA and lane.surgeA * math.sin(lane.surgeW * t + lane.surgePhase) or 0
	local d = (lane.speed * t + surge + lane.phase + lane.offsets[k]) % lane.loop
	local x = M.MinX + d
	if lane.dir < 0 then
		x = -x
	end
	return x
end

-- lane centre z of car k at time t (drift lanes weave side to side)
function M.CarZ(lane, k, t)
	if lane.weaveA then
		return lane.z + lane.weaveA * math.sin(lane.weaveW * t + lane.weavePh[k])
	end
	return lane.z
end

function M.RoadAtZ(z, margin)
	margin = margin or 0
	for ri, road in ipairs(MapConfig.Roads) do
		if math.abs(z - road.z) <= road.width / 2 + margin then
			return ri
		end
	end
	return nil
end

return M
