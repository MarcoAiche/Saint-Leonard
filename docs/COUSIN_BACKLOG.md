# Cousin-Backlog (Technisch knifflige Themen)

Sammlung von komplexeren Engine-, Physik- und Sync-Themen für eine spätere gemeinsame Session.

---

## 1. Echtes `PhysicalBone3D`-Ragdoll (Tiere & Charakter)
- **Status:** Offen *(aktuell stabiler Fallback via `RigidBody3D` + `Skeleton3D` Bone-Pose-Dämpfung in `scripts/animals/carcass.gd` & `scripts/player/character_model.gd` aktiv)*.
- **Problem:** `deer.glb` (und ähnliche cm-Exporte) hat intern `AnimalArmature scale = [100, 100, 100]`, wodurch `PhysicalBone3D` unter Godot 4.7.2 + Jolt Physics beim Start von `physical_bones_start_simulation()` explodiert bzw. kollabiert.
- **Ziel:**
  - Sauberes Rig-/Scale-Apply (`1.0`, ohne cm-Export) inkl. erhaltener Animationen.
  - Stabiles `PhysicalBone3D`-Ragdoll mit passenden Joint-Limits und Dämpfung.
  - Sauberer `Carcass`-Root-Sync für Aufheben (`[G]`) und Verladen (`BED_SLOTS`).

---

## 2. Echte ausgegrabene Flussbetten (1,5–2 m Graben) mit flachen Brücken (`world_builder.gd`)
- **Status:** Offen *(aktuell flaches Wasser ohne Terrain-Graben aktiv; Wasser-Clipping unter Brücken rein visuell über Y-Absenkung/Offset gelöst)*.
- **Problem:** Durch das grobe 5-m-Terrain-Gitter (`step = 5.0`) kippt die `HeightMapShape3D`-Kollision beim Fluss-Carving bis zu 5 m vor der Brückenkante in den Graben ab. Da normale Straßen keinen eigenen Physics-Collider haben, sinken Fahrzeuge vor der Brücke durch den Asphalt hindurch; zusätzlich entstand Z-Fighting zwischen Zufahrtsstraße und Brücken-Deck.
- **Ziel:** Saubere Lösung mit lokal feinerer Graben-Geometrie oder automatischer Trimesh-Kollision für Zufahrtsstraßen vor/hinter Brücken ohne Z-Fighting.

---

## 3. Platzhalter / Beobachten (für P2-M6)
- **Multiplayer-Physik-Sync für Ladung & Kadaver auf fahrendem Pickup (Host/Client):** Position/Rotation von Ragdoll-Kadavern und Fässern auf der Ladefläche bei Bewegung über Netz sauber abgleichen.
- **Tiefere Engine-/Shader-/Terrain-Optimierung (`40 -> 60 FPS`):** Spiel laggt aktuell spürbar (prüfen ob nur im Godot-Editor/Dev-Modus oder auch im Export-Build; `F3` / Profiler auswerten).

---

## 4. Persistente Single-Server-Welt (kein Single-/Multiplayer-Split, keine Spielstand-Slots)
- **Idee / Ziel:** Da das Spiel nur für die eigene Freundesgruppe gedacht ist, entfallen Singleplayer-/Multiplayer-Auswahl, manuelles Connecten/Hosten und lokale Spielstand-Slots komplett.
- **Benutzer-Daten (Account):** Geld, Inventar, Outfit, letzte Spieler-Position, Besitzrechte (`owner_id`).
- **Welt-Daten (separat auf dem Server):** Dauerhafte Speicherung der einen gemeinsamen Welt inkl. aller geparkten Fahrzeuge & deren exakten Positionen/Ladung, Häuser, aufgestellten Objekte (Brennanlagen, Kanonen, Möbel), Truhen und Trophäen.

---

## 5. Nachtbeleuchtung & Straßenlaternen überarbeiten
- **Status:** Offen *(aktuell Mondschein + Basis-Nachtlichter aktiv; Code bleibt vorerst unverändert)*.
- **Offene Punkte:**
  - **Straßenbeleuchtung:** Laternen in den Dörfern sauber sichtbar platzieren (ggf. mit eigenem 3D-Straßenlaternen-Asset und sinnvollen Abständen ohne Kollision mit Fahrzeugen/Straßen).
  - **Tankstellen-Beleuchtung:** Dach- und Shop-Lichter nachts im Spiel prüfen und bei Bedarf nachjustieren.
  - **Haustür-Laternen & Fensterlichter:** Nicht nur beim Gasthaus/einzelnen Gebäuden, sondern flächendeckend für alle Dorf- und Spielerhäuser sauber einrichten.
