@tool
class_name Truck
extends Vehicle
## 4x4-Pickup der Spieler. Umbauten aus der Werkstatt (GameState.truck.upgrades) ändern Aussehen
## und Fahrverhalten: Geländereifen (Matsch), Höherlegung, Rammschutz, Dachscheinwerfer, Dachträger,
## Sportauspuff, Seilwinde, Unterfahrschutz, Lackierung.
## Ladefläche: bis zu 4 Dinge (Wild, Kisten, Schnapsflaschen). Ohne Spanngurte fällt bei Holperfahrt etwas herunter.
## Sprit und Schaden; L Licht, K Radio, T Seilwinde, H Hupe, R aufstellen.

signal cargo_lost(node: Node3D)

const TANK := 70.0
const HITCH := Vector3(0, 0.04, -2.82)  # Anhängerkupplung (lokal, bündig unter L200-Heck)
const BED_SLOTS := [Vector3(-0.25, 0.46, -1.75), Vector3(0.25, 0.46, -1.75), Vector3(-0.25, 0.46, -1.35), Vector3(0.25, 0.46, -2.10)]
const SEATS := {driver = Vector3(0.42, 0.75, 0.25), passenger = Vector3(-0.42, 0.75, 0.25), bed_l = Vector3(-0.5, 0.9, -1.6), bed_r = Vector3(0.5, 0.9, -1.6)}

var owner_name := ""
var vehicle_id := "l200"
var cargo: Array[Node3D] = []
var occupants := {}  # Sitz -> Spielername (Mehrspieler)
var winching := false
var winch_anchor := Vector3.INF

var _body: Node3D
var _horn: AudioStreamPlayer3D
var _radio: Radio
var _spots: Array[SpotLight3D] = []
var _cable: MeshInstance3D
var _dist_acc := 0.0
var _last_pos := Vector3.ZERO
var _smoke: GPUParticles3D
var _glb_wheels: Array[Node3D] = []
var _glb_front_wheels: Array[Node3D] = []
var _body_colliders: Array[CollisionShape3D] = []


func _ready() -> void:
	if Engine.is_editor_hint():
		_build_editor_preview()
		return
	super._ready()
	mass = 1950.0
	center_of_mass = Vector3(0, -0.42, 0.22)
	max_engine_force = 7500.0
	top_speed_kmh = 135.0
	_body = Node3D.new()
	_body.name = "Karosserie"
	add_child(_body)
	_horn = AudioStreamPlayer3D.new()
	_horn.stream = Sfx.horn()
	_horn.unit_size = 14.0
	add_child(_horn)
	_radio = Radio.new()
	_radio.position = Vector3(0, 1.0, 0.4)
	add_child(_radio)
	_cable = MeshInstance3D.new()
	_cable.mesh = ImmediateMesh.new()
	_cable.material_override = Toon.solid(Color(0.1, 0.1, 0.1), false)
	_cable.top_level = true
	add_child(_cable)
	_smoke = _make_smoke()
	add_child(_smoke)
	rebuild()
	_last_pos = global_position


## Aussehen und Fahrwerk nach dem aktuellen Fahrzeugmodell und den Umbauten neu aufbauen
func get_spec() -> Dictionary:
	return VehicleCatalog.get_spec(vehicle_id)


func get_seats() -> Dictionary:
	return get_spec().get("seats", SEATS)


func get_cargo_slots() -> Array:
	return get_spec().get("cargo_slots", BED_SLOTS)


func can_hitch_trailer() -> bool:
	return bool(get_spec().get("has_hitch", false))


func get_hitch_local() -> Vector3:
	return get_spec().get("hitch", HITCH)


func tank_capacity() -> float:
	return float(get_spec().get("tank", TANK))


func has_open_bed() -> bool:
	var s := get_spec()
	return bool(s.get("has_bed", false)) and not bool(s.get("enclosed_cargo", false))


