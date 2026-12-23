@tool
class_name BedLayout
extends Node3D
## Visuell im Godot-Editor bearbeitbare Ladeflächen-Szene (CargoSlots, Plane, Spanngurte).
## Im Editor erscheint automatisch eine 1:1-Fahrzeugvorschau und Fass-Platzhalter pro Slot.

@export var vehicle_id: String = "l200"
@export var show_editor_preview: bool = true:
	set(v):
		show_editor_preview = v
		if Engine.is_editor_hint() and is_inside_tree():
			_rebuild_editor_preview()

const PREVIEW_NAME := "_EditorTruckPreview"
const DUMMY_NAME := "_SlotDummy"


func _ready() -> void:
	if Engine.is_editor_hint():
		_rebuild_editor_preview()
		_setup_slot_dummies()


func _rebuild_editor_preview() -> void:
	var old := get_node_or_null(PREVIEW_NAME)
	if old != null:
		remove_child(old)
		old.queue_free()
	if not show_editor_preview:
		return
	var loaded := VehicleCatalog.load_vehicle_glb(vehicle_id, false, 1)
	if loaded.root != null:
		var preview: Node3D = loaded.root
		preview.name = PREVIEW_NAME
		add_child(preview)
		preview.owner = null


func _setup_slot_dummies() -> void:
	var slots_root := get_node_or_null("CargoSlots")
	if slots_root == null:
		return
	for ch in slots_root.get_children():
		if ch is Node3D:
			_attach_dummy(ch as Node3D)
	if not slots_root.child_entered_tree.is_connected(_on_slot_added):
		slots_root.child_entered_tree.connect(_on_slot_added)


func _on_slot_added(node: Node) -> void:
	if Engine.is_editor_hint() and node is Node3D:
		call_deferred("_attach_dummy", node as Node3D)


func _attach_dummy(slot: Node3D) -> void:
	if not is_instance_valid(slot) or slot.get_node_or_null(DUMMY_NAME) != null:
		return
	var mi := MeshInstance3D.new()
	mi.name = DUMMY_NAME
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.16
	cyl.bottom_radius = 0.16
	cyl.height = 0.48
	cyl.radial_segments = 16
	mi.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.62, 0.15, 0.55)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = mat
	mi.position = Vector3(0.0, 0.24, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	slot.add_child(mi)
	mi.owner = null


func get_slot_positions() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var slots_root := get_node_or_null("CargoSlots")
	if slots_root == null:
		return out
	for ch in slots_root.get_children():
		if ch is Node3D:
			out.append((ch as Node3D).position)
	return out


func get_tarp_node() -> Node3D:
	return get_node_or_null("Tarp") as Node3D


func get_straps_node() -> Node3D:
	return get_node_or_null("Straps") as Node3D
