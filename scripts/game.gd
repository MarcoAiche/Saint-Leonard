class_name Game
extends Node3D
## Hauptszene "Saint Leonard": baut aus Welt, Orten, Tieren, Polizei, Aufträgen, Wetter und
## Oberfläche das Spiel zusammen und regelt alles, was der Spieler mit [F] und anderen Tasten tut.
## Mehrspieler: Net (Autoload) ruft die on_remote_*-Funktionen auf.

const ENTER_DISTANCE := 4.0
const RIFLE_DAMAGE := 120.0

@onready var world: WorldBuilder = $World
@onready var sun: DirectionalLight3D = $Sun
@onready var env_node: WorldEnvironment = $WorldEnvironment

var interactions := Interactions.new()
var landmarks: Landmarks
var spawner: AnimalSpawner
var police: PoliceManager
var missions: Missions
var casino: Casino
var hall: FireHall
var gasthaus: Gasthaus
var sitting := false
var sky: SkyCycle
var player: Player
var car: Truck
var atv: ATV
var rig: CameraRig
var hud: Hud
var menu: MainMenu
var menu_stage: MenuStage
var _wardrobe_cam: Camera3D
var driving := false
var seat := ""  # "" zu Fuß, sonst Sitz im eigenen oder fremden Fahrzeug
var seat_truck: Vehicle = null
var started := false
var waypoint := Vector2.INF

var placed_nodes := {}  # uid -> Node3D
var _permanent_stills := {}  # neg. uid -> {node: Node3D, entry: Dictionary}
var house_nodes := {}  # Bauplatz -> Node3D
var remote_players := {}  # peer id -> RemotePlayer
var remote_trucks := {}  # peer id -> Truck
var parked_trucks := {}  # owner_key -> Truck (dauerhaft geparkte Fahrzeuge ausgeloggter Spieler)
var remote_police := {}  # peer id -> Array[PoliceCar]
var net_stats := {}  # Zähler für Tests: empfangene Effekte, Stimme
var _placing := ""
var _ghost: Node3D
var _ghost_rot := 0.0
var _aiming_cannon: Node3D = null
var _aiming_cannon_entry: Dictionary = {}
var _harvest_t := 0.0
var _harvest_target: Carcass = null
var _place_timer := 0.0
var _dropzone_t := 0.0
var _current_interaction := {}
var _festival: Node3D
var _default_car_xf := Transform3D.IDENTITY
var _default_atv_xf := Transform3D.IDENTITY
var _default_player_pos := Vector3.ZERO
var _default_player_yaw := 0.0
var _dead := false
var _death_t := 0.0
var carrying_friend_id := 0
var _carry_friend_sync_t := 0.0
var _interact_t := 0.0
var _cached_prompt := ""


func _ready() -> void:
	Controls.setup()
	Net.game = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	if world.data.is_empty():
		return
	landmarks = Landmarks.new()
	landmarks.name = "Orte"
	add_child(landmarks)
	spawner = AnimalSpawner.new()
	spawner.name = "Wild"
	spawner.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(spawner)
	missions = Missions.new()
	missions.name = "Auftraege"
	add_child(missions)
	sky = SkyCycle.new()
	sky.name = "Himmel"
	add_child(sky)
	sky.setup(sun, env_node.environment)

	GameState.world_changed.connect(_sync_world)
	GameState.message.connect(func(from, text): Phone.log_message(from, text))
	Net.player_left.connect(_on_player_left)

	if Net.is_dedicated():
		_start_dedicated()
		return
	if DisplayServer.get_name() != "headless":
		Sfx.prewarm()
	_apply_overlay_culling()
	hud = Hud.new()
	add_child(hud)
	hud.visible = false
	landmarks.setup(world, self)
	spawner.setup(world, landmarks)
	_setup_hall()

	if DebugTools.active and not DebugTools.args.has("showmenu"):
		GameState.reset_new_game()
		if DebugTools.args.has("name"):
			GameState.player_name = DebugTools.args.name
		if DebugTools.args.has("localserver"):
			print("Lokaler Server: ", start_local_server())
			var ok := false
			for attempt in 10:
				await get_tree().create_timer(2.0).timeout
				Net.join("127.0.0.1")
				if await _wait_connect() == "":
					ok = true
					break
				Net.leave()
			print("Verbindung zum lokalen Server: ", ok)
		elif DebugTools.args.has("join"):
			Net.join(DebugTools.args.join, DebugTools.args.get("password", ""))
			var res = await _wait_connect()
			print("Verbindung: ", "ok" if res == "" else res)
			if res != "":
				get_tree().quit(2)
				return
		_start_game()
		return
	# Nach "Hauptmenü" oder "Laden" wird die Szene neu geladen; ein gewählter Spielstand startet direkt
	if not GameState.pending.is_empty():
		var pend: Dictionary = GameState.pending
		GameState.pending = {}
		_on_menu_start("single", "", pend.slot, pend.get("new", false), false)
		return
	var saves := GameState.list_saves()
	if not saves.is_empty():
		GameState.slot = saves[0].slot
		GameState.load_game()
	Settings.apply(get_tree())
	MainMenu.load_figure()
	_open_menu()
	if not Net.peers_changed.is_connected(_on_peers_changed_menu):
		Net.peers_changed.connect(_on_peers_changed_menu)
	if not Net.disconnected.is_connected(_on_net_disconnected_menu):
		Net.disconnected.connect(_on_net_disconnected_menu)


func _on_peers_changed_menu() -> void:
	if menu and is_instance_valid(menu):
		menu.refresh_lobby()


func _on_net_disconnected_menu(reason: String) -> void:
	if menu and is_instance_valid(menu) and not started:
		menu.page_home()
		menu.show_error("Verbindung getrennt: %s" % reason)


func _open_menu() -> void:
	if menu_stage and is_instance_valid(menu_stage):
		remove_child(menu_stage)
		menu_stage.queue_free()
		menu_stage = null
	if menu and is_instance_valid(menu):
		remove_child(menu)
		menu.queue_free()
		menu = null
	# Hintergrund fürs Menü: 3D-Bühne (Figur auf dem Felsen, Spiegel, Lobby vor dem Gasthaus)
	menu_stage = MenuStage.new()
	menu_stage.name = "Menuebuehne"
	add_child(menu_stage)
	menu_stage.setup(self, world)
	menu = MainMenu.new()
	menu.stage = menu_stage
	add_child(menu)
	menu.start.connect(_on_menu_start)
	menu.quit.connect(func(): Net.quit_game())
	menu.play_from_lobby.connect(_play_from_lobby)
	menu.leave_lobby.connect(_leave_lobby)


func _return_to_menu() -> void:
	var t0 := Time.get_ticks_msec()
	GameState.save_game()
	var t_save := Time.get_ticks_msec()
	await Net.leave_gracefully()
	var t_net := Time.get_ticks_msec()
	started = false
	seat = ""
	seat_truck = null
	get_tree().paused = false
	if hud:
		hud.show_pause(false)
		hud.visible = false
	if not DebugTools.active:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if player and is_instance_valid(player):
		player.queue_free()
	player = null
	for v in [car, atv]:
		if v and is_instance_valid(v):
			interactions.remove_node(v)
			if v.get_parent() and v.get_parent().name == "Vehicles":
				v.player_input = false
				v.driving = false
				v.linear_velocity = Vector3.ZERO
				v.angular_velocity = Vector3.ZERO
				if v is Truck:
					for c in (v as Truck).cargo:
						if is_instance_valid(c):
							c.queue_free()
					(v as Truck).cargo.clear()
				v.global_transform = _default_car_xf if v == car else _default_atv_xf
				v.reset_physics_interpolation()
			else:
				v.queue_free()
	car = null
	atv = null
	if rig and is_instance_valid(rig):
		rig.queue_free()
	rig = null
	if police and is_instance_valid(police):
		police.queue_free()
	police = null
	for id in remote_trucks:
		if is_instance_valid(remote_trucks[id]):
			remote_trucks[id].queue_free()
	remote_trucks.clear()
	for k in parked_trucks:
		if is_instance_valid(parked_trucks[k]):
			parked_trucks[k].queue_free()
	parked_trucks.clear()
	for node in get_tree().get_nodes_in_group("carcass"):
		if is_instance_valid(node):
			node.queue_free()
	for uid in placed_nodes.keys():
		var pn: Node3D = placed_nodes[uid]
		if is_instance_valid(pn):
			interactions.remove_node(pn)
			pn.queue_free()
	placed_nodes.clear()
	for uid in _permanent_stills.keys():
		var ps: Node3D = _permanent_stills[uid].get("node")
		if is_instance_valid(ps):
			interactions.remove_node(ps)
	_permanent_stills.clear()
	if spawner:
		spawner.animals.clear()
		spawner.legend_wanted = false
		for ch in spawner.get_children():
			ch.queue_free()
		spawner.players.clear()
	Animal.threats.clear()
	_open_menu()
	print("[PERF] Save: %d ms | Net leave: %d ms | Menu return total: %d ms" % [t_save - t0, t_net - t_save, Time.get_ticks_msec() - t0])


func _on_menu_start(mode: String, address: String, slot: String, new_game: bool, keep_outfit := true) -> void:
	var outfit := GameState.outfit.duplicate()
	var title := GameState.slot_title
	var err := ""
	match mode:
		"single":
			GameState.slot = slot if not slot.is_empty() else "einzelspieler"
			if new_game or not GameState.load_game():
				GameState.reset_new_game()
				GameState.slot_title = title if new_game else "Einzelspieler"
				GameState.save_game(true)
		"localserver", "client":
			if mode == "localserver":
				var started_err := start_local_server()
				if not started_err.is_empty():
					menu.show_error(started_err)
					return
				address = "127.0.0.1"
			var res := ""
			# ein frisch gestarteter Server braucht ein paar Sekunden
			for attempt in (8 if mode == "localserver" else 1):
				menu.show_error("Verbinde mit %s ..." % address)
				if mode == "localserver":
					await get_tree().create_timer(2.0).timeout
				err = Net.join(address, Net.join_password)
				if not err.is_empty():
					break
				res = await _wait_connect()
				if res == "":
					break
				Net.leave()
			if err.is_empty() and res != "":
				menu.show_error(res)
				return
	if not err.is_empty():
		menu.show_error(err)
		return
	if keep_outfit:
		GameState.outfit = outfit
	# nur Kleidung, die man in diesem Spielstand auch besitzt
	GameState.outfit = Outfit.sanitize(GameState.outfit)
	if mode != "single" and menu:
		# Mehrspieler: erst in die Lobby vor dem Gasthaus
		Net.send_outfit()
		Net.send_lobby_state("lobby", false)
		menu.show_lobby()
		return
	_close_menu()
	_start_game()


func _close_menu() -> void:
	if menu:
		menu.queue_free()
		menu = null
	if menu_stage:
		menu_stage.queue_free()
		menu_stage = null
	Settings.apply(get_tree())


## Lobby: "Spielen" gedrückt oder alle bereit
func _play_from_lobby() -> void:
	if not Net.connected_ok():
		menu.page_home()
		menu.show_error("Keine Verbindung mehr zum Server")
		return
	_close_menu()
	_start_game()


func _leave_lobby() -> void:
	Net.leave()
	MainMenu.load_figure()
	menu.page_home()


## Kleiderschrank im Spiel: Kamera schaut die eigene Figur von vorne an, daneben der Figur-Editor
func open_wardrobe() -> void:
	if _wardrobe_cam or not player:
		return
	Menus.close_all(hud)
	hud.visible = false
	player.input_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var fwd := Vector3(player.facing.x, 0, player.facing.z).normalized()
	if fwd.length() < 0.1:
		fwd = Vector3(0, 0, 1)
	var side := fwd.cross(Vector3.UP)
	_wardrobe_cam = Camera3D.new()
	add_child(_wardrobe_cam)
	var eye := player.global_position + fwd * 5.0 + side * 0.9 + Vector3.UP * 1.6
	_wardrobe_cam.look_at_from_position(eye, player.global_position + side * 0.9 + Vector3.UP * 1.1)
	_wardrobe_cam.make_current()
	player.model.rotation.y = atan2(fwd.x, fwd.z)
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	var ed := FigureEditor.new()
	layer.add_child(ed)
	ed.open(GameState.outfit)
	ed.changed.connect(func(o):
		GameState.outfit = o.duplicate()
		player.rebuild_model()
		player.model.rotation.y = atan2(fwd.x, fwd.z))
	ed.rotate.connect(func(d): player.model.rotate_y(d))
	ed.finished.connect(func(o, accepted):
		GameState.outfit = o.duplicate()
		player.rebuild_model()
		if accepted:
			Net.send_outfit()
			hud.toast("Neu eingekleidet", 1.5)
		layer.queue_free()
		_wardrobe_cam.queue_free()
		_wardrobe_cam = null
		rig.camera.make_current()
		hud.visible = true
		player.input_enabled = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED)


## Startet einen Server auf diesem PC (eigener Prozess ohne Fenster)
func start_local_server() -> String:
	var args := PackedStringArray()
	args.append("--headless")
	if not OS.has_feature("template"):
		args.append_array(["--path", ProjectSettings.globalize_path("res://")])
	args.append_array(["--", "--server"])
	var pid := OS.create_process(OS.get_executable_path(), args)
	if pid <= 0:
		return "Server konnte nicht gestartet werden"
	GameState.set_meta("local_server_pid", pid)
	return ""


func _wait_connect() -> String:
	var result := [""]
	var done := [false]
	var ok_cb := func(): done[0] = true
	var fail_cb := func(reason): result[0] = reason; done[0] = true
	Net.connected.connect(ok_cb, CONNECT_ONE_SHOT)
	Net.connection_failed.connect(fail_cb, CONNECT_ONE_SHOT)
	var t := 0.0
	while not done[0] and t < 8.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	if not done[0]:
		return "Keine Antwort vom Server"
	return result[0]


func _start_dedicated() -> void:
	landmarks.setup(world, self)
	spawner.setup(world, landmarks)
	_setup_hall()
	GameState.slot = "dedicated"
	if DebugTools.args.has("mptest"):
		GameState.slot = "mptest_server"  # Testlauf: eigener, frischer Spielstand
		DirAccess.remove_absolute("%s/mptest_server.json" % GameState.SAVE_DIR)
	GameState.load_game()
	var err := Net.start_dedicated()
	if not err.is_empty():
		push_error(err)
		get_tree().quit(1)
	missions.set_process(false)
	spawner.died_hook = _on_animal_died
	_sync_world()
	started = true


## Feuerwehrhaus Korpitsch und Glücksspiel
func _setup_hall() -> void:
	casino = Casino.new()
	casino.name = "Casino"
	casino.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(casino)
	var scene_hall := get_node_or_null("WorldOverlays/Shops/FeuerwehrhausKorpitsch") as FireHall
	if scene_hall != null:
		hall = scene_hall
		hall.setup_in_scene(self, world)
	else:
		var info := FireHall.find(world)
		if not info.is_empty():
			hall = FireHall.new()
			hall.name = "FeuerwehrhausKorpitsch"
			add_child(hall)
			hall.setup(self, world, info)
	casino.setup(self, hall)
	var scene_gh := get_node_or_null("WorldOverlays/Shops/GasthausPirtscher") as Gasthaus
	if scene_gh != null:
		gasthaus = scene_gh
		gasthaus.setup_in_scene(self, world)
	else:
		var g_info := Gasthaus.find(world)
		if not g_info.is_empty():
			gasthaus = Gasthaus.new()
			gasthaus.name = "GasthausPirtscher"
			add_child(gasthaus)
			gasthaus.setup(self, world, g_info)


## Hinsetzen (Bank, Pokertisch): Figur sitzt, Kamera bleibt frei
func sit_down(pos: Vector3, yaw: float) -> void:
	if seat != "":
		return
	sitting = true
	player.global_position = pos
	player.velocity = Vector3.ZERO
	player.input_enabled = false
	player.sitting = true
	player.model.rotation.y = yaw
	player.reset_physics_interpolation()
	hud.toast("[F] Aufstehen", 1.5)


func stand_up() -> void:
	if not sitting:
		return
	sitting = false
	player.sitting = false
	player.input_enabled = true
	player.global_position += player.facing * 0.6 + Vector3.UP * 0.3


func get_map_marker(marker_name: String) -> Marker3D:
	var overlays := get_node_or_null("WorldOverlays/MapMarkers")
	if overlays == null:
		return null
	var found := overlays.find_child(marker_name, true, false)
	if found is Marker3D and (found as Marker3D).visible:
		return found as Marker3D
	return null


