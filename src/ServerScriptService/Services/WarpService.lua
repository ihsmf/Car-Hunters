-- Teleport buttons: home garage or any unlocked district. Server-validated.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local MapConfig = require(Shared:WaitForChild("MapConfig"))
local BaseLayout = require(Shared:WaitForChild("BaseLayout"))
local EconomyConfig = require(Shared:WaitForChild("EconomyConfig"))

local Warp = {}
local S

function Warp.Init(hub)
	S = hub
end

function Warp.Go(player, dest)
	if type(dest) ~= "string" then
		return
	end
	local s = S.Data.Get(player)
	if not s or not s.ready or s.busy then
		return
	end
	local hrp = S.Data.GetRoot(player)
	if not hrp then
		return
	end
	-- loot (and a heavy engine) must be carried home on foot: no teleport at all while carrying,
	-- not home and not a zone tile near the plaza (no risk-free escape)
	if S.Inventory.CarriedTotal(s) > 0 or s.heavy then
		S.Data.Notify(player, "carryWalk", nil, "warn")
		return
	end
	local target, facing
	if dest == "home" then
		if not s.baseIndex then
			return
		end
		target = BaseLayout.ToWorld(s.baseIndex, BaseLayout.SpawnLocal) + Vector3.new(0, 4, 0)
		local trap = BaseLayout.ToWorld(s.baseIndex, BaseLayout.TrapLocal) -- v30: home facing your platform (like a checkpoint SAVE)
		facing = Vector3.new(trap.X, target.Y, trap.Z)
	elseif MapConfig.Zones[dest] then
		if not S.Zone.IsUnlocked(s, dest) then
			S.Data.Notify(player, "zoneLocked", nil, "warn")
			return
		end
		target = MapConfig.ZoneSpawn(dest) + Vector3.new(math.random(-8, 8), 0, 0)
	else
		return
	end
	-- the cooldown starts only for a teleport that really happens (a refused one does not block the next)
	if not S.Data.RateLimit(player, "warp", EconomyConfig.TeleportCooldown) then
		S.Data.Notify(player, "tpWait", nil, "warn")
		return
	end
	hrp.AssemblyLinearVelocity = Vector3.zero
	hrp.CFrame = CFrame.lookAt(target, facing or (target + Vector3.new(0, 0, 1)))
	S.Traffic.Protect(player, 1.5)
	S.Data.Notify(player, "teleported", nil, "good")
end

return Warp
