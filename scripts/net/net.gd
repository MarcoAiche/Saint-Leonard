extends Node
## Mehrspieler (Autoload "Net") mit Godots ENet. Es gibt genau einen Server, mit dem sich alle verbinden:
##  - Einzelspieler: alles lokal, kein Netz
##  - Server: godot --headless --path . -- --server [--port=24680] [--password=geheim] [--name=...] [--max=16]
##    (oder Einstellungen in user://server.cfg). Die Welt läuft rund um die Uhr und speichert alles.
##  - Client: verbindet sich mit Adresse (und Passwort). Im Hauptmenü kann man auch einen Server
##    auf dem eigenen PC starten lassen, dann verbinden sich alle (auch man selbst) mit diesem.
## Der Server ist zuständig für Tiere, aufgestellte Dinge, Häuser, Uhrzeit und Wetter, Roulette, Poker,
## Razzien und die Profile (Geld, Inventar, Pickup) aller Spieler, gespeichert nach Spielername.
## Jeder Spieler schickt seine eigene Position, die seines Pickups und seiner Polizeiautos.

signal connected
signal connection_failed(reason: String)
signal disconnected(reason: String)
signal player_joined(id: int, pname: String)
signal player_left(id: int)
signal chat(from: String, text: String)
signal peers_changed  # Name, Kleidung oder Lobby-Status eines Mitspielers geändert
signal economy_updated(msg: String)

const VERSION := "0.9"
const PORT := 24680
const MAX_PLAYERS := 16
const SEND_RATE := 15.0
const SERVER_CFG := "user://server.cfg"

var mode := "single"  # single, client, server
var profiles := {}  # Spielername -> Profil (nur Server)
var peers := {}  # peer id -> {name, outfit, state ("lobby"/"game"), ready}
var game: Node
var server_name := "Saint Leonard"
var password := ""
var port := PORT
var max_players := MAX_PLAYERS
var friendly_fire := true
var join_password := ""  # Passwort, mit dem sich dieser Client anmeldet
var _send_t := 0.0
var _police_t := 0.0
var _animal_t := 0.0
var _world_t := 0.0
var _profile_t := 0.0
var _status_t := 10.0
var _leaving := false
var _rejected := ""


func active() -> bool:
	return mode != "single"


func _exit_tree() -> void:
	leave()


func connected_ok() -> bool:
	return active() and multiplayer.multiplayer_peer != null and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


func is_server() -> bool:
	return mode == "server"


func is_client() -> bool:
	return mode == "client"


func is_dedicated() -> bool:
	return mode == "server"


func my_id() -> int:
	return multiplayer.get_unique_id() if active() and multiplayer.multiplayer_peer else 1


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func():
		mode = "single"
		connection_failed.emit("Server nicht erreichbar"))
	multiplayer.server_disconnected.connect(func():
		var reason := _rejected if not _rejected.is_empty() else "Verbindung zum Server verloren"
		_rejected = ""
		mode = "single"
		peers.clear()
		multiplayer.multiplayer_peer = null
		if not _leaving:
			disconnected.emit(reason))
	if "--server" in OS.get_cmdline_user_args() or OS.has_feature("dedicated_server"):
		mode = "server"
		_load_server_config()
	# Fenster schließen: erst speichern und vom Server trennen (sonst stürzt Godot beim
	# Beenden mit offener ENet-Verbindung ab)
	get_tree().set_auto_accept_quit(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit_game()


## Spiel beenden: Einzelspieler speichern, Mehrspieler Profil an den Server schicken und trennen
func quit_game() -> void:
	if game and game.get("started") and not is_client():
		GameState.save_game()
	await leave_gracefully()
	# Alles anhalten und die große Welt (Gelände, Bäume, Kollisionen) selbst abbauen, bevor
	# Godot herunterfährt; sonst stürzt Godot ohne Fenster beim Beenden oft ab (Issue #2)
	await get_tree().process_frame
	if game and is_instance_valid(game):
		game.process_mode = Node.PROCESS_MODE_DISABLED
		for n in game.find_children("*", "Node", true, false):
			n.process_mode = Node.PROCESS_MODE_DISABLED
		var w: Node = game.get("world")
		if w and is_instance_valid(w):
			w.free()
	for i in 3:
		await get_tree().process_frame
	if DisplayServer.get_name() == "headless":
		# Ohne Fenster (Server, Test-Clients): alles ist gespeichert und getrennt. Godots eigener
		# Abbau stürzt dort trotzdem manchmal ab, deshalb den Prozess direkt beenden (Issue #2).
		print("Beendet.")
		OS.kill(OS.get_process_id())
		return
	get_tree().quit()


## Server-Einstellungen: user://server.cfg, Startparameter überschreiben sie
func _load_server_config() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SERVER_CFG) == OK:
		server_name = cfg.get_value("server", "name", server_name)
		password = cfg.get_value("server", "password", password)
		port = int(cfg.get_value("server", "port", port))
		max_players = int(cfg.get_value("server", "max_players", max_players))
		friendly_fire = bool(cfg.get_value("server", "friendly_fire", friendly_fire))
	else:
		cfg.set_value("server", "name", server_name)
		cfg.set_value("server", "password", "")
		cfg.set_value("server", "port", PORT)
		cfg.set_value("server", "max_players", MAX_PLAYERS)
		cfg.set_value("server", "friendly_fire", true)
		cfg.save(SERVER_CFG)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--port="):
			port = int(a.get_slice("=", 1))
		elif a.begins_with("--password="):
			password = a.get_slice("=", 1)
		elif a.begins_with("--name="):
			server_name = a.get_slice("=", 1)
		elif a.begins_with("--max="):
			max_players = int(a.get_slice("=", 1))
		elif a == "--no-ff":
			friendly_fire = false