func _start_game() -> void:
	started = true
	if Net.is_client():
		Net.send_lobby_state("game", false)
	hud.visible = true
	var sp: Dictionary = landmarks.spawn
	var look: Vector2 = sp.look
	var fb_player_pos: Vector3 = sp.pos
	var fb_player_yaw := atan2(-look.x, -look.y)
	var player_marker := get_map_marker("PlayerSpawn")
	if player_marker != null:
		fb_player_pos = player_marker.global_position
		fb_player_yaw = player_marker.global_rotation.y
	_default_player_pos = fb_player_pos
	_default_player_yaw = fb_player_yaw
	player = Player.new()
	player.name = "Spieler"
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	player.add_to_group("player_body")
	add_child(player)
	var p_xf := world.find_safe_spawn_transform(GameState.player_pos, GameState.player_rot_y, fb_player_pos, fb_player_yaw, 0.25)
	var spawn_yaw := p_xf.basis.get_euler().y
	var spawn_fwd := Vector3(-sin(spawn_yaw), 0.0, -cos(spawn_yaw)).normalized()
	player.global_position = p_xf.origin
	player.rotation.y = 0.0
	player.facing = spawn_fwd
	if player.model:
		player.model.rotation.y = atan2(spawn_fwd.x, spawn_fwd.z)
	player.reset_physics_interpolation()
	player.shot.connect(_on_shot)

	var scene_car := get_node_or_null("WorldOverlays/Vehicles/Pickup") as Truck
	if scene_car != null:
		car = scene_car
		if _default_car_xf == Transform3D.IDENTITY:
			_default_car_xf = car.global_transform
	else:
		car = Truck.new()
		car.name = "Pickup"
		add_child(car)
	car.world = world
	car.owner_name = GameState.player_name
	car.player_input = true
	if scene_car != null:
		car.rebuild()

	var scene_atv := get_node_or_null("WorldOverlays/Vehicles/ATV") as ATV
	if scene_atv != null:
		atv = scene_atv
		if _default_atv_xf == Transform3D.IDENTITY:
			_default_atv_xf = atv.global_transform
		atv.world = world
		var fb_atv_pos := _default_atv_xf.origin
		var fb_atv_yaw := _default_atv_xf.basis.get_euler().y
		var atv_saved: Dictionary = GameState.vehicles_state.get("atv", {})
		var atv_pos := GameState._v3_from_arr(atv_saved.get("pos", null))
		var atv_yaw := float(atv_saved.get("rot", fb_atv_yaw))
		atv.global_transform = world.find_safe_spawn_transform(atv_pos, atv_yaw, fb_atv_pos, fb_atv_yaw, 1.0, [atv.get_rid()])
		atv.reset_physics_interpolation()
		Animal.threats.append(atv)
	elif not landmarks.atv_spawn.is_empty():
		atv = ATV.new()
		atv.name = "ATV"
		atv.world = world
		add_child(atv)
		var fb_atv_pos: Vector3 = landmarks.atv_spawn.pos
		var fb_atv_yaw: float = landmarks.atv_spawn.yaw
		var atv_marker := get_map_marker("AtvSpawn")
		if atv_marker != null:
			fb_atv_pos = atv_marker.global_position
			fb_atv_yaw = atv_marker.global_rotation.y
		var atv_saved: Dictionary = GameState.vehicles_state.get("atv", {})
		var atv_pos := GameState._v3_from_arr(atv_saved.get("pos", null))
		var atv_yaw := float(atv_saved.get("rot", fb_atv_yaw))
		atv.global_transform = world.find_safe_spawn_transform(atv_pos, atv_yaw, fb_atv_pos, fb_atv_yaw, 1.0, [atv.get_rid()])
		atv.reset_physics_interpolation()
		Animal.threats.append(atv)
	car.process_mode = Node.PROCESS_MODE_PAUSABLE
	car.add_to_group("vehicle")
	var fb_car_pos: Vector3 = _default_car_xf.origin if scene_car != null else sp.car_pos
	var fb_car_yaw: float = _default_car_xf.basis.get_euler().y if scene_car != null else atan2(sp.car_dir.x, sp.car_dir.z)
	if scene_car == null:
		var car_marker := get_map_marker("CarSpawn")
		if car_marker == null:
			car_marker = get_map_marker("TruckSpawn")
		if car_marker != null:
			fb_car_pos = car_marker.global_position
			fb_car_yaw = car_marker.global_rotation.y
	var home_sp := home_driveway_spawn()
	if not home_sp.is_empty():
		fb_car_pos = home_sp.pos
		fb_car_yaw = float(home_sp.yaw)
	var my_wv: Dictionary = GameState.world_vehicles.get(GameState.effective_uid(), {})
	var tr_saved: Dictionary = my_wv if not my_wv.is_empty() else GameState.vehicles_state.get("truck", {})
	var tr_pos := GameState._v3_from_arr(tr_saved.get("pos", null))
	var tr_rot_v: Variant = tr_saved.get("rot", fb_car_yaw)
	var tr_yaw: float = float(tr_rot_v[1]) if (tr_rot_v is Array and (tr_rot_v as Array).size() >= 3) else float(tr_rot_v)
	if not my_wv.is_empty():
		if my_wv.has("fuel"):
			GameState.truck["fuel"] = float(my_wv.get("fuel", Truck.TANK))
		if my_wv.has("damage"):
			GameState.truck["damage"] = float(my_wv.get("damage", 0.0))
		if my_wv.has("paint"):
			GameState.truck["paint"] = int(my_wv.get("paint", 0))
	car.global_transform = world.find_safe_spawn_transform(tr_pos, tr_yaw, fb_car_pos, fb_car_yaw, 1.2, [car.get_rid()])
	car.reset_physics_interpolation()
	# Spawn-Sicherheitsabstand: niemals unter oder in Pickup/ATV spawnen (alte Saves!)
	for veh in [car, atv]:
		if veh != null and is_instance_valid(veh) and player.global_position.distance_to(veh.global_position) < 2.6:
			var clear_p: Vector3 = veh.global_position + veh.global_basis.x * 2.8
			clear_p.y = maxf(world.height_at(clear_p.x, clear_p.z), veh.global_position.y - 0.5) + 0.35
			player.global_position = clear_p
			player.reset_physics_interpolation()
			break
	if not car.has_meta("_cargo_lost_connected"):
		car.set_meta("_cargo_lost_connected", true)
		car.cargo_lost.connect(func(_n): hud.toast("Ladung verloren! (Spanngurte im Bauhaus)", 3.0))
	interactions.add(Vector3(0, 0.5, 0), 3.2, "Fahrzeug aufstellen [E]", func(): car.respawn_safe(fb_car_pos, fb_car_yaw), func(): seat == "" and car.global_basis.y.y < 0.65, car)
	interactions.add(Vector3(0, 0.9, 1.4), 2.2, "Werkzeugkoffer benutzen (-50% Schaden)", func(): use_repair_kit(), func(): return seat == "" and RepairLogic.needs_repair(float(GameState.truck.get("damage", 0.0))) and GameState.has("repair_kit"), car)
	interactions.add(Vector3(0, 0.9, 1.8), 2.0, func(): return "Fahrzeug-Schloss: %s" % Ownership.lock_label(GameState.vehicle_lock_mode), func(): _cycle_vehicle_lock(), func(): return seat == "", car)
	if not car.get_cargo_slots().is_empty():
		car.set_tarp(bool(GameState.truck.get("tarp", false)))
	interactions.add(Vector3(0, 0.9, -2.6), 2.2, func(): return "Ladeflächen-Plane abnehmen" if car.tarp_on else "Ladeflächen-Plane überziehen", func(): _toggle_tarp(car), func(): return seat == "" and not car.get_cargo_slots().is_empty(), car)
	refresh_parked_trucks()

	rig = CameraRig.new()
	rig.name = "Kamera"
	rig.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(rig)
	player.attach_camera(rig)
	rig.yaw = spawn_yaw
	rig.set_target(player, 1.65, 5.0, false, _foot_fp)
	if not GameState.about_to_save.is_connected(_sync_state_for_save):
		GameState.about_to_save.connect(_sync_state_for_save)

	Animal.threats.assign([player, car])
	spawner.players.assign([player])
	police = PoliceManager.new()
	police.name = "Polizei"
	police.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(police)
	police.setup(self, world, landmarks)
	missions.setup(self)
	missions._on_chapter_start()
	spawner.died_hook = _on_animal_died

	if hud.minimap.world == null:
		hud.minimap.setup(world)
		hud.big_map.setup(world, true)
		hud.pause_menu.setup(world, landmarks)
		hud.big_map.clicked.connect(func(p): set_waypoint(p))
		hud.big_map.teleport_requested.connect(func(p): dev_teleport_to(p))
		hud.dev_action.connect(func(kind): _on_dev_map_action(kind))
		hud.resume_requested.connect(func(): set_paused(false))
		hud.quit_requested.connect(func(): Net.quit_game())
		hud.save_requested.connect(func():
			GameState.save_game()
			hud.toast("Gespeichert: %s" % GameState.slot_title, 2.0))
		hud.menu_requested.connect(_return_to_menu)
		hud.shortcut_requested.connect(_on_pause_shortcut)
		Net.disconnected.connect(func(reason):
			if not started or DebugTools.active:
				return
			get_tree().paused = false
			hud.show_dialog("Verbindung getrennt", "%s.
Dein Fortschritt ist bis zur letzten Sicherung auf dem Server gespeichert." % reason, [["Zum Hauptmenü", _return_to_menu]]))
	hud.set_minimap(GameState.minimap_on)
	_sync_world()
	_setup_permanent_stills()
	for d in GameState.dead_animals:
		if typeof(d) == TYPE_DICTIONARY:
			Animal.spawn_saved_carcass(spawner, world, d)

	_setup_ambience()

	if not GameState.story.get("talked", false) and int(GameState.story.chapter) == 1:
		hud.toast("Willkommen in Saint Leonard! Sprich mit Tschauli (F).", 6.0)
	else:
		hud.toast("Willkommen zurück, %s!" % GameState.player_name, 4.0)
	if not DebugTools.active:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# ------------------------------------------------------------------ Eingaben

func _unhandled_input(event: InputEvent) -> void:
	if not started or Net.is_dedicated():
		return
	if event.is_action_pressed("pause"):
		if _aiming_cannon != null:
			_stop_cannon_aim()
		elif _placing != "":
			_stop_placing()
		elif hud.menus_open():
			Menus.close_all(hud)
		elif hud.map_open():
			hud.toggle_map()
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		else:
			set_paused(not get_tree().paused)
		return
	if get_tree().paused:
		return
	if hud.menus_open():
		return
	if _placing != "":
		_placing_input(event)
		return
	if _aiming_cannon != null:
		if event.is_action_pressed("interact"):
			get_viewport().set_input_as_handled()
			_stop_cannon_aim()
			return
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_G:
			get_viewport().set_input_as_handled()
			var e_copy := _aiming_cannon_entry
			_stop_cannon_aim()
			if not e_copy.is_empty():
				pick_up_placed(e_copy)
			return
		if event is InputEventMouseButton and event.pressed:
			get_viewport().set_input_as_handled()
			if player and player.hand and player.hand.has_method("lock_shoot"):
				player.hand.lock_shoot(0.25)
			if event.button_index == MOUSE_BUTTON_LEFT:
				_fire_cannon(_aiming_cannon)
				return
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				_stop_cannon_aim()
				return
	if player.passed_out > 0.0:
		return
	if event.is_action_pressed("interact"):
		_interact()
	elif event.is_action_pressed("toggle_help"):
		hud.toggle_help()
	elif event.is_action_pressed("map"):
		hud.toggle_map()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if hud.map_open() else Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("phone"):
		Phone.open(self)
	elif event.is_action_pressed("inventory"):
		Menus.inventory(self)
	elif event.is_action_pressed("toggle_view"):
		if seat == "":
			rig.toggle_view()
	elif event.is_action_pressed("minimap"):
		toggle_minimap()
	elif event.is_action_pressed("mute"):
		Voice.muted = not Voice.muted
		hud.toast("Mikrofon stumm" if Voice.muted else "Mikrofon an")
	elif event.is_action_pressed("lights"):
		if seat == "driver":
			var lt := seat_truck if seat_truck != null else car
			if lt != null:
				lt.set_lights(not lt.lights_on)
		elif seat == "":
			player.hand.toggle_flashlight()
	elif OS.is_debug_build() and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F8:
		_debug_give_test_kit()
		return
	elif OS.is_debug_build() and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F9:
		_debug_cycle_teleport()
		return
	elif seat == "driver":
		_vehicle_input(event)
	elif seat != "":
		_foot_input(event)
	elif seat == "":
		_foot_input(event)
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not hud.map_open():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


var _debug_tp_idx := 0


func _debug_give_test_kit() -> void:
	GameState.add_money(5000)
	var kit := [
		["still_pot", 1], ["still_condenser", 1], ["bottling_table", 1],
		["mash", 3], ["firewood", 3], ["empty_keg", 1], ["empty_bottle", 10],
	]
	var skipped: Array[String] = []
	for item in kit:
		var id: String = item[0]
		var qty: int = int(item[1])
		var before := GameState.count(id)
		GameState.give(id, qty)
		if GameState.count(id) < before + qty:
			skipped.append(Items.display(id))
	var keg := Placeables.model("moonshine_keg")
	add_child(keg)
	var kp := player.global_position + player.facing * 2.0
	keg.global_position = Vector3(kp.x, world.height_at(kp.x, kp.z), kp.z)
	if skipped.is_empty():
		hud.toast("Debug-Kit: +5000 €, Items & 10-l-Fass gespawnt", 3.5)
	else:
		var msg := "Debug-Kit: +5000 € & Fass gespawnt (kein Platz für: %s)" % ", ".join(skipped)
		print("[Debug F8] ", msg)
		hud.toast(msg, 4.5)


func _debug_cycle_teleport() -> void:
	var targets: Array = []
	if landmarks and not landmarks.pub.is_empty():
		var pd: Vector3 = landmarks.pub.door
		targets.append(["Gasthaus Pirtscher", pd + Vector3(0.0, 0.0, 8.0)])
	var bm := get_map_marker("Baumarkt")
	if bm != null:
		targets.append(["Bauhaus", bm.global_position + bm.global_basis.z * 10.0])
	if landmarks and not landmarks.spawn.is_empty():
		targets.append(["Startpunkt", landmarks.spawn.pos])
	if targets.is_empty():
		return
	var entry: Array = targets[_debug_tp_idx % targets.size()]
	_debug_tp_idx = (_debug_tp_idx + 1) % targets.size()
	var label: String = entry[0]
	var raw: Vector3 = entry[1]
	var tp := Vector3(raw.x, world.height_at(raw.x, raw.z) + 0.5, raw.z)
	if seat == "driver" and is_instance_valid(car):
		car.place_at(tp, car.global_basis.z)
	elif seat == "" and is_instance_valid(player):
		player.global_position = tp
		player.velocity = Vector3.ZERO
		player.reset_physics_interpolation()
	hud.toast("Teleport: %s" % label, 2.5)


func _foot_input(event: InputEvent) -> void:
	var slot_labels := {
		bolt_action = "Jagdgewehr (Hunting Rifle)",
		pistol = "Pistole",
		shotgun = "Schrotflinte",
		sniper = "Schweres Scharfschützengewehr",
		assault_rifle = "AK-47 Sturmgewehr",
		bazooka = "Bazooka / RPG",
		binoculars = "Fernglas",
		none = "Hände frei",
	}
	if event.is_action_pressed("slot_1"):
		_select_slot("bolt_action", slot_labels.bolt_action)
	elif event.is_action_pressed("slot_2"):
		_select_slot("pistol", slot_labels.pistol)
	elif event.is_action_pressed("slot_3"):
		_select_slot("assault_rifle", slot_labels.assault_rifle)
	elif event.is_action_pressed("slot_4"):
		_select_slot("shotgun", slot_labels.shotgun)
	elif event.is_action_pressed("slot_5"):
		_select_slot("sniper", slot_labels.sniper)
	elif event.is_action_pressed("slot_6"):
		_select_slot("bazooka", slot_labels.bazooka)
	elif event.is_action_pressed("slot_7"):
		_select_slot("binoculars", slot_labels.binoculars)
	elif event.is_action_pressed("slot_9"):
		_select_slot("none", slot_labels.none)
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and rig.first_person and not player.hand.aiming:
		var order := ["bolt_action", "pistol", "assault_rifle", "shotgun", "sniper", "bazooka", "binoculars", "none"].filter(func(s): return s == "none" or GameState.has(s))
		var i: int = order.find(player.hand.slot)
		var step := 1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
		var nxt: String = order[(i + step + order.size()) % order.size()]
		_select_slot(nxt, slot_labels[nxt])
	elif event.is_action_pressed("reload"):
		player.hand.try_reload()
	elif event.is_action_pressed("crouch"):
		player.toggle_crouch()
	elif event.is_action_pressed("smoke"):
		use_item("cigarettes")
	elif event.is_action_pressed("drink"):
		for id in ["beer", "schnaps", "moonshine"]:
			if GameState.has(id):
				use_item(id)
				break
	elif event.is_action_pressed("cargo"):
		_cargo_action()


func _select_slot(s: String, label: String) -> void:
	var err: String = player.hand.select(s)
	hud.toast(err if not err.is_empty() else label, 1.2)


func _sync_state_for_save() -> void:
	if player and is_instance_valid(player):
		if seat != "" and seat_truck != null and is_instance_valid(seat_truck):
			var exit_side := -1.0 if seat == "passenger" else 1.0
			var safe_p := seat_truck.global_position + seat_truck.global_basis.x * 2.6 * exit_side
			safe_p.y = maxf(world.height_at(safe_p.x, safe_p.z), seat_truck.global_position.y - 0.5) + 0.35
			GameState.player_pos = safe_p
		else:
			GameState.player_pos = player.global_position
		GameState.player_rot_y = rig.yaw if rig and is_instance_valid(rig) else atan2(-player.facing.x, -player.facing.z)
	var vs := {}
	if car and is_instance_valid(car):
		var ceul := car.global_transform.basis.get_euler()
		vs["truck"] = {
			pos = [car.global_position.x, car.global_position.y, car.global_position.z],
			rot = car.rotation.y,
			fuel = GameState.truck.get("fuel", Truck.TANK),
			damage = GameState.truck.get("damage", 0.0),
			cargo = GameState.truck.get("cargo", []),
		}
		GameState.world_vehicles[GameState.effective_uid()] = {
			owner_uid = GameState.effective_uid(),
			owner_name = GameState.player_name,
			vehicle_id = GameState.active_vehicle(),
			lock_mode = GameState.vehicle_lock_mode,
			pos = [car.global_position.x, car.global_position.y, car.global_position.z],
			rot = [ceul.x, ceul.y, ceul.z],
			fuel = float(GameState.truck.get("fuel", Truck.TANK)),
			damage = float(GameState.truck.get("damage", 0.0)),
			paint = int(GameState.truck.get("paint", 0)),
			cargo = GameState.truck.get("cargo", []),
			lights = car.lights_on,
		}
	if atv and is_instance_valid(atv):
		vs["atv"] = {
			pos = [atv.global_position.x, atv.global_position.y, atv.global_position.z],
			rot = atv.rotation.y,
		}
	GameState.vehicles_state = vs
	var da := []
	for node in get_tree().get_nodes_in_group("carcass"):
		var c := node as Carcass
		if c == null or c.sold or c.carried or c.get_parent() != spawner:
			continue
		da.append({
			species = c.species,
			male = c.male,
			net_id = c.net_id,
			pos = [c.global_position.x, c.global_position.y, c.global_position.z],
			rot = [c.rotation.x, c.rotation.y, c.rotation.z],
		})
	GameState.dead_animals = da


func _vehicle_input(event: InputEvent) -> void:
	var veh: Vehicle = seat_truck if seat_truck else car
	if veh == null:
		return
	if event.is_action_pressed("reset_vehicle"):
		var why := veh.can_flip()
		if why.is_empty():
			var sp: Dictionary = landmarks.spawn
			veh.respawn_safe(sp.car_pos, atan2(sp.car_dir.x, sp.car_dir.z))
		else:
			hud.toast(why, 1.5)
	elif event.is_action_pressed("horn"):
		veh.honk()
		Net.fx("horn", veh.global_position)
	elif event.is_action_pressed("radio"):
		hud.toast(veh.next_station())


func _on_pause_shortcut(kind: String) -> void:
	set_paused(false)
	match kind:
		"map":
			hud.toggle_map()
			if not DebugTools.active:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if hud.map_open() else Input.MOUSE_MODE_CAPTURED
		"inventory":
			Menus.inventory(self)
		"phone":
			Phone.open(self)


func set_paused(on: bool) -> void:
	get_tree().paused = on
	hud.show_pause(on)
	if on:
		GameState.save_game()
	elif player and player.hand and player.hand.has_method("lock_shoot"):
		player.hand.lock_shoot(0.22)
	if not DebugTools.active:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED


func toggle_minimap() -> void:
	GameState.minimap_on = not GameState.minimap_on
	hud.set_minimap(GameState.minimap_on)


func set_waypoint(p: Vector2) -> void:
	waypoint = p
	hud.minimap.waypoint = p
	hud.big_map.waypoint = p
	var clr := hud.root.find_child("ClearWaypoint", true, false) as Button
	if clr:
		clr.disabled = p == Vector2.INF


func _on_dev_map_action(kind: String) -> void:
	if not OS.is_debug_build():
		return
	match kind:
		"tp_dealer":
			if not landmarks.dealer.is_empty():
				var p: Vector3 = landmarks.dealer.door
				dev_teleport_to(Vector2(p.x, p.z))
		"tp_pub":
			var p: Vector3 = landmarks.pub.door
			dev_teleport_to(Vector2(p.x, p.z))
		"tp_gas":
			var p: Vector3 = landmarks.gas.pos
			dev_teleport_to(Vector2(p.x, p.z))
		"tp_house":
			if GameState.house >= 0 and house_nodes.has(GameState.house):
				var h: Node3D = house_nodes[GameState.house]
				var half: Vector2 = h.get_meta("half")
				var p: Vector3 = h.global_transform * Vector3(0, 0, half.y + 4.0)
				dev_teleport_to(Vector2(p.x, p.z))
			else:
				hud.toast("Du besitzt noch kein Haus (im Bauhaus kaufen)", 2.5)
		"tp_waypoint":
			if waypoint != Vector2.INF:
				dev_teleport_to(waypoint)
			else:
				hud.toast("Zuerst per Linksklick einen Wegpunkt setzen", 2.0)
		"dev_money":
			GameState.add_money(50000)
			hud.toast("Dev: +$50.000 (Kontostand: $%d)" % GameState.money, 2.5)


func dev_teleport_to(p2: Vector2) -> void:
	if not OS.is_debug_build() or world == null:
		return
	var target_y := world.height_at(p2.x, p2.y)
	var target := Vector3(p2.x, target_y + 0.5, p2.y)
	if seat != "" and seat_truck != null and is_instance_valid(seat_truck):
		var fwd := seat_truck.global_basis.z
		seat_truck.place_at(Vector3(p2.x, target_y + 1.0, p2.y), fwd)
	else:
		player.global_position = target
		player.velocity = Vector3.ZERO
		player.reset_physics_interpolation()
		if car != null and is_instance_valid(car):
			var cp := Vector3(p2.x + 4.5, world.height_at(p2.x + 4.5, p2.y) + 1.0, p2.y)
			car.place_at(cp, Vector3.FORWARD)
	if hud.map_open():
		hud.toggle_map()
	hud.toast("Teleportiert nach (%.0f, %.0f)" % [p2.x, p2.y], 2.0)


# ------------------------------------------------------------------ Interaktion [F]

func _car_door_dist() -> float:
	if not is_instance_valid(car):
		return INF
	var p := player.global_position
	return minf((car.global_transform * Vector3(1.25, 0.2, 0.4)).distance_to(p), (car.global_transform * Vector3(-1.25, 0.2, 0.4)).distance_to(p))


func _near_car_bed() -> bool:
	if not is_instance_valid(car) or not car.has_open_bed():
		return false
	var p := player.global_position
	var bed_center := car.to_global(Vector3(0.0, 0.0, -1.65))
	var tailgate := car.to_global(Vector3(0.0, 0.0, -2.85))
	var d_center := Vector2(bed_center.x - p.x, bed_center.z - p.z).length()
	var d_tail := Vector2(tailgate.x - p.x, tailgate.z - p.z).length()
	var d_bed := minf(d_center, d_tail)
	if d_bed > 2.8:
		return false
	return _car_door_dist() >= d_bed


func _interact() -> void:
	if sitting:
		if casino.at_poker:
			casino.leave_poker()
		stand_up()
		return
	if seat != "":
		exit_vehicle()
		return
	if carrying_friend_id > 0:
		Net.carry_friend_cmd(carrying_friend_id, "drop", player.global_position + player.facing * 1.2)
		carrying_friend_id = 0
		hud.toast("Freund abgelegt", 1.8)
		return
	if player.carrying:
		_drop_carried()
		return
	if not _current_interaction.is_empty():
		(_current_interaction.action as Callable).call()
		return
	# Einsteigen
	if atv and player.global_position.distance_to(atv.global_position) < ENTER_DISTANCE:
		enter_vehicle(atv, "driver")
		return
	if _car_door_dist() < 2.3:
		enter_vehicle(car, "driver")
		return
	for id in remote_trucks:
		var t: Truck = remote_trucks[id]
		if player.global_position.distance_to(t.global_position) < ENTER_DISTANCE:
			var r_info := _remote_vehicle_info(id)
			if not Ownership.can_ride_vehicle(r_info, GameState.effective_uid(), GameState.player_name):
				hud.toast("Privatbesitz – Fahrzeug abgeschlossen!", 2.2)
				return
			var seat_keys := t.get_seats().keys().filter(func(s): return s != "driver" and not t.occupants.has(s))
			if not seat_keys.is_empty():
				enter_vehicle(t, str(seat_keys[0]))
			return
	for pk in parked_trucks:
		var pt: Truck = parked_trucks[pk]
		if is_instance_valid(pt) and player.global_position.distance_to(pt.global_position) < ENTER_DISTANCE:
			var p_info: Dictionary = GameState.world_vehicles.get(pk, {})
			if not Ownership.can_ride_vehicle(p_info, GameState.effective_uid(), GameState.player_name):
				hud.toast("Privatbesitz – Fahrzeug abgeschlossen!", 2.2)
				return
			hud.toast("Geparktes Fahrzeug von %s" % str(p_info.get("owner_name", "?")), 2.0)
			return


## Was man gerade mit [F] tun kann (ohne Einsteigen)
func _update_interaction() -> String:
	_current_interaction = {}
	if sitting:
		return "[F] Aufstehen" + (" und auszahlen   (Pokertisch: Esc schließt das Fenster)" if casino.at_poker else "")
	if seat != "":
		return "[F] Aussteigen"
	if carrying_friend_id > 0:
		var rp_c: RemotePlayer = remote_players.get(carrying_friend_id)
		var cname: String = rp_c.player_name if rp_c != null else "Freund"
		if car and car.global_position.distance_to(player.global_position) < 4.5 and car.has_open_bed():
			return "[G] %s auf die Ladefläche laden   [F] Ablegen" % cname
		return "[F] %s ablegen" % cname
	if player.carrying:
		if car.global_position.distance_to(player.global_position) < 5.0 and not car.get_cargo_slots().is_empty():
			return "[G] Auf die Ladefläche laden   [F] Ablegen"
		return "[F] Ablegen"
	var door_d := _car_door_dist()
	var e := interactions.nearest(player.global_position)
	if not e.is_empty():
		var e_pos: Vector3 = e.node.global_transform * e.pos if e.node != null else e.pos
		var e_d := e_pos.distance_to(player.global_position)
		if door_d < 2.2 and door_d < e_d:
			var t := "[F] Einsteigen"
			if not car.cargo.is_empty():
				t += "   [G] Abladen"
			return t
		_current_interaction = e
		return "[F] " + Interactions.text_of(e)
	if _near_car_bed():
		_current_interaction = {action = func(): _toggle_straps(car)}
		var txt := "[F] Spanngurte lösen" if car.strapped else "[F] Spanngurte anbringen"
		if not car.cargo.is_empty():
			txt += "   [G] Abladen"
		return txt
	# Kadaver
	var c := _nearest_carcass(2.8)
	if c:
		return "[F] %s ausnehmen (halten)   [G] tragen" % c.display_name()
	var keg := _nearest_keg(2.8)
	if keg:
		return "[G] %s aufheben / tragen" % Items.display(str(keg.get_meta("kind", "moonshine_keg")))
	var uncons := _nearest_unconscious_friend(2.8)
	if uncons != null:
		return "[G] %s tragen (ohnmächtig)" % uncons.player_name
	if atv and player.global_position.distance_to(atv.global_position) < ENTER_DISTANCE:
		return "[F] Golf-Cart fahren / Einsteigen"
	if door_d < 2.2:
		var t := "[F] Einsteigen"
		if not car.cargo.is_empty():
			t += "   [G] Abladen"
		return t
	for id in remote_trucks:
		if player.global_position.distance_to(remote_trucks[id].global_position) < ENTER_DISTANCE:
			var r_info := _remote_vehicle_info(id)
			var rname: String = str(Net.peers.get(id, {name = "?"}).name)
			if not Ownership.can_ride_vehicle(r_info, GameState.effective_uid(), GameState.player_name):
				return "[F] Privatbesitz (%s) – abgeschlossen" % rname
			return "[F] Mitfahren bei %s" % rname
	for pk in parked_trucks:
		var pt: Truck = parked_trucks[pk]
		if is_instance_valid(pt) and player.global_position.distance_to(pt.global_position) < ENTER_DISTANCE:
			var p_info: Dictionary = GameState.world_vehicles.get(pk, {})
			var pname: String = str(p_info.get("owner_name", "?"))
			if not Ownership.can_ride_vehicle(p_info, GameState.effective_uid(), GameState.player_name):
				return "[F] Geparktes Fahrzeug (%s) – abgeschlossen" % pname
			return "[F] Geparktes Fahrzeug (%s)" % pname
	return ""


func _nearest_carcass(r: float) -> Carcass:
	var best: Carcass = null
	var bd := r
	for c in get_tree().get_nodes_in_group("carcass"):
		if c.carried or (car and c in car.cargo):
			continue
		var d: float = c.global_position.distance_to(player.global_position)
		if d < bd:
			bd = d
			best = c
	return best


func _nearest_keg(max_dist: float) -> Node3D:
	var best: Node3D = null
	var bd := max_dist
	for node in get_tree().get_nodes_in_group("carryable_keg"):
		var k := node as Node3D
		if k == null or k == player.carrying or (car and k in car.cargo):
			continue
		var d := k.global_position.distance_to(player.global_position)
		if d < bd:
			bd = d
			best = k
	return best


func _set_keg_carry_offset(keg: Node3D, on: bool) -> void:
	for child in keg.get_children():
		if child is Node3D and not child is CollisionObject3D:
			(child as Node3D).position.y = -0.65 if on else 0.0
			(child as Node3D).position.z = 0.28 if on else 0.0


func _nearest_unconscious_friend(r: float) -> RemotePlayer:
	var best: RemotePlayer = null
	var bd := r
	for id in remote_players:
		var rp: RemotePlayer = remote_players[id]
		if not is_instance_valid(rp) or (rp.flags & 8) == 0:
			continue
		var d: float = rp.global_position.distance_to(player.global_position)
		if d < bd:
			bd = d
			best = rp
	return best


func _cargo_action() -> void:
	if carrying_friend_id > 0:
		if car and car.global_position.distance_to(player.global_position) < 4.5 and car.has_open_bed():
			Net.carry_friend_cmd(carrying_friend_id, "load_bed", car.global_position)
			carrying_friend_id = 0
			hud.toast("Freund auf die Ladefläche geladen!", 2.2)
		else:
			hud.toast("Näher an den Pickup gehen", 1.5)
		return
	if player.carrying:
		if car.global_position.distance_to(player.global_position) < 5.0 and car.has_space():
			var n := player.carrying
			player.carrying = null
			if n.is_in_group("carryable_keg"):
				_set_keg_carry_offset(n, false)
			car.load_cargo(n)
			if n is Carcass:
				Net.carcass_removed((n as Carcass).net_id)
			hud.toast("Aufgeladen")
		elif player.carrying.is_in_group("carryable_keg"):
			_drop_carried()
			hud.toast("Fass abgestellt")
		return
	var c := _nearest_carcass(2.8)
	if c:
		c.set_carried(true)
		player.carrying = c
		player.hand.select("none")
		return
	var keg := _nearest_keg(2.8)
	if keg:
		_set_keg_carry_offset(keg, true)
		player.carrying = keg
		player.hand.select("none")
		hud.toast("Fass aufgenommen")
		return
	var uncons := _nearest_unconscious_friend(2.8)
	if uncons != null:
		carrying_friend_id = uncons.peer_id
		player.hand.select("none")
		Net.carry_friend_cmd(carrying_friend_id, "pickup", player.global_position)
		hud.toast("Du trägst %s" % uncons.player_name, 2.0)
		return
	if car.global_position.distance_to(player.global_position) < 5.0 and not car.cargo.is_empty():
		var n := car.unload_last()
		if n:
			if n.get_parent() != self:
				if n.get_parent():
					n.get_parent().remove_child(n)
				add_child(n)
			n.scale = Vector3.ONE
			if n is Carcass or n.is_in_group("carryable_keg"):
				if n is Carcass:
					(n as Carcass).set_carried(true)
				elif n.is_in_group("carryable_keg"):
					_set_keg_carry_offset(n, true)
				player.carrying = n
				player.hand.select("none")
			else:
				n.global_position = player.global_position + player.facing * 1.5


func _drop_carried() -> void:
	var c := player.carrying
	player.carrying = null
	if c is Carcass:
		c.set_carried(false)
		c.global_position = player.global_position + player.facing * 1.2 + Vector3.UP * 0.5
	elif c != null and is_instance_valid(c):
		if c.is_in_group("carryable_keg"):
			_set_keg_carry_offset(c, false)
			if car and is_instance_valid(car):
				car._set_child_colliders(c, 16, 0)
		var dp := player.global_position + player.facing * 1.2
		c.global_position = Vector3(dp.x, world.height_at(dp.x, dp.z), dp.z)
		c.rotation = Vector3(0.0, atan2(player.facing.x, player.facing.z), 0.0)


func _process_harvest(delta: float) -> void:
	var c := _nearest_carcass(2.8)
	var holding := Input.is_action_pressed("interact") and c != null and _current_interaction.is_empty() and seat == "" and player.carrying == null and not hud.menus_open()
	if holding and c == _harvest_target:
		_harvest_t += delta
		if not GameState.has("knife"):
			hud.toast("Dafür brauchst du ein Jagdmesser (Waffengeschäft)")
			_harvest_t = 0.0
		if _harvest_t >= 3.0:
			_harvest(c)
			_harvest_t = 0.0
	else:
		_harvest_target = c if holding else null
		_harvest_t = 0.0
	hud.set_progress(_harvest_t / 3.0)


func _harvest(c: Carcass) -> void:
	var loot := c.loot()
	var parts := []
	for id in loot:
		GameState.give(id, int(loot[id]))
		parts.append("%dx %s" % [loot[id], Items.display(id)])
	if c.species == "legend":
		missions.event("legend_killed")
	hud.toast("Ausgenommen: " + ", ".join(parts), 3.5)
	Net.carcass_removed(c.net_id)
	c.queue_free()


# ------------------------------------------------------------------ Fahrzeuge

var _foot_fp := true

func enter_vehicle(t: Vehicle, s: String) -> void:
	if seat == "":
		_foot_fp = rig.first_person
	seat = s
	seat_truck = t
	if spawner:
		var idx := spawner.players.find(player)
		if idx >= 0:
			spawner.players[idx] = t
	driving = s == "driver" and (t == car or t == atv)
	player.visible = false
	player.input_enabled = false
	player.process_mode = Node.PROCESS_MODE_DISABLED
	player.collision_layer = 0
	player.hand.select("none")
	player.hand.set_flashlight(false, false)
	player.hand.aiming = false
	if driving:
		t.driving = true
		t.player_input = true
		if t is ATV:
			(t as ATV).set_rider(true, GameState.outfit)
		if GameState.is_night():
			t.set_lights(true)
	Sfx.play_3d(t, Sfx.door(), -2.0)
	var seat_map: Dictionary = ATV.SEATS if t is ATV else ((t as Truck).get_seats() if t is Truck else Truck.SEATS)
	rig.seat_offset = seat_map.get(s, Vector3(0, 0.7, 0)) + Vector3(0, 0.6, 0)
	rig.set_target(t, 1.9, 6.5 if t is ATV else 9.0, true, false)
	rig.yaw = 0.0
	hud.set_driving(driving)


func exit_vehicle() -> void:
	var t := seat_truck
	if driving and absf(t.speed_kmh()) > 15.0:
		hud.toast("Zuerst langsamer werden!", 1.5)
		return
	if driving:
		t.driving = false
		t.set_lights(false)
		if t is ATV:
			(t as ATV).set_rider(false)
	var side := -1.0 if seat == "passenger" else 1.0
	var p := t.global_position + t.global_basis.x * 2.2 * side
	if seat.begins_with("bed"):
		p = t.global_position - t.global_basis.z * 3.5
	player.global_position = Vector3(p.x, maxf(world.height_at(p.x, p.z), t.global_position.y - 0.5) + 0.3, p.z)
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	Sfx.play_3d(t, Sfx.door(), -2.0, 1.1)
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	player.collision_layer = 2
	player.input_enabled = true
	player.visible = true
	seat = ""
	if spawner and seat_truck:
		var idx := spawner.players.find(seat_truck)
		if idx >= 0:
			spawner.players[idx] = player
	seat_truck = null
	driving = false
	rig.set_target(player, 1.65, 5.0, false, _foot_fp)
	hud.set_driving(false)
	_clear_vehicle_alerts()
	player.hand.select("none")


func truck_near(p: Vector3, r: float) -> bool:
	return car and car.global_position.distance_to(p) < r


func truck_has_game_near(p: Vector3, r: float) -> bool:
	if not truck_near(p, r):
		return false
	for n in car.cargo:
		if n is Carcass:
			return true
	return false


func _tick_permanent_stills(delta: float) -> void:
	if _permanent_stills.is_empty():
		return
	for ps in _permanent_stills.values():
		var entry: Dictionary = ps.get("entry", {})
		var d: Dictionary = entry.get("data", {})
		var left := int(d.get("batches_left", 0))
		if left <= 0:
			continue
		var dur := maxf(1.0, float(d.get("batch_duration", 45.0)))
		var elapsed := float(d.get("batch_elapsed", 0.0)) + delta
		while elapsed >= dur and left > 0:
			elapsed -= dur
			left -= 1
			d["batches_left"] = left
			d["ready_kegs"] = int(d.get("ready_kegs", 0)) + 1
			if left <= 0:
				d["mash"] = ""
				elapsed = 0.0
				refresh_placed(entry)
				if hud:
					hud.toast("Popcorn Sutton Brennerei fertig! (%d× 10-l-Bottich bereit)" % int(d["ready_kegs"]), 4.0)
			else:
				if hud:
					hud.toast("Popcorn Sutton Brennerei: 10-l-Bottich fertig (%d bereit, %d laufen noch)" % [int(d["ready_kegs"]), left], 3.0)
		d["batch_elapsed"] = elapsed


func _process_butcher_dropzones(dt: float) -> void:
	if landmarks == null or landmarks.butcher_zones.is_empty():
		return
	for n in get_tree().get_nodes_in_group("carcass"):
		if not (n is Carcass):
			continue
		var c := n as Carcass
		if c.sold or c.is_queued_for_deletion():
			continue
		if c.carried or c == player.carrying:
			c.set_meta("dropzone_t", 0.0)
			continue
		var in_zone: Dictionary = {}
		for z in landmarks.butcher_zones:
			var zp: Vector3 = z.node.global_position if (z.has("node") and is_instance_valid(z.node)) else z.pos
			if Vector2(c.global_position.x - zp.x, c.global_position.z - zp.z).length() <= 1.6 and absf(c.global_position.y - zp.y) < 2.5:
				in_zone = z
				break
		if in_zone.is_empty():
			c.set_meta("dropzone_t", 0.0)
			continue
		var t: float = float(c.get_meta("dropzone_t", 0.0)) + dt
		c.set_meta("dropzone_t", t)
		if t >= 0.3:
			c.sold = true
			c.remove_from_group("carcass")
			var val := c.sell_value()
			var cname := c.display_name()
			Net.carcass_removed(c.net_id)
			c.queue_free()
			GameState.add_money(val)
			hud.toast("+$%d — %s verkauft!" % [val, cname], 3.5)
			Sfx.play_2d(self, Sfx.jingle(false), -2.0)
			landmarks.flash_butcher_zone(in_zone)
			missions.event("sold_carcass")


func sell_single_carcass(c: Carcass, holder: Node) -> void:
	if not is_instance_valid(c) or c.sold or c.is_queued_for_deletion():
		return
	c.sold = true
	c.remove_from_group("carcass")
	var val := c.sell_value()
	if holder == player and player.carrying == c:
		player.carrying = null
	elif holder and "cargo" in holder:
		holder.cargo.erase(c)
	Net.carcass_removed(c.net_id)
	c.queue_free()
	GameState.add_money(val)
	hud.toast("GASTON: \"$%d. Ze texture... mon dieu!\"" % val, 3.0)
	missions.event("sold_carcass")


func sell_truck_cargo() -> void:
	var total := 0
	var count := 0
	if player.carrying is Carcass:
		var c := player.carrying as Carcass
		if not c.sold and not c.is_queued_for_deletion():
			c.sold = true
			c.remove_from_group("carcass")
			player.carrying = null
			total += c.sell_value()
			count += 1
			Net.carcass_removed(c.net_id)
			c.queue_free()
	var holders: Array = [car]
	for h in holders:
		for n in h.cargo.duplicate():
			if n is Carcass:
				var cc := n as Carcass
				if cc.sold or cc.is_queued_for_deletion():
					h.cargo.erase(n)
					continue
				cc.sold = true
				cc.remove_from_group("carcass")
				total += cc.sell_value()
				count += 1
				h.cargo.erase(n)
				Net.carcass_removed(cc.net_id)
				cc.queue_free()
	if count == 0:
		open_shop("butcher")
		return
	GameState.add_money(total)
	hud.toast("GASTON: \"$%d. Ze texture... mon dieu!\" (%d Stück)" % [total, count], 3.5)
	missions.event("sold_carcass")


func fuel_prompt() -> String:
	var need := int(ceil(car.tank_capacity() - float(GameState.truck.fuel)))
	return "Volltanken (%d l, $%d)" % [need, int(need * 1.85)]


func refuel() -> void:
	var cap := car.tank_capacity()
	var need := cap - float(GameState.truck.fuel)
	var cost := int(need * 1.85)
	if need < 1.0:
		hud.toast("Der Tank ist voll")
		return
	if not GameState.pay(cost):
		var liters := float(maxi(GameState.money, 0)) / 1.85
		GameState.pay(maxi(GameState.money, 0))
		GameState.truck.fuel = minf(cap, float(GameState.truck.fuel) + liters)
		hud.toast("Für %d l hat's gereicht" % int(liters))
		return
	GameState.truck.fuel = cap
	hud.toast("Vollgetankt: $%d" % cost)


func repair_prompt() -> String:
	var dmg := float(GameState.truck.get("damage", 0.0))
	if not RepairLogic.needs_repair(dmg):
		return ""
	return "Fahrzeug reparieren ($%d)" % RepairLogic.repair_cost(dmg)


func repair_at_gas_station() -> void:
	var dmg := float(GameState.truck.get("damage", 0.0))
	if not RepairLogic.needs_repair(dmg):
		hud.toast("Fahrzeug ist in Ordnung")
		return
	if Net.is_client():
		Net.request_repair(dmg)
		return
	var cost := RepairLogic.repair_cost(dmg)
	if not GameState.pay(cost):
		hud.toast("Zu wenig Geld ($%d benötigt)" % cost)
		return
	on_vehicle_repaired("Fahrzeug repariert! (-$%d)" % cost)


func on_vehicle_repaired(msg: String) -> void:
	GameState.truck["damage"] = 0.0
	if car and is_instance_valid(car):
		car.broken = false
		Sfx.play_3d(car, Sfx.repair_clank(), 0.0, randf_range(0.95, 1.05))
	_clear_vehicle_alerts()
	hud.toast(msg, 2.5)


func use_repair_kit() -> void:
	var dmg := float(GameState.truck.get("damage", 0.0))
	if not RepairLogic.needs_repair(dmg):
		hud.toast("Fahrzeug ist in Ordnung")
		return
	if not GameState.take("repair_kit"):
		hud.toast("Kein Werkzeugkoffer dabei")
		return
	var new_dmg := RepairLogic.apply_kit_repair(dmg)
	GameState.truck["damage"] = new_dmg
	if car and is_instance_valid(car):
		if new_dmg < 0.99:
			car.broken = false
			_clear_vehicle_alerts()
		Sfx.play_3d(car, Sfx.repair_clank(), 0.0, randf_range(0.95, 1.05))
	hud.toast("Not-Reparatur fertig (Schaden: %d%%)" % int(round(new_dmg * 100.0)), 2.5)


func on_carry_friend_evt(carrier_id: int, carrier_name: String, action: String, pos: Vector3) -> void:
	if player == null:
		return
	if action != "drop" and player.passed_out <= 0.0:
		return
	match action:
		"pickup":
			hud.toast("%s hebt dich auf!" % carrier_name, 2.2)
		"move":
			player.global_position = pos
			player.velocity = Vector3.ZERO
		"drop":
			player.global_position = Vector3(pos.x, world.height_at(pos.x, pos.z) + 0.3, pos.z)
			player.velocity = Vector3.ZERO
			player.reset_physics_interpolation()
			hud.toast("%s hat dich abgelegt" % carrier_name, 2.2)
		"load_bed":
			var rt: Truck = remote_trucks.get(carrier_id)
			if rt != null and is_instance_valid(rt):
				var bed_seats: Array = rt.get_seats().keys().filter(func(s): return str(s).begins_with("bed") and not rt.occupants.has(s))
				if not bed_seats.is_empty():
					enter_vehicle(rt, str(bed_seats[0]))
					hud.toast("%s hat dich auf die Ladefläche geladen!" % carrier_name, 2.5)


func use_jerrycan() -> void:
	if GameState.take("jerrycan"):
		GameState.truck.fuel = minf(car.tank_capacity(), float(GameState.truck.fuel) + 20.0)
		hud.toast("20 l nachgefüllt")


func tow_truck_to_player() -> void:
	var p := player.global_position + player.facing * 6.0
	var info := world.road_info(Vector2(p.x, p.z), 60.0)
	if info.tier != 0:
		p = Vector3(info.pos.x, 0, info.pos.y)
	car.place_at(p, Vector3(info.dir.x, 0, info.dir.y) if info.tier != 0 else player.facing)
	GameState.truck.fuel = maxf(float(GameState.truck.fuel), 10.0)
	GameState.truck.damage = 0.0
	car.broken = false
	_clear_vehicle_alerts()
	hud.toast("Pannenhilfe: Fahrzeug repariert & bereit (10 l im Tank)")


# ------------------------------------------------------------------ Läden, Häuser

func open_shop(id: String) -> void:
	missions.event("shop_open", {id = id})
	Menus.shop(self, id)


func _toggle_straps(v: Node3D) -> void:
	v.set_strapped(not v.strapped)
	Sfx.play_3d(v, Sfx.click(), -4.0, 0.7)
	hud.toast("Ladung festgezurrt" if v.strapped else "Gurte gelöst", 1.5)


func _toggle_tarp(v: Truck) -> void:
	v.set_tarp(not v.tarp_on)
	GameState.truck["tarp"] = v.tarp_on
	Sfx.play_3d(v, Sfx.click(), -4.0, 0.75)
	hud.toast("Ladeflächen-Plane übergezogen (Schmuggel verdeckt)" if v.tarp_on else "Ladeflächen-Plane abgenommen", 2.0)


func on_bought(item: String, _shop: String) -> void:
	missions.event("bought", {id = item})


func _clear_vehicle_alerts() -> void:
	if hud != null:
		hud.clear_alert_prefix("Motorschaden!")
		hud.clear_alert_prefix("Tank leer!")


func consume_sold_cargo(item_id: String, qty: int) -> void:
	if item_id != "moonshine_keg" or qty <= 0:
		return
	var left := qty
	if player != null and player.carrying != null and is_instance_valid(player.carrying) and str(player.carrying.get_meta("kind", "")) == "moonshine_keg":
		player.carrying.queue_free()
		player.carrying = null
		left -= 1
	if left > 0 and car != null and is_instance_valid(car):
		for i in range(car.cargo.size() - 1, -1, -1):
			var n: Node3D = car.cargo[i]
			if not is_instance_valid(n):
				car.cargo.remove_at(i)
				continue
			if str(n.get_meta("kind", "")) == "moonshine_keg":
				car.cargo.remove_at(i)
				n.queue_free()
				left -= 1
				if left <= 0:
					break


func on_sold(item: String, n: int, _shop: String) -> void:
	consume_sold_cargo(item, n)
	missions.event("sold", {id = item, n = n})


func open_dealer(initial_id := "") -> void:
	if landmarks.dealer.is_empty():
		return
	DealershipMenu.open(self, "dealer", landmarks.dealer.bay, float(landmarks.dealer.yaw), initial_id)


func home_driveway_spawn() -> Dictionary:
	if GameState.house < 0:
		return {}
	if house_nodes.has(GameState.house):
		var house: Node3D = house_nodes[GameState.house]
		var half: Vector2 = house.get_meta("half")
		var bay_pos: Vector3 = house.global_transform * Vector3(-2.2, 0.0, half.y + 5.0)
		bay_pos.y = world.height_at(bay_pos.x, bay_pos.z)
		return {pos = bay_pos, yaw = house.rotation.y + PI * 0.5}
	if landmarks != null and GameState.house < landmarks.plots.size():
		var pl: Dictionary = landmarks.plots[GameState.house]
		var pyaw := float(pl.yaw)
		var fwd := Vector3(sin(pyaw), 0.0, cos(pyaw))
		var rgt := Vector3(fwd.z, 0.0, -fwd.x)
		var p: Vector3 = pl.pos + fwd * 8.5 - rgt * 2.2
		p.y = world.height_at(p.x, p.z)
		return {pos = p, yaw = pyaw + PI * 0.5}
	return {}


func open_home_garage(pl_idx: int) -> void:
	if not house_nodes.has(pl_idx):
		return
	var hsp := home_driveway_spawn()
	var house: Node3D = house_nodes[pl_idx]
	var half: Vector2 = house.get_meta("half")
	var bay_pos: Vector3 = hsp.pos if not hsp.is_empty() else (house.global_transform * Vector3(-2.2, 0.0, half.y + 5.0))
	var bay_yaw: float = float(hsp.yaw) if not hsp.is_empty() else (house.rotation.y + PI * 0.5)
	DealershipMenu.open(self, "garage", bay_pos, bay_yaw)


func switch_active_vehicle(vid: String, spawn_pos := Vector3.INF, spawn_yaw := 0.0, fresh_buy := false) -> void:
	if not GameState.owns_vehicle(vid):
		return
	if seat != "":
		exit_vehicle()
	var new_spec := VehicleCatalog.get_spec(vid)
	var max_slots: int = (new_spec.get("cargo_slots", []) as Array).size()
	while car.cargo.size() > max_slots:
		var dropped := car.unload_last()
		if dropped:
			car._release_cargo_free(dropped)
			dropped.global_position = car.global_position + Vector3(randf_range(-2.0, 2.0), 0.6, randf_range(-2.0, 2.0))
	var old_model := GameState.active_vehicle()
	GameState.truck["model"] = vid
	var new_cap := float(new_spec.get("tank", Truck.TANK))
	if fresh_buy or old_model != vid:
		GameState.truck.fuel = minf(new_cap, maxf(float(GameState.truck.fuel), new_cap * 0.65))
		if fresh_buy:
			GameState.truck.fuel = new_cap
			GameState.truck.damage = 0.0
			car.broken = false
	car.rebuild()
	car.set_tarp(bool(GameState.truck.get("tarp", false)) and not car.get_cargo_slots().is_empty())
	if spawn_pos.is_finite():
		car.place_at(spawn_pos, Vector3(sin(spawn_yaw), 0.0, cos(spawn_yaw)))
	else:
		car.place_at(car.global_position, car.global_basis.z)
	refresh_home_parked_cars()


func refresh_home_parked_cars() -> void:
	if GameState.house < 0 or not house_nodes.has(GameState.house):
		return
	var house: Node3D = house_nodes[GameState.house]
	var old := house.get_node_or_null("HomeParkedCars")
	if old:
		for ch in old.get_children():
			interactions.remove_node(ch)
		interactions.remove_node(old)
		old.queue_free()
	var holder := Node3D.new()
	holder.name = "HomeParkedCars"
	house.add_child(holder)
	var half: Vector2 = house.get_meta("half")
	var parked_ids: Array = []
	var active := GameState.active_vehicle()
	for vid_raw in GameState.owned_vehicles:
		var vid := str(vid_raw)
		if vid != active:
			parked_ids.append(vid)
	var max_show := mini(parked_ids.size(), 4)
	# Sauber direkt VOR dem Haus nebeneinander aufgereiht (rechts neben der Einfahrt zur Haustür)
	for i in max_show:
		var vid: String = parked_ids[i]
		var spec := VehicleCatalog.get_spec(vid)
		var local_pos := Vector3(2.4 + float(i) * 2.75, 0.0, half.y + 4.6)
		var world_p := house.global_transform * local_pos
		world_p.y = world.height_at(world_p.x, world_p.z)
		var slot_root := Node3D.new()
		slot_root.name = "Parked_" + vid
		holder.add_child(slot_root)
		slot_root.global_position = world_p
		slot_root.rotation.y = 0.0
		var m := VehicleCatalog.make_showcase_model(vid, 1, true)
		slot_root.add_child(m)
		var sb := StaticBody3D.new()
		sb.position = Vector3(0, float(spec.get("height", 1.4)) * 0.5, 0)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(float(spec.get("width", 1.85)), float(spec.get("height", 1.4)), float(spec.get("length", 4.6)))
		cs.shape = bs
		sb.add_child(cs)
		slot_root.add_child(sb)
		var swap_pos := world_p
		var swap_yaw := house.rotation.y
		interactions.add(Vector3(0, 0.9, 0), 3.0, "%s nehmen (tauschen)" % str(spec.name), func():
			switch_active_vehicle(vid, swap_pos, swap_yaw)
			hud.toast("%s bereit zum Losfahren!" % str(spec.name), 2.0), null, slot_root)


func police_desk() -> void:
	hud.show_dialog("Inspektor Kasche", police.pay_open_fines(), [["OK", func(): pass]])


func buy_house(type_idx: int) -> void:
	var h: Dictionary = Items.HOUSES[type_idx]
	if GameState.house >= 0:
		hud.toast("Du hast schon ein Haus")
		return
	# freien Bauplatz nahe Saint Leonard nehmen
	var plot := -1
	for pl in landmarks.plots:
		if not GameState.houses.has(str(pl.idx)):
			plot = pl.idx
			break
	if plot < 0:
		hud.toast("Kein Bauplatz mehr frei")
		return
	if not GameState.pay(h.price):
		hud.toast("Zu wenig Geld")
		return
	GameState.house = plot
	Net.request_house(plot, type_idx)
	if Net.is_client():
		hud.toast("Kaufvertrag geht an die Gemeinde ...", 2.0)
		return
	_house_bought(plot, type_idx)


## Antwort des Servers auf einen Hauskauf
func on_house_result(plot: int, type_idx: int, ok: bool) -> void:
	if ok:
		_house_bought(plot, type_idx)
		return
	GameState.house = -1
	GameState.add_money(int(Items.HOUSES[type_idx].price))
	hud.show_dialog("Bauplatz vergeben", "Jemand war schneller (oder du hast schon ein Haus). Das Geld bekommst du zurück.", [["OK", func(): pass]])


func _house_bought(plot: int, type_idx: int) -> void:
	var h: Dictionary = Items.HOUSES[type_idx]
	missions.event("house")
	var pl: Dictionary = landmarks.plots[plot]
	set_waypoint(Vector2(pl.pos.x, pl.pos.z))
	hud.show_dialog("Haus gekauft", "%s auf Bauplatz %d gehört jetzt dir! Der Wegpunkt zeigt hin.\nMöbel gibt es im Bauhaus, an der Werkbank stellst du Trophäen, Kleidung und Grillfleisch her, im Bett schläfst du bis zum Morgen." % [h.name, plot + 1], [["Super", func(): pass]])


func refresh_plot(pl: Dictionary) -> void:
	var n: Node3D = pl.node
	for c in n.get_children():
		c.queue_free()
	interactions.remove_node(n)
	var key := str(pl.idx)
	if GameState.houses.has(key):
		var info: Dictionary = GameState.houses[key]
		var is_own: bool = Ownership.is_owner(info, GameState.effective_uid(), GameState.player_name)
		var can_enter: bool = Ownership.can_access_house(info, GameState.effective_uid(), GameState.player_name)
		var house := HouseBuilder.build(n, pl, int(info.type), str(info.owner), world, not can_enter)
		house_nodes[pl.idx] = house
		var half: Vector2 = house.get_meta("half")
		if is_own:
			var bench: Node3D = house.get_meta("bench")
			var bed: Node3D = house.get_meta("bed")
			interactions.add(Vector3(0, 1, 0.8), 2.2, "Werkbank", func(): Menus.inventory(self), null, bench)
			interactions.add(Vector3(0, 0.6, 0), 2.2, "Schlafen bis zum Morgen", func(): _sleep(), null, bed)
			var chest: Node3D = house.get_meta("chest")
			interactions.add(Vector3(0, 0.5, 0), 1.8, "Truhe öffnen", func(): ChestMenu.open(self, "Truhe", GameState.house_chest, func(): pass), null, chest)
			var my_pl_lock: int = pl.idx
			var cur_lock: String = str(info.get("lock_mode", Ownership.LOCK_OWNER))
			interactions.add(Vector3(0, 1.2, half.y + 0.5), 2.2, "Tür-Schloss: %s" % Ownership.lock_label(cur_lock), func():
				var nxt := Ownership.next_house_lock(str(GameState.houses.get(str(my_pl_lock), {}).get("lock_mode", Ownership.LOCK_OWNER)))
				Net.set_house_lock(my_pl_lock, nxt)
				hud.toast("Haus-Tür: %s" % Ownership.lock_label(nxt), 2.0), null, house)
			# Haus-Garage: Pfosten rechts vor der Haustür zum Auswählen/Spawnen eigener Fahrzeuge
			var gpost := Node3D.new()
			gpost.name = "HausGaragePfosten"
			gpost.position = Vector3(half.x + 1.2, 0.0, half.y + 1.2)
			house.add_child(gpost)
			var post_m := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(0.14, 1.4, 0.14)
			post_m.mesh = pm
			post_m.position = Vector3(0, 0.7, 0)
			post_m.material_override = Toon.solid(Color(0.28, 0.24, 0.20), false)
			gpost.add_child(post_m)
			var lbl := Label3D.new()
			lbl.text = "GARAGE"
			lbl.font_size = 36
			lbl.pixel_size = 0.006
			lbl.position = Vector3(0, 1.55, 0)
			lbl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			gpost.add_child(lbl)
			var my_pl: int = pl.idx
			interactions.add(Vector3(0, 1.0, 0), 2.8, "Haus-Garage: Fahrzeug wählen", func(): open_home_garage(my_pl), null, gpost)
			refresh_home_parked_cars()
		elif not can_enter:
			interactions.add(Vector3(0, 1.2, half.y + 0.5), 2.2, "Privatbesitz (%s) – abgeschlossen" % str(info.get("owner", "?")), func(): hud.toast("Privatbesitz – kein Zutritt!", 2.5), null, house)
	else:
		house_nodes.erase(pl.idx)
		landmarks.plot_sign(pl)


func inside_own_house(p: Vector3) -> bool:
	if GameState.house < 0 or not house_nodes.has(GameState.house):
		return false
	var h: Node3D = house_nodes[GameState.house]
	var local := h.global_transform.affine_inverse() * p
	var half: Vector2 = h.get_meta("half")
	return absf(local.x) < half.x and absf(local.z) < half.y and local.y > -1.0 and local.y < 7.0


func _sleep() -> void:
	hud.set_fade(1.0)
	var target := 7.0
	if GameState.time > target:
		GameState.day += 1
	GameState.time = target
	GameState.health = 100.0
	GameState.stamina = 100.0
	GameState.bac = 0.0
	GameState.save_game()
	await get_tree().create_timer(1.0).timeout
	hud.set_fade(0.0)
	hud.toast("Guten Morgen! Tag %d" % GameState.day, 3.0)


func wear(id: String) -> void:
	var msg := Outfit.wear(id)
	player.rebuild_model()
	Net.send_outfit()
	if msg != "":
		hud.toast(msg, 1.5)


func decorate_pub_trophy() -> void:
	pass


func start_festival() -> void:
	if _festival:
		return
	_festival = Node3D.new()
	add_child(_festival)
	var door: Vector3 = landmarks.pub.door
	_festival.global_position = door
	for k in 14:
		var a := TAU * k / 14.0
		var l := OmniLight3D.new()
		l.light_color = Color.from_hsv(k / 14.0, 0.7, 1.0)
		l.omni_range = 6.0
		l.light_energy = 2.0
		l.position = Vector3(cos(a) * 9.0, 3.0, sin(a) * 9.0)
		_festival.add_child(l)
		Placeables.box(_festival, Vector3(0.3, 0.3, 0.3), l.position, l.light_color)
	var r := Radio.new()
	r.max_distance = 30.0
	r.unit_size = 5.0
	_festival.add_child(r)
	r.next_station()
	for k in 5:
		var n := Npc.new("", {shirt = Color.from_hsv(randf(), 0.6, 0.8), hat = "hunter" if k % 2 == 0 else "cap"})
		_festival.add_child(n)
		n.position = Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
	hud.show_dialog("Das Fest!", "Ganz Saint Leonard feiert beim Gasthaus Pirtscher. Der Inspektor gibt auf, das Gasthaus bleibt offen. Prost!", [["Prost!", func(): pass]])


# ------------------------------------------------------------------ Konsum

func use_item(id: String) -> void:
	var it := Items.info(id)
	if not GameState.has(id):
		hud.toast("Keine %s mehr" % it.name)
		return
	var kind: String = {drink = "drink", smoke = "smoke", snus = "eat", food = "eat"}.get(it.kind, "")
	var effect := func():
		var msg := ""
		match it.kind:
			"drink": msg = GameState.drink(id)
			"smoke": msg = GameState.smoke()
			"snus": msg = GameState.take_snus()
			"food": msg = GameState.eat(id)
		if not msg.is_empty():
			hud.toast(msg, 2.5)
		if id == "beer" and randf() < 0.45:
			get_tree().create_timer(1.4).timeout.connect(func():
				Sfx.play_3d(player, Sfx.burp(), 2.0, randf_range(0.85, 1.1))
				GameState.make_noise(player.global_position, 35.0, "burp")
				Net.fx("burp", player.global_position)
				hud.toast("*Rülps*", 1.2))
		# zu viel: Ohnmacht
		if GameState.promille() >= 3.0 and player.passed_out <= 0.0:
			_pass_out("Zu viel Schnaps! Du bist umgekippt.")
	if seat == "" and rig.first_person and kind != "":
		if not player.hand.play_action(kind, effect):
			hud.toast("Gerade beschäftigt", 1.0)
	else:
		player.hand.action = kind
		effect.call()
		get_tree().create_timer(2.0).timeout.connect(func(): player.hand.action = "")


func _open_beer_crate(n: Node3D, entry: Dictionary) -> void:
	var beers: int = int(entry.data.get("beers", 0))
	var opts: Array = []
	if beers > 0:
		opts.append(["Bier direkt trinken (%d/12)" % beers, func():
			hud.close_dialog()
			var cur := int(entry.data.get("beers", 0))
			if cur <= 0:
				return
			var do_drink := func():
				var msg := GameState.drink("beer")
				if not msg.is_empty():
					hud.toast(msg, 2.5)
				if randf() < 0.45:
					get_tree().create_timer(1.4).timeout.connect(func():
						Sfx.play_3d(player, Sfx.burp(), 2.0, randf_range(0.85, 1.1))
						GameState.make_noise(player.global_position, 35.0, "burp")
						Net.fx("burp", player.global_position)
						hud.toast("*Rülps*", 1.2))
				if GameState.promille() >= 3.0 and player.passed_out <= 0.0:
					_pass_out("Zu viel Alkohol! Du bist umgekippt.")
			var started := false
			if seat == "" and rig.first_person and player and player.hand:
				started = player.hand.play_action("drink", do_drink)
			else:
				do_drink.call()
				started = true
			if not started:
				hud.toast("Gerade beschäftigt", 1.0)
				return
			cur -= 1
			entry.data["beers"] = cur
			if cur <= 0:
				interactions.remove_node(n)
				Net.request_remove(int(entry.uid))
				hud.toast("Letztes Bier aus der Kiste genommen!", 2.2)
			else:
				placed_changed(entry)])
		opts.append(["1 Bier einstecken", func():
			var cur := int(entry.data.get("beers", 0))
			if cur > 0:
				cur -= 1
				entry.data["beers"] = cur
				GameState.give("beer", 1)
				hud.toast("+1 Bier aus der Kiste", 1.8)
				if cur <= 0:
					interactions.remove_node(n)
					Net.request_remove(int(entry.uid))
				else:
					placed_changed(entry)
			hud.close_dialog()])
	opts.append(["Kiste wieder einpacken", func():
		var cur := int(entry.data.get("beers", 0))
		if cur >= 12:
			interactions.remove_node(n)
			pick_up_placed(entry)
			hud.toast("Festkiste (Bier) eingepackt", 2.0)
		else:
			if cur > 0:
				GameState.give("beer", cur)
			interactions.remove_node(n)
			Net.request_remove(int(entry.uid))
			hud.toast("Restliche %d Bier eingepackt" % cur, 2.0)
		hud.close_dialog()])
	opts.append(["Schließen", func(): hud.close_dialog()])
	hud.show_dialog("Festkiste (Bier)", "Flaschen übrig: %d / 12" % beers, opts)


func _start_death_screen() -> void:
	if _dead:
		return
	_dead = true
	_death_t = 5.0
	if seat != "":
		exit_vehicle()
	if _aiming_cannon != null:
		_stop_cannon_aim()
	if _placing != "":
		_stop_placing()
	Menus.close_all(hud)
	if player.carrying != null:
		_drop_carried()
	player.pass_out(6.0)
	Engine.time_scale = 0.45
	hud.show_wasted(true, 5, GameState.house >= 0 and house_nodes.has(GameState.house))


func _finish_respawn() -> void:
	_dead = false
	Engine.time_scale = 1.0
	hud.show_wasted(false)
	GameState.health = 100.0
	GameState.stamina = 100.0
	var loss: int = Economy.death_cash_loss(GameState.money)
	GameState.add_money(-loss)
	player.wake_up()
	player.velocity = Vector3.ZERO
	var spawn_pos := _default_player_pos
	var spawn_yaw := _default_player_yaw
	if GameState.house >= 0 and house_nodes.has(GameState.house):
		var h: Node3D = house_nodes[GameState.house]
		var half: Vector2 = h.get_meta("half")
		spawn_pos = h.global_transform * Vector3(0, 0, half.y + 4.0)
		spawn_yaw = h.global_rotation.y
	var r_xf := world.find_safe_spawn_transform(spawn_pos, spawn_yaw, _default_player_pos, _default_player_yaw, 0.25)
	player.global_position = r_xf.origin
	var ry := r_xf.basis.get_euler().y
	var fwd := Vector3(-sin(ry), 0.0, -cos(ry)).normalized()
	player.facing = fwd
	if player.model:
		player.model.rotation.y = atan2(fwd.x, fwd.z)
	if rig:
		rig.yaw = ry
		rig.pitch = -0.15
	player.reset_physics_interpolation()
	hud.toast("Wiederbelebt! (-$%d / 10%% Bargeld)" % loss, 3.0)


func _pass_out(text: String) -> void:
	if seat != "":
		exit_vehicle()
	hud.toast(text, 4.0)
	var dur: float = 25.0 if DebugTools.active else 150.0  # Q14: ~2,5 echte Minuten Ohnmacht
	player.pass_out(dur)
	var tw := create_tween()
	tw.tween_method(func(v): hud.set_fade(v), 0.0, 0.85, 2.0)
	tw.tween_interval(maxf(1.0, dur - 5.0))
	tw.tween_method(func(v): hud.set_fade(v), 0.85, 0.0, 3.0)
	GameState.bac = minf(GameState.bac, 0.2)


# ------------------------------------------------------------------ Aufstellen

func start_placing(id: String) -> void:
	_placing = id
	_ghost_rot = 0.0
	_ghost = Placeables.model(id)
	add_child(_ghost)
	for col_obj in _ghost.find_children("*", "CollisionObject3D", true, false):
		col_obj.queue_free()
	for col_sh in _ghost.find_children("*", "CollisionShape3D", true, false):
		col_sh.queue_free()
	for mi in _ghost.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).material_override as StandardMaterial3D
		if m:
			m = m.duplicate()
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color.a = 0.6
			m.next_pass = null
			(mi as MeshInstance3D).material_override = m
	hud.toast("[Maus links] aufstellen   [Mausrad] drehen   [Maus rechts / Esc] abbrechen", 5.0)


func _stop_placing() -> void:
	_placing = ""
	if _ghost:
		_ghost.queue_free()
	_ghost = null
	if player and player.hand and player.hand.has_method("lock_shoot"):
		player.hand.lock_shoot(0.22)


func _placing_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		get_viewport().set_input_as_handled()
		if player and player.hand and player.hand.has_method("lock_shoot"):
			player.hand.lock_shoot(0.22)
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP: _ghost_rot += 0.2
			MOUSE_BUTTON_WHEEL_DOWN: _ghost_rot -= 0.2
			MOUSE_BUTTON_RIGHT: _stop_placing()
			MOUSE_BUTTON_LEFT: _confirm_place()


func _ghost_transform() -> Transform3D:
	var ray := rig.aim_ray()
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(ray[0], ray[0] + ray[1] * 7.0, 1)
	var hit := space.intersect_ray(q)
	var pos: Vector3
	var basis := Basis(Vector3.UP, rig.yaw + PI + _ghost_rot)
	if hit:
		pos = hit.position
		if Placeables.is_wall_item(_placing) and absf(hit.normal.y) < 0.4:
			pos += hit.normal * 0.04
			basis = Basis.looking_at(-hit.normal, Vector3.UP)
			pos.y = maxf(pos.y, player.global_position.y + 1.2)
	else:
		pos = ray[0] + ray[1] * 5.0
		pos.y = world.height_at(pos.x, pos.z)
	return Transform3D(basis, pos)


func _confirm_place() -> void:
	var xf := _ghost_transform()
	var err := Placeables.check(_placing, xf.origin, self)
	if not err.is_empty():
		hud.toast(err, 3.0)
		return
	if not GameState.take(_placing):
		_stop_placing()
		return
	var data := {}
	var placed_type := _placing
	if _placing == "still_pot":
		placed_type = "still"
		data = {has_pot = true, has_condenser = false}
	elif _placing in ["frame", "frame_big"] and not GameState.photos.is_empty():
		data.photo = GameState.photos[-1]
	var e := {uid = GameState.new_uid(), type = placed_type, pos = [xf.origin.x, xf.origin.y, xf.origin.z],
		rot = xf.basis.get_euler().y, wall = Placeables.is_wall_item(placed_type), owner = GameState.player_name, data = data}
	if e.wall:
		var q := xf.basis.get_rotation_quaternion()
		e.quat = [q.x, q.y, q.z, q.w]
	Net.request_place(e)
	missions.event("placed", {type = placed_type})
	hud.toast("%s aufgestellt" % Items.display(_placing))
	var id := _placing
	_stop_placing()
	if GameState.has(id):
		start_placing(id)


func pick_up_placed(entry: Dictionary) -> void:
	GameState.give(entry.type)
	Net.request_remove(int(entry.uid))


func placed_changed(entry: Dictionary) -> void:
	refresh_placed(entry)
	if not entry.get("permanent", false):
		Net.update_placed(entry)


func refresh_placed(entry: Dictionary) -> void:
	var uid := int(entry.uid)
	var n: Node3D = placed_nodes.get(uid)
	if n == null and _permanent_stills.has(uid):
		n = _permanent_stills[uid].get("node") as Node3D
	if is_instance_valid(n) and entry.type == "still":
		_update_still_visual(n, entry)


func _setup_permanent_stills() -> void:
	var idx := 0
	for node in get_tree().get_nodes_in_group("permanent_still"):
		if not (node is Node3D) or not is_instance_valid(node):
			continue
		var n := node as Node3D
		var uid := -1000 - idx
		idx += 1
		var p := n.global_position
		var entry := {
			uid = uid,
			type = "still",
			permanent = true,
			owner = "",
			pos = [p.x, p.y, p.z],
			rot = n.rotation.y,
			data = {
				has_pot = true,
				has_condenser = true,
				mash = "",
				batches_left = 0,
				batch_elapsed = 0.0,
				batch_duration = 45.0,
				ready_kegs = 0,
				max_kegs = 5,
			},
		}
		_permanent_stills[uid] = {node = n, entry = entry}
		_update_still_visual(n, entry)
		var prompt_lbl := str(n.get("label")) if n.get("label") else "Brennkessel"
		interactions.add(Vector3(0, 1.2, 0.4), 4.5, prompt_lbl, func(): Menus.still(self, entry), null, n)


## Aufgestellte Dinge und Häuser mit GameState abgleichen
func _sync_world() -> void:
	var seen := {}
	for e in GameState.placed:
		if str(e.get("type", "")) in ["stand", "trailcam"]:
			continue
		var uid := int(e.uid)
		seen[uid] = true
		if not placed_nodes.has(uid):
			placed_nodes[uid] = _spawn_placed(e)
	for uid in placed_nodes.keys():
		if not seen.has(uid):
			var n: Node3D = placed_nodes[uid]
			if is_instance_valid(n):
				interactions.remove_node(n)
				n.queue_free()
			placed_nodes.erase(uid)
	if landmarks:
		for pl in landmarks.plots:
			var has_house := house_nodes.has(pl.idx)
			if has_house != GameState.houses.has(str(pl.idx)) or (not has_house and pl.node.get_child_count() == 0):
				refresh_plot(pl)
	# eigenes Haus merken (Mehrspieler)
	for k in GameState.houses:
		if Ownership.is_owner(GameState.houses[k], GameState.effective_uid(), GameState.player_name):
			GameState.house = int(k)
	refresh_parked_trucks()


func _spawn_placed(e: Dictionary) -> Node3D:
	var n := Placeables.model(e.type)
	n.set_meta("uid", int(e.uid))
	add_child(n)
	var pos := Vector3(e.pos[0], e.pos[1], e.pos[2])
	if e.get("wall", false) and e.has("quat"):
		n.global_transform = Transform3D(Basis(Quaternion(e.quat[0], e.quat[1], e.quat[2], e.quat[3])), pos)
	else:
		n.global_position = pos
		n.rotation.y = float(e.rot)
	var entry := e
	match e.type:
		"still":
			_update_still_visual(n, entry)
			interactions.add(Vector3(0, 1, 0), 3.0, "Brennkessel", func(): Menus.still(self, entry), null, n)
		"bottling_table":
			interactions.add(Vector3(0, 0.85, 0), 2.8, "Abfülltisch", func(): Menus.bottling_table(self, entry), null, n)
		"campfire":
			var fire := _fire_fx()
			n.add_child(fire)
			interactions.add(Vector3.ZERO, 2.5, "Feuerstelle", func():
				var meat_cnt := GameState.count("meat")
				var opts: Array = []
				if meat_cnt >= 1:
					opts.append(["Wildfleisch grillen (1x)", func():
						if GameState.take("meat", 1):
							GameState.give("meat_cooked", 1)
							hud.toast("Wildfleisch gegrillt")
						hud.close_dialog()])
				if meat_cnt > 1:
					opts.append(["Alles grillen (%dx)" % meat_cnt, func():
						if GameState.take("meat", meat_cnt):
							GameState.give("meat_cooked", meat_cnt)
							hud.toast("%dx Wildfleisch gegrillt" % meat_cnt)
						hud.close_dialog()])
				opts.append(["Feuerstelle löschen & abbauen", func():
					interactions.remove_node(n)
					Net.request_remove(int(entry.uid))
					hud.toast("Feuerstelle gelöscht & abgebaut")
					hud.close_dialog()])
				opts.append(["Schließen", func(): hud.close_dialog()])
				hud.show_dialog("Feuerstelle", "Rohes Wildfleisch: %d Stk.\nHinweis: Eine gelöschte Feuerstelle wird verbraucht." % meat_cnt, opts)
			, null, n)
		"cannon":
			n.rotation.x = float(e.get("data", {}).get("pitch", 0.0))
			interactions.add(Vector3(0, 0.6, 0.0), 3.2, func() -> String: return "Kanone verlassen" if _aiming_cannon == n else "Kanone bedienen", func(): _toggle_cannon_aim(n, entry), null, n)
		"crate":
			if not entry.has("data") or not (entry.data is Dictionary):
				entry.data = {}
			if not entry.data.has("beers"):
				entry.data["beers"] = 12
			var csb := StaticBody3D.new()
			var ccs := CollisionShape3D.new()
			var cbs := BoxShape3D.new()
			cbs.size = Vector3(0.8, 0.55, 0.6)
			ccs.shape = cbs
			ccs.position = Vector3(0.0, 0.275, 0.0)
			csb.add_child(ccs)
			n.add_child(csb)
			interactions.add(Vector3(0, 0.4, 0), 2.4, func() -> String: return "Festkiste Bier (%d/12)" % int(entry.data.get("beers", 0)), func(): _open_beer_crate(n, entry), null, n)
		"frame", "frame_big":
			_show_photo(n, e)
	if Items.info(e.type).kind == "furniture" and e.owner == GameState.player_name:
		interactions.add(Vector3(0, 0.5, 0), 1.6, "%s einpacken" % Items.display(e.type), func(): pick_up_placed(entry), null, n)
		interactions.add(Vector3(0, 0.8, 0), 1.6, "%s verschieben" % Items.display(e.type), func():
			pick_up_placed(entry)
			start_placing(entry.type), null, n)
	if e.type == "chest" and e.owner == GameState.player_name:
		if not e.data.has("items"):
			e.data.items = {}
		interactions.add(Vector3(0, 0.6, 0.3), 1.6, "Truhe öffnen", func(): ChestMenu.open(self, "Truhe", entry.data.items, func(): placed_changed(entry)), null, n)
	if e.type in ["frame", "frame_big"] and e.owner == GameState.player_name and GameState.photos.size() > 1:
		interactions.add(Vector3(0, 0, 0.2), 1.6, "Anderes Foto", func(): _next_photo(entry, n), null, n)
	return n


func _update_still_visual(n: Node3D, entry: Dictionary) -> void:
	var d: Dictionary = entry.get("data", {})
	var legacy := not d.has("has_pot") and not d.has("has_condenser")
	var has_pot := bool(d.get("has_pot", legacy))
	var has_cond := bool(d.get("has_condenser", legacy))
	var burning := has_pot and has_cond and not str(d.get("mash", "")).is_empty()
	var pot := n.get_node_or_null("StillPot")
	if pot:
		pot.visible = has_pot
	var cond := n.get_node_or_null("StillCondenser")
	if cond:
		cond.visible = has_cond
	var fire := n.get_node_or_null("StillPot/StillFire") as Node3D
	if fire:
		fire.visible = burning
		var light := fire.get_node_or_null("FireLight") as OmniLight3D
		if burning and light and not fire.has_meta("_flicker"):
			fire.set_meta("_flicker", true)
			var t := Timer.new()
			t.wait_time = 0.09
			t.autostart = true
			fire.add_child(t)
			t.timeout.connect(func():
				if is_instance_valid(light) and fire.visible:
					light.light_energy = randf_range(1.35, 1.85))


## Foto im Bilderrahmen anzeigen (klein oder groß)
func _show_photo(n: Node3D, e: Dictionary) -> void:
	for c in n.get_children():
		if c.has_meta("photo"):
			c.queue_free()
	if not e.data.has("photo"):
		return
	var img := Image.load_from_file(e.data.photo)
	if img == null:
		return
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.52, 0.37) if e.type == "frame" else Vector2(1.0, 0.7)
	q.mesh = qm
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	q.material_override = m
	q.position.z = 0.03
	q.set_meta("photo", true)
	n.add_child(q)


