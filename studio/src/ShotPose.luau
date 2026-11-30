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
function S.Delta(stance, lift, spin)
	lift, spin = lift or 0, spin or 0
	if lift == 0 and spin == 0 then return CFrame.identity end
	local p = stance.Position
	return CFrame.new(p + Vector3.new(0, lift, 0)) * CFrame.Angles(0, spin, 0) * CFrame.new(-p)
end

function S.Animator(char, slot, origin)
	local stance, joints, rootAngle, waist, neck, left, right, bridge = targets(char, slot, origin)
	stance = origin or stance
	local hrp = char:FindFirstChild("HumanoidRootPart")
	local moved = false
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
		return function(back, blend, lift, swing, spin)
			local d = S.Delta(stance, lift, spin)
			carry(d)
			local ball = S.Ball(slot)
			local cueCf, grip = S.CuePose(ball, back, 0, swing)
			local both = S.Both(swing)
			aim(r, d * grip, blend)
			aim(l, d * ((ball - DIR * (R+1.45) + Vector3.new(.18,.18,0)):Lerp(grip + cueCf.UpVector * 0.55, both)), blend)
		end, function()
			if r and r.Parent then r.Transform = CFrame.identity end
			if l and l.Parent then l.Transform = CFrame.identity end
			carry(CFrame.identity)
		end
	end
	local ball = S.Ball(slot)
	return function(back, blend, lift, swing, spin)
		lift, swing, spin = lift or 0, swing or 0, spin or 0
		local d = S.Delta(stance, lift, spin)
		carry(d)
		local cueCf, grip = S.CuePose(ball, back, 0, swing)
		local both = S.Both(swing)
		-- airborne: knees pulled up; two-handed grip (the left hand just above the right on the butt of the cue)
		local tuck = Vector3.new(0, math.clamp(lift / 6.5, 0, 1) * 1.6, 0)
		local leftHand = bridge:Lerp(grip + cueCf.UpVector * 0.55, both)
		local pose = Rig.Solve(joints, d * stance, {
			root = rootAngle:Lerp(CFrame.Angles(0.15, 0, 0), both), waist = waist:Lerp(CFrame.Angles(-0.25, 0, 0), both),
			neck = neck:Lerp(CFrame.Angles(0.2, 0, 0), both), rightHand = d * grip, leftHand = d * leftHand,
			rightFoot = d * (right + tuck), leftFoot = d * (left + tuck),
			rightPole = d:VectorToWorldSpace(Vector3.new(-.4,.2,-1).Unit), leftPole = d:VectorToWorldSpace(Vector3.new(1,.6,0).Unit),
		})
		for name, transform in pose do pose[name] = CFrame.identity:Lerp(transform, blend) end
		Rig.Apply(joints, pose)
	end, function() Rig.Reset(joints); carry(CFrame.identity) end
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

-- the mid-air spin ("вертушка"): two full turns while airborne, eased in and out, done before the landing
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

-- Void Strike timeline (u = Progress): crouch .08-.16, jump .14-.40 (up to 2.6 studs) with the cue swung high
-- overhead .14-.32, slammed down into the stance .32-.42, the draw .42-.72, the held breath .72-.86, the stroke .86-1.
-- Returns back, blend, charge, lift, swing.
-- style (ShotAura.Style): jump = apex height in studs, turns = full turns in the air (each cue has its own)
function S.Timeline(elapsed, windup, power, style)
	local jump, turns = style and style.jump or 6.5, style and style.turns or 2
	local approach = S.ApproachTime(windup)
	local blend = smooth(elapsed / approach)
	local u = S.Progress(elapsed, windup)
	local draw = .9 + math.clamp(power or 0,0,1)*.75
	local lift = 0
	if u >= .06 and u < .14 then lift = -.6*math.sin((u-.06)/.08*math.pi) end -- crouch
	local air = (u-.12)/.32
	if air > 0 and air < 1 then lift += jump*math.sin(air*math.pi)^.7 end -- high jump with hang time at the apex
	if u >= .44 and u < .52 then lift = -.55*math.sin((u-.44)/.08*math.pi) end -- landing knee bend
	-- two-handed overhead swing: up .12-.26, hang to .34, whip forward into the stance by .44
	local swing = 2.4*smooth((u-.12)/.14)*(1-math.clamp((u-.34)/.1,0,1)^2)
	local charge = smooth((u-.38)/.48)
	if u<.46 then return 0,blend,charge*.3,lift,swing,S.Spin(u, turns) % (math.pi * 2) end
	if u<.72 then return draw*smooth((u-.46)/.26),blend,charge,lift,swing end
	if u<.86 then return draw,blend,1,lift,swing end
	local stroke=(u-.86)/.14
	return draw+(-.30-draw)*stroke^2,blend,1-stroke*.42,0,0
end

function S.FollowThrough(elapsed)
	local u = math.clamp(elapsed/S.Recovery,0,1)
	local relax=smooth((u-.14)/.86)
	-- The tip only touches the ball at t=0; it eases backwards after a brief hold.
	return -.30+.62*relax,1-relax,(1-u)^2
end

return S
