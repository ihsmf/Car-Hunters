-- v31 district hazard telegraphs (client only, read-only): everything is computed from the shared traffic clock
-- (TrafficMath.Now), the same numbers the server hit test uses, so what a warning shows is what will happen.
--   Industrial: boom gates lower / rise, walk lights READY -> WALK (countdown) -> HURRY -> STOP
--   Neon: blinking corner lights + a chevron above every car that is about to change lanes (and back)
--   Circuit: the LAST car of each pack carries a tall checkered flag; cross once it has passed
--   Desert: wind vanes turn to the coming gust (arrow + sock) with a countdown, a HUD arrow in the district; the gust
--           push itself is applied here (client movement, TrafficMath.GustStep: capped, never off a kerb into a lane)
--   Drift: a pink chevron arc is painted on the road along the exact path of every drift, 2 s before it starts, with
--          lights marching along it towards the car's way
--   Bridge: drawbridge leaves blink (stripes + beacons + signals LIFTING IN n), then CLEAR OFF pushes anyone on a leaf
--           to its nearer end (bank or island) while it is still flat, then the leaf lifts; signals count down to GO
--   Airport: the baggage tug + trailers drive on TrafficMath.TugUnits; the chevrons of its painted lane light up and
--            march towards it `warn` s before it arrives; signals on the sidewalks say TUG IN n / TUG CROSSING / CLEAR
--   Storm: beacons round each lowland flash with FLOOD IN n while the water starts to rise, then FLOODED - SLOW /
--          DRAINING; the water slab follows TrafficMath.FloodState (the slow-down itself is in SpeedLanes)
-- Every warning uses words / shapes / motion, never colour alone, and none needs sound.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MapConfig = require(Shared:WaitForChild("MapConfig"))
local TrafficMath = require(Shared:WaitForChild("TrafficMath"))
local VehicleKinds = require(Shared:WaitForChild("VehicleKinds"))
local Net = require(Shared:WaitForChild("Net"))

local C = Color3.fromRGB
local Hazards = {}

local RED, AMBER, GREEN, WHITE, DARK = C(235, 50, 40), C(255, 180, 30), C(60, 220, 90), C(255, 255, 255), C(20, 20, 24)
local Perf = require(script.Parent:WaitForChild("Perf"))
-- studs from the camera (z) to animate a road's hazards: the same distance TrafficRenderer shows the cars at, so no
-- flag / lamp ever floats where the cars are not drawn (review fix)
local ACTIVE = { HIGH = 380, MED = 260, LOW = 190 }
local function nearDist()
	return ACTIVE[Perf.Level()] or ACTIVE.HIGH
end

-- tagged instances, cached (no GetTagged per frame)
local tagged = {}
local function tagList(tag)
	local list = tagged[tag]
	if not list then
		list = {}
		tagged[tag] = list
		for _, inst in ipairs(CollectionService:GetTagged(tag)) do
			table.insert(list, inst)
		end
		CollectionService:GetInstanceAddedSignal(tag):Connect(function(inst)
			table.insert(list, inst)
		end)
		CollectionService:GetInstanceRemovedSignal(tag):Connect(function(inst)
			local i = table.find(list, inst)
			if i then
				table.remove(list, i)
			end
		end)
	end
	return list
end

local folder
local function part(name, size, color, mat)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Parent = folder
	return p
end

-- pools of telegraph parts, keyed per car; parked far below when unused
local PARK = CFrame.new(0, -400, 0)
local pools = {}
local function pool(kind, make)
	local p = pools[kind]
	if not p then
		p = { make = make, free = {}, used = {}, live = {} }
		pools[kind] = p
	end
	return p
end
local function take(p, key)
	local obj = p.used[key]
	if not obj then
		obj = table.remove(p.free) or p.make()
		p.used[key] = obj
	end
	p.live[key] = true
	return obj
end
local function sweep(p)
	for key, obj in pairs(p.used) do
		if not p.live[key] then
			p.used[key] = nil
			for _, q in ipairs(obj.parts) do
				q.CFrame = PARK
			end
			table.insert(p.free, obj)
		end
	end
	table.clear(p.live)
end