func rebuild() -> void:
	vehicle_id = str(GameState.truck.get("model", "l200"))
	if not VehicleCatalog.VEHICLES.has(vehicle_id):
		vehicle_id = "l200"
	var spec := get_spec()
	var up: Dictionary = GameState.truck.upgrades
	for c in _body.get_children():
		c.queue_free()
	for w in wheels:
		w.queue_free()
	wheels.clear()
	for s in _spots:
		s.queue_free()
	_spots.clear()
	for l in _headlights:
		l.queue_free()
	_headlights.clear()
	_glb_wheels.clear()
	_glb_front_wheels.clear()
	for cs in _body_colliders:
		if is_instance_valid(cs):
			cs.queue_free()
	_body_colliders.clear()

	# Physik-Profil des gewählten Fahrzeugs übernehmen
	mass = float(spec.get("mass", 1950.0))
	center_of_mass = spec.get("com", Vector3(0, -0.42, 0.22))
	max_engine_force = float(spec.get("engine_force", 7500.0))
	top_speed_kmh = float(spec.get("top_speed", 135.0))
	reverse_speed_kmh = float(spec.get("reverse_speed", 26.0))
	max_steer = float(spec.get("max_steer", 0.55))
	_base_friction = float(spec.get("base_friction", 2.8))
	front_grip_mult = float(spec.get("front_grip", 1.0))
	rear_grip_mult = float(spec.get("rear_grip", 0.96))
	handbrake_rear_slip = float(spec.get("handbrake_slip", 0.42))
	suspension_stiffness = float(spec.get("susp_stiff", 40.0))
	suspension_travel = float(spec.get("susp_travel", 0.26))
	suspension_rest_length = float(spec.get("susp_rest", 0.28))
	damping_compression = float(spec.get("damp_comp", 3.6))
	damping_relaxation = float(spec.get("damp_relax", 4.5))

	var is_pickup := bool(spec.get("pickup_bolt_ons", false))
	var paint: Color = Items.PAINTS[int(GameState.truck.paint) % Items.PAINTS.size()][1]
	var lift := (0.22 if is_pickup else 0.06) if up.has("lift") else 0.0
	var mud := up.has("mud_tires")
	_body.position.y = lift
	_rebuild_vehicle_colliders(spec, lift)
	var dark := Color(0.14, 0.14, 0.15)
	var loaded := VehicleCatalog.load_vehicle_glb(vehicle_id, false, 1)
	var has_glb := loaded.root != null
	if has_glb:
		_body.add_child(loaded.root)
		for gw in loaded.wheels:
			_glb_wheels.append(gw)
		for fw in loaded.front_wheels:
			_glb_front_wheels.append(fw)
	else:
		var fallback := VehicleCatalog.make_showcase_model(vehicle_id, 1)
		fallback.position = Vector3(0, float(spec.get("body_y", -0.40)), float(spec.get("body_z", 0.0)))
		_body.add_child(fallback)

	# Visuelle Pickup-Anbauten nur an Pickups (L200 / Hilux / Ford), Physik-Umbauten wirken auf alle Autos
	if is_pickup and vehicle_id == "l200":
		if up.has("bullbar"):
			for x in [-0.6, 0.6]:
				_box(_body, Vector3(0.08, 0.7, 0.08), Vector3(x, 0.3, 2.45), dark)
			_box(_body, Vector3(1.5, 0.08, 0.08), Vector3(0, 0.62, 2.45), dark)
			_box(_body, Vector3(1.5, 0.08, 0.08), Vector3(0, 0.1, 2.48), dark)
		if up.has("winch"):
			_box(_body, Vector3(0.6, 0.25, 0.25), Vector3(0, 0.0, 2.35), Color(0.2, 0.2, 0.2))
			_box(_body, Vector3(0.1, 0.1, 0.12), Vector3(0, 0.0, 2.52), Color(0.85, 0.7, 0.1), false)
		if up.has("roof_rack"):
			_box(_body, Vector3(1.6, 0.06, 1.6), Vector3(0, 1.45, 0.3), dark)
			for x in [-0.78, 0.78]:
				_box(_body, Vector3(0.05, 0.15, 1.6), Vector3(x, 1.4, 0.3), dark)
			_box(_body, Vector3(0.8, 0.3, 0.6), Vector3(0.3, 1.63, 0.1), Color(0.3, 0.4, 0.25))
		if up.has("spotlights"):
			_box(_body, Vector3(1.5, 0.12, 0.12), Vector3(0, 1.42, 1.15), dark)
			for x in [-0.6, -0.2, 0.2, 0.6]:
				_box(_body, Vector3(0.24, 0.2, 0.1), Vector3(x, 1.52, 1.18), Color(1, 1, 0.85), false)
				var s := SpotLight3D.new()
				s.position = Vector3(x, 1.52 + lift, 1.25)
				s.rotation.y = PI
				s.rotation.x = -0.12
				s.spot_range = 110.0
				s.spot_angle = 22.0
				s.light_energy = 6.0
				s.visible = false
				add_child(s)
				_spots.append(s)
		if up.has("exhaust"):
			for x in [-0.5, 0.5]:
				var pipe := _box(_body, Vector3(0.12, 0.12, 0.3), Vector3(x, -0.12, -2.9), Color(0.7, 0.7, 0.72))
				pipe.rotation.x = 0.1
		if up.has("armor"):
			_box(_body, Vector3(1.6, 0.06, 3.2), Vector3(0, -0.26, 0.2), Color(0.5, 0.5, 0.52))
	elif up.has("spotlights"):
		# Zusatzscheinwerfer-Lichtkegel auch bei anderen Autos nutzbar
		var hl_z := float(spec.get("length", 4.8)) * 0.45
		for x in [-0.45, 0.45]:
			var s := SpotLight3D.new()
			s.position = Vector3(x, 0.8 + lift, hl_z)
			s.rotation.y = PI
			s.rotation.x = -0.10
			s.spot_range = 110.0
			s.spot_angle = 24.0
			s.light_energy = 5.0
			s.visible = false
			add_child(s)
			_spots.append(s)

	# Räder nach Fahrzeugprofil (bei geladenem GLB bleiben die Physik-Räder unsichtbar, da das GLB eigene Räder hat)
	var base_r := float(spec.get("wheel_radius", 0.42))
	var r := (base_r + 0.05) if (mud and is_pickup) else base_r
	var wx := float(spec.get("wheel_x", 0.88))
	var wzf := float(spec.get("wheel_zf", 1.48))
	var wzr := float(spec.get("wheel_zr", -1.62))
	var wy := float(spec.get("wheel_y", -0.05))
	var tire_c := Color(0.1, 0.1, 0.11) if mud else Color(0.14, 0.14, 0.16)
	for p in [Vector3(wx, wy, wzf), Vector3(-wx, wy, wzf), Vector3(wx, wy, wzr), Vector3(-wx, wy, wzr)]:
		var w := _add_wheel(p + Vector3(0, lift * 0.3, 0), r, p.z > 0, tire_c, Color(0.75, 0.75, 0.78), 0.36 if mud else 0.28)
		w.wheel_rest_length = suspension_rest_length + lift * 0.5
		w.suspension_travel = suspension_travel + lift * 0.5
		w.suspension_stiffness = suspension_stiffness * (0.9 if up.has("lift") else 1.0)
		if has_glb:
			for ch in w.get_children():
				if ch is Node3D:
					(ch as Node3D).visible = false
		elif mud:
			for k in 8:
				var a := TAU * k / 8.0
				var lug := _box(w, Vector3(0.38, 0.06, 0.1), Vector3(0, cos(a) * r, sin(a) * r), Color(0.08, 0.08, 0.08), false)
				lug.rotation.x = -a

	var front_z := float(spec.get("length", 5.0)) * 0.46 + float(spec.get("body_z", 0.0))
	var light_x := float(spec.get("width", 1.85)) * 0.36
	_add_headlights(front_z, 0.40 + lift, light_x)
	if can_hitch_trailer():
		var hpos := get_hitch_local()
		_box(_body, Vector3(0.08, 0.07, 0.24), Vector3(0, hpos.y - 0.08, hpos.z + 0.10), Color(0.15, 0.15, 0.16))
		var ball := _box(_body, Vector3(0.08, 0.08, 0.08), hpos, Color(0.6, 0.6, 0.62))
		ball.name = "Kupplungskugel"
	if _tarp_node != null:
		_tarp_node.position.y = _body.position.y
		if not has_open_bed():
			_tarp_node.visible = false
			tarp_on = false
	if _strap_node != null:
		_strap_node.position.y = _body.position.y
		if not has_open_bed():
			_strap_node.visible = false
	set_lights(lights_on)
	grip_mult = 1.08 if up.has("mud_tires") and not is_pickup else 1.0
	offroad_mult = float(spec.get("offroad_base", 1.0)) * (1.38 if mud else 1.0)
	if up.has("lift"):
		offroad_mult *= 1.12
	if _engine:
		_engine.volume_db = 4.0 if up.has("exhaust") else 0.0
	if world:
		_update_surface()


