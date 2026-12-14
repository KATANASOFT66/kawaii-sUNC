-- Install in ServerScriptService of a test place. This is our own protocol,
-- not the original sUNC server and not an official result service.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

-- Never replace objects belonging to an existing experience or another copy.
if ReplicatedStorage:FindFirstChild("KawaiiSUNCGame") or Workspace:FindFirstChild("KawaiiSUNCFixtures") then
	warn("[KawaiiSUNCGame] Fixture names already exist; refusing to replace them.")
	return
end

local remoteFolder = Instance.new("Folder")
remoteFolder.Name = "KawaiiSUNCGame"
local version = Instance.new("IntValue")
version.Name = "ProtocolVersion"
version.Value = 1
version.Parent = remoteFolder
local getCounts = Instance.new("RemoteFunction")
getCounts.Name = "GetCounts"
getCounts.Parent = remoteFolder

local fixtureFolder = Instance.new("Folder")
fixtureFolder.Name = "KawaiiSUNCFixtures"
local part = Instance.new("Part")
part.Name = "InteractionPart"
part.Anchored = true
part.Size = Vector3.new(4, 4, 4)
part.Position = Vector3.new(0, 4, 0)
part.Parent = fixtureFolder
local prompt = Instance.new("ProximityPrompt")
prompt.Name = "ProximityPrompt"
prompt.ActionText = "sUNC prompt test"
prompt.ObjectText = "Test fixture"
prompt.HoldDuration = 0
prompt.MaxActivationDistance = 20
prompt.Parent = part
local click = Instance.new("ClickDetector")
click.Name = "ClickDetector"
click.MaxActivationDistance = 20
click.Parent = part

-- Counts are keyed by the actual player provided by Roblox events, never by a
-- client-supplied player or a client-reported result. They are not persisted.
local counts = {}
local function playerCounts(player)
	local state = counts[player]
	if not state then
		state = { prompt = 0, click = 0 }
		counts[player] = state
	end
	return state
end
prompt.Triggered:Connect(function(player)
	local state = playerCounts(player)
	state.prompt += 1
end)
click.MouseClick:Connect(function(player)
	local state = playerCounts(player)
	state.click += 1
end)
getCounts.OnServerInvoke = function(player)
	local state = playerCounts(player)
	return { prompt = state.prompt, click = state.click }
end
Players.PlayerRemoving:Connect(function(player)
	counts[player] = nil
end)

-- Publish the remote only after everything it references is ready.
fixtureFolder.Parent = Workspace
remoteFolder.Parent = ReplicatedStorage
print("[KawaiiSUNCGame] Local test fixtures ready (protocol 1).")
