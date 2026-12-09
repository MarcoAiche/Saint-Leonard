@tool
class_name PermanentStill
extends Node3D
## Dauerhaft nutzbare große Popcorn-Sutton-Schwarzbrennerei zum direkten Platzieren im Godot-Editor.
## Lädt das Low-Poly-Asset popcorn_sutton_still.glb (~317 KB) und ergänzt im Spiel dynamisches Feuer & Kollision.

const STILL_GLB := "res://assets/models/props/popcorn_sutton_still.glb"

@export var label := "Popcorn Sutton Brennerei"


func _ready() -> void:
	if not is_in_group("permanent_still"):
		add_to_group("permanent_still")
	rebuild_visuals()


func rebuild_visuals() -> void:
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()

	var loaded := false
	if ResourceLoader.exists(STILL_GLB):
		var packed := ResourceLoader.load(STILL_GLB) as PackedScene
		if packed != null:
			var inst := packed.instantiate() as Node3D
			if inst != null:
				inst.name = "PopcornStillMesh"
				add_child(inst)
				loaded = true
	if not loaded:
		push_warning("PermanentStill: %s noch nicht importiert." % STILL_GLB)
		return

	# Feuerstelle (StillPot/StillFire) im Steinofen-Bogen — wird von game._update_still_visual() beim Brennen aktiviert
	var pot_grp := Node3D.new()
	pot_grp.name = "StillPot"
	add_child(pot_grp)
	var fire_grp := Node3D.new()
	fire_grp.name = "StillFire"
	fire_grp.position = Vector3(-1.15, 0.10, 0.96)
	fire_grp.visible = Engine.is_editor_hint()  # im Editor als Vorschau sichtbar, im Spiel nur wenn Maische brennt
	pot_grp.add_child(fire_grp)

	var ember_mat := StandardMaterial3D.new()
	ember_mat.albedo_color = Color(1.0, 0.36, 0.05)
	ember_mat.roughness = 0.9
	ember_mat.emission_enabled = true
	ember_mat.emission = Color(1.0, 0.36, 0.05)
	ember_mat.emission_energy_multiplier = 3.0

	var flame_mat := StandardMaterial3D.new()
	flame_mat.albedo_color = Color(1.0, 0.72, 0.14, 0.88)
	flame_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flame_mat.roughness = 0.85
	flame_mat.emission_enabled = true
	flame_mat.emission = Color(1.0, 0.56, 0.10)
	flame_mat.emission_energy_multiplier = 3.6

	var ember_mesh := CylinderMesh.new()
	ember_mesh.top_radius = 0.34
	ember_mesh.bottom_radius = 0.40
	ember_mesh.height = 0.06
	ember_mesh.radial_segments = 8
	var ember_mi := MeshInstance3D.new()
	ember_mi.mesh = ember_mesh
	ember_mi.material_override = ember_mat
	fire_grp.add_child(ember_mi)

	for k in 4:
		var fa := k * TAU / 4.0
		var r_off := 0.14 if k > 0 else 0.0
		var fm := CylinderMesh.new()
		fm.top_radius = 0.015
		fm.bottom_radius = 0.13 if k == 0 else 0.095
		fm.height = 0.46 if k == 0 else 0.34
		fm.radial_segments = 5
		var fmi := MeshInstance3D.new()
		fmi.mesh = fm
		fmi.material_override = flame_mat
		fmi.position = Vector3(cos(fa) * r_off, fm.height * 0.5, sin(fa) * r_off)
		fire_grp.add_child(fmi)

	var fire_light := OmniLight3D.new()
	fire_light.name = "FireLight"
	fire_light.position = Vector3(0.0, 0.32, 0.18)
	fire_light.light_color = Color(1.0, 0.52, 0.16)
	fire_light.omni_range = 7.5
	fire_light.light_energy = 2.2
	fire_grp.add_child(fire_light)

	if not Engine.is_editor_hint():
		# Saubere Low-Cost-Kollision für den breiten Steinofen + Fässer
		var sb := StaticBody3D.new()
		sb.name = "Collision"
		var cs_furnace := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 1.32
		cyl.height = 3.25
		cs_furnace.shape = cyl
		cs_furnace.position = Vector3(-1.15, 1.625, 0.0)
		sb.add_child(cs_furnace)

		var cs_barrels := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(2.45, 1.75, 1.35)
		cs_barrels.shape = box
		cs_barrels.position = Vector3(1.50, 0.875, 0.02)
		sb.add_child(cs_barrels)
		add_child(sb)