func _build_editor_preview() -> void:
	var old := get_node_or_null("Karosserie")
	if old:
		old.queue_free()
	var body := Node3D.new()
	body.name = "Karosserie"
	add_child(body)
	var glb_path := "res://assets/models/vehicles/pickup_truck.glb" if ResourceLoader.exists("res://assets/models/vehicles/pickup_truck.glb") else "res://assets/models/vehicles/pickup_4x4.glb"
	var loaded_glb := _load_pickup_glb(glb_path)
	if loaded_glb != null:
		body.add_child(loaded_glb)
	else:
		_box(body, Vector3(1.9, 0.55, 5.0), Vector3(0, 0.12, -0.3), Color(0.65, 0.18, 0.14))
		_box(body, Vector3(1.8, 0.8, 1.9), Vector3(0, 0.88, 0.35), Color(0.65, 0.18, 0.14))


func _load_pickup_glb(glb_path: String) -> Node3D:
	if not ResourceLoader.exists(glb_path):
		return null
	var scene := ResourceLoader.load(glb_path) as PackedScene
	if scene == null:
		return null
	var inst := scene.instantiate() as Node3D
	if inst == null:
		return null
	var bounds := AssetLoader._compute_visual_aabb(inst)
	var wrapper := Node3D.new()
	wrapper.add_child(inst)
	if bounds.size.z > 0.001:
		var sc := 5.0 / bounds.size.z
		inst.scale = Vector3.ONE * sc
		var center_xz := bounds.position + bounds.size * 0.5
		inst.position = Vector3(-center_xz.x * sc, -0.47 - bounds.position.y * sc, -0.3 - center_xz.z * sc)
	AssetLoader._configure_meshes(inst, false, 1)
	for wname in ["Mesh3 Model", "Mesh5 Model", "Mesh6 Model", "Mesh7 Model"]:
		var wn := inst.find_child(wname, true, false)
		if wn is Node3D:
			var mi: MeshInstance3D = wn as MeshInstance3D if wn is MeshInstance3D else wn.find_child("*", true, false) as MeshInstance3D
			if mi:
				var center: Vector3 = mi.get_aabb().get_center()
				var steer_pivot := Node3D.new()
				steer_pivot.name = wname + "_SteerPivot"
				var parent := wn.get_parent()
				var idx := wn.get_index()
				steer_pivot.transform = (wn as Node3D).transform
				steer_pivot.translate_object_local(center)
				parent.add_child(steer_pivot)
				parent.move_child(steer_pivot, idx)
				parent.remove_child(wn)
				(wn as Node).owner = null
				var spin_pivot := Node3D.new()
				spin_pivot.name = wname + "_SpinPivot"
				steer_pivot.add_child(spin_pivot)
				spin_pivot.add_child(wn)
				(wn as Node3D).transform = Transform3D(Basis.IDENTITY, -center)
				_glb_wheels.append(spin_pivot)
				if wname in ["Mesh3 Model", "Mesh6 Model"]:
					_glb_front_wheels.append(steer_pivot)
			else:
				_glb_wheels.append(wn as Node3D)
				if wname in ["Mesh3 Model", "Mesh6 Model"]:
					_glb_front_wheels.append(wn as Node3D)
	return wrapper