---------------------------------------------------------------- Industrial
local LABEL = { open = "STOP", closing = "READY", down = "READY", walk = "WALK", hurry = "HURRY", rising = "STOP" }
local guis = {}
local shownState = {} -- head -> the last state string written to its SurfaceGuis
local function lightGui(head)
	local g = guis[head]
	if g then
		return g
	end
	g = {}
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local sg = Instance.new("SurfaceGui")
		sg.Face = face
		sg.CanvasSize = Vector2.new(170, 210)
		sg.LightInfluence = 0
		sg.Brightness = 1.6
		sg.Parent = head
		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = DARK
		bg.Parent = sg
		local icon = Instance.new("TextLabel")
		icon.BackgroundTransparency = 1
		icon.Size = UDim2.new(1, 0, 0.36, 0)
		icon.Position = UDim2.fromScale(0, 0.02)
		icon.Font = Enum.Font.GothamBlack
		icon.TextScaled = true
		icon.Parent = bg
		local word = icon:Clone()
		word.Size = UDim2.new(1, -10, 0.24, 0)
		word.Position = UDim2.new(0, 5, 0.38, 0)
		word.Parent = bg
		local count = icon:Clone()
		count.Size = UDim2.new(1, 0, 0.24, 0)
		count.Position = UDim2.fromScale(0, 0.62)
		count.TextColor3 = WHITE
		count.Parent = bg
		local barBg = Instance.new("Frame")
		barBg.Size = UDim2.new(0.84, 0, 0.07, 0)
		barBg.Position = UDim2.fromScale(0.08, 0.89)
		barBg.BackgroundColor3 = C(60, 60, 66)
		barBg.BorderSizePixel = 0
		barBg.Parent = bg
		local bar = Instance.new("Frame")
		bar.Size = UDim2.fromScale(1, 1)
		bar.BorderSizePixel = 0
		bar.Parent = barBg
		table.insert(g, { icon = icon, word = word, count = count, bar = bar })
	end
	guis[head] = g
	return g
end

local function industrial(t, camZ, roadsNear)
	local now = os.clock()
	local blink = math.floor(now * 3) % 2 == 0
	for _, head in ipairs(tagList("WalkLight")) do
		local road = MapConfig.Roads[head:GetAttribute("RoadId")]
		if road and road.barrier and roadsNear[road.id] then
			local b = road.barrier
			local st, _, left = TrafficMath.BarrierPhase(road, t)
			local walkEnd = b.hold - b.endGap
			local color, icon, count, frac
			if st == "walk" or st == "hurry" then
				color = (st == "hurry" and not blink) and WHITE or GREEN
				icon = "🚶"
				local rest = (st == "walk") and (left + b.hurry) or left
				count = string.format("%d", math.ceil(rest))
				frac = rest / (walkEnd - b.clear)
			else
				-- seconds until WALK, shown in advance (from 9 s out)
				local untilWalk
				if st == "down" then
					untilWalk = left
				elseif st == "closing" then
					untilWalk = left + b.clear
				elseif st == "open" then
					untilWalk = left + b.warn + b.clear
				else -- rising
					untilWalk = left + (b.period - b.hold) + b.clear
				end
				local ready = st == "down" or st == "closing"
				color = ready and AMBER or RED
				icon = ready and "⏳" or "✋"
				count = untilWalk <= 9 and string.format("WALK IN %d", math.ceil(untilWalk)) or ""
				frac = 0
			end
			-- write the guis only when something shown changes (state, whole second, blink, bar step)
			local key = string.format("%s|%s|%s|%s|%d", st, icon, count, tostring(color), math.floor(math.clamp(frac, 0, 1) * 40))
			if shownState[head] == key then
				continue
			end
			shownState[head] = key
			for _, g in ipairs(lightGui(head)) do
				g.icon.Text = icon
				g.icon.TextColor3 = color
				g.word.Text = LABEL[st]
				g.word.TextColor3 = color
				g.count.Text = count
				g.bar.BackgroundColor3 = color
				g.bar.Size = UDim2.fromScale(math.clamp(frac, 0, 1), 1)
			end
		end
	end
	for _, arm in ipairs(tagList("BoomArm")) do
		local road = MapConfig.Roads[arm:GetAttribute("RoadId")]
		if road and road.barrier and roadsNear[road.id] and arm.PrimaryPart then
			local b = road.barrier
			local base = arm:GetAttribute("BaseCF")
			if not base then
				base = arm:GetPivot()
				arm:SetAttribute("BaseCF", base)
			end
			local dt = (t - b.offset - TrafficMath.BarShift) % b.period
			local MOVE = 1.1
			local up -- 0 = down across the lanes, 1 = straight up
			if dt < b.hold then
				up = 0
			elseif dt < b.hold + MOVE then
				up = (dt - b.hold) / MOVE
			elseif dt > b.period - MOVE then
				up = (b.period - dt) / MOVE
			else
				up = 1
			end
			up = up * up * (3 - 2 * up)
			local side = arm:GetAttribute("Side")
			local goal = base * CFrame.Angles(side * math.rad(84) * up, 0, 0)
			if (arm:GetPivot().LookVector - goal.LookVector).Magnitude > 1e-4 then
				arm:PivotTo(goal)
			end
			local lamp = arm:FindFirstChild("ArmTipLamp")
			if lamp then
				local on = up < 0.999 or dt > b.period - b.warn
				local mat = (on and blink) and Enum.Material.Neon or Enum.Material.SmoothPlastic
				if lamp.Material ~= mat then
					lamp.Material = mat
				end
			end
		end
	end
end

