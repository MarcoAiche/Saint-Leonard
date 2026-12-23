# Saint Leonard: Game Design Brief (Unified)

> **Working title:** Saint Leonard
> **Genre:** Semi-realistic, comedic co-op sandbox (hunting, off-roading, moonshining, village life)
> **Engine:** Godot 4.7.2 (Windows / macOS / Linux + Linux headless server)
> **Players:** Single **24/7 persistent online world**, max **~10 players** (3–4 for initial testing)
> **Connection:** Tailscale virtual LAN (`100.x.x.x`), UDP port `24680`
> **Language:** **German only** (Carinthian humour & dialect)
> **Single source of truth:** If older notes (`Main Idea`, `SaintLeonardaBauplan/01`, `ZUSAMMENFASSUNG.md`) disagree with this file, **this file wins.**

**Status tags:**
- **[Built]** — exists in the current repo (`main`)
- **[Next/MVP]** — prioritized in Phases B–C / Playtest Gate 1
- **[Later]** — planned after Playtest Gate 1 (Phases D–E)
- **[Paused/Last]** — intentionally paused until Phase F
- **[Removed]** — cut from design (do not re-add)

Technical details live in [architecture.md](architecture.md). Build order lives in [roadmap.md](roadmap.md).

---

## 1. High Concept

You and your friends live in a scaled Carinthian mountain village (Riegersdorf / St. Leonhard → Villach). You hunt deer and wild boar, earn cash at the butcher, drive beat-up 4x4s, secretly brew moonshine in the woods, hang out at the Gasthaus and Feuerwehrhaus, and (once police are rebuilt last) dodge checkpoints when you've had one too many.

**Identity:**
- Authentic **Austrian / Carinthian backwoods** humour and setting: real place names chosen by Simon (private friends build; if ever made public, swap sensitive business names via data/config).
- **Route choice** (planned full tension once police return in Phase F): fast asphalt (police risk) vs. slow, bumpy dirt roads (rough on vehicles, no patrol).
- **Co-op chaos:** passenger-only GPS, carrying passed-out friends into the pickup bed, winching stuck trucks out of the mud, gambling with in-game cash.

---

## 2. Core Gameplay Loop

1. **Prep:** buy ammo, fuel, food, cigarettes, and alcohol; repair your vehicle at a gas station if needed.
2. **Choose a route:** asphalt (fast; police risk once Phase F lands) or dirt/forest trails (slow, rougher on the truck).
3. **Hunt, brew, haul:** track and shoot wildlife, tend hidden moonshine stills in the woods, load carcasses/cargo into the pickup bed or trailer.
4. **Sell:** **Butcher only** for meat/carcasses (no Gasthaus meat fallback). Moonshine to the Gasthaus / orders.
5. **Invest:** better weapons, housing/plots, furniture, additional vehicles, casino fun — then head into harder zones.

---

## 3. World & Map

- Scaled real-world **OpenStreetMap + elevation** map around Riegersdorf / St. Leonhard (with Villach expansion planned/optional), built by `tools/build_world_data.mjs` and `scripts/world/world_builder.gd`.
- **Target scale:** existing OSM map kept; `world_baked.scn` is generated locally (gitignored).
- **Key places:**
  - **Village (St. Leonhard / Korpitsch):** Gasthaus Pirtscher (enterable, bar, trophy wall) **[Built]**, Feuerwehrhaus Korpitsch (hangout, bar, casino) **[Built]**, 10 house plots **[Built]**, Camp Hub (Food Truck, Weapon Shack, RV spot, campfire, ATV) **[Built]**.
  - **2 Gas Stations** **[Next/MVP to verify/finish both]:** fuel, snacks, limited cigs/alcohol, **and vehicle repairs** (replaces the removed garage).
  - **The City (Villach direction):** Butcher (**only place to sell meat**), Gun Shop, Supermarket, Bauhaus, Dealership.
- **4-tier road system** (`WorldBuilder.road_info(pos)`):
  - Tier 1: main asphalt road (highest speed; future primary police patrol/checkpoint zone)
  - Tier 2: village/local asphalt roads (occasional patrol once Phase F lands)
  - Tier 3: dirt/field/forest roads (bumpy, riskier for speed/damage, no police patrols)
  - Tier 4: steep mountain trails (slow, rough, never entered by police)
- **Day/night cycle:** **40 real minutes per game day** *(Q15 decision; update `DAY_MINUTES` from `24.0` → `40.0` in Phase B)*. Nights are dark so headlights/flashlights matter.
- **Weather:** clear, cloudy, fog, rain (wetness lowers grip) **[Built]**.

---

## 4. Persistent 24/7 World & Accounts

- **Single shared online world** running 24/7 headless on Simon's old laptop via **Tailscale** *(no singleplayer/multiplayer split and no local save-slot picker as target architecture)*.
- **Per-player account (`player_uid` / name):** stores money, inventory, outfit, wardrobe, exact last position/yaw (and seat), owned houses, and owned vehicles.
- **World state (stored separately on server):** time of day, weather, **all parked vehicles with their exact world position, rotation, fuel, damage, cargo, and `owner_id`**, houses, placed stills, furniture, chests, trophies, and placed cannons/props.
- **Live persistence rule:** if a player parks a truck somewhere and logs out, when a friend logs in later, **that truck is still exactly where it was left** (subject to its lock rule).
- **Ownership & access:** houses and vehicles are owned per player (`owner_id`) with lock settings (`owner only / friends / everyone`).
- **Time while nobody is online:** configurable; default keep world running gracefully or pause progression when 0 players online (confirm during Phase B implementation).

---

## 5. Systems

