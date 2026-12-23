class_name WeaponShopMenu
extends RefCounted
## Weapon Shack UI im alpinen Frosted-Glass- & Messing-Gold-Stil (passend zum Pause-Menü & HUD).
## Bietet 3 Tabs (Waffen, Munition, Ausrüstung), drehende Live-3D-Vorschau, Stat-Balken,
## Besitz-Schutz gegen Doppelkäufe und direkten Schnellkauf für die passende Munition.

const COL_BACKDROP := Color(0.02, 0.035, 0.038, 0.78)
const COL_PANEL := Color(0.072, 0.106, 0.108, 0.97)
const COL_CARD := Color(0.055, 0.084, 0.088, 0.96)
const COL_CARD_SEL := Color(0.11, 0.16, 0.16, 0.98)
const COL_BORDER := Color(0.75, 0.63, 0.39, 0.48)
const COL_BORDER_SUBTLE := Color(0.55, 0.58, 0.54, 0.25)
const COL_GOLD := Color(0.90, 0.72, 0.30)
const COL_GREEN := Color(0.32, 0.76, 0.42)
const COL_TEAL := Color(0.16, 0.44, 0.44)
const COL_TEXT := Color(0.96, 0.94, 0.89)
const COL_MUTED := Color(0.64, 0.69, 0.66)

const WEAPON_ORDER := ["bolt_action", "pistol", "shotgun", "assault_rifle", "sniper", "bazooka", "cannon"]
const AMMO_ORDER := ["ammo", "ammo_pistol", "ammo_shotgun", "ammo_ak", "ammo_sniper", "rocket", "cannonball"]
const GEAR_ORDER := ["scope8", "binoculars", "flashlight", "knife"]

const WEAPON_META := {
	bolt_action = {
		slot = "Slot 1", cat = "Jagdgewehr", ammo = "ammo", dmg = 160, mag = 5,
		zoom = "Zielfernrohr (4x / 8x)", noise = 100,
		glb = "res://assets/weapons/sniper_rifle.glb", rot = Vector3(0.0, PI * 0.5, 0.0), multi = false,
		desc = "Präzises Repetiergewehr mit Zielfernrohr – ideal für Reh, Hirsch & Wildschwein.",
	},
	pistol = {
		slot = "Slot 2", cat = "Faustfeuerwaffe", ammo = "ammo_pistol", dmg = 55, mag = 12,
		zoom = "Kimme & Korn", noise = 75,
		glb = "res://assets/weapons/pistol.glb", rot = Vector3.ZERO, multi = false,
		desc = "Leichte Selbstladepistole mit schneller Schussfolge für kurze Distanz.",
	},
	shotgun = {
		slot = "Slot 4", cat = "Schrotflinte", ammo = "ammo_shotgun", dmg = 145, mag = 6,
		zoom = "Streufeuer (Nah)", noise = 100,
		glb = "res://assets/weapons/shotgun.glb", rot = Vector3(0.0, PI * 0.5, 0.0), multi = false,
		desc = "Durchschlagskräftige Schrotflinte für dichten Wald und angreifende Wildschweine.",
	},
	assault_rifle = {
		slot = "Slot 3", cat = "Sturmgewehr", ammo = "ammo_ak", dmg = 65, mag = 30,
		zoom = "Vollautomatisch", noise = 100,
		glb = "res://assets/weapons/assault_rifle.glb", rot = Vector3.ZERO, multi = false,
		desc = "Vollautomatisches Sturmgewehr mit 30-Schuss-Magazin und hoher Kadenz.",
	},
	sniper = {
		slot = "Slot 5", cat = "Schweres Sniper", ammo = "ammo_sniper", dmg = 340, mag = 5,
		zoom = "Extrem-Zoom (12x / 18x)", noise = 145,
		glb = "res://assets/weapons/heavy_sniper.glb", rot = Vector3.ZERO, multi = false,
		desc = "Schweres Scharfschützengewehr mit maximaler Reichweite und extremem Schaden.",
	},
	bazooka = {
		slot = "Slot 6", cat = "Panzerfaust / RPG", ammo = "rocket", dmg = 550, mag = 1,
		zoom = "Explosiv (8,5 m Radius)", noise = 160,
		glb = "res://assets/models/weapons/bazooka.glb", rot = Vector3(0.0, 0.0, -PI * 0.5), multi = false,
		desc = "Stärkste Handwaffe im Spiel – gewaltiger Explosionsschaden gegen Bären, Bigfoot & Fahrzeuge.",
	},
	cannon = {
		slot = "Aufstellbar", cat = "Schwere Artillerie", ammo = "cannonball", dmg = 900, mag = 1,
		zoom = "Laser-Visier (400 m)", noise = 220,
		glb = "res://assets/models/cannon.glb", rot = Vector3(0.0, PI * 0.5, 0.0), multi = true,
		desc = "Stärkste Waffe im gesamten Spiel – überall aufstellbar, vernichtender Flächenschaden.",
	},
}