# ------------------------------------------------------------------ Starten

func start_dedicated() -> String:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, max_players)
	if err != OK:
		return "Server konnte nicht starten (Port %d belegt?)" % port
	multiplayer.multiplayer_peer = peer
	mode = "server"
	print("[Server] \"%s\" läuft auf Port %d, Version %s, max. %d Spieler%s" % [server_name, port, VERSION, max_players, ", mit Passwort" if not password.is_empty() else ""])
	print("[Server] Spielstände: %s" % ProjectSettings.globalize_path(GameState.SAVE_DIR))
	return ""


## Adresse "host" oder "host:port"
func join(address: String, pw := "") -> String:
	var host := address.strip_edges()
	var p := PORT
	if ":" in host and host.count(":") == 1:
		p = int(host.get_slice(":", 1))
		host = host.get_slice(":", 0)
	if host.is_empty():
		return "Bitte eine Serveradresse eingeben"
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(host, p)
	if err != OK:
		return "Verbindung zu %s nicht möglich" % address
	join_password = pw
	_leaving = false
	_rejected = ""
	multiplayer.multiplayer_peer = peer
	mode = "client"
	return ""


## Sauber trennen: Profil noch an den Server schicken
func leave_gracefully() -> void:
	if is_client() and connected_ok():
		_leaving = true
		if game and game.has_method("_sync_state_for_save"):
			game._sync_state_for_save()
		_save_profile.rpc_id(1, GameState.player_name, GameState.profile_dict())
		for i in 10:
			await get_tree().process_frame
	leave()


func leave() -> void:
	_leaving = true
	if is_server():
		GameState.save_game()
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	mode = "single"
	peers.clear()


func player_names() -> Array:
	var out := []
	for id in peers:
		out.append(peers[id].name)
	return out


func peer_of(pname: String) -> int:
	for id in peers:
		if peers[id].name == pname:
			return id
	return 0


# ------------------------------------------------------------------ Anmelden

func _on_connected() -> void:
	_register.rpc_id(1, GameState.player_name, GameState.effective_uid(), GameState._colors_out(GameState.outfit), VERSION, join_password)


func _on_peer_connected(_id: int) -> void:
	pass


func _on_peer_disconnected(id: int) -> void:
	var owner_key := ""
	if peers.has(id):
		var n: String = peers[id].name
		owner_key = str(peers[id].get("owner_key", ""))
		if is_server():
			print("[Server] %s hat das Spiel verlassen (%d online)" % [n, peers.size() - 1])
		else:
			GameState.notify("Mehrspieler", "%s hat das Spiel verlassen" % n)
	peers.erase(id)
	player_left.emit(id)
	peers_changed.emit()
	if is_server():
		if not owner_key.is_empty() and GameState.world_vehicles.has(owner_key):
			_parked_vehicle_set.rpc(owner_key, GameState.world_vehicles[owner_key])
		GameState.save_game()
		if game and game.casino and game.casino.poker:
			for p in game.casino.poker.players:
				if p.peer == id:
					game.casino.poker.remove_player(p.name)


@rpc("any_peer", "reliable")
func _register(pname: String, puid: String, outfit: Dictionary, version: String, pw: String) -> void:
	if not is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	var reason := ""
	if version != VERSION:
		reason = "Falsche Spielversion (Server %s, du %s)" % [VERSION, version]
	elif not password.is_empty() and pw != password:
		reason = "Falsches Passwort"
	elif pname.strip_edges().is_empty():
		reason = "Bitte einen Namen eingeben"
	elif pname in player_names():
		reason = "Der Name \"%s\" ist schon online" % pname
	elif peers.size() >= max_players:
		reason = "Server voll"
	if not reason.is_empty():
		print("[Server] Abgelehnt: %s (%s)" % [pname, reason])
		_reject.rpc_id(id, reason)
		get_tree().create_timer(0.5).timeout.connect(func():
			if multiplayer.multiplayer_peer:
				(multiplayer.multiplayer_peer as ENetMultiplayerPeer).disconnect_peer(id))
		return
	var uid_clean := puid.strip_edges()
	var uid_in_use := false
	if not uid_clean.is_empty():
		for pid in peers:
			if str(peers[pid].get("owner_key", "")) == uid_clean:
				uid_in_use = true
				break
	var owner_key := uid_clean if (not uid_clean.is_empty() and not uid_in_use) else pname
	peers[id] = {name = pname, uid = uid_clean, owner_key = owner_key, outfit = outfit, state = "lobby", ready = false}
	var prof: Dictionary = profiles.get(owner_key, {})
	if prof.is_empty():
		prof = profiles.get(pname, {})
	var is_new_prof := prof.is_empty()
	if is_new_prof:
		prof = {
			player_name = pname,
			player_uid = owner_key,
			money = 600,
			inv = {"pistol": 1, "assault_rifle": 1, "bolt_action": 1, "ammo": 25, "ammo_pistol": 36, "ammo_ak": 60, "knife": 1, "flashlight": 1, "beer": 3, "cigarettes": 10, "snack": 2},
			mags = {"bolt_action": 5, "pistol": 12, "assault_rifle": 30},
		}
		profiles[owner_key] = prof
	var animals := []
	if game and game.spawner:
		for a in game.spawner.animals.values():
			if is_instance_valid(a):
				animals.append([a.species, a.global_position, a.net_id, 0])
	var extra := {server_name = server_name, friendly_fire = friendly_fire, roulette_t = game.casino.roulette_t if game and game.casino else 20.0}
	_welcome.rpc_id(id, pname, prof, GameState.world_dict(), peers, animals, extra)
	_peer_info.rpc(id, pname, outfit)
	player_joined.emit(id, pname)
	print("[Server] %s ist da (%s, %d online)" % [pname, "neues Profil" if is_new_prof else "bekanntes Profil", peers.size()])


