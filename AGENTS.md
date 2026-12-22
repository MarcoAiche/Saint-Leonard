# AGENTS.md: Saint Leonard

> Every coding agent (Simon's and Marco's) MUST read this file before changing code.
> For Claude Code, `CLAUDE.md` imports this file via `@AGENTS.md`.

## Project Overview
**Saint Leonard** is a comedic co-op first-person sandbox (hunting, off-roading, moonshining, village life) set in a scaled Riegersdorf / St. Leonhard (Carinthia, Austria) map, built in **Godot 4.7.2** (standard, **Jolt Physics**, `renderer/rendering_method="mobile"` for laptop FPS) with **statically typed GDScript**.

- **Target multiplayer model:** Single **24/7 persistent online world** running headless (`--server`, ENet UDP `24680`) on Simon's old laptop; friends connect via **Tailscale** (`100.x.x.x`). Max ~10 players (3–4 for initial testing).
- **Language:** Player-facing UI and in-game text are **German only** (no mandatory EN translation layer right now). Code comments may be German or English.

**Read these before working (single source of truth):**
- `docs/design.md` — what the game is (features, rules, priorities)
- `docs/architecture.md` — how the repo is structured, multiplayer authority, save system, testing
- `docs/roadmap.md` — ordered phases (A–F), tasks, "Done when" checks, "Out of scope"
- `docs/ARCHITECTURE_AUDIT.md` — baseline metrics and gap analysis of the existing repo

---

## Hard Rules
1. **One task/phase at a time.** Only do what you were asked to do and respect the phase's **Out of scope** list. If docs contradict each other or are unclear, **stop and ask** instead of guessing.
2. **Server-authoritative multiplayer for all new/refactored state.**
   - Target architecture: the dedicated server owns world time, weather, animals, placed objects, houses, parked vehicles, wallets, shop validation, ownership (`owner_id`), and saving.
   - Clients send requests via `@rpc`; the server validates amounts, distances, cooldowns, and ownership, then applies and broadcasts.
   - Always handle **late join** (receiving current state) and **disconnects**.
   - Bump `Net.VERSION` whenever an RPC signature changes.
3. **Police stays paused until Phase F.** Do NOT edit `scripts/police/*` or set `PoliceManager.ENABLED = true` until the dedicated Police overhaul phase at the end.
4. **No new plugins/addons** without human approval. Never edit third-party files under `addons/`.
5. **Do NOT break saves.**
   - Saves are **JSON only** (never `.tres`/`.res` for saves — loading untrusted resources can execute code).
   - When changing saved data format, bump `SAVE_SCHEMA` / `save_version`, add a migration function, and verify old saves still load.
6. **Do NOT commit generated or secret files.**
   - Never commit `data/world_baked.scn`, `data/world_baked.scn.hash`, `data/raw/`, `.godot/`, or passwords/tokens/signing keys.
   - Bump `WorldBuilder.BUILD_VERSION` only when map/terrain generation changes.
7. **Keep player-facing text in German.**
8. **Stop growing god-scripts.** Do not dump new systems into `scripts/game.gd` (3,064 LOC) or `scripts/world/world_builder.gd` (3,083 LOC). Put new logic into focused modular scripts under `scripts/<feature>/` and wire only minimal calls into `game.gd`.
9. **Respect Git LFS readiness:** `git-lfs` is installed on Simon's Mac. Global `filter=lfs` rules in `.gitattributes` stay commented out until Marco runs `git lfs install` on Windows (avoid adding huge new binaries before that coordinated PR).
10. **Keep `main` runnable.** The project must open and pass `--selftest` with zero errors after every change.

---

## Code Style & Godot 4 Conventions
- Statically typed GDScript everywhere (`var speed: float = 5.0`, `func get_price(id: String) -> int:`).
- `snake_case` for files, functions, and variables. `PascalCase` for `class_name` and node names. `UPPER_SNAKE` for constants.
- Use `@export` for tunable gameplay values; keep prices, payouts, and key timings centralized (`scripts/core/items.gd` or data files) rather than scattered magic numbers.
- **Godot 4 syntax only** (never `KinematicBody`, `yield`, `export var`, `onready var` without `@`).
- Avoid fragile `get_node("../../..")` chains; use `@export`, `%UniqueName`, or groups.
- **Vehicles:** Do NOT freeze remote `VehicleBody3D` puppet nodes — Godot produces `NaN` wheel transforms. Use `Vehicle.puppet` + `puppet_to`.
- Note: **Truck upgrading/garage is removed** — do not add new upgrade slots or garage UI. Repairs go at the 2 gas stations (+ optional portable repair kit).
- After adding a new `class_name`, run `<godot> --headless --path . --import` once.

---

## Testing & Verification (Mandatory Before Push)
Let `<godot>` be your local Godot **4.7.2** executable (macOS: `/Applications/Godot.app/Contents/MacOS/Godot`, Windows: `Godot_v4.7.2-stable_win64_console.exe`).

- **Headless self-test (before every push):**
  `<godot> --headless --path . -- --selftest`
  Must finish with `SELBSTTEST FERTIG` and zero `ERROR` lines.
- **Script syntax check:**
  `<godot> --headless --path . --script tools/check_scripts.gd`
- **Multiplayer test (required before pushing network changes):**
  1. Ensure no leftover server holds UDP port `24680`.
  2. Start server: `<godot> --headless --path . -- --server --mptest --quit_after=320`
  3. Wait ~8 s, then start both clients together:
     - `<godot> --headless --path . -- --join=127.0.0.1 --name=Anna --mptest=a`
     - `<godot> --headless --path . -- --join=127.0.0.1 --name=Bert --mptest=b`
  4. Both must finish with `0 Fehler`.
- **Manual local multiplayer:** Run `tools/start_server.sh` (Mac/Linux) or `tools/start_server.bat` (Windows), then launch 2 game windows joining `127.0.0.1` with different names.
- **Lightweight unit tests (zero-addon):**
  `<godot> --headless --path . --script tools/run_unit_tests.gd`
  Must exit `0` with `0 failed` and zero `ERROR` lines (covers save/load, migrations, economy validation).
- **Reporting:** Always report what passed, what failed, and exact steps/keys for the human to test manually.

---

## Git & Co-Dev Sync (Simon & Marco)
1. **Sync before starting:** `git fetch && git status && git pull --rebase`
2. **Feature branches only:** Create `feature/<name>` or `fix/<name>`. Open a PR and merge into `main` once checks pass. Never push parallel edits directly to `main`, never force-push `main`, never use `--no-verify`.
3. **Live task claiming via GitHub Issues:**
   - Run `gh issue list` before picking a task.
   - Claim immediately: `gh issue edit <nr> --add-assignee <user> --add-label in-progress`
   - Close when merged (`Closes #<nr>`).
4. **File ownership (avoid conflicts):** Never edit `scenes/main.tscn`, `scripts/game.gd`, `scripts/world/world_builder.gd`, or the same `.gd` file in parallel with the other developer without claiming first.
5. **Atomic, explicit commits:** Always inspect `git status` and `git diff` first. Stage explicit paths (`git add <file>`, never `git add .` / `-A`). Commit format: `type(scope): summary` (e.g., `feat(vehicle): add slope park brake`, `fix(save): rotate 5 backups`).
6. **Keep docs accurate:** When finishing a task or changing a system, tick boxes in `docs/roadmap.md` and update `docs/architecture.md` (plus `docs/decisions/NNN-title.md` for major architectural choices).
