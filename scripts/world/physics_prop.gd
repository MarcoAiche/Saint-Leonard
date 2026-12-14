class_name PhysicsProp
extends RigidBody3D
## Schlafendes Physik-Objekt (Leitkegel, Holzkiste, Fass): kostet 0 FPS solange es schläft,
## wacht bei Aufprall (Auto, Spieler, Schuss, Explosion) auf und legt sich nach 2,5 s Ruhe wieder schlafen.

var world: WorldBuilder = null
var _calm_t := 0.0
var _half_h := 0.3


func _ready() -> void:
	add_to_group("physics_prop")
	collision_layer = 16
	collision_mask = 1 | 2 | 4 | 16
	can_sleep = true
	sleeping = true
	linear_damp = 0.45
	angular_damp = 0.85


func _physics_process(delta: float) -> void:
	if sleeping or freeze:
		return
	if world != null:
		var gy := world.height_at(global_position.x, global_position.z) + _half_h * 0.5
		if global_position.y < gy - 0.35:
			global_position.y = gy
			if linear_velocity.y < 0.0:
				linear_velocity.y = 0.0
	if linear_velocity.length_squared() < 0.04 and angular_velocity.length_squared() < 0.04:
		_calm_t += delta
		if _calm_t >= 2.5:
			linear_velocity = Vector3.ZERO
			angular_velocity = Vector3.ZERO
			sleeping = true
			_calm_t = 0.0
	else:
		_calm_t = 0.0


static func make_cone(w: WorldBuilder, pos: Vector3) -> PhysicsProp:
	var p := PhysicsProp.new()
	p.world = w
	p.mass = 4.5
	p._half_h = 0.34
	var used_glb := false
	if ResourceLoader.exists("res://assets/models/props/traffic_cone.glb"):
		var cone_m := AssetLoader.load_model("res://assets/models/props/traffic_cone.glb", 0.68, func() -> Node3D: return Node3D.new())
		if cone_m != null and cone_m.get_child_count() > 0:
			cone_m.position.y = -0.34
			for mi in cone_m.find_children("*", "MeshInstance3D", true, false):
				(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			p.add_child(cone_m)
			used_glb = true
	if not used_glb:
		var base := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.42, 0.06, 0.42)
		base.mesh = bm
		base.position.y = -0.31
		base.material_override = Toon.solid(Color(0.14, 0.14, 0.16), false)
		base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.add_child(base)

		var cone := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.05
		cm.bottom_radius = 0.18
		cm.height = 0.62
		cm.radial_segments = 10
		cone.mesh = cm
		cone.position.y = 0.02
		cone.material_override = Toon.solid(Color(1.0, 0.42, 0.05), false)
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.add_child(cone)

		var stripe := MeshInstance3D.new()
		var sm := CylinderMesh.new()
		sm.top_radius = 0.105
		sm.bottom_radius = 0.135
		sm.height = 0.14
		sm.radial_segments = 10
		stripe.mesh = sm
		stripe.position.y = 0.06
		stripe.material_override = Toon.solid(Color(0.95, 0.95, 0.95), false)
		stripe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.add_child(stripe)

	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.20
	cyl.height = 0.68
	cs.shape = cyl
	p.add_child(cs)
	p.position = Vector3(pos.x, pos.y + 0.35, pos.z)
	return p


static func make_crate(w: WorldBuilder, pos: Vector3, yaw := 0.0) -> PhysicsProp:
	var p := PhysicsProp.new()
	p.world = w
	p.mass = 18.0
	p._half_h = 0.35
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.70, 0.70, 0.70)
	mi.mesh = bm
	mi.material_override = Toon.solid(Color(0.62, 0.45, 0.26), true, 0.015)
	mi.visibility_range_end = 140.0
	p.add_child(mi)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.70, 0.70, 0.70)
	cs.shape = bs
	p.add_child(cs)
	p.position = Vector3(pos.x, pos.y + 0.36, pos.z)
	p.rotation.y = yaw
	return p


static func make_barrel(w: WorldBuilder, pos: Vector3, col := Color(0.18, 0.36, 0.56)) -> PhysicsProp:
	var p := PhysicsProp.new()
	p.world = w
	p.mass = 26.0
	p._half_h = 0.46
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.30
	cm.bottom_radius = 0.30
	cm.height = 0.92
	cm.radial_segments = 12
	mi.mesh = cm
	mi.material_override = Toon.solid(col, true, 0.015)
	mi.visibility_range_end = 140.0
	p.add_child(mi)
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.30
	cyl.height = 0.92
	cs.shape = cyl
	p.add_child(cs)
	p.position = Vector3(pos.x, pos.y + 0.47, pos.z)
	return p
