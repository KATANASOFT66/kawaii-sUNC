"""Run with LUAU=/path/to/luau python3 tests/test_game.py (mocked Roblox)."""
import os
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]

def quote(text):
    delimiter = "="
    while "]" + delimiter + "]" in text:
        delimiter += "="
    return "[" + delimiter + "[" + text + "]" + delimiter + "]"

harness = r'''
local serverSource = SERVER_SOURCE
local clientSource = CLIENT_SOURCE
local mainSource = MAIN_SOURCE
local now = 0
local function event()
    local handlers = {}
    return {
        Connect = function(_, fn) table.insert(handlers, fn) end,
        fire = function(_, ...) for _, fn in ipairs(handlers) do fn(...) end end,
    }
end
local function object(class)
    local props = { ClassName = class, Name = class, children = {} }
    local instance
    instance = setmetatable({}, {
        __index = function(_, key)
            if key == "IsA" then return function(_, name) return class == name end end
            if key == "FindFirstChild" then return function(_, name) return props.children[name] end end
            if key == "InvokeServer" then return function(_) return props.OnServerInvoke(currentPlayer) end end
            return props[key]
        end,
        __newindex = function(_, key, value)
            props[key] = value
            if key == "Parent" and value then value.children[props.Name] = instance end
        end,
    })
    if class == "ProximityPrompt" then props.Triggered = event() end
    if class == "ClickDetector" then props.MouseClick = event() end
    return instance
end
local replicated = object("ReplicatedStorage")
local workspaceService = object("Workspace")
local players = object("Players")
players.PlayerRemoving = event()
local playerA, playerB = {}, {}
currentPlayer = playerA
local services = { ReplicatedStorage = replicated, Workspace = workspaceService, Players = players }
local sandbox = setmetatable({
    game = { GetService = function(_, name) return assert(services[name]) end },
    Instance = { new = object },
    Vector3 = { new = function(...) return {...} end },
    print = function() end,
    warn = function() end,
    os = { clock = function() return now end },
    task = {
        wait = function(seconds) now += seconds or 0.05 end,
        spawn = function(fn) local thread = coroutine.create(fn); assert(coroutine.resume(thread)); return thread end,
        cancel = function(thread) coroutine.close(thread) end,
    },
}, { __index = getfenv() })
sandbox.loadstring = function(source, name)
    local chunk, err = loadstring(source, name)
    if chunk then setfenv(chunk, sandbox) end
    return chunk, err
end
local function run(source)
    local chunk = assert(sandbox.loadstring(source))
    return chunk()
end
run(serverSource)
local network = replicated:FindFirstChild("KawaiiSUNCGame")
local remote = assert(network:FindFirstChild("GetCounts"))
local fixture = workspaceService:FindFirstChild("KawaiiSUNCFixtures"):FindFirstChild("InteractionPart")
local prompt, click = fixture:FindFirstChild("ProximityPrompt"), fixture:FindFirstChild("ClickDetector")
assert(remote.OnServerInvoke(playerA).prompt == 0)
prompt.Triggered:fire(playerA)
assert(remote.OnServerInvoke(playerA).prompt == 1)
assert(remote.OnServerInvoke(playerB).prompt == 0, "player counts leaked")
players.PlayerRemoving:fire(playerA)
assert(remote.OnServerInvoke(playerA).prompt == 0, "player count not cleaned up")
sandbox.fireproximityprompt = function(target) target.Triggered:fire(playerA) end
sandbox.fireclickdetector = function(target) target.MouseClick:fire(playerA) end
local result = run(clientSource)
assert(result.passed == 3 and result.failed == 0 and result.skipped == 0)
assert(remote.OnServerInvoke(playerA).prompt == 1 and remote.OnServerInvoke(playerA).click == 1)
assert(remote.OnServerInvoke(playerB).click == 0)
-- Re-running setup never replaces fixtures or loses their state.
run(serverSource)
assert(replicated:FindFirstChild("KawaiiSUNCGame") == network)
assert(remote.OnServerInvoke(playerA).click == 1)
-- A non-responsive RemoteFunction must fail with a timeout.
local originalInvoke = remote.OnServerInvoke
remote.OnServerInvoke = function() coroutine.yield() end
local timed = run(clientSource)
assert(timed.tests["fireproximityprompt (server)"].status == "failed")
assert(string.find(timed.tests["fireproximityprompt (server)"].message, "timed out"))
remote.OnServerInvoke = originalInvoke
-- Non-triggering and missing APIs do not pass; the polling loop is bounded.
sandbox.fireproximityprompt = function() end
sandbox.fireclickdetector = nil
local started = now
result = run(clientSource)
assert(result.tests["fireproximityprompt (server)"].status == "failed")
assert(result.tests["fireclickdetector (server)"].status == "skipped")
assert(now - started >= 3 and now - started < 4)
-- Missing server fixtures skip cleanly rather than hanging or invoking anything.
workspaceService.children.KawaiiSUNCFixtures = nil
result = run(clientSource)
assert(result.tests["game fixtures"].status == "skipped")
-- Entry point opts in only when requested and returns both result tables.
sandbox.getgenv = function() return { sUNCMode = "game" } end
local requests = {}
local main = assert(sandbox.loadstring(mainSource))
local combined = main(function(path)
    table.insert(requests, path)
    if path == "src/portable.lua" then return "return { portable = true }" end
    if path == "src/game-tests.lua" then return clientSource end
    error("unexpected path: " .. path)
end)
assert(combined.portable and combined.gameTests.skipped == 1 and #requests == 2)
print("self-hosted server and game mode: OK")
'''
for placeholder, file in {
    "SERVER_SOURCE": "game/ServerScriptService/SUNCFixtures.server.lua",
    "CLIENT_SOURCE": "src/game-tests.lua",
    "MAIN_SOURCE": "main.lua",
}.items():
    harness = harness.replace(placeholder, quote((root / file).read_text()))
with tempfile.TemporaryDirectory() as directory:
    path = Path(directory) / "test.luau"
    path.write_text(harness)
    subprocess.run([os.environ.get("LUAU", "luau"), str(path)], check=True)
