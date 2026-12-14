# kawaii-sUNC

A fork of [kawaii-sUNC](https://github.com/Kaiddd/kawaii-sUNC), with a portable
client-side mode and the original dedicated-place suite.

## Run in any Roblox experience

Execute `main.lua` from this checkout in your executor. It defaults to **any-game
mode** and does not teleport you. `main.lua` fetches `src/portable.lua` from this
fork's `main` branch after these changes are merged there; alternatively, execute the contents of `src/portable.lua`
directly, or pass a local source reader to `main.lua`:

```lua
loadstring(readfile("main.lua"))(function(path)
    return readfile(path)
end)
```

The local reader example requires the repository files to be available in the
executor's workspace. Missing APIs are reported as skipped; checks that throw or
return unexpected results are reported as failed. The script prints each result
and a summary, and returns a table with `passed`, `failed`, `skipped`, and
`tests` fields. It uses temporary local instances and cleans them up after each
check. Actual executor behavior and experience restrictions can affect results.

Any-game mode is a **smaller, independent set of checks**, not the full 86-test
sUNC suite. It cannot perform tests that need the dedicated place's server,
scripts, or fixtures, and it does not produce an official result link. APIs not
listed in the output are untested, not passed or failed. The percentage and
result from the dedicated suite are not comparable to this mode.

## Self-hosted test place

To make your own small place with server-side interaction fixtures, see
[`game/README.md`](game/README.md). Set `sUNCMode = "game"` there to run the
portable checks plus the two self-hosted server-observed interaction checks.
This is an independent protocol, not a recreation of the dedicated suite.

## Original dedicated-place suite

Join the [sUNC test place](https://www.roblox.com/games/90441122676618/roblox-be-like-yo-ima-need-your-face-and-stuff), then run the checkout's `main.lua` with:

```lua
getgenv().sUNCMode = "dedicated"
getgenv().sUNCDebug = {
    printcheckpoints = false,
    delaybetweentests = 0,
    printtesttimetaken = false,
}
-- Execute main.lua here, or use a local reader as shown above.
```

Reset `getgenv().sUNCMode` to `nil` to return to any-game mode. The dedicated
suite downloads its modules and relies on the test place's server-side fixtures;
it may teleport when executed elsewhere. `src/tests/`, `src/program.lua`,
`src/runtime.lua`, `src/metadata.lua`, and `src/test-dependencies/` contain the
original reorganized suite. The upstream README reported 86/86 in Kawaii in
that dedicated environment; this fork's portable mode makes no such claim.

## Development checks

With the [Luau CLI](https://github.com/luau-lang/luau) installed, run
`LUAU=/path/to/luau python3 tests/test_portable.py` and
`LUAU=/path/to/luau python3 tests/test_game.py` to exercise the runners,
self-hosted server logic, and entry point using mocked APIs. This is not a substitute for
testing in a real Roblox client and executor.