## Nächstes eigenes Foto in den Rahmen
func _next_photo(entry: Dictionary, n: Node3D) -> void:
	var list: Array = GameState.photos
	if list.is_empty():
		return
	var i: int = list.find(entry.data.get("photo", ""))
	entry.data.photo = list[(i + 1) % list.size()]
	_show_photo(n, entry)
	placed_changed(entry)


func _fire_fx() -> Node3D:
	var root := Node3D.new()
	var p := GPUParticles3D.new()
	p.amount = 40
	p.lifetime = 0.9
	p.position.y = 0.2
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 15.0
	pm.initial_velocity_min = 0.8
	pm.initial_velocity_max = 1.6
	pm.gravity = Vector3(0, 0.8, 0)
	pm.scale_min = 0.3
	pm.scale_max = 0.7
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.8, 0.2, 1.0))
	grad.set_color(1, Color(0.8, 0.1, 0.0, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.4, 0.4)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	q.material = m
	p.draw_pass_1 = q
	root.add_child(p)
	var l := OmniLight3D.new()
	l.position.y = 0.6
	l.light_color = Color(1.0, 0.6, 0.25)
	l.omni_range = 10.0
	l.light_energy = 2.0
	root.add_child(l)
	var s := AudioStreamPlayer3D.new()
	s.stream = Sfx.fire()
	s.autoplay = true
	s.unit_size = 3.0
	s.max_distance = 22.0
	s.volume_db = -6.0
	root.add_child(s)
	return root


func still_explode(entry: Dictionary) -> void:
	if entry.get("permanent", false):
		return
	var uid := int(entry.uid)
	var n: Node3D = placed_nodes.get(uid)
	if n == null and _permanent_stills.has(uid):
		n = _permanent_stills[uid].get("node") as Node3D
	var pos := Vector3(entry.pos[0], entry.pos[1], entry.pos[2])
	Net.fx("boom", pos)
	var boom := Node3D.new()
	add_child(boom)
	boom.global_position = pos
	Sfx.play_3d_distance(boom, Sfx.explosion(), Sfx.explosion_distant(), 8.0, 0.9, DistantAudio.BOOM_MAX_DIST, DistantAudio.BOOM_FAR_THRESHOLD)
	var flash := OmniLight3D.new()
	flash.light_color = Color(1, 0.6, 0.2)
	flash.omni_range = 30.0
	flash.light_energy = 8.0
	boom.add_child(flash)
	create_tween().tween_property(flash, "light_energy", 0.0, 1.5)
	# Rauchsäule, die man weit sieht
	var smoke := GPUParticles3D.new()
	smoke.amount = 60
	smoke.lifetime = 12.0
	smoke.visibility_aabb = AABB(Vector3(-20, 0, -20), Vector3(40, 120, 40))
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 8.0
	pm.initial_velocity_min = 5.0
	pm.initial_velocity_max = 8.0
	pm.gravity = Vector3(0.3, 0.2, 0)
	pm.scale_min = 3.0
	pm.scale_max = 7.0
	pm.color = Color(0.2, 0.2, 0.22, 0.7)
	smoke.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	q.material = m
	smoke.draw_pass_1 = q
	boom.add_child(smoke)
	get_tree().create_timer(300.0).timeout.connect(boom.queue_free)
	GameState.make_noise(pos, 1200.0, "shot")
	if player.global_position.distance_to(pos) < 8.0:
		GameState.damage(45.0)
		rig.shake(2.0)
		player.model.soot(90.0)
		player.knockdown(2.5, "Rußgesicht!")
	_apply_radial_blast(pos, 12.0, 280.0, false)
	if entry.get("permanent", false):
		entry.data["mash"] = ""
		entry.data["ready_at"] = 0.0
		refresh_placed(entry)
		return
	if is_instance_valid(n):
		interactions.remove_node(n)
	Net.request_remove(uid)
	# Alles im 5-m-Umkreis um die explodierte Anlage zerstören
	for pe in GameState.placed.duplicate():
		var e_uid := int(pe.get("uid", -1))
		if e_uid == uid:
			continue
		var ep := Vector3(float(pe.pos[0]), float(pe.pos[1]), float(pe.pos[2]))
		if ep.distance_to(pos) <= 5.0:
			var pn: Node3D = placed_nodes.get(e_uid)
			if is_instance_valid(pn):
				interactions.remove_node(pn)
			Net.request_remove(e_uid)
	for keg in get_tree().get_nodes_in_group("carryable_keg"):
		if keg is Node3D and keg.get_parent() != car and (keg as Node3D).global_position.distance_to(pos) <= 5.0:
			if player.carrying == keg:
				player.carrying = null
			keg.queue_free()
	if police:
		police.report_explosion(pos)
	hud.toast("BUMM! Der Kessel ist explodiert. Die Rauchsäule lockt die Polizei an!", 5.0)
	police.dispatch(pos, "Rauchsäule im Wald")


# ------------------------------------------------------------------ Schießen

func _on_shot(from: Vector3, dir: Vector3) -> void:
	Net.fx("shot", from)
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 700.0, 1 | 4 | 8 | 16 | 32)
	var excl: Array[RID] = [player.get_rid()]
	if seat_truck != null and is_instance_valid(seat_truck):
		excl.append(seat_truck.get_rid())
	q.exclude = excl
	var hit := space.intersect_ray(q)
	var impact_pt: Vector3 = hit.position if hit else from + dir * 200.0
	var r_noise: float = player.hand.current_noise_radius()
	Animal.notify_gunshot(get_tree(), from, impact_pt, r_noise, r_noise, player)
	_spawn_tracer(player.hand.muzzle_world_pos(from, dir, seat_truck), impact_pt, Color(1.0, 0.878, 0.333))
	# Schüsse im Ort rufen die Polizei
	if landmarks.near_village(Vector2(from.x, from.z)) and randf() < 0.5:
		police.dispatch(from, "Schüsse im Ortsgebiet")
	if not hit:
		return
	var col: Object = hit.collider
	_impact(hit.position, hit.normal)
	if col != null and col.has_meta("remote_peer_id"):
		var target_id := int(col.get_meta("remote_peer_id"))
		if Net.is_client() and target_id > 0:
			Net.friendly_fire_hit(target_id)
			hud.hitmarker()
		return
	if col != null and col.has_meta("important_npc"):
		var npc_node: Npc = col.get_meta("important_npc") as Npc
		if npc_node != null and npc_node.on_shot():
			hud.hitmarker()
			GameState.police_heat += 3.0
			if Net.is_client():
				Net.report_npc_penalty(npc_node.display_name)
			else:
				GameState.money = Economy.apply_npc_penalty(GameState.money)
				GameState.money_changed.emit(GameState.money)
				hud.toast("Strafe für Angriff auf %s: -€%d" % [npc_node.display_name, Economy.IMPORTANT_NPC_PENALTY], 3.5)
		return
	if player.hand.slot == "bazooka":
		_bazooka_blast(hit.position, 1.0, player.hand.current_damage(), col as Animal if col is Animal else null)
		return
	if col is Animal:
		var a := col as Animal
		var dmg := player.hand.current_damage()
		hud.hitmarker()
		if Net.is_client():
			Net.hit_animal(a.net_id, dmg, hit.position, dir)
		else:
			a.hit(dmg, hit.position, dir, player)
			if a.is_dead():
				hud.hitmarker(true)
				hud.toast("Waidmannsheil! %s erlegt" % Animal.SPECIES[a.species].name, 2.5)
	elif col is PoliceCar:
		GameState.police_heat += 2.0
		hud.toast("Du hast auf die Polizei geschossen!", 3.0)
	elif col is RigidBody3D:
		var rb := col as RigidBody3D
		if not rb.freeze:
			rb.sleeping = false
			var dmg := player.hand.current_damage()
			var force := clampf(dmg * 4.0, 120.0, 420.0) if rb is Vehicle else clampf(dmg * 0.85, 22.0, 110.0)
			rb.apply_impulse(dir * force, hit.position - rb.global_position)