const AMMO_META := {
	ammo = {for_weapon = "Jagdgewehr (Slot 1)", bulk = 5},
	ammo_pistol = {for_weapon = "Pistole (Slot 2)", bulk = 5},
	ammo_shotgun = {for_weapon = "Schrotflinte (Slot 4)", bulk = 5},
	ammo_ak = {for_weapon = "AK-47 Sturmgewehr (Slot 3)", bulk = 5},
	ammo_sniper = {for_weapon = "Schweres Sniper (Slot 5)", bulk = 5},
	rocket = {for_weapon = "Bazooka / RPG (Slot 6)", bulk = 3},
	cannonball = {for_weapon = "Große Kanone (Aufstellbar)", bulk = 3},
}

const GEAR_META := {
	scope8 = {desc = "Erhöht die maximale Vergrößerung beim Jagdgewehr (8x) und Schweren Sniper (18x) deutlich."},
	binoculars = {desc = "Leichtes Jagdfernglas auf Slot 7 zum sicheren Ausspähen von Wildtieren aus weiter Entfernung."},
	flashlight = {desc = "Helle Taschenlampe (Taste L) für tiefe Wälder, Höhlenwege und dunkle Nächte in Kärnten."},
	knife = {desc = "Solides Jagdmesser zum schnellen Ausnehmen und Zerlegen erlegter Wildtiere im Feld."},
}


static func _fmt_euro(amount: int) -> String:
	var s := str(maxi(amount, 0))
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		if count > 0 and count % 3 == 0:
			out = "." + out
		out = s[i] + out
		count += 1
	return "€ " + out


static func _style_box(bg: Color, bcol: Color, bw := 1, rad := 10, pad := 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = bcol
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(rad)
	sb.set_content_margin_all(pad)
	return sb


static func _styled_btn(txt: String, bg: Color, fg: Color, bcol: Color, px := 12, py := 8, fsize := 14) -> Button:
	var b := Button.new()
	b.text = txt
	b.add_theme_font_size_override("font_size", fsize)
	b.add_theme_color_override("font_color", fg)
	b.add_theme_color_override("font_hover_color", fg)
	b.add_theme_color_override("font_pressed_color", fg)
	b.add_theme_color_override("font_disabled_color", Color(0.55, 0.60, 0.57))
	var n := _style_box(bg, bcol, 1, 8, py)
	n.content_margin_left = px
	n.content_margin_right = px
	var h := _style_box(bg.lightened(0.10), bcol.lightened(0.20), 1, 8, py)
	h.content_margin_left = px
	h.content_margin_right = px
	var d := _style_box(Color(0.08, 0.11, 0.11, 0.72), COL_BORDER_SUBTLE, 1, 8, py)
	d.content_margin_left = px
	d.content_margin_right = px
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("focus", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_stylebox_override("disabled", d)
	return b


static func _stat_bar(parent: VBoxContainer, label_txt: String, value_txt: String, ratio: float, bar_col: Color) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	var l := Label.new()
	l.text = label_txt
	l.custom_minimum_size.x = 96
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", COL_MUTED)
	row.add_child(l)
	var pb := ProgressBar.new()
	pb.min_value = 0.0
	pb.max_value = 100.0
	pb.value = clampf(ratio, 0.0, 1.0) * 100.0
	pb.show_percentage = false
	pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pb.custom_minimum_size.y = 11
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.09, 0.13, 0.14)
	bg.set_corner_radius_all(4)
	var fill := StyleBoxFlat.new()
	fill.bg_color = bar_col
	fill.set_corner_radius_all(4)
	pb.add_theme_stylebox_override("background", bg)
	pb.add_theme_stylebox_override("fill", fill)
	row.add_child(pb)
	var v := Label.new()
	v.text = value_txt
	v.custom_minimum_size.x = 155
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_theme_font_size_override("font_size", 13)
	v.add_theme_color_override("font_color", COL_TEXT)
	row.add_child(v)


static func _build_preview_stage(vp: SubViewport) -> _Turntable:
	var root := Node3D.new()
	vp.add_child(root)

	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.06, 0.09, 0.10)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.84, 0.88, 0.90)
	env.ambient_light_energy = 0.90
	we.environment = env
	root.add_child(we)

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-36.0, 32.0, 0.0)
	key.light_energy = 1.55
	key.light_color = Color(1.0, 0.94, 0.82)
	root.add_child(key)

	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-18.0, -142.0, 0.0)
	rim.light_energy = 0.72
	rim.light_color = Color(0.72, 0.86, 0.98)
	root.add_child(rim)

	var pad := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.25
	cyl.bottom_radius = 1.38
	cyl.height = 0.10
	cyl.radial_segments = 36
	pad.mesh = cyl
	pad.position = Vector3(0.0, -0.05, 0.0)
	pad.material_override = Toon.solid(Color(0.11, 0.15, 0.16), false)
	root.add_child(pad)

	var ring := MeshInstance3D.new()
	var rcyl := CylinderMesh.new()
	rcyl.top_radius = 1.30
	rcyl.bottom_radius = 1.34
	rcyl.height = 0.075
	rcyl.radial_segments = 36
	ring.mesh = rcyl
	ring.position = Vector3(0.0, -0.06, 0.0)
	ring.material_override = Toon.solid(COL_GOLD, false)
	root.add_child(ring)

	var turntable := _Turntable.new()
	root.add_child(turntable)

	var cam := Camera3D.new()
	cam.fov = 34.0
	cam.position = Vector3(0.0, 0.85, 3.1)
	root.add_child(cam)
	cam.look_at(Vector3(0.0, 0.45, 0.0), Vector3.UP)
	return turntable