### 5.1 Player
- **First-person** on foot: walk, sprint, crouch, jump, stamina, health, interaction (`[F]`), carrying (`[G]`), phone (`[P]`), map (`[M]`), voice (`[B]`) **[Built]**.
- **Friendly fire:** **ON by default** (shooting a friend triggers knockdown/ragdoll rather than instant grief-kill), with a server toggle **[Next/MVP]**.
- **Ragdoll / knockdown:** hybrid `RigidBody3D` + bone-pose ragdoll active **[Built]**; true `PhysicalBone3D` tracked in backlog **[Later]**.
- **Penalties (Q14 defaults):**
  - **Death:** respawn at bed/house (or village spawn), drop carried items at death spot, lose **10% cash**.
  - **Passed out (excess alcohol):** wake up after **2–3 real minutes** where lying (or wherever friends carried you).
  - **Arrested (Phase F):** scaled fine, confiscate illegal cargo, vehicle impounded (pay to recover in city), respawn outside police station.

### 5.2 Hunting & Weapons
- **8 weapons** (rifle with 8x scope, pistol, assault rifle, shotgun, bazooka, etc.), binoculars, flashlight, recoil, reload, muzzle flash/hit FX **[Built]**.
- **Animals:** deer, wild boar, rabbit, fox, bear, legendary stag (+ mutant rabbit/bigfoot variants already in code), noise hearing, sight, fleeing/charging, bleeding, carcasses, gutting, trophy wall **[Built]**.
- **Still open:** roadkill physics **[Next/MVP]**, carrying unconscious friends into pickup **[Next/MVP]**, deeper animal/asset polish & distant audio **[Later]**.

### 5.3 Vehicles & Repairs
- **Driveable vehicles:** Mitsubishi L200 4x4 pickup, Green 4x4 ATV, towable trailer with cargo straps **[Built]**, dealership catalog **[Built]**.
- **Camera:** **First-person on foot, third-person while driving** **[Built / locked in]**.
- **Fuel, damage, mud, winch, horn, headlights, radio** **[Built]**.
- **Truck upgrading / Garage:** **[Removed]** — do not build or expand truck upgrade trees/garages.
- **Car repairs [Next/MVP]:** repair vehicles at **either of the 2 gas stations** (for cash), plus optional portable **repair kit** item for partial roadside fixes.
- **Slope park brake [Next/MVP]:** parked vehicles must not roll away on hills.
- **Shooting from any vehicle seat [Next/MVP]** (#7) and **loading unconscious friends into the truck bed [Next/MVP]** (#13).
- **Ownership & locking [Next/MVP]:** `owner_id` lock enforcement; parked vehicles persist in the server world when owners log out.

### 5.4 Consumables & Status Effects
- **Cigarettes** (steadier aim, coughing noise), **alcohol** (beer, schnapps, moonshine → BAC, wobble, driving delay, pass-out), **food/snacks** (health/stamina) **[Built]**.

### 5.5 Economy & Shops
| Shop / Location | Sells | Buys | Status |
|---|---|---|---|
| **Butcher** (City) | — | **Carcasses / meat (ONLY meat buyer)** | **[Built]** |
| **Gun Shop / Weapon Shack** | Rifles, ammo, binoculars, hunting gear | — | **[Built]** |
| **Supermarket** (City) | Food, drinks, alcohol, cigarettes, ingredients, casual clothes | — | **[Built]** |
| **Bauhaus** (City) | Still parts, stands, tools, jerrycan, work clothes, house plots/furniture | — | **[Built]** |
| **Dealership** | Vehicles (owned per player) | — | **[Built]** |
| **2 Gas Stations** | Fuel, snacks, limited cigs/alcohol, **car repairs** (and repair kit) | — | **[Built / Repairs Next]** |
| **Gasthaus Pirtscher** (Village) | Drinks | Moonshine (NO meat) | **[Built]** |

- Per-player wallets + ability to give money to friends; server validates all buy/sell transactions **[Next/MVP hardening]**.

### 5.6 Moonshining
- Stills built away from roads, brewing temperature minigame, overheating explosions with smoke column, smuggling to Gasthaus **[Built]**.
- Follow-up: 10-l vat, pickup tarp/smuggling polish (#24) **[Later]**.

### 5.7 Housing, Social & Casino
- **Housing:** 10 village plots, enterable houses with upper floor, built-in chest, furniture, bed (respawn point), trophies **[Built]**. Strict `owner_id` access enforcement **[Next/MVP]**.
- **Gasthaus & Feuerwehrhaus:** hangouts, bar, NPCs, trophy wall, **Book of Ra slots, Monte Carlo Roulette, Texas Hold'em Poker** (in-game currency ONLY, never real money) **[Built]**.
- **Phone & Navigation:** messages, missions, camera/photos, map/minimap, **passenger-only GPS** **[Built]**.
- **Missions & Story:** 3-chapter "Save the Gasthaus" arc + repeatable side jobs **[Built]**; additional NPCs Hubert & Bibi (#25) **[Later]**.
- **Voice Chat:** in-game voice (`scripts/net/voice.gd`). Target: **proximity voice + toggleable group channel** (group chat acceptable for now) **[Built / Polish Later]**.
- **Car Radio:** streams real radio stations / generated music / local files (`scripts/audio/radio.gd`). **No Spotify** (terms prohibit in-game streaming).

### 5.8 Police & Law **[Paused — Built Last in Phase F]**
- Currently **paused** on `main` (`PoliceManager.ENABLED = false`); partial WIP lives on branch `feature/police-overhaul`.
- Do NOT implement or re-enable police until Phases A–E and Playtest Gate 1 are complete.
- Final design will combine [POLIZEI_ARCHITECTURE_CONCEPT.md](POLIZEI_ARCHITECTURE_CONCEPT.md), [POLIZEI_SUMMARY.md](POLIZEI_SUMMARY.md), and the Q14 arrest/impound defaults, running server-side.