func set_lights(on: bool) -> void:
	super.set_lights(on)
	for s in _spots:
		s.visible = on


func _power_factor() -> float:
	var dmg: float = GameState.truck.damage if is_mine() else 0.0
	if is_mine() and GameState.truck.fuel <= 0.0:
		return 0.0
	return clampf(1.0 - maxf(dmg - 50.0, 0.0) / 60.0, 0.15, 1.0)


func is_mine() -> bool:
	return owner_name.is_empty() or owner_name == GameState.player_name


func _on_drive(delta: float, throttle: float, v: float) -> void:
	var wr := float(get_spec().get("wheel_radius", 0.42))
	if GameState.truck.upgrades.has("mud_tires") and bool(get_spec().get("pickup_bolt_ons", false)):
		wr += 0.05
	for gw in _glb_wheels:
		if is_instance_valid(gw):
			gw.rotate_x((v / 3.6) * delta / maxf(wr, 0.15))
	for fw in _glb_front_wheels:
		if is_instance_valid(fw):
			fw.rotation.y = _steer
	if not is_mine():
		return
	# Sprit: ca. 2,5 l pro km plus Leerlauf (verkürzt, damit Tanken eine Rolle spielt)
	var moved := global_position.distance_to(_last_pos)
	_last_pos = global_position
	if driving and moved < 5.0:
		GameState.truck.fuel = maxf(0.0, GameState.truck.fuel - moved * 0.0025 - delta * 0.004 * absf(throttle))
	broken = GameState.truck.damage >= 100.0
	_smoke.emitting = GameState.truck.damage > 60.0
	_process_winch(delta)
	_check_cargo()