func on_friendly_fire_hit(shooter_name: String) -> void:
	if player and seat == "":
		player.knockdown(3.0, "%s hat dich umgehauen!" % shooter_name)
	elif hud:
		hud.toast("%s hat dich angeschossen!" % shooter_name, 3.0)


func _toggle_cannon_aim(n: Node3D, entry: Dictionary) -> void:
	if _aiming_cannon == n:
		_stop_cannon_aim()
		return
	_aiming_cannon = n
	_aiming_cannon_entry = entry
	if player and player.hand and player.hand.has_method("lock_shoot"):
		player.hand.lock_shoot(0.25)
	hud.toast("Kanone bedienen (%d Kugeln): [LMB] Feuer | [G] Abbauen | [F]/[RMB] Beenden" % GameState.count("cannonball"), 2.8)


func _stop_cannon_aim() -> void:
	if _aiming_cannon != null and is_instance_valid(_aiming_cannon) and not _aiming_cannon_entry.is_empty():
		_aiming_cannon_entry.rot = _aiming_cannon.rotation.y
		if not _aiming_cannon_entry.has("data") or not (_aiming_cannon_entry.data is Dictionary):
			_aiming_cannon_entry.data = {}
		_aiming_cannon_entry.data.pitch = _aiming_cannon.rotation.x
		if Net.active():
			Net.place_object(_aiming_cannon_entry)
	_aiming_cannon = null
	_aiming_cannon_entry = {}


