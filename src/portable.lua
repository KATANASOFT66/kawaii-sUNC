-- Self-contained, client-side checks for use outside the dedicated sUNC place.
-- These are a smaller set of checks, not a substitute for the server-backed suite.
local env = getfenv()
local results = { passed = 0, failed = 0, skipped = 0, tests = {} }
local fixtures = {}

local function fixture(className)
	local object = Instance.new(className)
	table.insert(fixtures, object)
	return object
end

local function cleanup()
	for _, object in ipairs(fixtures) do
		pcall(function() object:Destroy() end)
	end
	table.clear(fixtures)
end

local function resolve(path)
	local value = env
	for part in string.gmatch(path, "[^.]+") do
		if type(value) ~= "table" then return nil end
		value = value[part]
	end
	return value
end

local function check(name, test, dependencies)
	for _, dependency in ipairs(dependencies or { name }) do
		if type(resolve(dependency)) ~= "function" then
			results.skipped += 1
			results.tests[name] = { status = "skipped", message = "Missing " .. dependency }
			print("[SKIP] " .. name .. ": missing " .. dependency)
			return
		end
	end
	local ok, err = pcall(test)
	cleanup()
	if ok then
		results.passed += 1
		results.tests[name] = { status = "passed" }
		print("[PASS] " .. name)
	else
		results.failed += 1
		results.tests[name] = { status = "failed", message = tostring(err) }
		warn("[FAIL] " .. name .. ": " .. tostring(err))
	end
end

print("sUNC any-game mode: local checks only; no official result link is produced.")

check("base64encode", function()
	assert(env.base64encode("hello\0world") == "aGVsbG8Ad29ybGQ=", "incorrect binary encoding")
end)
check("base64decode", function()
	assert(env.base64decode("aGVsbG8Ad29ybGQ=") == "hello\0world", "incorrect binary decoding")
end)
check("cloneref", function()
	local part = fixture("Part")
	local clone = env.cloneref(part)
	assert(clone and clone:IsA("Part"), "clone is not a Part")
	clone.Name = "sUNC_fixture"
	assert(part.Name == "sUNC_fixture", "clone does not refer to the same instance")
end)
check("compareinstances", function()
	local a, b = fixture("Part"), fixture("Part")
	assert(env.compareinstances(a, a), "same instance not equal")
	assert(not env.compareinstances(a, b), "different instances compare equal")
	assert(env.compareinstances(a, env.cloneref(a)), "cloneref does not compare equal")
end, { "compareinstances", "cloneref" })
check("getcallbackvalue", function()
	local bindable = fixture("BindableFunction")
	local callback = function() return 42 end
	bindable.OnInvoke = callback
	assert(env.getcallbackvalue(bindable, "OnInvoke") == callback, "wrong callback")
end)
check("getgenv", function()
	assert(type(env.getgenv()) == "table", "expected a table")
end)
check("getrenv", function()
	assert(type(env.getrenv()) == "table", "expected a table")
end)
check("getgc", function()
	assert(type(env.getgc()) == "table", "expected a table")
end)
for _, name in ipairs({ "getinstances", "getnilinstances", "getloadedmodules", "getrunningscripts", "getscripts" }) do
	check(name, function()
		assert(type(resolve(name)()) == "table", "expected a table")
	end)
end
check("getthreadidentity", function()
	assert(type(env.getthreadidentity()) == "number", "expected a number")
end)
check("identifyexecutor", function()
	assert(type(env.identifyexecutor()) == "string", "expected a name")
end)
check("gethui", function()
	local result = env.gethui()
	assert(typeof(result) == "Instance", "expected an Instance")
end)
check("getcallbackvalue / unset", function()
	local bindable = fixture("BindableFunction")
	assert(env.getcallbackvalue(bindable, "OnInvoke") == nil, "unset callback is not nil")
end, { "getcallbackvalue" })
check("getconnections", function()
	local bindable = fixture("BindableEvent")
	local connection = bindable.Event:Connect(function() end)
	local found = false
	for _, item in ipairs(env.getconnections(bindable.Event)) do
		if item.Function ~= nil then found = true end
	end
	connection:Disconnect()
	assert(found, "could not retrieve a connection")
end)
check("clonefunction", function()
	local function original(value) return value + 1 end
	local clone = env.clonefunction(original)
	assert(type(clone) == "function" and clone(41) == 42, "clone did not preserve behavior")
end)
check("newcclosure", function()
	local closure = env.newcclosure(function(value) return value + 1 end)
	assert(type(closure) == "function" and closure(41) == 42, "closure did not preserve behavior")
end)
check("iscclosure", function()
	assert(env.iscclosure(print), "native function not recognized")
	assert(not env.iscclosure(function() end), "Lua function classified as native")
end)
check("islclosure", function()
	assert(env.islclosure(function() end), "Lua function not recognized")
	assert(not env.islclosure(print), "native function classified as Lua")
end)
check("isexecutorclosure", function()
	assert(env.isexecutorclosure(function() end), "executor function not recognized")
end)
check("getrawmetatable", function()
	local mt = { __metatable = "locked" }
	local value = setmetatable({}, mt)
	assert(env.getrawmetatable(value) == mt, "did not return the actual metatable")
end)
check("setrawmetatable", function()
	local value, mt = {}, {}
	env.setrawmetatable(value, mt)
	assert(getmetatable(value) == mt, "metatable not set")
end)
check("isreadonly / setreadonly", function()
	local value = {}
	env.setreadonly(value, true)
	assert(env.isreadonly(value), "table is not readonly")
	env.setreadonly(value, false)
	assert(not env.isreadonly(value), "table is still readonly")
	value.answer = 42
end, { "isreadonly", "setreadonly" })
check("loadstring", function()
	local fn, err = env.loadstring("return 6 * 7")
	assert(fn, err)
	assert(fn() == 42, "compiled function returned wrong result")
end)
check("debug.getinfo", function()
	local info = env.debug.getinfo(function() end)
	assert(type(info) == "table" and type(info.source) == "string", "invalid debug info")
end)
check("Drawing.new", function()
	local object = env.Drawing.new("Square")
	assert(object, "no drawing returned")
	local ok, err = pcall(function()
		object.Visible = false
		object:Remove()
	end)
	if not ok then
		pcall(function() object:Remove() end)
		error(err)
	end
end)

print(string.format("Any-game checks: %d passed, %d failed, %d skipped (missing APIs).", results.passed, results.failed, results.skipped))
print("Dedicated-place/server checks and other unlisted APIs were not tested; this is not an official sUNC score.")
return results
