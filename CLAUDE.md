# CLAUDE.md

Project guidelines for developing this Roblox game with Claude Code.

## Tech Stack & Workflow
- **Language:** Luau (strict mode enabled on all scripts: `--!strict`).
- **Sync Tool:** Rojo (`default.project.json`). Treat filesystem `.luau` / `.lua` files as the source of truth for synced code; do not rely on hand-edited Script instances inside Studio unless documented in the project map.
- **Packages:** Wally (`wally.toml`, `Packages/`, `ServerPackages/`).
- **Linting & Formatting:** Selene (`selene.toml`) and StyLua (`stylua.toml`).
- **Testing:** Lune, in `tests/`. Modules it loads must use string requires (`require("./Types")`) or none.

## Repository Layout
Update this map as folders are added:
- `src/server/` -> `ServerScriptService` (authoritative game state, economy, validation, persistence)
- `src/client/` -> `StarterPlayerScripts` / `StarterGui` (UI, cameras, input, prediction/cosmetics)
- `src/shared/` -> `ReplicatedStorage` (pure modules, constants, types, network definitions)
- `assets/Lobby.rbxm` -> `Workspace.Lobby`. Generated: edit `tools/build-lobby.luau`, then run `lune run tools/build-lobby`
- `tools/` -> not synced to Roblox; Lune scripts that generate assets
- `tests/` -> not synced to Roblox; run with `lune run tests/run`
- `aftman.toml` / `rokit.toml` -> CLI toolchain versions

## Architecture & Security Rules
1. **Server Authority:** Never trust client input. Validate player state, ownership, cooldowns, currency, and positions on the server before mutating state.
2. **Client/Server Boundaries:**
   - Never require `ServerScriptService` or `ServerStorage` modules from client code.
   - Keep physics/combat hit detection server-validated (use sanity checks, raycast/hitbox bounds, and lag/rate limits).
3. **Networking (Remotes):**
   - Centralize RemoteEvents/RemoteFunctions/ByteNet/Blink definitions in `src/shared/`.
   - Enforce per-player rate limiting and schema/type checks on every `OnServerEvent` / `OnServerInvoke` handler.
   - Never expose admin/debug remotes to production clients without server-side permission checks.
4. **DataStores & Persistence:**
   - Wrap DataStore calls in `pcall` with retry/backoff; handle `BindToClose` cleanly.
   - Guard against session locking / duplicate-join races if multi-server trading or currency exists.
   - Never store secrets, webhooks, or external API keys in client-accessible instances.
5. **Memory & Lifecycle:**
   - Disconnect RBXScriptConnections, cancel `task.delay`/`task.spawn` threads, and clean up tweens/instances on character respawn or round teardown (use a Trove/Janitor/Maid pattern if installed).
   - Prefer `task.wait` / `task.spawn` over legacy `wait` / `spawn` / `delay`.
   - Avoid `workspace:FindFirstChild` inside `Heartbeat`/`RenderStepped` loops; cache references.

## Coding Standards (Luau)
- Put `--!strict` at the top of every script/module.
- Export explicit types for module APIs and remote payloads.
- Keep functions small; separate pure calculation modules from Roblox-instance side effects.
- Avoid deprecated APIs (`body movers` -> constraints, legacy `CollectionService` misuse -> tag constants in `src/shared/`).
- Document non-obvious invariants (collision groups, `CollisionGroup` names, attribute names, `CollectionService` tags).