---------------------------------------------------------------- Neon
local function makeSignal()
	local o = { parts = {} }
	o.lamps = {}
	for i = 1, 2 do
		local l = part("TurnLamp", Vector3.new(1.1, 1.1, 1.1), AMBER, Enum.Material.Neon)
		table.insert(o.lamps, l)
		table.insert(o.parts, l)
	end
	o.chev = {}
	for i = 1, 2 do
		local c = part("TurnChevron", Vector3.new(0.7, 0.5, 4.2), AMBER, Enum.Material.Neon)
		table.insert(o.chev, c)
		table.insert(o.parts, c)
	end
	return o
end

local function neon(t, lanes)
	local p = pool("signal", makeSignal)
	local blink = math.floor(os.clock() * 3) % 2 == 0
	for _, lane in ipairs(lanes) do
		if lane.lc then
			for k = 1, lane.count do
				local dirZ, toGo = TrafficMath.TurnSignal(lane, k, t)
				if dirZ ~= 0 then
					local x = TrafficMath.CarX(lane, k, t)
					if math.abs(x) < TrafficMath.VisibleHalfX then
						local o = take(p, lane.index * 1000 + k)
						local kind = VehicleKinds[lane.kinds[k]]
						local z = TrafficMath.CarZ(lane, k, t)
						local y = MapConfig.RoadTopY
						-- corner lamps on the side it will move to, front and rear (blinking)
						for i, s in ipairs({ 1, -1 }) do
							o.lamps[i].CFrame = blink and CFrame.new(x + s * lane.dir * (kind.L / 2 - 0.4), y + kind.H * 0.55, z + dirZ * (kind.W / 2 + 0.2)) or PARK
						end
						-- chevron over the roof pointing to the target side, bobbing towards it as the move nears
						local bob = math.clamp(1 - (toGo or 0) / TrafficMath.LaneChangeTimes.signal, 0, 1) * 1.2
						local tip = Vector3.new(x, y + kind.H + 2.6, z + dirZ * (1.6 + bob))
						for i, s in ipairs({ 1, -1 }) do
							local mid = tip + Vector3.new(s * 1.3, 0, -dirZ * 1.3)
							o.chev[i].CFrame = CFrame.lookAt(mid, tip) * CFrame.new(0, 0, -0.4)
						end
					end
				end
			end
		end
	end
	sweep(p)
end

---------------------------------------------------------------- Circuit
local function makeFlag()
	local o = { parts = {} }
	o.pole = part("LastCarPole", Vector3.new(0.35, 7, 0.35), C(230, 230, 230), Enum.Material.Metal)
	o.flag = {}
	for i = 0, 3 do
		local q = part("LastCarFlag", Vector3.new(1.2, 1.2, 0.15), ((i + math.floor(i / 2)) % 2 == 0) and WHITE or DARK)
		table.insert(o.flag, q)
		table.insert(o.parts, q)
	end
	table.insert(o.parts, o.pole)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(120, 34)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 4.6, 0)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 260
	local tl = Instance.new("TextLabel")
	tl.Size = UDim2.fromScale(1, 1)
	tl.BackgroundColor3 = DARK
	tl.BackgroundTransparency = 0.15
	tl.TextColor3 = C(255, 210, 40)
	tl.Font = Enum.Font.GothamBlack
	tl.TextScaled = true
	tl.Text = "LAST CAR"
	tl.Parent = bb
	bb.Parent = o.pole
	return o
end

local function circuit(t, lanes)
	local p = pool("flag", makeFlag)
	for _, lane in ipairs(lanes) do
		if lane.packLast then
			for k = 1, lane.count do
				if lane.packLast[k] then
					local x = TrafficMath.CarX(lane, k, t)
					if math.abs(x) < TrafficMath.VisibleHalfX then
						local o = take(p, lane.index * 1000 + k)
						local kind = VehicleKinds[lane.kinds[k]]
						local z = TrafficMath.CarZ(lane, k, t)
						local rx = x - lane.dir * (kind.L / 2 - 1.2) -- on the tail, so "after this one" reads literally
						local top = MapConfig.RoadTopY + kind.H
						o.pole.CFrame = CFrame.new(rx, top + 3.5, z)
						local wave = math.sin(os.clock() * 9 + k) * 0.25
						for i, q in ipairs(o.flag) do
							local col, row = i % 2, math.floor((i - 1) / 2)
							q.CFrame = CFrame.new(rx - lane.dir * (0.6 + col * 1.2), top + 6.4 - row * 1.2, z + wave * col)
						end
					end
				end
			end
		end
	end
	sweep(p)
end

