# Polizei-Architektur-Konzept (GTA-III-Modell) — Blueprint für P2-M7

**Status:** Gespeicherte Ziel-Architektur für den späteren Neu-/Wiedereinbau der Polizei in **P2-M7** (Issues `#23`, `#6`).
**Verknüpfte Spielregeln & Balancing:** Siehe [POLIZEI_SUMMARY.md](POLIZEI_SUMMARY.md) (Strafen, Kontrollpunkte, Moonshine, Kärnten-Flavor).

---

## Referenz-Konzept: Wie GTA III die Polizei aufbaut

GTA III's police are not one "AI brain." They're a few separate systems working together:

- a **wanted meter** that turns your crimes into a number
- a **dispatcher** that spawns police near you based on that number
- **cop pedestrians and cop cars**, each running a simple state machine

Most of the class and function names below come from **re3**, the community's reverse-engineered rebuild of the GTA III code (Take-Two had it taken down in 2021). Treat the exact numbers as approximate, since they're from memory and differ a little between builds and between III and Vice City.

### 1. The wanted system (`CWanted`)

Every player ped has a `CWanted` object. Its main fields are:

- `m_nChaos`: hidden "chaos points." This is the real wanted value.
- `m_nWantedLevel`: the 0–6 stars, worked out from chaos.
- Limits that each level sets: `m_MaxCops` (cops on foot in pursuit), `m_MaxCopCars`, `m_RoadBlockDensity`, and the `m_bSwat` / `m_bFbi` / `m_bArmy` flags.
- `m_pCops[10]`: pointers to the cops currently chasing you.
- `m_CrimesBeingQd[16]`: a queue of crimes waiting to be reported.

**Crimes add chaos.** A crime is an enum value: `CRIME_POSSESSION_GUN`, `HIT_PED`, `HIT_COP`, `SHOOT_PED`, `SHOOT_COP`, `STEAL_CAR`, `RUNOVER_PED`, `RUNOVER_COP`, `SHOOT_HELI`, `PED_BURNED`, `COP_BURNED`, `VEHICLE_BURNED`, `DESTROYED_CESSNA`, and a few others that are defined but hardly ever used, like speeding. `ReportCrime()` maps each type to a fixed chaos value. Small offenses like punching someone add a handful of points. Shooting or running over a cop adds roughly 80. Shooting down the police helicopter adds hundreds.

**Chaos becomes stars.** `UpdateWantedLevel()` compares chaos against fixed thresholds. In III they were roughly 40, 200, 570, 1220, 2420 and 4820 for stars 1 to 6. Each band is basically one row in a table. Crossing a threshold sets the star count and that row's limits: how many cops and cars may chase you, how often roadblocks appear, and whether SWAT, FBI or army units can be picked. This is the key design idea. **The stars don't change the AI's intelligence. They change the numbers fed into the spawners.**

### 2. Perception: how cops "notice" crimes

Cops don't actually see anything. Perception is faked with cheap distance checks plus a delay:

1. Things that happen in the world, like a ped getting hit or a car catching fire, go into `CEventList`.
2. `CEventList::ReportCrimeForEvent()` turns an event into a crime and calls `CWanted::WorkOutPolicePresence(playerPos, ~14 units)`. That function just counts living cops on foot and occupied cop cars inside that radius.
3. **If police are nearby**, the crime is registered right away and you get at least 1 star (`SetWantedLevelNoDrop(1)`).
4. **If not**, the crime goes into the queue. `UpdateCrimesQ()` reports it after a short delay of about half a second and drops queue entries after about 10 seconds. The queue also stops the same crime against the same victim from being counted over and over. Each entry stores the crime type plus an ID, so hitting one ped ten times in a row doesn't stack chaos.

Street cops also run `CCopPed::ScanForCrimes()` while patrolling. It does extra checks, for example whether you're nearby in a car with its alarm going off, or in a police car.

### 3. Calming down

`CWanted::Update()` runs on a timer, about once per second, not every frame. **Only at 0–1 stars** does chaos drain on its own, by 1 point per tick, and only while `WorkOutPolicePresence` finds no cops within about 18 units. From 2 stars up, nothing decays naturally. The level only drops through outside events:

- a Pay 'n' Spray (garage logic)
- police bribe pickups
- getting busted or wasted (`CWanted::Reset` and clearing the crime queue)
- mission scripts using opcodes like `CLEAR_WANTED_LEVEL`, `ALTER_WANTED_LEVEL`, set-max-wanted-level, and "police ignore player" (`m_bIgnoredByCops`)

### 4. Dispatch: spawning police around you

GTA III never keeps a real police force simulated across the city. It spawns police in a ring around the player, just out of view, and deletes them once they're far away and unseen. Three systems do this:

- **Cop cars (`CCarCtrl::GenerateRandomCars`)**: When the generator spawns a car on a path node near you, it checks whether you're wanted and whether `NumLawEnforcerCars` is below your level's limit. If so, it spawns a police vehicle. `ChoosePoliceCarModel()` picks the type from the flags: a normal cruiser, an Enforcer (SWAT, 4★), an FBI car (5★), or army Barracks/Rhino (6★). The car is filled with suitable `CCopPed` occupants.
- **Roadblocks (`CRoadBlocks::GenerateRoadBlocks`)**: Starting at 3★, the game checks a list of roadblock spots baked into the path network. Spots that fall in a distance band ahead of you get a random roll weighted by `m_RoadBlockDensity`. A hit places parked cop cars across the road with armed cops beside them.
- **Helicopter (`CHeli`)**: From around 3★ a police helicopter spawns. It hovers near you, fires at you on a timer with a line-of-sight check, and shines a searchlight at night. Higher stars can bring more pressure from the air.

