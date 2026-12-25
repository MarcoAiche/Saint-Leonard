class_name Hud
extends CanvasLayer
## Bedienoberfläche: Ort, Uhrzeit und Wetter, Geld, Gesundheit/Ausdauer/Promille, Munition,
## Minimap (N ein/aus), Fadenkreuz, Zielfernrohr- und Fernglas-Ansicht, Tacho mit Tank und Schaden,
## Hinweise, Polizei-Warnung, Dialoge, Fortschrittsbalken, Steuerungshilfe, Pausemenü, große Karte.
## Fenster (Laden, Werkstatt, Inventar, Handy ...) liegen in "menu_root" und werden von Menus gebaut.

signal resume_requested
signal quit_requested
signal save_requested
signal menu_requested
signal shortcut_requested(kind: String)
signal dev_action(kind: String)

const _PauseMenu := preload("res://scripts/ui/pause_menu.gd")

const INK := Color(0.14, 0.11, 0.11)
const PAPER := Color(1.0, 0.97, 0.90, 0.94)
const ACCENT := Color(0.98, 0.78, 0.25)
const RED := Color(0.85, 0.15, 0.1)

const HUD_BG := Color(0.082, 0.118, 0.118, 0.90)
const HUD_BG_DEEP := Color(0.064, 0.094, 0.096, 0.92)
const HUD_BORDER := Color(0.75, 0.63, 0.39, 0.62)
const HUD_DIVIDER := Color(0.75, 0.63, 0.39, 0.28)
const HUD_TEXT := Color(0.96, 0.94, 0.89)
const HUD_MUTED := Color(0.66, 0.70, 0.67)
const HUD_GOLD := Color(0.90, 0.72, 0.30)
const HUD_KEY_BG := Color(0.84, 0.68, 0.36)
const HUD_KEY_TXT := Color(0.10, 0.08, 0.06)
const HUD_GREEN := Color(0.35, 0.77, 0.28)
const HUD_TEAL := Color(0.18, 0.54, 0.51)
const HUD_RED := Color(0.84, 0.29, 0.27)
const HUD_TRACK := Color(0.13, 0.18, 0.18, 0.95)
const SLOT_NAMES := {
	sniper = "Scharfschützengewehr",
	pistol = "Pistole",
	shotgun = "Schrotflinte",
	bolt_action = "Jagdgewehr",
	assault_rifle = "AK-47",
	bazooka = "Bazooka",
	binoculars = "Fernglas",
	none = "Hände frei",
}

const HELP_WALK := "[W A S D]  laufen   [Shift] rennen   [C] ducken\n[Maus links] schießen   [rechts] zielen\n[1-7] Waffen/Fernglas  [9] frei  [R] laden\n[L] Taschenlampe   [V] Ansicht\n[F] benutzen / einsteigen / tragen\n[I] Inventar   [P] Handy   [M] Karte\n[Z] rauchen   [X] trinken   [N] Minimap\n[F1] Hilfe   [Esc] Pause"
const HELP_DRIVE := "[W] Gas   [S] Bremse/Rückwärts   [A D] lenken\n[Leertaste] Handbremse   [H] hupen\n[L] Licht   [K] Radio   [R] aufstellen\n[V] Ansicht   [F] aussteigen   [G] Ladefläche\n[M] Karte   [P] Handy   [F1] Hilfe"