func _fire_cannon(n: Node3D) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var cd_until := float(n.get_meta("cd_until", 0.0))
	if now < cd_until:
		hud.toast("Kanone lädt nach (%.1fs)" % (cd_until - now), 1.2)
		return
	if not GameState.has("cannonball"):
		Sfx.play_3d(n, Sfx.click(), -2.0, 0.6)
		hud.toast("Keine Kanonenkugel im Inventar! (Waffengeschäft)", 2.4)
		return
	GameState.take("cannonball", 1)
	n.set_meta("cd_until", now + 3.0)
	var muzzle := n.to_global(Vector3(0.0, 0.58, 0.95))
	var dir := n.global_transform.basis.z.normalized()
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(muzzle, muzzle + dir * 400.0, 1 | 4 | 8 | 16)
	var exclude_rids: Array[RID] = []
	for ch in n.find_children("*", "CollisionObject3D", true, false):
		exclude_rids.append((ch as CollisionObject3D).get_rid())
	q.exclude = exclude_rids
	var hit := space.intersect_ray(q)
	var blast_pos: Vector3 = hit.position if hit else (muzzle + dir * 240.0)
	var direct_animal: Animal = hit.collider as Animal if (hit and hit.collider is Animal) else null
	Sfx.play_3d_distance(n, Sfx.cannon_fire(), Sfx.explosion_distant(), 8.0, 0.95, DistantAudio.BOOM_MAX_DIST, DistantAudio.BOOM_FAR_THRESHOLD)
	GameState.make_noise(n.global_position, 900.0, "shot")
	Animal.notify_gunshot(get_tree(), muzzle, blast_pos, 220.0, 220.0, player)
	_bazooka_blast(blast_pos, 2.6, 900.0, direct_animal)


