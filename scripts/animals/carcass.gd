class_name Carcass
extends RigidBody3D
## Erlegtes Tier. Fällt per Physik um (statt Ragdoll), kann getragen, auf den Pickup geladen
## oder mit dem Messer ausgenommen werden (gibt Fleisch, Fell, Geweih ...).

var species := "deer"
var male := false
var net_id := 0
var carried := false
var sold := false
var model: Node3D
var world: WorldBuilder = null
var _ragdoll_sim: PhysicalBoneSimulator3D = null
var _ragdoll_skel: Skeleton3D = null
var _ragdoll_root_bone := -1
var _limb_nodes: Array[Node3D] = []
var _limb_bodies: Array[RigidBody3D] = []
var _limb_joints: Array[Joint3D] = []
var _ragdoll_t := 0.0
var _calm_t := 0.0
var _ragdoll_frozen := false


func _ready() -> void:
	add_to_group("carcass")
	collision_layer = 16
	collision_mask = 1 | 4 | 16
	var info: Dictionary = Animal.SPECIES[species]
	var s: float = info.size * (1.5 if (species == "deer" and male) else 1.0)
	mass = 60.0 * s * s
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.6, 0.6, 1.4) * s
	cs.shape = box
	cs.position.y = 0.8 * s
	add_child(cs)
	angular_damp = 2.8
	linear_damp = 0.5


func take_model(m: Node3D, limbs: Array = []) -> void:
	model = m
	m.get_parent().remove_child(m)
	add_child(m)
	m.position = Vector3.ZERO
	_limb_nodes.clear()
	for ln in limbs:
		if ln is Node3D and is_instance_valid(ln):
			_limb_nodes.append(ln as Node3D)


func start_ragdoll(impulse: Vector3) -> void:
	if model == null or _ragdoll_frozen:
		return
	var skel := model.find_children("*", "Skeleton3D", true, false)
	if not skel.is_empty() and skel[0] is Skeleton3D:
		_start_skeleton_ragdoll(skel[0] as Skeleton3D, impulse)
	elif not _limb_nodes.is_empty():
		_start_procedural_ragdoll(impulse)


func _start_skeleton_ragdoll(skel: Skeleton3D, impulse: Vector3) -> void:
	var anims := model.find_children("*", "AnimationPlayer", true, false)
	for ap in anims:
		if ap is AnimationPlayer:
			(ap as AnimationPlayer).stop()
	_ragdoll_skel = skel
	_ragdoll_sim = PhysicalBoneSimulator3D.new()
	skel.add_child(_ragdoll_sim)
	var info: Dictionary = Animal.SPECIES[species]
	var s: float = info.size * (1.5 if (species == "deer" and male) else 1.0)
	var bone_cnt := skel.get_bone_count()
	var root_pb: PhysicalBone3D = null
	var added := 0
	for i in bone_cnt:
		var bname := skel.get_bone_name(i)
		var low := bname.to_lower()
		var keep := low.contains("pelvis") or low.contains("hips") or low.contains("spine") or low.contains("chest") or low.contains("neck") or low.contains("head") or low.contains("thigh") or low.contains("leg") or low.contains("shoulder")
		if not keep and added >= 6:
			continue
		if not keep and i > 6:
			continue
		var pb := PhysicalBone3D.new()
		pb.bone_name = bname
		pb.joint_type = PhysicalBone3D.JOINT_TYPE_CONE
		pb.mass = maxf(2.0, mass * 0.1)
		pb.angular_damp = 3.0
		pb.linear_damp = 0.5
		pb.collision_layer = 0
		pb.collision_mask = 1
		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.08 * s
		cap.height = 0.26 * s
		cs.shape = cap
		pb.add_child(cs)
		_ragdoll_sim.add_child(pb)
		added += 1
		if _ragdoll_root_bone < 0 or low.contains("pelvis") or low.contains("hips") or low.contains("spine"):
			if _ragdoll_root_bone < 0 or low.contains("pelvis") or low.contains("hips"):
				_ragdoll_root_bone = i
				root_pb = pb
		if added >= 10:
			break
	if added == 0:
		_ragdoll_sim.queue_free()
		_ragdoll_sim = null
		return
	freeze = true
	collision_layer = 16
	collision_mask = 0
	_ragdoll_sim.physical_bones_start_simulation()
	if root_pb:
		root_pb.apply_central_impulse(impulse * 0.35)