---------------------------------------------------------------- Desert
local G = MapConfig.Gust
local vanes = {}
local function vaneTag(v)
	if v:IsA("Model") then
		local arrow, sock = v:FindFirstChild("WindArrow"), v:FindFirstChild("WindSock")
		if arrow and sock and arrow.PrimaryPart and sock.PrimaryPart then
			local bb = Instance.new("BillboardGui")
			bb.Size = UDim2.fromOffset(150, 40)
			bb.StudsOffsetWorldSpace = Vector3.new(0, 4.2, 0)
			bb.MaxDistance = 300
			local tl = Instance.new("TextLabel")
			tl.Size = UDim2.fromScale(1, 1)
			tl.BackgroundColor3 = DARK
			tl.BackgroundTransparency = 0.2
			tl.TextColor3 = AMBER
			tl.Font = Enum.Font.GothamBlack
			tl.TextScaled = true
			tl.Text = ""
			tl.Parent = bb
			bb.Parent = v.PrimaryPart
			vanes[v] = { arrow = arrow, sock = sock, a0 = arrow:GetPivot(), s0 = sock:GetPivot(), label = tl, bb = bb }
		end
	end
end

local hud
local function gustHud()
	if hud then
		return hud
	end
	local pg = Players.LocalPlayer:WaitForChild("PlayerGui")
	local sg = Instance.new("ScreenGui")
	sg.Name = "GustHud"
	sg.ResetOnSpawn = false
	sg.IgnoreGuiInset = true
	sg.Enabled = false
	sg.Parent = pg
	local box = Instance.new("Frame")
	box.AnchorPoint = Vector2.new(0.5, 0)
	box.Position = UDim2.new(0.5, 0, 0, 168) -- v31 review fix: below the toast / hint lane
	box.Size = UDim2.fromOffset(210, 58)
	box.BackgroundColor3 = DARK
	box.BackgroundTransparency = 0.25
	box.Parent = sg
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = box
	local arrow = Instance.new("TextLabel")
	arrow.BackgroundTransparency = 1
	arrow.Size = UDim2.fromOffset(52, 52)
	arrow.Position = UDim2.fromOffset(4, 3)
	arrow.Font = Enum.Font.GothamBlack
	arrow.TextScaled = true
	arrow.Text = "⬆"
	arrow.TextColor3 = WHITE
	arrow.Parent = box
	local word = Instance.new("TextLabel")
	word.BackgroundTransparency = 1
	word.Size = UDim2.new(1, -62, 1, -8)
	word.Position = UDim2.fromOffset(58, 4)
	word.Font = Enum.Font.GothamBlack
	word.TextScaled = true
	word.TextXAlignment = Enum.TextXAlignment.Left
	word.TextColor3 = AMBER
	word.Parent = box
	hud = { gui = sg, arrow = arrow, word = word }
	return hud
end

local lastVaneText
local function desert(t, camCF, hrp)
	local st, left, dir, strength = TrafficMath.GustState(t)
	local now = os.clock()
	local blink = math.floor(now * 3) % 2 == 0
	-- vanes: the arrow points to where the wind blows (the coming gust while warning), bobbing towards it; the sock
	-- hangs down while calm and streams out in the gust
	local text
	if st == "warn" then
		text = string.format("GUST IN %d", math.ceil(left))
	elseif st == "gust" then
		text = "GUST!"
	else
		text = ""
	end
	local yaw = (dir > 0) and 0 or math.pi
	local bob = (st == "warn") and math.sin(now * 8) * 0.6 or 0
	local lift = (st == "gust") and (0.25 + 0.75 * strength) or ((st == "warn") and 0.25 or 0)
	local camZ = camCF.Position.Z
	local near = camZ > G.z1 - 260 and camZ < G.z2 + 120
	if near then
		for _, v in pairs(vanes) do
			local a = CFrame.new(v.a0.Position) * CFrame.Angles(0, yaw, 0) * CFrame.new(0, 0, bob)
			if (v.arrow:GetPivot().Position - a.Position).Magnitude > 1e-3 or v.arrow:GetPivot().LookVector:Dot(a.LookVector) < 0.999 then
				v.arrow:PivotTo(a)
			end
			local flap = (st == "gust") and math.sin(now * 14) * 0.08 or 0
			local sk = CFrame.new(v.s0.Position) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(math.rad(80) * (1 - lift) + flap, 0, 0)
			if v.sock:GetPivot().LookVector:Dot(sk.LookVector) < 0.9999 then
				v.sock:PivotTo(sk)
			end
		end
		local vt = text .. ((st == "warn" and blink) and "!" or "")
		if vt ~= lastVaneText then
			lastVaneText = vt
			for _, v in pairs(vanes) do
				v.label.Text = text
				v.bb.Enabled = text ~= ""
				v.label.TextColor3 = (st == "gust") and RED or AMBER
			end
		end
	end
	-- HUD (inside the district only): an arrow turned to the wind as seen from the camera + words
	local h = gustHud()
	local pos = hrp and hrp.Position
	local inside = pos and pos.Z > G.z1 and pos.Z < G.z2
	local lp = Players.LocalPlayer
	-- never over a cinematic, the garage view, photo mode (Cinematic) or a hidden HUD (H)
	local show = inside and st ~= "calm" and not lp:GetAttribute("Cinematic") and not lp:GetAttribute("GarageView") and not lp:GetAttribute("HudHidden")
	if h.gui.Enabled ~= show then
		h.gui.Enabled = show
	end
	if show then
		local look = camCF.LookVector
		local fwd = Vector3.new(look.X, 0, look.Z)
		if fwd.Magnitude > 1e-3 then
			fwd = fwd.Unit
			local right = Vector3.new(-fwd.Z, 0, fwd.X)
			local w = Vector3.new(0, 0, dir)
			h.arrow.Rotation = math.deg(math.atan2(w:Dot(right), w:Dot(fwd)))
		end
		local inTraffic = TrafficMath.GustInBand(pos.Z)
		local sheltered = st == "gust" and not inTraffic and TrafficMath.GustSheltered(pos.X, pos.Z, dir)
		local word = (st == "warn") and string.format("GUST IN %.1f", left) or (inTraffic and "IN TRAFFIC" or (sheltered and "SHELTERED" or "GUST - PUSHING"))
		if h.word.Text ~= word then
			h.word.Text = word
		end
		h.word.TextColor3 = (st == "gust" and not sheltered) and RED or (sheltered and GREEN or AMBER)
		h.arrow.TextTransparency = (st == "warn" and not blink) and 0.5 or 0
	end
