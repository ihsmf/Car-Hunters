-- Arena bosses: a monster truck per arena hunts the nearest player. Touch = WRECKED.
-- THROW TO SURVIVE: one throw spends exactly 2 parts (cheapest first, carried then banked); the hit puts the boss to
-- sleep for Boss.SleepTime seconds (no chase, no wreck). SleepUntil (server time) is replicated on the model so every
-- client, late joiners included, shows the same countdown. While it sleeps (or a throw is in flight) a throw is refused
-- without spending anything, so double taps / simultaneous throws never spend extra or extend the sleep.
-- Juggernaut (canyon) also dashes: a visible wind-up, then a straight charge; if it hits the arena wall / gate or a
-- rock it is dazed for a moment (lure it there and sidestep).
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local PartConfig = require(Shared:WaitForChild("PartConfig"))
local SV = require(Shared:WaitForChild("SpecialVehicles"))

local Boss = {}
local S
local bosses = {}
Boss.Bosses = bosses

Boss.Stats = {
	crusher = { speed = 34, turn = 1.5, accel = 22 },
	juggernaut = { speed = 44, turn = 1.7, accel = 28, dash = true },
	titan = { speed = 52, turn = 1.9, accel = 34, jump = true },
}
Boss.ThrowRange = 80
Boss.ThrowCost = 2 -- parts per throw
Boss.SleepTime = 30 -- seconds asleep from the confirmed hit
Boss.HitDelay = 0.6 -- flight time of the two parts (the client animation matches)
Boss.DashWindup = 1.1 -- juggernaut: revs in place before a dash
Boss.DashTime = 1.8
Boss.DashSpeed = 2.2 -- x normal speed
Boss.DashCooldown = 5
Boss.DazeTime = 3.5 -- after smashing into a wall / gate / rock

local function now()
	return Workspace:GetServerTimeNow()
end

function Boss.Init(hub)
	S = hub
end

local function inArena(b, pos)
	return math.abs(pos.X - b.center.X) < b.halfX and math.abs(pos.Z - b.center.Z) < b.halfZ
end

-- cheapest part the player owns: carried loot first, then the garage stash
local function cheapestPart(s)
	for _, id in ipairs(PartConfig.Order) do
		if (s.carried[id] or 0) > 0 then
			return id, "carried"
		end
	end
	for _, id in ipairs(PartConfig.Order) do
		if (s.data.parts[id] or 0) > 0 then
			return id, "banked"
		end
	end
	return nil
end
Boss.CheapestPart = cheapestPart

local function setMode(b, mode, dur)
	b.mode = mode
	b.modeUntil = os.clock() + (dur or 0)
	b.model:SetAttribute("Mode", mode)
end

local function pickTarget(b)
	local best, bestD
	for _, p in ipairs(Players:GetPlayers()) do
		local hrp, hum = S.Data.GetRoot(p)
		if hrp and hum and hum.Health > 0 and inArena(b, hrp.Position) then
			local d = (hrp.Position - b.pos).Magnitude
			if not bestD or d < bestD then
				best, bestD = p, d
			end
		end
	end
	return best
end

local function steer(b, dt, goal, speedMul)
	local st = b.stats
	local to = goal - b.pos
	to = Vector3.new(to.X, 0, to.Z)
	local want = to.Magnitude > 0.1 and math.atan2(-to.X, -to.Z) or b.yaw
	-- push away from cover so the truck drives around containers/rocks/columns
	for _, c in ipairs(b.covers) do
		local d = Vector3.new(b.pos.X - c.p.X, 0, b.pos.Z - c.p.Z)
		local m = d.Magnitude
		if m < c.r + b.halfW + 6 and m > 0.01 then
			local away = math.atan2(-d.X, -d.Z)
			want = want + math.clamp(((away - want + math.pi) % (2 * math.pi)) - math.pi, -0.8, 0.8)
		end
	end
	local diff = ((want - b.yaw + math.pi) % (2 * math.pi)) - math.pi
	b.yaw = b.yaw + math.clamp(diff, -st.turn * dt, st.turn * dt)
	local target = st.speed * speedMul * (1 - math.min(0.6, math.abs(diff) / math.pi)) -- slows in tight turns
	b.speed = b.speed + math.clamp(target - b.speed, -st.accel * 2 * dt, st.accel * dt)
	local fwd = Vector3.new(-math.sin(b.yaw), 0, -math.cos(b.yaw))
	local np = b.pos + fwd * b.speed * dt
	np = Vector3.new(math.clamp(np.X, b.center.X - b.halfX + b.halfW, b.center.X + b.halfX - b.halfW), 0,
		math.clamp(np.Z, b.center.Z - b.halfZ + b.halfL, b.center.Z + b.halfZ - b.halfL))
	b.pos = np
