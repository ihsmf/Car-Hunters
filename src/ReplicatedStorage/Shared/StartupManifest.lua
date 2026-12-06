-- Scripts use the same counts on the server and client. Garage cars, upper floors
-- and their attached effects can change while the static map is replicating.
local Manifest = {}
Manifest.Attribute = "StartupManifest"

function Manifest.MapCount(root)
	local total = 0
	local function walk(parent)
		for _, child in ipairs(parent:GetChildren()) do
			if not (parent:GetAttribute("Index") and (child.Name == "Cars" or child.Name == "Floors")) then
				total += 1
				walk(child)
			end
		end
	end
	walk(root)
	return total
end

function Manifest.CountModels(folder)
	local sizes = {}
	for _, child in ipairs(folder and folder:GetChildren() or {}) do
		sizes[child.Name] = #child:GetDescendants()
	end
	return sizes
end

return Manifest
