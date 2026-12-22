class_name Ownership
extends RefCounted
## Reine Logik für Besitzrechte und Zugriffs-/Schlossregeln (Häuser & Fahrzeuge).
## Ohne Autoload-Abhängigkeit, damit sie direkt in Unit-Tests läuft.

const LOCK_OWNER: String = "owner"
const LOCK_FRIENDS: String = "friends"
const LOCK_EVERYONE: String = "everyone"


static func is_valid_lock(mode: String) -> bool:
	return mode in [LOCK_OWNER, LOCK_FRIENDS, LOCK_EVERYONE]


static func is_owner(record: Dictionary, actor_uid: String, actor_name: String) -> bool:
	var rec_uid: String = str(record.get("owner_uid", "")).strip_edges()
	var act_uid: String = actor_uid.strip_edges()
	if not rec_uid.is_empty() and not act_uid.is_empty():
		return rec_uid == act_uid
	var rec_name: String = str(record.get("owner", record.get("owner_name", ""))).strip_edges()
	var act_name: String = actor_name.strip_edges()
	return not rec_name.is_empty() and rec_name == act_name


static func can_access_house(house_info: Dictionary, actor_uid: String, actor_name: String) -> bool:
	if is_owner(house_info, actor_uid, actor_name):
		return true
	return str(house_info.get("lock_mode", LOCK_OWNER)) == LOCK_EVERYONE


static func can_ride_vehicle(vehicle_info: Dictionary, actor_uid: String, actor_name: String) -> bool:
	if is_owner(vehicle_info, actor_uid, actor_name):
		return true
	return str(vehicle_info.get("lock_mode", LOCK_FRIENDS)) != LOCK_OWNER


static func can_drive_vehicle(vehicle_info: Dictionary, actor_uid: String, actor_name: String) -> bool:
	if is_owner(vehicle_info, actor_uid, actor_name):
		return true
	return str(vehicle_info.get("lock_mode", LOCK_FRIENDS)) == LOCK_EVERYONE


static func next_house_lock(current: String) -> String:
	return LOCK_EVERYONE if current == LOCK_OWNER else LOCK_OWNER


static func next_vehicle_lock(current: String) -> String:
	match current:
		LOCK_FRIENDS:
			return LOCK_OWNER
		LOCK_OWNER:
			return LOCK_EVERYONE
		_:
			return LOCK_FRIENDS


static func lock_label(mode: String) -> String:
	match mode:
		LOCK_OWNER:
			return "Privat (nur ich)"
		LOCK_EVERYONE:
			return "Offen (alle)"
		_:
			return "Freunde (Mitfahren)"