end

local function hitPlayers(b)
	if b.mode == "stun" or b.mode == "sleep" or b.mode == "windup" or b.speed < 6 then
		return
	end
	local cf = CFrame.new(b.pos) * CFrame.Angles(0, b.yaw + math.pi / 2, 0) -- local +X = forward
	for _, p in ipairs(Players:GetPlayers()) do
		local hrp = S.Data.GetRoot(p)
		if hrp and hrp.Position.Y < b.height + 3 then
			local lp = cf:PointToObjectSpace(hrp.Position)
			if math.abs(lp.X) < b.halfL + 1.5 and math.abs(lp.Z) < b.halfW + 1.5 then
				local dirX = math.sign(cf.LookVector.X)
				if S.Traffic.Wreck(p, dirX ~= 0 and dirX or 1) then
					Net.Get("BossFx"):FireAllClients({ event = "smash", boss = b.id, pos = hrp.Position })
				end
			end
		end
	end
end

-- the Blender "Zzz" over the cab while it sleeps (a child of the boss model, so it moves with it); none without it
local function zzz(b, on)
	local old = b.model:FindFirstChild("SleepZzz")
	if old then
		old:Destroy()
	end
	local props = on and ServerStorage:FindFirstChild("BuilderAssets")
	local tpl = props and props:FindFirstChild("Props") and props.Props:FindFirstChild("R_SleepZzz")
	if tpl then
		local m = tpl:Clone()
		m.Name = "SleepZzz"
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch = true, false, false, false
			end
		end
		m:PivotTo(b.model:GetPivot() * CFrame.new(0, b.height + 0.5, 0) * CFrame.Angles(0, math.pi / 2, 0))
		m.Parent = b.model
	end
end

local function wake(b)
	zzz(b, false)
	b.sleepUntil = nil
	b.model:SetAttribute("SleepUntil", nil)
	setMode(b, "roam")
end

-- true while asleep or while a throw is in flight (the hit is already booked)
function Boss.IsAsleep(b)
	return b.sleepUntil ~= nil
end

-- dash ran into the arena edge (wall / gate) or a rock
local function dashBlocked(b)
	local fwd = Vector3.new(-math.sin(b.yaw), 0, -math.cos(b.yaw))
	local ahead = b.pos + fwd * (b.halfL + 1)
	if math.abs(ahead.X - b.center.X) > b.halfX - 0.5 or math.abs(ahead.Z - b.center.Z) > b.halfZ - 0.5 then
		return true
	end
	for _, c in ipairs(b.covers) do
		if (Vector3.new(ahead.X - c.p.X, 0, ahead.Z - c.p.Z)).Magnitude < c.r + 1 then
			return true
		end
	end
	return false
end