static func _update_turntable_model(turntable: _Turntable, wid: String) -> void:
	for ch in turntable.get_children():
		ch.queue_free()
	var meta: Dictionary = WEAPON_META.get(wid, {})
	var glb_path: String = str(meta.get("glb", ""))
	if glb_path.is_empty() or not ResourceLoader.exists(glb_path):
		return
	var scene := ResourceLoader.load(glb_path) as PackedScene
	if scene == null:
		return
	var inst := scene.instantiate() as Node3D
	if inst == null:
		return
	var pivot := Node3D.new()
	pivot.position = Vector3(0.0, 0.50, 0.0)
	var rot_v: Vector3 = meta.get("rot", Vector3.ZERO) as Vector3
	pivot.rotation = rot_v
	var aabb := AssetLoader._compute_visual_aabb(inst)
	var max_dim := maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
	if max_dim > 0.0001:
		var sc := 2.1 / max_dim
		inst.scale = Vector3.ONE * sc
		inst.position = -aabb.get_center() * sc
	pivot.add_child(inst)
	turntable.add_child(pivot)


static func _buy_many(game: Node, item_id: String, packs: int) -> bool:
	var hud: Hud = game.hud
	var it: Dictionary = Items.info(item_id)
	var unit_price: int = int(it.get("price", 0))
	var total_cost: int = unit_price * packs
	if not GameState.can_pay(total_cost):
		hud.toast("Zu wenig Geld (%s benötigt)" % _fmt_euro(total_cost), 2.2)
		return false
	for _i in packs:
		var err := GameState.buy(item_id)
		if err.is_empty():
			game.on_bought(item_id, "gun")
		else:
			hud.toast(err, 2.2)
			return false
	return true