func _update_cannon_lasers() -> void:
	var space := get_world_3d().direct_space_state
	var targets := get_tree().get_nodes_in_group("cannon")
	if targets.is_empty():
		return
	for node in targets:
		if not (node is Node3D) or not is_instance_valid(node):
			continue
		var c := node as Node3D
		if c != _ghost and c.global_position.distance_to(player.global_position) > 85.0:
			continue
		var beam := c.get_node_or_null("LaserBeam") as MeshInstance3D
		var dot := c.get_node_or_null("LaserDot") as MeshInstance3D
		if beam == null:
			continue
		var start_z := 0.85
		var muzzle := c.to_global(Vector3(0.0, 0.58, start_z))
		var dir := c.global_transform.basis.z.normalized()
		var q := PhysicsRayQueryParameters3D.create(muzzle, muzzle + dir * 250.0, 1 | 4 | 8 | 16)
		var exclude_rids: Array[RID]
		if c.has_meta("_laser_exclude_rids"):
			exclude_rids = c.get_meta("_laser_exclude_rids")
		else:
			exclude_rids = []
			for ch in c.find_children("*", "CollisionObject3D", true, false):
				exclude_rids.append((ch as CollisionObject3D).get_rid())
			c.set_meta("_laser_exclude_rids", exclude_rids)
		q.exclude = exclude_rids
		var hit := space.intersect_ray(q)
		var dist := muzzle.distance_to(hit.position) if hit else 250.0
		beam.scale = Vector3(1.0, 1.0, maxf(dist, 0.2))
		beam.position = Vector3(0.0, 0.58, start_z + dist * 0.5)
		if dot:
			dot.visible = not hit.is_empty()
			if hit:
				dot.position = Vector3(0.0, 0.58, start_z + dist)


