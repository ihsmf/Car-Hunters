local C = require(script.Parent.Config)
local Rig = require(script.Parent.Rig)
local S = {}
local R = 1.1
local pitch = 0
local DIR = Vector3.new(0, -math.sin(pitch), math.cos(pitch))
local FACE = Vector3.new(-.32, 0, 1).Unit
local L = 9.2 * C.CueScale
S.CueLength, S.Dir, S.Radius = L, DIR, R

function S.Ball(slot)
	return Vector3.new(0, C.Table.FeltY + R, C.Table.StartZ + C.Table.BallOffset)
end

function S.Cue(ball, back)
	local grip = ball - DIR * (R + .30 + L * .70 + back)
	local cf = CFrame.fromMatrix(grip + DIR * L * .20, Vector3.xAxis, DIR)
	return cf, grip
end

-- The cue raised with the jump (lift, studs) and swung about the grip (swing, radians: the tip rises and goes back
-- over the head). While swinging, both hands lift the grip above the head and pull it in toward the body.
function S.Both(swing) return math.clamp(((swing or 0) - 0.08) / 0.3, 0, 1) end
function S.CuePose(ball, back, lift, swing)
	local cf, grip = S.Cue(ball, back)
	lift, swing = lift or 0, swing or 0
	if lift == 0 and swing == 0 then return cf, grip end
	local both = S.Both(swing)
	local pivot = grip + Vector3.new(0, lift + 2.3 * both, -0.7 * both) -- (Throw passes lift 0: the body Delta lifts it)
	return CFrame.new(pivot) * CFrame.fromAxisAngle(Vector3.xAxis, -swing) * CFrame.new(-grip) * cf, pivot
end

local function targets(char, slot, forced)
	local J = Rig.Joints(char)
	local humanoid, root = char:FindFirstChildOfClass("Humanoid"), char:FindFirstChild("HumanoidRootPart")
	local ball = S.Ball(slot)
	local _, grip = S.Cue(ball, 0)
	local height = humanoid.HipHeight + root.Size.Y / 2
	if not J then
		local leg = char:FindFirstChild("Right Leg")
  local standing = leg and (root.Size.Y * .5 + leg.Size.Y) or math.max(height, 3)
  local p = Vector3.new(grip.X + 1.10, .04 + standing, grip.Z + .35)
		return forced or CFrame.lookAt(p, p + FACE)
	end
	local foot = char.RightFoot
	local feetY = .04 + foot.Size.Y / 2
	local right = Vector3.new(ball.X - .4, feetY, grip.Z - .9)
	local left = Vector3.new(ball.X + 1.6, feetY, grip.Z + .65)
	local bridge = ball - DIR * (R + .30 + 1.5)
	bridge = Vector3.new(bridge.X, C.Table.FeltY + .35, bridge.Z)
	local arm = Rig.Reach(J.LeftShoulder,J.LeftElbow,J.LeftWrist)
	local leg = Rig.Reach(J.RightHip,J.RightKnee,J.RightAnkle)
	local rootAngle, waist, neck, cf
	for bend = .55, 1.35, .05 do
		rootAngle, waist, neck = CFrame.Angles(-bend * .35,0,0), CFrame.Angles(-bend * .65,0,0), CFrame.Angles(bend * .68,0,0)
		local p = Vector3.new(grip.X + 1,.04 + height,grip.Z)
		for _ = 1, 4 do
			cf = CFrame.lookAt(p,p + FACE)
			local lower, upper = Rig.Torso(J,cf,rootAngle,waist)
			local shoulder = Rig.JointPos(upper,J.RightShoulder)
			p += Vector3.new(grip.X + .12 - shoulder.X,0,grip.Z + .27 - shoulder.Z)
			local far = math.max((Rig.JointPos(lower,J.LeftHip)-left).Magnitude,(Rig.JointPos(lower,J.RightHip)-right).Magnitude)
			p -= Vector3.new(0,far-leg*.95,0)
		end
		cf = CFrame.lookAt(p,p + FACE)
		local _, upper = Rig.Torso(J,cf,rootAngle,waist)
		if (Rig.JointPos(upper,J.LeftShoulder)-bridge).Magnitude <= arm*.98 then break end
	end
	if forced then cf = forced end
	return cf, J, rootAngle, waist, neck, left, right, bridge
end

function S.Origin(char, slot)
	local cf = targets(char, slot)
	return cf
end

