local C = require(script.Parent.Config)
local catalog = script.Parent:WaitForChild("BallDesigns")
local materials = { Enum.Material.SmoothPlastic, Enum.Material.Metal, Enum.Material.Neon, Enum.Material.Sandstone, Enum.Material.Glass }
local shapes = { Enum.PartType.Ball, Enum.PartType.Block, Enum.PartType.Cylinder }
local BallArt = {}

-- Blender supplies unit-diameter geometry. Only instantiate a design when it is displayed.
function BallArt.Make(it, diameter, at, compact)
 local section = it.section or it.id
 local collection=require(catalog[string.format("Section%02d", section)])
 local design=it.design or 1
 local rows=collection[design] or collection[1]
 local variant = C.Variants[it.v or 1]
 local origin=at or CFrame.identity
 local model = Instance.new("Model")
 model.Name = C.DesignName(it)
 for i, row in rows do
  if compact and design <= 24 and i > 4 and i < #rows - 3 and i % 3 == 0 then continue end
  local shape, finish, color, offset, size, rotation = table.unpack(row)
  local p = Instance.new("Part")
  p.Name = i == 1 and "Shell" or "Inlay"
  p.Shape = shapes[shape+1]
  p.Size = size * diameter
  p.CFrame = origin * CFrame.new(offset * diameter) * rotation
  p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true,false,false,false,false
  p.Color = variant.color and color:Lerp(variant.color, i==1 and .5 or .15) or color
  p.Material = i == 1 and variant.material and Enum.Material[variant.material] or materials[finish+1]
  if i==1 and finish==4 then p.Transparency=.34 end
  p.Parent = model
  if i == 1 then model.PrimaryPart=p; p.PivotOffset = p.CFrame:ToObjectSpace(origin) end
 end
 return model
end
return BallArt
