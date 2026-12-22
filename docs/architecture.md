# Saint Leonard: Technical Architecture

> This file documents **how** the existing Godot 4.7.2 repo is built and the target architecture we are migrating toward.
> If a technical decision changes, update **this file first** (and add a short note in `docs/decisions/NNN-title.md` if major).
> For game features and rules, see [design.md](design.md). For ordered work, see [roadmap.md](roadmap.md).

---

## 1. Engine & Runtime

| Decision | Choice | Notes |
|---|---|---|
| Engine | **Godot 4.7.2** (standard, non-.NET) | Pinned across Simon (macOS) and Marco (Windows 11) |
| Language | **GDScript with static typing** | Existing codebase is ~33.4k LOC of typed GDScript |
| 3D Physics | **Jolt Physics** (`3d/physics_engine="Jolt Physics"`) | Built into Godot 4.7; `common/physics_interpolation=true`, `max_physics_steps_per_frame=6` |
| Renderer | **`mobile`** (`renderer/rendering_method="mobile"`) | Intentionally set for laptop FPS (features header still lists `Forward Plus`) |
| Display / FPS cap | `1920x1080`, `allow_hidpi=false`, `max_fps=60` | Target 60 FPS on mid-range laptops |

---

## 2. Multiplayer & Authority Model

### 2.1 Topology: Single 24/7 Dedicated Server (ENet)
- **Headless server:** `godot --headless --path . -- --server` (UDP port **`24680`**, max players configurable, default target ~10 friends).
- **Host hardware:** Simon's old laptop (running 24/7) or Raspberry Pi (`tools/saint-leonard-server.service`).
- **Connectivity:** **Tailscale** virtual LAN (`100.x.x.x`). Zero networking code needed for Tailscale; friends enter the server's Tailscale IP in the client. (Optional future: `noray` if ever moving beyond Tailscale.)
- **Version check:** `Net.VERSION` (currently `"0.5"`) is checked during registration; clients with mismatched versions are rejected with a clear message. Bump `Net.VERSION` whenever an RPC signature changes.
- **No singleplayer/multiplayer split (target):** Everyone connects directly to the one persistent server world; local `--localserver` remains available for offline dev/testing.

### 2.2 Authority Matrix (Current vs. Target)

| System | Current State (`main`) | Target State (Phase B+) |
|---|---|---|
| World time, weather, animals, placed objects, houses | **Server** | **Server** |
| Roulette rounds, Poker table, raids | **Server** | **Server** |
| Player profiles (money, inventory, outfit, pos/yaw) | Client sends `profile_dict()` on disconnect (⚠️ trusted) | **Server-authoritative** (`players/<player_uid>.json`); server validates all buy/sell/give RPCs |
| Parked vehicles & cargo | Client owns own truck; not cleanly persisted as independent world entities | **Server-persisted world objects** (`world.json` with `owner_id`, exact pos/rot, fuel, damage, cargo, lock state) |
| Active vehicle driving physics | Owning client (`Vehicle.puppet` on others, 15 Hz unreliable) | Keep client-driven feel while seated with server sanity checks & ownership validation (revisit only if cheating/desync hurts) |
| Player movement | Owning client (15 Hz unreliable) | Owning client + server sanity check |
| Ownership / lock enforcement | Partial | **Server-enforced** for houses, chests, and vehicles (`owner_id`) |
| Police AI | Client-side, **paused** (`PoliceManager.ENABLED = false`) | **Server-side** in Phase F (last) |

> **Important Godot 4 gotcha:** Never freeze remote `VehicleBody3D` puppet nodes — Godot generates `NaN` wheel transforms. Keep using `Vehicle.puppet` + `puppet_to`.

### 2.3 Late Join & Disconnects
- **Late join:** Server sends current world state (`time`, `weather`, `placed`, `houses`, active `vehicles`, spawned animals, peer list).
- **Disconnect:** Server saves the player's profile immediately and removes their player avatar, while **keeping their parked vehicles and placed objects in the world**.
- **Voice (`scripts/net/voice.gd`):** Server-relayed audio. Target: proximity attenuation + toggleable group channel.

---

## 3. Actual Folder Structure

