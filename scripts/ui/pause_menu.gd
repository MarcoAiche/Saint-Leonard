class_name PauseMenu
extends Control
## Modernes Pause-Menü im alpinen Hütten-/Frosted-Glass-Stil (1920x1080 Referenz-Dashboard).
## Arbeitet auch im pausierten Zustand (PROCESS_MODE_ALWAYS) und isoliert sein dunkles Theme vom HUD.

signal resume_requested
signal save_requested
signal menu_requested
signal quit_requested
signal shortcut_requested(kind: String)

const COL_PANEL := Color(0.082, 0.118, 0.118, 0.90)
const COL_CARD := Color(0.072, 0.106, 0.108, 0.93)
const COL_PILL := Color(0.068, 0.098, 0.100, 0.92)
const COL_BORDER := Color(0.75, 0.63, 0.39, 0.44)
const COL_BORDER_SUBTLE := Color(0.55, 0.58, 0.54, 0.28)
const COL_GOLD := Color(0.90, 0.72, 0.30)
const COL_TEAL := Color(0.16, 0.44, 0.44)
const COL_TEAL_BRIGHT := Color(0.18, 0.54, 0.51)
const COL_GREEN := Color(0.30, 0.65, 0.26)
const COL_GREEN_BAR := Color(0.35, 0.77, 0.28)
const COL_RED_BG := Color(0.33, 0.13, 0.12, 0.92)
const COL_RED_BORDER := Color(0.68, 0.28, 0.25, 0.72)
const COL_TEXT := Color(0.96, 0.94, 0.89)
const COL_MUTED := Color(0.66, 0.70, 0.67)