func _on_bump(speed: float) -> void:
	if not is_mine():
		return
	var up: Dictionary = GameState.truck.upgrades
	var protect := 0.35 if up.has("armor") else 1.0
	protect *= float(get_spec().get("damage_mult", 1.0))
	if up.has("lift"):
		protect *= 0.7
	# nur wer im Gelände richtig rast, ruiniert das Auto
	if speed > 75.0:
		GameState.truck.damage = minf(100.0, GameState.truck.damage + (speed - 75.0) * 0.0007 * protect)


func _rebuild_vehicle_colliders(spec: Dictionary, lift: float) -> void:
	if has_open_bed():
		var w := float(spec.get("width", 1.85))
		var sx := w / 1.85
		var l := float(spec.get("length", 5.0))
		var sz := l / 5.0
		var specs := [
			[Vector3(1.66 * sx, 0.65, 2.75 * sz), Vector3(0, 0.15 + lift * 0.4, 0.825 * sz)],
			[Vector3(1.66 * sx, 0.72, 1.80 * sz), Vector3(0, 0.85 + lift, 0.35 * sz)],
			[Vector3(1.66 * sx, 0.14, 2.25 * sz), Vector3(0, 0.22 + lift, -1.675 * sz)],
			[Vector3(0.10, 0.45, 2.25 * sz), Vector3(-0.78 * sx, 0.50 + lift, -1.675 * sz)],
			[Vector3(0.10, 0.45, 2.25 * sz), Vector3(0.78 * sx, 0.50 + lift, -1.675 * sz)],
			[Vector3(1.66 * sx, 0.48, 0.10), Vector3(0, 0.52 + lift, -0.58 * sz)],
			[Vector3(1.66 * sx, 0.28, 0.08), Vector3(0, 0.40 + lift, -2.76 * sz)],
		]
		for sp in specs:
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = sp[0]
			cs.shape = bs
			cs.position = sp[1]
			add_child(cs)
			_body_colliders.append(cs)
	else:
		var w := float(spec.get("width", 1.85)) * 0.92
		var h := float(spec.get("height", 1.35))
		var l := float(spec.get("length", 4.6)) * 0.96
		var by := float(spec.get("body_y", -0.35))
		var bz := float(spec.get("body_z", 0.0))
		var lower_h := h * 0.46
		var upper_h := h * 0.42
		var specs := [
			[Vector3(w, lower_h, l), Vector3(0, by + lower_h * 0.5 + 0.12 + lift * 0.4, bz)],
			[Vector3(w * 0.88, upper_h, l * 0.54), Vector3(0, by + lower_h + upper_h * 0.5 + 0.08 + lift, bz - l * 0.04)],
		]
		for sp in specs:
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = sp[0]
			cs.shape = bs
			cs.position = sp[1]
			add_child(cs)
			_body_colliders.append(cs)


func _on_crash(dv: float) -> void:
	if not is_mine():
		return
	var protect := 0.5 if GameState.truck.upgrades.has("bullbar") else 1.0
	protect *= float(get_spec().get("damage_mult", 1.0))
	GameState.truck.damage = minf(100.0, GameState.truck.damage + maxf(0.0, dv - 12.0) * 0.45 * protect)


func honk() -> void:
	_horn.play()
	GameState.make_noise(global_position, 250.0, "horn")


func next_station() -> String:
	return _radio.next_station()


# ------------------------------------------------------------------ Ladefläche

func has_space() -> bool:
	return cargo.size() < get_cargo_slots().size()


## Ladung mit Spanngurten sichern (ab Werk dabei, müssen manuell angebracht werden)
var strapped := false
var _strap_node: Node3D
## Pickup-Plane (Abdeckung der Ladefläche für Schmuggel)
var tarp_on := false
var _tarp_node: Node3D