```text
Saint-Leonard/
├─ AGENTS.md                  # Unified coding agent rules (imported by CLAUDE.md)
├─ CLAUDE.md                  # @AGENTS.md
├─ README.md                  # Project intro & quick start
├─ project.godot              # Godot 4.7.2 config
├─ export_presets.cfg         # Windows / Linux / Pi server presets
├─ .gitignore                 # Ignores .godot/, data/world_baked.scn, data/raw/
├─ .gitattributes             # Text/binary rules (target: Git LFS in Phase A)
├─ docs/
│  ├─ design.md               # Single source of truth: game design
│  ├─ architecture.md         # This file
│  ├─ roadmap.md              # Unified phases A–F
│  ├─ ARCHITECTURE_AUDIT.md   # Existing repo vs. Bauplan gap analysis
│  ├─ CO-DEV.md               # Legacy co-dev onboarding guide
│  ├─ PHASE2_ROADMAP.md       # Legacy Phase 2 plan (archived reference)
│  ├─ COUSIN_BACKLOG.md       # Hard engine/physics/sync backlog
│  ├─ POLIZEI_ARCHITECTURE_CONCEPT.md / POLIZEI_SUMMARY.md  # Deferred to Phase F
│  ├─ RELEASE.md              # itch.io & Raspberry Pi server guide
│  └─ decisions/              # Short ADRs: NNN-title.md (create as needed)
├─ scenes/
│  ├─ main.tscn               # Entry scene (avoid parallel edits!)
│  ├─ props/                  # custom_poster, permanent_still, fence, etc.
│  └─ world_overlays/         # map_markers, st_leonhard_props, kleinstadt_props
├─ scripts/
│  ├─ game.gd                 # Main glue (3,064 LOC — do NOT grow further!)
│  ├─ debug_tools.gd          # Autoload: CLI flags, --selftest, screenshots
│  ├─ camera_rig.gd / controls.gd / mp_test.gd
│  ├─ core/                   # game_state.gd, items.gd, interactions.gd, settings.gd, asset_loader.gd
│  ├─ net/                    # net.gd, voice.gd, remote_player.gd
│  ├─ world/                  # world_builder.gd (3,083 LOC), landmarks.gd, sky_cycle.gd, gasthaus.gd, fire_hall.gd, ...
│  ├─ player/                 # player.gd, character_model.gd, outfit.gd, char_palette.gdshader
│  ├─ vehicles/               # vehicle.gd, truck.gd, atv.gd, trailer.gd, vehicle_catalog.gd
│  ├─ weapons/                # weapon_hand.gd
│  ├─ animals/                # animal.gd, animal_spawner.gd, carcass.gd
│  ├─ police/                 # police_manager.gd (PAUSED), police_car.gd
│  ├─ build/                  # house_builder.gd, placeables.gd
│  ├─ missions/               # missions.gd
│  ├─ ui/                     # hud.gd, main_menu.gd, menus.gd, pause_menu.gd, phone.gd, minimap.gd, ...
│  ├─ audio/                  # sfx.gd, engine_sound.gd, radio.gd
│  ├─ npc/                    # npc.gd, lines.gd
│  └─ casino/                 # casino.gd, poker_game.gd, book_of_ra.gd, monte_carlo_roulette.gd
├─ data/
│  ├─ riegersdorf.json        # OSM + elevation map input (44 MB, tracked in Git)
│  └─ world_baked.scn         # Generated baked world (450 MB, gitignored!)
├─ assets/                    # Models (.glb), textures, UI, audio (170 MB)
└─ tools/                     # build_world_data.mjs, check_scripts.gd, server & release scripts
```

**Modularity rule:** Extract new features (e.g., `SaveManager`, `RepairStation`, `Ownership`) into dedicated scripts under `scripts/<feature>/` instead of adding hundreds of lines to `scripts/game.gd` or `scripts/world/world_builder.gd`.

---

## 4. Autoloads

| Autoload | Path | Role |
|---|---|---|
| `GameState` | `scripts/core/game_state.gd` | Profile/world state, `DAY_MINUTES` (target `40.0`), save/load (`SAVE_SCHEMA = 2`) |
| `Net` | `scripts/net/net.gd` | ENet dedicated server/client, peer registry, RPCs, `Net.VERSION` |
| `Voice` | `scripts/net/voice.gd` | Voice capture/relay/playback |
| `DebugTools` | `scripts/debug_tools.gd` | Debug CLI args, `--selftest`, screenshot hooks |

*Planned small additions (Phase A/B):*
- `Log` (optional lightweight file + console logger writing to `user://logs/`).
- Dedicated `save_manager.gd` helper module (can be owned by `GameState` without adding unnecessary global autoload clutter).

---

## 5. Save System (JSON — Target Phase B)

