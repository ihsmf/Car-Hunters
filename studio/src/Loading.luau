-- ReplicatedFirst: CUE HUNTERS has no loading screen. The default one is removed at once and the player is in the
-- world straight away; everything else streams in while they play. In the background:
--   * the native cue / prop art (ReplicatedStorage.ImportedArt) is preloaded in parallel; each mesh is marked
--     LocalAssetReady as it lands and Visuals swaps it in
--   * the server is told we are in (it un-anchors the character: Main.luau actions.AssetsReady)
--   * BHReady is set once the UI has taken the profile and the character exists
local players = game:GetService("Players")
local first = game:GetService("ReplicatedFirst")
local rs = game:GetService("ReplicatedStorage")
local content = game:GetService("ContentProvider")
local player = players.LocalPlayer
first:RemoveDefaultLoadingScreen()

task.spawn(function()
	local imported = rs:WaitForChild("ImportedArt")
	local function prep(asset)
		if not asset:IsA("MeshPart") then return end
		task.spawn(function()
			local valid = true
			local ok = pcall(function()
				content:PreloadAsync({ asset }, function(_, result)
					valid = valid and result == Enum.AssetFetchStatus.Success
				end)
			end)
			asset:SetAttribute("LocalAssetReady", ok and valid)
		end)
	end
	for _, asset in imported:GetChildren() do prep(asset) end
	imported.ChildAdded:Connect(prep)
end)

task.spawn(function()
	local request = rs:WaitForChild("Remotes"):WaitForChild("Request")
	while player.Parent do
		local ok, accepted = pcall(request.InvokeServer, request, "AssetsReady")
		if ok and accepted then break end
		task.wait(0.5)
	end
	if not player.Parent then return end
	while not player:GetAttribute("BHProfileUI") do task.wait(0.08) end
	local char = player.Character or player.CharacterAdded:Wait()
	char:WaitForChild("HumanoidRootPart")
	player:SetAttribute("BHReady", true)
end)