Deleting cars that are far away and off-screen (`RemoveDistantCars`) is the other half of this. It's why escaping works the way it does. You don't really lose specific cops. You outrun the spawn ring, and new cops keep appearing around you as long as the limits allow.

### 5. Cop cars: autopilot "missions"

AI vehicles carry a `CAutoPilot` with a mission enum. Cop cars mostly use:

- `MISSION_RAMPLAYER_FARAWAY` / `MISSION_BLOCKPLAYER_FARAWAY`: route toward you along the road-node graph.
- `..._CLOSE` versions: once in range, drop the road graph and steer straight at you (or ahead of you) to ram or block.

The game switches between these by distance. When a cop car gets close and stops, especially if you're on foot, the cops get out and continue as `CCopPed`s.

### 6. Cop peds (`CCopPed`): a state machine

`CCopPed` inherits from `CPed`. It adds a cop type (street cop, SWAT, FBI or army, each with a fixed weapon) and pursuit flags. Every frame, `ProcessControl()` calls `CopAI()`, which branches on your star level:

```text
CopAI():
  if wanted == 0 → patrol/wander, ScanForCrimes()
  else:
    if not in pursuit and pursuit slot free → SetPursuit()
       (adds itself to CWanted::m_pCops[]; if slots full, it doesn't join)
    if wanted == 1 → chase; when close, try to ARREST
    if wanted >= 2 → objective = KILL_CHAR_ON_FOOT/ANY_MEANS:
                     approach to weapon range, shoot
    if player in a slow/stopped car & cop adjacent
                   → drag player out → arrest
```

It runs on the same objective/state framework that every ped uses: `SetObjective()`, `m_nPedState`, and states like pursue, attack and arrest. When an arrest succeeds, your ped enters an arrested state, and `CGameLogic` handles the "Busted" sequence: you lose your weapons, pay a fee and respawn at a police station.

### Core principles in short

1. **One number drives everything.** Chaos points are grouped into stars, and each star is a row of limits. That makes escalation predictable and easy to tune.
2. **Spawn around the player.** Police exist only where you can see them, which was necessary given PS2 memory and streaming limits.
3. **Fake perception.** Radius checks, occasional line-of-sight tests and short delays instead of real vision.
4. **Reuse shared systems.** Cops are ordinary peds with objectives, and cop cars are ordinary AI cars with an aggressive autopilot mission. Little code is unique to police.
5. **Timers and budgets.** Checks run every so many milliseconds, and hard caps on cops and cars keep the CPU cost fixed.
6. **Scripts can override everything.** Missions can lock, cap or clear the wanted level whenever they need to.

---

## Übertragung auf Saint Leonard (P2-M7 Bauplan)

| GTA-III-Baustein | Saint-Leonard-Umsetzung (`scripts/police/`) |
|---|---|
| **`CWanted` (`chaos` -> `wanted_level` Tabelle)** | Pro Spieler ein `WantedState` (auf dem Server verwaltet für `#6`): Vergehen (Temposünde, Alkohol, Moonshine, Schuss nahe Dorf/Streife, Kesselexplosion, Polizist getroffen/getötet, Flucht) addieren `chaos` -> feste Stufen-Tabelle legt `max_cop_cars`, `max_cops_on_foot`, `roadblock_density` und Eskalationsstufe (Streife -> Cobra/Spezialeinheit) fest. |
| **`CEventList` + `CrimeQueue` (Deduplizierung + Fake-Perception)** | Welt-Events melden Vergehen mit `(crime_type, target_id)`. Schneller Radius-Check (`work_out_police_presence()`): Streife im Nahbereich -> sofort melden; sonst kurze Warteschlange mit Deduplizierung (z. B. Dauerfeuer oder mehrfaches Anrempeln stapelt kein endloses Chaos). |
| **Abklingen (`Update()` 1×/Sek.)** | Timer-basiert (nicht pro Frame): Auf niedrigen Stufen langsamer Abbau wenn keine Polizei im Umkreis ist; höhere Stufen nur über Schlaf/Tageswechsel, Fahrzeugwechsel, Garage/Bestechung, Verhaftung/Tod oder Mission-Overrides (`clear_wanted`, `ignored_by_cops`). |
| **Ring-Dispatcher + Despawn (`GenerateRandomCars` / `RemoveDistantCars`)** | Streifenwagen spawnen auf Straßenknoten (`TIER_MAIN` / `TIER_VILLAGE`) in einem Ring außerhalb der Sichtweite rund um Spieler — streng gedeckelt durch `max_cop_cars` — und despawnen sauber außerhalb der Distanz. Kontrollpunkte / Straßensperren aus vorgegebenen `CHECKPOINT_SPOTS` im Voraus-Band. |
| **`PoliceCar` Autopilot (`FARAWAY` / `CLOSE`)** | Klare Trennung: `FARAWAY` folgt sauberem Straßen-Graphen (`A*` mit Wegpunktabstand `>= 15 m`), `CLOSE` verlässt den Graphen und steuert direkt zum Abfangen/Blockieren. Bei Stillstand/Nähe zum Spieler zu Fuß steigen die Polizisten aus. |
| **`CopPed` State-Machine + Slot-Cap** | Einfache Zustandsmaschine (`PATROL`, `PURSUE_ARREST`, `COMBAT`, `DRAG_OUT`), gekoppelt an freie Pursuit-Slots im `WantedState`, damit nie unkontrolliert viele Polizisten gleichzeitig angreifen. |
| **Server-Authority (`#6`)** | `WantedState`, `Dispatcher` und `PoliceCar`/`CopPed`-Zustände laufen auf dem Server; Clients senden Events/Positionen und erhalten kompakte Sync-Updates. |