local function update(b, dt)
	local t = os.clock()
	if b.sleepUntil then
		if now() >= b.sleepUntil then
			wake(b)
		else
			-- the hit jolts it and it rolls to a stop; it never chases or wrecks while asleep
			b.speed = math.max(0, b.speed - 90 * dt)
			local fwd = Vector3.new(-math.sin(b.yaw), 0, -math.cos(b.yaw))
			b.pos = b.pos + fwd * b.speed * dt * 0.3
			-- jolt on the hit: the body rocks back and settles
			local j = b.joltAt and (t - b.joltAt) or 9
			local pitch = j < 1.2 and 0.14 * math.exp(-j * 4) * math.sin(j * 22) or 0
			b.model:PivotTo(CFrame.new(b.pos) * CFrame.Angles(0, b.yaw + math.pi / 2, 0) * CFrame.Angles(0, 0, pitch))
			return
		end
	end
	if b.mode == "stun" and t > b.modeUntil then
		setMode(b, "roam")
	end
	if b.mode == "stun" then
		b.speed = math.max(0, b.speed - 60 * dt)
	elseif b.mode == "windup" then
		b.speed = math.max(0, b.speed - 70 * dt)
		if t > b.modeUntil then
			setMode(b, "dash", Boss.DashTime)
		end
	elseif b.mode == "dash" then
		local st = b.stats
		b.speed = math.min(st.speed * Boss.DashSpeed, b.speed + st.accel * 4 * dt)
		local fwd = Vector3.new(-math.sin(b.yaw), 0, -math.cos(b.yaw))
		if dashBlocked(b) then
			b.speed = 0
			b.nextDash = t + Boss.DashCooldown
			setMode(b, "stun", Boss.DazeTime)
			Net.Get("BossFx"):FireAllClients({ event = "daze", boss = b.id, pos = b.pos + fwd * b.halfL })
		elseif t > b.modeUntil then
			b.nextDash = t + Boss.DashCooldown
			setMode(b, "chase")
		else
			local np = b.pos + fwd * b.speed * dt
			b.pos = Vector3.new(math.clamp(np.X, b.center.X - b.halfX + b.halfW, b.center.X + b.halfX - b.halfW), 0,
				math.clamp(np.Z, b.center.Z - b.halfZ + b.halfL, b.center.Z + b.halfZ - b.halfL))
		end
	else
		local target = pickTarget(b)
		if target then
			local hrp = S.Data.GetRoot(target)
			b.target = target
			if b.mode ~= "chase" then
				setMode(b, "chase")
			end
			-- aim a little ahead of the player
			local lead = hrp.AssemblyLinearVelocity * 0.35
			local goal = hrp.Position + Vector3.new(lead.X, 0, lead.Z)
			steer(b, dt, goal, 1)
			if b.stats.dash and t > (b.nextDash or 0) then
				local to = Vector3.new(goal.X - b.pos.X, 0, goal.Z - b.pos.Z)
				local fwd = Vector3.new(-math.sin(b.yaw), 0, -math.cos(b.yaw))
				if to.Magnitude > 18 and to.Magnitude < 70 and to.Unit:Dot(fwd) > 0.96 then
					setMode(b, "windup", Boss.DashWindup)
				end
			end
		else
			b.target = nil
			if b.mode ~= "roam" then
				setMode(b, "roam")
			end
			if not b.wander or (b.wander - b.pos).Magnitude < 12 then
				b.wander = b.center + Vector3.new(b.rng:NextNumber(-1, 1) * b.halfX * 0.7, 0, b.rng:NextNumber(-1, 1) * b.halfZ * 0.7)
			end
			steer(b, dt, b.wander, 0.45)
		end
	end
	local hop = 0
	if b.stats.jump and b.mode == "chase" then
		local ph = (t % 7) / 7
		if ph > 0.85 then
			hop = math.sin((ph - 0.85) / 0.15 * math.pi) * 9
		end
	end
	b.model:PivotTo(CFrame.new(b.pos + Vector3.new(0, hop, 0)) * CFrame.Angles(0, b.yaw + math.pi / 2, 0))
	if hop < 2 then
		hitPlayers(b)
	end
end
Boss._update = update

local function partCount(s)
	local n = 0
	for _, id in ipairs(PartConfig.Order) do
		n = n + (s.carried[id] or 0) + (s.data.parts[id] or 0)
	end
	return n
end
Boss.PartCount = partCount

-- spend exactly n parts (cheapest first, carried before banked); all or nothing
local function spendParts(s, n)
	if partCount(s) < n then
		return nil
	end
	local spent = {}
	for _ = 1, n do
		local id, from = cheapestPart(s)
		if from == "carried" then
			s.carried[id] = s.carried[id] - 1
			if s.carried[id] <= 0 then
				s.carried[id] = nil
			end
		else
			s.data.parts[id] = s.data.parts[id] - 1
		end
		table.insert(spent, id)
	end
	return spent
end

-- the arena boss this player can throw at (same arena, in range), or nil
local function bossFor(hrp)
	for _, bb in pairs(bosses) do
		if inArena(bb, hrp.Position) and (bb.pos - hrp.Position).Magnitude < Boss.ThrowRange then
			return bb
		end
	end
	return nil
end

