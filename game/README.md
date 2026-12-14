# Self-hosted test place

This folder is our own small Roblox test-place server, not a copy of the sUNC
place. It adds **two server-observed checks** to the any-game suite. It does
not support the original `"dedicated"` mode, recreate the full 86-test suite,
or issue official result links. Do not use it as an authoritative anti-cheat or
as proof of executor behavior: clients and their output can be modified.

## Set up in Roblox Studio

1. Create a new empty test experience (for example, a baseplate). Use a place
   you own; don't install this in someone else's experience.
2. In Explorer, insert a **Script** under **ServerScriptService**. Copy the
   contents of `ServerScriptService/SUNCFixtures.server.lua` into the Script.
3. Publish the experience, then join it with an executor that supports the
   APIs you want to test. In Studio Play mode you can inspect the server setup,
   but normal Studio clients do not provide executor APIs.
4. Stand within 20 studs of the test part at `(0, 4, 0)` and run:

   ```lua
   getgenv().sUNCMode = "game"
   loadstring(game:HttpGet("https://raw.githubusercontent.com/KATANASOFT66/kawaii-sUNC/main/main.lua"))()
   ```

   This URL gets the `main` branch, so changes on a feature branch are only
   available through it after that branch is merged. Before then, execute the
   checkout's `main.lua` with a local `fetchSource` reader as shown in the root
   README.

The portable checks run first; the game-specific results follow and are also
available as `gameTests` on the returned results table. Missing executor APIs
are skipped; a server that doesn't observe an interaction produces a failure.
Results are local to the player and aren't persisted. Reset `sUNCMode` to nil
to run the ordinary any-game mode.

## Our protocol (version 1)

The server creates the following at runtime:

- `ReplicatedStorage.KawaiiSUNCGame.ProtocolVersion`: `IntValue`, currently 1.
- `ReplicatedStorage.KawaiiSUNCGame.GetCounts`: `RemoteFunction` with no client
  arguments. It returns `{ prompt = number, click = number }` for the invoking
  player. Only the Roblox server's `ProximityPrompt.Triggered` and
  `ClickDetector.MouseClick` events increment those counters.
- `Workspace.KawaiiSUNCFixtures.InteractionPart`: an anchored part containing
  `ProximityPrompt` and `ClickDetector` fixtures.

The client reads a counter, calls the corresponding executor API, and polls for
an increase with a deadline. It never tells the server that a test passed. A
normal physical interaction by the same player during that window can affect
the count, so don't manually interact while the check is running. The fixture
script refuses to replace pre-existing objects with these names.

## Original dedicated-place dependencies

The upstream client instead expects `ReplicatedStorage.itsjustgettingstarted`
for an encrypted server-to-client handshake, `Let em in` for authentication,
`poooop` for submission, `GetPassedFuncs`, `beepbeepbeepbeep`, and `lspmpn5`
RemoteFunctions, plus `imagineifwewerecuteandhadcutelittleskirts` and
`elaborateonthispastingphenomenon` RemoteEvents. It also relies on a large
`Workspace.FreakyBox` hierarchy, other fixtures, server-run scripts and result
verification. Those server implementations are not present in this repository.
Our remote is deliberately named differently: returning invented success values
from the original names would not reproduce their behavior and can make the
original runner hang or report misleading results.