func set_tarp(on: bool) -> void:
	tarp_on = on
	if _tarp_node == null:
		_tarp_node = Node3D.new()
		add_child(_tarp_node)
		# Bündig auf Bordwänden (x ±0.83, y 0.725) und Heckklappe (z -2.76, y 0.54)
		_box(_tarp_node, Vector3(1.68, 0.05, 2.22), Vector3(0, 0.75, -1.67), Color(0.22, 0.28, 0.19), true)
		_box(_tarp_node, Vector3(1.70, 0.12, 0.06), Vector3(0, 0.70, -0.57), Color(0.18, 0.23, 0.16), false)
		_box(_tarp_node, Vector3(1.70, 0.22, 0.06), Vector3(0, 0.65, -2.77), Color(0.18, 0.23, 0.16), false)
	_tarp_node.position.y = _body.position.y
	_tarp_node.visible = on


func set_strapped(on: bool) -> void:
	strapped = on
	if _strap_node == null:
		_strap_node = Node3D.new()
		add_child(_strap_node)
		for z in [-1.25, -2.0]:
			_box(_strap_node, Vector3(1.60, 0.03, 0.08), Vector3(0, 0.84, z), Color(0.98, 0.78, 0.1), false)
	_strap_node.position.y = _body.position.y
	_strap_node.visible = on
	for i in cargo.size():
		var n := cargo[i]
		if not is_instance_valid(n):
			continue
		if on:
			_lock_cargo_strapped(n, i)
		else:
			_release_cargo_free(n)


func _cargo_slot_transform(n: Node3D, slot_idx: int) -> Transform3D:
	var lift := _body.position.y if _body else 0.0
	var slots := get_cargo_slots()
	var base: Vector3 = slots[mini(slot_idx, slots.size() - 1)] if not slots.is_empty() else BED_SLOTS[0]
	var pos := Vector3(base.x, base.y + lift, base.z)
	var rot := Vector3.ZERO
	if not n.is_in_group("carryable_keg"):
		var has_skel := not n.find_children("*", "Skeleton3D", true, false).is_empty()
		rot = Vector3(0.0, PI * 0.5, 0.0 if has_skel else PI * 0.5)
	return Transform3D(Basis.from_euler(rot), pos)


func _lock_cargo_strapped(n: Node3D, slot_idx: int) -> void:
	if n is Carcass:
		(n as Carcass).set_carried(true)
	elif n is RigidBody3D:
		var rb := n as RigidBody3D
		rb.freeze = true
		rb.collision_layer = 0
		rb.collision_mask = 0
		rb.linear_velocity = Vector3.ZERO
		rb.angular_velocity = Vector3.ZERO
	if n.get_parent() != self:
		if n.get_parent():
			n.get_parent().remove_child(n)
		add_child(n)
	n.transform = _cargo_slot_transform(n, slot_idx)


func _release_cargo_free(n: Node3D) -> void:
	var host := get_parent() if get_parent() != null else self
	var xf := n.global_transform
	if n.get_parent() != host:
		if n.get_parent():
			n.get_parent().remove_child(n)
		host.add_child(n)
		n.global_transform = xf
	if n is Carcass:
		(n as Carcass).set_carried(false)
	elif n is RigidBody3D:
		var rb := n as RigidBody3D
		rb.freeze = false
		rb.collision_layer = 16
		rb.collision_mask = 1 | 4 | 16
	if n is RigidBody3D:
		var rb2 := n as RigidBody3D
		rb2.sleeping = false
		rb2.linear_velocity = linear_velocity
		rb2.angular_velocity = Vector3.ZERO


func load_cargo(n: Node3D) -> bool:
	if not has_space():
		return false
	if n is Carcass:
		n.scale = Vector3.ONE * clampf(1.0 / Animal.SPECIES[n.species].size, 0.5, 1.0)
	elif n.is_in_group("carryable_keg"):
		n.scale = Vector3.ONE
	var idx := cargo.size()
	cargo.append(n)
	if strapped:
		_lock_cargo_strapped(n, idx)
	else:
		var host := get_parent() if get_parent() != null else self
		if n.get_parent() != host:
			if n.get_parent():
				n.get_parent().remove_child(n)
			host.add_child(n)
		var local_xf := _cargo_slot_transform(n, idx)
		if is_inside_tree():
			n.global_transform = global_transform * local_xf
		else:
			n.transform = local_xf
		_release_cargo_free(n)
	return true


func unload_last() -> Node3D:
	if cargo.is_empty():
		return null
	return cargo.pop_back()