func _start_procedural_ragdoll(impulse: Vector3) -> void:
	for ln in _limb_nodes:
		if not is_instance_valid(ln) or not ln.is_inside_tree():
			continue
		var xf := ln.global_transform
		var rb := RigidBody3D.new()
		rb.mass = 2.5
		rb.angular_damp = 3.2
		rb.linear_damp = 0.6
		rb.collision_layer = 0
		rb.collision_mask = 1
		var cs := CollisionShape3D.new()
		var sph := SphereShape3D.new()
		sph.radius = 0.08
		cs.shape = sph
		rb.add_child(cs)
		get_parent().add_child(rb)
		rb.global_transform = xf
		ln.get_parent().remove_child(ln)
		rb.add_child(ln)
		ln.transform = Transform3D.IDENTITY
		rb.linear_velocity = impulse * 0.6 + Vector3(randf_range(-0.8, 0.8), 0.4, randf_range(-0.8, 0.8))
		var joint := PinJoint3D.new()
		get_parent().add_child(joint)
		joint.global_position = xf.origin
		joint.node_a = get_path()
		joint.node_b = rb.get_path()
		_limb_bodies.append(rb)
		_limb_joints.append(joint)


func freeze_ragdoll() -> void:
	if _ragdoll_frozen:
		return
	_ragdoll_frozen = true
	if _ragdoll_sim and is_instance_valid(_ragdoll_sim) and _ragdoll_skel and _ragdoll_root_bone >= 0:
		var bone_world := _ragdoll_skel.global_transform * _ragdoll_skel.get_bone_global_pose(_ragdoll_root_bone)
		var delta_xz := Vector3(bone_world.origin.x - global_position.x, 0.0, bone_world.origin.z - global_position.z)
		if delta_xz.length() > 0.1 and model:
			global_position += delta_xz
			model.global_position -= delta_xz
		for pb in _ragdoll_sim.get_children():
			if pb is PhysicalBone3D:
				PhysicsServer3D.body_set_mode((pb as PhysicalBone3D).get_rid(), PhysicsServer3D.BODY_MODE_STATIC)
	for rb in _limb_bodies:
		if is_instance_valid(rb):
			rb.freeze = true
			rb.linear_velocity = Vector3.ZERO
			rb.angular_velocity = Vector3.ZERO
			rb.sleeping = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	sleeping = true


func display_name() -> String:
	var n: String = Animal.SPECIES[species].name
	if species == "deer" and male:
		n = "Rehbock"
	return n


## Beute beim Ausnehmen
func loot() -> Dictionary:
	var info: Dictionary = Animal.SPECIES[species]
	var out: Dictionary = info.loot.duplicate()
	if male:
		for k in info.male_loot:
			out[k] = out.get(k, 0) + info.male_loot[k]
	return out


const BLUEPRINT_PRICES := {
	deer = 300,
	legend = 650,
	boar = 220,
	rabbit = 25,
	mutant_rabbit = 120,
	bear = 450,
	bigfoot = 1000,
	fox = 120,
}


func _physics_process(delta: float) -> void:
	if carried or world == null:
		return
	if not _ragdoll_frozen:
		_ragdoll_t += delta
		var spd := linear_velocity.length()
		_calm_t = (_calm_t + delta) if spd < 0.15 else 0.0
		if _ragdoll_t >= 4.0 or (_ragdoll_t >= 1.2 and _calm_t >= 1.0):
			freeze_ragdoll()
	if freeze:
		return
	var gy := world.height_at(global_position.x, global_position.z)
	if global_position.y < gy:
		global_position.y = gy
		if linear_velocity.y < 0.0:
			linear_velocity.y = 0.0


## Wert beim Verkauf des ganzen Tiers bei der Fleischerei / Lucky Buck
func sell_value() -> int:
	if BLUEPRINT_PRICES.has(species):
		return int(BLUEPRINT_PRICES[species])
	return 100


func set_carried(on: bool) -> void:
	carried = on
	if on:
		freeze_ragdoll()
		if _ragdoll_sim and is_instance_valid(_ragdoll_sim):
			_ragdoll_sim.physical_bones_stop_simulation()
		for j in _limb_joints:
			if is_instance_valid(j):
				j.queue_free()
		_limb_joints.clear()
		for i in _limb_bodies.size():
			var rb := _limb_bodies[i]
			if is_instance_valid(rb):
				for ch in rb.get_children():
					if ch is Node3D and not ch is CollisionShape3D:
						var n3 := ch as Node3D
						var xf := n3.global_transform
						rb.remove_child(n3)
						model.add_child(n3)
						n3.global_transform = xf
				rb.queue_free()
		_limb_bodies.clear()
	freeze = on or (_ragdoll_sim != null and not _ragdoll_frozen)
	collision_layer = 0 if on else 16
	collision_mask = 0 if on else (1 | 4 | 16)


func _exit_tree() -> void:
	for j in _limb_joints:
		if is_instance_valid(j):
			j.queue_free()
	for rb in _limb_bodies:
		if is_instance_valid(rb):
			rb.queue_free()
