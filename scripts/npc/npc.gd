class_name Npc
extends Node3D
## Einfache Figur, die irgendwo steht (Verkäufer, Wirt, Polizist, Gestrandete).
## Dreht sich zur Spielfigur, wenn sie in der Nähe ist, und wippt leicht.

var model: CharacterModel
var display_name := ""
var look_at_player := true
var _t := 0.0
var _label: Label3D
var _bubble: Label3D
var _say_cd := 0.0
var _say_t := 0.0
var _hit_cd := 0.0
var _alert_pos: Vector3 = Vector3.ZERO
var _alert_t: float = 0.0
var _react_cd: float = 0.0
var _flinch_t: float = 0.0
var _rng := RandomNumberGenerator.new()


func _init(npc_name := "", outfit := {}) -> void:
	display_name = npc_name
	model = CharacterModel.new(outfit)


## Sprechblase über dem Kopf
func say(text: String, seconds := 4.0) -> void:
	if _bubble == null:
		_bubble = Label3D.new()
		_bubble.position.y = 2.95
		_bubble.font_size = 34
		_bubble.pixel_size = 0.006
		_bubble.outline_size = 14
		_bubble.modulate = Color(0.1, 0.08, 0.08)
		_bubble.outline_modulate = Color(1, 1, 1)
		_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_bubble.width = 380
		_bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		add_child(_bubble)
	_bubble.text = text
	_say_t = seconds
	model.set_expression(["happy", "surprised", "happy", "neutral"][_rng.randi() % 4])


func _ready() -> void:
	_rng.randomize()
	_say_cd = _rng.randf_range(1.0, 6.0)
	add_child(model)
	if not display_name.is_empty():
		_label = Label3D.new()
		_label.text = display_name
		_label.position.y = 2.55
		_label.font_size = 40
		_label.pixel_size = 0.006
		_label.outline_size = 10
		_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_label.visibility_range_end = 30.0
		add_child(_label)
	if Economy.is_important_npc(display_name):
		var hb := StaticBody3D.new()
		hb.name = "BulletHitbox"
		hb.collision_layer = 32
		hb.collision_mask = 0
		hb.set_meta("important_npc", self)
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.76, 1.85, 0.76)
		cs.shape = box
		cs.position = Vector3(0.0, 0.95, 0.0)
		hb.add_child(cs)
		add_child(hb)
	if not GameState.noise_made.is_connected(_on_noise):
		GameState.noise_made.connect(_on_noise)


func _exit_tree() -> void:
	if GameState.noise_made.is_connected(_on_noise):
		GameState.noise_made.disconnect(_on_noise)


func _on_noise(pos: Vector3, radius: float, kind: String) -> void:
	if not is_inside_tree():
		return
	var res: Dictionary = NpcPerception.evaluate_noise(global_position, pos, radius, kind, _react_cd)
	if res.is_empty():
		return
	_alert_pos = pos
	_alert_t = float(res.alert_time)
	_react_cd = float(res.cooldown)
	_flinch_t = 0.25 if bool(res.flinch) else 0.0
	say(NpcLines.pick_reaction(str(res.kind), _rng), 3.5)
	model.set_expression(str(res.expression))


func on_shot() -> bool:
	if _hit_cd > 0.0:
		return false
	_hit_cd = 4.0
	say("Heast, bist narrisch?! Das kostet dich €1.000!", 5.0)
	model.set_expression("pain")
	return true


func _process(delta: float) -> void:
	_t += delta
	_say_cd -= delta
	_say_t -= delta
	_hit_cd = maxf(0.0, _hit_cd - delta)
	_alert_t = maxf(0.0, _alert_t - delta)
	_react_cd = maxf(0.0, _react_cd - delta)
	_flinch_t = maxf(0.0, _flinch_t - delta)
	if _bubble:
		_bubble.visible = _say_t > 0.0
	var cam0 := get_viewport().get_camera_3d()
	if cam0 and _alert_t <= 0.0 and _say_cd <= 0.0 and cam0.global_position.distance_to(global_position) < 7.0:
		say(NpcLines.pick_ambient(display_name, GameState.weather, GameState.is_night(), _rng))
		_say_cd = _rng.randf_range(14.0, 26.0)
	model.animate(delta, 0.0)
	var hop: float = sin((_flinch_t / 0.25) * PI) * 0.14 if _flinch_t > 0.0 else 0.0
	model.position.y = sin(_t * 1.7) * 0.01 + hop
	if _alert_t > 0.0:
		var da: Vector3 = _alert_pos - global_position
		if da.length_squared() > 0.01:
			var want_a: float = atan2(da.x, da.z)
			rotation.y = lerp_angle(rotation.y, want_a, 1.0 - exp(-delta * 7.0))
	elif look_at_player:
		var cam := get_viewport().get_camera_3d()
		if cam and cam.global_position.distance_to(global_position) < 12.0:
			var d := cam.global_position - global_position
			var want := atan2(d.x, d.z)
			rotation.y = lerp_angle(rotation.y, want, 1.0 - exp(-delta * 3.0))