-- The whole body jumps and spins: the (server-anchored) HumanoidRootPart is moved locally on every client by
-- S.Delta(stance, lift, spin), so R6 and R15 avatars, heads and accessories all go up and turn. The R15 pose is
-- solved as in the stance and carried by the same Delta; the cue too (Throw).
-- flip = forward somersault (radians, about the stance's right axis), spin = twist about the body's long axis: together
-- the corkscrew of the aerial strike
-- ex (optional, from S.Timeline): off = body offset in stance space (studs; +X right, +Z back from the ball),
-- roll = cartwheel about the facing axis, yaw = turn about the world vertical (applied last: butterfly, riding),
-- orbit = angle the body circles a centre (ex.centerBall: the cue ball, else ex.center in stance space)
function S.Delta(stance, lift, spin, flip, ex)
	lift, spin, flip = lift or 0, spin or 0, flip or 0
	local roll, yaw, orbit = ex and ex.roll or 0, ex and ex.yaw or 0, ex and ex.orbit or 0
	local off = ex and ex.off
	if lift == 0 and spin == 0 and flip == 0 and roll == 0 and yaw == 0 and orbit == 0 and not off then return CFrame.identity end
	local p = stance.Position
	local q = p
	if orbit ~= 0 then
		local c = ex.centerBall and S.Ball(1) or (p + stance:VectorToWorldSpace(ex.center or Vector3.zero))
		c = Vector3.new(c.X, p.Y, c.Z)
		q = c + CFrame.Angles(0, orbit, 0):VectorToWorldSpace(p - c)
	end
	if off then q += stance:VectorToWorldSpace(off) end
	return CFrame.new(q + Vector3.new(0, lift, 0)) * CFrame.Angles(0, yaw + orbit, 0)
		* CFrame.fromAxisAngle(stance.RightVector, -flip) * CFrame.fromAxisAngle(stance.LookVector, roll)
		* CFrame.Angles(0, spin, 0) * CFrame.new(-p)
end

-- The cue in the solved right hand. By default it keeps the timeline's orientation (CuePose, carried by the body);
-- the choreography can turn it (B.cue: the tip direction in stance space, weight B.rfree) and slide the hand from
-- the grip to the middle of the cue (B.mid: a staff twirl).
function S.CueFrom(d, hrpCf, cueCf, handPos, B)
	local rot = (d * cueCf).Rotation
	local mid = 0
	local w = B and math.clamp(B.rfree or 0, 0, 1) or 0
	if w > 1e-3 and B.cue then
		local v = hrpCf:VectorToWorldSpace(B.cue)
		if v.Magnitude > 1e-3 then
			v = v.Unit
			local r = hrpCf.RightVector - v * hrpCf.RightVector:Dot(v)
			if r.Magnitude < 1e-3 then r = hrpCf.LookVector - v * hrpCf.LookVector:Dot(v) end
			rot = rot:Lerp(CFrame.fromMatrix(Vector3.zero, r.Unit, v), w)
			mid = math.clamp(B.mid or 0, 0, 1) * w
		end
	end
	return CFrame.new(handPos) * rot * CFrame.new(0, L * .2 * (1 - mid), 0)
end

function S.Animator(char, slot, origin)
	local stance, joints, rootAngle, waist, neck, left, right, bridge = targets(char, slot, origin)
	stance = origin or stance
	local hrp = char:FindFirstChild("HumanoidRootPart")
	local moved = false
	local hidden = false
	local function hide(h) -- teleports / portals / the shadow dive: the body vanishes on this client
		h = h and true or false
		if h == hidden then return end
		hidden = h
		for _, d in char:GetDescendants() do
			if d:IsA("BasePart") or d:IsA("Decal") then d.LocalTransparencyModifier = h and 1 or 0 end
		end
	end
	local function carry(d) -- move the body; once it has left the stance, keep writing until it is back
		if not hrp then return end
		if d ~= CFrame.identity or moved then
			hrp.CFrame = d * stance
			moved = d ~= CFrame.identity
		end
	end
	-- the avatar's own animations stop for the shot (our Transforms own every joint), they come back after it.
	-- For every rig: if the joints cannot be posed, the stock fall animation (arms up) must still not play.
	local animateScript = char == game:GetService("Players").LocalPlayer.Character and char:FindFirstChild("Animate")
	local wasEnabled = animateScript and animateScript.Enabled
	if animateScript then animateScript.Enabled = false end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	local function quiet() -- any track (the stock Animate, an emote, the engine) is stopped while we pose
		if animator then for _, tr in animator:GetPlayingAnimationTracks() do tr:Stop(0) end end
	end
	quiet()
	local function restoreAnimate()
		if animateScript and animateScript.Parent then animateScript.Enabled = wasEnabled ~= false end
	end
	if not joints then
		if char:FindFirstChild("UpperTorso") then warn("ShotPose: R15 joints not found, the pose cannot be applied") end
		local torso = char:FindFirstChild("Torso")
		local r = torso and torso:FindFirstChild("Right Shoulder")
		local l = torso and torso:FindFirstChild("Left Shoulder")
		local function aim(motor, target, blend)
			if not (motor and motor.Part1 and motor.Part0) then return end
			local joint = motor.Part0.CFrame * motor.C0
			local offset = target - joint.Position
			if offset.Magnitude < .001 then return end
			local down = offset.Unit
			local up = -down
			local rightV = motor.Part0.CFrame.RightVector
			local sideways = rightV - up * rightV:Dot(up)
			if sideways.Magnitude < .001 then sideways = motor.Part0.CFrame.LookVector:Cross(up) end
			local arm = CFrame.fromMatrix(joint.Position + down * motor.Part1.Size.Y / 2, sideways.Unit, up)
			motor.Transform = CFrame.identity:Lerp(joint:ToObjectSpace(arm * motor.C1), blend)
		end
		local rh = torso and torso:FindFirstChild("Right Hip")
		local lh = torso and torso:FindFirstChild("Left Hip")
		return function(back, blend, lift, swing, spin, flip, tuck, ex, bp)
			quiet()
			local d = S.Delta(stance, lift, spin, flip, ex)
			carry(d)
			hide(ex and ex.hide)
			local ball = S.Ball(slot)
			local cueCf, grip = S.CuePose(ball, back, 0, swing)
			local both = S.Both(swing)
			local B = bp and S.Body(bp.m, bp.u, bp.J, lift, tuck, S.BaseR6, bp.fin, bp.t)
			local hrpCf = d * stance
			-- the right hand: on the grip, or where the choreography puts it (staff twirl, finish pose)
			local handT = d * grip
			if B and B.rfree > 0 then handT = handT:Lerp(hrpCf:PointToWorldSpace(B.rhand), math.clamp(B.rfree, 0, 1)) end
			if r and r.Part0 and r.Part1 then -- the hand is where a straight R6 arm really ends
				local j = (r.Part0.CFrame * r.C0).Position
				local v = handT - j
				if v.Magnitude > 1e-3 then handT = j + v.Unit * math.min(v.Magnitude, r.Part1.Size.Y) end
			end
			local cueWorld = S.CueFrom(d, hrpCf, cueCf, handT, B)
			local onCue = handT + cueWorld.UpVector * 0.55
			local leftHand = (d * (ball - DIR * (R+1.45) + Vector3.new(.18,.18,0))):Lerp(onCue, both)
			if B then
				leftHand = leftHand:Lerp(onCue, math.clamp(B.two, 0, 1))
				leftHand = leftHand:Lerp(hrpCf:PointToWorldSpace(B.hand), B.free)
			end
			aim(r, handT, blend)
			aim(l, leftHand, blend)
			if B then -- the legs follow the choreography (R6: straight legs aimed at the feet)
				aim(rh, d * stance:PointToWorldSpace(B.rf), blend)
				aim(lh, d * stance:PointToWorldSpace(B.lf), blend)
			end
			return cueWorld
		end, function()
			if r and r.Parent then r.Transform = CFrame.identity end
			if l and l.Parent then l.Transform = CFrame.identity end
			if rh and rh.Parent then rh.Transform = CFrame.identity end
			if lh and lh.Parent then lh.Transform = CFrame.identity end
			hide(false)
			carry(CFrame.identity)
			restoreAnimate()
		end
	end
	local ball = S.Ball(slot)
	local base = { rf = stance:PointToObjectSpace(right), lf = stance:PointToObjectSpace(left) }
	local function E(v) return CFrame.Angles(v.X, v.Y, v.Z) end
	local I = CFrame.identity
	-- a limb target kept inside a safe band of the reach (never folded flat, never over-stretched)
	local function band(p0, upper, lower, tip, target)
		local S0 = Rig.JointPos(p0, upper)
		local reach = Rig.Reach(upper, lower, tip)
		local v = target - S0
		local m = v.Magnitude
		local dir = m > 1e-3 and v / m or -p0.UpVector
		return S0 + dir * math.clamp(m, reach * .35, reach * .98)
	end
	-- smoothed pose state (critically damped towards S.Body, ~0.06 s) and the smoothed neck
	local sm, neckS, last = nil, nil, os.clock()
	local KEYS = { "root", "waist", "neck", "rf", "lf", "hand", "rhand", "cue" }
	local SCAL = { "free", "rfree", "mid", "two", "up" }
	return function(back, blend, lift, swing, spin, flip, tuck, ex, bp)
		lift, swing, spin, tuck = lift or 0, swing or 0, spin or 0, tuck or 0
		quiet()
		local now = os.clock()
		local dt = math.clamp(now - last, 1 / 240, .1)
		last = now
		local d = S.Delta(stance, lift, spin, flip, ex)
		carry(d)
		hide(ex and ex.hide)
		local hrpCf = d * stance
		local cueCf, grip = S.CuePose(ball, back, 0, swing)
		local both = S.Both(swing)
		-- the choreography, smoothed in stance space (no pop can reach the joints)
		local B = bp and S.Body(bp.m, bp.u, bp.J, lift, tuck, base, bp.fin, bp.t)
		if B then
			if not sm then
				sm = table.clone(B)
			else
				local k = 1 - math.exp(-dt / .06)
				for _, key in KEYS do sm[key] = sm[key]:Lerp(B[key], k) end
				for _, key in SCAL do sm[key] += (B[key] - sm[key]) * k end
				sm.air = B.air
			end
			B = sm
		end
		-- torso (the stance bend opens up as the cue lifts; the choreography on top), blended in and out
		-- (the finish poses stand up straight: up)
		local up = B and math.clamp(B.up, 0, 1) or 0
		local rootR = rootAngle:Lerp(CFrame.Angles(0.15, 0, 0), both):Lerp(I, up)
		local waistR = waist:Lerp(CFrame.Angles(-0.25, 0, 0), both):Lerp(I, up)
		local neckR = neck:Lerp(CFrame.Angles(0.2, 0, 0), both):Lerp(I, up)
		if B then rootR, waistR, neckR = rootR * E(B.root), waistR * E(B.waist), neckR * E(B.neck) end
		local T = {}
		T.Root, T.Waist = I:Lerp(rootR, blend), I:Lerp(waistR, blend)
		local lt = Rig.Child(hrpCf, joints.Root, T.Root)
		local ut = Rig.Child(lt, joints.Waist, T.Waist)
		-- head: looks at the ball while it is in front; the weight fades as it goes behind, so it never wraps
		local head = (ut * joints.Neck.C0).Position
		local v = ut:VectorToObjectSpace(ball - head)
		v = v.Magnitude > 1e-3 and v.Unit or Vector3.new(0, 0, -1)
		local front = math.clamp((-v.Z + .15) / .55, 0, 1)
		front = front * front * (3 - 2 * front)
		local look = CFrame.Angles(math.clamp(math.asin(math.clamp(v.Y, -1, 1)), -.6, .5) * front,
			math.clamp(math.atan2(-v.X, math.max(-v.Z, .05)), -1, 1) * front, 0)
		local neckT = neckR:Lerp(look, .7 * front)
		neckS = neckS and neckS:Lerp(neckT, 1 - math.exp(-12 * dt)) or neckT
		T.Neck = I:Lerp(neckS, blend)
		-- right arm: on the grip; the poles live in the body (elbows out, down and back): no flips
		local function arm(side, target, pole)
			local sh, el, wr = joints[side .. "Shoulder"], joints[side .. "Elbow"], joints[side .. "Wrist"]
			local t1, t2 = Rig.Limb(ut, sh, el, wr, band(ut, sh, el, wr, target), pole, true)
			T[side .. "Shoulder"], T[side .. "Elbow"], T[side .. "Wrist"] = I:Lerp(t1, blend), I:Lerp(t2, blend), I
			local ua = Rig.Child(ut, sh, T[side .. "Shoulder"])
			local la = Rig.Child(ua, el, T[side .. "Elbow"])
			return Rig.Child(la, wr, I)
		end
		-- right hand: on the grip, or where the choreography puts it (the staff twirl, the finish pose)
		local handT = d * grip
		if B and B.rfree > 0 then handT = handT:Lerp(hrpCf:PointToWorldSpace(B.rhand), math.clamp(B.rfree, 0, 1)) end
		local hand = arm("Right", handT, ut:VectorToWorldSpace(Vector3.new(.6, -.5, .6).Unit))
		-- the cue is locked into the right hand: its grip (or its middle, twirling) sits exactly where the hand really is
		local cueWorld = S.CueFrom(d, hrpCf, cueCf, hand.Position, B)
		local cueGrip = hand.Position
		-- left hand: the bridge on the table, then on the cue above the right hand, or free in the choreography
		local onCue = cueGrip + cueWorld.UpVector * .55
		local leftT = (d * bridge):Lerp(onCue, both)
		if B then
			leftT = leftT:Lerp(onCue, math.clamp(B.two, 0, 1))
			leftT = leftT:Lerp(hrpCf:PointToWorldSpace(B.hand), B.free)
		end
		arm("Left", leftT, ut:VectorToWorldSpace(Vector3.new(-.6, -.5, .6).Unit))
		-- legs: knees forward (slightly out), feet pointed in the air
		local rf = B and stance:PointToWorldSpace(B.rf) or right
		local lf = B and stance:PointToWorldSpace(B.lf) or left
		if not B then
			local hips = stance.Position - Vector3.new(0, 0.6, 0)
			rf = (rf + Vector3.new(0, 2.4 * tuck, 0)):Lerp(hips, 0.3 * tuck)
			lf = (lf + Vector3.new(0, 2.4 * tuck, 0)):Lerp(hips, 0.3 * tuck)
		end
		local point = CFrame.Angles(-.75 * (B and B.air or 0), 0, 0)
		for side, target in { Right = d * rf, Left = d * lf } do
			local hp, kn, an = joints[side .. "Hip"], joints[side .. "Knee"], joints[side .. "Ankle"]
			local pole = lt:VectorToWorldSpace(Vector3.new(side == "Right" and .2 or -.2, 0, -1).Unit)
			local t1, t2 = Rig.Limb(lt, hp, kn, an, band(lt, hp, kn, an, target), pole, false)
			T[side .. "Hip"], T[side .. "Knee"], T[side .. "Ankle"] = I:Lerp(t1, blend), I:Lerp(t2, blend), I:Lerp(point, blend)
		end
		Rig.Apply(joints, T)
		return cueWorld
	end, function()
		Rig.Reset(joints)
		hide(false)
		carry(CFrame.identity)
		restoreAnimate()
	end
end

-- The server and every client share the same approach, finish-pose hold and recovery time.
S.Recovery = .52
S.Hold = 1.25 -- the follow-through (S.Through) + about a second in the finish pose

function S.ApproachTime(windup)
	return math.min(.42,windup*.25)
end

local function smooth(t)
	t = math.clamp(t,0,1)
	return t*t*(3-2*t)
end

-- legacy helper (yaw turns over the old air window)
function S.Spin(u, turns)
	return math.pi * 2 * (turns or 2) * smooth((u - .15) / .25)
end
function S.SpinAbout(pivot, angle)
	if angle == 0 then return CFrame.identity end
	return CFrame.new(pivot) * CFrame.Angles(0, angle, 0) * CFrame.new(-pivot)
end

-- progress after the approach (0..1): the shared clock of the pose, the aura, the ball assembly and the camera
function S.Progress(elapsed, windup)
	local approach = S.ApproachTime(windup)
	return math.clamp((elapsed-approach)/(windup-approach),0,1)
end

-- ===== The shot moves: every cue has its own (S.Moves[style.move], 1..30 = cue tier, 31 = Dragon pass) =====
-- A move poses the body for u = 0 .. .84 (u = Progress) and returns a table:
--   lift (studs), flip (forward somersault), spin (twist about the body axis), roll (cartwheel), yaw (world turn),
--   orbit (+ centerBall / center: circling), off (stance-space offset), hide (vanished), tuck (knees, 0..1),
--   swing (the cue in the air; default overhead)
-- At u = .84 every move is back above the stance (rotations whole turns, no offset); .84 - 1 is shared: the player
-- falls into the stance whipping the cue down, the tip meets the ball at u = 1.
-- Meta: axis ("flip" / "roll" / "spin" / "yaw" / nil) + turns + win = the main rotation (blades of light, ghosts).
local TAU = math.pi * 2
local function seg(u, a, b) return math.clamp((u - a) / (b - a), 0, 1) end
local function bump(u, a, b, c, d) return smooth(seg(u, a, b)) * (1 - smooth(seg(u, c, d))) end
local function turn(u, a, b, n) return TAU * n * smooth(seg(u, a, b)) end
local function rise(u, a, b, e) return 1 - (1 - seg(u, a, b)) ^ (e or 2.2) end
local function crouch(u) return (u >= .04 and u < .12) and -.65 * math.sin((u - .04) / .08 * math.pi) or 0 end
-- the standard jump: crouch, explosive take-off (a..b), float at the apex, settle to 55 % for the strike
local function std(u, h, a, b)
	a, b = a or .12, b or .34
	if u < a then return crouch(u) end
	if u < .60 then return h * rise(u, a, b) + h * .04 * math.sin(seg(u, b, .60) * math.pi) end
	return h * (1 - .45 * smooth(seg(u, .60, .84)))
end
-- hang from height H at .60 down to 55 % at .84
local function hang(u, H) return H * (1 - .45 * smooth(seg(u, .60, .84))) end
local function tucked(u) return bump(u, .13, .21, .55, .63) end
local V3 = Vector3.new

local M = {}
M[1] = { name = "Rookie", axis = "spin", turns = 0, win = { .2, .58 }, fn = function(u, J) -- a hop, half a turn and back
	return { lift = std(u, J), spin = math.pi * smooth(seg(u, .2, .36)) - math.pi * smooth(seg(u, .42, .58)), tuck = .5 * tucked(u) }
end }
M[2] = { name = "Twist", axis = "spin", turns = 1, win = { .18, .5 }, fn = function(u, J) -- one corkscrew, like a jump shot
	return { lift = std(u, J), spin = turn(u, .18, .5, 1), tuck = .4 * tucked(u) }
end }
M[3] = { name = "Leaf", axis = "flip", turns = -1, win = { .2, .62 }, fn = function(u, J) -- a slow back flip, then it floats down like a leaf
	local sway = bump(u, .3, .4, .62, .76)
	return { lift = std(u, J, .12, .40), flip = -turn(u, .2, .62, 1), roll = .28 * math.sin(u * 20) * sway,
		off = V3(1.3 * math.sin(u * 13) * sway, 0, 0), tuck = tucked(u) }
end }
M[4] = { name = "Spring", axis = "flip", turns = 1, win = { .34, .58 }, fn = function(u, J) -- double jump off a copper ring
	local h, l = J, 0
	if u < .12 then l = crouch(u)
	elseif u < .27 then l = .6 * h * rise(u, .12, .27)
	elseif u < .33 then l = .6 * h - .15 * h * smooth(seg(u, .27, .33))
	elseif u < .60 then l = .45 * h + .55 * h * rise(u, .33, .47)
	else l = hang(u, h) end
	return { lift = l, flip = turn(u, .34, .58, 1), tuck = bump(u, .34, .40, .55, .62) }
end }
M[5] = { name = "Dash", axis = "spin", turns = 1, win = { .3, .62 }, ghosts = true, fn = function(u, J) -- an ash dash along the floor
	local back = 6 * smooth(seg(u, .12, .26)) * (1 - smooth(seg(u, .5, .78)))
	return { lift = crouch(u) + .5 * bump(u, .12, .2, .7, .8), off = V3(3 * math.sin(math.pi * seg(u, .2, .78)), 0, back),
		spin = turn(u, .3, .62, 1), roll = .35 * bump(u, .14, .22, .64, .76), tuck = 0 }
end }
M[6] = { name = "Wheel", axis = "roll", turns = 1, win = { .18, .58 }, fn = function(u, J) -- a cartwheel in a ring of fire
	return { lift = std(u, J * .7), roll = turn(u, .18, .58, 1), off = V3(2.5 * math.sin(math.pi * seg(u, .16, .62)), 0, 0), tuck = 0 }
end }
local GLITCH = { V3(-3, 1.5, 2.5), V3(3.2, 3, 1), V3(-1.5, 4, 4), V3(0, 0, 0) }
local GLITCH_T = { .18, .30, .42, .54 }
S.GlitchT = GLITCH_T
M[7] = { name = "Glitch", axis = nil, turns = 0, win = { .18, .54 }, fn = function(u, J) -- teleports, holo copies left behind
	local k = 0
	for i, t in GLITCH_T do if u >= t then k = i end end
	local off = k > 0 and GLITCH[k] or nil
	if k == #GLITCH then off = nil end
	local hide = false
	for _, t in GLITCH_T do if u > t - .025 and u < t + .005 then hide = true end end
	return { lift = std(u, J), off = off, spin = (k == 1 or k == 3) and math.pi or 0, hide = hide, tuck = .5 * tucked(u) }
end }
M[8] = { name = "Meteor", axis = "flip", turns = 1, win = { .3, .52 }, fn = function(u, J) -- a huge leap, the fall shakes the floor
	return { lift = std(u, J * 1.35, .12, .28), flip = turn(u, .3, .52, 1), tuck = tucked(u) }
end }
M[9] = { name = "Ninja", axis = "yaw", turns = 2, win = { .18, .56 }, fn = function(u, J) -- butterfly twist, the cue a spinning staff
	return { lift = std(u, J * .8), yaw = turn(u, .18, .56, 2), roll = 1.35 * bump(u, .16, .24, .5, .58), tuck = 0, swing = 1.3 }
end }
M[10] = { name = "Royal", axis = "flip", turns = -1, win = { .18, .56 }, fn = function(u, J) -- a back flip, the cue raised like a sceptre
	return { lift = std(u, J), flip = -turn(u, .18, .56, 1), tuck = tucked(u), swing = 1.3 + 1.1 * smooth(seg(u, .1, .2)) }
end }
M[11] = { name = "Golden", axis = "flip", turns = 2, win = { .17, .58 }, fn = function(u, J) -- two flips in a fountain of coins
	return { lift = std(u, J), flip = turn(u, .17, .58, 2), spin = turn(u, .19, .56, 1), tuck = tucked(u) }
end }
M[12] = { name = "Wave", axis = "flip", turns = 1, win = { .2, .58 }, fn = function(u, J) -- surfs the crest of a pearl wave
	local ride = bump(u, .1, .22, .46, .66)
	return { lift = std(u, J), flip = turn(u, .3, .58, 1), off = V3(0, 0, 3 * ride), roll = .3 * math.sin(u * 16) * ride, tuck = tucked(u) }
end }
M[13] = { name = "Dancer", axis = "spin", turns = 3, win = { .06, .30 }, fn = function(u, J) -- three pirouettes, then a leap
	local l
	if u < .32 then l = .3 * smooth(seg(u, .05, .1))
	elseif u < .60 then l = .3 + (J * .8 - .3) * rise(u, .32, .46)
	else l = hang(u, J * .8) end
	return { lift = l, spin = turn(u, .06, .30, 3) + turn(u, .34, .58, 1), tuck = 0 }
end }
M[14] = { name = "Prism", axis = "flip", turns = 1, win = { .17, .58 }, fn = function(u, J) -- one flip; two light clones strike first
	return { lift = std(u, J), flip = turn(u, .17, .58, 1), tuck = tucked(u) }
end }
M[15] = { name = "Eruption", axis = "flip", turns = 1, win = { .3, .56 }, fn = function(u, J) -- shot up by a lava geyser
	return { lift = std(u, J * 1.3, .12, .22), flip = turn(u, .3, .56, 1), roll = .15 * math.sin(u * 60) * bump(u, .12, .15, .26, .3), tuck = tucked(u) }
end }
local STEP_T, STEP_H, STEP_Z = { .12, .19, .26, .33, .40 }, 1.3, .9
M[16] = { name = "Stairs", axis = "flip", turns = 1, win = { .47, .62 }, fn = function(u, J) -- runs up crystal steps, jumps off the top
	local top = math.max(J, 6.5) + 1
	if u < .47 then
		local n = 0
		for _, t in STEP_T do n += smooth(seg(u, t, t + .05)) end
		return { lift = crouch(u) + n * STEP_H + .25 * math.abs(math.sin(n * math.pi)), off = V3(0, 0, n * STEP_Z), tuck = 0 }
	end
	local p = seg(u, .47, .62)
	local l = u < .62 and (#STEP_T * STEP_H + (top - #STEP_T * STEP_H) * math.sin(p * math.pi / 2)) or (top * (1 - .45 * smooth(seg(u, .62, .84))))
	return { lift = l, off = V3(0, 0, #STEP_T * STEP_Z * (1 - smooth(p))), flip = turn(u, .47, .62, 1), tuck = bump(u, .47, .5, .58, .63) }
end }
S.Stairs = { t = STEP_T, h = STEP_H, z = STEP_Z }
M[17] = { name = "Ramp", axis = "flip", turns = 1, win = { .45, .6 }, fn = function(u, J) -- rides an ice spiral, launches off the lip
	local t = smooth(seg(u, .12, .44))
	local th = TAU * t
	local l
	if u < .44 then l = crouch(u) + .1 + 3.6 * t
	elseif u < .60 then l = 3.7 + (J + 3 - 3.7) * rise(u, .44, .56, 2)
	else l = hang(u, J + 3) end
	return { lift = l, orbit = -th, center = V3(0, 0, 3), roll = -.35 * bump(u, .14, .2, .38, .44), flip = turn(u, .45, .6, 1), tuck = bump(u, .45, .5, .56, .62) }
end }
S.RampCenter = Vector3.new(0, 0, 3)
M[18] = { name = "Phoenix", axis = "flip", turns = -1, win = { .2, .58 }, fn = function(u, J) -- fire wings, a back flip, a dive
	return { lift = std(u, J), flip = -turn(u, .2, .58, 1), tuck = tucked(u) }
end }
M[19] = { name = "Bolt", axis = "flip", turns = 1, win = { .32, .56 }, fn = function(u, J) -- struck by lightning, comes back from the sky
	local l
	if u < .3 then l = std(u, J * .5)
	elseif u < .6 then l = J * 1.4 - J * .2 * smooth(seg(u, .3, .6))
	else l = hang(u, J * 1.2) end
	return { lift = l, flip = turn(u, .32, .56, 1), hide = u > .14 and u < .3, tuck = bump(u, .32, .38, .52, .58) }
end }
M[20] = { name = "Drill", axis = "spin", turns = 3, win = { .2, .52 }, fn = function(u, J) -- lies flat and drills like a propeller
	return { lift = std(u, J), flip = math.pi / 2 * bump(u, .16, .24, .5, .58), spin = turn(u, .2, .52, 3), tuck = 0 }
end }
M[21] = { name = "Moon", axis = "flip", turns = 1, win = { .22, .78 }, fn = function(u, J) -- floats up a moonbeam, hangs upside down
	local l = u < .60 and (crouch(u) + J * smooth(seg(u, .12, .45))) or hang(u, J)
	return { lift = l, flip = math.pi * smooth(seg(u, .22, .36)) + math.pi * smooth(seg(u, .62, .78)), tuck = .3 * tucked(u) }
end }
M[22] = { name = "Tornado", axis = "spin", turns = 4, win = { .14, .6 }, fn = function(u, J) -- lifted by a storm, four spins
	local H = J * 1.1
	local ph = turn(u, .14, .6, 2)
	local l = u < .60 and (crouch(u) + H * smooth(seg(u, .12, .5))) or hang(u, H)
	return { lift = l, spin = turn(u, .14, .6, 4), off = V3(1.5 * math.sin(ph), 0, 1.5 * (1 - math.cos(ph))), tuck = .3 * tucked(u) }
end }
M[23] = { name = "Sunstrike", axis = "flip", turns = 1, win = { .5, .62 }, fn = function(u, J) -- climbs to the sun, dives in a flash
	local H = J * 1.5
	local l = u < .60 and (crouch(u) + H * rise(u, .12, .48, 1.6)) or hang(u, H)
	return { lift = l, flip = turn(u, .5, .62, 1), tuck = bump(u, .5, .53, .6, .64) }
end }
local SHADOW_E = V3(3, 0, -1.5)
M[24] = { name = "Shadow", axis = "flip", turns = 1, win = { .42, .58 }, fn = function(u, J) -- sinks into its shadow, rises by the ball
	local l, off
	if u < .38 then
		l = -4 * smooth(seg(u, .08, .18))
		off = SHADOW_E * smooth(seg(u, .18, .36))
	elseif u < .60 then
		l = -4 + (J + 4) * rise(u, .38, .5, 2)
		off = SHADOW_E * (1 - smooth(seg(u, .45, .62)))
	else
		l = hang(u, J)
		off = SHADOW_E * (1 - smooth(seg(u, .45, .62)))
	end
	return { lift = l, off = off, flip = turn(u, .42, .58, 1), hide = u > .15 and u < .39, tuck = bump(u, .42, .46, .54, .6) }
end }
S.ShadowExit = SHADOW_E
M[25] = { name = "Zero-G", axis = "flip", turns = 1, win = { .16, .8 }, fn = function(u, J) -- gravity off: slow tumbles among stars
	local l = u < .60 and (crouch(u) + J * smooth(seg(u, .12, .4))) or hang(u, J)
	return { lift = l, flip = turn(u, .16, .8, 1), roll = turn(u, .2, .76, 1), spin = turn(u, .18, .7, 1), tuck = .3 * tucked(u) }
end }
M[26] = { name = "Angel", axis = nil, turns = 0, win = { .12, .5 }, fn = function(u, J) -- wings of light, an ascension
	local H = J * 1.3
	local l = u < .60 and (crouch(u) + H * smooth(seg(u, .12, .5))) or hang(u, H)
	return { lift = l, flip = -.25 * bump(u, .15, .3, .45, .6), tuck = 0 }
end }
local PORTAL_B = V3(0, 2, 8)
M[27] = { name = "Portal", axis = "flip", turns = 1, win = { .44, .62 }, fn = function(u, J) -- into a portal overhead, out behind
	local off = nil
	if u > .30 then off = PORTAL_B * (1 - smooth(seg(u, .44, .66))) end
	return { lift = std(u, J), off = off, flip = turn(u, .44, .62, 1), hide = u > .30 and u < .44, tuck = bump(u, .44, .48, .56, .62) }
end }
S.PortalExit = PORTAL_B
M[28] = { name = "Orbit", axis = "yaw", turns = 1, win = { .16, .62 }, fn = function(u, J) -- circles the ball once
	return { lift = std(u, J * .8), orbit = turn(u, .16, .62, 1), centerBall = true, tuck = .5 * tucked(u) }
end }
M[29] = { name = "Ascension", axis = "flip", turns = 3, win = { .17, .58 }, fn = function(u, J) -- a triple flip under a crown
	return { lift = std(u, J * 1.2), flip = turn(u, .17, .58, 3), spin = turn(u, .19, .56, 1), tuck = tucked(u) }
end }
M[30] = { name = "Legend", axis = "flip", turns = 3, win = { .24, .58 }, ghosts = true, fn = function(u, J) -- everything at once
	local off = nil
	if u >= .15 then off = V3(0, 0, 5) * (1 - smooth(seg(u, .2, .5))) end
	return { lift = std(u, J), off = off, flip = turn(u, .24, .58, 3), spin = turn(u, .26, .56, 2), hide = u > .13 and u < .17, tuck = tucked(u) }
end }
M[31] = { name = "Dragon", axis = "yaw", turns = 1, win = { .16, .56 }, fn = function(u, J) -- rides a ghost dragon round in a circle
	return { lift = std(u, J), orbit = turn(u, .16, .56, 1), center = V3(0, 0, 2.5), roll = .3 * bump(u, .18, .26, .48, .56), tuck = .6 * tucked(u) }
end }
S.Moves = M

-- ===== The whole body (S.Body): shared phases + the air shape of the move + its signature, in stance space =====
-- Stance space: the HumanoidRootPart of the stance is the origin, +X right, +Y up, +Z back (away from the ball).
-- base = { rf, lf }: the planted feet of the stance. Returns { root, waist, neck (Euler angles added to the
-- stance pose), rf, lf (feet), hand (the free left hand), free (0..1: the left hand leaves the cue) }.
-- Everything is a smooth function of u: each phase is a bump weight that blends towards its pose.
S.BaseR15 = { rf = V3(1.61, -2.84, .43), lf = V3(-.77, -2.84, -.44) }
S.BaseR6 = { rf = V3(.5, -3, 0), lf = V3(-.5, -3, 0) }
local AIR = {
	-- layout somersault: straight body, slight arch, the free arm out for the line
	flip = function(u) return { rf = V3(.25, -2.9, .45), lf = V3(-.25, -2.9, .45), waist = V3(.3, 0, 0), root = V3(.1, 0, 0),
		hand = V3(-1.9, .9, .3), free = .9 } end,
	-- pencil: legs together and long, the free arm across the chest (spins fast)
	spin = function(u) return { rf = V3(.08, -3.05, .05), lf = V3(-.08, -3.05, .1), waist = V3(.05, 0, 0),
		hand = V3(.35, .3, -.75), free = 1 } end,
	-- star: legs in a wide split, the free arm stretched out (cartwheels)
	roll = function(u) return { rf = V3(1.35, -2.55, 0), lf = V3(-1.35, -2.55, 0), waist = V3(0, 0, .15),
		hand = V3(-2.5, .9, 0), free = 1 } end,
	-- scissor kicks: the legs run in the air, the free arm sweeps, the waist counter-twists
	yaw = function(u)
		local s, c = math.sin(u * 30), math.cos(u * 15)
		return { rf = V3(.4, -2.6 + .35 * math.max(s, 0), -1.15 * s), lf = V3(-.4, -2.6 + .35 * math.max(-s, 0), 1.15 * s),
			waist = V3(0, .4 * s, 0), hand = V3(-1.9 - .3 * c, 1 + .5 * math.sin(u * 15), 1.1 * c), free = 1 }
	end,
	-- pike / hang: legs forward, the free arm reaching up
	none = function(u) return { rf = V3(.3, -1.7, -1.8), lf = V3(-.3, -1.7, -1.8), waist = V3(-.35, 0, 0),
		hand = V3(-.6, 3, -.2), free = 1 } end,
}
local TUCK = { rf = V3(.42, -1.7, -.25), lf = V3(-.42, -1.7, -.25), waist = V3(-.5, 0, 0), neck = V3(-.3, 0, 0),
	hand = V3(-.35, -1.25, -1.05), free = .9 }
local WINGS = { waist = V3(.45, 0, 0), neck = V3(.35, 0, 0), rf = V3(.2, -2.95, .55), lf = V3(-.2, -2.95, .55), hand = V3(-2.3, 1.5, .5), free = 1 }
local SURF = { rf = V3(.25, -2.35, -1.05), lf = V3(-.25, -2.35, 1.05), waist = V3(-.2, .6, 0), root = V3(0, .4, 0), hand = V3(-2.2, .6, .6), free = 1 }
local function run(u, a, b) -- running up steps / along the ice: alternating knees
	local s = math.sin(u * 46)
	return { rf = V3(.4, -2.5 + .6 * math.max(s, 0), -.9 * s), lf = V3(-.4, -2.5 + .6 * math.max(-s, 0), .9 * s),
		waist = V3(-.3, .25 * s, 0), hand = V3(-1, -.4 + .8 * math.max(-s, 0), .9 * s), free = 1 }, bump(u, a, a + .03, b - .03, b)
end
-- per-move signature poses: (pose, weight)
local SIG = {
	[3] = function(u) return { waist = V3(.2, 0, .3 * math.sin(u * 20)), hand = V3(-2.2, .4 + .6 * math.sin(u * 20), .5), free = 1 }, bump(u, .3, .4, .62, .74) end,
	[8] = function(u) return { rf = V3(.4, -1.6, -.4), lf = V3(-.4, -1.6, -.4), hand = V3(-.5, -1.6, -1), free = 1, waist = V3(-.4, 0, 0) }, bump(u, .5, .54, .62, .7) end,
	[9] = function(u) local s = math.sin(u * 42); return { rf = V3(.3, -2.4, -1.4 * s), lf = V3(-.3, -2.4, 1.4 * s), waist = V3(-.2, .5 * s, 0) }, bump(u, .18, .24, .5, .56) end,
	[10] = function(u) return WINGS, bump(u, .2, .26, .5, .56) end,
	[12] = function(u) return SURF, bump(u, .12, .2, .3, .38) end,
	[13] = function(u) -- pirouettes on one foot (passé), the arm overhead; then a split leap
		if u < .33 then return { rf = V3(.35, -1.75, -.4), lf = V3(-.1, -3.05, 0), hand = V3(-.3, 2.7, -.1), free = 1, waist = V3(.1, 0, 0) }, bump(u, .03, .07, .29, .33) end
		return { rf = V3(.3, -2.4, -1.6), lf = V3(-.3, -2.4, 1.6), hand = V3(-2.3, 1.2, 0), free = 1, waist = V3(.3, 0, 0) }, bump(u, .36, .42, .54, .6)
	end,
	[15] = function(u) return { rf = V3(.4, -1.6, -.4), lf = V3(-.4, -1.6, -.4), hand = V3(-.5, -1.6, -1), free = 1, waist = V3(-.4, 0, 0) }, bump(u, .48, .52, .6, .66) end,
	[16] = function(u) return run(u, .1, .47) end,
	[17] = function(u) return SURF, bump(u, .12, .18, .4, .45) end,
	[18] = function(u) return WINGS, bump(u, .16, .22, .3, .36) end,
	[21] = function(u) return { rf = V3(1.2, -2.6, .2), lf = V3(-1.2, -2.6, .2), hand = V3(-2.4, .6, 0), free = 1, waist = V3(.3, 0, 0) }, bump(u, .36, .42, .6, .66) end,
	[23] = function(u) return { rf = V3(.2, -2.95, .4), lf = V3(-.2, -2.95, .4), hand = V3(-.4, 3.1, -.4), free = 1, waist = V3(.35, 0, 0) }, bump(u, .2, .28, .44, .5) end,
	[24] = function(u) return { rf = V3(.2, -2.95, .6), lf = V3(-.2, -2.95, .6), hand = V3(-.3, 3, -.6), free = 1, waist = V3(.2, 0, 0) }, bump(u, .36, .4, .44, .48) end,
	[25] = function(u) -- zero gravity: slow drifting limbs
		local a, b = math.sin(u * 9), math.cos(u * 7)
		return { rf = V3(.9 + .4 * a, -2.4, .8 * b), lf = V3(-.9 - .4 * b, -2.4, -.8 * a), hand = V3(-2.1, .8 + .8 * a, .6 * b), free = 1, waist = V3(.2 * b, .3 * a, 0) }, bump(u, .16, .24, .54, .62)
	end,
	[26] = function(u) return WINGS, bump(u, .14, .22, .52, .6) end,
	[28] = function(u) return SURF, bump(u, .18, .26, .5, .58) end,
	[29] = function(u) return WINGS, bump(u, .5, .54, .6, .66) end,
	[30] = function(u) return WINGS, bump(u, .17, .22, .26, .3) end,
	[31] = function(u) return { rf = V3(1, -2, -.5), lf = V3(-1, -2, -.5), waist = V3(-.15, 0, 0), hand = V3(-1.2, 2.4 + .3 * math.sin(u * 30), .3), free = 1 }, bump(u, .14, .2, .52, .58) end,
}
-- ===== Finish poses: after the strike every cue holds its own pose for S.Hold seconds (anime "kime") =====
-- Stance space (+X right, +Y up, -Z towards the ball). F = the floor under the feet (lift is compensated by the plant).
-- rhand / cue (tip direction) / mid (0 grip .. 1 middle) / two (left hand on the cue) / hand + free (left hand) / up (upright)
local FIN = {
	shoulder = function(F) return { rhand = V3(1.05, 1.45, -.35), cue = V3(-.25, .45, 1), mid = .25, hand = V3(-1.15, -.1, .1), free = 1,
		rf = V3(.75, F, .25), lf = V3(-.6, F, -.35), waist = V3(0, .25, 0), neck = V3(.1, -.25, 0) } end,
	kneel = function(F) return { lift = -1.15, rhand = V3(1.1, .15, -.55), cue = V3(.05, 1, .08), mid = 0, hand = V3(-.55, -.5, -.95), free = 1,
		rf = V3(.55, F, 1.35), lf = V3(-.6, F, -1.05), waist = V3(.12, .15, 0), neck = V3(.15, 0, 0), root = V3(-.08, 0, 0) } end,
	samurai = function(F) return { lift = -.5, rhand = V3(.45, .35, -.85), cue = V3(.15, .75, -.65), mid = 0, two = 1, free = 0,
		rf = V3(1.05, F, .7), lf = V3(-.95, F, -.75), waist = V3(0, -.35, 0), neck = V3(0, .3, 0) } end,
	sky = function(F) return { rhand = V3(.85, 2.6, -.25), cue = V3(.12, 1, -.05), mid = .15, hand = V3(-1.25, -.6, .25), free = 1,
		rf = V3(.35, F, .05), lf = V3(-.4, F, -.1), waist = V3(.12, 0, 0), neck = V3(.5, 0, 0) } end,
	behind = function(F) return { rhand = V3(1, -.35, .65), cue = V3(-1, .2, .22), mid = .1, hand = V3(-.35, 1.75, -.55), free = 1,
		rf = V3(.6, F, .15), lf = V3(-.55, F, -.25), waist = V3(0, -.2, 0), neck = V3(-.05, .35, 0) } end,
	bow = function(F) return { rhand = V3(.4, .3, -.75), cue = V3(-.55, .75, -.25), mid = .2, hand = V3(-.45, -.55, .75), free = 1,
		rf = V3(.35, F, .1), lf = V3(-.35, F, .1), waist = V3(-.65, 0, 0), root = V3(-.15, 0, 0), neck = V3(.25, 0, 0) } end,
	staff = function(F) return { lift = -.35, rhand = V3(.55, .45, -.9), cue = V3(-1, .05, 0), mid = 1, two = 1, free = 0,
		rf = V3(.95, F, .35), lf = V3(-.95, F, -.3), waist = V3(0, .2, 0), neck = V3(.05, 0, 0) } end,
	lean = function(F) return { rhand = V3(1.45, 1.2, -.45), cue = V3(.3, -1, -.12), mid = 0, hand = V3(-1.1, -.1, .15), free = 1,
		rf = V3(.85, F, .15), lf = V3(.15, F, -.35), root = V3(0, 0, -.1), waist = V3(0, .15, -.08), neck = V3(0, -.2, .1) } end,
	victory = function(F) return { rhand = V3(.95, 2.35, -.2), cue = V3(-1, .12, 0), mid = .4, hand = V3(-.95, 2.35, -.2), free = 1,
		rf = V3(.95, F, .2), lf = V3(-.95, F, .1), waist = V3(.18, 0, 0), neck = V3(.35, 0, 0) } end,
	crossed = function(F) return { rhand = V3(-.35, .55, -.65), cue = V3(.45, -.35, 1), mid = .2, hand = V3(.4, .45, -.7), free = 1,
		rf = V3(.55, F, .1), lf = V3(-.55, F, -.1), waist = V3(.05, 0, 0), neck = V3(.15, 0, 0) } end,
	slide = function(F) return { lift = -1.25, rhand = V3(1.7, -.2, .65), cue = V3(.35, -.05, 1), mid = 0, hand = V3(-.8, -.9, -1.1), free = 1,
		rf = V3(.75, F, 2), lf = V3(-.65, F, -1.15), waist = V3(-.35, .3, 0), root = V3(-.1, 0, 0), neck = V3(.35, 0, 0) } end,
	fencer = function(F) return { lift = -.45, rhand = V3(1, .95, -1.75), cue = V3(0, .02, -1), mid = .25, hand = V3(-1.35, .7, 1), free = 1,
		rf = V3(.6, F, -.9), lf = V3(-.6, F, 1), waist = V3(0, -.3, 0), neck = V3(0, .25, 0) } end,
}
-- per move: the pose + a twist of the waist, a turn and a tilt of the head (every cue has its own)
local FINISH = {
	{ "shoulder", 0, 0, 0 }, { "sky", 0, 0, 0 }, { "bow", 0, 0, 0 }, { "victory", 0, 0, 0 }, { "slide", 0, 0, 0 },
	{ "staff", 0, 0, 0 }, { "crossed", 0, 0, 0 }, { "kneel", 0, 0, 0 }, { "samurai", 0, 0, 0 }, { "sky", .2, .3, -.1 },
	{ "victory", -.25, .25, .1 }, { "lean", 0, 0, 0 }, { "bow", .3, -.2, 0 }, { "fencer", 0, 0, 0 }, { "kneel", -.3, .35, .1 },
	{ "shoulder", .35, -.4, .15 }, { "slide", -.2, .3, -.1 }, { "victory", .2, -.3, .15 }, { "sky", -.25, -.3, .05 }, { "staff", -.3, .3, 0 },
	{ "lean", -.2, .35, .1 }, { "samurai", .25, -.3, .1 }, { "kneel", .3, -.3, .2 }, { "crossed", -.3, .4, -.15 }, { "behind", 0, 0, 0 },
	{ "bow", -.3, .3, .1 }, { "fencer", .2, -.3, .1 }, { "behind", .3, -.45, .15 }, { "sky", .1, .45, .2 }, { "samurai", -.3, .45, -.05 },
	{ "slide", .25, -.35, .1 },
}
-- the finish of move m at t seconds after the hit: (pose, lift)
function S.Finish(m, t, base)
	local f = FINISH[table.find(M, m) or 1] or FINISH[1]
	local P = FIN[f[1]]((base or S.BaseR15).rf.Y)
	P.waist = (P.waist or V3(0, 0, 0)) + V3(.025 * math.sin(t * 5), f[2], 0) -- a breath while it holds
	P.neck = (P.neck or V3(0, 0, 0)) + V3(f[4], f[3], 0)
	P.up, P.rfree = 1, 1
	P.two, P.free = P.two or 0, P.free or 0
	return P, P.lift or 0
end
-- After the hit: back, blend, release (the cue's energy), finish weight (overshoots, then settles), lift.
local function backOut(x) x = math.clamp(x, 0, 1); local c = 1.9; return 1 + (c + 1) * (x - 1) ^ 3 + c * (x - 1) ^ 2 end
S.Through = .25 -- the cue goes on through the ball, the body frozen in the stance, before the finish pose
function S.After(el, m, base)
	local _, _, release = S.FollowThrough(math.min(el, S.Recovery))
	local back = -.30 - .6 * smooth(el / .12)
	local fin = backOut((el - S.Through) / .32)
	local blend = 1 - smooth((el - S.Hold) / S.Recovery)
	local _, lift = S.Finish(m, el, base)
	return back, blend, release, fin, lift * math.min(fin, 1) * blend
end

-- The shot in three acts (u = Progress):
--   0 .. AIR_END     the move of the cue in the air (its own fn, played on um = u / AIR_END * .84)
--   AIR_END .. .70   the landing: the body drops, the knees absorb it, the left hand reaches for the felt
--   .70 .. 1         the billiard stance: bent over the table, the bridge on the felt, two practice strokes,
--                    a slow backswing, a pause, the stroke (the tip meets the ball at u = 1)
local AIR_END = .62
S.AirEnd = AIR_END
function S.MoveU(u) return math.min(u / AIR_END * .84, .84) end
-- the cue along its line (studs behind the address), stance phase: x = 0 .. 1 over u .74 .. 1
local STROKE = { { 0, .2 }, { .12, 1.0 }, { .24, .15 }, { .36, 1.1 }, { .48, .15 }, { .80, 1.9 }, { .88, 1.9 } }
local function strokeBack(u)
	if u < .70 then return 0 end
	if u < .74 then return .2 * smooth(seg(u, .70, .74)) end
	local x = seg(u, .74, 1)
	if x >= .88 then return 1.9 + (-.30 - 1.9) * ((x - .88) / .12) ^ 2 end -- the stroke: accelerates through the ball
	for i = 1, #STROKE - 1 do
		local p0, p1 = STROKE[i], STROKE[i + 1]
		if x <= p1[1] then return p0[2] + (p1[2] - p0[2]) * smooth((x - p0[1]) / (p1[1] - p0[1])) end
	end
	return 1.9
end

function S.Body(m, u, J, lift, tuck, base, fin, ft)
	base = base or S.BaseR15
	local um = S.MoveU(u)
	local onFloor = smooth(seg(u, AIR_END - .02, AIR_END + .04)) -- landed
	local B = { root = V3(0, 0, 0), waist = V3(0, 0, 0), neck = V3(0, 0, 0), rf = base.rf, lf = base.lf, hand = V3(-.9, -1.4, 1.6), free = 0,
		rhand = V3(1.4, .4, -.4), cue = V3(0, 1, 0), rfree = 0, mid = 0, two = 0, up = 0,
		air = bump(um, .14, .22, .84, .93) * (1 - onFloor) } -- air: toes pointed
	local function to(w, P)
		if w <= 0 then return end
		for _, k in { "root", "waist", "neck", "rf", "lf", "hand", "rhand", "cue" } do
			if P[k] then B[k] = B[k]:Lerp(P[k], w) end
		end
		for _, k in { "free", "rfree", "mid", "two", "up" } do
			if P[k] then B[k] += (P[k] - B[k]) * w end
		end
	end
	-- 0 out of the stance: the player stands up straight, the cue comes off the table into the right hand at the hip
	to(bump(u, 0, .05, AIR_END + .02, .72), { up = 1 })
	to(bump(um, 0, .06, .14, .2), { rhand = V3(1.25, -.55, .15), cue = V3(.15, -.45, 1), rfree = 1, mid = 0 })
	-- 1 anticipation: arms swing back, the chest folds over the knees
	to(bump(um, .02, .08, .11, .15), { root = V3(-.25, 0, 0), waist = V3(-.45, .2, 0), neck = V3(.35, 0, 0), hand = V3(-.9, -1.4, 1.6), free = 1 })
	-- 2 take-off: explosive extension, the free arm drives up, toes pointed
	to(bump(um, .11, .15, .19, .27), { root = V3(.2, 0, 0), waist = V3(.3, 0, 0), neck = V3(.3, 0, 0),
		rf = V3(.35, -3.1, .35), lf = V3(-.35, -3.1, .35), hand = V3(-.8, 2.6, -.4), free = 1 })
	-- 3 the air shape of the move (+ breathing), the tuck of the move on top
	local a = bump(um, .17, .25, .55, .64)
	if a > 0 then
		local P = AIR[m.axis or "none"](um)
		P.waist = (P.waist or V3(0, 0, 0)) + V3(.05 * math.sin(um * 25), 0, 0)
		to(a, P)
	end
	to(math.clamp(tuck or 0, 0, 1), TUCK)
	-- the torso counter-twists against the spin and the arms trail it (from the move's own spin speed)
	if a > 0 and um < .84 then
		local s0, s1 = m.fn(um, J).spin or 0, m.fn(math.min(um + .01, .84), J).spin or 0
		local ds = s1 - s0
		if math.abs(ds) > 2.5 then ds = 0 end -- a teleport (Glitch: a half turn in one step), not a spin
		local w = math.clamp(ds / .01 * .006, -.4, .4) * a
		B.waist += V3(0, -w, 0)
		B.root += V3(0, w * .5, 0)
	end
	local sig = SIG[table.find(M, m) or 0]
	if sig then local P, w = sig(um); to(w, P) end
	-- the cue is a staff in the air: twirled in the right hand at the side (in the body's plane), then caught: both
	-- hands bring it down level, the way it will lie on the table
	local tw = bump(um, .17, .25, .64, .72)
	if tw > 0 then
		local dirn = (m.turns or 1) < 0 and -1 or 1
		local ang = dirn * TAU * (3 + math.abs(m.turns or 0)) * seg(um, .17, .72)
		to(tw, { rhand = V3(1.6, .55 + .2 * math.sin(ang * .5), -.3), cue = V3(0, math.cos(ang), -math.sin(ang)), rfree = 1, mid = 1 })
	end
	-- 4 the superhero landing: down on the right knee, the left fist on the floor, the cue swept out behind like a
	-- blade, the head down ... then it snaps up to the ball
	local F = base.rf.Y
	local hero = bump(u, AIR_END, AIR_END + .02, .685, .72)
	to(hero, { root = V3(-.25, 0, 0), waist = V3(-.55, .2, 0), neck = V3(-.25 + .75 * smooth(seg(u, .655, .675)), -.1, 0),
		rf = V3(.55, F, 1.3), lf = V3(-.65, F, -1.0), hand = V3(-.95, -1.45, -.85), free = 1,
		rhand = V3(1.55, -.15, .35), cue = V3(.3, .12, 1), rfree = 1, mid = .1, up = 1 })
	-- 5 the billiard stance: every offset back to zero = the animator's stance (bent over the table, bridge on the felt)
	to(smooth(seg(u, .685, .745)), { root = V3(0, 0, 0), waist = V3(0, 0, 0), neck = V3(0, 0, 0), rf = base.rf, lf = base.lf,
		free = 0, rfree = 0, mid = 0, two = 0, up = 0 })
	if u > .70 then
		-- the strokes: the head stays still; the shoulders rise a touch with each backswing
		local back = strokeBack(u)
		B.waist += V3(.035 * back, 0, 0)
		B.neck += V3(-.03 * back, 0, 0)
		-- the big backswing coils the body like a spring (the chest turns open and rises, the back knee loads) ...
		local coil = bump(u, .86, .94, .965, .99)
		B.waist += V3(.08, .16, 0) * coil
		B.root += V3(.05, .06, 0) * coil
		B.rf += V3(0, 0, .25) * coil
		-- ... and the stroke unloads it: the whole body drives through the ball
		B.root += V3(-.08 * smooth(seg(u, .965, 1)), 0, 0)
	end
	-- the strike pose right after the hit (the follow-through, before the finish): the chest thrown forward over the
	-- cue, the back leg kicked up behind, the left hand stays on the felt
	if fin and ft then
		local k = bump(ft, 0, .05, .2, .3)
		to(k, { root = V3(-.18, -.12, 0), waist = V3(-.15, -.18, 0), neck = V3(.3, .1, 0), rf = base.rf + V3(.3, 1.2, 1.4) })
	end
	-- the finish pose (after the hit and the follow-through): overshoots into it, then holds
	if fin and fin > 0 then to(math.min(fin, 1.12), (S.Finish(m, ft or 0, base))) end
	-- the feet stay on the floor before the take-off and from the landing on
	local plant = (1 - smooth(seg(um, .12, .17))) + onFloor
	if plant > 0 and lift then
		local drop = lift * math.min(plant, 1)
		-- on the way down the legs only reach for the floor (no longer than they are); the feet land with the body
		if u > .5 then drop = math.min(drop, .35) end
		local dy = V3(0, -drop, 0)
		B.rf, B.lf = B.rf + dy, B.lf + dy
	end
	return B
end

-- Returns back, blend, charge, lift, swing, spin, flip, tuck, fp, ex, bp (ex: roll, yaw, orbit, center(Ball), off, hide;
-- bp: { m, u, J } for S.Body).
function S.Timeline(elapsed, windup, power, style)
	local J = style and style.jump or 6.5
	local m = M[style and style.move or 11] or M[11]
	local approach = S.ApproachTime(windup)
	local blend = smooth(elapsed / approach)
	local u = S.Progress(elapsed, windup)
	local um = S.MoveU(u)
	-- anime timing through the air: a burst, then a hang in the pose, twice (same start and end, never backwards)
	if um > .17 and um < .64 then um += .6 * .47 / (TAU * 2) * (1 - math.cos(TAU * 2 * (um - .17) / .47)) end
	local P = m.fn(um, J)
	local lift = P.lift or 0
	local flip, spin = P.flip or 0, P.spin or 0
	local ex = { roll = P.roll or 0, yaw = P.yaw or 0, orbit = P.orbit or 0, center = P.center, centerBall = P.centerBall, off = P.off, hide = P.hide }
	if u >= AIR_END then -- the landing: the whole turns are done, the body slams onto the floor (superhero landing)
		local f = math.clamp((u - AIR_END) / .035, 0, 1)
		lift *= 1 - f * f
		lift -= 1.3 * bump(u, AIR_END + .02, AIR_END + .04, .685, .72)
		flip, spin, ex = 0, 0, nil
	else
		flip, spin = flip % TAU, spin % TAU
		ex.roll, ex.yaw, ex.orbit = ex.roll % TAU, ex.yaw % TAU, ex.orbit % TAU
	end
	local tuck = (P.tuck or tucked(um)) * (1 - smooth(seg(u, AIR_END - .02, AIR_END + .02)))
	local fp = smooth(seg(um, m.win[1], m.win[2]))
	-- the cue lies level along its line (held in the stance hands, carried by the body); the strokes slide it on the
	-- bridge. swing stays 0: no more arms over the head
	local back = strokeBack(u)
	local charge = smooth(seg(u, .40, .74)) * .5 + smooth(seg(u, .84, .97)) * .5
	return back, blend, charge, lift, 0, spin, flip, tuck, fp, ex, { m = m, u = u, J = J }
end

function S.FollowThrough(elapsed)
	local u = math.clamp(elapsed/S.Recovery,0,1)
	local relax=smooth((u-.14)/.86)
	-- The tip only touches the ball at t=0; it eases backwards after a brief hold.
	return -.30+.62*relax,1-relax,(1-u)^2
end

return S
