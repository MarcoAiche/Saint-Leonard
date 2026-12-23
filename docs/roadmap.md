# Saint Leonard: Unified Roadmap (Phases A–F)

> **How to use:** Work **one phase (or single sub-task) per AI session**.
> Always read `AGENTS.md`, `docs/design.md`, and `docs/architecture.md` first.
> Respect each phase's **Out of scope** list. Verify every **Done when** check before moving on.

| Phase | Focus | Priority |
|---|---|---|
| **A** | Foundation, docs, Git LFS & unit tests | Now |
| **B** | 24/7 persistent world, accounts, ownership & save safety | Top gameplay priority |
| **C** | Vehicle polish, gas-station repairs, remove upgrades & co-op truck actions | Before Playtest Gate 1 |
| **Gate 1** | **Old laptop 24/7 server + Tailscale playtest (3–4 friends)** | Mandatory gate |
| **D** | Terrain/road smoothing, 3D assets, night lighting, FPS (`40 → 60`), remaining content/UI | After Gate 1 |
| **E** | Balancing, credits & friend release pipeline (**Gate 2**) | Release polish |
| **F** | Police overhaul (server-side, Q14 arrest/impound) | **Last** |

---

## Phase A: Foundation & Repo Hygiene

**Goal:** Lock in single-source-of-truth docs, agent rules, clean working tree, Git LFS, and basic unit tests without touching gameplay.

**Tasks**
- [x] Audit existing repo against `SaintLeonardaBauplan/02` (`docs/ARCHITECTURE_AUDIT.md`).
- [x] Finalize open questions (archived at `Documents/Saint Leonard/SaintLeonardaBauplan/06 - Open Questions.md`).
- [x] Create `AGENTS.md`, `CLAUDE.md`, `docs/design.md`, `docs/architecture.md`, `docs/roadmap.md`.
- [x] Resolve working-tree housekeeping with Simon:
  - Restored the 5 deleted files under `assets/textures/posters/`.
  - Moved `SaintLeonardaBauplan/` out of the repo to `Documents/Saint Leonard/SaintLeonardaBauplan` as an archive.
- [x] Install `git-lfs` (Simon Mac) and update `.gitattributes` with clean text/`binary` rules *(global `filter=lfs` deferred until Marco runs `git lfs install` on Windows, since `assets/` already has 330+ plain-Git binaries)*.
- [ ] Activate `filter=lfs` in `.gitattributes` in a coordinated PR once Marco runs `git lfs install` *(and decide `git add --renormalize` vs. `git lfs migrate`)*.
- [ ] Add lightweight **file logging** (`user://logs/`) or verify Godot log output path is documented for bug reports *(deferred to Phase B/E)*.
- [x] Add zero-addon lightweight unit test runner (`tools/run_unit_tests.gd`) with initial smoke tests passing green. *(Third-party `GUT` addon deferred for quota efficiency.)*
- [ ] *(Skipped / Deferred)* GitHub Actions workflow running `tools/check_scripts.gd` / unit tests on push.

**Done when**
- [x] `git status` is clean and understood.
- [x] `git-lfs` is installed on Simon's Mac and `.gitattributes` marks binaries cleanly *(activating `filter=lfs` waits for Marco's `git lfs install`)*.
- [x] `tools/run_unit_tests.gd` runs green locally.

**Out of scope:** gameplay edits, police, refactoring `game.gd` or `world_builder.gd`.

---

## Phase B: 24/7 Persistent World, Accounts & Ownership

**Goal:** Make the single persistent online world rock-solid: accounts, server-authoritative money/shops, ownership locks, exact spawns, and parked cars that stay where you left them even after logging out.

**Tasks**
- [x] Extract a modular save helper (`scripts/core/save_manager.gd`) implementing:
  - Split server profiles: `players/<safe_key>.json` (with fallback migration from legacy embedded `profiles` in `world_save.json`).
  - `"save_version"` integer (`3`) + migration chain (`v0/v1 → v2 → v3`).
  - **5 rotating backups** in `<slot_dir>/backups/`.
  - Atomic JSON writes *(autosave interval tuning & shutdown hooks already in place; full server world vehicle persistence comes in B2)*.