end

---------------------------------------------------------------- Drift
local PINK = C(255, 90, 140)
local ARC_N = 14
local function makeArc()
	local o = { parts = {}, bars = {}, parked = {} }
	for i = 1, ARC_N * 2 do
		local b = part("DriftArc", Vector3.new(0.6, 0.15, 2.5), PINK)
		table.insert(o.bars, b)
		table.insert(o.parts, b)
	end
	return o
end

local moveParts, moveCFs = {}, {}
local function drift(t, lanes)
	local p = pool("arc", makeArc)
	table.clear(moveParts)
	table.clear(moveCFs)
	local clock = os.clock()
	local y = MapConfig.RoadTopY + 0.12
	for _, lane in ipairs(lanes) do
		if lane.drift then
			local dur = lane.drift.dur
			for k = 1, lane.count do
				local T = TrafficMath.DriftPreview(lane, k, t)
				if T then
					local o = take(p, lane.index * 1000 + k)
					local x0 = TrafficMath.CarX(lane, k, t)
					for i = 1, ARC_N do
						local tau = T + (i - 1) * dur / (ARC_N - 1)
						local b1, b2 = o.bars[2 * i - 1], o.bars[2 * i]
						local x = TrafficMath.CarX(lane, k, tau)
						if tau <= t or math.abs(x) > TrafficMath.VisibleHalfX or (x - x0) * lane.dir < 0 then
							if not o.parked[i] then -- review fix: PARK written only on the change
								o.parked[i] = true
								table.insert(moveParts, b1)
								table.insert(moveCFs, PARK)
								table.insert(moveParts, b2)
								table.insert(moveCFs, PARK)
							end
						else
							o.parked[i] = nil
							local z = TrafficMath.CarZ(lane, k, tau)
							local x2, z2 = TrafficMath.CarX(lane, k, tau + 0.02), TrafficMath.CarZ(lane, k, tau + 0.02)
							local d = Vector3.new(x2 - x, 0, z2 - z)
							d = (d.Magnitude > 1e-4) and d.Unit or Vector3.new(lane.dir, 0, 0)
							local perp = Vector3.new(-d.Z, 0, d.X)
							-- marching light: one chevron in four lifts and glows, moving along the path
							local lit = ((clock * 8 - i) % 4) < 1
							local tip = Vector3.new(x, y + (lit and 0.12 or 0), z) + d * 1.1
							for s, bar in ipairs({ b1, b2 }) do
								local side = (s == 1) and 1 or -1
								local tail = tip - d * 2.2 + perp * side * 1.2
								table.insert(moveParts, bar)
								table.insert(moveCFs, CFrame.lookAt((tip + tail) / 2, tip))
								local mat = lit and Enum.Material.Neon or Enum.Material.SmoothPlastic
								if bar.Material ~= mat then
									bar.Material = mat
								end
							end
						end
					end
				end
			end
		end
	end
	if #moveParts > 0 then
		Workspace:BulkMoveTo(moveParts, moveCFs, Enum.BulkMoveMode.FireCFrameChanged) -- review fix: one engine call
	end
	for key, o in pairs(p.used) do
		if not p.live[key] then
			table.clear(o.parked) -- sweep parks every bar of a freed arc
		end
	end
	sweep(p)
end