static func open(game: Node, initial_tab := "weapons", initial_id := "bolt_action") -> void:
	var hud: Hud = game.hud
	Menus.close_all(hud)

	var backdrop := ColorRect.new()
	backdrop.color = COL_BACKDROP
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	hud.menu_root.add_child(backdrop)

	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", _style_box(COL_PANEL, COL_BORDER, 2, 14, 0))
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.offset_left = 48
	frame.offset_top = 30
	frame.offset_right = -48
	frame.offset_bottom = -30
	frame.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.add_child(frame)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 0)
	frame.add_child(root_vb)

	# 1. Kopfzeile
	var hdr := PanelContainer.new()
	hdr.add_theme_stylebox_override("panel", _style_box(Color(0.058, 0.088, 0.092, 0.98), COL_BORDER_SUBTLE, 1, 12, 12))
	root_vb.add_child(hdr)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	hdr.add_child(head)

	var title_vb := VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.add_theme_constant_override("separation", 2)
	head.add_child(title_vb)
	var title_lbl := Label.new()
	title_lbl.text = "WEAPON SHACK — WAFFENGESCHÄFT"
	title_lbl.add_theme_font_size_override("font_size", 20)
	title_lbl.add_theme_color_override("font_color", COL_GOLD)
	title_vb.add_child(title_lbl)
	var sub_lbl := Label.new()
	sub_lbl.text = "Waffen · Munition · Ausrüstung · Jede Waffe nutzt eigene Munition"
	sub_lbl.add_theme_font_size_override("font_size", 12)
	sub_lbl.add_theme_color_override("font_color", COL_MUTED)
	title_vb.add_child(sub_lbl)

	var tab_hb := HBoxContainer.new()
	tab_hb.add_theme_constant_override("separation", 8)
	head.add_child(tab_hb)

	var money_badge := PanelContainer.new()
	money_badge.add_theme_stylebox_override("panel", _style_box(Color(0.06, 0.16, 0.11, 0.95), Color(0.24, 0.62, 0.36, 0.72), 1, 8, 8))
	head.add_child(money_badge)
	var money_lbl := Label.new()
	money_lbl.text = _fmt_euro(GameState.money)
	money_lbl.add_theme_font_size_override("font_size", 16)
	money_lbl.add_theme_color_override("font_color", COL_GREEN)
	money_badge.add_child(money_lbl)

	var close_btn := _styled_btn("✕ Schließen", Color(0.24, 0.11, 0.11), COL_TEXT, Color(0.68, 0.28, 0.25, 0.75), 14, 8, 13)
	close_btn.pressed.connect(func():
		Sfx.play_2d(frame, Sfx.click(), -8.0)
		Menus.close_all(hud))
	head.add_child(close_btn)

	# 2. Inhalts-Bereich (Seiten für die 3 Tabs)
	var content_margin := MarginContainer.new()
	content_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_margin.add_theme_constant_override("margin_left", 14)
	content_margin.add_theme_constant_override("margin_right", 14)
	content_margin.add_theme_constant_override("margin_top", 12)
	content_margin.add_theme_constant_override("margin_bottom", 14)
	root_vb.add_child(content_margin)

	var content_stack := Control.new()
	content_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_margin.add_child(content_stack)

	# --- Tab 1: Waffen (2 Spalten) ---
	var weapons_page := HBoxContainer.new()
	weapons_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	weapons_page.add_theme_constant_override("separation", 14)
	content_stack.add_child(weapons_page)

	var list_panel := PanelContainer.new()
	list_panel.custom_minimum_size.x = 300
	list_panel.add_theme_stylebox_override("panel", _style_box(COL_CARD, COL_BORDER_SUBTLE, 1, 10, 8))
	weapons_page.add_child(list_panel)

	var w_scroll := ScrollContainer.new()
	w_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	w_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_panel.add_child(w_scroll)

	var w_list_vb := VBoxContainer.new()
	w_list_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	w_list_vb.add_theme_constant_override("separation", 7)
	w_scroll.add_child(w_list_vb)

	var right_vb := VBoxContainer.new()
	right_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vb.add_theme_constant_override("separation", 10)
	weapons_page.add_child(right_vb)

	var vp_frame := PanelContainer.new()
	vp_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vp_frame.add_theme_stylebox_override("panel", _style_box(Color(0.05, 0.08, 0.09, 0.98), COL_BORDER, 1, 10, 4))
	right_vb.add_child(vp_frame)

	var vpc := SubViewportContainer.new()
	vpc.stretch = true
	vpc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vpc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vp_frame.add_child(vpc)

	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.size = Vector2i(620, 260)
	vp.msaa_3d = Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vpc.add_child(vp)

	var turntable := _build_preview_stage(vp)

	# Waffen-Info-Karte
	var info_card := PanelContainer.new()
	info_card.add_theme_stylebox_override("panel", _style_box(COL_CARD, COL_BORDER_SUBTLE, 1, 10, 12))
	right_vb.add_child(info_card)

	var info_vb := VBoxContainer.new()
	info_vb.add_theme_constant_override("separation", 7)
	info_card.add_child(info_vb)

	var info_head := HBoxContainer.new()
	info_head.add_theme_constant_override("separation", 10)
	info_vb.add_child(info_head)

	var w_name_lbl := Label.new()
	w_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	w_name_lbl.add_theme_font_size_override("font_size", 21)
	w_name_lbl.add_theme_color_override("font_color", COL_TEXT)
	info_head.add_child(w_name_lbl)

	var w_badge_lbl := Label.new()
	w_badge_lbl.add_theme_font_size_override("font_size", 17)
	info_head.add_child(w_badge_lbl)

	var w_desc_lbl := Label.new()
	w_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	w_desc_lbl.add_theme_font_size_override("font_size", 13)
	w_desc_lbl.add_theme_color_override("font_color", COL_MUTED)
	info_vb.add_child(w_desc_lbl)

	var stats_vb := VBoxContainer.new()
	stats_vb.add_theme_constant_override("separation", 4)
	info_vb.add_child(stats_vb)

	var buy_row := HBoxContainer.new()
	buy_row.add_theme_constant_override("separation", 12)
	info_vb.add_child(buy_row)

	var w_slot_lbl := Label.new()
	w_slot_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	w_slot_lbl.add_theme_font_size_override("font_size", 13)
	w_slot_lbl.add_theme_color_override("font_color", COL_GOLD)
	buy_row.add_child(w_slot_lbl)

	var w_buy_btn := _styled_btn("Kaufen", COL_TEAL, COL_TEXT, COL_GOLD, 18, 9, 15)
	w_buy_btn.custom_minimum_size = Vector2(230, 40)
	buy_row.add_child(w_buy_btn)

	# Passende Munition Schnellkauf-Leiste
	var qammo_card := PanelContainer.new()
	qammo_card.add_theme_stylebox_override("panel", _style_box(Color(0.06, 0.095, 0.098, 0.96), COL_BORDER, 1, 10, 10))
	right_vb.add_child(qammo_card)

	var qammo_hb := HBoxContainer.new()
	qammo_hb.add_theme_constant_override("separation", 10)
	qammo_card.add_child(qammo_hb)

	var qammo_icon := _IconBox.new("ammo")
	qammo_icon.custom_minimum_size = Vector2(36, 36)
	qammo_hb.add_child(qammo_icon)

	var qammo_txt_vb := VBoxContainer.new()
	qammo_txt_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	qammo_txt_vb.add_theme_constant_override("separation", 1)
	qammo_hb.add_child(qammo_txt_vb)

	var qammo_name_lbl := Label.new()
	qammo_name_lbl.add_theme_font_size_override("font_size", 14)
	qammo_name_lbl.add_theme_color_override("font_color", COL_TEXT)
	qammo_txt_vb.add_child(qammo_name_lbl)

	var qammo_stock_lbl := Label.new()
	qammo_stock_lbl.add_theme_font_size_override("font_size", 12)
	qammo_stock_lbl.add_theme_color_override("font_color", COL_MUTED)
	qammo_txt_vb.add_child(qammo_stock_lbl)

	var qammo_minus := _styled_btn("-", COL_CARD, COL_TEXT, COL_BORDER_SUBTLE, 10, 7, 14)
	qammo_minus.custom_minimum_size.x = 34
	var qammo_qty_lbl := Label.new()
	qammo_qty_lbl.text = "1"
	qammo_qty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	qammo_qty_lbl.custom_minimum_size.x = 32
	qammo_qty_lbl.add_theme_font_size_override("font_size", 14)
	qammo_qty_lbl.add_theme_color_override("font_color", COL_GOLD)
	var qammo_plus := _styled_btn("+", COL_CARD, COL_TEXT, COL_BORDER_SUBTLE, 10, 7, 14)
	qammo_plus.custom_minimum_size.x = 34
	var qammo_buy_btn := _styled_btn("Kaufen", COL_TEAL, COL_TEXT, COL_BORDER, 14, 7, 13)
	qammo_buy_btn.custom_minimum_size.x = 155
	qammo_hb.add_child(qammo_minus)
	qammo_hb.add_child(qammo_qty_lbl)
	qammo_hb.add_child(qammo_plus)
	qammo_hb.add_child(qammo_buy_btn)

	# --- Tab 2: Munition ---
	var ammo_page := ScrollContainer.new()
	ammo_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	ammo_page.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content_stack.add_child(ammo_page)

	var ammo_grid := GridContainer.new()
	ammo_grid.columns = 2
	ammo_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ammo_grid.add_theme_constant_override("h_separation", 12)
	ammo_grid.add_theme_constant_override("v_separation", 12)
	ammo_page.add_child(ammo_grid)

	# --- Tab 3: Ausrüstung ---
	var gear_page := ScrollContainer.new()
	gear_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	gear_page.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content_stack.add_child(gear_page)

	var gear_grid := GridContainer.new()
	gear_grid.columns = 2
	gear_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gear_grid.add_theme_constant_override("h_separation", 12)
	gear_grid.add_theme_constant_override("v_separation", 12)
	gear_page.add_child(gear_grid)

	# Zustand & Refresh-Logik
	var cur_tab := [initial_tab if initial_tab in ["weapons", "ammo", "gear"] else "weapons"]
	var selected_wid := [initial_id if initial_id in WEAPON_ORDER else "bolt_action"]
	var last_preview_wid := [""]
	var weapon_cards := {}
	var tab_buttons := {}
	var pages := {weapons = weapons_page, ammo = ammo_page, gear = gear_page}

	var refresh_box := [Callable()]

	var show_weapon := func(wid: String, force_model := false):
		selected_wid[0] = wid
		var meta: Dictionary = WEAPON_META[wid]
		var it: Dictionary = Items.info(wid)
		var price: int = int(it.get("price", 0))
		var have_n: int = GameState.count(wid)
		var is_multi: bool = bool(meta.get("multi", false))
		var owned := have_n > 0

		if force_model or last_preview_wid[0] != wid:
			_update_turntable_model(turntable, wid)
			last_preview_wid[0] = wid

		w_name_lbl.text = "%s  ·  %s" % [str(it.get("name", wid)), str(meta.get("cat", ""))]
		if owned and is_multi:
			w_badge_lbl.text = "✓ x%d IM BESITZ" % have_n
			w_badge_lbl.add_theme_color_override("font_color", COL_GREEN)
		elif owned:
			w_badge_lbl.text = "✓ IM BESITZ"
			w_badge_lbl.add_theme_color_override("font_color", COL_GREEN)
		else:
			w_badge_lbl.text = _fmt_euro(price)
			w_badge_lbl.add_theme_color_override("font_color", COL_GOLD)

		w_desc_lbl.text = str(meta.get("desc", ""))
		for ch in stats_vb.get_children():
			ch.queue_free()
		var dmg: int = int(meta.get("dmg", 0))
		var mag: int = int(meta.get("mag", 1))
		var noise: int = int(meta.get("noise", 100))
		_stat_bar(stats_vb, "Schaden", "%d" % dmg, float(dmg) / 900.0, Color(0.86, 0.34, 0.24))
		_stat_bar(stats_vb, "Magazin", "%d Schuss" % mag, float(mag) / 30.0, Color(0.28, 0.68, 0.82))
		_stat_bar(stats_vb, "Lautstärke", "%d m" % noise, float(noise) / 220.0, Color(0.75, 0.56, 0.26))

		var ammo_id: String = str(meta.get("ammo", "ammo"))
		var ammo_it: Dictionary = Items.info(ammo_id)
		var ammo_meta: Dictionary = AMMO_META.get(ammo_id, {bulk = 5})
		var ammo_price: int = int(ammo_it.get("price", 0))
		var bulk: int = int(ammo_meta.get("bulk", 5))

		w_slot_lbl.text = "%s · Munition: %s" % [str(meta.get("slot", "")), str(ammo_it.get("name", ""))]

		for c in w_buy_btn.pressed.get_connections():
			w_buy_btn.pressed.disconnect(c.callable)
		if owned and not is_multi:
			w_buy_btn.text = "✓ Bereits im Besitz"
			w_buy_btn.disabled = true
		else:
			w_buy_btn.text = ("Weitere kaufen (%s)" if (owned and is_multi) else "Kaufen (%s)") % _fmt_euro(price)
			w_buy_btn.disabled = not GameState.can_pay(price)
			w_buy_btn.pressed.connect(func():
				if _buy_many(game, wid, 1):
					Sfx.play_2d(frame, Sfx.click(), -6.0)
					hud.toast("%s gekauft!" % str(it.get("name", wid)), 2.2)
				(refresh_box[0] as Callable).call_deferred())

		# Passender Munitions-Schnellkauf mit - / +
		var ammo_qty := [1]
		var max_q := mini(99, maxi(1, int(GameState.money / maxi(1, ammo_price))))
		qammo_icon.set_item(ammo_id)
		qammo_name_lbl.text = "Passende Munition: %s" % str(ammo_it.get("name", ammo_id))
		qammo_stock_lbl.text = "Im Inventar: %d Stk." % GameState.count(ammo_id)
		var update_qammo := func():
			qammo_qty_lbl.text = str(ammo_qty[0])
			var cost: int = ammo_price * int(ammo_qty[0])
			qammo_buy_btn.text = "Kaufen (%dx = %s)" % [ammo_qty[0], _fmt_euro(cost)]
			qammo_buy_btn.disabled = not GameState.can_pay(cost)
		for c in qammo_minus.pressed.get_connections():
			qammo_minus.pressed.disconnect(c.callable)
		for c in qammo_plus.pressed.get_connections():
			qammo_plus.pressed.disconnect(c.callable)
		for c in qammo_buy_btn.pressed.get_connections():
			qammo_buy_btn.pressed.disconnect(c.callable)
		qammo_minus.pressed.connect(func():
			Sfx.play_2d(frame, Sfx.click(), -8.0)
			ammo_qty[0] = maxi(1, ammo_qty[0] - 1)
			update_qammo.call())
		qammo_plus.pressed.connect(func():
			Sfx.play_2d(frame, Sfx.click(), -8.0)
			ammo_qty[0] = mini(max_q, ammo_qty[0] + 1)
			update_qammo.call())
		qammo_buy_btn.pressed.connect(func():
			if _buy_many(game, ammo_id, ammo_qty[0]):
				Sfx.play_2d(frame, Sfx.click(), -6.0)
			(refresh_box[0] as Callable).call_deferred())
		update_qammo.call()

		# Linke Waffen-Karten aktualisieren
		for k in weapon_cards:
			var entry: Dictionary = weapon_cards[k]
			var card_btn: Button = entry.btn
			var status_lbl: Label = entry.status
			var is_sel: bool = k == wid
			var k_have := GameState.count(k)
			var k_multi: bool = bool(WEAPON_META[k].get("multi", false))
			var k_price: int = int(Items.info(k).get("price", 0))
			if k_have > 0 and k_multi:
				status_lbl.text = "✓ x%d" % k_have
				status_lbl.add_theme_color_override("font_color", COL_GREEN)
			elif k_have > 0:
				status_lbl.text = "✓ BESITZ"
				status_lbl.add_theme_color_override("font_color", COL_GREEN)
			else:
				status_lbl.text = _fmt_euro(k_price)
				status_lbl.add_theme_color_override("font_color", COL_GOLD if GameState.can_pay(k_price) else COL_MUTED)
			var norm := _style_box(COL_CARD_SEL if is_sel else COL_CARD, COL_GOLD if is_sel else COL_BORDER_SUBTLE, 2 if is_sel else 1, 9, 10)
			var hov := _style_box(COL_CARD_SEL.lightened(0.06), COL_GOLD, 2 if is_sel else 1, 9, 10)
			card_btn.add_theme_stylebox_override("normal", norm)
			card_btn.add_theme_stylebox_override("hover", hov)
			card_btn.add_theme_stylebox_override("focus", hov)
			card_btn.add_theme_stylebox_override("pressed", norm)

	# Linke Waffen-Liste einmalig aufbauen
	for wid in WEAPON_ORDER:
		var it: Dictionary = Items.info(wid)
		var meta: Dictionary = WEAPON_META[wid]
		var card_btn := Button.new()
		card_btn.custom_minimum_size = Vector2(0, 58)
		card_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var row_hb := HBoxContainer.new()
		row_hb.set_anchors_preset(Control.PRESET_FULL_RECT)
		row_hb.offset_left = 10
		row_hb.offset_right = -10
		row_hb.offset_top = 6
		row_hb.offset_bottom = -6
		row_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_hb.add_theme_constant_override("separation", 8)
		card_btn.add_child(row_hb)

		var l_vb := VBoxContainer.new()
		l_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		l_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l_vb.add_theme_constant_override("separation", 1)
		row_hb.add_child(l_vb)

		var n_lbl := Label.new()
		n_lbl.text = str(it.get("name", wid))
		n_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		n_lbl.add_theme_font_size_override("font_size", 14)
		n_lbl.add_theme_color_override("font_color", COL_TEXT)
		n_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l_vb.add_child(n_lbl)

		var c_lbl := Label.new()
		c_lbl.text = "%s · %s" % [str(meta.get("cat", "")), str(meta.get("slot", ""))]
		c_lbl.add_theme_font_size_override("font_size", 11)
		c_lbl.add_theme_color_override("font_color", COL_MUTED)
		c_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l_vb.add_child(c_lbl)

		var s_lbl := Label.new()
		s_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		s_lbl.add_theme_font_size_override("font_size", 13)
		s_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_hb.add_child(s_lbl)

		card_btn.pressed.connect(func():
			Sfx.play_2d(frame, Sfx.click(), -8.0)
			show_weapon.call(wid))
		w_list_vb.add_child(card_btn)
		weapon_cards[wid] = {btn = card_btn, status = s_lbl}

	var rebuild_ammo := func():
		for ch in ammo_grid.get_children():
			ch.queue_free()
		for aid in AMMO_ORDER:
			var it: Dictionary = Items.info(aid)
			var meta: Dictionary = AMMO_META[aid]
			var price: int = int(it.get("price", 0))
			var bulk: int = int(meta.get("bulk", 5))
			var card := PanelContainer.new()
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			card.add_theme_stylebox_override("panel", _style_box(COL_CARD, COL_BORDER_SUBTLE, 1, 10, 12))
			ammo_grid.add_child(card)

			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 12)
			card.add_child(hb)

			var ic := _IconBox.new(aid)
			ic.custom_minimum_size = Vector2(44, 44)
			ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			hb.add_child(ic)

			var vb := VBoxContainer.new()
			vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			vb.add_theme_constant_override("separation", 3)
			hb.add_child(vb)

			var t_lbl := Label.new()
			t_lbl.text = str(it.get("name", aid))
			t_lbl.add_theme_font_size_override("font_size", 15)
			t_lbl.add_theme_color_override("font_color", COL_TEXT)
			vb.add_child(t_lbl)

			var fw_lbl := Label.new()
			fw_lbl.text = "Passend für: %s" % str(meta.get("for_weapon", ""))
			fw_lbl.add_theme_font_size_override("font_size", 12)
			fw_lbl.add_theme_color_override("font_color", COL_MUTED)
			vb.add_child(fw_lbl)

			var st_lbl := Label.new()
			var have := GameState.count(aid)
			st_lbl.text = "Im Inventar: %d Stk." % have
			st_lbl.add_theme_font_size_override("font_size", 13)
			st_lbl.add_theme_color_override("font_color", COL_GREEN if have > 0 else COL_GOLD)
			vb.add_child(st_lbl)

			var b_vb := VBoxContainer.new()
			b_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			b_vb.add_theme_constant_override("separation", 6)
			hb.add_child(b_vb)

			var a_qty := [1]
			var a_max := mini(99, maxi(1, int(GameState.money / maxi(1, price))))
			var qty_row := HBoxContainer.new()
			qty_row.alignment = BoxContainer.ALIGNMENT_CENTER
			qty_row.add_theme_constant_override("separation", 4)
			b_vb.add_child(qty_row)

			var m_btn := _styled_btn("-", COL_CARD, COL_TEXT, COL_BORDER_SUBTLE, 8, 4, 13)
			m_btn.custom_minimum_size.x = 32
			qty_row.add_child(m_btn)
			var q_lbl := Label.new()
			q_lbl.text = "1"
			q_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			q_lbl.custom_minimum_size.x = 30
			q_lbl.add_theme_font_size_override("font_size", 14)
			q_lbl.add_theme_color_override("font_color", COL_GOLD)
			qty_row.add_child(q_lbl)
			var p_btn := _styled_btn("+", COL_CARD, COL_TEXT, COL_BORDER_SUBTLE, 8, 4, 13)
			p_btn.custom_minimum_size.x = 32
			qty_row.add_child(p_btn)

			var b_buy := _styled_btn("Kaufen", COL_TEAL, COL_TEXT, COL_BORDER, 10, 6, 13)
			b_buy.custom_minimum_size.x = 148
			b_vb.add_child(b_buy)

			var upd_ammo := func():
				q_lbl.text = str(a_qty[0])
				var cost: int = price * int(a_qty[0])
				b_buy.text = "Kaufen (%dx = %s)" % [a_qty[0], _fmt_euro(cost)]
				b_buy.disabled = not GameState.can_pay(cost)
			m_btn.pressed.connect(func():
				Sfx.play_2d(frame, Sfx.click(), -8.0)
				a_qty[0] = maxi(1, a_qty[0] - 1)
				upd_ammo.call())
			p_btn.pressed.connect(func():
				Sfx.play_2d(frame, Sfx.click(), -8.0)
				a_qty[0] = mini(a_max, a_qty[0] + 1)
				upd_ammo.call())
			b_buy.pressed.connect(func():
				if _buy_many(game, aid, a_qty[0]):
					Sfx.play_2d(frame, Sfx.click(), -6.0)
				(refresh_box[0] as Callable).call_deferred())
			upd_ammo.call()

	var rebuild_gear := func():
		for ch in gear_grid.get_children():
			ch.queue_free()
		for gid in GEAR_ORDER:
			var it: Dictionary = Items.info(gid)
			var meta: Dictionary = GEAR_META[gid]
			var price: int = int(it.get("price", 0))
			var owned := GameState.has(gid)
			var card := PanelContainer.new()
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			card.add_theme_stylebox_override("panel", _style_box(COL_CARD, COL_BORDER_SUBTLE, 1, 10, 12))
			gear_grid.add_child(card)

			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 12)
			card.add_child(hb)

			var ic := _IconBox.new(gid)
			ic.custom_minimum_size = Vector2(46, 46)
			ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			hb.add_child(ic)

			var vb := VBoxContainer.new()
			vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			vb.add_theme_constant_override("separation", 4)
			hb.add_child(vb)

			var t_lbl := Label.new()
			t_lbl.text = str(it.get("name", gid))
			t_lbl.add_theme_font_size_override("font_size", 15)
			t_lbl.add_theme_color_override("font_color", COL_TEXT)
			vb.add_child(t_lbl)

			var d_lbl := Label.new()
			d_lbl.text = str(meta.get("desc", ""))
			d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			d_lbl.add_theme_font_size_override("font_size", 12)
			d_lbl.add_theme_color_override("font_color", COL_MUTED)
			vb.add_child(d_lbl)

			var btn := _styled_btn("✓ IM BESITZ" if owned else ("Kaufen (%s)" % _fmt_euro(price)), COL_TEAL, COL_GREEN if owned else COL_TEXT, COL_GOLD, 14, 8, 13)
			btn.custom_minimum_size = Vector2(148, 40)
			btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			btn.disabled = owned or not GameState.can_pay(price)
			btn.pressed.connect(func():
				if _buy_many(game, gid, 1):
					Sfx.play_2d(frame, Sfx.click(), -6.0)
					hud.toast("%s gekauft!" % str(it.get("name", gid)), 2.2)
				(refresh_box[0] as Callable).call_deferred())
			hb.add_child(btn)

	var select_tab := func(tkey: String):
		cur_tab[0] = tkey
		for k in pages:
			(pages[k] as Control).visible = (k == tkey)
		for k in tab_buttons:
			var tb: Button = tab_buttons[k]
			var active: bool = k == tkey
			var sb := _style_box(COL_TEAL if active else COL_CARD, COL_GOLD if active else COL_BORDER_SUBTLE, 2 if active else 1, 8, 8)
			sb.content_margin_left = 16
			sb.content_margin_right = 16
			tb.add_theme_stylebox_override("normal", sb)
			tb.add_theme_stylebox_override("hover", sb)
			tb.add_theme_stylebox_override("focus", sb)
			tb.add_theme_stylebox_override("pressed", sb)
			tb.add_theme_color_override("font_color", COL_GOLD if active else COL_TEXT)

	for tab_def in [["weapons", "Waffen"], ["ammo", "Munition"], ["gear", "Ausrüstung"]]:
		var tkey: String = str(tab_def[0])
		var tb := _styled_btn(str(tab_def[1]), COL_CARD, COL_TEXT, COL_BORDER_SUBTLE, 16, 8, 14)
		tb.pressed.connect(func():
			Sfx.play_2d(frame, Sfx.click(), -8.0)
			select_tab.call(tkey))
		tab_hb.add_child(tb)
		tab_buttons[tkey] = tb

	refresh_box[0] = func():
		money_lbl.text = _fmt_euro(GameState.money)
		show_weapon.call(selected_wid[0])
		rebuild_ammo.call()
		rebuild_gear.call()

	select_tab.call(cur_tab[0])
	(refresh_box[0] as Callable).call()
	show_weapon.call(selected_wid[0], true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


class _Turntable extends Node3D:
	func _process(delta: float) -> void:
		rotate_y(delta * 0.55)


class _IconBox extends Control:
	var item_id := ""

	func _init(id := "") -> void:
		item_id = id

	func set_item(id: String) -> void:
		if item_id != id:
			item_id = id
			queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.12, 0.13))
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.75, 0.63, 0.39, 0.35), false, 1.0)
		if not item_id.is_empty():
			ItemIcons.draw_icon(self, Rect2(Vector2(5, 5), size - Vector2(10, 10)), item_id)