- [x] Update `DAY_MINUTES` in `scripts/core/game_state.gd` from `24.0` → **`40.0`** (Q15).
- [x] Persist **all vehicles as world objects** (`world_vehicles` in `world_save.json`) with `vehicle_id`, `owner_uid`/`owner_name`, `lock_mode` (`owner / friends / everyone`), exact `pos`/`rot`, `fuel`, `damage`, `paint`, `cargo`.
  - When an owner logs out, **the vehicle stays parked where it was left** (rendered as a puppet on clients) and loads back on server restart.
- [x] Save & restore **exact player spawn** (`player_pos`, `player_rot_y` in `profile_dict()`, synced every 20s and on graceful leave, with safe ground check via `world.find_safe_spawn_transform`).
- [x] Generate persistent `player_uid` (stored in `user://profile.json`) so identity isn't tied solely to a typed display name.
- [x] Make **money, buy/sell, and player-to-player transfers server-validated** (`scripts/core/economy.gd`, `Net.request_buy`/`request_sell`/`request_give_money`, `/give <Name> <Betrag>`, `_save_profile` protects server wallet/inv outside `--mptest`; Butcher-only meat selling confirmed).
- [x] Enforce **`owner_id` access checks** (`scripts/core/ownership.gd`) on houses (closed door collider + front-door lock toggle) and vehicles (lock cycle at hood, `Privatbesitz` blocking on remote & parked trucks).
- [x] Simplify entry UX toward **one online world** (`MainMenu` primary action `"Online-Welt beitreten"`, local/save-slot clutter removed; `--localserver` kept for dev).
- [x] Implement **Q14 death & pass-out penalties** (death: drops carried items, loses 10% cash via `Economy.death_cash_loss`, respawns at house/village; pass-out: ~2.5 real min, 25 s in debug).
- [x] Add friendly-fire toggle on server (`server.cfg` `friendly_fire = true` / `--no-ff`, layer-32 bullet-only player hitbox → ragdoll knockdown).
- [x] Add unit tests in `tools/run_unit_tests.gd`: SaveManager, `world_vehicles` migration, `DAY_MINUTES`/`SAVE_SCHEMA`, `Ownership`, and `Economy` validation rules.
- [x] Run and pass `--selftest` and `--mptest` (57 checks). Bump `Net.VERSION` for RPC changes. (`Net.VERSION = "0.9"`, verified green.)

**Done when**
- [ ] Player A parks a pickup on a hill, logs out; Player B logs in and sees the pickup in the exact same spot (and cannot steal it if locked).
- [ ] Restarting the dedicated server restores world time, parked cars, cargo, houses, placed stills/furniture, and each player's own money/position.
- [ ] A modified client cannot buy items without enough money.
- [ ] All `tools/run_unit_tests.gd` tests, `--selftest`, and `--mptest` pass with 0 errors.

**Out of scope:** terrain carving, gas-station repair UX, police, new 3D models.

---

## Phase C: Vehicle Polish, Gas-Station Repairs & Co-op Actions

**Goal:** Align vehicles with finalized decisions (no upgrades, repairs at 2 gas stations) and finish key co-op driving/hunting interactions.

