-- Who counts as the experience owner (owner-only tools: PhotoMode, the OWNER section of Settings).
-- The client uses this only to show / hide owner buttons; the server checks it again on every owner remote.
local Owner = {}

Owner.Ids = { [1221663569] = true }

-- the owner toggles (OwnerService): GOD MODE, INFINITE MONEY (sandbox), NEWBIE MODE (sandbox)
Owner.Flags = { god = true, money = true, newbie = true }

function Owner.IsUserId(userId)
	if type(userId) ~= "number" or userId <= 0 then
		return false
	end
	if Owner.Ids[userId] then
		return true
	end
	-- the creator of a user-owned place (a group id is not a user id: never compare against it)
	local ok, res = pcall(function()
		return game.CreatorType == Enum.CreatorType.User and game.CreatorId > 0 and userId == game.CreatorId
	end)
	return ok and res == true
end

function Owner.Is(player)
	return typeof(player) == "Instance" and player:IsA("Player") and Owner.IsUserId(player.UserId)
end

return Owner
