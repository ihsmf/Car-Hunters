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
	if not joints then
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
		return function(back, blend, lift, swing, spin, flip, _, ex)
			local d = S.Delta(stance, lift, spin, flip, ex)
			carry(d)
			hide(ex and ex.hide)
			local ball = S.Ball(slot)
			local cueCf, grip = S.CuePose(ball, back, 0, swing)
			local both = S.Both(swing)
			aim(r, d * grip, blend)
			aim(l, d * ((ball - DIR * (R+1.45) + Vector3.new(.18,.18,0)):Lerp(grip + cueCf.UpVector * 0.55, both)), blend)
		end, function()
			if r and r.Parent then r.Transform = CFrame.identity end
			if l and l.Parent then l.Transform = CFrame.identity end
			hide(false)
			carry(CFrame.identity)
		end
	end
	local ball = S.Ball(slot)
	return function(back, blend, lift, swing, spin, flip, tuck, ex)
		lift, swing, spin, tuck = lift or 0, swing or 0, spin or 0, tuck or 0
		local d = S.Delta(stance, lift, spin, flip, ex)
		carry(d)
		hide(ex and ex.hide)
		local cueCf, grip = S.CuePose(ball, back, 0, swing)
		local both = S.Both(swing)
		-- airborne: knees pulled up; two-handed grip (the left hand just above the right on the butt of the cue)
		-- the somersault: knees pulled hard to the chest (feet up and in toward the hips); legs stretch for the strike
		local hips = stance.Position - Vector3.new(0, 0.6, 0)
		local function foot(f) return (f + Vector3.new(0, 2.4 * tuck, 0)):Lerp(hips, 0.3 * tuck) end
		local leftHand = bridge:Lerp(grip + cueCf.UpVector * 0.55, both)
		local pose = Rig.Solve(joints, d * stance, {
			root = rootAngle:Lerp(CFrame.Angles(0.15, 0, 0), both), waist = waist:Lerp(CFrame.Angles(-0.25, 0, 0), both),
			neck = neck:Lerp(CFrame.Angles(0.2, 0, 0), both), rightHand = d * grip, leftHand = d * leftHand,
			rightFoot = d * foot(right), leftFoot = d * foot(left),
			rightPole = d:VectorToWorldSpace(Vector3.new(-.4,.2,-1).Unit), leftPole = d:VectorToWorldSpace(Vector3.new(1,.6,0).Unit),
		})
		for name, transform in pose do pose[name] = CFrame.identity:Lerp(transform, blend) end
		Rig.Apply(joints, pose)
	end, function() Rig.Reset(joints); hide(false); carry(CFrame.identity) end
end

-- The server and every client share the same approach and recovery time.
S.Recovery = .52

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

-- Returns back, blend, charge, lift, swing, spin, flip, tuck, fp, ex (ex: roll, yaw, orbit, center(Ball), off, hide).
function S.Timeline(elapsed, windup, power, style)
	local J = style and style.jump or 6.5
	local m = M[style and style.move or 11] or M[11]
	local approach = S.ApproachTime(windup)
	local blend = smooth(elapsed / approach)
	local u = S.Progress(elapsed, windup)
	local P = m.fn(math.min(u, .84), J)
	local lift = P.lift or 0
	local flip, spin = P.flip or 0, P.spin or 0
	local ex = { roll = P.roll or 0, yaw = P.yaw or 0, orbit = P.orbit or 0, center = P.center, centerBall = P.centerBall, off = P.off, hide = P.hide }
	if u > .84 then -- the shared strike: fall into the stance
		local f = (u - .84) / .16
		lift *= 1 - f * f
		flip, spin, ex = 0, 0, nil
	else
		flip, spin = flip % TAU, spin % TAU
		ex.roll, ex.yaw, ex.orbit = ex.roll % TAU, ex.yaw % TAU, ex.orbit % TAU
	end
	local tuck = P.tuck or tucked(u)
	if u > .84 then tuck = 0 end
	local fp = smooth(seg(u, m.win[1], m.win[2]))
	-- the cue: in both hands through the air, raised far behind the head in the hang, whipped down at the end
	local strike = math.clamp((u - .86) / .14, 0, 1)
	local whip = strike ^ 2.2
	local swing, back
	if u < .60 then
		swing = math.min(P.swing or 1.3, 1.3 + 1.1) * smooth((u - .08) / .1)
		back = 0
	elseif u < .86 then
		local s0 = m.fn(.6, J).swing or 1.3
		local w = smooth((u - .60) / .2)
		swing = s0 + (2.8 - s0) * w
		back = 1.6 * w
	else
		swing = 2.8 * (1 - whip)
		back = 1.6 + (-.30 - 1.6) * whip
	end
	local charge = smooth((u - .40) / .46) * (1 - strike * .42)
	return back, blend, charge, lift, swing, spin, flip, tuck, fp, ex
end

function S.FollowThrough(elapsed)
	local u = math.clamp(elapsed/S.Recovery,0,1)
	local relax=smooth((u-.14)/.86)
	-- The tip only touches the ball at t=0; it eases backwards after a brief hold.
	return -.30+.62*relax,1-relax,(1-u)^2
end

return S
