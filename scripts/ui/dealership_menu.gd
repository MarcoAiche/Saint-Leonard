class_name DealershipMenu
extends RefCounted
## Autohaus- & Garagen-Menü im modernen Dark-Slate-&-Gold-Stil (passend zur großen Karte M).
## Responsives PRESET_FULL_RECT-Layout: passt auf jede Fenstergröße (auch 1231x692 im Editor),
## zeigt alle 11 Fahrzeuge mit Kategorie-Filtern links und drehender Live-3D-Vorschau rechts.

const PREVIEW_LAYER := 1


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
	b.add_theme_color_override("font_disabled_color", Color(0.45, 0.48, 0.54))
	var n := _style_box(bg, bcol, 1, 7, py)
	n.content_margin_left = px
	n.content_margin_right = px
	var h := _style_box(bg.lightened(0.10), bcol.lightened(0.18), 1, 7, py)
	h.content_margin_left = px
	h.content_margin_right = px
	var d := _style_box(Color(0.08, 0.10, 0.13, 0.65), Color(1, 1, 1, 0.06), 1, 7, py)
	d.content_margin_left = px
	d.content_margin_right = px
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("focus", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_stylebox_override("disabled", d)
	return b


static func _matches_filter(spec: Dictionary, flt: String) -> bool:
	if flt == "all":
		return true
	var cat := str(spec.get("category", "")).to_lower()
	match flt:
		"offroad":
			return cat.contains("offroad")
		"sport":
			return cat.contains("sport")
		"normal":
			return not cat.contains("offroad") and not cat.contains("sport")
	return true


static func open(game: Node, mode := "dealer", spawn_pos := Vector3.INF, spawn_yaw := 0.0, initial_id := "", initial_filter := "all") -> void:
	var hud: Hud = game.hud
	Menus.close_all(hud)

	var gold := Color(0.95, 0.79, 0.31)
	var emerald := Color(0.10, 0.72, 0.46)
	var border_col := Color(0.16, 0.22, 0.30)
	var text_main := Color(0.90, 0.92, 0.96)
	var text_dim := Color(0.58, 0.65, 0.74)

	# Vollbild-Abdunkelung (verhindert jegliches Überlaufen über den Fensterrand!)
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.02, 0.03, 0.05, 0.78)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	hud.menu_root.add_child(backdrop)

	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", _style_box(Color(0.05, 0.07, 0.10, 0.98), Color(0.95, 0.79, 0.31, 0.45), 2, 14, 0))
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.offset_left = 44
	frame.offset_top = 28
	frame.offset_right = -44
	frame.offset_bottom = -28
	frame.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.add_child(frame)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 0)
	frame.add_child(root_vb)

	# 1. Kopfzeile
	var hdr := PanelContainer.new()
	hdr.add_theme_stylebox_override("panel", _style_box(Color(0.07, 0.095, 0.14, 0.98), border_col, 1, 12, 12))
	root_vb.add_child(hdr)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	hdr.add_child(head)

	var title_vb := VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.add_theme_constant_override("separation", 1)
	head.add_child(title_vb)
	var title_lbl := Label.new()
	title_lbl.text = "AUTOHAUS VILLACH — FAHRZEUGKATALOG" if mode == "dealer" else "MEINE GARAGE — FAHRZEUG WÄHLEN"
	title_lbl.add_theme_font_size_override("font_size", 20)
	title_lbl.add_theme_color_override("font_color", gold)
	title_vb.add_child(title_lbl)
	var sub_lbl := Label.new()
	sub_lbl.text = "11 Fahrzeuge verfügbar · Gekaufte Autos bleiben dauerhaft in deiner Garage" if mode == "dealer" else ("Du besitzt %d Fahrzeug(e) · Kostenlos wechseln & direkt hier bereitstellen" % GameState.owned_vehicles.size())
	sub_lbl.add_theme_font_size_override("font_size", 12)
	sub_lbl.add_theme_color_override("font_color", text_dim)
	title_vb.add_child(sub_lbl)

	var money_badge := PanelContainer.new()
	money_badge.add_theme_stylebox_override("panel", _style_box(Color(0.06, 0.16, 0.11, 0.95), Color(0.15, 0.55, 0.35), 1, 8, 8))
	head.add_child(money_badge)
	var money_lbl := Label.new()
	money_lbl.text = "Kontostand: $%d" % GameState.money
	money_lbl.add_theme_font_size_override("font_size", 16)
	money_lbl.add_theme_color_override("font_color", Color(0.45, 0.96, 0.68))
	money_badge.add_child(money_lbl)

	var close_btn := _styled_btn("Schließen [Esc]", gold, Color(0.08, 0.06, 0.02), gold, 16, 8, 14)
	close_btn.pressed.connect(func(): Menus.close_all(hud))
	head.add_child(close_btn)

	# 2. Hauptbereich (Links: Filter + Liste aller Autos | Rechts: 3D-Drehteller + Specs + Kaufen)
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 0)
	root_vb.add_child(split)

	# Linke Spalte
	var left_panel := PanelContainer.new()
	left_panel.custom_minimum_size = Vector2(360, 0)
	left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel.add_theme_stylebox_override("panel", _style_box(Color(0.055, 0.075, 0.105, 0.98), border_col, 1, 0, 10))
	split.add_child(left_panel)

	var left_vb := VBoxContainer.new()
	left_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_vb.add_theme_constant_override("separation", 8)
	left_panel.add_child(left_vb)

	var filter_hb := HBoxContainer.new()
	filter_hb.add_theme_constant_override("separation", 5)
	left_vb.add_child(filter_hb)

	var list_scroll := ScrollContainer.new()
	list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_vb.add_child(list_scroll)

	var list_box := VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.add_theme_constant_override("separation", 6)
	list_scroll.add_child(list_box)

	# Rechte Spalte (Showroom)
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", _style_box(Color(0.045, 0.06, 0.085, 0.98), border_col, 1, 0, 14))
	split.add_child(right_panel)

	var right_vb := VBoxContainer.new()
	right_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vb.add_theme_constant_override("separation", 8)
	right_panel.add_child(right_vb)

	# 3D-Vorschau (passt sich automatisch der Fensterhöhe an!)
	var vp_frame := PanelContainer.new()
	vp_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vp_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vp_frame.custom_minimum_size = Vector2(320, 180)
	vp_frame.add_theme_stylebox_override("panel", _style_box(Color(0.08, 0.10, 0.14, 1.0), Color(0.24, 0.32, 0.44), 1, 10, 2))
	right_vb.add_child(vp_frame)

	var vpc := SubViewportContainer.new()
	vpc.stretch = true
	vpc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vpc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vp_frame.add_child(vpc)

	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.size = Vector2i(640, 300)
	vp.msaa_3d = Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vpc.add_child(vp)

	var stage := _build_preview_stage(vp)

	# Info-Karte unter der 3D-Vorschau
	var info_card := PanelContainer.new()
	info_card.add_theme_stylebox_override("panel", _style_box(Color(0.07, 0.095, 0.135, 0.98), border_col, 1, 10, 12))
	right_vb.add_child(info_card)

	var info_vb := VBoxContainer.new()
	info_vb.add_theme_constant_override("separation", 6)
	info_card.add_child(info_vb)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 10)
	info_vb.add_child(title_row)

	var name_lbl := Label.new()
	name_lbl.add_theme_font_size_override("font_size", 22)
	name_lbl.add_theme_color_override("font_color", Color.WHITE)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(name_lbl)

	var price_lbl := Label.new()
	price_lbl.add_theme_font_size_override("font_size", 18)
	price_lbl.add_theme_color_override("font_color", gold)
	title_row.add_child(price_lbl)

	var desc_lbl := Label.new()
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.add_theme_font_size_override("font_size", 13)
	desc_lbl.add_theme_color_override("font_color", text_dim)
	info_vb.add_child(desc_lbl)

	var stats_box := VBoxContainer.new()
	stats_box.add_theme_constant_override("separation", 4)
	info_vb.add_child(stats_box)

	var bottom_row := HBoxContainer.new()
	bottom_row.add_theme_constant_override("separation", 12)
	info_vb.add_child(bottom_row)

	var meta_lbl := Label.new()
	meta_lbl.add_theme_font_size_override("font_size", 13)
	meta_lbl.add_theme_color_override("font_color", text_main)
	meta_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom_row.add_child(meta_lbl)

	var action_btn := _styled_btn("Kaufen", emerald, Color(0.03, 0.10, 0.05), emerald.lightened(0.2), 22, 10, 16)
	action_btn.custom_minimum_size = Vector2(240, 42)
	bottom_row.add_child(action_btn)

	# Daten & Auswahl-Logik
	var all_ids: Array = VehicleCatalog.buyable_ids() if mode == "dealer" else GameState.owned_vehicles.duplicate()
	if all_ids.is_empty():
		all_ids = ["l200"]
	var cur_filter := [initial_filter]
	var selected := [initial_id if (initial_id != "" and initial_id in all_ids) else (GameState.active_vehicle() if GameState.active_vehicle() in all_ids else str(all_ids[0]))]
	var row_buttons := {}
	var filter_buttons := {}

	var show_vehicle: Callable
	show_vehicle = func(vid: String):
		selected[0] = vid
		var spec := VehicleCatalog.get_spec(vid)
		var owned := GameState.owns_vehicle(vid)
		var active := GameState.active_vehicle() == vid
		var price := int(spec.get("price", 0))
		name_lbl.text = "%s   ·   %s" % [str(spec.name), str(spec.category)]
		price_lbl.text = "★ AKTIV" if active else ("✓ IN GARAGE" if owned else ("$%d" % price))
		price_lbl.add_theme_color_override("font_color", emerald if (active or owned) else gold)
		desc_lbl.text = str(spec.get("desc", ""))

		# 3D-Modell auf dem Drehteller tauschen
		var holder: Node3D = stage.holder
		for ch in holder.get_children():
			ch.queue_free()
		var preview_model := VehicleCatalog.make_showcase_model(vid, PREVIEW_LAYER, false)
		holder.add_child(preview_model)
		var vlen := maxf(float(spec.get("length", 4.8)), 2.8)
		var vh := float(spec.get("height", 1.45))
		var cam: Camera3D = stage.cam
		cam.position = Vector3(vlen * 0.78, vh * 0.65 + vlen * 0.24, vlen * 0.96)
		cam.look_at(Vector3(0, vh * 0.42, 0), Vector3.UP)

		for ch in stats_box.get_children():
			ch.queue_free()
		var top_spd := float(spec.get("top_speed", 135.0))
		var offroad := float(spec.get("offroad_base", 1.0))
		var armor_score := clampf((1.5 - float(spec.get("damage_mult", 1.0))) / 1.3, 0.1, 1.0)
		_stat_bar(stats_box, "Tempo", "%d km/h" % int(top_spd), clampf(top_spd / 275.0, 0.1, 1.0), Color(0.92, 0.32, 0.24), text_main, text_dim)
		_stat_bar(stats_box, "Gelände", "%d %%" % int(clampf(offroad / 1.45, 0.1, 1.0) * 100.0), clampf(offroad / 1.45, 0.1, 1.0), emerald, text_main, text_dim)
		_stat_bar(stats_box, "Robustheit", "%d %%" % int(armor_score * 100.0), armor_score, Color(0.28, 0.56, 0.92), text_main, text_dim)

		var seats_n: int = (spec.get("seats", {}) as Dictionary).size()
		var cargo_n: int = (spec.get("cargo_slots", []) as Array).size()
		var hitch_txt := "Ja" if bool(spec.get("has_hitch", false)) else "Nein"
		var cargo_txt := "%d Plätze%s" % [cargo_n, " (geschlossen)" if bool(spec.get("enclosed_cargo", false)) else ""] if cargo_n > 0 else "Keiner"
		meta_lbl.text = "Sitze: %d   ·   Laderaum: %s   ·   Kupplung: %s" % [seats_n, cargo_txt, hitch_txt]

		for conn in action_btn.pressed.get_connections():
			action_btn.pressed.disconnect(conn.callable)
		if not owned:
			action_btn.text = "Kaufen ($%d)" % price
			action_btn.disabled = not GameState.can_pay(price)
			action_btn.pressed.connect(func():
				Sfx.play_2d(frame, Sfx.click(), -4.0)
				var err := GameState.buy_vehicle(vid)
				if not err.is_empty():
					hud.toast(err)
					return
				game.switch_active_vehicle(vid, spawn_pos, spawn_yaw, true)
				hud.toast("%s gekauft und vor dem Autohaus bereitgestellt!" % str(spec.name), 3.0)
				open(game, mode, spawn_pos, spawn_yaw, vid, cur_filter[0]))
		elif not active:
			action_btn.text = "Auswählen & bereitstellen"
			action_btn.disabled = false
			action_btn.pressed.connect(func():
				Sfx.play_2d(frame, Sfx.click(), -4.0)
				game.switch_active_vehicle(vid, spawn_pos, spawn_yaw, false)
				hud.toast("%s steht bereit!" % str(spec.name), 2.5)
				Menus.close_all(hud))
		else:
			action_btn.text = "Aktiv — Hierher holen"
			action_btn.disabled = false
			action_btn.pressed.connect(func():
				Sfx.play_2d(frame, Sfx.click(), -4.0)
				game.switch_active_vehicle(vid, spawn_pos, spawn_yaw, false)
				hud.toast("%s steht vor dir!" % str(spec.name), 2.0)
				Menus.close_all(hud))

		for k in row_buttons:
			var card_btn: Button = row_buttons[k]
			var is_sel: bool = str(k) == vid
			var sb_cur := _style_box(Color(0.14, 0.20, 0.30, 0.98) if is_sel else Color(0.08, 0.11, 0.16, 0.95), gold if is_sel else border_col, 2 if is_sel else 1, 8, 8)
			card_btn.add_theme_stylebox_override("normal", sb_cur)

	var rebuild_list: Callable
	rebuild_list = func(flt: String):
		cur_filter[0] = flt
		for fk in filter_buttons:
			var fb: Button = filter_buttons[fk]
			var f_sel: bool = str(fk) == flt
			fb.add_theme_stylebox_override("normal", _style_box(Color(0.18, 0.24, 0.34) if f_sel else Color(0.08, 0.11, 0.16), gold if f_sel else border_col, 1, 6, 6))
		for ch in list_box.get_children():
			ch.queue_free()
		row_buttons.clear()
		var first_visible := ""
		for vid_raw in all_ids:
			var vid := str(vid_raw)
			var spec := VehicleCatalog.get_spec(vid)
			if not _matches_filter(spec, flt):
				continue
			if first_visible == "":
				first_visible = vid
			var owned := GameState.owns_vehicle(vid)
			var active := GameState.active_vehicle() == vid
			var price := int(spec.get("price", 0))
			var tag := "★ AKTIV" if active else ("✓ BESITZT" if owned else ("$%d" % price))
			var b := Button.new()
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.custom_minimum_size = Vector2(0, 48)
			b.add_theme_font_size_override("font_size", 14)
			b.add_theme_color_override("font_color", text_main)
			b.add_theme_color_override("font_hover_color", Color.WHITE)
			b.text = "%s   [%s]\n%s · %d km/h" % [str(spec.name), tag, str(spec.category), int(spec.get("top_speed", 135))]
			var hover_sb := _style_box(Color(0.13, 0.18, 0.26, 0.98), gold.darkened(0.2), 1, 8, 8)
			b.add_theme_stylebox_override("hover", hover_sb)
			b.add_theme_stylebox_override("pressed", hover_sb)
			b.add_theme_stylebox_override("focus", hover_sb)
			b.pressed.connect(func():
				Sfx.play_2d(frame, Sfx.click(), -8.0)
				show_vehicle.call(vid))
			list_box.add_child(b)
			row_buttons[vid] = b
		if not row_buttons.has(selected[0]) and first_visible != "":
			selected[0] = first_visible
		if row_buttons.has(selected[0]):
			show_vehicle.call(selected[0])

	for tab in [["all", "Alle (%d)" % all_ids.size()], ["offroad", "Offroad"], ["sport", "Sport"], ["normal", "Normal"]]:
		var tkey: String = tab[0]
		var tb := _styled_btn(tab[1], Color(0.08, 0.11, 0.16), text_main, border_col, 10, 6, 12)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.pressed.connect(func(): rebuild_list.call(tkey))
		filter_hb.add_child(tb)
		filter_buttons[tkey] = tb

	rebuild_list.call(cur_filter[0])
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