func _drop_cargo(n: Node3D, thrown: bool) -> void:
	cargo.erase(n)
	_release_cargo_free(n)
	if thrown and n is RigidBody3D:
		(n as RigidBody3D).linear_velocity = linear_velocity * 0.7 + Vector3.UP * 2.0
	cargo_lost.emit(n)


func _check_cargo() -> void:
	for n in cargo.duplicate():
		if not is_instance_valid(n) or n.is_queued_for_deletion():
			cargo.erase(n)
			continue
		if strapped:
			continue
		var lp := to_local(n.global_position)
		if absf(lp.x) > 1.25 or lp.z < -3.25 or lp.z > -0.15 or lp.y < -0.5 or lp.y > 2.5:
			cargo.erase(n)
			cargo_lost.emit(n)


func cargo_has(kind: String) -> bool:
	for n in cargo:
		if n.get_meta("kind", "") == kind:
			return true
	return false


# ------------------------------------------------------------------ Seilwinde

func toggle_winch() -> String:
	if not GameState.truck.upgrades.has("winch"):
		return "Keine Seilwinde eingebaut (Werkstatt)"
	if winching:
		winching = false
		(_cable.mesh as ImmediateMesh).clear_surfaces()
		return "Seilwinde gelöst"
	var front := global_transform * Vector3(0, 0, 2.5)
	var best := Vector3.INF
	var bd := 35.0
	for t in world.trees_near(Vector2(front.x, front.z), 35.0):
		var p := Vector3(t.x, world.height_at(t.x, t.y) + 1.0, t.y)
		var d := p.distance_to(front)
		# bevorzugt Bäume vor dem Auto
		var ahead := (p - global_position).normalized().dot(global_basis.z)
		d -= ahead * 8.0
		if d < bd:
			bd = d
			best = p
	for v in get_tree().get_nodes_in_group("vehicle"):
		if v != self and v.global_position.distance_to(front) < 30.0:
			best = v.global_position + Vector3.UP * 0.5
	if best == Vector3.INF:
		return "Kein Baum oder Fahrzeug in Reichweite (35 m)"
	winch_anchor = best
	winching = true
	return "Seilwinde eingehakt: W gedrückt halten zum Ziehen"


func _process_winch(_delta: float) -> void:
	var im := _cable.mesh as ImmediateMesh
	if not winching:
		return
	var hook := global_transform * Vector3(0, 0.1 + _body.position.y, 2.5)
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	im.surface_add_vertex(hook)
	im.surface_add_vertex(winch_anchor)
	im.surface_end()
	var to := winch_anchor - hook
	if to.length() < 4.0:
		winching = false
		im.clear_surfaces()
		return
	if driving and player_input and Input.is_action_pressed("move_forward"):
		apply_force(to.normalized() * 26000.0, hook - global_position)


func _make_smoke() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 24
	p.lifetime = 2.5
	p.position = Vector3(0, 0.8, 1.6)
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 20.0
	pm.initial_velocity_min = 1.0
	pm.initial_velocity_max = 2.0
	pm.gravity = Vector3(0, 0.5, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.6
	pm.color = Color(0.3, 0.3, 0.32, 0.6)
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.8, 0.8)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 1.0, 1.0, 0.85))
	grad.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	var tex := GradientTexture2D.new()
	tex.width = 64
	tex.height = 64
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.gradient = grad
	m.albedo_texture = tex
	q.material = m
	p.draw_pass_1 = q
	p.emitting = false
	return p


## Ladung eines fremden Pickups andeuten (Mehrspieler): Wild, Kisten, Flaschen
func show_remote_cargo(list: Array) -> void:
	for c in get_children():
		if c.has_meta("remote_cargo"):
			c.queue_free()
	var slots := get_cargo_slots()
	if slots.is_empty():
		return
	for i in mini(list.size(), slots.size()):
		var kind: String = str(list[i])
		var n: Node3D
		if Animal.SPECIES.has(kind):
			n = Node3D.new()
			var sz: float = Animal.SPECIES[kind].size
			_box(n, Vector3(0.5, 0.45, 1.1) * clampf(sz, 0.4, 1.0), Vector3(0, 0.25, 0), Animal.SPECIES[kind].body)
		else:
			n = Placeables.model(kind if kind in ["moonshine", "moonshine_keg", "empty_keg"] else "crate")
		n.set_meta("remote_cargo", true)
		n.position = slots[i] + Vector3(0, _body.position.y - 0.1, 0)
		n.rotation.y = PI / 2
		add_child(n)