**Tasks**
- [x] **Remove truck upgrading/garage feature** cleanly (`UPGRADES := {}`, `Menus.garage` removed, Motorschaden/shop hints updated).
- [x] Verify **both gas stations** exist and sell fuel + snacks + limited cigs/alcohol (`Tankstelle` + `TankstelleShell` in `landmarks.gd`).
- [x] Add modular **gas-station vehicle repair** (`scripts/vehicles/repair_logic.gd` + repair bay at both gas stations, server-validated `Net.request_repair`) + portable **`repair_kit`** item (`gas` & `bauhaus`, `-50%` damage).
- [x] Add **slope park brake** so parked pickups/ATVs never roll downhill (`Vehicle.parking_brake` in `scripts/vehicles/vehicle.gd`, already active).
- [x] Add **roadkill** (speed-based damage + carcass impulse, `Vehicle` → `Animal.hit_by_vehicle`, already active).
- [x] Enable **shooting from any vehicle seat** (#7) — weapon slots/reload/hand processing while seated, raycast excludes `seat_truck`.
- [x] Enable **carrying unconscious friends & loading them into the pickup bed** (#13) — `[G]` pickup/load, `[F]` drop, server-relayed `carry_friend_cmd`.
- [x] Confirm **first-person on foot / third-person while driving** camera behavior.
- [ ] Check multiplayer sync of cargo & carcasses on moving pickups (Host/Client) during **Playtest Gate 1**.

**Done when**
- [ ] Parked pickup/ATV holds firmly on a steep slope.
- [ ] Damaging a truck and repairing it at either gas station deducts cash (server-side) and restores health/handling.
- [ ] No upgrade/garage UI remains.
- [ ] Passengers can shoot from seats and load a passed-out friend into the truck bed.

**Out of scope:** rewriting `VehicleBody3D` to raycast, police, new map bake.

---

## 🎯 Playtest Gate 1: Old Laptop Server + Tailscale

**Stop adding features.** Set up the dedicated headless server on Simon's old laptop and play with 3–4 friends over **Tailscale** (`100.x.x.x`, UDP `24680`).

- [x] Document/verify firewall rule for UDP `24680` and Tailscale IP connection. (See `docs/SERVER_HOSTING.md`, Tailscale IP `100.71.68.88`.)
- [ ] Run a multi-evening session: hunt → load carcass → sell at Butcher → refuel/repair at gas station → park trucks & log off/on → restart server.
- [ ] Capture **`F3` FPS / profiler numbers** on each player's laptop and the server laptop.
- [ ] Write findings in `docs/playtests/01.md`. Fix the top 3 bugs/desyncs before Phase D.

---

## Phase D: World Polish, Assets, Lighting & FPS Optimization

**Goal:** Bundle the single remaining world bake, replace key placeholders, fix night lighting, hit 60 FPS, and finish deferred gameplay/UI depth.

**Tasks**
- [ ] **Single bundled world bake** (`world_builder.gd` + bump `BUILD_VERSION` once):
  - Road smoothing & terrain carving + agricultural fields/farmland.
  - Optional Villach map expansion (#17) merged *before* baking.
  - Investigate riverbeds/bridges approach (`docs/COUSIN_BACKLOG.md` #2).
- [x] **FPS Optimization (`40 → 60 FPS` — pass 1, #29):** overlay distance/shadow culling (`_apply_overlay_culling`), `Sfx.prewarm()`, throttled interaction prompt (~12 Hz), cached cannon laser exclude RIDs, skip hidden `big_map` updates, tightened `directional_shadow_max_distance` (`120 m` / `180 m`). *(Re-check `F3` FPS with friends during Gate 1.)*
- [ ] **3D Assets (#10):** drop in `caravan_big.glb` (replacing placeholder at `300.3, 1536.3`), Bazooka/Cannon `.glb`, casino assets; track every external asset's license (source, license, author, credit needed).
- [x] **Night lighting (`COUSIN_BACKLOG.md` #5):** expanded village street lamps (`6 → 12` along main road, shadow-free & distance-faded), gas station canopy/shop lights, house door & window lights.
- [x] **Snus (#30):** consumable sold at supermarket & gas station (`15` per tin, `120 s` steady hand + `+30` stamina, no coughing, 3+ stack dizziness).
- [x] **Important NPC €1,000 penalty (#25):** bullet-only layer-32 hitbox on named NPCs (Hubert, Wirtin Bibi, Tschauli, etc.), server-validated `Net.report_npc_penalty` + heat increase.
- [x] **Moonshine tarp toggle (#24):** tailgate toggle for `truck.tarp_on` (persisted in `GameState.truck["tarp"]`, restored on load & vehicle switch). *(10-l vat polish remains if desired.)*
- [ ] **Gameplay depth (remaining):** weapon progression (#20).
- [x] **Realistic distant gunshot/explosion audio (#26):** speed-of-sound propagation delay, distance low-pass cutoff, double valley echo, spatialized bazooka blasts (`scripts/audio/distant_audio.gd`, `sfx.gd`, `game.gd`).
- [x] **Real mono MP3 sound pack (29 clips, ~328 KB):** weapons, cannon, explosions, distant echo, surface-aware footsteps (`grass`, `asphalt`, `wood`, `dirt`), cough, gulp, burp, thump, car door, repair clank, police siren (`assets/audio/{weapons,player,vehicles}/`, raw pack archived outside repo). *(Still synthesized: horn, reload, campfire, rain, deer call.)*
- [x] **Spawn-under-car fix:** save safe beside-the-door exit position when quitting in a vehicle + overlap safety check on spawn (`scripts/game.gd`).
- [x] **In-game "Fehler melden" + "Ordner öffnen" (#19):** cross-platform `scripts/core/bug_reporter.gd` writes `user://bug_reports.md` with version/mode/player/pos/FPS metadata (removed hardcoded Mac path), plus pause-menu `"Ordner öffnen"` button.
- [x] **HUD buff indicator:** active `Snus` / `Kippe` countdown pill next to BAC indicator.
- [x] **Server `--quit_after` save summary fix (#27):** updated `debug_tools.gd` to read split `world_save.json` + `players/*.json` via `SaveManager`.
- [ ] **UI/UX polish (#16).**
- [ ] *(Backlog / optional)* True `PhysicalBone3D` ragdoll once animal rigs have scale `1.0` applied (`COUSIN_BACKLOG.md` #1).
- [ ] *(Backlog / optional)* Proximity voice chat attenuation + toggleable group channel switch.

**Done when**
- [ ] `world_baked.scn` bakes cleanly once with smooth roads and fields.
- [ ] Consistent ~60 FPS on target laptops during forest driving with 3–4 players.
- [ ] Missing key placeholders replaced and night lighting looks clean.

**Out of scope:** police (Phase F).

---

## Phase E: Balancing & Release Polish (Playtest Gate 2)

**Goal:** Tune the economy, verify stability across long server uptime, and streamline friend updates.

**Tasks**
- [ ] Economy balancing pass documented in `docs/balancing.md` (carcass payout vs. ammo, fuel, repair costs, casino odds, house prices).
- [ ] Credits / asset license summary screen or doc.
- [ ] "Open log folder" helper for easy friend bug reports.
- [ ] Streamline Windows/macOS/Linux friend builds (`tools/build_release.ps1` / optional itch.io restricted page).
- [ ] **Playtest Gate 2:** full group session covering hunting, moonshine, housing, casino, repairs, and persistence; record findings in `docs/playtests/02.md`.

**Done when**
- [ ] A friend can download, connect via Tailscale, and play with zero dev hand-holding.
- [ ] Server runs stably over multiple days with clean automatic backups.

---

## Phase F: Police Overhaul (Built Last)

**Goal:** Rebuild and unpause police server-side after all other game systems are fun and stable.

> **Before starting:** Reconcile `docs/POLIZEI_ARCHITECTURE_CONCEPT.md`, `docs/POLIZEI_SUMMARY.md`, and `feature/police-overhaul` into `docs/design.md` §5.8.

**Tasks**
- [ ] Move police spawning, patrols (road tiers 1–2 only), checkpoints, suspicion scoring, and chases **server-side** (fixes #6 & #23).
- [ ] Implement breathalyzer/cargo stop dialogue: talk, bribe, or flee.
- [ ] Enforce **Q14 arrest penalties**: scaled fine, illegal cargo confiscated, **vehicle impounded** (pay to recover in city), respawn outside police station.
- [ ] Ensure police **chase onto tier 3 dirt roads** (can lose line of sight) and **never enter tier 4 mountain trails**.
- [ ] Unit tests for BAC math, suspicion scoring, and penalty application.
- [ ] Re-enable `PoliceManager.ENABLED = true` and verify with `--mptest` + group playtest.

**Done when**
- [ ] Sober/clean players pass checkpoints safely.
- [ ] Drunk/illegal-cargo runs feel tense and funny across 3–4 players with zero desync.
- [ ] Impound recovery, fines, and dirt-road escapes work reliably on the dedicated server.
