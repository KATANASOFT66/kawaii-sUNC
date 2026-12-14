-- Optional checks for the independently implemented game/ test place.
-- This does not implement the dedicated sUNC place or submit official scores.
local env = getfenv()
local results = { passed = 0, failed = 0, skipped = 0, tests = {} }

local function record(name, status, message)
	results[status] += 1
	results.tests[name] = { status = status, message = message }
	local text = "[GAME " .. string.upper(status) .. "] " .. name
	if message then text ..= ": " .. tostring(message) end
	if status == "failed" then warn(text) else print(text) end
end

-- Bound network waits even if a wrong or broken remote never returns.
local function invoke(remote, timeout)
	local done, ok, value = false, false, nil
	local thread = task.spawn(function()
		ok, value = pcall(function() return remote:InvokeServer() end)
		done = true
	end)
	local deadline = os.clock() + timeout
	while not done and os.clock() < deadline do task.wait(0.05) end
	if not done then
		pcall(task.cancel, thread)
		return nil, "GetCounts timed out"
	end
	if not ok then return nil, "GetCounts failed: " .. tostring(value) end
	if type(value) ~= "table" or type(value.prompt) ~= "number" or type(value.click) ~= "number" then
		return nil, "GetCounts returned invalid data"
	end
	return value
end

local replicated = game:GetService("ReplicatedStorage")
local workspaceService = game:GetService("Workspace")
local network = replicated:FindFirstChild("KawaiiSUNCGame")
local version = network and network:FindFirstChild("ProtocolVersion")
local remote = network and network:FindFirstChild("GetCounts")
local fixtureFolder = workspaceService:FindFirstChild("KawaiiSUNCFixtures")
local part = fixtureFolder and fixtureFolder:FindFirstChild("InteractionPart")
local prompt = part and part:FindFirstChild("ProximityPrompt")
local click = part and part:FindFirstChild("ClickDetector")

local validSetup = version and version:IsA("IntValue") and version.Value == 1
	and remote and remote:IsA("RemoteFunction")
	and prompt and prompt:IsA("ProximityPrompt")
	and click and click:IsA("ClickDetector")
if not validSetup then
	record("game fixtures", "skipped", "Install game/ServerScriptService/SUNCFixtures.server.lua in your test place")
	return results
end
record("game fixtures", "passed", "protocol 1 available")

local function testInteraction(name, api, target, field)
	if type(api) ~= "function" then
		record(name, "skipped", "executor API is missing")
		return
	end
	local before, err = invoke(remote, 3)
	if not before then record(name, "failed", err); return end
	local ok, fireError = pcall(api, target)
	if not ok then record(name, "failed", fireError); return end
	local deadline = os.clock() + 3
	repeat
		task.wait(0.1)
		local after
		after, err = invoke(remote, 3)
		if not after then record(name, "failed", err); return end
		if after[field] > before[field] then
			record(name, "passed", "server observed the interaction")
			return
		end
	until os.clock() >= deadline
	record(name, "failed", "server did not observe the interaction; stand near the fixture")
end

testInteraction("fireproximityprompt (server)", env.fireproximityprompt, prompt, "prompt")
testInteraction("fireclickdetector (server)", env.fireclickdetector, click, "click")
print(string.format("Self-hosted game checks: %d passed, %d failed, %d skipped. Not an official sUNC score.", results.passed, results.failed, results.skipped))
return results