- **Format:** **JSON only** (never `.tres`/`.res`).
- **Strict split (on server):**
  - `user://saves/world.json` — world time, day, weather, wetness, `placed` objects (stills, furniture, cannons, props), `houses` (`owner_id`, type), **all persistent parked `vehicles`** (`vehicle_id`, `owner_id`, `lock_mode`, `pos`, `rot`, `fuel`, `damage`, `paint`, `cargo`), `dead_animals`, `police_heat`.
  - `user://saves/players/<player_uid>.json` — `display_name`, `money`, `inv`, `inv_layout`, `mags`, `health`, `stamina`, `bac`, `outfit`, `wardrobe`, `last_pos`, `last_rot_y`, `last_seat`, `owned_house`, `owned_vehicles`, `story`, `side_jobs`, `stats`, `trophies`.
- **Versioning & Migration:** Every file carries `"save_version": N`. Format changes bump `N` and add `migrate_N_to_N+1()`. Old saves must remain loadable.
- **Safety:** Autosave every 5 minutes, on player disconnect, and on server shutdown. Keep **5 rotating backups** under `user://saves/backups/`.
- **Note:** JSON deserializes ints as floats — cast explicitly on load.

---

## 6. World, Vehicles & Performance

- **Map pipeline:** `tools/build_world_data.mjs` (OSM + AWS Terrarium DEM) → `data/riegersdorf.json` → `WorldBuilder` chunks → gitignored `data/world_baked.scn`. Bump `WorldBuilder.BUILD_VERSION` (currently `27`) only when generation changes.
- **Vehicles:** Keep existing `VehicleBody3D` + Jolt (`scripts/vehicles/vehicle.gd`, `truck.gd`, `atv.gd`, `trailer.gd`). Do **not** rewrite to a custom raycast vehicle unless Jolt `VehicleBody3D` proves broken. Add slope park brake + gas-station repair interactions; remove unused upgrade hooks cleanly.
- **Performance budget (target):** 60 FPS (16.6 ms/frame) on mid-range laptops. Key tools: `F3` overlay, distance throttling (animals/NPCs), frustum/visibility culling for dense props/foliage, chunked terrain, `mobile` renderer.

---

## 7. Version Control & Git LFS

- **Hosting:** Private GitHub repo `MarcoAiche/Saint-Leonard`.
- **Workflow:** Feature branches (`feature/<name>`, `fix/<name>`), PR to `main`, GitHub Issues to claim tasks.
- **Git LFS (prepared, pending Marco sync):** `git-lfs` is installed on Simon's Mac, while `.gitattributes` currently marks binary assets as `binary` (without `filter=lfs`). Because `assets/` already tracks 330+ plain-Git binaries (`png`, `gltf`, `bin`, `glb`, `ogg`, `jpg`, `JPG`, `fbx`, `jpeg`), turning on global `filter=lfs` before Marco runs `git lfs install` would mark touched legacy binaries as modified (`Bin -> 131 bytes`) and risk breaking his clone. Activate `filter=lfs` in a coordinated PR once both developers have `git lfs install` configured (and decide on `git add --renormalize` vs. `git lfs migrate`).
- **Always ignored:** `.godot/`, `data/world_baked.scn`, `data/world_baked.scn.hash`, `data/raw/`, `data/riegersdorf_full_backup.json`.
- **Always committed:** `project.godot`, `*.import`, `*.uid`, `export_presets.cfg` (no secrets).

---

## 8. Testing, Builds & Plugins

- **Existing tests:**
  - `--headless --path . --script tools/run_unit_tests.gd` (lightweight zero-addon unit test runner for pure logic: JSON round trips, migrations, economy validation)
  - `--headless --path . -- --selftest` (broad end-to-end smoke test)
  - `--headless --path . --script tools/check_scripts.gd` (syntax check)
  - `--server --mptest` + 2 clients `--mptest=a` / `--mptest=b` (57 multiplayer checks)
- **Deferred (for quota efficiency):** third-party `GUT` addon and GitHub Actions CI workflow (revisit only if needed later).
- **Build & server scripts:** `tools/build_release.ps1`, `tools/start_server.sh`, `tools/start_server.bat`, `tools/install_pi_server.sh`, `tools/saint-leonard-server.service`.
- **Plugins policy:** Do **not** install plugins (`netfox`, `Terrain3D`, `Road Generator`, `LimboAI`, `Phantom Camera`, `Dialogue Manager`) unless explicitly approved for a concrete gap — our repo already has custom working systems for terrain, roads, AI, camera, and networking.
- **Decision records:** Store important architectural choices as short markdown files in `docs/decisions/NNN-title.md` (*Context, Decision, Alternatives, Consequences*).