static func _build_preview_stage(vp: SubViewport) -> Dictionary:
	var root := Node3D.new()
	vp.add_child(root)

	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.09, 0.12, 0.17)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.86, 0.90, 0.96)
	env.ambient_light_energy = 0.85
	we.environment = env
	root.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 35, 0)
	sun.light_energy = 1.5
	root.add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-22, -135, 0)
	fill.light_energy = 0.65
	fill.light_color = Color(0.78, 0.88, 1.0)
	root.add_child(fill)

	var pad := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 3.3
	cyl.bottom_radius = 3.5
	cyl.height = 0.14
	cyl.radial_segments = 36
	pad.mesh = cyl
	pad.position = Vector3(0, -0.07, 0)
	pad.material_override = Toon.solid(Color(0.18, 0.22, 0.28), false)
	root.add_child(pad)

	var ring := MeshInstance3D.new()
	var rcyl := CylinderMesh.new()
	rcyl.top_radius = 3.38
	rcyl.bottom_radius = 3.44
	rcyl.height = 0.11
	rcyl.radial_segments = 36
	ring.mesh = rcyl
	ring.position = Vector3(0, -0.08, 0)
	ring.material_override = Toon.solid(Color(0.95, 0.79, 0.31), false)
	root.add_child(ring)

	var holder := _TurntableNode.new()
	root.add_child(holder)

	var cam := Camera3D.new()
	cam.fov = 36.0
	cam.position = Vector3(3.8, 2.3, 4.6)
	root.add_child(cam)
	cam.look_at(Vector3(0, 0.65, 0), Vector3.UP)
	return {root = root, holder = holder, cam = cam}


static func _stat_bar(parent: VBoxContainer, label_txt: String, value_txt: String, ratio: float, col: Color, fg: Color, dim: Color) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	var l := Label.new()
	l.text = label_txt
	l.custom_minimum_size.x = 92
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", dim)
	row.add_child(l)
	var pb := ProgressBar.new()
	pb.min_value = 0.0
	pb.max_value = 100.0
	pb.value = clampf(ratio, 0.0, 1.0) * 100.0
	pb.show_percentage = false
	pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pb.custom_minimum_size.y = 12
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.12, 0.16, 0.22)
	bg.set_corner_radius_all(4)
	var fill := StyleBoxFlat.new()
	fill.bg_color = col
	fill.set_corner_radius_all(4)
	pb.add_theme_stylebox_override("background", bg)
	pb.add_theme_stylebox_override("fill", fill)
	row.add_child(pb)
	var v := Label.new()
	v.text = value_txt
	v.custom_minimum_size.x = 76
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_theme_font_size_override("font_size", 13)
	v.add_theme_color_override("font_color", fg)
	row.add_child(v)


class _TurntableNode extends Node3D:
	func _process(delta: float) -> void:
		rotate_y(delta * 0.55)
