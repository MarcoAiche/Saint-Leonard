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

## 2. Platzhalter / Beobachten (für P2-M6)
- **Multiplayer-Physik-Sync für Ladung & Kadaver auf fahrendem Pickup (Host/Client):** Position/Rotation von Ragdoll-Kadavern und Fässern auf der Ladefläche bei Bewegung über Netz sauber abgleichen.
- **Tiefere Engine-/Shader-/Terrain-Optimierung (`40 -> 60 FPS`):** Falls Standard-Tweaks bei voller Welt/Co-op nicht ausreichen.