var minimap: Minimap
var big_map: Minimap
var menu_root: Control
var root: Control
var _map_panel: Control
var _place_panel: PanelContainer
var _place: Label
var _sub: Label
var _weather_icon: _HudIcon
var _clock: Label
var _money: Label
var _prompt: PanelContainer
var _prompt_key_box: PanelContainer
var _prompt_key_lbl: Label
var _prompt_label: Label
var _speedo: PanelContainer
var _speed_label: Label
var _speed_bar: _SegmentedBar
var _fuel_bar: ProgressBar
var _dmg_bar: ProgressBar
var _surface_label: Label
var _help: PanelContainer
var _help_label: Label
var _map_holder: Control
var _pause: Control
var pause_menu: _PauseMenu
var _toast: Label
var _toast_time := 0.0
var _alert: Label
var _crosshair: Control
var _scope: Control
var _hp_bar: ProgressBar
var _hp_pct: Label
var _stamina_bar: ProgressBar
var _stam_pct: Label
var _weapon_icon: _HudIcon
var _weapon_name: Label
var _bac_pill: PanelContainer
var _bac_label: Label
var _buff_pill: PanelContainer
var _buff_label: Label
var _ammo: Label
var _progress: ProgressBar
var _dialog: PanelContainer
var _fade: ColorRect
var _wasted_bg: ColorRect
var _wasted_lbl: Label
var _wasted_sub: Label
var _msg_box: VBoxContainer
var _status: PanelContainer
var _hit: Control
var _drunk_fx: ColorRect
var _active_slot := "none"
var _driving := false
const DRUNK_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float amount = 0.0;
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 wob = vec2(sin(TIME * 1.3 + uv.y * 7.0), cos(TIME * 1.1 + uv.x * 6.0)) * 0.005 * amount;
	vec2 dbl = vec2(0.016 * sin(TIME * 0.6), 0.006 * cos(TIME * 0.8)) * amount;
	float blur = amount * 1.1;
	vec3 a = textureLod(screen_tex, uv + wob, blur).rgb;
	vec3 b = textureLod(screen_tex, uv + wob + dbl, blur).rgb;
	float r_ch = textureLod(screen_tex, uv + wob + dbl * 1.25, blur).r;
	float b_ch = textureLod(screen_tex, uv + wob - dbl * 1.25, blur).b;
	vec3 col = mix(a, vec3(r_ch, b.g, b_ch), 0.55 * amount);
	float v = smoothstep(0.95, 0.25, length(uv - 0.5));
	col *= mix(1.0, v, 0.55 * amount);
	col = mix(col, col * vec3(1.08, 1.0, 0.88) + vec3(0.03, 0.0, 0.02), amount * 0.7);
	COLOR = vec4(col, 1.0);
}
"""
var _hit_t := 0.0
var _hit_kill := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = make_theme()
	add_child(root)

	# Rausch: Bild verschwimmt, doppelt, schwankt (unter allen anderen Anzeigen)
	_drunk_fx = ColorRect.new()
	_drunk_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	_drunk_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = DRUNK_SHADER
	var smat := ShaderMaterial.new()
	smat.shader = sh
	_drunk_fx.material = smat
	_drunk_fx.visible = false
	root.add_child(_drunk_fx)
	_scope = _scope_overlay(true)
	_crosshair = _make_crosshair()
	_hit = Control.new()
	_hit.set_anchors_preset(Control.PRESET_CENTER)
	_hit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_hit)
	_hit.draw.connect(func():
		if _hit_t <= 0.0:
			return
		var c := Color(0.9, 0.1, 0.1, _hit_t * 2.0) if _hit_kill else Color(1, 1, 1, _hit_t * 2.0)
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			_hit.draw_line(d * 7.0, d * 16.0, c, 3.0))

	# Ort, Uhrzeit, Geld oben links
	var top_card := _hud_card(root, 330.0, 16, 12)
	_place_panel = top_card[0]
	_anchor(_place_panel, Control.PRESET_TOP_LEFT, 26)
	var vb: VBoxContainer = top_card[1]
	var p_hdr := HBoxContainer.new()
	p_hdr.add_theme_constant_override("separation", 10)
	vb.add_child(p_hdr)
	var pin_ic := _HudIcon.new()
	pin_ic.kind = "pin"
	pin_ic.col = HUD_GOLD
	pin_ic.custom_minimum_size = Vector2(24, 28)
	pin_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p_hdr.add_child(pin_ic)
	var p_txt := VBoxContainer.new()
	p_txt.add_theme_constant_override("separation", 1)
	p_txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_hdr.add_child(p_txt)
	_place = Label.new()
	_place.add_theme_font_size_override("font_size", 23)
	_place.add_theme_color_override("font_color", HUD_TEXT)
	p_txt.add_child(_place)
	_sub = Label.new()
	_sub.add_theme_font_size_override("font_size", 15)
	_sub.add_theme_color_override("font_color", HUD_MUTED)
	p_txt.add_child(_sub)
	_hud_divider(vb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	vb.add_child(row)
	var row_l := HBoxContainer.new()
	row_l.add_theme_constant_override("separation", 7)
	row_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(row_l)
	_weather_icon = _HudIcon.new()
	_weather_icon.kind = "sun"
	_weather_icon.col = HUD_GOLD
	_weather_icon.custom_minimum_size = Vector2(18, 18)
	_weather_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row_l.add_child(_weather_icon)
	_clock = Label.new()
	_clock.add_theme_font_size_override("font_size", 16)
	_clock.add_theme_color_override("font_color", HUD_TEXT)
	row_l.add_child(_clock)
	var row_r := HBoxContainer.new()
	row_r.add_theme_constant_override("separation", 6)
	row_r.alignment = BoxContainer.ALIGNMENT_END
	row.add_child(row_r)
	var coin_ic := _HudIcon.new()
	coin_ic.kind = "coin"
	coin_ic.col = HUD_GOLD
	coin_ic.custom_minimum_size = Vector2(20, 18)
	coin_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row_r.add_child(coin_ic)
	_money = Label.new()
	_money.add_theme_font_size_override("font_size", 18)
	_money.add_theme_color_override("font_color", HUD_GOLD)
	row_r.add_child(_money)

	# Status unten links
	var st_card := _hud_card(root, 330.0, 16, 13)
	_status = st_card[0]
	var sv: VBoxContainer = st_card[1]
	var hp_pair := _hud_stat_row(sv, "heart", HUD_GREEN, "Gesundheit", HUD_GREEN)
	_hp_bar = hp_pair[0]
	_hp_pct = hp_pair[1]
	var stam_pair := _hud_stat_row(sv, "bolt", HUD_TEAL, "Ausdauer", HUD_TEAL)
	_stamina_bar = stam_pair[0]
	_stam_pct = stam_pair[1]
	_hud_divider(sv)
	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 10)
	sv.add_child(r2)
	_weapon_icon = _HudIcon.new()
	_weapon_icon.kind = "rifle"
	_weapon_icon.col = HUD_GOLD
	_weapon_icon.custom_minimum_size = Vector2(30, 30)
	_weapon_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r2.add_child(_weapon_icon)
	var wpn_vb := VBoxContainer.new()
	wpn_vb.add_theme_constant_override("separation", 1)
	wpn_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r2.add_child(wpn_vb)
	_weapon_name = Label.new()
	_weapon_name.text = "Hände frei"
	_weapon_name.add_theme_font_size_override("font_size", 15)
	_weapon_name.add_theme_color_override("font_color", HUD_TEXT)
	wpn_vb.add_child(_weapon_name)
	_ammo = Label.new()
	_ammo.add_theme_font_size_override("font_size", 19)
	_ammo.add_theme_color_override("font_color", HUD_TEXT)
	wpn_vb.add_child(_ammo)
	_bac_pill = PanelContainer.new()
	_bac_pill.visible = false
	_bac_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bac_pill.add_theme_stylebox_override("panel", _hud_style(Color(0.24, 0.17, 0.08, 0.90), HUD_GOLD, 1, 14, 12, 4, 4))
	r2.add_child(_bac_pill)
	_bac_label = Label.new()
	_bac_label.add_theme_font_size_override("font_size", 15)
	_bac_label.add_theme_color_override("font_color", HUD_GOLD)
	_bac_pill.add_child(_bac_label)
	_buff_pill = PanelContainer.new()
	_buff_pill.visible = false
	_buff_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_buff_pill.add_theme_stylebox_override("panel", _hud_style(Color(0.10, 0.19, 0.28, 0.90), Color(0.45, 0.78, 0.95), 1, 14, 12, 4, 4))
	r2.add_child(_buff_pill)
	_buff_label = Label.new()
	_buff_label.add_theme_font_size_override("font_size", 15)
	_buff_label.add_theme_color_override("font_color", Color(0.68, 0.88, 1.0))
	_buff_pill.add_child(_buff_label)
	_anchor(_status, Control.PRESET_BOTTOM_LEFT, 26)

	# Minimap und Hilfe oben rechts
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 12)
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(right)
	_anchor(right, Control.PRESET_TOP_RIGHT, 26)

	var map_vbox := VBoxContainer.new()
	map_vbox.add_theme_constant_override("separation", 0)
	map_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.add_child(map_vbox)
	_map_holder = map_vbox

	var mini_wrap := Control.new()
	mini_wrap.custom_minimum_size = Vector2(268, 266)
	mini_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_vbox.add_child(mini_wrap)

	var mini_frame := PanelContainer.new()
	mini_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mini_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	mini_frame.offset_top = 14
	var mf_sb := _hud_style(Color(0.14, 0.13, 0.10, 0.96), Color(0.80, 0.66, 0.38, 0.90), 2, 10, 3, 3, 10)
	mini_frame.add_theme_stylebox_override("panel", mf_sb)
	mini_wrap.add_child(mini_frame)

	minimap = Minimap.new()
	minimap.set_anchors_preset(Control.PRESET_FULL_RECT)
	minimap.custom_minimum_size = Vector2(258, 242)
	mini_frame.add_child(minimap)

	var compass := _CompassBadge.new()
	compass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	compass.position = Vector2(120, 0)
	compass.size = Vector2(28, 28)
	mini_wrap.add_child(compass)

	var mini_ftr := PanelContainer.new()
	mini_ftr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mini_ftr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mini_ftr.custom_minimum_size = Vector2(232, 32)
	var mini_ftr_sb := _hud_style(HUD_BG_DEEP, HUD_BORDER, 2, 10, 12, 4, 8)
	mini_ftr_sb.corner_radius_top_left = 0
	mini_ftr_sb.corner_radius_top_right = 0
	mini_ftr_sb.border_width_top = 0
	mini_ftr.add_theme_stylebox_override("panel", mini_ftr_sb)
	map_vbox.add_child(mini_ftr)
	var mini_ftr_hb := HBoxContainer.new()
	mini_ftr_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	mini_ftr_hb.add_theme_constant_override("separation", 14)
	mini_ftr.add_child(mini_ftr_hb)
	for pair in [["M", "Karte"], ["N", "Aus"]]:
		var item_hb := HBoxContainer.new()
		item_hb.add_theme_constant_override("separation", 6)
		mini_ftr_hb.add_child(item_hb)
		item_hb.add_child(_hud_keycap(pair[0], 22, 12)[0])
		var lbl := Label.new()
		lbl.text = pair[1]
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.add_theme_color_override("font_color", HUD_MUTED)
		item_hb.add_child(lbl)

	var help_card := _hud_card(right, 0.0, 14, 12)
	_help = help_card[0]
	var help_vb: VBoxContainer = help_card[1]
	_help_label = Label.new()
	_help_label.add_theme_font_size_override("font_size", 14)
	_help_label.add_theme_color_override("font_color", HUD_TEXT)
	help_vb.add_child(_help_label)
	_help.visible = false

	# Nachrichten (Handy-Benachrichtigungen) rechts unter der Minimap
	_msg_box = VBoxContainer.new()
	_msg_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_msg_box.custom_minimum_size = Vector2(320, 0)
	root.add_child(_msg_box)
	_msg_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 26)
	_msg_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN

	# Hinweis unten Mitte (Interaktions-Pill)
	_prompt = PanelContainer.new()
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pr_sb := _hud_style(HUD_BG_DEEP, HUD_BORDER, 2, 24, 18, 9, 10)
	pr_sb.content_margin_right = 22
	_prompt.add_theme_stylebox_override("panel", pr_sb)
	root.add_child(_prompt)
	_anchor(_prompt, Control.PRESET_CENTER_BOTTOM, 34)
	var pr_hb := HBoxContainer.new()
	pr_hb.add_theme_constant_override("separation", 12)
	_prompt.add_child(pr_hb)
	var pk := _hud_keycap("F", 28, 16)
	_prompt_key_box = pk[0]
	_prompt_key_lbl = pk[1]
	_prompt_key_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pr_hb.add_child(_prompt_key_box)
	_prompt_label = Label.new()
	_prompt_label.add_theme_font_size_override("font_size", 19)
	_prompt_label.add_theme_color_override("font_color", HUD_TEXT)
	pr_hb.add_child(_prompt_label)
	_prompt.visible = false

	_progress = ProgressBar.new()
	_progress.custom_minimum_size = Vector2(300, 14)
	_progress.show_percentage = false
	var prog_bars := _hud_bar_style(HUD_GOLD, true)
	_progress.add_theme_stylebox_override("background", prog_bars[0])
	_progress.add_theme_stylebox_override("fill", prog_bars[1])
	_progress.visible = false
	root.add_child(_progress)
	_anchor(_progress, Control.PRESET_CENTER_BOTTOM, 100)

	# Kurze Meldung oben Mitte
	_toast = Label.new()
	_toast.add_theme_font_size_override("font_size", 24)
	_toast.add_theme_color_override("font_color", HUD_TEXT)
	_toast.add_theme_color_override("font_outline_color", Color(0.06, 0.08, 0.08))
	_toast.add_theme_constant_override("outline_size", 10)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_toast)
	_anchor(_toast, Control.PRESET_CENTER_TOP, 30)

	_alert = Label.new()
	_alert.add_theme_font_size_override("font_size", 26)
	_alert.add_theme_color_override("font_color", Color(1, 1, 1))
	_alert.add_theme_color_override("font_outline_color", Color(0.1, 0.2, 0.6))
	_alert.add_theme_constant_override("outline_size", 12)
	_alert.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_alert)
	_anchor(_alert, Control.PRESET_CENTER_TOP, 75)

	# Tacho unten rechts
	var sp_card := _hud_card(root, 290.0, 16, 13)
	_speedo = sp_card[0]
	var spv: VBoxContainer = sp_card[1]
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 8)
	spv.add_child(srow)
	_speed_label = Label.new()
	_speed_label.add_theme_font_size_override("font_size", 50)
	_speed_label.add_theme_color_override("font_color", HUD_TEXT)
	_speed_label.text = "0"
	srow.add_child(_speed_label)
	var u_wrap := MarginContainer.new()
	u_wrap.add_theme_constant_override("margin_bottom", 8)
	u_wrap.size_flags_vertical = Control.SIZE_SHRINK_END
	srow.add_child(u_wrap)
	var unit := Label.new()
	unit.text = "km/h"
	unit.add_theme_font_size_override("font_size", 18)
	unit.add_theme_color_override("font_color", HUD_MUTED)
	u_wrap.add_child(unit)
	_speed_bar = _SegmentedBar.new()
	_speed_bar.custom_minimum_size = Vector2(0, 11)
	spv.add_child(_speed_bar)
	_fuel_bar = _hud_veh_bar(spv, "fuel", HUD_GOLD, "Tank", HUD_GOLD)
	_dmg_bar = _hud_veh_bar(spv, "wrench", HUD_GOLD, "Schaden", HUD_RED)
	_hud_divider(spv)
	var surf_hb := HBoxContainer.new()
	surf_hb.add_theme_constant_override("separation", 8)
	spv.add_child(surf_hb)
	var road_ic := _HudIcon.new()
	road_ic.kind = "road"
	road_ic.col = HUD_MUTED
	road_ic.custom_minimum_size = Vector2(18, 16)
	road_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	surf_hb.add_child(road_ic)
	_surface_label = Label.new()
	_surface_label.add_theme_font_size_override("font_size", 15)
	_surface_label.add_theme_color_override("font_color", HUD_MUTED)
	surf_hb.add_child(_surface_label)
	_anchor(_speedo, Control.PRESET_BOTTOM_RIGHT, 26)
	_speedo.visible = false

	# Große Karte (M)
	_map_panel = ColorRect.new()
	(_map_panel as ColorRect).color = Color(0.03, 0.04, 0.06, 0.78)
	_map_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_map_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_map_panel.visible = false
	root.add_child(_map_panel)

	var gold := Color(0.95, 0.79, 0.31)
	var emerald := Color(0.06, 0.73, 0.51)
	var border_col := Color(0.15, 0.20, 0.27)
	var text_main := Color(0.88, 0.90, 0.94)
	var text_dim := Color(0.58, 0.64, 0.72)

	var map_box := func(bg: Color, bcol: Color, bw := 1, rad := 10, pad := 10) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg
		sb.border_color = bcol
		sb.set_border_width_all(bw)
		sb.set_corner_radius_all(rad)
		sb.set_content_margin_all(pad)
		return sb

	var map_btn := func(txt: String, bg: Color, fg: Color, bcol: Color, px := 12, py := 7) -> Button:
		var b := Button.new()
		b.text = txt
		b.add_theme_font_size_override("font_size", 13)
		b.add_theme_color_override("font_color", fg)
		b.add_theme_color_override("font_hover_color", fg)
		b.add_theme_color_override("font_pressed_color", fg)
		b.add_theme_color_override("font_disabled_color", Color(0.45, 0.48, 0.54))
		var n: StyleBoxFlat = map_box.call(bg, bcol, 1, 6, py)
		n.content_margin_left = px
		n.content_margin_right = px
		var h: StyleBoxFlat = map_box.call(bg.lightened(0.08), bcol.lightened(0.15), 1, 6, py)
		h.content_margin_left = px
		h.content_margin_right = px
		var d: StyleBoxFlat = map_box.call(Color(0.08, 0.10, 0.13, 0.6), Color(1, 1, 1, 0.05), 1, 6, py)
		d.content_margin_left = px
		d.content_margin_right = px
		b.add_theme_stylebox_override("normal", n)
		b.add_theme_stylebox_override("hover", h)
		b.add_theme_stylebox_override("focus", h)
		b.add_theme_stylebox_override("pressed", h)
		b.add_theme_stylebox_override("disabled", d)
		return b

	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", map_box.call(Color(0.05, 0.07, 0.09, 0.98), Color(0.95, 0.79, 0.31, 0.45), 2, 14, 0))
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.offset_left = 48
	frame.offset_top = 36
	frame.offset_right = -48
	frame.offset_bottom = -36
	frame.mouse_filter = Control.MOUSE_FILTER_STOP
	_map_panel.add_child(frame)

	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 0)
	frame.add_child(mv)

	# 1. Top Header Bar
	var hdr := PanelContainer.new()
	hdr.add_theme_stylebox_override("panel", map_box.call(Color(0.07, 0.09, 0.13, 0.98), border_col, 1, 12, 12))
	mv.add_child(hdr)
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 10)
	hdr.add_child(top_bar)
	var title_vb := VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.add_theme_constant_override("separation", 2)
	top_bar.add_child(title_vb)
	var mt := Label.new()
	mt.text = "KARTE — SAINT LEONARD"
	mt.add_theme_font_size_override("font_size", 20)
	mt.add_theme_color_override("font_color", gold)
	title_vb.add_child(mt)
	var msub := Label.new()
	msub.text = "Mausrad: Zoomen · Rechtsklick ziehen: Verschieben · Linksklick: Wegpunkt" + (" · Shift+Linksklick: Teleport (Dev)" if OS.is_debug_build() else "")
	msub.add_theme_font_size_override("font_size", 12)
	msub.add_theme_color_override("font_color", text_dim)
	title_vb.add_child(msub)

	var btn_me: Button = map_btn.call("Auf mich zentrieren", Color(0.09, 0.13, 0.17), text_main, border_col, 14, 8)
	btn_me.pressed.connect(func(): big_map.center_on_player())
	top_bar.add_child(btn_me)
	var btn_all: Button = map_btn.call("Gesamtansicht", Color(0.09, 0.13, 0.17), text_main, border_col, 14, 8)
	btn_all.pressed.connect(func(): big_map.fit_border())
	top_bar.add_child(btn_all)
	var btn_clear: Button = map_btn.call("Wegpunkt löschen", Color(0.26, 0.08, 0.12), Color(0.99, 0.65, 0.70), Color(0.60, 0.18, 0.25), 14, 8)
	btn_clear.name = "ClearWaypoint"
	btn_clear.disabled = true
	btn_clear.pressed.connect(func(): big_map.clicked.emit(Vector2.INF))
	top_bar.add_child(btn_clear)
	var btn_close: Button = map_btn.call("Schließen [M / Esc]", gold, Color(0.08, 0.06, 0.02), gold, 16, 8)
	btn_close.pressed.connect(func(): toggle_map())
	top_bar.add_child(btn_close)

	# 2. Content: Main Map + Right Legend Strip
	var mid := HBoxContainer.new()
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 0)
	mv.add_child(mid)

	var map_wrap := Control.new()
	map_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_child(map_wrap)

	big_map = Minimap.new()
	big_map.set_anchors_preset(Control.PRESET_FULL_RECT)
	big_map.mouse_filter = Control.MOUSE_FILTER_STOP
	map_wrap.add_child(big_map)

	# Floating Bottom-Left: Active Waypoint Distance
	var wp_card := PanelContainer.new()
	wp_card.name = "WaypointCard"
	wp_card.visible = false
	wp_card.add_theme_stylebox_override("panel", map_box.call(Color(0.05, 0.07, 0.09, 0.92), border_col, 1, 8, 10))
	wp_card.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 16)
	wp_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	map_wrap.add_child(wp_card)
	var wp_vb := VBoxContainer.new()
	wp_vb.add_theme_constant_override("separation", 2)
	wp_card.add_child(wp_vb)
	var wp_cap := Label.new()
	wp_cap.text = "AKTIVES ZIEL"
	wp_cap.add_theme_font_size_override("font_size", 10)
	wp_cap.add_theme_color_override("font_color", text_dim)
	wp_vb.add_child(wp_cap)
	var wp_dist := Label.new()
	wp_dist.name = "WaypointDist"
	wp_dist.text = "Wegpunkt"
	wp_dist.add_theme_font_size_override("font_size", 14)
	wp_dist.add_theme_color_override("font_color", Color(0.96, 0.45, 0.71))
	wp_vb.add_child(wp_dist)

	# Floating Bottom-Right: Zoom % Badge + +/- Controls
	var zoom_vb := VBoxContainer.new()
	zoom_vb.add_theme_constant_override("separation", 6)
	zoom_vb.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	zoom_vb.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	zoom_vb.grow_vertical = Control.GROW_DIRECTION_BEGIN
	map_wrap.add_child(zoom_vb)
	var z_badge := PanelContainer.new()
	z_badge.add_theme_stylebox_override("panel", map_box.call(Color(0.05, 0.07, 0.09, 0.94), border_col, 1, 6, 6))
	zoom_vb.add_child(z_badge)
	var z_lbl := Label.new()
	z_lbl.name = "MapZoomLabel"
	z_lbl.text = "100%"
	z_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	z_lbl.add_theme_font_size_override("font_size", 12)
	z_lbl.add_theme_color_override("font_color", gold)
	z_badge.add_child(z_lbl)
	var zoom_in: Button = map_btn.call("+", Color(0.06, 0.08, 0.11, 0.95), text_main, border_col, 12, 6)
	zoom_in.custom_minimum_size = Vector2(38, 36)
	zoom_in.pressed.connect(func():
		big_map.zoom_by(0.75)
		z_lbl.text = "%d%%" % big_map.zoom_percent())
	zoom_vb.add_child(zoom_in)
	var zoom_out: Button = map_btn.call("−", Color(0.06, 0.08, 0.11, 0.95), text_main, border_col, 12, 6)
	zoom_out.custom_minimum_size = Vector2(38, 36)
	zoom_out.pressed.connect(func():
		big_map.zoom_by(1.33)
		z_lbl.text = "%d%%" % big_map.zoom_percent())
	zoom_vb.add_child(zoom_out)
	big_map.draw.connect(func():
		z_lbl.text = "%d%%" % big_map.zoom_percent()
		var has_wp: bool = big_map.waypoint != Vector2.INF
		wp_card.visible = has_wp
		if has_wp:
			wp_dist.text = "Wegpunkt · %d m" % roundi(big_map.player_pos.distance_to(big_map.waypoint)))

	# 3. Right Legend Strip (~230px)
	var leg := PanelContainer.new()
	leg.custom_minimum_size = Vector2(235, 0)
	leg.add_theme_stylebox_override("panel", map_box.call(Color(0.055, 0.078, 0.11, 0.98), border_col, 1, 0, 14))
	mid.add_child(leg)
	var leg_vb := VBoxContainer.new()
	leg_vb.add_theme_constant_override("separation", 8)
	leg.add_child(leg_vb)
	var leg_h := Label.new()
	leg_h.text = "LEGENDE"
	leg_h.add_theme_font_size_override("font_size", 16)
	leg_h.add_theme_color_override("font_color", gold)
	leg_vb.add_child(leg_h)
	for sec in [
		["POSITIONEN", [["Spieler (Du)", gold], ["Mitspieler", Color(0.35, 0.65, 1.0)], ["Wegpunkt", Color(0.95, 0.35, 0.65)]]],
		["ORTE (POI)", [["G  Gasthaus Pirtscher", Color(0.96, 0.65, 0.20)], ["F  Feuerwehrhaus Korpitsch", Color(0.95, 0.30, 0.30)], ["T  Tankstelle", emerald], ["A  Autohaus Villach", Color(0.14, 0.36, 0.78)], ["S  Geschäfte (Stadt)", Color(0.75, 0.48, 0.95)]]],
		["STRASSENNETZ", [["Hauptstraße (Asphalt)", Color(0.92, 0.94, 0.96)], ["Dorfstraße", Color(0.55, 0.62, 0.72)], ["Schotterweg", Color(0.68, 0.58, 0.45)], ["Bergpfad", Color(0.80, 0.55, 0.20)]]],
	]:
		var sec_lbl := Label.new()
		sec_lbl.text = sec[0]
		sec_lbl.add_theme_font_size_override("font_size", 11)
		sec_lbl.add_theme_color_override("font_color", text_dim)
		leg_vb.add_child(sec_lbl)
		for item in sec[1]:
			var row_hb := HBoxContainer.new()
			row_hb.add_theme_constant_override("separation", 8)
			leg_vb.add_child(row_hb)
			var dot := ColorRect.new()
			dot.color = item[1]
			dot.custom_minimum_size = Vector2(10, 10)
			dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row_hb.add_child(dot)
			var il := Label.new()
			il.text = item[0]
			il.add_theme_font_size_override("font_size", 13)
			il.add_theme_color_override("font_color", text_main)
			row_hb.add_child(il)

	# 3b. Dev Quick-Teleport Bar (nur im Editor/Debug-Build)
	if OS.is_debug_build():
		var dev_bar := PanelContainer.new()
		dev_bar.add_theme_stylebox_override("panel", map_box.call(Color(0.06, 0.09, 0.13, 0.98), Color(0.20, 0.45, 0.80, 0.6), 1, 8, 8))
		mv.add_child(dev_bar)
		var dev_hb := HBoxContainer.new()
		dev_hb.add_theme_constant_override("separation", 8)
		dev_bar.add_child(dev_hb)
		var dev_lbl := Label.new()
		dev_lbl.text = "DEV TELEPORT:"
		dev_lbl.add_theme_font_size_override("font_size", 12)
		dev_lbl.add_theme_color_override("font_color", gold)
		dev_hb.add_child(dev_lbl)
		for entry in [
			["Autohaus Villach", "tp_dealer"],
			["Gasthaus", "tp_pub"],
			["Tankstelle", "tp_gas"],
			["Mein Haus", "tp_house"],
			["Zum Wegpunkt", "tp_waypoint"],
			["+$50.000", "dev_money"],
		]:
			var db: Button = map_btn.call(entry[0], Color(0.10, 0.16, 0.26) if entry[1] != "dev_money" else Color(0.10, 0.28, 0.16), text_main, border_col, 10, 6)
			var action_key: String = entry[1]
			db.pressed.connect(func(): dev_action.emit(action_key))
			dev_hb.add_child(db)

	# 4. Bottom Keybinding Bar
	var ftr := PanelContainer.new()
	ftr.add_theme_stylebox_override("panel", map_box.call(Color(0.04, 0.055, 0.08, 0.98), border_col, 1, 12, 8))
	mv.add_child(ftr)
	var ftr_l := Label.new()
	ftr_l.text = "REGION: KÄRNTEN / SAINT LEONARD     |     L-KLICK: WEGPUNKT   ·   R-KLICK: ZIEHEN   ·   MAUSRAD: ZOOM   ·   M / ESC: SCHLIESSEN"
	ftr_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ftr_l.add_theme_font_size_override("font_size", 12)
	ftr_l.add_theme_color_override("font_color", text_dim)
	ftr.add_child(ftr_l)

	menu_root = Control.new()
	menu_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(menu_root)

	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_fade)

	_wasted_bg = ColorRect.new()
	_wasted_bg.color = Color(0.18, 0.02, 0.02, 0.58)
	_wasted_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_wasted_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wasted_bg.visible = false
	root.add_child(_wasted_bg)
	var w_vb := VBoxContainer.new()
	w_vb.add_theme_constant_override("separation", 8)
	_wasted_bg.add_child(w_vb)
	_anchor(w_vb, Control.PRESET_CENTER, 0)
	_wasted_lbl = Label.new()
	_wasted_lbl.text = "WASTED"
	_wasted_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wasted_lbl.add_theme_font_size_override("font_size", 82)
	_wasted_lbl.add_theme_color_override("font_color", Color(0.92, 0.16, 0.14))
	_wasted_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.02))
	_wasted_lbl.add_theme_constant_override("outline_size", 14)
	w_vb.add_child(_wasted_lbl)
	_wasted_sub = Label.new()
	_wasted_sub.text = "Respawn in 5..."
	_wasted_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wasted_sub.add_theme_font_size_override("font_size", 22)
	_wasted_sub.add_theme_color_override("font_color", Color(0.98, 0.94, 0.86))
	_wasted_sub.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.02))
	_wasted_sub.add_theme_constant_override("outline_size", 6)
	w_vb.add_child(_wasted_sub)

	_build_pause(root)
	_build_perf_overlay(root)
	set_driving(false)
	GameState.message.connect(func(from, text): notify(from, text))


var _perf_panel: PanelContainer
var _perf_lbl: Label
var _perf_t := 0.0
var _profiler: PerfProfiler = PerfProfiler.new()


func _build_perf_overlay(root: Control) -> void:
	_perf_panel = PanelContainer.new()
	_perf_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_perf_panel.visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.08, 0.78)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(8)
	_perf_panel.add_theme_stylebox_override("panel", sb)
	_perf_lbl = Label.new()
	_perf_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_perf_lbl.add_theme_font_size_override("font_size", 13)
	_perf_lbl.add_theme_color_override("font_color", Color(0.85, 0.98, 0.85))
	_perf_panel.add_child(_perf_lbl)
	root.add_child(_perf_panel)
	_perf_panel.position = Vector2(14, 14)


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var ke := event as InputEventKey
	if ke.keycode == KEY_F3:
		if is_instance_valid(_perf_panel):
			_perf_panel.visible = not _perf_panel.visible
			if not _perf_panel.visible:
				PerfProfiler.reset_overrides()
				_profiler.reset()
			_perf_t = 1.0
	elif is_instance_valid(_perf_panel) and _perf_panel.visible:
		match ke.keycode:
			KEY_F4:
				_profiler.toggle_pass("shadows")
				_perf_t = 1.0
			KEY_F5:
				_profiler.toggle_pass("fog")
				_perf_t = 1.0
			KEY_F6:
				_profiler.toggle_pass("clouds")
				_perf_t = 1.0
			KEY_F7:
				_profiler.toggle_pass("rain")
				_perf_t = 1.0


func _hud_style(bg: Color, border := HUD_BORDER, bw := 2, rad := 12, pad_x := 0, pad_y := 0, shadow := 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(rad)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	sb.shadow_color = Color(0, 0, 0, 0.36)
	sb.shadow_size = shadow
	sb.shadow_offset = Vector2(0, 4)
	return sb


func _hud_card(parent: Control, min_w := 0.0, pad_x := 16, pad_y := 13) -> Array:
	var outer := PanelContainer.new()
	outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if min_w > 0.0:
		outer.custom_minimum_size = Vector2(min_w, 0)
	outer.add_theme_stylebox_override("panel", _hud_style(HUD_BG, HUD_BORDER, 2, 12, pad_x, pad_y, 10))
	parent.add_child(outer)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 8)
	outer.add_child(vb)
	return [outer, vb]


func _hud_divider(parent: Control) -> void:
	var d := ColorRect.new()
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.custom_minimum_size = Vector2(0, 1)
	d.color = HUD_DIVIDER
	parent.add_child(d)


func _hud_bar_style(fill_col: Color, with_border := false) -> Array:
	var bg := StyleBoxFlat.new()
	bg.bg_color = HUD_TRACK
	bg.set_corner_radius_all(5)
	if with_border:
		bg.border_color = HUD_BORDER
		bg.set_border_width_all(1)
	var fl := StyleBoxFlat.new()
	fl.bg_color = fill_col
	fl.set_corner_radius_all(5)
	return [bg, fl]


func _hud_keycap(txt: String, sz := 22, font_sz := 12) -> Array:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.custom_minimum_size = Vector2(sz, sz)
	p.add_theme_stylebox_override("panel", _hud_style(HUD_KEY_BG, Color(0.95, 0.84, 0.56, 0.8), 1, 5, 5, 2, 2))
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_sz)
	l.add_theme_color_override("font_color", HUD_KEY_TXT)
	p.add_child(l)
	return [p, l]


func _hud_stat_row(parent: Control, icon_kind: String, icon_col: Color, title: String, fill_col: Color) -> Array:
	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 10)
	parent.add_child(hb)
	var ic := _HudIcon.new()
	ic.kind = icon_kind
	ic.col = icon_col
	ic.custom_minimum_size = Vector2(22, 22)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(ic)
	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 4)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(vb)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(top)
	var t_lbl := Label.new()
	t_lbl.text = title
	t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_lbl.add_theme_font_size_override("font_size", 15)
	t_lbl.add_theme_color_override("font_color", HUD_TEXT)
	top.add_child(t_lbl)
	var pct := Label.new()
	pct.text = "100%"
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pct.add_theme_font_size_override("font_size", 15)
	pct.add_theme_color_override("font_color", HUD_TEXT)
	top.add_child(pct)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 9)
	var styles := _hud_bar_style(fill_col)
	bar.add_theme_stylebox_override("background", styles[0])
	bar.add_theme_stylebox_override("fill", styles[1])
	vb.add_child(bar)
	return [bar, pct]


func _hud_veh_bar(parent: Control, icon_kind: String, icon_col: Color, title: String, fill_col: Color) -> ProgressBar:
	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 8)
	parent.add_child(hb)
	var ic := _HudIcon.new()
	ic.kind = icon_kind
	ic.col = icon_col
	ic.custom_minimum_size = Vector2(18, 18)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(ic)
	var lbl := Label.new()
	lbl.text = title
	lbl.custom_minimum_size.x = 72
	lbl.add_theme_font_size_override("font_size", 15)
	lbl.add_theme_color_override("font_color", HUD_TEXT)
	hb.add_child(lbl)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(110, 9)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var styles := _hud_bar_style(fill_col)
	bar.add_theme_stylebox_override("background", styles[0])
	bar.add_theme_stylebox_override("fill", styles[1])
	hb.add_child(bar)
	return bar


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


func _bar(parent: Control, title: String, color: Color) -> ProgressBar:
	var h := HBoxContainer.new()
	parent.add_child(h)
	var l := Label.new()
	l.text = title
	l.custom_minimum_size.x = 92
	l.add_theme_font_size_override("font_size", 14)
	h.add_child(l)
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(110, 12)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fill := _style(color, 0)
	fill.set_content_margin_all(0)
	fill.set_corner_radius_all(6)
	fill.shadow_size = 0
	b.add_theme_stylebox_override("fill", fill)
	h.add_child(b)
	return b


func _make_crosshair() -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_CENTER)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(c)
	c.draw.connect(func():
		c.draw_circle(Vector2.ZERO, 3.0, Color(1, 1, 1, 0.85))
		c.draw_arc(Vector2.ZERO, 4.0, 0, TAU, 16, Color(0, 0, 0, 0.6), 1.5))
	return c


func _scope_overlay(rifle: bool) -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.visible = false
	root.add_child(c)
	c.draw.connect(func():
		var s := c.size
		var center := s * 0.5
		var r := s.y * 0.46
		var black := Color(0, 0, 0)
		# Rand schwarz
		if rifle:
			var pts := PackedVector2Array()
			for k in 65:
				pts.append(center + Vector2(cos(TAU * k / 64.0), sin(TAU * k / 64.0)) * r)
			c.draw_rect(Rect2(0, 0, center.x - r, s.y), black)
			c.draw_rect(Rect2(center.x + r, 0, s.x - center.x - r, s.y), black)
			for k in 64:
				var a0 := TAU * k / 64.0
				var a1 := TAU * (k + 1) / 64.0
				var p0 := center + Vector2(cos(a0), sin(a0)) * r
				var p1 := center + Vector2(cos(a1), sin(a1)) * r
				var q0 := center + Vector2(cos(a0), sin(a0)) * s.x
				var q1 := center + Vector2(cos(a1), sin(a1)) * s.x
				c.draw_colored_polygon(PackedVector2Array([p0, p1, q1, q0]), black)
			c.draw_arc(center, r, 0, TAU, 96, Color(0.05, 0.05, 0.05), 6.0)
			# Mil-Dot Fadenkreuz (4 Mil-Dots pro Achse)
			c.draw_line(center - Vector2(r, 0), center + Vector2(r, 0), black, 1.5)
			c.draw_line(center - Vector2(0, r), center + Vector2(0, r), black, 1.5)
			c.draw_line(center - Vector2(r, 0), center - Vector2(r * 0.55, 0), black, 4.5)
			c.draw_line(center + Vector2(r * 0.55, 0), center + Vector2(r, 0), black, 4.5)
			c.draw_line(center + Vector2(0, r * 0.55), center + Vector2(0, r), black, 4.5)
			for i in range(1, 5):
				var step := r * 0.11 * i
				for off in [Vector2(step, 0), Vector2(-step, 0), Vector2(0, step), Vector2(0, -step)]:
					c.draw_circle(center + off, 2.5, black)
			c.draw_circle(center, 2.0, Color(0.95, 0.15, 0.15))
		else:
			for side in [-1, 1]:
				var cc := center + Vector2(r * 0.62 * side, 0)
				c.draw_arc(cc, r * 0.8, 0, TAU, 96, black, 4.0)
			c.draw_rect(Rect2(0, 0, s.x, s.y * 0.04), black)
			c.draw_rect(Rect2(0, s.y * 0.96, s.x, s.y * 0.04), black)
			c.draw_line(center - Vector2(30, 0), center + Vector2(30, 0), Color(0, 0, 0, 0.6), 1.0))
	return c


## Verankert ein Element an einer Bildschirmecke; es wächst von dort nach innen.
static func _anchor(c: Control, preset: Control.LayoutPreset, margin := 20) -> void:
	c.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, margin)
	match preset:
		Control.PRESET_TOP_RIGHT:
			c.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		Control.PRESET_BOTTOM_RIGHT:
			c.grow_horizontal = Control.GROW_DIRECTION_BEGIN
			c.grow_vertical = Control.GROW_DIRECTION_BEGIN
		Control.PRESET_BOTTOM_LEFT:
			c.grow_vertical = Control.GROW_DIRECTION_BEGIN
		Control.PRESET_CENTER_BOTTOM:
			c.grow_horizontal = Control.GROW_DIRECTION_BOTH
			c.grow_vertical = Control.GROW_DIRECTION_BEGIN
		Control.PRESET_CENTER_TOP:
			c.grow_horizontal = Control.GROW_DIRECTION_BOTH
		Control.PRESET_CENTER:
			c.grow_horizontal = Control.GROW_DIRECTION_BOTH
			c.grow_vertical = Control.GROW_DIRECTION_BOTH


func panel(parent: Control, bg := PAPER) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", _style(bg))
	parent.add_child(p)
	return p


static func _style(bg: Color, border := 3) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = INK
	sb.set_border_width_all(border)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(12)
	sb.shadow_color = Color(0, 0, 0, 0.25)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 3)
	return sb


static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 18
	t.set_color("font_color", "Label", INK)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		t.set_color(state, "Button", INK)
	t.set_color("font_disabled_color", "Button", INK.lightened(0.5))
	t.set_stylebox("normal", "Button", _style(PAPER, 2))
	t.set_stylebox("hover", "Button", _style(ACCENT, 2))
	t.set_stylebox("pressed", "Button", _style(ACCENT.darkened(0.15), 2))
	t.set_stylebox("focus", "Button", _style(ACCENT, 2))
	t.set_stylebox("disabled", "Button", _style(Color(0.85, 0.83, 0.78), 2))
	for k in ["normal", "hover", "pressed", "focus", "disabled"]:
		(t.get_stylebox(k, "Button") as StyleBoxFlat).set_content_margin_all(8)
		(t.get_stylebox(k, "Button") as StyleBoxFlat).shadow_size = 2
	var line := _style(Color(1, 1, 1), 2)
	line.set_content_margin_all(6)
	t.set_stylebox("normal", "LineEdit", line)
	t.set_color("font_color", "LineEdit", INK)
	var bar_bg := _style(Color(0.85, 0.82, 0.75), 2)
	bar_bg.set_content_margin_all(0)
	bar_bg.set_corner_radius_all(6)
	bar_bg.shadow_size = 0
	var bar_fill := _style(Color(0.35, 0.75, 0.35), 0)
	bar_fill.set_content_margin_all(0)
	bar_fill.set_corner_radius_all(6)
	bar_fill.shadow_size = 0
	t.set_stylebox("background", "ProgressBar", bar_bg)
	t.set_stylebox("fill", "ProgressBar", bar_fill)
	return t


func _build_pause(parent: Control) -> void:
	pause_menu = _PauseMenu.new()
	pause_menu.resume_requested.connect(func(): resume_requested.emit())
	pause_menu.save_requested.connect(func(): save_requested.emit())
	pause_menu.menu_requested.connect(func(): menu_requested.emit())
	pause_menu.quit_requested.connect(func(): quit_requested.emit())
	pause_menu.shortcut_requested.connect(func(kind: String): shortcut_requested.emit(kind))
	parent.add_child(pause_menu)
	_pause = pause_menu


# ------------------------------------------------------------------ von außen

func set_driving(on: bool) -> void:
	_driving = on
	_speedo.visible = on and not _pause.visible
	_help_label.text = HELP_DRIVE if on else HELP_WALK
	minimap.meters_per_px = 2.6 if on else 1.4


func set_place(title: String, sub: String, warn := false) -> void:
	_place.text = title
	_sub.text = sub
	_sub.visible = not sub.is_empty()
	_sub.add_theme_color_override("font_color", HUD_RED if warn else HUD_MUTED)


func toggle_map() -> void:
	_map_panel.visible = not _map_panel.visible
	Sfx.play_2d(self, Sfx.click(), -8.0)


func map_open() -> bool:
	return _map_panel.visible


func set_minimap(on: bool) -> void:
	_map_holder.visible = on and not _pause.visible


func set_prompt(text: String) -> void:
	if text.is_empty():
		_prompt.visible = false
		return
	_prompt.visible = true
	if text.begins_with("["):
		var close := text.find("]")
		if close > 1:
			_prompt_key_box.visible = true
			_prompt_key_lbl.text = text.substr(1, close - 1)
			_prompt_label.text = text.substr(close + 1).strip_edges()
			return
	_prompt_key_box.visible = false
	_prompt_label.text = text


func set_progress(v: float) -> void:
	_progress.visible = v > 0.0
	_progress.value = v * 100.0


func set_speed(kmh: float, fuel: float, damage: float, surface: String, max_kmh := 140.0, tank_cap := Truck.TANK) -> void:
	_speed_label.text = str(roundi(absf(kmh)))
	_speed_bar.max_value = maxf(max_kmh, 60.0)
	_speed_bar.value = absf(kmh)
	_speed_bar.queue_redraw()
	_fuel_bar.value = clampf(fuel / maxf(tank_cap, 1.0) * 100.0, 0.0, 100.0)
	_dmg_bar.value = damage
	_surface_label.text = surface


func set_alert(text: String) -> void:
	_alert.text = text


func clear_alert_prefix(prefix: String) -> void:
	if _alert != null and _alert.text.begins_with(prefix):
		_alert.text = ""


func toast(text: String, seconds := 2.5) -> void:
	_toast.text = text
	_toast_time = seconds
	_toast.modulate.a = 1.0


## Benachrichtigung am Rand (wie am Handy)
func notify(from: String, text: String) -> void:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", _hud_style(HUD_BG, HUD_BORDER, 2, 12, 14, 12, 8))
	_msg_box.add_child(p)
	var l := Label.new()
	l.text = "%s\n%s" % [from, text]
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 300
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", HUD_TEXT)
	p.add_child(l)
	Sfx.play_2d(self, Sfx.ping(), -10.0)
	var tw := create_tween()
	tw.tween_interval(7.0)
	tw.tween_property(p, "modulate:a", 0.0, 1.0)
	tw.tween_callback(p.queue_free)
	while _msg_box.get_child_count() > 4:
		_msg_box.get_child(0).free()


func toggle_help() -> void:
	_help.visible = not _help.visible


func show_pause(on: bool) -> void:
	if _place_panel:
		_place_panel.visible = not on
	if _status:
		_status.visible = not on
	if _map_holder:
		_map_holder.visible = (not on) and GameState.minimap_on
	if _speedo:
		_speedo.visible = (not on) and _driving
	if _prompt and on:
		_prompt.visible = false
	if _help and on:
		_help.visible = false
	if _toast:
		_toast.visible = not on
	if _alert:
		_alert.visible = not on
	if on and pause_menu:
		pause_menu.refresh(get_parent(), _place.text)
	_pause.visible = on


func set_fade(a: float) -> void:
	_fade.color.a = a


func show_wasted(on: bool, secs: int = 5, has_house: bool = false) -> void:
	_wasted_bg.visible = on
	if on:
		var dest := "deinem Haus" if has_house else "dem Gasthaus"
		_wasted_sub.text = "Respawn bei %s in %d..." % [dest, maxi(secs, 1)]


## Ansicht durch Zielfernrohr / Fernglas / Fadenkreuz
func set_view(first_person: bool, aiming: bool, slot: String, driving: bool) -> void:
	_active_slot = slot
	_scope.visible = aiming and WeaponHand.has_scope(slot) and first_person and not driving and not menus_open()
	_crosshair.visible = first_person and not driving and slot != "none" and not _scope.visible
	if _scope.visible:
		_scope.queue_redraw()


func update_status() -> void:
	_clock.text = "%s · Tag %d" % [GameState.clock_text(), GameState.day]
	var wk: String = str({clear = "sun", cloudy = "cloud", fog = "fog", rain = "rain"}.get(GameState.weather, "sun"))
	if _weather_icon.kind != wk:
		_weather_icon.kind = wk
		_weather_icon.queue_redraw()
	_money.text = "€ %s" % _fmt_dots(GameState.money)
	_hp_bar.value = GameState.health
	_hp_pct.text = "%d%%" % roundi(clampf(GameState.health, 0.0, 100.0))
	_stamina_bar.value = GameState.stamina
	_stam_pct.text = "%d%%" % roundi(clampf(GameState.stamina, 0.0, 100.0))
	_weapon_name.text = SLOT_NAMES.get(_active_slot, "Hände frei")
	if WeaponHand.is_weapon(_active_slot):
		var aid := WeaponHand.ammo_id_for(_active_slot)
		_ammo.text = "%d / %d" % [GameState.loaded, GameState.count(aid)]
	else:
		_ammo.text = "—"
	var w_col := HUD_GOLD if _active_slot != "none" else HUD_MUTED
	if _weapon_icon.col != w_col:
		_weapon_icon.col = w_col
		_weapon_icon.queue_redraw()
	if _drunk_fx:
		_drunk_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pm := GameState.promille()
	_bac_pill.visible = pm >= 0.1
	if _bac_pill.visible:
		_bac_label.text = "%.1f ‰" % pm
		_bac_label.add_theme_color_override("font_color", HUD_RED if pm >= 0.5 else HUD_GOLD)
	var buff_parts: Array[String] = []
	if GameState.snus_time > 0.0:
		buff_parts.append("Snus %ds" % ceili(GameState.snus_time))
	if GameState.smoke_time > 0.0:
		buff_parts.append("Kippe %ds" % ceili(GameState.smoke_time))
	_buff_pill.visible = not buff_parts.is_empty()
	if _buff_pill.visible:
		_buff_label.text = " · ".join(buff_parts)
		_buff_label.add_theme_color_override("font_color", Color(0.68, 0.88, 1.0) if GameState.snus_time > 0.0 else HUD_GOLD)


# ------------------------------------------------------------------ Dialoge

## Dialog mit Text und Knöpfen: options = [[Text, Callable], ...]
func show_dialog(title: String, text: String, options: Array) -> void:
	close_dialog()
	_dialog = panel(menu_root)
	_dialog.mouse_filter = Control.MOUSE_FILTER_STOP
	_dialog.custom_minimum_size = Vector2(520, 0)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_dialog.add_child(vb)
	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 26)
	vb.add_child(t)
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 490
	vb.add_child(l)
	for o in options:
		var b := Button.new()
		b.text = o[0]
		var cb: Callable = o[1]
		b.pressed.connect(func():
			Sfx.play_2d(self, Sfx.click(), -6.0)
			close_dialog()
			cb.call())
		vb.add_child(b)
	_anchor(_dialog, Control.PRESET_CENTER, 0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close_dialog() -> void:
	if is_instance_valid(_dialog):
		_dialog.queue_free()
	_dialog = null
	_restore_mouse()


func dialog_open() -> bool:
	return is_instance_valid(_dialog)


func menus_open() -> bool:
	for c in menu_root.get_children():
		if not c.is_queued_for_deletion():
			return true
	return false


func _restore_mouse() -> void:
	await get_tree().process_frame
	if not menus_open() and not _pause.visible and not DebugTools.active:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Trefferanzeige (rot = tödlich)
func hitmarker(kill := false) -> void:
	_hit_t = 0.5
	_hit_kill = kill
	_hit.queue_redraw()


func _process(delta: float) -> void:
	var d := GameState.drunkness()
	_drunk_fx.visible = d > 0.02
	if _drunk_fx.visible:
		(_drunk_fx.material as ShaderMaterial).set_shader_parameter("amount", d)
	if _hit_t > 0.0:
		_hit_t -= delta
		_hit.queue_redraw()
	if _toast_time > 0.0:
		_toast_time -= delta
		_toast.modulate.a = clampf(_toast_time, 0.0, 1.0)
	if _alert.text != "":
		_alert.modulate.a = 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.008)
	if is_instance_valid(_perf_panel) and _perf_panel.visible:
		_profiler.record_frame(delta)
		_perf_t += delta
		if _perf_t >= 0.25:
			_perf_t = 0.0
			var fps := Performance.get_monitor(Performance.TIME_FPS)
			var pt := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
			var pht := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
			var objs := int(Performance.get_monitor(Performance.OBJECT_COUNT))
			var nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
			var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
			var calls := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			var prims := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
			var phys := int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS))
			var ppos := minimap.player_pos if is_instance_valid(minimap) else Vector2.ZERO
			var an_nodes := get_tree().get_nodes_in_group("animal")
			var an_count := 0
			var near_d := INF
			for an in an_nodes:
				if is_instance_valid(an) and an is Node3D:
					an_count += 1
					var ap := (an as Node3D).global_position
					near_d = minf(near_d, Vector2(ap.x, ap.z).distance_to(ppos))
			var near_txt := ("%.0fm" % near_d) if near_d < INF else "-"
			_perf_lbl.add_theme_color_override("font_color", PerfProfiler.budget_color(_profiler.avg_ms))
			_perf_lbl.text = "Frame: %.1f ms (Peak %.1f ms) / 16.7 ms [%s] | FPS: %.0f\nProc: %.1f ms | Phys: %.1f ms | Draw: %d | Prims: %d\nObj: %d | Nodes: %d | Orphans: %d | Phys3D: %d\nPos: (%.1f, %.1f) | Animals: %d (nearest: %s)\n%s" % [
				_profiler.avg_ms, _profiler.peak_ms, PerfProfiler.budget_status(_profiler.avg_ms), fps,
				pt, pht, calls, prims,
				objs, nodes, orphans, phys,
				ppos.x, ppos.y, an_count, near_txt,
				_profiler.pass_summary()
			]


# ------------------------------------------------------------------ HUD-Grafikelemente

class _HudIcon extends Control:
	var kind := "pin"
	var col := Color.WHITE

	func _draw() -> void:
		var c := size * 0.5
		match kind:
			"pin":
				draw_arc(c + Vector2(0, -3.5), 6.2, 0.0, TAU, 20, col, 2.2, true)
				draw_circle(c + Vector2(0, -3.5), 2.3, col)
				draw_line(Vector2(c.x - 5.2, c.y + 0.5), Vector2(c.x, c.y + 10.0), col, 2.2, true)
				draw_line(Vector2(c.x + 5.2, c.y + 0.5), Vector2(c.x, c.y + 10.0), col, 2.2, true)
			"sun":
				draw_circle(c, 3.8, col)
				for i in 8:
					var a := TAU * float(i) / 8.0
					var d := Vector2(cos(a), sin(a))
					draw_line(c + d * 5.2, c + d * 7.6, col, 1.6, true)
			"cloud":
				draw_circle(c + Vector2(-2.5, 1.0), 4.0, col)
				draw_circle(c + Vector2(2.2, 0.2), 4.8, col)
				draw_circle(c + Vector2(5.2, 2.0), 3.2, col)
			"fog":
				for y_off in [-3.5, 0.0, 3.5]:
					draw_line(Vector2(c.x - 7, c.y + y_off), Vector2(c.x + 7, c.y + y_off), col, 2.0, true)
			"rain":
				draw_circle(c + Vector2(-2.0, -2.5), 3.6, col)
				draw_circle(c + Vector2(2.5, -2.0), 4.0, col)
				for rx in [-3.5, 0.5, 4.5]:
					draw_line(Vector2(c.x + rx, c.y + 3.0), Vector2(c.x + rx - 1.5, c.y + 7.5), Color(0.45, 0.78, 0.95), 1.6, true)
			"coin":
				draw_circle(c, 7.8, col)
				draw_arc(c, 5.2, 0.0, TAU, 16, Color(0.18, 0.13, 0.06), 1.4, true)
			"heart":
				draw_circle(c + Vector2(-3.5, -2.0), 4.2, col)
				draw_circle(c + Vector2(3.5, -2.0), 4.2, col)
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(-7.5, -0.5),
					c + Vector2(7.5, -0.5),
					c + Vector2(0.0, 8.2),
				]), col)
			"bolt":
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(1.5, -8.5),
					c + Vector2(-5.2, 1.0),
					c + Vector2(-0.5, 1.0),
					c + Vector2(-2.0, 8.5),
					c + Vector2(5.2, -1.0),
					c + Vector2(0.5, -1.0),
				]), col)
			"rifle":
				draw_line(c + Vector2(-11, 6), c + Vector2(10, -7), col, 3.0, true)
				draw_line(c + Vector2(2, -1.8), c + Vector2(12, -8.2), col, 1.8, true)
				draw_line(c + Vector2(-12, 6.5), c + Vector2(-7.5, 8.5), col, 3.5, true)
				draw_line(c + Vector2(-2, -1), c + Vector2(2.5, -4), col, 2.0, true)
			"fuel":
				draw_rect(Rect2(c.x - 5.5, c.y - 6.5, 8.5, 13.0), col, false, 1.8)
				draw_rect(Rect2(c.x - 3.5, c.y - 4.5, 4.5, 4.0), col, true)
				draw_line(Vector2(c.x + 3.5, c.y - 3.5), Vector2(c.x + 6.5, c.y + 4.5), col, 1.8, true)
			"wrench":
				draw_line(c + Vector2(-5.5, 5.5), c + Vector2(3.5, -3.5), col, 2.4, true)
				draw_arc(c + Vector2(5.0, -5.0), 3.4, 0.3, PI * 1.65, 14, col, 2.0, true)
			"road":
				draw_line(c + Vector2(-6.5, 6.5), c + Vector2(-2.5, -6.5), col, 2.0, true)
				draw_line(c + Vector2(6.5, 6.5), c + Vector2(2.5, -6.5), col, 2.0, true)
				draw_line(c + Vector2(0.0, 5.5), c + Vector2(0.0, 2.2), col, 1.8, true)
				draw_line(c + Vector2(0.0, -1.2), c + Vector2(0.0, -4.5), col, 1.8, true)


class _SegmentedBar extends Control:
	var value := 0.0
	var max_value := 140.0
	var segments := 10

	func _draw() -> void:
		var gap := 4.0
		var w := (size.x - gap * float(segments - 1)) / float(segments)
		if w <= 1.0:
			return
		var ratio := clampf(value / maxf(max_value, 1.0), 0.0, 1.0)
		var filled := roundi(ratio * float(segments))
		for i in segments:
			var r := Rect2(float(i) * (w + gap), 0.0, w, size.y)
			var col := Color(0.13, 0.18, 0.18, 0.95)
			if i < filled:
				col = Color(0.92, 0.56, 0.24) if i >= segments - 2 else Color(0.90, 0.72, 0.30)
			draw_rect(r, col, true)


class _CompassBadge extends Control:
	func _draw() -> void:
		var r := Rect2(Vector2(2, 2), size - Vector2(4, 4))
		draw_rect(r, Color(0.84, 0.68, 0.36), true)
		draw_rect(r, Color(0.16, 0.13, 0.09), false, 2.0)
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(size.x * 0.5 - 5.0, size.y * 0.5 + 5.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.10, 0.08, 0.06))
