local ReplicatedFirst = game:GetService("ReplicatedFirst")
local Loading = require(script.Parent:WaitForChild("LoadingScreen"))

Loading.Show()
ReplicatedFirst:RemoveDefaultLoadingScreen()