---------------------------------------------------------------- Airport
local TG = MapConfig.Tug
local unitAt = {} -- model -> "parked" | true
local lampState = {}
local lampS = setmetatable({}, { __mode = "k" }) -- TugLamp -> its path distance (attribute S)
local crossS = {}
local lastTugReport = 0
local function airport(t, camZ, hrp)
	if not TG then
		return
	end
	local near = math.abs(camZ - (TG.zA + TG.zB) / 2) < nearDist()
	if near then
		local units = TrafficMath.TugUnits(t)
		local byI = {}
		for _, u in ipairs(units) do
			byI[u.i] = u
		end
		for _, m in ipairs(tagList("TugUnit")) do
			local u = byI[m:GetAttribute("Unit")]
			if u then
				m:PivotTo(CFrame.new(u.x, 0.05, u.z) * CFrame.Angles(0, math.atan2(-u.uz, u.ux), 0))
				unitAt[m] = true
			elseif unitAt[m] ~= "parked" then
				unitAt[m] = "parked"
				m:PivotTo(PARK)
			end
		end
		-- lane chevrons: lit (and marching towards the tug) from `warn` s before the front reaches them until the
		-- last trailer has passed
		local _, d, n = TrafficMath.TugState(t)
		local tail = d - TrafficMath.TugUnitBack(n) - TG.trailer.L / 2
		for _, lamp in ipairs(tagList("TugLamp")) do
			local sAt = lampS[lamp]
			if not sAt then
				sAt = lamp:GetAttribute("S") or 0 -- (fixed at build time: read once per lamp)
				lampS[lamp] = sAt
			end
			local eta = (sAt - d) / TG.speed
			local st
			if sAt <= d and sAt >= tail then
				st = "on"
			elseif eta > 0 and eta <= TG.warn then
				st = (math.floor(eta * 5) % 2 == 0) and "warn" or "off2"
			else
				st = "off"
			end
			if lampState[lamp] ~= st then
				if not lampState[lamp] then
					lamp:SetAttribute("C0", lamp.Color)
				end
				lampState[lamp] = st
				lamp.Material = (st == "warn" or st == "on") and Enum.Material.Neon or Enum.Material.SmoothPlastic
				lamp.Color = (st == "on") and RED or ((st == "warn" or st == "off2") and AMBER or lamp:GetAttribute("C0"))
			end
		end
		local blink = math.floor(os.clock() * 3) % 2 == 0
		for _, head in ipairs(tagList("TugSignal")) do
			local cx = head:GetAttribute("CrossX") or 0
			local sAt = crossS[cx]
			if not sAt then
				sAt = TrafficMath.TugCross(cx) or 0
				crossS[cx] = sAt
			end
			local eta, clearIn, cnt = TrafficMath.TugEta(sAt, t)
			local icon, word, count, color, frac
			if eta <= 0 then
				icon, word, color = "✋", "TUG CROSSING", RED
				count = string.format("CLEAR IN %d", math.ceil(clearIn))
				frac = 0
			elseif eta <= 6 then
				icon, word, color = blink and "⚠" or "", "TUG COMING", AMBER
				count = string.format("IN %d  +%d", math.ceil(eta), cnt)
				frac = eta / 6
			else
				icon, word, color = "✔", "LANE CLEAR", GREEN
				count = eta <= 12 and string.format("TUG IN %d", math.ceil(eta)) or ""
				frac = 1
			end
			local key = string.format("%s|%s|%s|%d", word, icon, count, math.floor(frac * 40))
			if shownState[head] ~= key then
				shownState[head] = key
				for _, g in ipairs(lightGui(head)) do
					g.icon.Text = icon
					g.icon.TextColor3 = color
					g.word.Text = word
					g.word.TextColor3 = color
					g.count.Text = count
					g.bar.BackgroundColor3 = color
					g.bar.Size = UDim2.fromScale(frac, 1)
				end
			end
		end
	end
	-- local hit check against exactly what is drawn (the server re-checks TrafficMath.TugHit with the same boxes)
	local hum = hrp and hrp.Parent and hrp.Parent:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 and os.clock() - lastTugReport > 0.5 and not Players.LocalPlayer:GetAttribute("OwnerGod") then
		if TrafficMath.TugHit(hrp.Position, t, 0) then
			lastTugReport = os.clock()
			Net.Get("TrafficHit"):FireServer()
		end
	end
end

---------------------------------------------------------------- Storm
local FL = MapConfig.Flood
local beacons = {}
local function beaconGui(m)
	local g = beacons[m]
	if g then
		return g
	end
	local lamp = m:FindFirstChild("BeaconLamp", true)
	if not lamp then
		return nil
	end
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(150, 40)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 2.4, 0)
	bb.MaxDistance = 260
	bb.Enabled = false
	local tl = Instance.new("TextLabel")
	tl.Size = UDim2.fromScale(1, 1)
	tl.BackgroundColor3 = DARK
	tl.BackgroundTransparency = 0.2
	tl.Font = Enum.Font.GothamBlack
	tl.TextScaled = true
	tl.Parent = bb
	bb.Parent = lamp
	g = { lamp = lamp, bb = bb, label = tl, c0 = lamp.Color }
	beacons[m] = g
	return g
