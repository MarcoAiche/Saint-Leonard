# Saint Leonard: Architecture Audit (Existing Repo vs. Bauplan)

> **Date:** 2026-12-22
> **Purpose:** Answers `/Users/s.h./Documents/Saint Leonard/SaintLeonardaBauplan/06 - Open Questions.md` Q3 (archived outside repo) — analyse the existing `MarcoAiche/Saint-Leonard` repo against `02 - Technical Architecture.md` and define a safe, quota-friendly migration plan.

---

## 1. Executive Verdict: **Keep & Upgrade Existing Repo** (Do NOT Start Over)

A clean-slate rebuild (Bauplan M0–M13) would throw away **33,387 lines of working, statically typed GDScript** on the exact engine/physics foundation recommended by the Bauplan (**Godot 4.7.2 + Jolt Physics**) and burn huge amounts of AI quota (the team's main bottleneck) just recreating features that already run today.

Instead, we **keep the working game**, adopt the Bauplan's **highest-value engineering rails** (`AGENTS.md`, single-source-of-truth docs, Git LFS, server-authoritative persistence, unit tests, playtest gates), and harden the specific weaknesses below in small, safe phases.

---

## 2. Baseline Repo Metrics

| Metric | Value | Notes |
|---|---|---|
| Total GDScript | **33,387 LOC** | Statically typed Godot 4 GDScript |
| `.git` history size | **314 MB** | No Git LFS configured yet |
| `assets/` size | **170 MB** | Binaries committed directly in Git |
| `data/` size | **552 MB** | `riegersdorf.json` (44 MB, tracked), `riegersdorf_full_backup.json` (58 MB, ignored), `world_baked.scn` (450 MB, ignored) |
| `scripts/` / `scenes/` | **1.6 MB** / **60 KB** | Clean, code-driven scenes (`main.tscn` is tiny) |
| Renderer | `mobile` | Set intentionally for laptop FPS (`features` lists `Forward Plus`) |
| Physics | `Jolt Physics` | Already enabled with physics interpolation |

**Largest scripts (god-script risk for AI edits):**
1. `scripts/world/world_builder.gd` — **3,083 LOC**
2. `scripts/game.gd` — **3,064 LOC**
3. `scripts/casino/monte_carlo_roulette.gd` — **1,666 LOC**
4. `scripts/ui/hud.gd` — **1,441 LOC**
5. `scripts/world/landmarks.gd` — **1,395 LOC**
6. `scripts/ui/pause_menu.gd` — **1,260 LOC**
7. `scripts/casino/casino.gd` — **1,260 LOC**
8. `scripts/casino/book_of_ra.gd` — **1,075 LOC**

---

## 3. Gap Analysis (Existing Repo vs. Bauplan `02`)

| Area | Status | Reality in Existing Repo | Action |
|---|---|---|---|
| Engine, language, physics | **Ahead** | Godot 4.7.2 + Jolt Physics + typed GDScript | Keep as-is |
| Dedicated server & voice | **Ahead** | `--headless --server` (`net.gd`), UDP `24680`, `voice.gd`, Pi systemd unit | Keep; run on old laptop + Tailscale |
| Automated smoke & unit tests | **Ahead** | `--selftest`, `tools/check_scripts.gd`, 57-check `--mptest`, plus lightweight `tools/run_unit_tests.gd` (zero addons) | Keep & run before every push |
| `AGENTS.md` & unified docs | **Done (Step 1)** | Was missing; had scattered overlapping docs | Created `AGENTS.md`, `CLAUDE.md`, `docs/design.md`, `docs/architecture.md`, `docs/roadmap.md` |
| **Git LFS** | **Prepared (pending Marco sync)** | `git-lfs` installed on Simon's Mac; `.gitattributes` uses plain `binary` for now because `assets/` already has 330+ plain-Git binaries | Activate `filter=lfs` in a coordinated PR once Marco runs `git lfs install` on Windows |
| **24/7 persistence & authority** | **Partial / Gap** | Clients push `profile_dict()` on disconnect; no clean persistent server-side parked-car registry; single/MP split still exists in menus | High priority **Phase B**: split `world.json` vs `players/<uid>.json`, server-validate money/shops/ownership |
| **Save versioning & backups** | **Partial** | `SAVE_SCHEMA = 2` exists in `game_state.gd`; no formal migration chain or 5 rotating backups | Add in **Phase B** |
| **Day length (`Q15`)** | **Mismatch** | `DAY_MINUTES := 24.0` in `game_state.gd` | Update to `40.0` in **Phase B** |
| **Truck upgrades / repairs (`Q13`)** | **Mismatch** | Upgrade hooks still exist in `truck.gd` / `items.gd` / menus | Remove upgrading cleanly & add gas-station repairs in **Phase C** |
| **God-scripts (`game.gd`, `world_builder.gd`)** | **Risk** | 3k+ LOC each increases AI edit errors and merge conflicts | **Do NOT big-bang rewrite.** Extract new systems into own scripts; slim incrementally only when touching them |
| **Vehicles (`VehicleBody3D`)** | **Acceptable** | Uses `VehicleBody3D` (Bauplan prefers custom raycast) | Keep `VehicleBody3D` — add slope park brake & repairs. Revisit raycast only if Jolt physics genuinely fails |
| **Plugins (`netfox`, `Terrain3D`, `LimboAI`, etc.)** | **Not needed now** | Custom terrain, roads, AI, camera, and ENet already work | Do NOT install speculatively; using zero-addon `tools/run_unit_tests.gd` instead of `GUT` |
| **CI builds (GitHub Actions)** | **Deferred** | No `.github/workflows/` | Deferred for quota efficiency; local headless checks cover pre-push |
| **Laptop FPS** | **Needs profiling** | `COUSIN_BACKLOG.md` notes ~40 FPS lag | Measure with `F3` / profiler at Playtest Gate 1; apply visibility/frustum culling in Phase D |
| **Police AI** | **Paused** | `PoliceManager.ENABLED = false` on `main`; client-side | Keep paused until **Phase F** (last), then rebuild server-side |

---

## 4. Safe Migration Guardrails ("Do NOT Do")

1. **Do NOT rewrite `world_builder.gd`, `vehicle.gd`, or `net.gd` from scratch.** Every working system we keep saves weeks of quota.
2. **Do NOT migrate to `features/` folders** just to match Bauplan `02` — it causes massive churn and merge conflicts with Marco for zero gameplay benefit.
3. **Do NOT add `netfox`, `Terrain3D`, `Road Generator`, `LimboAI`, or `Dialogue Manager`** unless a concrete problem requires them.
4. **Do NOT add EN localization** (`tr()` everywhere) — confirmed German-only.
5. **Do NOT rewrite Git history (`git lfs migrate`)** without agreeing with Marco first (everyone must re-clone after a history rewrite).

---

## 5. Phased Path Forward
See [roadmap.md](roadmap.md) for full tasks, checks, and out-of-scope lists:
1. **Phase A:** Foundation & Repo Hygiene (Git LFS, housekeeping, `GUT` unit tests, optional CI)
2. **Phase B:** 24/7 Persistent Server World, Accounts, Ownership & Save Safety
3. **Phase C:** Vehicle Polish (slope park brake, gas-station repairs, remove upgrades, roadkill, seat shooting, carry unconscious friends)
4. **Playtest Gate 1:** Old laptop server + Tailscale + 3–4 friends
5. **Phase D:** World/Terrain polish, missing 3D props, night lighting, FPS (`40 → 60`), remaining content/UI
6. **Phase E:** Playtest Gate 2, balancing & friend release pipeline
7. **Phase F:** Police Overhaul (server-side, last)
