-- Studio imports can replace the embedded, geometry-matched Part models by name.
local RS = game:GetService("ReplicatedStorage")
local native = RS:WaitForChild("ImportedArt")
local fallback = RS:WaitForChild("ArtFallbacks")
local Art = {}
local cueModels = require(script.Parent.CinemaCueModels)
local shapes = { Enum.PartType.Ball, Enum.PartType.Block, Enum.PartType.Cylinder }
local finishes = { Enum.Material.SmoothPlastic, Enum.Material.Metal, Enum.Material.Neon }

function Art.CueKey(tier, dragon)
	return ("Cue%02d"):format(dragon and 31 or tier)
end

function Art.BellKey(level)
	return ("Dumbbell%02d"):format(math.clamp(level, 1, 50))
end

function Art.Fallback(key, cf, scale)
	local cue = cueModels[tonumber(string.match(key, "^Cue(%d+)$")) or 0]
 if cue then
  local model = Instance.new("Model")
  model.Name = key
  local k = scale or 1
  for _, row in cue do
   local shape, finish, color, offset, size, rotation = table.unpack(row)
   local part = Instance.new("Part")
   part.Shape, part.Material, part.Color = shapes[shape + 1], finishes[finish + 1], color
   part.Size, part.CFrame = size * k, cf * CFrame.new(offset * k) * rotation
   part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
   part.Parent = model
  end
  model.WorldPivot = cf
  return model
 end
 local template = fallback:FindFirstChild(key)
	if not template then return nil end
	local model = template:Clone()
	model:ScaleTo(scale or 1)
	model:PivotTo(cf)
	return model
end

function Art.Native(key, cf, scale, force)
	if key:match("^Cue%d+$") then return nil end
 local template = native:FindFirstChild(key)
	if not (template and template:IsA("MeshPart")) then return nil end
	if not force and template:GetAttribute("LocalAssetReady") ~= true then return nil end
	local part = template:Clone()
	local k = scale or 1
	part.Size *= k
	part.CFrame = cf * CFrame.new((template:GetAttribute("Center") or Vector3.zero) * k)
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	return part
end

function Art.Attach(key, anchor, scale)
	local model = Art.Fallback(key, anchor.CFrame, scale)
	if not model then return end
	model.Name = "ArtVisual"
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored, p.Massless = false, true
			local moving=p.Name:sub(1,6)=="Rotor "
   local weld=Instance.new(moving and "Weld" or "WeldConstraint")
   if moving then weld.Name="RotorMount";weld.C0=anchor.CFrame:ToObjectSpace(p.CFrame) end
			weld.Part0, weld.Part1, weld.Parent = anchor, p, p
		end
	end
	model.Parent = anchor
	return model
end

local rigs=setmetatable({},{__mode="k"})
function Art.PoseCue(model,time,charge)
 if not model or not model:IsA("Model") then return end
 local data=rigs[model]
 if not data then
  data={}
  local pivot=model:GetPivot()
  for _,p in model:GetChildren() do
   if p:IsA("BasePart") and p.Name:sub(1,6)=="Rotor " then
    local mount=p:FindFirstChild("RotorMount")
    table.insert(data,{p=p,mount=mount,rest=mount and mount.C0 or pivot:ToObjectSpace(p.CFrame)})
   end
  end
  rigs[model]=data
 end
 local spin=CFrame.Angles(0,time*.88,0)
 local pivot=model:GetPivot()
 for _,r in data do
  local cf=spin*r.rest
  if charge and r.p.Name=="Rotor corona" then
   local pos=cf.Position
   cf=CFrame.new(pos.X*(1-.65*charge),pos.Y+.8*charge,pos.Z*(1-.65*charge))*cf.Rotation
  end
  if r.mount then r.mount.C0=cf else r.p.CFrame=pivot*cf end
 end
end
return Art