end
local lastFloodKey
local function storm(t, camZ)
	if not FL then
		return
	end
	local zone = MapConfig.Zones[FL.zone]
	if camZ < zone.zMin - nearDist() or camZ > zone.zMax + 60 then
		return
	end
	local st, left, level = TrafficMath.FloodState(t)
	local blink = math.floor(os.clock() * 4) % 2 == 0
	for _, w in ipairs(tagList("FloodWater")) do
		local b = FL.basins[w:GetAttribute("Basin")]
		if b then
			local y = (level > 0.02) and (level - 0.5 + 0.05 * math.sin(os.clock() * 2)) or -2
			local cf = CFrame.new((b.x1 + b.x2) / 2, y, (b.z1 + b.z2) / 2)
			if math.abs(w.Position.Y - y) > 0.005 then
				w.CFrame = cf
			end
		end
	end
	local text, color, lit
	if st == "dry" then
		if left <= 4 then
			text, color, lit = string.format("FLOOD IN %d", math.ceil(left + FL.warn)), AMBER, blink
		else
			text, color, lit = "", WHITE, false
		end
	elseif st == "warn" then
		text, color, lit = string.format("⚠ FLOOD IN %d", math.ceil(left)), AMBER, blink
	elseif st == "rise" or st == "flood" then
		text, color, lit = string.format("FLOODED - SLOW  %d", math.ceil(left + ((st == "rise") and FL.full or 0))), RED, true
	else
		text, color, lit = "DRAINING", GREEN, false
	end
	local key = text .. tostring(lit)
	if key == lastFloodKey then
		return
	end
	lastFloodKey = key
	for _, m in ipairs(tagList("FloodBeacon")) do
		local g = beaconGui(m)
		if g then
			g.lamp.Material = lit and Enum.Material.Neon or Enum.Material.SmoothPlastic
			g.lamp.Color = lit and ((st == "rise" or st == "flood") and RED or AMBER) or g.c0
			g.bb.Enabled = text ~= ""
			g.label.Text = text
			g.label.TextColor3 = color
		end
	end
end

---------------------------------------------------------------- Bridge
local BR = MapConfig.Bridge
local leafBase = {}
local gateOn = {}
local function bridge(t, camZ, hrp)
	if not BR then
		return
	end
	local dz = math.abs(camZ - BR.zc)
	if hrp then
		dz = math.min(dz, math.abs(hrp.Position.Z - BR.zc)) -- review fix: the HRP too, not only the camera
	end
	if dz > nearDist() then
		return
	end
	-- review fix: solid end rails at both ends of a leaf from lifting until it is down (local physics only)
	for _, g in ipairs(tagList("LeafGate")) do
		local sp = BR.spans[g:GetAttribute("Span")]
		if sp then
			local st = TrafficMath.BridgeState(sp, t)
			local on = st == "lifting" or st == "up" or st == "lowering"
			if gateOn[g] ~= on then
				gateOn[g] = on
				g.CanCollide = on
				g.Transparency = on and 0 or 1
			end
		end
	end
	local blink = math.floor(os.clock() * 3) % 2 == 0
	for _, leaf in ipairs(tagList("BridgeLeaf")) do
		local sp = BR.spans[leaf:GetAttribute("Span")]
		if sp and leaf.PrimaryPart then
			local base = leafBase[leaf]
			if not base then
				base = { cf = leaf:GetPivot(), stripes = {}, lamps = {} }
				for _, d in ipairs(leaf:GetDescendants()) do
					if d.Name == "LeafStripe" then
						table.insert(base.stripes, { p = d, c = d.Color })
					elseif d.Name == "LeafLamp" then
						table.insert(base.lamps, d)
					end
				end
				leafBase[leaf] = base
			end
			local st, _, lift = TrafficMath.BridgeState(sp, t)
			local goal = base.cf * CFrame.Angles(-sp.dir * math.rad(BR.angle) * lift, 0, 0)
			if leaf:GetPivot().LookVector:Dot(goal.LookVector) < 0.999999 then
				leaf:PivotTo(goal)
			end
			local warn = st ~= "down"
			local lampMat = (warn and blink) and Enum.Material.Neon or Enum.Material.SmoothPlastic
			for _, l in ipairs(base.lamps) do
				if l.Material ~= lampMat then
					l.Material = lampMat
				end
			end
			-- stripes flash (swap yellow / dark) while warning: motion, not only colour
			local swap = warn and blink
			if base.swapped ~= swap then
				base.swapped = swap
				for i, sdat in ipairs(base.stripes) do
					local other = base.stripes[(i % 8 == 0) and (i - 1) or (i + 1)]
					sdat.p.Color = swap and other.c or sdat.c
				end
			end
		end
	end
	for _, head in ipairs(tagList("BridgeSignal")) do
		local sp = BR.spans[head:GetAttribute("Span")]
		if sp then
			local st, left = TrafficMath.BridgeState(sp, t)
			local icon, word, count, color, frac
			if st == "down" then
				local toLift = left + BR.warn + BR.push
				icon, word, color = "✔", "GO", GREEN
				count = toLift <= 9 and string.format("LIFTS IN %d", math.ceil(toLift)) or ""
				frac = math.clamp(left / BR.open, 0, 1)
			elseif st == "blink" then
				icon, word, color = blink and "⚠" or "", "LIFTING", AMBER
				count = string.format("IN %d", math.ceil(left + BR.push))
				frac = left / BR.warn
			elseif st == "clear" then
				icon, word, color = "⇆", "CLEAR OFF", RED
				count = "STEP OFF"
				frac = 0
			else
				local toDown = (st == "lowering") and left or ((st == "up") and (left + BR.move) or (left + BR.up + BR.move))
				icon, word, color = "✋", "BRIDGE UP", RED
				count = string.format("DOWN IN %d", math.ceil(toDown))
				frac = 0
			end
			local key = string.format("%s|%s|%s|%d", word, icon, count, math.floor(frac * 40))
			if shownState[head] ~= key then
				shownState[head] = key
				for _, g in ipairs(lightGui(head)) do
					g.icon.Text = icon
					g.icon.TextColor3 = color
					g.word.Text = word
					g.word.TextColor3 = color
					g.count.Text = count
					g.bar.BackgroundColor3 = color
					g.bar.Size = UDim2.fromScale(frac, 1)
				end
			end
		end
	end
