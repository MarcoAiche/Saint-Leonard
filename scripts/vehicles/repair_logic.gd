class_name RepairLogic
extends RefCounted
## Reine Logik für Fahrzeug-Reparaturen an Tankstellen und per Werkzeugkoffer.
## Ohne Autoload-Abhängigkeit, damit sie direkt in Unit-Tests läuft.

const MAX_REPAIR_COST: int = 250
const MIN_REPAIR_COST: int = 15
const KIT_REPAIR_AMOUNT: float = 0.50
const DAMAGE_EPS: float = 0.01


static func needs_repair(damage: float) -> bool:
	return damage > DAMAGE_EPS


static func repair_cost(damage: float) -> int:
	if not needs_repair(damage):
		return 0
	return maxi(MIN_REPAIR_COST, int(round(clampf(damage, 0.0, 1.0) * float(MAX_REPAIR_COST))))


static func apply_kit_repair(damage: float) -> float:
	return maxf(0.0, clampf(damage, 0.0, 1.0) - KIT_REPAIR_AMOUNT)