func _bazooka_blast(pos: Vector3, scale_mult: float = 1.0, base_dmg: float = 550.0, direct_target: Animal = null) -> void:
	var sfx_node := Node3D.new()
	add_child(sfx_node)
	sfx_node.global_position = pos
	Sfx.play_3d_distance(sfx_node, Sfx.explosion(), Sfx.explosion_distant(), 6.0 + (3.0 if scale_mult > 1.2 else 0.0), 0.72 if scale_mult > 1.2 else 0.85, DistantAudio.BOOM_MAX_DIST, DistantAudio.BOOM_FAR_THRESHOLD)
	get_tree().create_timer(6.5).timeout.connect(func():
		if is_instance_valid(sfx_node):
			sfx_node.queue_free())
	if Net.connected_ok():
		Net.fx("boom", pos)
	if rig:
		rig.shake(1.8 * scale_mult)
	# Feuerball & Rauch-GPUParticles3D (One-Shot mit sauberem Cleanup)
	var p := GPUParticles3D.new()
	p.amount = int(28 * scale_mult)
	p.lifetime = 0.85 * clampf(scale_mult * 0.7, 1.0, 1.8)
	p.one_shot = true
	p.explosiveness = 0.95
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.6 * scale_mult
	pm.direction = Vector3.UP
	pm.spread = 180.0
	pm.initial_velocity_min = 3.5 * scale_mult
	pm.initial_velocity_max = 10.0 * scale_mult
	pm.gravity = Vector3(0, 2.5, 0)
	var s := SphereMesh.new()
	s.radius = 0.55 * scale_mult
	s.height = 1.1 * scale_mult
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color(1.0, 0.533, 0.067)  # #FF8811
	s.material = fm
	p.process_material = pm
	p.draw_pass_1 = s
	add_child(p)
	p.global_position = pos
	p.emitting = true
	get_tree().create_timer(p.lifetime + 0.65).timeout.connect(p.queue_free)

	# Druckwellen-Kugel (expandierendes Glow-Mesh)
	var wave := MeshInstance3D.new()
	var ws := SphereMesh.new()
	ws.radius = 1.0
	ws.height = 2.0
	var wm := StandardMaterial3D.new()
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.albedo_color = Color(1.0, 0.65, 0.2, 0.65)
	ws.material = wm
	wave.mesh = ws
	wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wave)
	wave.global_position = pos
	var wave_dur := 0.35 * clampf(scale_mult * 0.7, 1.0, 1.6)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(wave, "scale", Vector3.ONE * (7.5 * scale_mult), wave_dur)
	tw.tween_property(wm, "albedo_color:a", 0.0, wave_dur)
	tw.chain().tween_callback(wave.queue_free)

	var blast_r := 8.5 * scale_mult
	var any_hit := false
	var any_kill := false
	var killed_names: Array[String] = []
	for n in get_tree().get_nodes_in_group("animal"):
		if not (n is Animal) or not is_instance_valid(n):
			continue
		var a := n as Animal
		if a.is_dead():
			continue
		var body_pos := a.global_position + Vector3(0.0, 0.7 * float(a.info.size), 0.0)
		var dist := body_pos.distance_to(pos)
		if a != direct_target and dist >= blast_r:
			continue
		var d := body_pos - pos
		d = d.normalized() if d.length_squared() > 0.0001 else Vector3.FORWARD
		var falloff := 1.0 if a == direct_target else clampf(1.0 - (dist / blast_r) * 0.6, 0.4, 1.0)
		var dmg := base_dmg * falloff
		any_hit = true
		if Net.is_client():
			Net.hit_animal(a.net_id, dmg, body_pos, d)
		else:
			if a.hp <= dmg:
				a._last_die_impulse = clampf(9.0 * scale_mult, 8.0, 16.0)
			a.hit(dmg, body_pos, d, player)
			if a.is_dead():
				any_kill = true
				killed_names.append(str(Animal.SPECIES[a.species].name))
	if any_hit:
		hud.hitmarker(any_kill)
	if not killed_names.is_empty():
		hud.toast("Waidmannsheil! %s erlegt" % ", ".join(killed_names), 2.5)
	_apply_radial_blast(pos, 10.5 * scale_mult, 360.0 * scale_mult, true, scale_mult)


func _apply_radial_blast(pos: Vector3, radius: float, strength: float, knock_player := true, scale_mult: float = 1.0) -> void:
	var groups := ["carcass", "physics_prop", "carryable_keg", "vehicle"]
	for grp in groups:
		for n in get_tree().get_nodes_in_group(grp):
			if not (n is RigidBody3D):
				continue
			var rb := n as RigidBody3D
			if rb.freeze or (rb is Vehicle and (rb as Vehicle).puppet):
				continue
			var d := rb.global_position.distance_to(pos)
			if d > radius:
				continue
			var falloff := clampf(1.0 - d / radius, 0.15, 1.0)
			var away := (rb.global_position - pos)
			away.y = 0.0
			away = away.normalized() if away.length_squared() > 0.001 else Vector3.FORWARD
			rb.sleeping = false
			if rb is Vehicle:
				(rb as Vehicle).parking_brake = false
				rb.apply_central_impulse((away + Vector3.UP * 0.35).normalized() * strength * 4.5 * falloff)
				if rb is Truck and (rb as Truck).is_mine():
					GameState.truck.damage = minf(100.0, GameState.truck.damage + 35.0 * scale_mult * falloff)
				elif rb is PoliceCar:
					GameState.police_heat += 3.0
					hud.toast("Du hast auf die Polizei geschossen!", 3.0)
			else:
				var scaled := strength * clampf(rb.mass / 35.0, 0.25, 1.4) * falloff
				rb.apply_central_impulse((away + Vector3.UP * 0.65).normalized() * scaled)
	if knock_player and seat == "" and is_instance_valid(player):
		var pd := player.global_position.distance_to(pos)
		if pd < radius * 0.75:
			var pfall := clampf(1.0 - pd / (radius * 0.75), 0.2, 1.0)
			var paway := (player.global_position - pos)
			paway.y = 0.0
			paway = paway.normalized() if paway.length_squared() > 0.001 else Vector3.BACK
			player.velocity += (paway * 9.0 + Vector3.UP * 4.5) * pfall
			player.knockdown(1.8, "Druckwelle!")
			GameState.damage(clampf(42.0 * scale_mult * pfall, 8.0, 85.0))


func _spawn_tracer(from: Vector3, to: Vector3, col: Color) -> void:
	var dist := from.distance_to(to)
	if dist < 1.0:
		return
	var len := minf(dist, 28.0)
	var bm := BoxMesh.new()
	bm.size = Vector3(0.035, 0.035, len)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	bm.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var dir := (to - from).normalized()
	mi.global_position = from + dir * (len * 0.5)
	mi.look_at(to, Vector3.UP)
	get_tree().create_timer(0.06).timeout.connect(mi.queue_free)


func _impact(pos: Vector3, normal: Vector3) -> void:
	var p := GPUParticles3D.new()
	p.amount = 12
	p.lifetime = 0.6
	p.one_shot = true
	p.explosiveness = 1.0
	var pm := ParticleProcessMaterial.new()
	pm.direction = normal
	pm.spread = 35.0
	pm.initial_velocity_min = 2.0
	pm.initial_velocity_max = 4.0
	pm.scale_min = 0.1
	pm.scale_max = 0.25
	pm.color = Color(0.45, 0.38, 0.3)
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.3, 0.3)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	q.material = m
	p.draw_pass_1 = q
	add_child(p)
	p.global_position = pos
	p.emitting = true
	get_tree().create_timer(1.5).timeout.connect(p.queue_free)


func _on_animal_died(a: Animal, c: Carcass) -> void:
	if a.species == "legend":
		GameState.notify("Tschauli", "Der Riesenhirsch! Nimm ihn aus und bring uns das Geweih.")
	if Net.is_server():
		Net.animal_killed_on_server(a.net_id, a._last_die_dir)
	c.net_id = a.net_id


func take_photo() -> void:
	hud.visible = false
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	hud.visible = true
	DirAccess.make_dir_recursive_absolute("user://photos")
	var path := "user://photos/foto_%d.png" % Time.get_unix_time_from_system()
	img.save_png(path)
	GameState.photos.append(path)
	Sfx.play_2d(self, Sfx.shutter(), -2.0)
	hud.toast("Foto gespeichert (Fotorahmen im Bauhaus)")


# ------------------------------------------------------------------ Ablauf

var _safety_t := 0.0
var _amb_forest: AudioStreamPlayer
var _amb_swamp: AudioStreamPlayer
var _amb_village: AudioStreamPlayer
var _amb_weights := Vector3(1.0, 0.0, 0.0)


func _setup_ambience() -> void:
	if _amb_forest != null:
		return
	var bus := &"Ambience" if AudioServer.get_bus_index(&"Ambience") >= 0 else &"Master"
	for pair in [["AmbienceForest", Sfx.ambience()], ["AmbienceSwamp", Sfx.ambience_swamp()], ["AmbienceVillage", Sfx.ambience_village()]]:
		var p := AudioStreamPlayer.new()
		p.name = pair[0]
		p.stream = pair[1]
		p.bus = bus
		p.volume_db = -14.0 if pair[0] == "AmbienceForest" else -60.0
		p.autoplay = true
		add_child(p)
		if pair[0] == "AmbienceForest":
			_amb_forest = p
		elif pair[0] == "AmbienceSwamp":
			_amb_swamp = p
		else:
			_amb_village = p


func _update_ambience(pos2: Vector2, dt: float) -> void:
	if _amb_forest == null or world == null:
		return
	var in_swamp: bool = world.is_swamp(pos2)
	var v_info: Dictionary = world.nearest_place(pos2)
	var in_village := not in_swamp and (world.kind_at(pos2.x, pos2.y) == "residential" or float(v_info.get("dist", 9999.0)) < 160.0)
	var target := Vector3(0.0, 1.0, 0.0) if in_swamp else (Vector3(0.0, 0.0, 1.0) if in_village else Vector3(1.0, 0.0, 0.0))
	_amb_weights = _amb_weights.lerp(target, clampf(dt * 1.5, 0.0, 1.0))
	var base_gain := db_to_linear(-20.0 if seat != "" else -14.0)
	var players := [_amb_forest, _amb_swamp, _amb_village]
	var w := [_amb_weights.x, _amb_weights.y, _amb_weights.z]
	for i in 3:
		var g: float = base_gain * float(w[i])
		players[i].volume_db = -60.0 if g < 0.001 else linear_to_db(g)


func _process(delta: float) -> void:
	if not started or Net.is_dedicated() or get_tree().paused:
		return
	_dropzone_t += delta
	if _dropzone_t >= 0.2:
		_process_butcher_dropzones(_dropzone_t)
		_dropzone_t = 0.0
	_tick_permanent_stills(delta)
	if seat != "" and seat != "driver" and player != null and player.hand != null:
		player.hand.process_hand(delta, not hud.menus_open() and not hud.map_open() and player.passed_out <= 0.0, false, false)
	if carrying_friend_id > 0:
		var rp_carry: RemotePlayer = remote_players.get(carrying_friend_id)
		if rp_carry == null or not is_instance_valid(rp_carry) or (rp_carry.flags & 8) == 0:
			carrying_friend_id = 0
		else:
			_carry_friend_sync_t -= delta
			if _carry_friend_sync_t <= 0.0:
				_carry_friend_sync_t = 0.1
				Net.carry_friend_cmd(carrying_friend_id, "move", player.global_position + Vector3(0.0, 0.85, 0.0) - player.facing * 0.4)
	_safety_t -= delta
	var run_safety := _safety_t <= 0.0
	if run_safety:
		_safety_t = 0.1
		# Sicherheitsnetz: niemand fällt durch die Welt
		if seat == "":
			var pg := world.height_at(player.global_position.x, player.global_position.z)
			if player.global_position.y < pg - 4.0:
				player.global_position.y = pg + 1.0
		if is_instance_valid(car):
			var cg := world.height_at(car.global_position.x, car.global_position.z)
			if car.global_position.y < cg - 4.0:
				car.place_at(car.global_position, car.global_basis.z)
	# Gesundheit / GTA-III Death-Screen & 5s Auto-Respawn
	if _dead:
		var real_dt := delta / maxf(Engine.time_scale, 0.05)
		_death_t -= real_dt
		if _death_t <= 3.5 and Engine.time_scale < 0.99:
			Engine.time_scale = 1.0
		if rig:
			rig.yaw += real_dt * 0.22
		if _death_t <= 0.0:
			_finish_respawn()
		else:
			hud.show_wasted(true, ceili(_death_t), GameState.house >= 0 and house_nodes.has(GameState.house))
	elif GameState.health <= 0.0:
		_start_death_screen()
	if _placing != "" and _ghost:
		_ghost.global_transform = _ghost_transform()
		var ok := Placeables.check(_placing, _ghost.global_position, self).is_empty()
		hud.set_prompt("Aufstellen: %s%s" % [Items.display(_placing), "" if ok else "  (hier nicht erlaubt)"])
	elif _aiming_cannon != null:
		if not is_instance_valid(_aiming_cannon) or player.global_position.distance_to(_aiming_cannon.global_position) > 5.0:
			_stop_cannon_aim()
			hud.set_prompt(_update_interaction() if player.passed_out <= 0.0 else "")
		else:
			_aiming_cannon.rotation.y = rig.yaw + PI
			_aiming_cannon.rotation.x = clampf(-rig.pitch, -0.45, 0.35)
			hud.set_prompt("Kanone bedienen: [LMB] Abfeuern  |  [G] Abbauen  |  [F] / [RMB] Verlassen")
	else:
		_interact_t -= delta
		if _interact_t <= 0.0:
			_interact_t = 0.08
			_cached_prompt = _update_interaction() if player.passed_out <= 0.0 else ""
		hud.set_prompt(_cached_prompt)
	_update_cannon_lasers()
	_process_harvest(delta)

	var focus: Node3D = seat_truck if seat != "" else player
	var pos2 := Vector2(focus.global_position.x, focus.global_position.z)
	_update_ambience(pos2, delta)
	var head: Vector3 = seat_truck.global_basis.z if seat != "" else player.facing
	hud.minimap.player_pos = pos2
	hud.minimap.heading = Vector2(head.x, head.z)
	hud.minimap.center = pos2
	if hud.map_open():
		hud.big_map.player_pos = pos2
		hud.big_map.heading = Vector2(head.x, head.z)
	_place_timer -= delta
	if _place_timer <= 0.0:
		var other_m := _other_markers()
		var gps_ok := _gps_allowed()
		for m in [hud.minimap, hud.big_map]:
			m.others = other_m
			m.show_route = gps_ok
		_place_timer = 0.4
		_update_place(pos2)
	if run_safety:
		hud.update_status()
	hud.set_view(rig.first_person, player.hand.aiming, player.hand.slot, seat != "")
	if seat == "driver":
		var drv_v: Vehicle = seat_truck if is_instance_valid(seat_truck) else car
		var drv_cap := (drv_v as Truck).tank_capacity() if drv_v is Truck else Truck.TANK
		hud.set_speed(drv_v.speed_kmh(), GameState.truck.fuel, GameState.truck.damage, WorldBuilder.TIER_NAMES[drv_v.surface.tier] + (" (matschig)" if GameState.wetness > 0.4 and drv_v.surface.tier != 1 and drv_v.surface.tier != 2 else ""), drv_v.top_speed_kmh, drv_cap)
		if GameState.truck.fuel <= 0.0:
			hud.set_alert("Tank leer! Reservekanister oder Pannenhilfe (Handy)")
		elif car.broken:
			hud.set_alert("Motorschaden! Tankstelle, Werkzeugkoffer oder Pannenhilfe (Handy)")
		else:
			_clear_vehicle_alerts()
	else:
		_clear_vehicle_alerts()
	if waypoint != Vector2.INF and pos2.distance_to(waypoint) < 15.0:
		set_waypoint(Vector2.INF)
		hud.toast("Ziel erreicht")