end

-- client movement: the gust push (desert) and the drawbridge clear-off push (bridge), straight along z.
-- v31 review fixes: no gust while a cinematic / photo mode / the garage view runs; the leaf push beats walking
-- (walk + 9); from BLINK on nobody can step onto a leaf from the bank or the island (the step is undone).
local lastBridge -- { z, onLeaf }
local function push(dt)
	local char = Players.LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum or hum.Health <= 0 or hum.Sit or hrp.Anchored then
		lastBridge = nil
		return
	end
	local p = hrp.Position
	local t = TrafficMath.Now()
	local dz = 0
	local lp = Players.LocalPlayer
	if G and p.Z > G.z1 - 2 and p.Z < G.z2 + 2 and not lp:GetAttribute("Cinematic") and not lp:GetAttribute("GarageView") then
		dz = TrafficMath.GustStep(p.X, p.Z, t, dt)
	end
	if BR and math.abs(p.Z - BR.zc) < 60 then
		local sp, st = TrafficMath.LeafAt(p.X, p.Y, p.Z, t)
		-- entry is decided by crossing the leaf end in z: a player whose last position was already over the leaf
		-- (e.g. landing from a jump) is on it, never "stepping on" (that undo would loop and freeze them)
		local wasOver = sp and lastBridge and lastBridge.z >= math.min(sp.z1, sp.z2) and lastBridge.z <= math.max(sp.z1, sp.z2)
		if sp and st ~= "down" and lastBridge and not lastBridge.onLeaf and not wasOver then
			-- stepped onto a leaf that is about to lift (or is up): put them back where they were
			dz = lastBridge.z - p.Z
			local v = hrp.AssemblyLinearVelocity
			hrp.AssemblyLinearVelocity = Vector3.new(v.X, v.Y, 0)
			sp = nil
		else
			dz = dz + TrafficMath.BridgePush(p.X, p.Y, p.Z, t, hum.WalkSpeed) * dt
		end
		lastBridge = { z = p.Z + dz, onLeaf = sp ~= nil }
	else
		lastBridge = nil
	end
	if dz ~= 0 then
		hrp.CFrame = hrp.CFrame + Vector3.new(0, 0, dz)
	end
end

function Hazards.Start()
	folder = Instance.new("Folder")
	folder.Name = "HazardTelegraphs"
	folder.Parent = Workspace
	RunService.RenderStepped:Connect(function()
		local cam = Workspace.CurrentCamera
		if not cam then
			return
		end
		local camZ = cam.CFrame.Position.Z
		local t = TrafficMath.Now()
		local near, lanes = {}, {}
		local dist = nearDist()
		for _, road in ipairs(MapConfig.Roads) do
			if math.abs(road.z - camZ) < dist and (road.barrier or road.laneChange or road.packs or road.drift) then
				near[road.id] = true
				for _, lane in ipairs(TrafficMath.RoadLanes[road.id]) do
					table.insert(lanes, lane)
				end
			end
		end
		industrial(t, camZ, near)
		neon(t, lanes)
		circuit(t, lanes)
		drift(t, lanes)
		do
			local char = Players.LocalPlayer.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			if BR then
				bridge(t, camZ, hrp)
			end
			airport(t, camZ, hrp)
		end
		storm(t, camZ)
		if G then
			local char = Players.LocalPlayer.Character
			desert(t, cam.CFrame, char and char:FindFirstChild("HumanoidRootPart"))
		end
	end)
	for _, v in ipairs(CollectionService:GetTagged("WindVane")) do
		vaneTag(v)
	end
	CollectionService:GetInstanceAddedSignal("WindVane"):Connect(vaneTag)
	CollectionService:GetInstanceRemovedSignal("WindVane"):Connect(function(v)
		vanes[v] = nil
	end)
	RunService.Heartbeat:Connect(push)
end

return Hazards
