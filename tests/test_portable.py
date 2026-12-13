"""Run with LUAU=/path/to/luau python3 tests/test_portable.py (no Roblox needed)."""
import os
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
portable = (root / "src/portable.lua").read_text()
main = (root / "main.lua").read_text()
# Luau's long string allows the real entry point and runner to be exercised unchanged.
def quote(source):
    delimiter = "="
    while "]" + delimiter + "]" in source:
        delimiter += "="
    return "[" + delimiter + "[" + source + "]" + delimiter + "]"

harness = r'''
local portableSource = PORTABLE_SOURCE
local mainSource = MAIN_SOURCE
local destroyed = 0
local messages = {}
local sandbox = setmetatable({
    print = function(...) table.insert(messages, table.concat({...}, " ")) end,
    warn = function(...) table.insert(messages, table.concat({...}, " ")) end,
    base64encode = function(_) return "wrong" end,
    base64decode = function(_) return "hello\0world" end,
    getcallbackvalue = function(object, key) return object[key] end,
    Instance = {
        new = function(class)
            local object = { ClassName = class, Name = class }
            function object:Destroy() destroyed += 1 end
            function object:IsA(name) return self.ClassName == name end
            return object
        end,
    },
}, { __index = getfenv() })
sandbox.loadstring = function(source, name)
    local chunk, err = loadstring(source, name)
    if chunk then setfenv(chunk, sandbox) end
    return chunk, err
end
local function compile(source)
    local chunk = assert(loadstring(source))
    setfenv(chunk, sandbox)
    return chunk
end
local requested = {}
local runner = compile(mainSource)
local results = runner(function(path)
    table.insert(requested, path)
    assert(path == "src/portable.lua", "portable mode fetched dedicated modules")
    return portableSource
end)
assert(#requested == 1)
assert(results.tests.base64encode.status == "failed")
assert(results.tests.base64decode.status == "passed")
assert(results.tests.cloneref.status == "skipped")
assert(results.tests.getcallbackvalue.status == "passed")
assert(results.tests["getcallbackvalue / unset"].status == "passed")
assert(destroyed == 2, "fixtures were not cleaned up")
local count = 0
for _, result in pairs(results.tests) do count += 1 end
assert(count == results.passed + results.failed + results.skipped)
assert(results.passed > 0 and results.failed > 0 and results.skipped > 0)
-- A failed test must still destroy the fixture that it allocated.
sandbox.getcallbackvalue = function() return nil end
local second = compile(portableSource)()
assert(second.tests.getcallbackvalue.status == "failed")
assert(destroyed == 4, "fixture cleanup failed after an assertion")
print("portable runner and default entry point: OK")
'''.replace("PORTABLE_SOURCE", quote(portable)).replace("MAIN_SOURCE", quote(main))
with tempfile.TemporaryDirectory() as directory:
    path = Path(directory) / "test.luau"
    path.write_text(harness)
    subprocess.run([os.environ.get("LUAU", "luau"), str(path)], check=True)
