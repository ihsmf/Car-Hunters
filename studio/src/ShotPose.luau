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

function S.Animator(char, slot, origin)
	local _, joints, rootAngle, waist, neck, left, right, bridge = targets(char, slot, origin)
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
            local sideways = origin.RightVector - up * origin.RightVector:Dot(up)
            if sideways.Magnitude < .001 then sideways = origin.LookVector:Cross(up) end
            local arm = CFrame.fromMatrix(joint.Position + down * motor.Part1.Size.Y / 2, sideways.Unit, up)
            motor.Transform = CFrame.identity:Lerp(joint:ToObjectSpace(arm * motor.C1), blend)
        end
        return function(back, blend)
            local ball = S.Ball(slot)
            local _, grip = S.Cue(ball, back)
            aim(r, grip, blend)
            aim(l, ball - DIR * (R+1.45) + Vector3.new(.18,.18,0), blend)
        end, function()
            if r and r.Parent then r.Transform = CFrame.identity end
            if l and l.Parent then l.Transform = CFrame.identity end
        end
	end
	local ball = S.Ball(slot)
	return function(back, blend)
		local _, grip = S.Cue(ball, back)
		local pose = Rig.Solve(joints, char.HumanoidRootPart.CFrame, {
			root = rootAngle, waist = waist, neck = neck, rightHand = grip, leftHand = bridge,
			rightFoot = right, leftFoot = left,
			rightPole = Vector3.new(-.4,.2,-1).Unit, leftPole = Vector3.new(1,.6,0).Unit,
		})
		for name, transform in pose do pose[name] = CFrame.identity:Lerp(transform, blend) end
		Rig.Apply(joints, pose)
	end, function() Rig.Reset(joints) end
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

function S.Timeline(elapsed, windup, power)
	local approach = S.ApproachTime(windup)
	local blend = smooth(elapsed / approach)
	local u = math.clamp((elapsed-approach)/(windup-approach),0,1)
	local draw = .77 + math.clamp(power or 0,0,1)*.69
	if u<.31 then
		local rehearsal=math.sin(u/.31*math.pi)
		return .20*rehearsal,blend,.14*rehearsal
	end
	if u<.74 then
		local eased=smooth((u-.31)/.43)
		return draw*eased,blend,eased
	end
	if u<.84 then return draw,blend,1 end
	local stroke=(u-.84)/.16
	return draw+(-.30-draw)*stroke^2,blend,1-stroke*.42
end

function S.FollowThrough(elapsed)
	local u = math.clamp(elapsed/S.Recovery,0,1)
	local relax=smooth((u-.14)/.86)
	-- The tip only touches the ball at t=0; it eases backwards after a brief hold.
	return -.30+.62*relax,1-relax,(1-u)^2
end

return S