## Im Auto mit Beifahrer sieht nur der Beifahrer das Navi (Rallye-Ansage)
func _gps_allowed() -> bool:
	if seat != "driver":
		return true
	for id in remote_players:
		var rp: RemotePlayer = remote_players[id]
		if rp.seat_owner == Net.my_id() and rp.seat == "passenger":
			return false
	return true


func _other_markers() -> Array:
	var out := []
	for id in remote_players:
		var rp: RemotePlayer = remote_players[id]
		out.append([Vector2(rp.global_position.x, rp.global_position.z), rp.player_name])
	var lp := spawner.legend_pos()
	if lp != Vector3.INF and GameState.story.get("talked", false):
		out.append([Vector2(lp.x, lp.z) + Vector2(60, -40), "Riesenhirsch gesichtet?"])
	return out


func _update_place(p: Vector2) -> void:
	var poi := world.nearest_poi(p)
	var road := world.road_info(p, 15.0)
	var place := world.nearest_place(p)
	var title: String = place.name
	if title in ["Riegersdorf", "Sankt Leonhard bei Siebenbrünn"]:
		title = "Saint Leonard (%s)" % ("Riegersdorf" if title == "Riegersdorf" else "St. Leonhard")
	if p.distance_to(landmarks.city_center) < 700.0:
		title = "Die Stadt (Fürnitz)"
	if hall and Vector2(hall.global_position.x, hall.global_position.z).distance_to(p) < 30.0:
		title = "Feuerwehrhaus Korpitsch"
	var sub := ""
	if poi.dist < 45.0:
		title = poi.name
		sub = place.name
	if road.tier != 0:
		var rn: String = road.name if not road.name.is_empty() else WorldBuilder.TIER_NAMES[road.tier]
		if rn != sub and rn != title:
			sub = rn if sub.is_empty() else "%s, %s" % [rn, sub]
	elif landmarks.in_mountains(p):
		sub = "Südberge (Bären!)"
	var to_border := world.border_distance(p)
	if to_border < 60.0:
		sub = "Achtung: Grenze der Spielwelt"
	hud.set_place(title, sub, to_border < 60.0)


# ------------------------------------------------------------------ Mehrspieler

func send_net_state() -> void:
	if not started or not player:
		return
	var flags := 0
	if seat != "":
		flags |= 1
	if player.crouched:
		flags |= 2
	if player.hand.aiming:
		flags |= 4
	if player.passed_out > 0.0:
		flags |= 8
	var owner_id := 0
	if seat_truck == car and seat != "":
		owner_id = Net.my_id()
	else:
		for id in remote_trucks:
			if remote_trucks[id] == seat_truck:
				owner_id = id
	var seat_map_net: Dictionary = ATV.SEATS if seat_truck is ATV else ((seat_truck as Truck).get_seats() if seat_truck is Truck else Truck.SEATS)
	var pos: Vector3 = seat_truck.global_transform * seat_map_net.get(seat, Vector3.ZERO) if seat != "" else player.global_position
	Net.pstate.rpc(pos, rig.yaw if rig.first_person else atan2(player.facing.x, player.facing.z), rig.pitch, flags, owner_id, seat)
	var cargo := []
	for n in car.cargo:
		cargo.append(n.species if n is Carcass else str(n.get_meta("kind", "crate")))
	var look := {
		model = GameState.active_vehicle(),
		paint = GameState.truck.paint,
		lights = car.lights_on,
		cargo = cargo,
		lock_mode = GameState.vehicle_lock_mode,
		fuel = float(GameState.truck.get("fuel", Truck.TANK)),
		damage = float(GameState.truck.get("damage", 0.0)),
	}
	Net.vstate.rpc(car.global_transform, car.linear_velocity, look)


## Eigene Polizeiautos an die anderen (sie sehen Streifen und Verfolgungen)
func send_police_state() -> void:
	if not police:
		return
	var cars := []
	for c in police.patrols:
		if is_instance_valid(c) and cars.size() < 4:
			cars.append([c.global_transform, c.siren_on])
	if police.checkpoint_car and is_instance_valid(police.checkpoint_car):
		cars.append([police.checkpoint_car.global_transform, police.checkpoint_car.siren_on])
	Net.police_state(cars)


## Polizeiautos eines anderen Spielers anzeigen
func on_remote_police(id: int, cars: Array) -> void:
	var list: Array = remote_police.get(id, [])
	while list.size() < cars.size():
		var c := PoliceCar.new()
		c.world = world
		c.puppet = true
		c.mode = PoliceCar.Mode.PARKED
		add_child(c)
		c.remove_from_group("police")
		list.append(c)
	while list.size() > cars.size():
		list.pop_back().queue_free()
	for i in cars.size():
		var c: PoliceCar = list[i]
		var xf: Transform3D = cars[i][0]
		c.puppet_to(xf)
		c.set_siren(bool(cars[i][1]))
	remote_police[id] = list


## Schuss, Hupe, Explosion, Rülpser eines anderen Spielers
func on_fx(kind: String, pos: Vector3) -> void:
	net_stats[kind] = net_stats.get(kind, 0) + 1
	if not started:
		return
	var n := Node3D.new()
	add_child(n)
	n.global_position = pos
	match kind:
		"shot":
			Sfx.play_3d_distance(n, Sfx.gunshot(), Sfx.gunshot_distant(), 4.0, randf_range(0.95, 1.05), DistantAudio.SHOT_MAX_DIST, DistantAudio.SHOT_FAR_THRESHOLD)
			Animal.notify_gunshot(get_tree(), pos, pos, 100.0, 100.0, null)
			var flash := OmniLight3D.new()
			flash.light_color = Color(1.0, 0.8, 0.4)
			flash.omni_range = 6.0
			flash.light_energy = 4.0
			n.add_child(flash)
			create_tween().tween_property(flash, "light_energy", 0.0, 0.1)
		"horn":
			Sfx.play_3d(n, Sfx.horn(), 2.0, 1.0, &"SFX", 120.0, 10.0)
		"burp":
			Sfx.play_3d(n, Sfx.burp(), 2.0, 1.0, &"SFX", 18.0, 3.0)
		"boom":
			Sfx.play_3d_distance(n, Sfx.explosion(), Sfx.explosion_distant(), 10.0, 1.0, DistantAudio.BOOM_MAX_DIST, DistantAudio.BOOM_FAR_THRESHOLD)
			var light := OmniLight3D.new()
			light.light_color = Color(1, 0.6, 0.2)
			light.omni_range = 30.0
			light.light_energy = 8.0
			n.add_child(light)
			create_tween().tween_property(light, "light_energy", 0.0, 1.5)
			if player.global_position.distance_to(pos) < 8.0:
				GameState.damage(30.0)
				player.knockdown(2.0, "BUMM!")
	get_tree().create_timer(6.5).timeout.connect(func():
		if is_instance_valid(n):
			n.queue_free())


## Mitspieler hat sich umgezogen
func on_peer_outfit(id: int) -> void:
	if remote_players.has(id):
		(remote_players[id] as RemotePlayer).set_outfit(Net.peers[id].outfit)


func on_remote_player(id: int, pos: Vector3, yaw: float, pitch: float, flags: int, owner_id: int, s: String) -> void:
	if not remote_players.has(id):
		var info: Dictionary = Net.peers.get(id, {name = "Spieler %d" % id, outfit = {}})
		var rp := RemotePlayer.new()
		add_child(rp)
		rp.setup(id, info.name, info.outfit)
		rp.global_position = pos
		remote_players[id] = rp
		Animal.threats.append(rp)
		spawner.players.append(rp)
	var r: RemotePlayer = remote_players[id]
	r.apply_state(pos, yaw, pitch, flags, owner_id, s)
	# Sitzplätze im eigenen Pickup belegen
	if car:
		for k in car.occupants.keys():
			if car.occupants[k] == r.player_name:
				car.occupants.erase(k)
		if owner_id == Net.my_id() and not s.is_empty():
			car.occupants[s] = r.player_name


func _cycle_vehicle_lock() -> void:
	var nxt := Ownership.next_vehicle_lock(GameState.vehicle_lock_mode)
	Net.set_vehicle_lock(nxt)
	hud.toast("Fahrzeug-Schloss: %s" % Ownership.lock_label(nxt), 2.0)


func _remote_vehicle_info(peer_id: int) -> Dictionary:
	var peer: Dictionary = Net.peers.get(peer_id, {})
	var owner_key := str(peer.get("owner_key", ""))
	if not owner_key.is_empty() and GameState.world_vehicles.has(owner_key):
		return GameState.world_vehicles[owner_key]
	return {owner_name = str(peer.get("name", "?")), lock_mode = Ownership.LOCK_FRIENDS}


## Dauerhaft geparkte Fahrzeuge ausgeloggter Spieler als Puppet anzeigen (nie VehicleBody3D einfrieren!)
func refresh_parked_trucks() -> void:
	if Net.is_dedicated() or world == null:
		return
	var online_keys := {}
	online_keys[GameState.effective_uid()] = true
	for pid in Net.peers:
		var ok := str(Net.peers[pid].get("owner_key", ""))
		if not ok.is_empty():
			online_keys[ok] = true
		var pn := str(Net.peers[pid].get("name", ""))
		if not pn.is_empty():
			online_keys[pn] = true
	for pk in parked_trucks.keys():
		if not GameState.world_vehicles.has(pk) or online_keys.has(pk):
			var old: Truck = parked_trucks[pk]
			if is_instance_valid(old):
				old.queue_free()
			parked_trucks.erase(pk)
	for pk in GameState.world_vehicles:
		if online_keys.has(pk):
			continue
		var info: Variant = GameState.world_vehicles[pk]
		if not (info is Dictionary):
			continue
		var pos := GameState._v3_from_arr(info.get("pos", null))
		if not pos.is_finite():
			continue
		var rot_v: Variant = info.get("rot", 0.0)
		var eul := Vector3.ZERO
		if rot_v is Array and (rot_v as Array).size() >= 3:
			eul = Vector3(float(rot_v[0]), float(rot_v[1]), float(rot_v[2]))
		elif rot_v is float or rot_v is int:
			eul = Vector3(0.0, float(rot_v), 0.0)
		var xf := Transform3D(Basis.from_euler(eul), pos)
		if not parked_trucks.has(pk):
			var pt := Truck.new()
			pt.world = world
			pt.owner_name = str(info.get("owner_name", "?"))
			pt.puppet = true
			pt.add_to_group("vehicle")
			add_child(pt)
			parked_trucks[pk] = pt
			pt.set_meta("look", "")
		var tr: Truck = parked_trucks[pk]
		tr.puppet_to(xf)
		var look_key := "%s|%d" % [str(info.get("vehicle_id", "l200")), int(info.get("paint", 0))]
		if tr.get_meta("look", "") != look_key:
			tr.set_meta("look", look_key)
			var mine: Dictionary = GameState.truck.duplicate(true)
			GameState.truck.model = str(info.get("vehicle_id", "l200"))
			GameState.truck.paint = int(info.get("paint", 0))
			GameState.truck.upgrades = {}
			tr.rebuild()
			GameState.truck = mine
		tr.set_lights(bool(info.get("lights", false)))
		var cargo_arr: Array = info.get("cargo", []) if info.get("cargo", []) is Array else []
		var cargo_key := str(cargo_arr)
		if tr.get_meta("cargo", "") != cargo_key:
			tr.set_meta("cargo", cargo_key)
			tr.show_remote_cargo(cargo_arr)


func on_remote_truck(id: int, xf: Transform3D, vel: Vector3, look: Dictionary) -> void:
	var owner_key := str(Net.peers.get(id, {}).get("owner_key", ""))
	if not owner_key.is_empty() and parked_trucks.has(owner_key):
		var old: Truck = parked_trucks[owner_key]
		if is_instance_valid(old):
			old.queue_free()
		parked_trucks.erase(owner_key)
	if not remote_trucks.has(id):
		var t := Truck.new()
		t.world = world
		t.owner_name = Net.peers.get(id, {name = "?"}).name
		t.puppet = true
		t.add_to_group("vehicle")
		add_child(t)
		remote_trucks[id] = t
		t.set_meta("look", "")
	var tr: Truck = remote_trucks[id]
	tr.puppet_to(xf)
	tr.set_meta("vel", vel)
	var key := str(look)
	if tr.get_meta("look", "") != key:
		tr.set_meta("look", key)
		# fremden Pickup nach dessen Umbauten aussehen lassen (kurz eigene Werte tauschen)
		var mine: Dictionary = GameState.truck.duplicate(true)
		GameState.truck.model = str(look.get("model", "l200"))
		GameState.truck.paint = look.get("paint", 0)
		GameState.truck.upgrades = {}
		for u in look.get("up", []):
			GameState.truck.upgrades[u] = true
		tr.rebuild()
		GameState.truck = mine
	tr.set_lights(look.get("lights", false))
	var cargo_key := str(look.get("cargo", []))
	if tr.get_meta("cargo", "") != cargo_key:
		tr.set_meta("cargo", cargo_key)
		tr.show_remote_cargo(look.get("cargo", []))


## Distanz-Culling & Schatten-Budget für manuell platzierte Overlay-Props (kein World-Bake nötig).
func _apply_overlay_culling() -> void:
	var overlays := get_node_or_null("WorldOverlays")
	if overlays == null:
		return
	var culled := 0
	for node in overlays.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null or mi.visibility_range_end > 0.0:
			continue
		var s := mi.global_transform.basis.get_scale()
		var sz := mi.get_aabb().size * Vector3(absf(s.x), absf(s.y), absf(s.z))
		var max_dim := maxf(sz.x, maxf(sz.y, sz.z))
		if max_dim < 2.2:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 180.0
			mi.visibility_range_end_margin = 40.0
		elif max_dim < 12.0:
			mi.visibility_range_end = 340.0
			mi.visibility_range_end_margin = 40.0
		else:
			mi.visibility_range_end = 2400.0
			mi.visibility_range_end_margin = 80.0
		culled += 1
	if culled > 0:
		print("  Overlay-Culling aktiv: %d Meshes" % culled)


func _on_player_left(id: int) -> void:
	if id == carrying_friend_id:
		carrying_friend_id = 0
	if remote_players.has(id):
		Animal.threats.erase(remote_players[id])
		spawner.players.erase(remote_players[id])
		remote_players[id].queue_free()
		remote_players.erase(id)
	if remote_police.has(id):
		for c in remote_police[id]:
			c.queue_free()
		remote_police.erase(id)
	if remote_trucks.has(id):
		if seat_truck == remote_trucks[id]:
			exit_vehicle()
		remote_trucks[id].queue_free()
		remote_trucks.erase(id)
	refresh_parked_trucks()


func on_animal_states(data: PackedFloat32Array) -> void:
	for k in range(0, data.size(), 6):
		var a = spawner.animals.get(int(data[k]))
		if is_instance_valid(a) and a.remote:
			var target := Vector3(data[k + 1], data[k + 2], data[k + 3])
			a.global_position = a.global_position.lerp(target, 0.5) if a.global_position.distance_to(target) < 8.0 else target
			a.rotation.y = data[k + 4]
			a.velocity = Vector3(0, 0, data[k + 5])


func on_remote_animal_died(id: int, dir: Vector3) -> void:
	var a = spawner.animals.get(id)
	if is_instance_valid(a) and a.remote:
		spawner.animals.erase(id)
		a.die(dir if dir != Vector3.ZERO else Vector3.FORWARD)


func on_carcass_gone(id: int) -> void:
	for c in get_tree().get_nodes_in_group("carcass"):
		if c is Carcass and c.net_id == id:
			c.sold = true
			c.remove_from_group("carcass")
			if player and player.carrying == c:
				player.carrying = null
			if not c.get_parent() is Truck:
				c.queue_free()


func _exit_tree() -> void:
	Animal.threats.clear()


func on_voice(id: int, samples: PackedFloat32Array, radio: bool) -> void:
	net_stats["voice"] = net_stats.get("voice", 0) + 1
	if not remote_players.has(id):
		return
	var rp: RemotePlayer = remote_players[id]
	var muffled := (rp.flags & 1) != 0 and seat_truck == null or (seat != "" and (rp.flags & 1) == 0)
	rp.push_voice(samples, radio, muffled)