-- the hit lands: asleep for SleepTime from now (booked at throw time, so nothing can extend it)
local function land(b, player, wakeAt)
	if b.sleepUntil ~= wakeAt then
		return
	end
	setMode(b, "sleep")
	b.speed = math.min(b.speed, 14) -- jolt: it lurches a little and stops
	b.joltAt = os.clock()
	b.model:SetAttribute("SleepUntil", wakeAt)
	zzz(b, true)
	Net.Get("BossFx"):FireAllClients({ event = "sleep", boss = b.id, pos = b.pos, wake = wakeAt })
	-- the thrower gets a gear (arena zones, see PartConfig.GearDrops)
	local gd = PartConfig.GearDrops[b.zone]
	local gear = gd and player.Parent and S.Gears.GiveRandom(player, PartConfig.BossGearDrops)
	if gear then
		S.Data.Notify(player, "bossScared", { gear.name }, "good")
	elseif player.Parent then
		S.Data.Notify(player, "bossSleep", { Boss.SleepTime }, "good")
	end
end

-- returns true when the throw happened (exactly Boss.ThrowCost parts spent)
function Boss.Throw(player, test)
	local s = S.Data.Get(player)
	if not s or not s.ready or not S.Data.RateLimit(player, "bossThrow", 0.9) then
		return false
	end
	local hrp = S.Data.GetRoot(player)
	if not hrp then
		return false
	end
	local b = bossFor(hrp)
	if not b and test then
		local _, any = next(bosses)
		b = any
	end
	if not b then
		return false
	end
	if b.sleepUntil then
		S.Data.Notify(player, "bossAsleep", nil, "warn")
		return false
	end
	local spent = test and { PartConfig.Order[1], PartConfig.Order[1] } or spendParts(s, Boss.ThrowCost)
	if not spent then
		S.Data.Notify(player, "bossNeedParts", nil, "warn")
		return false
	end
	-- book the sleep now (no yield since the checks above): a second throw in the same frame sees it and is refused
	local wakeAt = now() + Boss.HitDelay + Boss.SleepTime
	b.sleepUntil = wakeAt
	setMode(b, "sleep")
	Net.Get("BossFx"):FireAllClients({ event = "throw", boss = b.id, by = player.UserId, from = hrp.Position, to = b.pos, parts = spent, hit = now() + Boss.HitDelay })
	S.Data.Push(player)
	task.delay(Boss.HitDelay, land, b, player, wakeAt)
	return true
end

function Boss.Start()
	task.spawn(function()
		local map = Workspace:WaitForChild("GeneratedMap", 60)
		if not map then
			return
		end
		task.wait(1)
		local folder = Instance.new("Folder")
		folder.Name = "Bosses"
		folder.Parent = Workspace
		for _, c in ipairs(CollectionService:GetTagged("Arena")) do
			local look = c:GetAttribute("Boss") or "crusher"
			local model = SV.MonsterTruck(look)
			model.Name = "Boss_" .. look
			local b = {
				id = look, zone = c:GetAttribute("ZoneId"), model = model, stats = Boss.Stats[look] or Boss.Stats.crusher,
				center = Vector3.new(c.Position.X, 0, c.Position.Z), halfX = c:GetAttribute("HalfX"), halfZ = c:GetAttribute("HalfZ"),
				halfL = model:GetAttribute("HalfL"), halfW = model:GetAttribute("HalfW"), height = model:GetAttribute("Height"),
				yaw = 0, speed = 0, mode = "roam", modeUntil = 0, covers = {}, rng = Random.new(),
			}
			b.pos = b.center + Vector3.new(0, 0, b.halfZ * 0.5)
			for _, part in ipairs(map:GetDescendants()) do
				if part:IsA("BasePart") and (part.Name == "ScrapContainer" or part.Name == "CanyonRock" or part.Name == "Column") and inArena(b, part.Position) then
					table.insert(b.covers, { p = part.Position, r = math.max(part.Size.X, part.Size.Z) / 2 })
				end
			end
			model:SetAttribute("ZoneId", b.zone)
			model:SetAttribute("BossId", look)
			setMode(b, "roam")
			model:PivotTo(CFrame.new(b.pos))
			model.Parent = folder
			bosses[look] = b
		end
		RunService.Heartbeat:Connect(function(dt)
			dt = math.min(dt, 0.1)
			for _, b in pairs(bosses) do
				update(b, dt)
			end
		end)
	end)
end

return Boss
