-- Visual effects of a cue tier (client side): each upgrade adds a layer on top of the previous ones.
--   3+ soft aura   5+ smoke from the tip   7+ sparkles + glow light   10+ energy ribbon along the shaft   15 flames
local C = require(script.Parent.Config)

local CueFx = {}
local WHITE = Color3.new(1, 1, 1)
local TAG = "CueFx" -- every effect instance carries this name, so Clear finds them all

local function add(cls, parent, props)
	local e = Instance.new(cls)
	if cls == "ParticleEmitter" then e.LightEmission = 0.6 end
	for k, v in props do e[k] = v end
	e.Name, e.Parent = TAG, parent
	return e
end

function CueFx.Clear(part)
	for _, d in part:GetDescendants() do
		if d.Name == TAG then d:Destroy() end
	end
end

-- Animated orbital bands use four cubic beam arcs per orbit. All endpoints
-- live in cue space so the same rig follows the hand and the shot prop.
local function orbitalAura(part,tier,color,k)
 local final=tier==#C.Cues
 local loops = final and 4 or math.min(3, 1 + math.floor((tier - 1) / 10))
 local tracks={}
 for i=1,loops do
  local points={}
  local r=(final and 1.45+i*.3 or .32+tier*.035+i*.13)*k
  for j=1,4 do points[j]=add("Attachment",part,{}) end
  for j=1,4 do
   add("Beam",part,{Attachment0=points[j],Attachment1=points[j%4+1],
    CurveSize0=.5523*r,CurveSize1=.5523*r,Segments=6,FaceCamera=true,
    Width0=(final and .10 or .052)*k,Width1=.045*k,Color=ColorSequence.new(color,WHITE),
    LightEmission=1,Transparency=NumberSequence.new(.12,.48)})
  end
  add("ParticleEmitter",points[1],{Rate=final and 12 or 4,Lifetime=NumberRange.new(.18,.35),
   Speed=NumberRange.new(0,.1),Size=NumberSequence.new(.22*k,0),Color=ColorSequence.new(WHITE,color),LightEmission=1})
  tracks[i]={points=points,r=r}
 end
 local bolts={}
 if tier % 5 == 0 and tier >= 10 or final then
  for j=1,(final and 3 or 1) do
   local points={}
   for n=1,6 do
    points[n]=add("Attachment",part,{})
    if n>1 then add("Beam",part,{Attachment0=points[n-1],Attachment1=points[n],Width0=.09*k,Width1=.045*k,
     FaceCamera=true,Segments=1,LightEmission=1,Color=ColorSequence.new(WHITE,color)}) end
   end
   bolts[j]=points
  end
 end
 local function update()
  local t=workspace:GetServerTimeNow()
  for i,track in tracks do
   local spin = CFrame.new(0, (-2.5 - i * .34) * k, 0) * CFrame.Angles(0, t * (.42 + tier * .027) + i, 0) * CFrame.Angles(.26 + (tier % 6) * .19 + i * .32, 0, 0)
   for j,point in track.points do
    local a=t*(.8+.15*i)+j*math.pi/2
    local pos=Vector3.new(math.cos(a),0,math.sin(a))*track.r
    local tangent=Vector3.new(-math.sin(a),0,math.cos(a))
    point.CFrame=spin*CFrame.fromMatrix(pos,tangent,Vector3.yAxis)
   end
  end
  for j,points in bolts do for n,point in points do
   local angle=t*1.6+j*2.1+n*.52+.33*math.sin(t*5+n*2)
   local r=(.18+math.sin((n-1)*math.pi/5)*.56)*k
   point.Position=Vector3.new(math.cos(angle)*r,(-3.5+(n-1)*1.22)*k,math.sin(angle)*r)
  end end
 end
 update()
 local conn=game:GetService("RunService").RenderStepped:Connect(update)
 tracks[1].points[1].Destroying:Once(function() conn:Disconnect() end)
end


-- part: a cue part (along local Y, 9.2 * k long); cue: a C.Cues entry or C.DragonCue
function CueFx.Apply(part, tier, cue, k)
	CueFx.Clear(part)
	if part:GetAttribute("LocalCueHidden") then return end
	k = k or 1
	local auraId = cue == C.DragonCue and 31 or tier
 local a = Color3.fromHSV((auraId * .237) % 1, .63, 1)
 local b = a:Lerp(cue.shaft or cue[4], .48)
 orbitalAura(part, tier, a, k)
 local tip = add("Attachment", part, { Position = Vector3.new(0, 4.4 * k, 0) })
	local grip = add("Attachment", part, { Position = Vector3.new(0, -1.5 * k, 0) })

	add("ParticleEmitter", part, { -- aura along the whole cue
		Color = ColorSequence.new(a, b), Rate = 4 + tier * .55, Lifetime = NumberRange.new(0.5, 0.9),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25 * k), NumberSequenceKeypoint.new(1, 0) }),
		Speed = NumberRange.new(0.2, 0.6), SpreadAngle = Vector2.new(180, 180), Transparency = NumberSequence.new(0.35, 1),
	})
	if tier >= 5 then -- slow smoke curling up from the tip
		add("ParticleEmitter", tip, {
			Color = ColorSequence.new(b:Lerp(WHITE, 0.6), b), LightEmission = 0.1, Rate = 5 + tier,
			Lifetime = NumberRange.new(1.2, 2), Speed = NumberRange.new(0.8, 1.4), Acceleration = Vector3.new(0, 1.2, 0),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3 * k), NumberSequenceKeypoint.new(1, 1.4 * k) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) }),
			RotSpeed = NumberRange.new(-40, 40), Rotation = NumberRange.new(0, 360), Drag = 1,
		})
	end
	if tier >= 7 then -- sparkles + light
		add("ParticleEmitter", part, {
			Color = ColorSequence.new(WHITE, a), LightEmission = 1, Rate = 4 + tier, Lifetime = NumberRange.new(0.3, 0.6),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0.22 * k), NumberSequenceKeypoint.new(1, 0) }),
			Speed = NumberRange.new(1, 2.5), SpreadAngle = Vector2.new(180, 180),
		})
		add("PointLight", part, { Color = a, Range = math.min(16, 6 + tier * .4), Brightness = 1.4 })
	end
	if tier >= 10 then -- energy ribbon between grip and tip
		add("Beam", part, {
			Attachment0 = grip, Attachment1 = tip, Color = ColorSequence.new(a, b), LightEmission = 1, FaceCamera = true,
			Width0 = 0.55 * k, Width1 = 0.25 * k, Texture = "rbxasset://textures/particles/sparkles_main.dds", TextureSpeed = 2, TextureLength = 2,
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(0.5, 0.2), NumberSequenceKeypoint.new(1, 0.6) }),
		})
	end
	if tier >= #C.Cues then -- top tier: flames licking the tip
		add("ParticleEmitter", tip, {
			Color = ColorSequence.new(Color3.fromRGB(255, 240, 160), a), LightEmission = 1, Rate = 40,
			Lifetime = NumberRange.new(0.25, 0.45), Speed = NumberRange.new(2, 4), Acceleration = Vector3.new(0, 6, 0),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45 * k), NumberSequenceKeypoint.new(1, 0) }),
			Texture = "rbxasset://textures/particles/fire_main.dds", SpreadAngle = Vector2.new(25, 25),
		})
	end
end

-- cue definition + tier from a cue part's attributes (set by the server)
function CueFx.Def(tier, dragon)
	return dragon and C.DragonCue or C.Cues[math.clamp(tier, 1, #C.Cues)]
end

return CueFx
