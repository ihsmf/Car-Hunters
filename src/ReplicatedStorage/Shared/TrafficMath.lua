local MapConfig = require(script.Parent.MapConfig)
local VehicleKinds = require(script.Parent.VehicleKinds)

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
	local sideShared = {}
	for _, side in ipairs({ -1, 1 }) do
		for i = 1, lps do
			local zoff
			if side == -1 then
				zoff = -(med / 2) - lw * (i - 0.5)
			else
				zoff = (med / 2) + lw * (i - 0.5)
			end
			local dir = (side == -1) and 1 or -1
			if road.packs then
				-- v31 Circuit: every lane of a side runs one shared schedule of dense packs with long gaps between
				-- them (cross after the LAST car of a pack). Own rng draws: the other roads are unchanged.
				local pk = road.packs
				-- one schedule for BOTH sides (review fix): the two directions meet at the middle crossing (x = 0) at the
				-- same moments, so the gap after the LAST car is open on both sides of the median together
				local sh = sideShared.all
				if not sh then
					sh = { speed = road.speed[1] + (road.speed[2] - road.speed[1]) * rng(), loop = M.Length * pk.loopMul, packs = {} }
					local per = sh.loop / pk.count
					for p = 1, pk.count do
						local size = pk.size[1] + math.floor(rng() * (pk.size[2] - pk.size[1] + 1))
						table.insert(sh.packs, { o = (p - 1) * per + rng() * pk.jitter * per, size = size })
					end
					sh.phase = rng() * sh.loop
					local sg = MapConfig.Surge
					local period = sg.period[1] + (sg.period[2] - sg.period[1]) * rng()
					sh.surgeW = 2 * math.pi / period
					sh.surgeA = (road.surge or sg.amp) * sh.speed / sh.surgeW
					sh.surgePhase = rng() * 2 * math.pi
					sideShared.all = sh
				end
				local offsets, kinds, colors, packLast, packFirst = {}, {}, {}, {}, {}
				local shift = (i - 1) * pk.spacing / lps
				for _, pack in ipairs(sh.packs) do
					for j = 0, pack.size - 1 do
						table.insert(offsets, pack.o + j * pk.spacing + shift)
						local k = #offsets
						kinds[k] = road.kinds[math.floor(rng() * #road.kinds) + 1]
						colors[k] = math.floor(rng() * #MapConfig.TrafficColors) + 1
						packLast[k] = (j == 0 and i == 1) or nil
						packFirst[k] = (j == pack.size - 1 and i == lps) or nil
					end
				end
				local lane = {
					road = ri, index = #M.Lanes + 1, side = side, dir = dir, z = road.z + zoff, laneNo = i,
					speed = sh.speed, count = #offsets, spacing = pk.spacing, offsets = offsets, kinds = kinds,
					colors = colors, phase = sh.phase, loop = sh.loop, packLast = packLast, packFirst = packFirst, packs = pk,
					surgeW = sh.surgeW, surgeA = sh.surgeA, surgePhase = sh.surgePhase,
				}
				table.insert(lanes, lane)
				table.insert(M.Lanes, lane)
				continue
			end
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
				road = ri, index = #M.Lanes + 1, side = side, dir = dir, z = road.z + zoff, laneNo = i,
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
				if road.drift and i == 1 then
					lane.weaveA = nil -- v31 Drift: inner lanes drift in arcs instead (the median stays safe)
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
	for _, lane in ipairs(lanes) do
		lane.lens = {}
		for k = 1, lane.count do
			lane.lens[k] = VehicleKinds[lane.kinds[k]].L
		end
		if road.barrier then
			-- v31 Industrial boom gate at x = road.barrier.x: front bumpers stop `gap` studs before the crossing
			local b = road.barrier
			local dc = ((lane.dir > 0) and b.x or -b.x) - M.MinX
			lane.bar = { S0 = dc - b.half - b.gap, P = b.period, H = b.hold, R = b.recover, off = b.offset, cache = {} }
		end
		if road.laneChange then
			-- v31 Neon: cars swerve into the neighbour lane of their side and back, turn signal first
			for _, other in ipairs(lanes) do
				if other ~= lane and other.side == lane.side and math.abs(other.laneNo - lane.laneNo) == 1 then
					lane.lcTarget = other
				end
			end
			lane.lc = road.laneChange
			lane.lcA = math.abs(lane.lcTarget.z - lane.z)
			lane.lcCache = {}
		end
		if road.drift and lane.laneNo == 1 then
			-- v31 Drift: inner-lane cars drift out in an arc over the outer lane of their side and back
			for _, other in ipairs(lanes) do
				if other.side == lane.side and other.laneNo == 2 then
					lane.driftTarget = other
				end
			end
			lane.drift = road.drift
			lane.driftA = math.abs(lane.driftTarget.z - lane.z)
			lane.driftCache = {}
		end
	end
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

-- server, Studio only: make the first barrier road's gate drop `lead` seconds from now
function M.TestBarrier(lead)
	local t = M.Now()
	for _, r in ipairs(MapConfig.Roads) do
		if r.barrier then
			workspace:SetAttribute("BarrierShift", (t + lead - r.barrier.offset) % r.barrier.period)
			return
		end
	end
end

-- traffic time for server time t
function M.TrafficTime(t)
	local cl = M.Clock
	local inside = math.clamp(t - cl.from, 0, math.max(0, cl.untilT - cl.from))
	return t - cl.offset - (1 - cl.factor) * inside
end

-- v31 Studio test (OwnerService "barrier"): a replicated shift of every barrier cycle, so the gate drops on demand
M.BarShift = 0
-- v31 batch 2 Studio tests (replicated, read by server and clients alike): gust / drawbridge cycle shifts and a forced
-- drift time (traffic seconds)
M.GustShift, M.BridgeShift, M.DriftTestT = 0, 0, nil
M.TugShift, M.FloodShift = 0, 0
local function readBarShift()
	local v = workspace:GetAttribute("BarrierShift") or 0
	if v ~= M.BarShift then
		M.BarShift = v
		for _, lane in ipairs(M.Lanes) do
			if lane.bar then
				table.clear(lane.bar.cache)
			end
		end
	end
	M.GustShift = workspace:GetAttribute("GustShift") or 0
	M.TugShift = workspace:GetAttribute("TugShift") or 0 -- v31 batch 3 Studio tests (Alt+9 / Alt+0)
	M.FloodShift = workspace:GetAttribute("FloodShift") or 0
	M.BridgeShift = workspace:GetAttribute("BridgeShift") or 0
	local d = workspace:GetAttribute("DriftTest")
	if d ~= M.DriftTestT then
		M.DriftTestT = d
		for _, lane in ipairs(M.Lanes) do
			if lane.driftCache then
				table.clear(lane.driftCache)
			end
		end
	end
end

-- server, Studio only: next desert gust in `lead` s / the first drawbridge leaf starts to BLINK in `lead` s / every
-- inner drift-lane car with a clear outer lane drifts in `lead` s (arc preview from lead - preview)
function M.TestGust(lead)
	workspace:SetAttribute("GustShift", (M.Now() + lead) % MapConfig.Gust.period)
end
function M.TestBridge(lead)
	local b = MapConfig.Bridge
	workspace:SetAttribute("BridgeShift", (M.Now() + lead - b.spans[1].offset - b.open) % b.period)
end
function M.TestDrift(lead)
	workspace:SetAttribute("DriftTest", M.Now() + lead)
end

-- traffic time now (use this instead of GetServerTimeNow() for car positions)
function M.Now()
	readClock()
	readBarShift()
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

-- lane progress (studs) at traffic time t: every car of the lane is progress + its own offset
local function prog(lane, t)
	local surge = lane.surgeA and lane.surgeA * math.sin(lane.surgeW * t + lane.surgePhase) or 0
	return lane.speed * t + surge
end
M.Progress = prog

local function trim(cache)
	cache.n = (cache.n or 0) + 1
	if cache.n > 6 then
		table.clear(cache)
		cache.n = 1
	end
end

-- v31 Industrial barrier. Each cycle (period P, traffic time) the gate is down for H seconds from a = cyc * P + off.
-- Cars that reach their queue spot during [a, a + H] stop there (front car `gap` studs before the crossing, the rest
-- queued 5 studs apart); at a + H they all leave and win the lost distance back over R seconds. The catch-up is one
-- shared curve for the whole queue, so the gap between two cars always lies between its queued and its free value.
function M.BarrierCycle(bar, t)
	local off = bar.off + M.BarShift
	local cyc = math.floor((t - off) / bar.P)
	return cyc, cyc * bar.P + off
end

local function barrierQueue(lane, cyc, a)
	local bar = lane.bar
	local q = bar.cache[cyc]
	if q then
		return q
	end
	trim(bar.cache)
	local pa = prog(lane, a)
	local travel = prog(lane, a + bar.H) - pa
	local order = {}
	for k = 1, lane.count do
		local da = (pa + lane.phase + lane.offsets[k]) % lane.loop
		local g = (bar.S0 - lane.lens[k] / 2 - da) % lane.loop -- studs until its front bumper reaches the stop line
		table.insert(order, { k = k, g = g }) -- cars just past the line sort last (g near loop)
	end
	table.sort(order, function(x, y)
		return x.g < y.g
	end)
	q = { pa = pa, travel = travel, need = {} }
	local Q = 0
	for _, o in ipairs(order) do
		local need = math.max(0, o.g - Q)
		if travel <= need then
			break
		end
		q.need[o.k] = need
		Q = Q + lane.lens[o.k] + 5
	end
	bar.cache[cyc] = q
	return q
end

-- progress lag (studs) of car k at time t from the barrier
local function barrierLag(lane, k, t)
	local bar = lane.bar
	local cyc, a = M.BarrierCycle(bar, t)
	local dt = t - a
	if dt > bar.H + bar.R then
		return 0
	end
	local q = barrierQueue(lane, cyc, a)
	local need = q.need[k]
	if not need then
		return 0
	end
	if dt <= bar.H then
		return math.max(0, prog(lane, t) - q.pa - need)
	end
	local u = (dt - bar.H) / bar.R
	return (q.travel - need) * (1 - u * u * (3 - 2 * u))
end

-- barrier phase for the telegraphs (traffic time): state, seconds into it, seconds left. States:
--   "closing" gate about to drop (walk light READY), "down" gate down, cars still clearing (READY),
--   "walk" the crossing is clear (GO), "hurry" the gate rises soon (leave the road), "rising" (STOP), "open" (STOP)
function M.BarrierPhase(road, t)
	local b = road.barrier
	local off = b.offset + M.BarShift
	local dt = (t - off) % b.period
	local walkEnd = b.hold - b.endGap
	if dt < b.clear then
		return "down", dt, b.clear - dt
	elseif dt < walkEnd - b.hurry then
		return "walk", dt - b.clear, walkEnd - b.hurry - dt
	elseif dt < walkEnd then
		return "hurry", dt - (walkEnd - b.hurry), walkEnd - dt
	elseif dt < b.hold then
		return "rising", dt - walkEnd, b.hold - dt
	elseif dt > b.period - b.warn then
		return "closing", dt - (b.period - b.warn), b.period - dt
	end
	return "open", dt - b.hold, b.period - b.warn - dt
end

-- base loop position (no barrier) of car k
local function baseD(lane, k, t)
	return (prog(lane, t) + lane.phase + lane.offsets[k]) % lane.loop
end
local function dToX(lane, d)
	local x = M.MinX + d
	return (lane.dir < 0) and -x or x
end

-- v31 Neon lane changes: cycle c (period lc.every) lets the cars of lane 1 (even c) or lane 2 (odd c) of each side
-- swerve out and back; a car goes with chance lc.chance and only if the neighbour lane stays clear of it throughout.
local function hash(a, b, c)
	local h = (a * 73856093 + b * 19349663 + c * 83492791) % 2147483647
	h = (h * 16807) % 2147483647
	h = (h * 16807) % 2147483647
	return h / 2147483647
end
local LC_SIGNAL, LC_MOVE, LC_STAY = 1.6, 1.0, 2.0 -- signal 1.6 s, swerve 1 s, stay 2 s, swerve back 1 s
M.LaneChangeTimes = { signal = LC_SIGNAL, move = LC_MOVE, stay = LC_STAY }
local function laneChangeStart(lane, k, c)
	local lc = lane.lc
	local cache = lane.lcCache[c]
	if not cache then
		trim(lane.lcCache)
		cache = {}
		lane.lcCache[c] = cache
		if (c % 2 == 0) == (lane.laneNo == 1) then
			local tgt = lane.lcTarget
			for kk = 1, lane.count do
				if hash(lane.index, kk, c) < lc.chance then
					local span = lc.every - 2 * LC_MOVE - LC_STAY - LC_SIGNAL - 1.2
					local T = c * lc.every + LC_SIGNAL + 0.4 + hash(kk, lane.index, c + 7) * span
					local ok = true
					for s = T - 0.5, T + 2 * LC_MOVE + LC_STAY + 0.5, 0.25 do
						local xk = dToX(lane, baseD(lane, kk, s))
						for m = 1, tgt.count do
							if math.abs(xk - dToX(tgt, baseD(tgt, m, s))) < (lane.lens[kk] + tgt.lens[m]) / 2 + 6 then
								ok = false
								break
							end
						end
						if not ok then
							break
						end
					end
					cache[kk] = ok and T or false
				end
			end
		end
	end
	return cache[k]
end

-- lane change of car k at t: 0..1 towards lcTarget (and the start time T of its manoeuvre, if any)
function M.LaneShift(lane, k, t)
	local lc = lane.lc
	if not lc then
		return 0
	end
	local T = laneChangeStart(lane, k, math.floor(t / lc.every))
	if not T then
		return 0
	end
	local dt = t - T
	local u
	if dt <= 0 or dt >= 2 * LC_MOVE + LC_STAY then
		return 0, T
	elseif dt < LC_MOVE then
		u = dt / LC_MOVE
	elseif dt < LC_MOVE + LC_STAY then
		return 1, T
	else
		u = (2 * LC_MOVE + LC_STAY - dt) / LC_MOVE
	end
	return u * u * (3 - 2 * u), T
end

-- turn signal of car k at t: -1 / +1 = the world z direction it is about to move, 0 = off;
-- second value = seconds until the swerve starts (<= 0 while it is moving)
function M.TurnSignal(lane, k, t)
	local lc = lane.lc
	if not lc then
		return 0
	end
	local c = math.floor((t + LC_SIGNAL + 0.5) / lc.every)
	for _, cc in ipairs({ c, c - 1 }) do
		local T = laneChangeStart(lane, k, cc)
		if T then
			local dir = (lane.lcTarget.z > lane.z) and 1 or -1
			local dt = t - T
			if dt >= -LC_SIGNAL and dt < LC_MOVE then
				return dir, -dt
			elseif dt >= LC_MOVE + LC_STAY - LC_SIGNAL and dt < 2 * LC_MOVE + LC_STAY then
				return -dir, LC_MOVE + LC_STAY - dt
			end
		end
	end
	return 0
end

-- v31 Drift: cycle c (period dr.every) lets inner-lane cars (chance dr.chance) drift out over the outer lane and back
-- in dr.dur s, only when the outer lane stays clear of the car throughout. A Studio test time (DriftTest) replaces the
-- draws of its cycle: every car whose outer lane is clear drifts at exactly that time.
local function driftStart(lane, k, c)
	local dr = lane.drift
	local cache = lane.driftCache[c]
	if not cache then
		trim(lane.driftCache)
		cache = {}
		lane.driftCache[c] = cache
		local tgt = lane.driftTarget
		local test = M.DriftTestT
		local forced = test and math.floor(test / dr.every) == c
		for kk = 1, lane.count do
			local T
			if forced then
				T = test
			elseif hash(lane.index, kk, c + 101) < dr.chance then
				local span = dr.every - dr.dur - dr.preview - 1
				T = c * dr.every + dr.preview + 0.4 + hash(kk, lane.index, c + 211) * span
			end
			if T then
				local ok = true
				for s = T - 0.5, T + dr.dur + 0.5, 0.25 do
					local xk = dToX(lane, baseD(lane, kk, s))
					for m = 1, tgt.count do
						if math.abs(xk - dToX(tgt, baseD(tgt, m, s))) < (lane.lens[kk] + tgt.lens[m]) / 2 + 6 then
							ok = false
							break
						end
					end
					if not ok then
						break
					end
				end
				cache[kk] = ok and T or false
			end
		end
	end
	return cache[k]
end

-- drift of car k at t: 0..1 of the way to the outer lane centre (a smooth arc out and back), and its start time T
function M.DriftShift(lane, k, t)
	local dr = lane.drift
	if not dr then
		return 0
	end
	local c = math.floor(t / dr.every)
	for _, cc in ipairs({ c, c - 1 }) do
		local T = driftStart(lane, k, cc)
		if T and t >= T and t < T + dr.dur then
			return (1 - math.cos(2 * math.pi * (t - T) / dr.dur)) / 2, T
		end
	end
	return 0
end

-- the drift of car k previewed at t (from dr.preview s before it starts until it ends): its start time T, or nil
function M.DriftPreview(lane, k, t)
	local dr = lane.drift
	if not dr then
		return nil
	end
	local c = math.floor((t + dr.preview) / dr.every)
	for _, cc in ipairs({ c, c - 1 }) do
		local T = driftStart(lane, k, cc)
		if T and t >= T - dr.preview and t < T + dr.dur then
			return T
		end
	end
	return nil
end

-- loop position of car k (barrier stops included)
function M.CarD(lane, k, t)
	local p = prog(lane, t)
	if lane.bar then
		p = p - barrierLag(lane, k, t)
	end
	return (p + lane.phase + lane.offsets[k]) % lane.loop
end

function M.CarX(lane, k, t)
	return dToX(lane, M.CarD(lane, k, t))
end

-- lane centre z of car k at time t (drift lanes weave side to side, neon cars change lanes)
function M.CarZ(lane, k, t)
	if lane.drift then
		return lane.z + (lane.driftTarget.z - lane.z) * M.DriftShift(lane, k, t)
	end
	if lane.weaveA then
		return lane.z + lane.weaveA * math.sin(lane.weaveW * t + lane.weavePh[k])
	end
	if lane.lc then
		return lane.z + (lane.lcTarget.z - lane.z) * M.LaneShift(lane, k, t)
	end
	return lane.z
end

-- body yaw offset for weaving / lane-changing cars (multiply onto the car's travel frame)
function M.CarYaw(lane, k, t)
	local dz
	if lane.weaveA then
		dz = lane.weaveA * lane.weaveW * math.cos(lane.weaveW * t + lane.weavePh[k])
	elseif lane.lc then
		dz = (M.CarZ(lane, k, t + 0.05) - M.CarZ(lane, k, t - 0.05)) / 0.1
	elseif lane.drift then
		dz = 1.8 * (M.CarZ(lane, k, t + 0.05) - M.CarZ(lane, k, t - 0.05)) / 0.1 -- nose past the path: oversteer
	else
		return 0
	end
	return -math.atan2(dz, lane.speed) * lane.dir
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

---------------------------------------------------------------- v31 Desert wind gusts (traffic clock)
local G = MapConfig.Gust
local function gustDir(c)
	return (hash(c, 17, 29) < 0.5) and -1 or 1
end
-- gust state at traffic time t: "calm" | "warn" | "gust", seconds left in it, world z direction of the current (gust)
-- or the coming gust (calm / warn), push strength 0..1
function M.GustState(t)
	local u = t - M.GustShift
	local c = math.floor(u / G.period)
	local dt = u - c * G.period
	if dt < G.blow then
		return "gust", G.blow - dt, gustDir(c), math.clamp(math.min(dt, G.blow - dt) / G.ramp, 0, 1)
	elseif dt >= G.period - G.warn then
		return "warn", G.period - dt, gustDir(c + 1), 0
	end
	return "calm", G.period - G.warn - dt, gustDir(c + 1), 0
end

-- v31 review fix: the client hit band of the gust roads: within maxW / 2 + 1 (+1 slack) of any lane centre, maxW the
-- widest kind on that road. Shelter never counts in it and no gust step may carry anyone into it.
local gustBands = {}
if G then
	for _, rid in ipairs(MapConfig.Zones[G.zone].roads) do
		local r = MapConfig.Roads[rid]
		local maxW = 0
		for _, kind in ipairs(r.kinds) do
			maxW = math.max(maxW, VehicleKinds[kind].W)
		end
		for _, lane in ipairs(M.RoadLanes[rid]) do
			table.insert(gustBands, { z = lane.z, h = maxW / 2 + 2 })
		end
	end
end
function M.GustInBand(z)
	for _, b in ipairs(gustBands) do
		if math.abs(z - b.z) <= b.h then
			return true
		end
	end
	return false
end

-- true on the lee side of a concrete block (or pressed against its windward face) for wind towards dir; never inside
-- the traffic hit band
function M.GustSheltered(x, z, dir)
	if M.GustInBand(z) then
		return false
	end
	for _, b in ipairs(G.blocks) do
		if math.abs(x - b.x) <= b.w / 2 + 1.5 then
			local d = (z - b.z) * dir -- downwind distance from the block centre
			if d >= -(b.d / 2 + 2) and d <= b.d / 2 + G.shelter then
				return true
			end
		end
	end
	return false
end

-- gust push (studs/s along z) for a player at (x, z)
function M.GustPush(x, z, t)
	if z < G.z1 or z > G.z2 then
		return 0
	end
	local st, _, dir, s = M.GustState(t)
	if st ~= "gust" or s <= 0 or M.GustSheltered(x, z, dir) then
		return 0
	end
	return dir * G.speed * s
end

-- in a traffic lane (on the asphalt, off the median)?
function M.InLanes(z)
	local ri = M.RoadAtZ(z, 0)
	if not ri then
		return false
	end
	local r = MapConfig.Roads[ri]
	return math.abs(z - r.z) > r.median / 2
end

-- z displacement of one push step (client movement): nobody is carried from a kerb, the median or the ground into a lane
function M.GustStep(x, z, t, dt)
	local v = M.GustPush(x, z, t)
	if v == 0 then
		return 0
	end
	local nz = z + v * dt
	if M.InLanes(nz) and not M.InLanes(z) then
		return 0
	end
	-- v31 review fix: never into a car's hit band (+1 slack) either: inside a band a step may only move away from the lane
	for _, b in ipairs(gustBands) do
		if math.abs(nz - b.z) <= b.h and math.abs(nz - b.z) < math.abs(z - b.z) then
			return 0
		end
	end
	return v * dt
end

---------------------------------------------------------------- v31 Bridge drawbridge leaves (traffic clock)
local BR = MapConfig.Bridge
-- leaf state at traffic time t: "down" | "blink" | "clear" | "lifting" | "up" | "lowering", seconds left in it,
-- lift 0..1 (0 = flat and walkable, 1 = BR.angle up)
function M.BridgeState(span, t)
	local dt = (t - span.offset - M.BridgeShift) % BR.period
	local e1 = BR.open
	local e2 = e1 + BR.warn
	local e3 = e2 + BR.push
	local e4 = e3 + BR.move
	local e5 = e4 + BR.up
	if dt < e1 then
		return "down", e1 - dt, 0
	elseif dt < e2 then
		return "blink", e2 - dt, 0
	elseif dt < e3 then
		return "clear", e3 - dt, 0
	elseif dt < e4 then
		local u = (dt - e3) / BR.move
		return "lifting", e4 - dt, u * u * (3 - 2 * u)
	elseif dt < e5 then
		return "up", e5 - dt, 1
	end
	local u = (BR.period - dt) / BR.move
	return "lowering", BR.period - dt, u * u * (3 - 2 * u)
end

-- v31 review fix: the leaf a point is on, in leaf-local coordinates (works while it is lifted): span, its state and
-- the distance l from the hinge along the deck (nil when not on a leaf). HRP heights up to 14 above the deck count
-- (a jump peaks near 9.7: a jumping player must stay "on the leaf" or the client's step-on undo would loop).
local DECK_Y = 0.4
function M.LeafAt(x, y, z, t)
	if not BR or math.abs(x - BR.x) > BR.w / 2 + 0.5 then
		return nil
	end
	for _, sp in ipairs(BR.spans) do
		local st, _, lift = M.BridgeState(sp, t)
		local a = math.rad(BR.angle) * lift
		local ra, ry = (z - sp.hinge) * sp.dir, y - DECK_Y
		local l = ra * math.cos(a) + ry * math.sin(a)
		local h = -ra * math.sin(a) + ry * math.cos(a)
		local L = sp.z2 - sp.z1
		if ra >= -0.5 and l >= -0.5 and l <= L + 0.5 and h >= -1 and h <= 14 then -- (ra: never the bank behind the hinge)
			return sp, st, l
		end
	end
	return nil
end

-- push (studs/s along z) for a player at (x, y, z) walking at `walk`: from CLEAR until the leaf is down again, anyone
-- on it slides to its nearer end (the bank or the island, both solid ground) at max(pushSpeed, walk + 9), so even
-- walking against it they are off within the CLEAR time. Lifting itself never wrecks.
function M.BridgePush(x, y, z, t, walk)
	local sp, st, l = M.LeafAt(x, y, z, t)
	if not sp or st == "down" or st == "blink" then
		return 0
	end
	local v = math.max(BR.pushSpeed, (walk or 0) + 9)
	return (l < (sp.z2 - sp.z1) / 2) and -sp.dir * v or sp.dir * v
end

-- v31 Airport baggage tug (MapConfig.Tug): one train per period on the shared traffic clock, the front at path distance
-- d = phase * speed. Units (tug + n trailers) sit at fixed distances behind the front along the same polyline, so the
-- trailers follow it exactly through the corner. Server HitTest and the client model read the same TugUnits.
local TG = MapConfig.Tug
if TG then
	TG.seg = {}
	local acc = 0
	for i = 1, #TG.path - 1 do
		local a, b = TG.path[i], TG.path[i + 1]
		local len = (b - a).Magnitude
		table.insert(TG.seg, { a = a, u = (b - a) / len, s0 = acc, len = len })
		acc = acc + len
	end
	TG.length = acc
end

-- the path point (x, z) and direction (ux, uz) at distance s along it
function M.TugAt(s)
	local seg = TG.seg[#TG.seg]
	for _, g in ipairs(TG.seg) do
		if s < g.s0 + g.len then
			seg = g
			break
		end
	end
	local k = s - seg.s0
	return seg.a.X + seg.u.X * k, seg.a.Y + seg.u.Y * k, seg.u.X, seg.u.Y
end

-- cycle index, front distance along the path, trailer count of this cycle
function M.TugState(t)
	local u = t - TG.offset - M.TugShift
	local c = math.floor(u / TG.period)
	local d = (u - c * TG.period) * TG.speed
	local n = TG.trailers[1] + math.floor(hash(c, 31, 977) * (TG.trailers[2] - TG.trailers[1] + 1))
	return c, d, n
end

-- path distance of each unit's centre behind the front (unit 0 = the tug)
function M.TugUnitBack(i)
	if i == 0 then
		return TG.tug.L / 2
	end
	return TG.tug.L + i * TG.hitch + (i - 0.5) * TG.trailer.L
end

-- every unit on the path at traffic time t: { x, z, ux, uz, L, W, H, i } (reused table, units off the path left out)
local unitsOut = {}
function M.TugUnits(t)
	table.clear(unitsOut)
	if not TG then
		return unitsOut
	end
	local _, d, n = M.TugState(t)
	for i = 0, n do
		local s = d - M.TugUnitBack(i)
		if s >= 0 and s <= TG.length then
			local x, z, ux, uz = M.TugAt(s)
			local dim = (i == 0) and TG.tug or TG.trailer
			table.insert(unitsOut, { x = x, z = z, ux = ux, uz = uz, L = dim.L, W = dim.W, H = dim.H, i = i })
		end
	end
	return unitsOut
end

-- is pos inside a unit's hit box (+1 like the cars, + margin)? Returns the unit's x direction (for the knock-back)
function M.TugHit(pos, t, margin)
	if not TG or pos.Z < TG.b1 - 4 or pos.Z > TG.b2 + 4 then
		return nil
	end
	margin = margin or 0
	for _, u in ipairs(M.TugUnits(t)) do
		local dx, dz = pos.X - u.x, pos.Z - u.z
		local along = dx * u.ux + dz * u.uz
		local side = -dx * u.uz + dz * u.ux
		if math.abs(along) <= u.L / 2 + 1 + margin and math.abs(side) <= u.W / 2 + 1 + margin and pos.Y < MapConfig.RoadTopY + u.H + 2.5 then
			return (u.ux >= 0) and 1 or -1
		end
	end
	return nil
end

-- seconds until the tug front reaches path distance s (0 while the train is over s), the seconds until the last
-- trailer has passed s, and the trailer count of that train
function M.TugEta(s, t)
	local c, d, n = M.TugState(t)
	local tail = d - M.TugUnitBack(n) - TG.trailer.L / 2
	if d >= s and tail <= s then
		return 0, (s - tail) / TG.speed, n
	end
	if d < s then
		return (s - d) / TG.speed, (s - d + M.TugUnitBack(n) + TG.trailer.L / 2) / TG.speed, n
	end
	-- passed: the next cycle
	local n2 = TG.trailers[1] + math.floor(hash(c + 1, 31, 977) * (TG.trailers[2] - TG.trailers[1] + 1))
	local wait = TG.period - d / TG.speed + s / TG.speed
	return wait, wait + (M.TugUnitBack(n2) + TG.trailer.L / 2) / TG.speed, n2
end

-- path distance where the path crosses x = px (first crossing), nil if it never does
function M.TugCross(px)
	for _, g in ipairs(TG.seg) do
		local x0, x1 = g.a.X, g.a.X + g.u.X * g.len
		if (px - x0) * (px - x1) <= 0 and math.abs(g.u.X) > 1e-6 then
			return g.s0 + (px - x0) / g.u.X
		end
	end
	return nil
end

-- server, Studio only: the tug front reaches the middle crossing (x = 0) in `lead` s
function M.TestTug(lead)
	local s = M.TugCross(0)
	local now = M.Now()
	workspace:SetAttribute("TugShift", (now - TG.offset - (s / TG.speed - lead)) % TG.period)
end

-- v31 Storm flood (MapConfig.Flood) on the shared traffic clock: state "dry" | "warn" | "rise" | "flood" | "drain",
-- seconds left in it, water level 0..depth (studs above the ground)
local FL = MapConfig.Flood
function M.FloodState(t)
	local dt = (t - M.FloodShift) % FL.period
	local e1 = FL.dry
	local e2 = e1 + FL.warn
	local e3 = e2 + FL.rise
	local e4 = e3 + FL.full
	if dt < e1 then
		return "dry", e1 - dt, 0
	elseif dt < e2 then
		return "warn", e2 - dt, FL.warnDepth * (dt - e1) / FL.warn
	elseif dt < e3 then
		return "rise", e3 - dt, FL.warnDepth + (FL.depth - FL.warnDepth) * (dt - e2) / FL.rise
	elseif dt < e4 then
		return "flood", e4 - dt, FL.depth
	end
	return "drain", FL.period - dt, FL.depth * (FL.period - dt) / FL.drain
end

-- the basin at (x, z), or nil
function M.FloodBasin(x, z)
	if not FL then
		return nil
	end
	for _, b in ipairs(FL.basins) do
		if x >= b.x1 and x <= b.x2 and z >= b.z1 and z <= b.z2 then
			return b
		end
	end
	return nil
end

-- walk speed multiplier from the water at (x, z): 1 when dry / outside, `slow` at full depth (never kills, no push)
function M.FloodFactor(x, z, t)
	if not M.FloodBasin(x, z) then
		return 1
	end
	local _, _, level = M.FloodState(t)
	return 1 - (1 - FL.slow) * math.clamp(level / FL.depth, 0, 1)
end

-- server, Studio only: the flood WARN starts in `lead` s
function M.TestFlood(lead)
	workspace:SetAttribute("FloodShift", (M.Now() + lead - FL.dry) % FL.period)
end

return M
