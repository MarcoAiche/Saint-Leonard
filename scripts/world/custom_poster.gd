@tool
class_name CustomPoster
extends Node3D
## Wiederverwendbares Bild-/Poster-Prop für echte JPG/PNG-Bilder im Godot-Editor.
## Einfach in main.tscn ziehen und im Inspector unter „Image“ ein Bild auswählen.

@export var image: Texture2D:
	set(v):
		image = v
		if is_inside_tree():
			_rebuild()

@export_range(0.1, 12.0, 0.05) var width: float = 0.8:
	set(v):
		width = maxf(v, 0.05)
		if is_inside_tree():
			_rebuild()

@export var auto_aspect: bool = true:
	set(v):
		auto_aspect = v
		if is_inside_tree():
			_rebuild()

@export_range(0.1, 12.0, 0.05) var height: float = 1.0:
	set(v):
		height = maxf(v, 0.05)
		if is_inside_tree():
			_rebuild()

@export var show_frame: bool = true:
	set(v):
		show_frame = v
		if is_inside_tree():
			_rebuild()

@export var frame_color: Color = Color(0.28, 0.17, 0.09, 1.0):
	set(v):
		frame_color = v
		if is_inside_tree():
			_rebuild()

@export var double_sided: bool = false:
	set(v):
		double_sided = v
		if is_inside_tree():
			_rebuild()


func _ready() -> void:
	_rebuild()


func _ensure_mesh(node_name: String) -> MeshInstance3D:
	var existing := get_node_or_null(node_name)
	if existing is MeshInstance3D:
		return existing as MeshInstance3D
	var mi := MeshInstance3D.new()
	mi.name = node_name
	add_child(mi)
	return mi


func _rebuild() -> void:
	var h: float = height
	if auto_aspect and image != null:
		var sz: Vector2 = image.get_size()
		if sz.x > 0.0 and sz.y > 0.0:
			h = width * (sz.y / sz.x)

	var frame_mi := _ensure_mesh("_Frame")
	frame_mi.visible = show_frame
	var fmesh := BoxMesh.new()
	fmesh.size = Vector3(width + 0.08, h + 0.08, 0.04)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = frame_color
	fmat.roughness = 0.85
	fmesh.material = fmat
	frame_mi.mesh = fmesh

	var photo_mi := _ensure_mesh("_Photo")
	var pmesh := QuadMesh.new()
	pmesh.size = Vector2(width, h)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_texture = image
	pmat.albedo_color = Color.WHITE if image != null else Color(0.75, 0.72, 0.65, 1.0)
	pmat.roughness = 0.85
	pmat.cull_mode = BaseMaterial3D.CULL_DISABLED if double_sided else BaseMaterial3D.CULL_BACK
	pmesh.material = pmat
	photo_mi.mesh = pmesh
	photo_mi.position = Vector3(0.0, 0.0, 0.022 if show_frame else 0.005)
	photo_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