@rpc("authority", "reliable")
func _reject(reason: String) -> void:
	_rejected = reason
	connection_failed.emit(reason)


@rpc("authority", "reliable")
func _welcome(pname: String, prof: Dictionary, world: Dictionary, all_peers: Dictionary, animals: Array, extra: Dictionary) -> void:
	GameState.player_name = pname
	if prof.is_empty():
		var outfit := GameState.outfit.duplicate()
		GameState.reset_new_game()
		GameState.outfit = outfit
	else:
		GameState.apply_profile(prof)
	GameState.apply_world(world)
	server_name = extra.get("server_name", "Saint Leonard")
	friendly_fire = bool(extra.get("friendly_fire", true))
	peers = all_peers
	connected.emit()
	peers_changed.emit()
	for id in peers:
		if id != my_id():
			player_joined.emit(id, peers[id].name)
	if game:
		for a in animals:
			game.spawner.spawn(a[0], a[1], a[2], a[3], true)
		if game.casino:
			game.casino.roulette_t = float(extra.get("roulette_t", 20.0))


@rpc("authority", "reliable", "call_remote")
func _peer_info(id: int, pname: String, outfit: Dictionary) -> void:
	if id == my_id():
		return
	peers[id] = {name = pname, outfit = outfit, state = "lobby", ready = false}
	player_joined.emit(id, pname)
	peers_changed.emit()


# ------------------------------------------------------------------ Lobby und Kleidung

## Eigene Kleidung geändert: Server und alle Mitspieler bekommen sie
func send_outfit() -> void:
	if is_client() and connected_ok():
		_set_outfit.rpc_id(1, GameState._colors_out(GameState.outfit))


## Lobby-Status: "lobby" (wartet, ready = bereit) oder "game" (spielt schon)
func send_lobby_state(state: String, ready: bool) -> void:
	if is_client() and connected_ok():
		_set_state.rpc_id(1, state, ready)


@rpc("any_peer", "reliable")
func _set_outfit(outfit: Dictionary) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not is_server() or not peers.has(id):
		return
	peers[id].outfit = outfit
	_peer_update.rpc(id, peers[id])


@rpc("any_peer", "reliable")
func _set_state(state: String, ready: bool) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not is_server() or not peers.has(id) or not state in ["lobby", "game"]:
		return
	peers[id].state = state
	peers[id].ready = ready
	if state == "game":
		print("[Server] %s ist aus der Lobby ins Spiel gegangen" % peers[id].name)
	_peer_update.rpc(id, peers[id])


@rpc("authority", "reliable", "call_remote")
func _peer_update(id: int, info: Dictionary) -> void:
	var outfit_changed := not peers.has(id) or str(peers[id].get("outfit", {})) != str(info.get("outfit", {}))
	peers[id] = info
	if outfit_changed and game and game.has_method("on_peer_outfit"):
		game.on_peer_outfit(id)
	peers_changed.emit()


# ------------------------------------------------------------------ laufender Abgleich

func _process(delta: float) -> void:
	if not active() or not multiplayer.multiplayer_peer or not game:
		return
	if multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	if is_client() and not peers.has(my_id()):
		return  # noch nicht angemeldet
	if is_client():
		_send_t -= delta
		if _send_t <= 0.0:
			_send_t = 1.0 / SEND_RATE
			game.send_net_state()
		_police_t -= delta
		if _police_t <= 0.0:
			_police_t = 0.2
			game.send_police_state()
		_profile_t -= delta
		if _profile_t <= 0.0:
			_profile_t = 20.0
			if game and game.has_method("_sync_state_for_save"):
				game._sync_state_for_save()
			_save_profile.rpc_id(1, GameState.player_name, GameState.profile_dict())
	else:
		_animal_t -= delta
		if _animal_t <= 0.0:
			_animal_t = 0.12
			_send_animals()
		_world_t -= delta
		if _world_t <= 0.0:
			_world_t = 5.0
			_world_tick.rpc(GameState.time, GameState.day, GameState.weather, GameState.wetness)
		_status_t -= delta
		if _status_t <= 0.0:
			_status_t = 60.0
			print("[Server] %s, Tag %d, %s: %d online %s, %d Tiere, %d aufgestellt, %d Häuser" % [GameState.clock_text(), GameState.day, GameState.weather,
				peers.size(), player_names(), game.spawner.animals.size() if game.spawner else 0, GameState.placed.size(), GameState.houses.size()])


@rpc("authority", "unreliable")
func _world_tick(t: float, d: int, w: String, wet: float) -> void:
	GameState.time = t
	GameState.day = d
	GameState.weather = w
	GameState.wetness = wet


