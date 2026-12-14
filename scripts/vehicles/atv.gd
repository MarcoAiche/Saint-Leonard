@tool
class_name ATV
extends Vehicle
## Wendiges Golf-Cart am Camp Hub.

const SEATS := {driver = Vector3(-0.24, 0.46, -0.05)}

var _body: Node3D
var seat_marker: Marker3D
var _rider: CharacterModel = null


func _ready() -> void:
	if Engine.is_editor_hint():
		_build_editor_preview()
		return
	super._ready()
	mass = 460.0
	center_of_mass = Vector3(0, -0.30, 0.02)
	max_engine_force = 2600.0
	top_speed_kmh = 48.0
	max_steer = 0.65
	_base_friction = 3.2
	_body = Node3D.new()
	_body.name = "ATVBody"
	add_child(_body)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.32, 0.72, 2.35)
	col.shape = box
	col.position = Vector3(0, 0.52, 0)
	add_child(col)

	var glb_path := "res://assets/models/vehicles/golf_cart.glb"
	var has_glb := ResourceLoader.exists(glb_path)
	var vis := AssetLoader.load_model(glb_path, 1.85, func() -> Node3D:
		var fb := Node3D.new()
		var cream := Color(0.92, 0.90, 0.84)
		var dark := Color(0.118, 0.125, 0.133)
		_box(fb, Vector3(1.20, 0.42, 2.15), Vector3(0, 0.45, 0), cream)
		_box(fb, Vector3(1.12, 0.08, 1.40), Vector3(0, 1.72, -0.10), cream)
		for sx in [-0.50, 0.50]:
			_box(fb, Vector3(0.06, 0.95, 0.06), Vector3(sx, 1.25, -0.75), dark)
			_box(fb, Vector3(0.06, 0.95, 0.06), Vector3(sx, 1.25, 0.45), dark)
		return fb
	)
	if has_glb:
		vis.rotation.y = PI * 0.5
		vis.position.y = -0.32
	_body.add_child(vis)

	for p in [Vector3(0.60, 0.14, 0.82), Vector3(-0.60, 0.14, 0.82), Vector3(0.60, 0.14, -0.82), Vector3(-0.60, 0.14, -0.82)]:
		var w := _add_wheel(p, 0.26, p.z > 0, Color(0.118, 0.125, 0.133), Color(0.45, 0.48, 0.50), 0.22)
		w.wheel_rest_length = 0.20
		w.suspension_travel = 0.18
		w.suspension_stiffness = 52.0
		w.damping_compression = 3.4
		w.damping_relaxation = 4.2
		w.wheel_roll_influence = 0.06
		if has_glb:
			for ch in w.get_children():
				if ch is Node3D:
					(ch as Node3D).visible = false

	seat_marker = Marker3D.new()
	seat_marker.name = "SeatMarker"
	seat_marker.position = SEATS.driver
	add_child(seat_marker)


func set_rider(on: bool, outfit := {}) -> void:
	if _rider:
		_rider.queue_free()
		_rider = null
	if on and seat_marker:
		_rider = CharacterModel.new(Outfit.normalize(outfit), 1)
		_rider.position = Vector3(0, -0.58, -0.06)
		_rider.rotation.x = 0.14  # leicht nach vorne gelehnt Richtung Lenker
		seat_marker.add_child(_rider)
		_rider.animate(0.016, 0.0, true, true, true)


func _build_editor_preview() -> void:
	var old := get_node_or_null("ATVBody")
	if old:
		old.queue_free()
	var body := Node3D.new()
	body.name = "ATVBody"
	add_child(body)
	var glb_path := "res://assets/models/vehicles/golf_cart.glb"
	var has_glb := ResourceLoader.exists(glb_path)
	var vis := AssetLoader.load_model(glb_path, 1.85, func() -> Node3D:
		var fb := Node3D.new()
		var green := Color(0.176, 0.353, 0.153)
		var dark := Color(0.118, 0.125, 0.133)
		_box(fb, Vector3(0.95, 0.32, 1.75), Vector3(0, 0.42, 0), green)
		return fb
	)
	if has_glb:
		vis.rotation.y = PI * 0.5
		vis.position.y = -0.32
	body.add_child(vis)
	if not has_glb:
		for p in [Vector3(0.60, 0.14, 0.82), Vector3(-0.60, 0.14, 0.82), Vector3(0.60, 0.14, -0.82), Vector3(-0.60, 0.14, -0.82)]:
			var tire := CylinderMesh.new()
			tire.top_radius = 0.26
			tire.bottom_radius = 0.26
			tire.height = 0.22
			tire.radial_segments = 16
			var mi := MeshInstance3D.new()
			mi.mesh = tire
			mi.position = p
			mi.rotation.z = PI / 2
			mi.material_override = Toon.solid(Color(0.118, 0.125, 0.133), true, 0.015)
			body.add_child(mi)


func seat_pos(_s := "driver") -> Vector3:
	return SEATS.driver