const BLUR_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * 4.5;
	vec3 col = vec3(0.0);
	col += texture(screen_tex, SCREEN_UV + vec2(-px.x, -px.y)).rgb;
	col += texture(screen_tex, SCREEN_UV + vec2(0.0, -px.y)).rgb;
	col += texture(screen_tex, SCREEN_UV + vec2(px.x, -px.y)).rgb;
	col += texture(screen_tex, SCREEN_UV + vec2(-px.x, 0.0)).rgb;
	col += texture(screen_tex, SCREEN_UV).rgb;
	col += texture(screen_tex, SCREEN_UV + vec2(px.x, 0.0)).rgb;
	col += texture(screen_tex, SCREEN_UV + vec2(-px.x, px.y)).rgb;
	col += texture(screen_tex, SCREEN_UV + vec2(0.0, px.y)).rgb;
	col += texture(screen_tex, SCREEN_UV + vec2(px.x, px.y)).rgb;
	col /= 9.0;
	col = mix(col, vec3(0.03, 0.05, 0.05), 0.52);
	COLOR = vec4(col, 1.0);
}
"""

var _wood_tex: Texture2D
var _knob_tex: Texture2D
var _blur_rect: ColorRect
var _center: CenterContainer
var _nav_btns := {}
var _nav_bars := {}
var _pages := {}
var _active_tab := "settings"

# Status-Pills oben
var _money_lbl: Label
var _time_lbl: Label
var _loc_lbl: Label
var _online_lbl: Label

# Schnelleinstellungen
var _quick_box: VBoxContainer
var _adv_box: VBoxContainer
var _adv_scroll: ScrollContainer
var _adv_btn: Button
var _adv_open := false
var _sliders := {}
var _toggles := {}
var _minimap_toggle: _PillToggle

# Lageplan & Status
var _topo_map: _TopoMiniMap
var _hp_bar: ProgressBar
var _stamina_bar: ProgressBar
var _fuel_bar: ProgressBar
var _fuel_pct_lbl: Label
var _obj_lbl: Label

# Karte & Orte Tab
var _poi_list: VBoxContainer
var _poi_entries: Array = []

# Fehler melden Tab
const BUG_LIST_PATH := "/Users/s.h./Documents/Saint Leonard/Gemeldete Fehler.md"
var _bug_edit: TextEdit
var _bug_status: Label
var _bug_list: VBoxContainer

var _last_game: Node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_wood_tex = _make_wood_texture()
	_knob_tex = _make_circle_texture(22, COL_GOLD, Color(0.99, 0.91, 0.65))
	theme = _make_theme()
	_build_ui()


func setup(world: WorldBuilder, landmarks: Landmarks) -> void:
	if _topo_map and world:
		_topo_map.setup(world, landmarks)
	_poi_entries.clear()
	if landmarks:
		if not landmarks.pub.is_empty():
			_poi_entries.append({name = "Gasthaus Pirtscher", pos = Vector2(landmarks.pub.pos.x, landmarks.pub.pos.z)})
		if not landmarks.gas.is_empty():
			_poi_entries.append({name = "Tankstelle", pos = Vector2(landmarks.gas.pos.x, landmarks.gas.pos.z)})
		if not landmarks.dealer.is_empty():
			_poi_entries.append({name = "Autohaus Villach", pos = Vector2(landmarks.dealer.pos.x, landmarks.dealer.pos.z)})
		for id in ["super", "bauhaus", "gun", "butcher", "police"]:
			if landmarks.shops.has(id):
				var sp: Vector3 = landmarks.shops[id].door
				_poi_entries.append({name = Items.SHOP_NAMES.get(id, "Polizei"), pos = Vector2(sp.x, sp.z)})
	if world and world.get_parent() and world.get_parent().get("hall"):
		var fh: Node3D = world.get_parent().get("hall")
		_poi_entries.append({name = "Feuerwehrhaus Korpitsch", pos = Vector2(fh.global_position.x, fh.global_position.z)})


func refresh(game: Node, place_name: String) -> void:
	_last_game = game
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _blur_rect:
		_blur_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _center:
		_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_money_lbl.text = "€ %s" % _fmt_dots(GameState.money)
	_time_lbl.text = "Tag %d · %s" % [GameState.day, GameState.clock_text()]
	var loc := place_name.strip_edges()
	_loc_lbl.text = loc if not loc.is_empty() else "Saint Leonard"
	if Net.active():
		var n := maxi(1, Net.peers.size())
		_online_lbl.text = "%d Freund%s online" % [n, "" if n == 1 else "e"]
	else:
		_online_lbl.text = "Solo · Lokal"

	for k in _sliders:
		var s: HSlider = _sliders[k]
		s.set_value_no_signal(float(Settings.get_v(k)))
	for k in _toggles:
		var t: _PillToggle = _toggles[k]
		t.set_pressed_no_signal(bool(Settings.get_v(k)))
	if _minimap_toggle:
		_minimap_toggle.set_pressed_no_signal(GameState.minimap_on)

	_hp_bar.value = clampf(GameState.health, 0.0, 100.0)
	_stamina_bar.value = clampf(GameState.stamina, 0.0, 100.0)
	var truck_fuel := float(GameState.truck.get("fuel", Truck.TANK))
	var truck_cap := Truck.TANK
	if game and game.get("car") and is_instance_valid(game.car) and game.car.has_method("tank_capacity"):
		truck_cap = game.car.tank_capacity()
	var fuel_pct := clampf(truck_fuel / maxf(truck_cap, 1.0) * 100.0, 0.0, 100.0)
	_fuel_bar.value = fuel_pct
	_fuel_pct_lbl.text = "%d%%" % roundi(fuel_pct)

	var obj := ""
	if game and game.get("missions") and game.missions.has_method("pub_talk_text"):
		obj = str(game.missions.pub_talk_text())
	if obj.is_empty():
		obj = "Sprich mit Tschauli vorm Gasthaus" if not GameState.story.get("talked", false) else "Erkunde Saint Leonard & geh auf Jagd"
	_obj_lbl.text = "Aktuell: %s" % obj

	var ppos := Vector2.ZERO
	if game and game.get("player") and is_instance_valid(game.player):
		var p3: Vector3 = game.player.global_position
		ppos = Vector2(p3.x, p3.z)
	if _topo_map:
		_topo_map.player_pos = ppos
		_topo_map.queue_redraw()
	_rebuild_poi_list(ppos)
	_refresh_bug_list()
	_select_tab(_active_tab)


func _build_ui() -> void:
	# 1. Weichgezeichneter abgedunkelter Hintergrund über BackBufferCopy
	var bbc := BackBufferCopy.new()
	bbc.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(bbc)

	_blur_rect = ColorRect.new()
	_blur_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_blur_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	if DisplayServer.get_name() != "headless":
		var sh := Shader.new()
		sh.code = BLUR_SHADER
		var sm := ShaderMaterial.new()
		sm.shader = sh
		_blur_rect.material = sm
	else:
		_blur_rect.color = Color(0.04, 0.06, 0.06, 0.72)
	add_child(_blur_rect)

	# 2. Zentriertes 2-Spalten-Dashboard für 1920x1080 Canvas
	_center = CenterContainer.new()
	_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_center)

	var frame := MarginContainer.new()
	frame.custom_minimum_size = Vector2(1660, 910)
	frame.add_theme_constant_override("margin_left", 24)
	frame.add_theme_constant_override("margin_right", 24)
	frame.add_theme_constant_override("margin_top", 20)
	frame.add_theme_constant_override("margin_bottom", 20)
	_center.add_child(frame)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 30)
	frame.add_child(cols)

	_build_left_panel(cols)
	_build_right_panel(cols)


func _build_left_panel(parent: Control) -> void:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(430, 870)
	panel.add_theme_stylebox_override("panel", _glass_box(COL_PANEL, 20, 1, COL_BORDER, 26))
	parent.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 13)
	panel.add_child(vb)

	# Logo
	var logo := TextureRect.new()
	logo.texture = load("res://assets/ui/logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(360, 195)
	vb.add_child(logo)

	var sp_top := Control.new()
	sp_top.custom_minimum_size.y = 8
	vb.add_child(sp_top)

	# Primär-Knopf WEITERSPIELEN
	var resume := _nav_button("WEITERSPIELEN", "play", COL_GREEN, Color(0.38, 0.80, 0.32), true)
	resume.pressed.connect(func():
		Sfx.play_2d(self, Sfx.click(), -6.0)
		resume_requested.emit())
	vb.add_child(resume)

	# Navigations-Tabs
	for item in [
		["map", "KARTE & ORTE", "compass"],
		["settings", "EINSTELLUNGEN", "gear"],
		["controls", "STEUERUNG", "gamepad"],
		["bug", "FEHLER MELDEN", "flag"],
	]:
		var tid: String = item[0]
		var btn := _nav_button(item[1], item[2], Color(0.12, 0.16, 0.16, 0.90), COL_BORDER_SUBTLE, false, tid)
		btn.pressed.connect(func():
			Sfx.play_2d(self, Sfx.click(), -6.0)
			_select_tab(tid))
		_nav_btns[tid] = btn
		vb.add_child(btn)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(spacer)

	# Trennlinie
	var sep := ColorRect.new()
	sep.color = Color(COL_BORDER.r, COL_BORDER.g, COL_BORDER.b, 0.32)
	sep.custom_minimum_size.y = 1
	vb.add_child(sep)

	var sp_div := Control.new()
	sp_div.custom_minimum_size.y = 4
	vb.add_child(sp_div)

	var menu_btn := _nav_button("ZUM HAUPTMENÜ", "door", Color(0.12, 0.16, 0.16, 0.90), COL_BORDER_SUBTLE)
	menu_btn.pressed.connect(func():
		Sfx.play_2d(self, Sfx.click(), -6.0)
		menu_requested.emit())
	vb.add_child(menu_btn)

	var quit_btn := _nav_button("BEENDEN", "power", COL_RED_BG, COL_RED_BORDER)
	quit_btn.pressed.connect(func():
		Sfx.play_2d(self, Sfx.click(), -6.0)
		quit_requested.emit())
	vb.add_child(quit_btn)


func _build_right_panel(parent: Control) -> void:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(1150, 870)
	panel.add_theme_stylebox_override("panel", _glass_box(COL_PANEL, 20, 1, COL_BORDER, 28))
	parent.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 22)
	panel.add_child(vb)

	# Top-Status-Leiste (4 Pills)
	var pills := HBoxContainer.new()
	pills.add_theme_constant_override("separation", 16)
	vb.add_child(pills)
	_money_lbl = _status_pill(pills, "coin", "€ 0")
	_time_lbl = _status_pill(pills, "sun", "Tag 1 · 11:00")
	_loc_lbl = _status_pill(pills, "pin", "Saint Leonard", true)
	_online_lbl = _status_pill(pills, "dot", "Solo · Lokal")

	# Inhaltsbereich (umschaltbare Tabs)
	var body := Control.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.clip_contents = true
	vb.add_child(body)

	_pages["settings"] = _build_tab_settings(body)
	_pages["map"] = _build_tab_map(body)
	_pages["controls"] = _build_tab_controls(body)
	_pages["bug"] = _build_tab_bug(body)

	# Keycap-Fußleiste
	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	footer.add_theme_constant_override("separation", 18)
	vb.add_child(footer)
	_keycap_hint(footer, "ESC", "Zurück", func(): resume_requested.emit())
	_footer_dot(footer)
	_keycap_hint(footer, "M", "Große Karte", func(): shortcut_requested.emit("map"))
	_footer_dot(footer)
	_keycap_hint(footer, "I", "Inventar", func(): shortcut_requested.emit("inventory"))
	_footer_dot(footer)
	_keycap_hint(footer, "P", "Handy", func(): shortcut_requested.emit("phone"))


func _build_tab_settings(parent: Control) -> Control:
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 24)
	parent.add_child(row)

	# Linke Karte: Schnelleinstellungen
	var c1 := _wood_card("Schnelleinstellungen")
	c1.card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(c1.card)
	var b1: VBoxContainer = c1.body
	b1.add_theme_constant_override("separation", 14)

	_quick_box = VBoxContainer.new()
	_quick_box.add_theme_constant_override("separation", 18)
	_quick_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b1.add_child(_quick_box)

	_add_slider(_quick_box, "Lautstärke", "volume", 0.0, 1.0, 0.05)
	_add_slider(_quick_box, "Mausempfindlichkeit", "sensitivity", 0.2, 3.0, 0.05)
	_add_slider(_quick_box, "Sichtfeld (FOV)", "fov", 55.0, 100.0, 1.0)

	var sp_s := Control.new()
	sp_s.custom_minimum_size.y = 8
	_quick_box.add_child(sp_s)

	_add_setting_toggle(_quick_box, "Vollbild", "fullscreen")
	_add_setting_toggle(_quick_box, "VSync", "vsync")
	_minimap_toggle = _add_custom_toggle(_quick_box, "Minimap", GameState.minimap_on, func(on: bool):
		GameState.minimap_on = on
		if _last_game and _last_game.get("hud"):
			_last_game.hud.set_minimap(on))

	# Erweiterte Einstellungen (aufklappbar, hält den Default-Screen exakt wie im Bild)
	_adv_scroll = ScrollContainer.new()
	_adv_scroll.visible = false
	_adv_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_adv_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	b1.add_child(_adv_scroll)
	_adv_box = VBoxContainer.new()
	_adv_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_adv_box.add_theme_constant_override("separation", 12)
	_adv_scroll.add_child(_adv_box)

	_add_slider(_adv_box, "SFX-Lautstärke", "sfx_volume", 0.0, 1.0, 0.05)
	_add_slider(_adv_box, "Ambience-Lautstärke", "ambience_volume", 0.0, 1.0, 0.05)
	_add_slider(_adv_box, "Voice-Lautstärke", "voice_volume", 0.0, 1.0, 0.05)
	_add_slider(_adv_box, "Radio-Lautstärke", "radio_volume", 0.0, 1.0, 0.05)
	_add_setting_toggle(_adv_box, "Maus invertieren", "invert_y")
	_add_slider(_adv_box, "Auflösung (Skalierung)", "render_scale", 0.5, 1.0, 0.05)
	_add_slider(_adv_box, "Schatten (0–2)", "shadows", 0.0, 2.0, 1.0)
	_add_slider(_adv_box, "Sichtweite Bäume", "view_distance", 0.4, 1.5, 0.05)

	_adv_btn = Button.new()
	_adv_btn.text = "Weitere Audio- & Grafikregler ▸"
	_adv_btn.flat = true
	_adv_btn.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_adv_btn.add_theme_font_size_override("font_size", 15)
	_adv_btn.add_theme_color_override("font_color", COL_MUTED)
	_adv_btn.add_theme_color_override("font_hover_color", COL_GOLD)
	_adv_btn.pressed.connect(func():
		_adv_open = not _adv_open
		_quick_box.visible = not _adv_open
		_adv_scroll.visible = _adv_open
		_adv_btn.text = "◂ Zurück zu Schnelleinstellungen" if _adv_open else "Weitere Audio- & Grafikregler ▸")
	b1.add_child(_adv_btn)

	# Rechte Karte: Lageplan & Status
	var c2 := _wood_card("Lageplan & Status")
	c2.card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(c2.card)
	var b2: VBoxContainer = c2.body
	b2.add_theme_constant_override("separation", 14)

	var map_frame := PanelContainer.new()
	map_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_frame.custom_minimum_size = Vector2(0, 270)
	map_frame.add_theme_stylebox_override("panel", _glass_box(Color(0.24, 0.22, 0.18, 1.0), 12, 1, COL_BORDER_SUBTLE, 0))
	b2.add_child(map_frame)

	_topo_map = _TopoMiniMap.new()
	_topo_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_topo_map.clicked.connect(func(): shortcut_requested.emit("map"))
	map_frame.add_child(_topo_map)

	_hp_bar = _status_bar(b2, "Gesundheit", COL_GREEN_BAR)
	_stamina_bar = _status_bar(b2, "Ausdauer", COL_TEAL_BRIGHT)
	var fuel_res := _status_bar_with_pct(b2, "Pickup-Tank", COL_GOLD)
	_fuel_bar = fuel_res.bar
	_fuel_pct_lbl = fuel_res.pct

	_obj_lbl = Label.new()
	_obj_lbl.text = "Aktuell: Sprich mit Tschauli"
	_obj_lbl.add_theme_font_size_override("font_size", 16)
	_obj_lbl.add_theme_color_override("font_color", COL_MUTED)
	_obj_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b2.add_child(_obj_lbl)

	return row


func _build_tab_map(parent: Control) -> Control:
	var c := _wood_card("Karte, Orte & Spielstand")
	(c.card as Control).set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(c.card)
	var b: VBoxContainer = c.body
	b.add_theme_constant_override("separation", 16)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 16)
	b.add_child(actions)

	var big_btn := Button.new()
	big_btn.text = "Große Weltkarte öffnen [M]"
	big_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	big_btn.custom_minimum_size.y = 54
	big_btn.add_theme_font_size_override("font_size", 18)
	big_btn.add_theme_stylebox_override("normal", _glass_box(COL_TEAL, 12, 1, COL_GOLD, 12))
	big_btn.add_theme_stylebox_override("hover", _glass_box(COL_TEAL_BRIGHT, 12, 1, COL_GOLD, 12))
	big_btn.pressed.connect(func():
		Sfx.play_2d(self, Sfx.click(), -6.0)
		shortcut_requested.emit("map"))
	actions.add_child(big_btn)

	var save_btn := Button.new()
	save_btn.text = "Spielstand jetzt speichern"
	save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_btn.custom_minimum_size.y = 54
	save_btn.add_theme_font_size_override("font_size", 18)
	save_btn.add_theme_stylebox_override("normal", _glass_box(COL_GREEN, 12, 1, Color(0.42, 0.84, 0.36), 12))
	save_btn.add_theme_stylebox_override("hover", _glass_box(COL_GREEN.lightened(0.12), 12, 1, Color(0.55, 0.92, 0.48), 12))
	save_btn.pressed.connect(func():
		Sfx.play_2d(self, Sfx.click(), -6.0)
		save_requested.emit())
	actions.add_child(save_btn)

	var sub := Label.new()
	sub.text = "Wichtige Orte in der Nähe"
	sub.add_theme_font_size_override("font_size", 18)
	sub.add_theme_color_override("font_color", COL_GOLD)
	b.add_child(sub)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	b.add_child(scroll)

	_poi_list = VBoxContainer.new()
	_poi_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_poi_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_poi_list)
	return c.card


func _build_tab_controls(parent: Control) -> Control:
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 24)
	parent.add_child(row)

	for pair in [["Zu Fuß & Jagd", Hud.HELP_WALK], ["Im Fahrzeug", Hud.HELP_DRIVE]]:
		var c := _wood_card(pair[0])
		c.card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(c.card)
		var l := Label.new()
		l.text = pair[1]
		l.add_theme_font_size_override("font_size", 20)
		l.add_theme_color_override("font_color", COL_TEXT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_vertical = Control.SIZE_EXPAND_FILL
		c.body.add_child(l)
	return row


func _build_tab_bug(parent: Control) -> Control:
	var c := _wood_card("Fehler melden")
	(c.card as Control).set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(c.card)
	var b: VBoxContainer = c.body
	b.add_theme_constant_override("separation", 14)

	var info := Label.new()
	info.text = "Beschreibe kurz, was passiert ist (Position, Uhrzeit und Wetter werden automatisch angehängt):"
	info.add_theme_font_size_override("font_size", 17)
	info.add_theme_color_override("font_color", COL_MUTED)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_child(info)

	_bug_edit = TextEdit.new()
	_bug_edit.size_flags_vertical = Control.SIZE_FILL
	_bug_edit.custom_minimum_size = Vector2(0, 130)
	_bug_edit.placeholder_text = "z. B. Fahrzeug hängt beim Gasthaus fest / Textur fehlt ..."
	_bug_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_bug_edit.add_theme_font_size_override("font_size", 18)
	_bug_edit.add_theme_stylebox_override("normal", _glass_box(Color(0.05, 0.08, 0.08, 0.95), 10, 1, COL_BORDER_SUBTLE, 14))
	_bug_edit.add_theme_color_override("font_color", COL_TEXT)
	_bug_edit.add_theme_color_override("font_placeholder_color", Color(0.66, 0.70, 0.67, 0.55))
	b.add_child(_bug_edit)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 14)
	b.add_child(foot)

	_bug_status = Label.new()
	_bug_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bug_status.add_theme_font_size_override("font_size", 16)
	_bug_status.add_theme_color_override("font_color", COL_GREEN_BAR)
	foot.add_child(_bug_status)

	var send := Button.new()
	send.text = "Bericht speichern"
	send.custom_minimum_size = Vector2(220, 50)
	send.add_theme_font_size_override("font_size", 17)
	send.add_theme_stylebox_override("normal", _glass_box(COL_TEAL, 12, 1, COL_GOLD, 12))
	send.add_theme_stylebox_override("hover", _glass_box(COL_TEAL_BRIGHT, 12, 1, COL_GOLD, 12))
	send.pressed.connect(_submit_bug_report)
	foot.add_child(send)

	var list_hdr := Label.new()
	list_hdr.text = "Gemeldete Fehler (Posteingang)"
	list_hdr.add_theme_font_size_override("font_size", 16)
	list_hdr.add_theme_color_override("font_color", COL_GOLD)
	b.add_child(list_hdr)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	b.add_child(sc)

	_bug_list = VBoxContainer.new()
	_bug_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bug_list.add_theme_constant_override("separation", 6)
	sc.add_child(_bug_list)
	_refresh_bug_list()
	return c.card


func _submit_bug_report() -> void:
	Sfx.play_2d(self, Sfx.click(), -6.0)
	var msg := _bug_edit.text.strip_edges()
	if msg.is_empty():
		_bug_status.add_theme_color_override("font_color", COL_GOLD)
		_bug_status.text = "Bitte zuerst eine kurze Beschreibung eingeben."
		return
	var pos := Vector3.ZERO
	if _last_game and _last_game.get("player") and is_instance_valid(_last_game.player):
		pos = _last_game.player.global_position
	var meta := "[%s | Tag %d %s | %s | Pos (%.1f, %.1f, %.1f) | €%d]" % [
		Time.get_datetime_string_from_system(), GameState.day, GameState.clock_text(),
		GameState.weather, pos.x, pos.y, pos.z, GameState.money
	]
	var clean_msg := msg.replace("\n", " ")
	var line := "%s %s\n" % [meta, clean_msg]
	var existing := FileAccess.get_file_as_string("user://bug_reports.log") if FileAccess.file_exists("user://bug_reports.log") else ""
	var f := FileAccess.open("user://bug_reports.log", FileAccess.WRITE)
	if f:
		f.store_string(existing + line)
		f.close()
	var saved_extra := false
	if DirAccess.dir_exists_absolute(BUG_LIST_PATH.get_base_dir()):
		var md_line := "- [ ] `%s` %s\n" % [meta, clean_msg]
		var md_existing := ""
		if FileAccess.file_exists(BUG_LIST_PATH):
			md_existing = FileAccess.get_file_as_string(BUG_LIST_PATH)
			if not md_existing.is_empty() and not md_existing.ends_with("\n"):
				md_existing += "\n"
		else:
			md_existing = "# Saint Leonard — Gemeldete Fehler (Posteingang)\n\n## Eingegangene Meldungen\n\n"
		var mf := FileAccess.open(BUG_LIST_PATH, FileAccess.WRITE)
		if mf:
			mf.store_string(md_existing + md_line)
			mf.close()
			saved_extra = true
	_bug_edit.text = ""
	_bug_status.add_theme_color_override("font_color", COL_GREEN_BAR)
	_bug_status.text = "In „Gemeldete Fehler“ gespeichert — danke!" if saved_extra else "Gespeichert in user://bug_reports.log — danke!"
	_refresh_bug_list()


func _refresh_bug_list() -> void:
	if _bug_list == null:
		return
	for ch in _bug_list.get_children():
		ch.queue_free()
	var entries: Array[String] = []
	if FileAccess.file_exists(BUG_LIST_PATH):
		for raw_line in FileAccess.get_file_as_string(BUG_LIST_PATH).split("\n"):
			var t := raw_line.strip_edges()
			if t.begins_with("- ["):
				entries.append(t)
	elif FileAccess.file_exists("user://bug_reports.log"):
		for raw_line in FileAccess.get_file_as_string("user://bug_reports.log").split("\n"):
			var t := raw_line.strip_edges()
			if not t.is_empty():
				entries.append(t)
	if entries.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "Noch keine Meldungen."
		empty_lbl.add_theme_font_size_override("font_size", 14)
		empty_lbl.add_theme_color_override("font_color", COL_MUTED)
		_bug_list.add_child(empty_lbl)
		return
	var shown := 0
	for i in range(entries.size() - 1, -1, -1):
		if shown >= 20:
			break
		var lbl := Label.new()
		lbl.text = entries[i]
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_font_size_override("font_size", 14)
		lbl.add_theme_color_override("font_color", COL_TEXT)
		_bug_list.add_child(lbl)
		shown += 1


func _rebuild_poi_list(ppos: Vector2) -> void:
	if _poi_list == null:
		return
	for c in _poi_list.get_children():
		c.queue_free()
	var sorted := _poi_entries.duplicate()
	sorted.sort_custom(func(a, b): return a.pos.distance_squared_to(ppos) < b.pos.distance_squared_to(ppos))
	for e in sorted:
		var row_p := PanelContainer.new()
		row_p.add_theme_stylebox_override("panel", _glass_box(Color(0.11, 0.15, 0.15, 0.78), 10, 1, COL_BORDER_SUBTLE, 12))
		_poi_list.add_child(row_p)
		var hb := HBoxContainer.new()
		row_p.add_child(hb)
		var nl := Label.new()
		nl.text = str(e.name)
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nl.add_theme_font_size_override("font_size", 18)
		hb.add_child(nl)
		var dl := Label.new()
		var dist: float = (e.pos as Vector2).distance_to(ppos)
		dl.text = "%.0f m" % dist if dist < 1000.0 else "%.2f km" % (dist / 1000.0)
		dl.add_theme_font_size_override("font_size", 17)
		dl.add_theme_color_override("font_color", COL_GOLD)
		hb.add_child(dl)


func _select_tab(tid: String) -> void:
	_active_tab = tid
	for k in _pages:
		(_pages[k] as Control).visible = (k == tid)
	for k in _nav_btns:
		var btn: Button = _nav_btns[k]
		var bar: ColorRect = _nav_bars[k]
		var active: bool = (k == tid)
		bar.visible = active
		if active:
			btn.add_theme_stylebox_override("normal", _glass_box(COL_TEAL, 12, 1, Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.55), 0))
			btn.add_theme_stylebox_override("hover", _glass_box(COL_TEAL_BRIGHT, 12, 1, COL_GOLD, 0))
		else:
			btn.add_theme_stylebox_override("normal", _glass_box(Color(0.12, 0.16, 0.16, 0.90), 12, 1, COL_BORDER_SUBTLE, 0))
			btn.add_theme_stylebox_override("hover", _glass_box(Color(0.17, 0.22, 0.22, 0.95), 12, 1, COL_BORDER, 0))


# ------------------------------------------------------------------ UI-Bausteine

func _nav_button(label_text: String, icon_kind: String, bg: Color, border_c: Color, is_primary := false, tab_id := "") -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0, 56)
	btn.clip_contents = true
	var hover_bg := bg.lightened(0.12)
	var press_bg := bg.darkened(0.12)
	btn.add_theme_stylebox_override("normal", _glass_box(bg, 12, 1, border_c, 0))
	btn.add_theme_stylebox_override("hover", _glass_box(hover_bg, 12, 1, border_c.lightened(0.25), 0))
	btn.add_theme_stylebox_override("focus", _glass_box(hover_bg, 12, 1, border_c.lightened(0.25), 0))
	btn.add_theme_stylebox_override("pressed", _glass_box(press_bg, 12, 1, border_c, 0))

	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_theme_constant_override("margin_left", 20)
	m.add_theme_constant_override("margin_right", 16)
	btn.add_child(m)

	if not tab_id.is_empty():
		var bar := ColorRect.new()
		bar.color = COL_GOLD
		bar.anchor_left = 0.0
		bar.anchor_right = 0.0
		bar.anchor_top = 0.0
		bar.anchor_bottom = 1.0
		bar.offset_right = 7.0
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.visible = false
		btn.add_child(bar)
		_nav_bars[tab_id] = bar

	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 14)
	m.add_child(hb)

	var ic := _MenuIcon.new()
	ic.kind = icon_kind
	ic.col = COL_TEXT if is_primary else (Color(0.92, 0.38, 0.34) if icon_kind == "power" else COL_GOLD if tab_id == "settings" else COL_TEXT)
	ic.custom_minimum_size = Vector2(24, 24)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(ic)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lbl.add_theme_font_size_override("font_size", 19)
	lbl.add_theme_color_override("font_color", COL_TEXT)
	hb.add_child(lbl)

	return btn


func _status_pill(parent: Control, icon_kind: String, text: String, expand := false) -> Label:
	var p := PanelContainer.new()
	if expand:
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", _glass_box(COL_PILL, 12, 1, COL_BORDER_SUBTLE, 12))
	parent.add_child(p)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	p.add_child(hb)
	var ic := _MenuIcon.new()
	ic.kind = icon_kind
	ic.col = COL_GREEN_BAR if icon_kind == "dot" else (COL_GOLD if icon_kind in ["coin", "sun"] else COL_TEXT)
	ic.custom_minimum_size = Vector2(22, 22)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(ic)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", COL_TEXT)
	if expand:
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.clip_text = true
	hb.add_child(l)
	return l


func _wood_card(title: String) -> Dictionary:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _glass_box(COL_CARD, 14, 1, COL_BORDER_SUBTLE, 0))

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 0)
	card.add_child(outer)

	var hdr := PanelContainer.new()
	hdr.custom_minimum_size.y = 54
	var hbox := StyleBoxTexture.new()
	hbox.texture = _wood_tex
	hbox.content_margin_left = 18
	hbox.content_margin_right = 18
	hbox.content_margin_top = 10
	hbox.content_margin_bottom = 10
	hdr.add_theme_stylebox_override("panel", hbox)
	outer.add_child(hdr)

	var hl := Label.new()
	hl.text = title
	hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hl.add_theme_font_size_override("font_size", 22)
	hl.add_theme_color_override("font_color", COL_TEXT)
	hdr.add_child(hl)

	var hline := ColorRect.new()
	hline.color = Color(COL_BORDER.r, COL_BORDER.g, COL_BORDER.b, 0.45)
	hline.custom_minimum_size.y = 1
	outer.add_child(hline)

	var pad := MarginContainer.new()
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_left", 24)
	pad.add_theme_constant_override("margin_right", 24)
	pad.add_theme_constant_override("margin_top", 20)
	pad.add_theme_constant_override("margin_bottom", 20)
	outer.add_child(pad)

	var body := VBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pad.add_child(body)

	return {card = card, body = body}


func _add_slider(parent: Control, label_text: String, key: String, lo: float, hi: float, stp: float) -> void:
	var wrap := VBoxContainer.new()
	wrap.add_theme_constant_override("separation", 6)
	parent.add_child(wrap)

	var l := Label.new()
	l.text = label_text
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", COL_TEXT)
	wrap.add_child(l)

	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = stp
	s.value = float(Settings.get_v(key))
	s.custom_minimum_size.y = 28
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.16, 0.21, 0.21, 0.95)
	track.set_corner_radius_all(4)
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	var fill := StyleBoxFlat.new()
	fill.bg_color = COL_GOLD
	fill.set_corner_radius_all(4)
	fill.content_margin_top = 4
	fill.content_margin_bottom = 4
	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)
	s.add_theme_icon_override("grabber", _knob_tex)
	s.add_theme_icon_override("grabber_highlight", _knob_tex)
	s.value_changed.connect(func(v: float): Settings.set_v(key, v))
	wrap.add_child(s)
	_sliders[key] = s


func _add_setting_toggle(parent: Control, label_text: String, key: String) -> void:
	var t := _add_custom_toggle(parent, label_text, bool(Settings.get_v(key)), func(on: bool): Settings.set_v(key, on))
	_toggles[key] = t


func _add_custom_toggle(parent: Control, label_text: String, initial: bool, cb: Callable) -> _PillToggle:
	var hb := HBoxContainer.new()
	hb.custom_minimum_size.y = 36
	parent.add_child(hb)

	var l := Label.new()
	l.text = label_text
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.add_theme_font_size_override("font_size", 19)
	l.add_theme_color_override("font_color", COL_TEXT)
	hb.add_child(l)

	var t := _PillToggle.new()
	t.set_pressed_no_signal(initial)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.toggled.connect(func(on: bool):
		Sfx.play_2d(self, Sfx.click(), -8.0)
		cb.call(on))
	hb.add_child(t)
	return t


func _status_bar(parent: Control, label_text: String, fill_col: Color) -> ProgressBar:
	var wrap := VBoxContainer.new()
	wrap.add_theme_constant_override("separation", 6)
	parent.add_child(wrap)

	var l := Label.new()
	l.text = label_text
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", COL_TEXT)
	wrap.add_child(l)

	return _make_bar(wrap, fill_col)


func _status_bar_with_pct(parent: Control, label_text: String, fill_col: Color) -> Dictionary:
	var wrap := VBoxContainer.new()
	wrap.add_theme_constant_override("separation", 6)
	parent.add_child(wrap)

	var hb := HBoxContainer.new()
	wrap.add_child(hb)
	var l := Label.new()
	l.text = label_text
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", COL_TEXT)
	hb.add_child(l)

	var pct := Label.new()
	pct.text = "100%"
	pct.add_theme_font_size_override("font_size", 18)
	pct.add_theme_color_override("font_color", COL_GOLD)
	hb.add_child(pct)

	return {bar = _make_bar(wrap, fill_col), pct = pct}


func _make_bar(parent: Control, fill_col: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value = 100.0
	bar.value = 100.0
	bar.show_percentage = false
	bar.custom_minimum_size.y = 11
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.15, 0.20, 0.20, 0.95)
	bg.set_corner_radius_all(5)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill_col
	fg.set_corner_radius_all(5)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	parent.add_child(bar)
	return bar


func _keycap_hint(parent: Control, key_txt: String, desc_txt: String, cb: Callable) -> void:
	var btn := Button.new()
	btn.flat = true
	btn.pressed.connect(func():
		Sfx.play_2d(self, Sfx.click(), -8.0)
		cb.call())
	parent.add_child(btn)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(hb)

	var cap := PanelContainer.new()
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cs := _glass_box(Color(0.13, 0.17, 0.17, 0.95), 6, 1, Color(0.55, 0.58, 0.55, 0.45), 5)
	cs.content_margin_left = 10
	cs.content_margin_right = 10
	cs.content_margin_top = 3
	cs.content_margin_bottom = 3
	cap.add_theme_stylebox_override("panel", cs)
	hb.add_child(cap)

	var kl := Label.new()
	kl.text = key_txt
	kl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kl.add_theme_font_size_override("font_size", 15)
	kl.add_theme_color_override("font_color", COL_TEXT)
	cap.add_child(kl)

	var dl := Label.new()
	dl.text = desc_txt
	dl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dl.add_theme_font_size_override("font_size", 17)
	dl.add_theme_color_override("font_color", COL_MUTED)
	hb.add_child(dl)

	btn.custom_minimum_size = Vector2(key_txt.length() * 11 + desc_txt.length() * 10 + 42, 34)


func _footer_dot(parent: Control) -> void:
	var d := Label.new()
	d.text = "·"
	d.add_theme_font_size_override("font_size", 18)
	d.add_theme_color_override("font_color", COL_MUTED)
	parent.add_child(d)


# ------------------------------------------------------------------ Styling & Texturen

func _glass_box(bg: Color, radius := 12, border := 1, border_c := COL_BORDER, pad := 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	if border > 0:
		s.set_border_width_all(border)
		s.border_color = border_c
	return s


func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 18
	t.set_color("font_color", "Label", COL_TEXT)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.55))
	t.set_constant("shadow_offset_x", "Label", 1)
	t.set_constant("shadow_offset_y", "Label", 1)
	for st in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color"]:
		t.set_color(st, "Button", COL_TEXT)
	t.set_stylebox("panel", "PanelContainer", _glass_box(COL_CARD))
	return t


func _make_wood_texture() -> ImageTexture:
	var w := 256
	var h := 48
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		var v_edge := 1.0 - absf(float(y) / float(h - 1) - 0.5) * 0.25
		for x in w:
			var grain := sin(float(y) * 0.55 + sin(float(x) * 0.045) * 2.2) * 0.5 + 0.5
			var fine := sin(float(y) * 1.6 + float(x) * 0.09) * 0.12
			var f := clampf(grain * 0.7 + fine, 0.0, 1.0)
			var r := lerpf(0.21, 0.32, f) * v_edge
			var g := lerpf(0.13, 0.21, f) * v_edge
			var b := lerpf(0.08, 0.14, f) * v_edge
			img.set_pixel(x, y, Color(r, g, b, 0.96))
	return ImageTexture.create_from_image(img)


func _make_circle_texture(size_px: int, col: Color, rim: Color) -> ImageTexture:
	var img := Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
	var c := Vector2.ONE * (float(size_px - 1) * 0.5)
	var rad := float(size_px) * 0.45
	for y in size_px:
		for x in size_px:
			var d := Vector2(x, y).distance_to(c)
			if d <= rad - 1.2:
				img.set_pixel(x, y, col)
			elif d <= rad:
				var a := clampf(rad - d, 0.0, 1.0)
				img.set_pixel(x, y, Color(rim.r, rim.g, rim.b, a))
			else:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	return ImageTexture.create_from_image(img)


static func _fmt_dots(n: int) -> String:
	var neg := n < 0
	var s := str(abs(n))
	var out := ""
	var cnt := 0
	for i in range(s.length() - 1, -1, -1):
		if cnt > 0 and cnt % 3 == 0:
			out = "." + out
		out = s[i] + out
		cnt += 1
	return ("-" + out) if neg else out


# ------------------------------------------------------------------ Innere Klassen (Icons, PillToggle, TopoMiniMap)

class _MenuIcon extends Control:
	var kind := "play"
	var col := Color.WHITE

	func _draw() -> void:
		var s := size
		var c := s * 0.5
		match kind:
			"play":
				draw_colored_polygon(PackedVector2Array([
					Vector2(c.x - 5, c.y - 7),
					Vector2(c.x + 7, c.y),
					Vector2(c.x - 5, c.y + 7),
				]), col)
			"compass":
				draw_arc(c, 9.0, 0.0, TAU, 24, col, 2.0, true)
				draw_line(c + Vector2(-4.2, 4.2), c + Vector2(4.2, -4.2), col, 2.0, true)
				draw_circle(c, 1.8, col)
			"gear":
				draw_arc(c, 5.2, 0.0, TAU, 18, col, 2.0, true)
				for i in 8:
					var a := TAU * float(i) / 8.0
					var d := Vector2(cos(a), sin(a))
					draw_line(c + d * 6.8, c + d * 9.5, col, 2.2, true)
			"gamepad":
				draw_rect(Rect2(c.x - 9.5, c.y - 5.5, 19, 11), col, false, 1.8)
				draw_line(Vector2(c.x - 6, c.y), Vector2(c.x - 2.5, c.y), col, 1.8)
				draw_line(Vector2(c.x - 4.2, c.y - 1.8), Vector2(c.x - 4.2, c.y + 1.8), col, 1.8)
				draw_circle(Vector2(c.x + 5, c.y - 1.2), 1.4, col)
				draw_circle(Vector2(c.x + 3.0, c.y + 1.5), 1.4, col)
			"flag":
				draw_line(Vector2(c.x - 6, c.y - 8.5), Vector2(c.x - 6, c.y + 8.5), col, 2.0, true)
				draw_colored_polygon(PackedVector2Array([
					Vector2(c.x - 4.5, c.y - 8.5),
					Vector2(c.x + 7, c.y - 4.5),
					Vector2(c.x - 4.5, c.y),
				]), col)
			"door":
				draw_rect(Rect2(c.x - 6, c.y - 8.5, 9.5, 17), col, false, 1.8)
				draw_line(Vector2(c.x + 1, c.y), Vector2(c.x + 8.5, c.y), col, 2.0)
				draw_line(Vector2(c.x + 6, c.y - 3), Vector2(c.x + 9, c.y), col, 2.0)
				draw_line(Vector2(c.x + 6, c.y + 3), Vector2(c.x + 9, c.y), col, 2.0)
			"power":
				draw_arc(c + Vector2(0, 1.2), 7.4, -PI * 0.25, PI * 1.25, 20, col, 2.0, true)
				draw_line(Vector2(c.x, c.y - 8.5), Vector2(c.x, c.y + 1.2), col, 2.0, true)
			"coin":
				draw_circle(c, 9.0, col)
				draw_arc(c, 6.2, 0.0, TAU, 16, Color(0.12, 0.14, 0.12), 1.5, true)
			"sun":
				draw_circle(c, 4.4, col)
				for i in 8:
					var a := TAU * float(i) / 8.0
					var d := Vector2(cos(a), sin(a))
					draw_line(c + d * 6.2, c + d * 9.0, col, 1.8, true)
			"pin":
				draw_arc(c + Vector2(0, -2.5), 5.2, 0.0, TAU, 18, col, 1.8, true)
				draw_line(Vector2(c.x - 4.2, c.y + 0.6), Vector2(c.x, c.y + 8.5), col, 1.8, true)
				draw_line(Vector2(c.x + 4.2, c.y + 0.6), Vector2(c.x, c.y + 8.5), col, 1.8, true)
			"dot":
				draw_circle(c, 5.5, col)


class _PillToggle extends Control:
	signal toggled(pressed: bool)
	var button_pressed := false

	func _init() -> void:
		custom_minimum_size = Vector2(56, 28)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func set_pressed_no_signal(v: bool) -> void:
		button_pressed = v
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			button_pressed = not button_pressed
			queue_redraw()
			toggled.emit(button_pressed)
			accept_event()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var r := h * 0.5
		var bg := Color(0.17, 0.54, 0.50) if button_pressed else Color(0.30, 0.34, 0.35)
		var knob := Color(0.90, 0.72, 0.30) if button_pressed else Color(0.80, 0.83, 0.82)
		draw_circle(Vector2(r, r), r, bg)
		draw_circle(Vector2(w - r, r), r, bg)
		draw_rect(Rect2(r, 0.0, w - h, h), bg)
		var kx := (w - r) if button_pressed else r
		draw_circle(Vector2(kx, r), r - 3.5, knob)


class _TopoMiniMap extends Control:
	signal clicked
	var world: WorldBuilder
	var player_pos := Vector2.ZERO
	var _roads: Array = []
	var _water: Array = []
	var _pins: Array = []

	func _init() -> void:
		clip_contents = true
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func setup(w: WorldBuilder, landmarks: Landmarks) -> void:
		world = w
		_roads.clear()
		_water.clear()
		_pins.clear()
		for r in w.data.roads:
			if r.tunnel or not WorldBuilder.ROAD_STYLE.has(r.kind):
				continue
			var line := WorldBuilder.to_v2_array(r.pts)
			var rank := int(WorldBuilder.ROAD_STYLE[r.kind][0])
			_roads.append([line, maxf(float(r.width) * 0.65, 1.8), rank])
		for wl in w.data.water_lines:
			_water.append([WorldBuilder.to_v2_array(wl.pts), maxf(float(wl.width) * 0.6, 2.5)])
		if landmarks:
			if not landmarks.pub.is_empty():
				_pins.append({pos = Vector2(landmarks.pub.pos.x, landmarks.pub.pos.z), name = "Gasthaus"})
			if not landmarks.gas.is_empty():
				_pins.append({pos = Vector2(landmarks.gas.pos.x, landmarks.gas.pos.z), name = "Tankstelle"})
			if not landmarks.dealer.is_empty():
				_pins.append({pos = Vector2(landmarks.dealer.pos.x, landmarks.dealer.pos.z), name = "Autohaus"})
			for id in ["super", "bauhaus"]:
				if landmarks.shops.has(id):
					var sp: Vector3 = landmarks.shops[id].door
					_pins.append({pos = Vector2(sp.x, sp.z), name = Items.SHOP_NAMES.get(id, id)})
		var game := w.get_parent()
		if game and game.get("hall"):
			var fh: Node3D = game.get("hall")
			_pins.append({pos = Vector2(fh.global_position.x, fh.global_position.z), name = "Feuerwehrhaus"})
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			clicked.emit()
			accept_event()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.24, 0.22, 0.17))
		var c0 := size * 0.5
		for k in 8:
			var rad := 36.0 + float(k) * 32.0
			draw_arc(c0 + Vector2(-55, 28), rad, 0.0, TAU, 44, Color(0.30, 0.28, 0.22), 1.2, true)
			draw_arc(c0 + Vector2(85, -35), rad * 0.85, 0.0, TAU, 40, Color(0.20, 0.18, 0.14), 1.2, true)

		var mpp := 2.6
		var to_px := func(wp: Vector2) -> Vector2:
			return c0 + (wp - player_pos) / mpp
		var view_half := size * 0.5 * mpp + Vector2(220.0, 220.0)
		var vrect := Rect2(player_pos - view_half, view_half * 2.0)

		for wline in _water:
			var pts: PackedVector2Array = wline[0]
			var scr := PackedVector2Array()
			for pt in pts:
				scr.append(to_px.call(pt))
			if scr.size() >= 2:
				draw_polyline(scr, Color(0.22, 0.34, 0.37), float(wline[1]), true)

		for rd in _roads:
			var pts: PackedVector2Array = rd[0]
			var any_in := false
			for pt in pts:
				if vrect.has_point(pt):
					any_in = true
					break
			if not any_in:
				continue
			var scr := PackedVector2Array()
			for pt in pts:
				scr.append(to_px.call(pt))
			if scr.size() >= 2:
				var col := Color(0.68, 0.61, 0.48) if int(rd[2]) >= 6 else Color(0.49, 0.44, 0.35)
				draw_polyline(scr, Color(0.16, 0.14, 0.11), float(rd[1]) + 1.8, true)
				draw_polyline(scr, col, float(rd[1]), true)

		draw_circle(c0, 7.0, Color(0.35, 0.77, 0.28))
		draw_arc(c0, 7.0, 0.0, TAU, 18, Color(0.96, 0.94, 0.89), 1.8, true)

		var font := ThemeDB.fallback_font
		for pin in _pins:
			var p: Vector2 = to_px.call(pin.pos)
			if p.x < 14.0 or p.x > size.x - 60.0 or p.y < 18.0 or p.y > size.y - 14.0:
				continue
			draw_circle(p, 7.0, Color(0.90, 0.72, 0.30))
			draw_circle(p, 2.8, Color(0.14, 0.12, 0.09))
			draw_string(font, p + Vector2(11, 5), pin.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.96, 0.94, 0.89))