func _sanitize_inv(raw: Variant) -> Dictionary:
	var out := {}
	if raw is Dictionary:
		for k in (raw as Dictionary):
			var id_s := str(k)
			var cnt := int((raw as Dictionary)[k])
			if cnt > 0 and Items.ITEMS.has(id_s):
				out[id_s] = cnt
	return out


func sync_profile_now() -> void:
	if is_client() and connected_ok():
		if game and game.has_method("_sync_state_for_save"):
			game._sync_state_for_save()
		_save_profile.rpc_id(1, GameState.player_name, GameState.profile_dict())


@rpc("any_peer", "reliable")
func _save_profile(pname: String, prof: Dictionary) -> void:
	if not is_server():
		return
	# nur das eigene Profil darf gespeichert werden
	var id := multiplayer.get_remote_sender_id()
	if peers.has(id) and peers[id].name == pname:
		var owner_key := str(peers[id].get("owner_key", pname))
		var dt := get_node_or_null("/root/DebugTools")
		var is_mptest: bool = dt != null and dt.get("args") is Dictionary and (dt.get("args") as Dictionary).has("mptest")
		if not is_mptest and profiles.has(owner_key) and profiles[owner_key] is Dictionary:
			var existing_prof: Dictionary = profiles[owner_key]
			var merged := prof.duplicate(true)
			if existing_prof.has("money"):
				merged["money"] = int(existing_prof["money"])
			merged["inv"] = _sanitize_inv(prof.get("inv", {}))
			profiles[owner_key] = merged
		else:
			profiles[owner_key] = prof


