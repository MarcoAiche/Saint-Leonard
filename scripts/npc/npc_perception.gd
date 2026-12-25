class_name NpcPerception
extends RefCounted
## Leichtgewichtige Wahrnehmung für Dorf-NPCs (kein Polizei-Code).
## Bewertet Geräusche aus GameState.noise_made nach Distanz, Art und Cooldown.

const SHOT_MAX_DIST: float = 95.0
const HORN_MAX_DIST: float = 35.0
const BURP_MAX_DIST: float = 14.0


## Gibt ein Reaktions-Dictionary zurück oder {} wenn der NPC nicht reagiert.
static func evaluate_noise(
	npc_pos: Vector3,
	noise_pos: Vector3,
	radius: float,
	kind: String,
	cooldown_left: float,
) -> Dictionary:
	if cooldown_left > 0.0 or radius <= 0.0:
		return {}
	var dist: float = npc_pos.distance_to(noise_pos)
	match kind:
		"shot":
			if dist <= minf(radius, SHOT_MAX_DIST):
				return {
					"kind": "shot",
					"expression": "pain" if dist < 25.0 else "surprised",
					"alert_time": 4.5,
					"cooldown": 8.0,
					"flinch": true,
				}
		"horn":
			if dist <= minf(radius, HORN_MAX_DIST):
				return {
					"kind": "horn",
					"expression": "angry",
					"alert_time": 3.0,
					"cooldown": 10.0,
					"flinch": false,
				}
		"burp":
			if dist <= minf(radius, BURP_MAX_DIST):
				return {
					"kind": "burp",
					"expression": "surprised",
					"alert_time": 2.5,
					"cooldown": 12.0,
					"flinch": false,
				}
	return {}