## Spielerzustand: Position, Blick, Zustand (Bits: 1 fährt, 2 geduckt, 4 zielt, 8 ohnmächtig), Sitz
@rpc("any_peer", "unreliable_ordered")
func pstate(pos: Vector3, yaw: float, pitch: float, flags: int, seat_owner: int, seat: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if game:
		game.on_remote_player(id, pos, yaw, pitch, flags, seat_owner, seat)


## Pickup eines Spielers
@rpc("any_peer", "unreliable_ordered")
func vstate(xf: Transform3D, vel: Vector3, look: Dictionary) -> void:
	var id := multiplayer.get_remote_sender_id()
	if is_server() and peers.has(id):
		var owner_key := str(peers[id].get("owner_key", peers[id].name))
		var existing: Dictionary = GameState.world_vehicles.get(owner_key, {})
		var eul := xf.basis.get_euler()
		var lm := str(look.get("lock_mode", existing.get("lock_mode", Ownership.LOCK_FRIENDS)))
		if not Ownership.is_valid_lock(lm):
			lm = Ownership.LOCK_FRIENDS
		GameState.world_vehicles[owner_key] = {
			owner_uid = str(peers[id].get("uid", "")),
			owner_name = str(peers[id].get("name", "")),
			vehicle_id = str(look.get("model", existing.get("vehicle_id", "l200"))),
			lock_mode = lm,
			pos = [xf.origin.x, xf.origin.y, xf.origin.z],
			rot = [eul.x, eul.y, eul.z],
			fuel = float(look.get("fuel", existing.get("fuel", 70.0))),
			damage = float(look.get("damage", existing.get("damage", 0.0))),
			paint = int(look.get("paint", existing.get("paint", 0))),
			cargo = look.get("cargo", []),
			lights = bool(look.get("lights", false)),
		}
	if game and not is_dedicated():
		game.on_remote_truck(id, xf, vel, look)


@rpc("authority", "reliable", "call_remote")
func _parked_vehicle_set(owner_key: String, info: Dictionary) -> void:
	GameState.world_vehicles[owner_key] = info
	if game and game.has_method("refresh_parked_trucks"):
		game.refresh_parked_trucks()


func set_vehicle_lock(mode: String) -> void:
	if not Ownership.is_valid_lock(mode):
		return
	GameState.vehicle_lock_mode = mode
	var key := GameState.effective_uid()
	if GameState.world_vehicles.has(key):
		GameState.world_vehicles[key]["lock_mode"] = mode
	if is_client() and connected_ok():
		_req_vehicle_lock.rpc_id(1, mode)


@rpc("any_peer", "reliable")
func _req_vehicle_lock(mode: String) -> void:
	if not is_server() or not Ownership.is_valid_lock(mode):
		return
	var id := multiplayer.get_remote_sender_id()
	if not peers.has(id):
		return
	var owner_key := str(peers[id].get("owner_key", peers[id].name))
	if not GameState.world_vehicles.has(owner_key):
		GameState.world_vehicles[owner_key] = {
			owner_uid = str(peers[id].get("uid", "")),
			owner_name = str(peers[id].get("name", "")),
			vehicle_id = "l200",
			lock_mode = mode,
		}
	else:
		GameState.world_vehicles[owner_key]["lock_mode"] = mode
	_parked_vehicle_set.rpc(owner_key, GameState.world_vehicles[owner_key])
	GameState.save_game()


func _send_animals() -> void:
	if not game or not game.spawner:
		return
	var data := PackedFloat32Array()
	for a in game.spawner.animals.values():
		if not is_instance_valid(a):
			continue
		var p: Vector3 = a.global_position
		data.append_array([a.net_id, p.x, p.y, p.z, a.rotation.y, Vector2(a.velocity.x, a.velocity.z).length()])
	if not data.is_empty():
		_animal_states.rpc(data)


@rpc("authority", "unreliable_ordered")
func _animal_states(data: PackedFloat32Array) -> void:
	if game:
		game.on_animal_states(data)


func animal_spawned(sp: String, pos: Vector3, id: int, seed_v: int) -> void:
	if is_server() and active():
		_animal_spawn.rpc(sp, pos, id, seed_v)


@rpc("authority", "reliable")
func _animal_spawn(sp: String, pos: Vector3, id: int, seed_v: int) -> void:
	if game:
		game.spawner.spawn(sp, pos, id, seed_v, true)


func animal_despawned(id: int) -> void:
	if is_server() and active():
		_animal_despawn.rpc(id)


@rpc("authority", "reliable")
func _animal_despawn(id: int) -> void:
	if game and game.spawner.animals.has(id):
		var a = game.spawner.animals[id]
		game.spawner.animals.erase(id)
		if is_instance_valid(a):
			a.queue_free()


## Treffer auf ein Tier (Client -> Server)
func hit_animal(id: int, dmg: float, point: Vector3, dir: Vector3) -> void:
	_hit.rpc_id(1, id, dmg, point, dir)


@rpc("any_peer", "reliable")
func _hit(id: int, dmg: float, point: Vector3, dir: Vector3) -> void:
	if not is_server() or not game:
		return
	var a = game.spawner.animals.get(id)
	if is_instance_valid(a):
		a.hit(dmg, point, dir, null)  # Tod wird über Game.on_animal_died an alle gemeldet


## Fahrzeug-Kollision mit einem Tier (Client -> Server)
func vehicle_hit_animal(id: int, impact_kmh: float, dir: Vector3) -> void:
	_vehicle_hit.rpc_id(1, id, impact_kmh, dir)


@rpc("any_peer", "reliable")
func _vehicle_hit(id: int, impact_kmh: float, dir: Vector3) -> void:
	if not is_server() or not game:
		return
	var a = game.spawner.animals.get(id)
	if is_instance_valid(a):
		a.hit_by_vehicle(impact_kmh, dir, null)


func animal_killed_on_server(id: int, dir: Vector3) -> void:
	if is_server() and active():
		_animal_died.rpc(id, dir)


@rpc("authority", "reliable")
func _animal_died(id: int, dir: Vector3) -> void:
	if game:
		game.on_remote_animal_died(id, dir)


## Kadaver weg (ausgenommen, verladen)
func carcass_removed(id: int) -> void:
	if active():
		_carcass_gone.rpc(id)


@rpc("any_peer", "reliable", "call_remote")
func _carcass_gone(id: int) -> void:
	if game:
		game.on_carcass_gone(id)


## Geräusch beim Server melden (Tiere hören dort)
func send_noise(pos: Vector3, radius: float, kind: String) -> void:
	if is_client():
		_noise.rpc_id(1, pos, radius, kind)


@rpc("any_peer", "unreliable")
func _noise(pos: Vector3, radius: float, kind: String) -> void:
	if is_server():
		GameState.noise_made.emit(pos, radius, kind)


## Schaden an einem Mitspieler (Wildschwein, Bär)
func hurt_player(id: int, dmg: float) -> void:
	_hurt.rpc_id(id, dmg)


@rpc("any_peer", "reliable")
func _hurt(dmg: float) -> void:
	GameState.damage(dmg)


# ------------------------------------------------------------------ Welt: Aufstellen, Häuser

func request_place(entry: Dictionary) -> void:
	if is_client():
		_req_place.rpc_id(1, entry)
	else:
		_apply_place(entry)


@rpc("any_peer", "reliable")
func _req_place(entry: Dictionary) -> void:
	if is_server():
		_apply_place(entry)


func _apply_place(entry: Dictionary) -> void:
	GameState.placed.append(entry)
	GameState.world_changed.emit()
	if active():
		_placed_add.rpc(entry)


@rpc("authority", "reliable", "call_remote")
func _placed_add(entry: Dictionary) -> void:
	if GameState.find_placed(int(entry.uid)).is_empty():
		GameState.placed.append(entry)
		GameState.world_changed.emit()


func request_remove(uid: int) -> void:
	if is_client():
		_req_remove.rpc_id(1, uid)
	else:
		GameState.remove_placed(uid)
		if active():
			_placed_remove.rpc(uid)


@rpc("any_peer", "reliable")
func _req_remove(uid: int) -> void:
	if is_server():
		request_remove(uid)


@rpc("authority", "reliable", "call_remote")
func _placed_remove(uid: int) -> void:
	GameState.remove_placed(uid)


func update_placed(entry: Dictionary) -> void:
	if active():
		_placed_data.rpc(int(entry.uid), entry.data)


@rpc("any_peer", "reliable", "call_remote")
func _placed_data(uid: int, data: Dictionary) -> void:
	var e := GameState.find_placed(uid)
	if not e.is_empty():
		e.data = data
		if game and game.has_method("refresh_placed"):
			game.refresh_placed(e)


func request_house(plot: int, type: int) -> void:
	if is_client():
		_req_house.rpc_id(1, plot, type, GameState.player_name)
	else:
		_apply_house(plot, type, GameState.player_name, GameState.effective_uid())


@rpc("any_peer", "reliable")
func _req_house(plot: int, type: int, pname: String) -> void:
	if not is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	var puid := str(peers.get(id, {}).get("owner_key", ""))
	var ok := not GameState.houses.has(str(plot))
	for k in GameState.houses:
		if Ownership.is_owner(GameState.houses[k], puid, pname):
			ok = false  # jeder nur ein Haus
	if ok:
		_apply_house(plot, type, pname, puid)
	_house_result.rpc_id(id, plot, type, ok)


@rpc("authority", "reliable")
func _house_result(plot: int, type: int, ok: bool) -> void:
	if game:
		game.on_house_result(plot, type, ok)


func _apply_house(plot: int, type: int, pname: String, puid := "") -> void:
	GameState.houses[str(plot)] = {owner = pname, owner_uid = puid, type = type, lock_mode = Ownership.LOCK_OWNER}
	GameState.world_changed.emit()
	if active():
		_house_set.rpc(plot, type, pname, puid, Ownership.LOCK_OWNER)


@rpc("authority", "reliable", "call_remote")
func _house_set(plot: int, type: int, pname: String, puid := "", lock_mode := Ownership.LOCK_OWNER) -> void:
	GameState.houses[str(plot)] = {owner = pname, owner_uid = puid, type = type, lock_mode = lock_mode}
	GameState.world_changed.emit()


func set_house_lock(plot: int, mode: String) -> void:
	if not Ownership.is_valid_lock(mode):
		return
	var key := str(plot)
	if is_client() and connected_ok():
		_req_house_lock.rpc_id(1, plot, mode)
	elif GameState.houses.has(key) and Ownership.is_owner(GameState.houses[key], GameState.effective_uid(), GameState.player_name):
		GameState.houses[key]["lock_mode"] = mode
		if game and game.landmarks and plot >= 0 and plot < game.landmarks.plots.size():
			game.refresh_plot(game.landmarks.plots[plot])
		GameState.save_game()


@rpc("any_peer", "reliable")
func _req_house_lock(plot: int, mode: String) -> void:
	if not is_server() or not Ownership.is_valid_lock(mode):
		return
	var id := multiplayer.get_remote_sender_id()
	var key := str(plot)
	if not peers.has(id) or not GameState.houses.has(key):
		return
	if not Ownership.is_owner(GameState.houses[key], str(peers[id].get("owner_key", "")), str(peers[id].get("name", ""))):
		return
	GameState.houses[key]["lock_mode"] = mode
	_house_lock_set.rpc(plot, mode)
	GameState.save_game()


@rpc("authority", "reliable", "call_remote")
func _house_lock_set(plot: int, mode: String) -> void:
	var key := str(plot)
	if not GameState.houses.has(key):
		return
	GameState.houses[key]["lock_mode"] = mode
	if game and game.landmarks and plot >= 0 and plot < game.landmarks.plots.size():
		game.refresh_plot(game.landmarks.plots[plot])


# ------------------------------------------------------------------ Wirtschaft & Friendly Fire

func request_buy(shop_id: String, item_id: String, qty: int = 1) -> void:
	if is_client() and connected_ok():
		sync_profile_now()
		_req_buy.rpc_id(1, shop_id, item_id, qty)


@rpc("any_peer", "reliable")
func _req_buy(shop_id: String, item_id: String, qty: int) -> void:
	if not is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if not peers.has(id):
		return
	var owner_key := str(peers[id].get("owner_key", peers[id].name))
	var prof: Dictionary = profiles.get(owner_key, {})
	if not prof.has("inv") or not (prof["inv"] is Dictionary):
		prof["inv"] = {}
	var res := Economy.validate_buy(int(prof.get("money", 0)), item_id, shop_id, qty)
	if bool(res.get("ok", false)):
		prof["money"] = int(res.new_wallet)
		var inv_d: Dictionary = prof["inv"]
		inv_d[item_id] = int(inv_d.get(item_id, 0)) + int(res.gives_qty)
		profiles[owner_key] = prof
		GameState.save_game()
		_economy_sync.rpc_id(id, int(prof["money"]), inv_d, "", item_id, shop_id, true)
	else:
		_economy_sync.rpc_id(id, int(prof.get("money", 0)), prof["inv"], str(res.get("error", "Fehler")), item_id, shop_id, false)


func request_sell(shop_id: String, item_id: String, qty: int = 1) -> void:
	if is_client() and connected_ok():
		sync_profile_now()
		_req_sell.rpc_id(1, shop_id, item_id, qty)


@rpc("any_peer", "reliable")
func _req_sell(shop_id: String, item_id: String, qty: int) -> void:
	if not is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if not peers.has(id):
		return
	var owner_key := str(peers[id].get("owner_key", peers[id].name))
	var prof: Dictionary = profiles.get(owner_key, {})
	if not prof.has("inv") or not (prof["inv"] is Dictionary):
		prof["inv"] = {}
	var inv_d: Dictionary = prof["inv"]
	var res := Economy.validate_sell(inv_d, item_id, shop_id, qty)
	if bool(res.get("ok", false)):
		var rem: int = int(res.remaining)
		if rem <= 0:
			inv_d.erase(item_id)
		else:
			inv_d[item_id] = rem
		prof["money"] = int(prof.get("money", 0)) + int(res.payout)
		profiles[owner_key] = prof
		GameState.save_game()
		_economy_sync.rpc_id(id, int(prof["money"]), inv_d, "+$%d (%dx %s)" % [int(res.payout), qty, Items.display(item_id)], item_id, shop_id, false)
	else:
		_economy_sync.rpc_id(id, int(prof.get("money", 0)), inv_d, str(res.get("error", "Fehler")), item_id, shop_id, false)


func request_give_money(target_name: String, amount: int) -> void:
	if is_client() and connected_ok():
		_req_give_money.rpc_id(1, target_name, amount)


@rpc("any_peer", "reliable")
func _req_give_money(target_name: String, amount: int) -> void:
	if not is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if not peers.has(sender_id):
		return
	var target_id := 0
	for pid in peers:
		if str(peers[pid].name).to_lower() == target_name.strip_edges().to_lower():
			target_id = pid
			break
	var s_key := str(peers[sender_id].get("owner_key", peers[sender_id].name))
	var s_prof: Dictionary = profiles.get(s_key, {})
	if target_id == 0 or target_id == sender_id:
		_economy_sync.rpc_id(sender_id, int(s_prof.get("money", 0)), s_prof.get("inv", {}), "Spieler nicht gefunden", "", "", false)
		return
	var res := Economy.validate_transfer(int(s_prof.get("money", 0)), amount)
	if not bool(res.get("ok", false)):
		_economy_sync.rpc_id(sender_id, int(s_prof.get("money", 0)), s_prof.get("inv", {}), str(res.get("error", "Fehler")), "", "", false)
		return
	var t_key := str(peers[target_id].get("owner_key", peers[target_id].name))
	var t_prof: Dictionary = profiles.get(t_key, {})
	s_prof["money"] = int(res.new_sender_wallet)
	t_prof["money"] = int(t_prof.get("money", 0)) + amount
	profiles[s_key] = s_prof
	profiles[t_key] = t_prof
	GameState.save_game()
	_economy_sync.rpc_id(sender_id, int(s_prof["money"]), s_prof.get("inv", {}), "Du hast %s $%d gegeben" % [str(peers[target_id].name), amount], "", "", false)
	_economy_sync.rpc_id(target_id, int(t_prof["money"]), t_prof.get("inv", {}), "%s hat dir $%d gegeben" % [str(peers[sender_id].name), amount], "", "", false)


@rpc("authority", "reliable")
func _economy_sync(new_money: int, new_inv: Dictionary, msg: String, item_id: String, shop_id: String, bought: bool) -> void:
	GameState.money = new_money
	var typed_inv := {}
	for k in new_inv:
		var v := int(new_inv[k])
		if v > 0:
			typed_inv[k] = v
	GameState.inv = typed_inv
	GameState.money_changed.emit(GameState.money)
	GameState.inventory_changed.emit()
	if bought and msg.is_empty() and game != null and game.has_method("on_bought"):
		game.on_bought(item_id, shop_id)
	if not msg.is_empty() and game != null and game.get("hud") != null:
		game.hud.toast(msg, 2.5)
	economy_updated.emit(msg)


func report_npc_penalty(npc_name: String) -> void:
	if is_client() and connected_ok():
		_req_npc_penalty.rpc_id(1, npc_name)


@rpc("any_peer", "reliable")
func _req_npc_penalty(npc_name: String) -> void:
	if not is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if not peers.has(id) or not Economy.is_important_npc(npc_name):
		return
	var owner_key := str(peers[id].get("owner_key", peers[id].name))
	var prof: Dictionary = profiles.get(owner_key, {})
	prof["money"] = Economy.apply_npc_penalty(int(prof.get("money", 0)))
	profiles[owner_key] = prof
	GameState.police_heat += 3.0
	GameState.save_game()
	var msg := "Strafe für Angriff auf %s: -€%d" % [npc_name, Economy.IMPORTANT_NPC_PENALTY]
	_economy_sync.rpc_id(id, int(prof["money"]), prof.get("inv", {}), msg, "", "", false)


func friendly_fire_hit(target_peer_id: int) -> void:
	if is_client() and connected_ok() and target_peer_id > 0:
		_req_ff_hit.rpc_id(1, target_peer_id)


@rpc("any_peer", "reliable")
func _req_ff_hit(target_peer_id: int) -> void:
	if not is_server() or not friendly_fire:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if not peers.has(sender_id) or not peers.has(target_peer_id) or sender_id == target_peer_id:
		return
	_knockdown_hit.rpc_id(target_peer_id, str(peers[sender_id].name))


@rpc("authority", "reliable")
func _knockdown_hit(shooter_name: String) -> void:
	if game != null and game.has_method("on_friendly_fire_hit"):
		game.on_friendly_fire_hit(shooter_name)


# ------------------------------------------------------------------ Reparatur & Freunde tragen

func request_repair(damage: float) -> void:
	if is_client() and connected_ok():
		_req_repair.rpc_id(1, damage)


@rpc("any_peer", "reliable")
func _req_repair(damage: float) -> void:
	if not is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if not peers.has(id) or not RepairLogic.needs_repair(damage):
		return
	var owner_key := str(peers[id].get("owner_key", peers[id].name))
	var prof: Dictionary = profiles.get(owner_key, {})
	var cost := RepairLogic.repair_cost(damage)
	var wallet := int(prof.get("money", 0))
	if wallet < cost:
		_repair_sync.rpc_id(id, wallet, false, "Zu wenig Geld ($%d benötigt)" % cost)
		return
	prof["money"] = wallet - cost
	profiles[owner_key] = prof
	GameState.save_game()
	_repair_sync.rpc_id(id, int(prof["money"]), true, "Fahrzeug repariert! (-$%d)" % cost)


@rpc("authority", "reliable")
func _repair_sync(new_money: int, ok: bool, msg: String) -> void:
	GameState.money = new_money
	GameState.money_changed.emit(GameState.money)
	if ok and game != null and game.has_method("on_vehicle_repaired"):
		game.on_vehicle_repaired(msg)
	elif not msg.is_empty() and game != null and game.get("hud") != null:
		game.hud.toast(msg, 2.5)


func carry_friend_cmd(target_peer_id: int, action: String, pos: Vector3 = Vector3.ZERO) -> void:
	if is_client() and connected_ok() and target_peer_id > 0:
		_req_carry_friend.rpc_id(1, target_peer_id, action, pos)


@rpc("any_peer", "reliable")
func _req_carry_friend(target_peer_id: int, action: String, pos: Vector3) -> void:
	if not is_server():
		return
	if not action in ["pickup", "move", "drop", "load_bed"]:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if not peers.has(sender_id) or not peers.has(target_peer_id) or sender_id == target_peer_id:
		return
	_carry_friend_evt.rpc_id(target_peer_id, sender_id, str(peers[sender_id].name), action, pos)


@rpc("authority", "reliable")
func _carry_friend_evt(carrier_id: int, carrier_name: String, action: String, pos: Vector3) -> void:
	if game != null and game.has_method("on_carry_friend_evt"):
		game.on_carry_friend_evt(carrier_id, carrier_name, action, pos)


# ------------------------------------------------------------------ Chat

func send_chat(text: String) -> void:
	if is_client() and text.begins_with("/give "):
		var parts := text.strip_edges().split(" ", false)
		if parts.size() >= 3 and parts[parts.size() - 1].is_valid_int():
			var amount := int(parts[parts.size() - 1])
			var target_name := " ".join(parts.slice(1, parts.size() - 1))
			request_give_money(target_name, amount)
			return
	_chat.rpc(GameState.player_name, text)
	GameState.notify(GameState.player_name, text)


@rpc("any_peer", "reliable", "call_remote")
func _chat(from: String, text: String) -> void:
	if is_server():
		print("[Server] Chat %s: %s" % [from, text])
		if text == "!razzia" and get_node_or_null("/root/DebugTools") != null and DebugTools.args.has("mptest") and game and game.casino:
			game.casino.start_raid()
		return
	GameState.notify(from, text)
	chat.emit(from, text)


# ------------------------------------------------------------------ Glücksspiel

func roulette_bet(text: String) -> void:
	_roulette_bet.rpc(text)
	_roulette_bet_local(text)


@rpc("any_peer", "reliable", "call_remote")
func _roulette_bet(text: String) -> void:
	_roulette_bet_local(text)


func _roulette_bet_local(text: String) -> void:
	if game and game.casino:
		game.casino.roulette_feed.append(text)


## Server: Kugel für alle werfen
func roulette_spin(result: int) -> void:
	if not is_server():
		return
	_roulette_spin.rpc(result)
	if game and game.casino:
		game.casino.on_net_roulette_spin(result)


@rpc("authority", "reliable", "call_remote")
func _roulette_spin(result: int) -> void:
	if game and game.casino:
		game.casino.on_net_roulette_spin(result)


## Pokeraktion an den Server (sit, leave, fold, check, call, raise, allin, seized)
func poker_cmd(cmd: String, amount: int) -> void:
	_poker_cmd.rpc_id(1, GameState.player_name, cmd, amount)


@rpc("any_peer", "reliable")
func _poker_cmd(pname: String, cmd: String, amount: int) -> void:
	if is_server() and game and game.casino:
		game.casino._server_poker_cmd(pname, multiplayer.get_remote_sender_id(), cmd, amount)


func poker_state(peer: int, view: Dictionary) -> void:
	_poker_state.rpc_id(peer, view)


@rpc("authority", "reliable")
func _poker_state(view: Dictionary) -> void:
	if game and game.casino:
		game.casino.on_net_poker_state(view)


func poker_cashout(peer: int, chips: int) -> void:
	_poker_cashout.rpc_id(peer, chips)


@rpc("authority", "reliable")
func _poker_cashout(chips: int) -> void:
	if game and game.casino:
		game.casino.on_net_cashout(chips)


func raid() -> void:
	_raid.rpc()


@rpc("authority", "reliable", "call_remote")
func _raid() -> void:
	if game and game.casino:
		game.casino.on_raid()


# ------------------------------------------------------------------ Effekte und Polizei der anderen

## Schuss, Hupe, Explosion, Rülpser: alle anderen hören bzw. sehen es
func fx(kind: String, pos: Vector3) -> void:
	if connected_ok():
		_fx.rpc(kind, pos)


@rpc("any_peer", "unreliable", "call_remote")
func _fx(kind: String, pos: Vector3) -> void:
	if game and not is_dedicated():
		game.on_fx(kind, pos)


## Polizeiautos eines Spielers: [[Transform3D, Sirene], ...]
func police_state(cars: Array) -> void:
	_police.rpc(cars)


@rpc("any_peer", "unreliable_ordered", "call_remote")
func _police(cars: Array) -> void:
	if game and not is_dedicated():
		game.on_remote_police(multiplayer.get_remote_sender_id(), cars)
