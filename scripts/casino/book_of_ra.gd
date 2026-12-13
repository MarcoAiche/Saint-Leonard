class_name BookOfRa
extends RefCounted
## Book of Ra Classic (5x3, 9 Paylines, Free Spins + Expanding Symbol, Card Gamble, Big Win Celebration).

const ASSET_DIR := "res://assets/ui/book_of_ra/"

const C_BG_LOWEST := Color("#0E0B06")
const C_BG_LOW := Color("#18130B")
const C_BG_CARD := Color("#201A10")
const C_BG_HIGH := Color("#2B2316")
const C_BG_BRIGHT := Color("#3E3830")
const C_GOLD := Color("#F5D061")
const C_GOLD_DIM := Color("#C9972C")
const C_GOLD_DARK := Color("#493200")
const C_PARCHMENT := Color("#F3E3BD")
const C_ON_PARCHMENT := Color("#271900")
const C_EMERALD := Color("#1E6F32")
const C_RUBY := Color("#5A1D1D")
const C_RUBY_BRIGHT := Color("#9E1B1B")
const C_TEXT := Color("#EBE1D5")
const C_TEXT_DIM := Color("#D3C5B0")
const C_OUTLINE := Color("#5A492E")

const BET_STEPS := [1, 2, 5, 10, 20, 50, 100]
const SIDE_ORDER := [4, 2, 8, 6, 1, 7, 9, 3, 5]
const EXPAND_CANDIDATES := ["EXPLORER", "PHARAOH", "STATUE", "SCARAB"]

const REEL_WEIGHTS := [
	"TEN", "TEN", "TEN", "TEN", "J", "J", "J", "J", "Q", "Q", "Q", "Q",
	"K", "K", "K", "A", "A", "A", "SCARAB", "SCARAB", "STATUE", "STATUE",
	"PHARAOH", "PHARAOH", "EXPLORER", "BOOK", "BOOK",
]

const PAYLINES := [
	{id = 1, rows = [1, 1, 1, 1, 1], stroke = Color("#E53935"), badge = Color("#9E1B1B"), fg = Color.WHITE},
	{id = 2, rows = [0, 0, 0, 0, 0], stroke = Color("#1E88E5"), badge = Color("#295FA2"), fg = Color.WHITE},
	{id = 3, rows = [2, 2, 2, 2, 2], stroke = Color("#43A047"), badge = Color("#1B6E2D"), fg = Color.WHITE},
	{id = 4, rows = [0, 1, 2, 1, 0], stroke = Color("#FDD835"), badge = Color("#F5D061"), fg = Color("#271900")},
	{id = 5, rows = [2, 1, 0, 1, 2], stroke = Color("#8E24AA"), badge = Color("#7B5800"), fg = Color.WHITE},
	{id = 6, rows = [0, 0, 1, 2, 2], stroke = Color("#FB8C00"), badge = Color("#5A461E"), fg = Color("#D1B482")},
	{id = 7, rows = [2, 2, 1, 0, 0], stroke = Color("#00ACC1"), badge = Color("#A7C8FF"), fg = Color("#003060")},
	{id = 8, rows = [1, 0, 1, 2, 1], stroke = Color("#D81B60"), badge = Color("#9E1B1B"), fg = Color.WHITE},
	{id = 9, rows = [1, 2, 1, 0, 1], stroke = Color("#F5D061"), badge = Color("#F5D061"), fg = Color("#271900")},
]

const SYMBOLS := {
	BOOK = {id = "BOOK", name = "Book of Ra (Wild/Scatter)", tex = "book.png", payouts = {3: 2, 4: 20, 5: 200}, scatter = true},
	EXPLORER = {id = "EXPLORER", name = "Explorer", tex = "explorer.png", payouts = {2: 10, 3: 100, 4: 1000, 5: 5000}, scatter = false},
	PHARAOH = {id = "PHARAOH", name = "Pharaoh Mask", tex = "pharaoh.png", payouts = {2: 5, 3: 40, 4: 400, 5: 2000}, scatter = false},
	STATUE = {id = "STATUE", name = "Winged Isis", tex = "statue.png", payouts = {2: 5, 3: 30, 4: 100, 5: 750}, scatter = false},
	SCARAB = {id = "SCARAB", name = "Sacred Scarab", tex = "scarab.png", payouts = {2: 5, 3: 30, 4: 100, 5: 750}, scatter = false},
	A = {id = "A", name = "Ace", glyph = "A", color = Color("#9E1B1B"), payouts = {3: 5, 4: 40, 5: 150}, scatter = false},
	K = {id = "K", name = "King", glyph = "K", color = Color("#1F5AA6"), payouts = {3: 5, 4: 40, 5: 150}, scatter = false},
	Q = {id = "Q", name = "Queen", glyph = "Q", color = Color("#1B6E2D"), payouts = {3: 5, 4: 25, 5: 100}, scatter = false},
	J = {id = "J", name = "Jack", glyph = "J", color = Color("#7B5800"), payouts = {3: 5, 4: 25, 5: 100}, scatter = false},
	TEN = {id = "TEN", name = "Ten", glyph = "10", color = Color("#271900"), payouts = {3: 5, 4: 25, 5: 100}, scatter = false},
}

static var _serif_font: Font = null
static var _tex_cache: Dictionary = {}


static func _get_serif() -> Font:
	if _serif_font != null:
		return _serif_font
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["Cinzel", "Times New Roman", "Georgia", "Serif"])
	_serif_font = sf
	return _serif_font


static func _get_tex(filename: String) -> Texture2D:
	if filename.is_empty():
		return null
	if _tex_cache.has(filename):
		return _tex_cache[filename]
	var path := ASSET_DIR + filename
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_tex_cache[filename] = tex
	return tex


class SymbolArt extends Control:
	var sym_id := "BOOK"

	func _init(sid: String = "BOOK") -> void:
		sym_id = sid
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var s := size
		var c := s * 0.5
		var sym: Dictionary = SYMBOLS.get(sym_id, SYMBOLS.TEN)
		var tex_name: String = str(sym.get("tex", ""))
		var tex := BookOfRa._get_tex(tex_name)
		if tex != null:
			var pad := 4.0
			var box_size := Vector2(maxf(8.0, s.x - pad * 2.0), maxf(8.0, s.y - pad * 2.0))
			var ts := tex.get_size()
			var sc := minf(box_size.x / maxf(1.0, ts.x), box_size.y / maxf(1.0, ts.y))
			var draw_sz := ts * sc
			draw_texture_rect(tex, Rect2(c - draw_sz * 0.5, draw_sz), false)
			return

		var r := minf(s.x, s.y) * 0.36
		match sym_id:
			"BOOK":
				var w := r * 1.45
				var h := r * 1.18
				draw_rect(Rect2(c.x - w * 0.5, c.y - h * 0.5, w, h), Color("#7B4B00"))
				draw_rect(Rect2(c.x - w * 0.5 + 3, c.y - h * 0.5 + 3, w - 6, h - 6), C_GOLD_DIM)
				draw_rect(Rect2(c.x - w * 0.5 + 7, c.y - h * 0.5 + 7, w - 14, h - 14), C_RUBY_BRIGHT)
				draw_circle(c, r * 0.32, C_GOLD)
				draw_circle(c, r * 0.16, C_GOLD_DARK)
			"EXPLORER":
				draw_circle(c + Vector2(0, r * 0.18), r * 0.48, Color("#D8A878"))
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(-r * 0.78, -r * 0.10),
					c + Vector2(r * 0.78, -r * 0.10),
					c + Vector2(r * 0.45, -r * 0.55),
					c + Vector2(-r * 0.45, -r * 0.55),
				]), Color("#6B4423"))
				draw_line(c + Vector2(-r * 0.85, -r * 0.08), c + Vector2(r * 0.85, -r * 0.08), C_GOLD_DARK, 4.0)
				draw_rect(Rect2(c.x - r * 0.42, c.y - r * 0.20, r * 0.84, r * 0.10), C_GOLD)
			"PHARAOH":
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(-r * 0.72, r * 0.68),
					c + Vector2(r * 0.72, r * 0.68),
					c + Vector2(r * 0.55, -r * 0.58),
					c + Vector2(0, -r * 0.80),
					c + Vector2(-r * 0.55, -r * 0.58),
				]), C_GOLD_DIM)
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(-r * 0.36, r * 0.48),
					c + Vector2(r * 0.36, r * 0.48),
					c + Vector2(r * 0.32, -r * 0.30),
					c + Vector2(-r * 0.32, -r * 0.30),
				]), C_GOLD)
				for i in 3:
					var y := c.y - r * 0.45 + i * r * 0.28
					draw_line(c + Vector2(-r * 0.58, y), c + Vector2(-r * 0.36, y), Color("#1E4E8C"), 3.0)
					draw_line(c + Vector2(r * 0.36, y), c + Vector2(r * 0.58, y), Color("#1E4E8C"), 3.0)
			"STATUE":
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(0, -r * 0.10),
					c + Vector2(-r * 0.92, -r * 0.42),
					c + Vector2(-r * 0.70, r * 0.15),
				]), C_GOLD)
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(0, -r * 0.10),
					c + Vector2(r * 0.92, -r * 0.42),
					c + Vector2(r * 0.70, r * 0.15),
				]), C_GOLD)
				draw_rect(Rect2(c.x - r * 0.18, c.y - r * 0.52, r * 0.36, r * 1.15), C_GOLD_DIM)
				draw_circle(c + Vector2(0, -r * 0.62), r * 0.20, C_GOLD)
			"SCARAB":
				draw_circle(c, r * 0.56, Color("#1E6B7B"))
				draw_circle(c, r * 0.46, Color("#248EA6"))
				draw_line(c + Vector2(0, -r * 0.48), c + Vector2(0, r * 0.52), C_GOLD, 2.5)
				draw_arc(c, r * 0.58, 0.0, TAU, 24, C_GOLD, 2.5)
			_:
				var f: Font = BookOfRa._get_serif()
				var txt: String = str(sym.get("glyph", "?"))
				var fs := int(clampf(minf(s.x, s.y) * 0.48, 22.0, 48.0))
				var col: Color = sym.get("color", C_ON_PARCHMENT)
				var ts := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
				draw_string(f, Vector2(c.x - ts.x * 0.5, c.y + ts.y * 0.28), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


class PaylineOverlay extends Control:
	var winning_lines: Array = []
	var all_lines := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var list: Array = PAYLINES if all_lines else winning_lines
		if list.is_empty():
			return
		var w := size.x
		var h := size.y
		for entry in list:
			var line_id := int(entry.id) if entry is Dictionary and entry.has("id") else int(entry.line_id)
			var line: Dictionary = PAYLINES[line_id - 1]
			var pts := PackedVector2Array()
			for col_i in 5:
				var row_i: int = line.rows[col_i]
				pts.append(Vector2(w * (0.10 + col_i * 0.20), h * (0.167 + row_i * 0.333)))
			draw_polyline(pts, Color(line.stroke, 0.88), 5.0, true)


class CoinRain extends Control:
	var coins: Array = []
	var active := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func start() -> void:
		active = true
		coins.clear()
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		for i in 24:
			coins.append({
				x = rng.randf(),
				y = rng.randf_range(-0.9, 0.2),
				vy = rng.randf_range(0.32, 0.62),
				r = rng.randf_range(10.0, 15.0),
			})
		queue_redraw()

	func _process(delta: float) -> void:
		if not active or not visible:
			return
		for c in coins:
			c.y += float(c.vy) * delta
			if c.y > 1.08:
				c.y = -0.08
		queue_redraw()

	func _draw() -> void:
		if not active:
			return
		var f: Font = ThemeDB.fallback_font
		for c in coins:
			var p := Vector2(float(c.x) * size.x, float(c.y) * size.y)
			var rad := float(c.r)
			draw_circle(p, rad, C_GOLD)
			draw_arc(p, rad, 0.0, TAU, 16, C_GOLD_DARK, 2.0)
			draw_string(f, p + Vector2(-rad * 0.45, rad * 0.32), "RA", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, C_ON_PARCHMENT)


static func _box(bg: Color, border: Color, bw := 1, rad := 8, pad := 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(rad)
	sb.set_content_margin_all(pad)
	return sb


static func _btn(text: String, bg: Color, fg: Color, border: Color, bw := 1, rad := 6, pad_x := 14, pad_y := 8) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	var n := _box(bg, border, bw, rad, pad_y)
	n.content_margin_left = pad_x
	n.content_margin_right = pad_x
	var h := _box(bg.lightened(0.10), C_GOLD, bw, rad, pad_y)
	h.content_margin_left = pad_x
	h.content_margin_right = pad_x
	var p := _box(bg.darkened(0.12), C_GOLD, bw, rad, pad_y)
	p.content_margin_left = pad_x
	p.content_margin_right = pad_x
	var d := _box(bg.darkened(0.35), border.darkened(0.3), bw, rad, pad_y)
	d.content_margin_left = pad_x
	d.content_margin_right = pad_x
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("disabled", d)
	b.add_theme_color_override("font_color", fg)
	b.add_theme_color_override("font_hover_color", fg)
	b.add_theme_color_override("font_disabled_color", fg.darkened(0.45))
	return b


static func _meter_card(parent: Control, title_txt: String, init_val: String, val_col: Color, border_col := C_GOLD_DIM) -> Label:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(148, 52)
	card.add_theme_stylebox_override("panel", _box(C_BG_CARD, border_col, 1, 8, 8))
	parent.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 1)
	card.add_child(vb)
	var cap := Label.new()
	cap.text = title_txt
	cap.add_theme_font_size_override("font_size", 10)
	cap.add_theme_color_override("font_color", C_TEXT_DIM)
	vb.add_child(cap)
	var val := Label.new()
	val.text = init_val
	val.add_theme_font_size_override("font_size", 20)
	val.add_theme_color_override("font_color", val_col)
	vb.add_child(val)
	return val


static func _fmt(n: int) -> String:
	var s := str(abs(n))
	var out := ""
	for i in s.length():
		if i > 0 and (s.length() - i) % 3 == 0:
			out += ","
		out += s[i]
	return ("-" + out) if n < 0 else out


static func open(casino: Node) -> void:
	var game: Node = casino.game
	var hud: Hud = game.hud
	Menus.close_all(hud)
	var rng := RandomNumberGenerator.new()
	rng.randomize()

	var state := {
		lines = 9,
		bet_idx = 3,
		last_win = 0,
		bonus_win = 0,
		spinning = false,
		autoplay = false,
		sound = true,
		free_spins = 0,
		total_free = 0,
		expanding = "",
		expanded_reels = [],
		winning_lines = [],
		win_cells = {},
		board = [
			["EXPLORER", "Q", "Q"],
			["A", "J", "TEN"],
			["J", "SCARAB", "Q"],
			["K", "K", "PHARAOH"],
			["Q", "BOOK", "PHARAOH"],
		],
	}

	var backdrop := ColorRect.new()
	backdrop.color = C_BG_LOWEST
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	hud.menu_root.add_child(backdrop)

	var bg_tex := _get_tex("bg.png")
	if bg_tex != null:
		var bg_rect := TextureRect.new()
		bg_rect.texture = bg_tex
		bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg_rect.modulate = Color(1, 1, 1, 0.35)
		bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		backdrop.add_child(bg_rect)

	var win_panel := PanelContainer.new()
	win_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	win_panel.add_theme_stylebox_override("panel", _box(Color(0, 0, 0, 0), C_GOLD_DIM, 0, 0, 0))
	backdrop.add_child(win_panel)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	var root_vb := VBoxContainer.new()
	root_vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_vb.add_theme_constant_override("separation", 10)
	win_panel.add_child(root_vb)

	# --- TOP MARQUEE HEADER ---
	var head_m := MarginContainer.new()
	head_m.add_theme_constant_override("margin_left", 72)
	head_m.add_theme_constant_override("margin_right", 72)
	head_m.add_theme_constant_override("margin_top", 16)
	root_vb.add_child(head_m)
	var head_hb := HBoxContainer.new()
	head_hb.add_theme_constant_override("separation", 12)
	head_m.add_child(head_hb)

	var left_badge := PanelContainer.new()
	left_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	left_badge.add_theme_stylebox_override("panel", _box(C_BG_CARD, C_OUTLINE, 1, 6, 8))
	head_hb.add_child(left_badge)
	var left_badge_lbl := Label.new()
	left_badge_lbl.text = "🏛  9 LINES • CLASSIC"
	left_badge_lbl.add_theme_font_size_override("font_size", 11)
	left_badge_lbl.add_theme_color_override("font_color", C_TEXT_DIM)
	left_badge.add_child(left_badge_lbl)

	var spacer_l := Control.new()
	spacer_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_hb.add_child(spacer_l)

	var marquee := PanelContainer.new()
	marquee.add_theme_stylebox_override("panel", _box(C_BG_LOW, C_GOLD_DIM, 2, 10, 10))
	head_hb.add_child(marquee)
	var marq_lbl := Label.new()
	marq_lbl.text = "  »  BOOK OF RA  «  "
	marq_lbl.add_theme_font_override("font", _get_serif())
	marq_lbl.add_theme_font_size_override("font_size", 32)
	marq_lbl.add_theme_color_override("font_color", C_GOLD)
	marquee.add_child(marq_lbl)

	var spacer_r := Control.new()
	spacer_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_hb.add_child(spacer_r)

	var exp_badge := PanelContainer.new()
	exp_badge.visible = false
	exp_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	exp_badge.add_theme_stylebox_override("panel", _box(C_BG_CARD, C_GOLD, 2, 6, 6))
	head_hb.add_child(exp_badge)
	var exp_hb := HBoxContainer.new()
	exp_hb.add_theme_constant_override("separation", 6)
	exp_badge.add_child(exp_hb)
	var exp_art := SymbolArt.new("EXPLORER")
	exp_art.custom_minimum_size = Vector2(28, 28)
	exp_hb.add_child(exp_art)
	var exp_lbl := Label.new()
	exp_lbl.text = "EXPANDING:\nEXPLORER"
	exp_lbl.add_theme_font_size_override("font_size", 11)
	exp_lbl.add_theme_color_override("font_color", C_GOLD)
	exp_hb.add_child(exp_lbl)

	var snd_btn := _btn("🔊", C_BG_HIGH, C_GOLD, C_OUTLINE, 1, 6, 10, 8)
	snd_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head_hb.add_child(snd_btn)
	var close_btn := _btn("✕", C_BG_HIGH, C_TEXT, C_OUTLINE, 1, 6, 10, 8)
	close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_btn.pressed.connect(func(): Menus.close_all(hud))
	head_hb.add_child(close_btn)

	var top_sp := Control.new()
	top_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vb.add_child(top_sp)

	# --- CENTER STAGE: PAYLINES + 5x3 REEL CABINET ---
	var stage_m := MarginContainer.new()
	stage_m.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	root_vb.add_child(stage_m)
	var stage_vb := VBoxContainer.new()
	stage_vb.add_theme_constant_override("separation", 12)
	stage_m.add_child(stage_vb)

	var stage_hb := HBoxContainer.new()
	stage_hb.add_theme_constant_override("separation", 12)
	stage_vb.add_child(stage_hb)

	var left_badges := VBoxContainer.new()
	left_badges.alignment = BoxContainer.ALIGNMENT_CENTER
	left_badges.add_theme_constant_override("separation", 8)
	stage_hb.add_child(left_badges)

	var cabinet := PanelContainer.new()
	cabinet.add_theme_stylebox_override("panel", _box(C_GOLD_DIM, C_GOLD, 2, 12, 5))
	stage_hb.add_child(cabinet)

	var inner_cab := PanelContainer.new()
	inner_cab.add_theme_stylebox_override("panel", _box(C_BG_LOWEST, C_GOLD_DARK, 1, 8, 8))
	cabinet.add_child(inner_cab)

	var grid_wrap := Control.new()
	grid_wrap.custom_minimum_size = Vector2(960, 405)
	inner_cab.add_child(grid_wrap)

	var reels_hb := HBoxContainer.new()
	reels_hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	reels_hb.add_theme_constant_override("separation", 10)
	grid_wrap.add_child(reels_hb)

	var payline_overlay := PaylineOverlay.new()
	payline_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	grid_wrap.add_child(payline_overlay)

	var right_badges := VBoxContainer.new()
	right_badges.alignment = BoxContainer.ALIGNMENT_CENTER
	right_badges.add_theme_constant_override("separation", 8)
	stage_hb.add_child(right_badges)

	# Build 5x3 cell controls
	var cell_panels := []
	for c in 5:
		var col_vb := VBoxContainer.new()
		col_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col_vb.add_theme_constant_override("separation", 10)
		reels_hb.add_child(col_vb)
		var col_arr := []
		for r in 3:
			var cell := PanelContainer.new()
			cell.size_flags_vertical = Control.SIZE_EXPAND_FILL
			cell.add_theme_stylebox_override("panel", _box(C_PARCHMENT, C_GOLD_DIM, 2, 8, 4))
			col_vb.add_child(cell)
			var art := SymbolArt.new(state.board[c][r])
			art.set_anchors_preset(Control.PRESET_FULL_RECT)
			cell.add_child(art)
			col_arr.append({panel = cell, art = art})
		cell_panels.append(col_arr)

	# --- STATUS BANNER (Aligned with cabinet width) ---
	var ban_hb := HBoxContainer.new()
	ban_hb.add_theme_constant_override("separation", 12)
	stage_vb.add_child(ban_hb)
	var ban_pad_l := Control.new()
	ban_pad_l.custom_minimum_size.x = 30
	ban_hb.add_child(ban_pad_l)

	var status_panel := PanelContainer.new()
	status_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_panel.add_theme_stylebox_override("panel", _box(C_BG_LOWEST, C_GOLD_DIM, 1, 6, 8))
	ban_hb.add_child(status_panel)
	var status_lbl := Label.new()
	status_lbl.text = "✪   PRESS START TO SPIN — 3 BOOKS TRIGGER 10 FREE SPINS   ✪"
	status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_lbl.add_theme_font_size_override("font_size", 13)
	status_lbl.add_theme_color_override("font_color", C_GOLD)
	status_panel.add_child(status_lbl)

	var ban_pad_r := Control.new()
	ban_pad_r.custom_minimum_size.x = 30
	ban_hb.add_child(ban_pad_r)

	var bot_sp := Control.new()
	bot_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vb.add_child(bot_sp)

	# --- GOLD SEPARATOR LINE ---
	var sep_m := MarginContainer.new()
	sep_m.add_theme_constant_override("margin_left", 56)
	sep_m.add_theme_constant_override("margin_right", 56)
	root_vb.add_child(sep_m)
	var sep_line := ColorRect.new()
	sep_line.custom_minimum_size.y = 1
	sep_line.color = C_GOLD_DIM
	sep_m.add_child(sep_line)

	# --- BOTTOM TWO-ROW CONTROL CONSOLE ---
	var foot_m := MarginContainer.new()
	foot_m.add_theme_constant_override("margin_left", 96)
	foot_m.add_theme_constant_override("margin_right", 96)
	foot_m.add_theme_constant_override("margin_bottom", 22)
	foot_m.add_theme_constant_override("margin_top", 4)
	root_vb.add_child(foot_m)

	var foot_vb := VBoxContainer.new()
	foot_vb.add_theme_constant_override("separation", 10)
	foot_m.add_child(foot_vb)

	# Row 1: Credit, Bet, Last Win
	var meters_hb := HBoxContainer.new()
	meters_hb.add_theme_constant_override("separation", 12)
	foot_vb.add_child(meters_hb)
	var m_credit := _meter_card(meters_hb, "CREDIT", _fmt(GameState.money), C_GOLD)
	var m_bet := _meter_card(meters_hb, "BET", _fmt(90), C_TEXT)
	var m_win := _meter_card(meters_hb, "LAST WIN", "0", C_GOLD)

	# Row 2: Paytable, Lines, Bet/Line, Autoplay, Gamble, Start
	var btns_hb := HBoxContainer.new()
	btns_hb.add_theme_constant_override("separation", 12)
	foot_vb.add_child(btns_hb)

	var paytable_btn := _btn("📖  PAYTABLE", C_BG_HIGH, C_GOLD, C_GOLD_DIM, 1, 8, 16, 12)
	btns_hb.add_child(paytable_btn)

	# LINES STEPPER
	var lines_card := PanelContainer.new()
	lines_card.add_theme_stylebox_override("panel", _box(C_BG_CARD, C_OUTLINE, 1, 8, 6))
	btns_hb.add_child(lines_card)
	var lines_vb := VBoxContainer.new()
	lines_vb.add_theme_constant_override("separation", 2)
	lines_card.add_child(lines_vb)
	var lines_cap := Label.new()
	lines_cap.text = "LINES"
	lines_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lines_cap.add_theme_font_size_override("font_size", 10)
	lines_cap.add_theme_color_override("font_color", C_TEXT_DIM)
	lines_vb.add_child(lines_cap)
	var lines_hb := HBoxContainer.new()
	lines_hb.add_theme_constant_override("separation", 8)
	lines_vb.add_child(lines_hb)
	var lines_minus := _btn("−", C_BG_HIGH, C_GOLD, C_OUTLINE, 1, 4, 8, 2)
	var lines_val := Label.new()
	lines_val.text = "9"
	lines_val.custom_minimum_size.x = 22
	lines_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lines_val.add_theme_font_size_override("font_size", 17)
	lines_val.add_theme_color_override("font_color", C_TEXT)
	var lines_plus := _btn("+", C_BG_HIGH, C_GOLD, C_OUTLINE, 1, 4, 8, 2)
	lines_hb.add_child(lines_minus)
	lines_hb.add_child(lines_val)
	lines_hb.add_child(lines_plus)

	# BET / LINE STEPPER
	var bet_card := PanelContainer.new()
	bet_card.add_theme_stylebox_override("panel", _box(C_BG_CARD, C_OUTLINE, 1, 8, 6))
	btns_hb.add_child(bet_card)
	var bet_vb := VBoxContainer.new()
	bet_vb.add_theme_constant_override("separation", 2)
	bet_card.add_child(bet_vb)
	var bet_cap := Label.new()
	bet_cap.text = "BET / LINE"
	bet_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bet_cap.add_theme_font_size_override("font_size", 10)
	bet_cap.add_theme_color_override("font_color", C_TEXT_DIM)
	bet_vb.add_child(bet_cap)
	var bet_hb := HBoxContainer.new()
	bet_hb.add_theme_constant_override("separation", 8)
	bet_vb.add_child(bet_hb)
	var bet_minus := _btn("−", C_BG_HIGH, C_GOLD, C_OUTLINE, 1, 4, 8, 2)
	var bet_val := Label.new()
	bet_val.text = "10"
	bet_val.custom_minimum_size.x = 34
	bet_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bet_val.add_theme_font_size_override("font_size", 17)
	bet_val.add_theme_color_override("font_color", C_TEXT)
	var bet_plus := _btn("+", C_BG_HIGH, C_GOLD, C_OUTLINE, 1, 4, 8, 2)
	bet_hb.add_child(bet_minus)
	bet_hb.add_child(bet_val)
	bet_hb.add_child(bet_plus)

	var auto_btn := _btn("↻  AUTOPLAY", C_BG_HIGH, C_GOLD, C_GOLD_DIM, 1, 8, 16, 12)
	var gamble_btn := _btn("🃏  GAMBLE", C_RUBY, Color.WHITE, C_OUTLINE, 1, 8, 16, 12)
	gamble_btn.disabled = true
	var start_btn := _btn("▶  START", C_EMERALD, Color.WHITE, C_GOLD, 2, 8, 28, 12)
	start_btn.custom_minimum_size.x = 152
	start_btn.add_theme_font_size_override("font_size", 15)
	btns_hb.add_child(auto_btn)
	btns_hb.add_child(gamble_btn)
	btns_hb.add_child(start_btn)

	# --- HELPERS ---
	var get_bpl := func() -> int: return int(BET_STEPS[int(state.bet_idx)])
	var get_total_bet := func() -> int: return int(state.lines) * get_bpl.call()

	var render_badges := func() -> void:
		for box_c in [left_badges, right_badges]:
			for ch in box_c.get_children():
				ch.queue_free()
			for num in SIDE_ORDER:
				var line: Dictionary = PAYLINES[num - 1]
				var active: bool = num <= int(state.lines)
				var is_win := false
				for wl in state.winning_lines:
					if int(wl.id) == num:
						is_win = true
						break
				var p := PanelContainer.new()
				p.custom_minimum_size = Vector2(30, 30)
				var bg: Color = line.badge if active else C_BG_CARD
				var fg: Color = line.fg if active else C_TEXT_DIM
				var brd: Color = C_GOLD if (is_win or active) else C_OUTLINE
				p.add_theme_stylebox_override("panel", _box(bg, brd, 2 if is_win else 1, 5, 2))
				p.modulate.a = 1.0 if active else 0.35
				var l := Label.new()
				l.text = str(num)
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				l.add_theme_font_size_override("font_size", 12)
				l.add_theme_color_override("font_color", fg)
				p.add_child(l)
				box_c.add_child(p)

	var render_board := func() -> void:
		for c in 5:
			var is_exp: bool = c in state.expanded_reels
			for r in 3:
				var cell_d: Dictionary = cell_panels[c][r]
				var sid: String = str(state.expanding) if is_exp else str(state.board[c][r])
				(cell_d.art as SymbolArt).sym_id = sid
				(cell_d.art as SymbolArt).queue_redraw()
				var key := "%d-%d" % [c, r]
				var is_win: bool = is_exp or state.win_cells.has(key)
				(cell_d.panel as PanelContainer).add_theme_stylebox_override(
					"panel",
					_box(C_PARCHMENT, C_GOLD if is_win else C_GOLD_DIM, 3 if is_win else 2, 8, 4)
				)
		payline_overlay.winning_lines = state.winning_lines
		payline_overlay.all_lines = state.expanded_reels.size() >= 2
		payline_overlay.queue_redraw()

	var sync_ui := func() -> void:
		m_credit.text = _fmt(GameState.money)
		m_bet.text = _fmt(get_total_bet.call())
		m_win.text = _fmt(int(state.last_win))
		lines_val.text = str(state.lines)
		bet_val.text = str(get_bpl.call())
		gamble_btn.disabled = bool(state.spinning) or int(state.last_win) <= 0 or int(state.free_spins) > 0
		var in_fs: bool = int(state.free_spins) > 0
		exp_badge.visible = in_fs and not str(state.expanding).is_empty()
		if in_fs:
			left_badge.add_theme_stylebox_override("panel", _box(C_RUBY_BRIGHT, C_GOLD, 2, 6, 8))
			left_badge_lbl.text = "FREE SPINS: %d / %d" % [int(state.free_spins), int(state.total_free)]
			left_badge_lbl.add_theme_color_override("font_color", C_GOLD)
			status_panel.add_theme_stylebox_override("panel", _box(C_RUBY_BRIGHT, C_GOLD, 2, 6, 8))
			start_btn.text = "▶  FREE SPIN" if not state.spinning else "SPINNING..."
			if not str(state.expanding).is_empty():
				exp_art.sym_id = str(state.expanding)
				exp_art.queue_redraw()
				exp_lbl.text = "EXPANDING:\n%s" % str(SYMBOLS[state.expanding].name).to_upper()
		else:
			left_badge.add_theme_stylebox_override("panel", _box(C_BG_CARD, C_OUTLINE, 1, 6, 8))
			left_badge_lbl.text = "🏛  9 LINES • CLASSIC"
			left_badge_lbl.add_theme_color_override("font_color", C_TEXT_DIM)
			status_panel.add_theme_stylebox_override("panel", _box(C_BG_LOWEST, C_GOLD_DIM, 1, 6, 8))
			start_btn.text = "SPINNING..." if state.spinning else "▶  START"
		render_badges.call()

	# --- PAYTABLE MODAL ---
	var open_paytable := func() -> void:
		var dlg_bg := ColorRect.new()
		dlg_bg.color = Color(0.04, 0.03, 0.01, 0.82)
		dlg_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		dlg_bg.mouse_filter = Control.MOUSE_FILTER_STOP
		backdrop.add_child(dlg_bg)
		var dlg := PanelContainer.new()
		dlg.custom_minimum_size = Vector2(780, 0)
		dlg.add_theme_stylebox_override("panel", _box(C_BG_CARD, C_GOLD_DIM, 2, 12, 18))
		dlg_bg.add_child(dlg)
		Hud._anchor(dlg, Control.PRESET_CENTER, 0)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 12)
		dlg.add_child(vb)
		var hdr := Label.new()
		hdr.text = "BOOK OF RA — PAYTABLE (BET/LINE: %d)" % get_bpl.call()
		hdr.add_theme_font_size_override("font_size", 20)
		hdr.add_theme_color_override("font_color", C_GOLD)
		vb.add_child(hdr)
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 8)
		vb.add_child(grid)
		for sid in SYMBOLS:
			var sym: Dictionary = SYMBOLS[sid]
			var row_p := PanelContainer.new()
			row_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row_p.add_theme_stylebox_override("panel", _box(C_BG_LOW, C_OUTLINE, 1, 6, 8))
			grid.add_child(row_p)
			var rhb := HBoxContainer.new()
			rhb.add_theme_constant_override("separation", 10)
			row_p.add_child(rhb)
			var icon_p := PanelContainer.new()
			icon_p.custom_minimum_size = Vector2(48, 48)
			icon_p.add_theme_stylebox_override("panel", _box(C_PARCHMENT, C_GOLD_DIM, 1, 4, 2))
			rhb.add_child(icon_p)
			var ia := SymbolArt.new(sid)
			ia.set_anchors_preset(Control.PRESET_FULL_RECT)
			icon_p.add_child(ia)
			var rvb := VBoxContainer.new()
			rvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rhb.add_child(rvb)
			var nl := Label.new()
			nl.text = str(sym.name).to_upper()
			nl.add_theme_font_size_override("font_size", 13)
			nl.add_theme_color_override("font_color", C_TEXT)
			rvb.add_child(nl)
			var mults := PackedStringArray()
			for cnt in [5, 4, 3, 2]:
				if sym.payouts.has(cnt):
					var m_val: int = int(sym.payouts[cnt]) * (get_total_bet.call() if bool(sym.scatter) else get_bpl.call())
					mults.append("%dx: %s" % [cnt, _fmt(m_val)])
			var pl := Label.new()
			pl.text = "  |  ".join(mults)
			pl.add_theme_font_size_override("font_size", 12)
			pl.add_theme_color_override("font_color", C_GOLD)
			rvb.add_child(pl)
		var back := _btn("BACK TO GAME", C_BG_HIGH, C_GOLD, C_GOLD_DIM, 1, 6, 16, 8)
		back.size_flags_horizontal = Control.SIZE_SHRINK_END
		back.pressed.connect(dlg_bg.queue_free)
		vb.add_child(back)

	# --- CARD GAMBLE MODAL ---
	var open_gamble := func() -> void:
		if int(state.last_win) <= 0 or bool(state.spinning):
			return
		var g_bg := ColorRect.new()
		g_bg.color = Color(0.04, 0.03, 0.01, 0.84)
		g_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		g_bg.mouse_filter = Control.MOUSE_FILTER_STOP
		backdrop.add_child(g_bg)
		var g_dlg := PanelContainer.new()
		g_dlg.custom_minimum_size = Vector2(460, 0)
		g_dlg.add_theme_stylebox_override("panel", _box(C_BG_CARD, C_GOLD_DIM, 2, 12, 18))
		g_bg.add_child(g_dlg)
		Hud._anchor(g_dlg, Control.PRESET_CENTER, 0)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 12)
		g_dlg.add_child(vb)
		var gh := Label.new()
		gh.text = "CARD GAMBLE — DOUBLE OR NOTHING"
		gh.add_theme_font_size_override("font_size", 18)
		gh.add_theme_color_override("font_color", C_GOLD)
		vb.add_child(gh)
		var m_row := HBoxContainer.new()
		m_row.add_theme_constant_override("separation", 10)
		vb.add_child(m_row)
		var cur_lbl := _meter_card(m_row, "CURRENT WIN", _fmt(int(state.last_win)), C_GOLD)
		cur_lbl.get_parent().get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var nxt_lbl := _meter_card(m_row, "GAMBLE TO WIN", _fmt(int(state.last_win) * 2), C_TEXT)
		nxt_lbl.get_parent().get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var card_box := PanelContainer.new()
		card_box.custom_minimum_size = Vector2(110, 150)
		card_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		card_box.add_theme_stylebox_override("panel", _box(C_PARCHMENT, C_GOLD, 2, 10, 8))
		vb.add_child(card_box)
		var card_lbl := Label.new()
		card_lbl.text = "?\nPICK COLOR"
		card_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		card_lbl.add_theme_font_size_override("font_size", 18)
		card_lbl.add_theme_color_override("font_color", C_ON_PARCHMENT)
		card_box.add_child(card_lbl)
		var fb_lbl := Label.new()
		fb_lbl.text = "Choose Red or Black, or Collect your winnings."
		fb_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fb_lbl.add_theme_font_size_override("font_size", 13)
		fb_lbl.add_theme_color_override("font_color", C_TEXT_DIM)
		vb.add_child(fb_lbl)
		var pick_hb := HBoxContainer.new()
		pick_hb.add_theme_constant_override("separation", 10)
		vb.add_child(pick_hb)
		var red_b := _btn("♥ RED", C_RUBY_BRIGHT, Color.WHITE, C_GOLD, 1, 6, 16, 10)
		red_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var blk_b := _btn("♠ BLACK", C_BG_LOWEST, C_TEXT, C_GOLD, 1, 6, 16, 10)
		blk_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pick_hb.add_child(red_b)
		pick_hb.add_child(blk_b)
		var col_b := _btn("COLLECT", C_EMERALD, Color.WHITE, C_GOLD, 1, 6, 18, 8)
		col_b.size_flags_horizontal = Control.SIZE_SHRINK_END
		col_b.pressed.connect(g_bg.queue_free)
		vb.add_child(col_b)
		var play_g := func(choice: String) -> void:
			if int(state.last_win) <= 0:
				return
			var drawn := "RED" if rng.randf() < 0.5 else "BLACK"
			card_lbl.text = ("♥\nRED" if drawn == "RED" else "♠\nBLACK")
			card_lbl.add_theme_color_override("font_color", C_RUBY_BRIGHT if drawn == "RED" else C_ON_PARCHMENT)
			if choice == drawn:
				GameState.add_money(int(state.last_win))
				state.last_win = int(state.last_win) * 2
				cur_lbl.text = _fmt(int(state.last_win))
				nxt_lbl.text = _fmt(int(state.last_win) * 2)
				fb_lbl.text = "IT WAS %s! DOUBLED TO %s!" % [drawn, _fmt(int(state.last_win))]
				if state.sound:
					Sfx.play_2d(win_panel, Sfx.jingle(false), -4.0)
			else:
				GameState.pay(int(state.last_win))
				state.last_win = 0
				cur_lbl.text = "0"
				nxt_lbl.text = "0"
				fb_lbl.text = "IT WAS %s. GAMBLE LOST." % drawn
				backdrop.get_tree().create_timer(0.85).timeout.connect(func():
					if is_instance_valid(g_bg):
						g_bg.queue_free())
			sync_ui.call()
		red_b.pressed.connect(func(): play_g.call("RED"))
		blk_b.pressed.connect(func(): play_g.call("BLACK"))

	# --- BIG WIN CELEBRATION OVERLAY ---
	var open_big_win := func(amount: int, sym_id: String) -> void:
		var bw_bg := ColorRect.new()
		bw_bg.color = Color(0.05, 0.04, 0.02, 0.90)
		bw_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		bw_bg.mouse_filter = Control.MOUSE_FILTER_STOP
		backdrop.add_child(bw_bg)
		var rain := CoinRain.new()
		rain.set_anchors_preset(Control.PRESET_FULL_RECT)
		bw_bg.add_child(rain)
		rain.start()
		var plaque := PanelContainer.new()
		plaque.custom_minimum_size = Vector2(620, 0)
		plaque.add_theme_stylebox_override("panel", _box(C_BG_CARD, C_GOLD, 2, 14, 24))
		bw_bg.add_child(plaque)
		Hud._anchor(plaque, Control.PRESET_CENTER, 0)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 14)
		plaque.add_child(vb)
		var tier := PanelContainer.new()
		tier.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		tier.add_theme_stylebox_override("panel", _box(C_RUBY_BRIGHT, C_GOLD, 1, 14, 8))
		vb.add_child(tier)
		var tier_l := Label.new()
		tier_l.text = "  ★  MEGA WIN  ★  "
		tier_l.add_theme_font_size_override("font_size", 13)
		tier_l.add_theme_color_override("font_color", C_GOLD)
		tier.add_child(tier_l)
		var cong := Label.new()
		cong.text = "CONGRATULATIONS!"
		cong.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cong.add_theme_font_size_override("font_size", 34)
		cong.add_theme_color_override("font_color", C_GOLD)
		vb.add_child(cong)
		var cnt_box := PanelContainer.new()
		cnt_box.add_theme_stylebox_override("panel", _box(C_BG_LOWEST, C_GOLD_DIM, 2, 10, 14))
		vb.add_child(cnt_box)
		var cnt_lbl := Label.new()
		cnt_lbl.text = "0"
		cnt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cnt_lbl.add_theme_font_size_override("font_size", 42)
		cnt_lbl.add_theme_color_override("font_color", C_GOLD)
		cnt_box.add_child(cnt_lbl)
		var info_l := Label.new()
		info_l.text = "TOP SYMBOL: %s" % str(SYMBOLS.get(sym_id, SYMBOLS.EXPLORER).name).to_upper()
		info_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		info_l.add_theme_font_size_override("font_size", 14)
		info_l.add_theme_color_override("font_color", C_TEXT_DIM)
		vb.add_child(info_l)
		var col_btn := _btn("COLLECT WINNINGS", C_EMERALD, Color.WHITE, C_GOLD, 2, 8, 26, 12)
		col_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col_btn.pressed.connect(bw_bg.queue_free)
		vb.add_child(col_btn)
		var tw := plaque.create_tween()
		tw.tween_method(func(v: float): cnt_lbl.text = _fmt(int(v)), 0.0, float(amount), 1.2)

	# --- SPIN LOGIC ---
	var do_spin := func() -> void:
		pass

	do_spin = func() -> void:
		if bool(state.spinning) or not is_instance_valid(win_panel):
			return
		var is_free: bool = int(state.free_spins) > 0
		var cost: int = 0 if is_free else get_total_bet.call()
		if not is_free and not GameState.pay(cost):
			status_lbl.text = "INSUFFICIENT CREDIT — LOWER BET OR LINES"
			state.autoplay = false
			auto_btn.text = "↻  AUTOPLAY"
			return
		state.spinning = true
		state.last_win = 0
		state.winning_lines = []
		state.win_cells = {}
		state.expanded_reels = []
		if is_free:
			state.free_spins = int(state.free_spins) - 1
		if state.sound:
			Sfx.play_2d(win_panel, Sfx.slot_spin(), -6.0)
		status_lbl.text = ("FREE SPIN IN PROGRESS — EXPANDING: %s" % state.expanding) if is_free else "REELS SPINNING... GOOD LUCK!"
		sync_ui.call()

		var next_board := []
		for c in 5:
			next_board.append([
				REEL_WEIGHTS[rng.randi() % REEL_WEIGHTS.size()],
				REEL_WEIGHTS[rng.randi() % REEL_WEIGHTS.size()],
				REEL_WEIGHTS[rng.randi() % REEL_WEIGHTS.size()],
			])

		var spin_tick := Timer.new()
		spin_tick.wait_time = 0.075
		spin_tick.autostart = true
		win_panel.add_child(spin_tick)
		var locked := [false, false, false, false, false]
		spin_tick.timeout.connect(func():
			for c in 5:
				if not locked[c]:
					for r in 3:
						var art: SymbolArt = cell_panels[c][r].art
						art.sym_id = REEL_WEIGHTS[rng.randi() % REEL_WEIGHTS.size()]
						art.queue_redraw())

		for c in 5:
			win_panel.get_tree().create_timer(0.55 + c * 0.22).timeout.connect(func():
				if not is_instance_valid(win_panel):
					return
				locked[c] = true
				state.board[c] = next_board[c]
				for r in 3:
					var art: SymbolArt = cell_panels[c][r].art
					art.sym_id = str(state.board[c][r])
					art.queue_redraw()
				if c == 4:
					spin_tick.queue_free()
					var bpl: int = get_bpl.call()
					var tbet: int = get_total_bet.call()
					var total_win := 0
					var top_sym := "EXPLORER"
					for i in int(state.lines):
						var line: Dictionary = PAYLINES[i]
						var seq := []
						for col_i in 5:
							seq.append(state.board[col_i][line.rows[col_i]])
						var target := "BOOK"
						for s in seq:
							if s != "BOOK":
								target = s
								break
						var cnt := 0
						for col_i in 5:
							if seq[col_i] == target or seq[col_i] == "BOOK":
								cnt += 1
							else:
								break
						var mult := int(SYMBOLS[target].payouts.get(cnt, 0))
						if mult > 0:
							var lwin := mult * bpl
							total_win += lwin
							top_sym = target
							state.winning_lines.append({id = line.id, count = cnt, win = lwin})
							for col_i in cnt:
								state.win_cells["%d-%d" % [col_i, line.rows[col_i]]] = true
					# Scatter Books
					var book_cnt := 0
					var book_cells := []
					for col_i in 5:
						for row_i in 3:
							if state.board[col_i][row_i] == "BOOK":
								book_cnt += 1
								book_cells.append("%d-%d" % [col_i, row_i])
					var triggered_fs := false
					if book_cnt >= 3:
						var smult := int(SYMBOLS.BOOK.payouts.get(mini(book_cnt, 5), 2))
						total_win += smult * tbet
						for bc in book_cells:
							state.win_cells[bc] = true
						triggered_fs = true
					# Expanding symbol during Free Spins
					if is_free and not str(state.expanding).is_empty():
						var exp_reels := []
						for col_i in 5:
							if str(state.expanding) in state.board[col_i]:
								exp_reels.append(col_i)
						var min_req := 2 if SYMBOLS[state.expanding].payouts.has(2) else 3
						if exp_reels.size() >= min_req:
							state.expanded_reels = exp_reels
							var emult := int(SYMBOLS[state.expanding].payouts.get(exp_reels.size(), 10))
							total_win += emult * bpl * int(state.lines)
							top_sym = str(state.expanding)
					state.last_win = total_win
					if total_win > 0:
						GameState.add_money(total_win)
						if state.sound:
							Sfx.play_2d(win_panel, Sfx.jingle(total_win >= tbet * 10), -4.0)
					if triggered_fs:
						if str(state.expanding).is_empty():
							state.expanding = EXPAND_CANDIDATES[rng.randi() % EXPAND_CANDIDATES.size()]
						state.free_spins = int(state.free_spins) + 10
						state.total_free = int(state.total_free) + 10
						status_lbl.text = "%d BOOKS! +10 FREE SPINS (EXPANDING: %s)" % [book_cnt, state.expanding]
					elif total_win > 0:
						status_lbl.text = "WIN %s ON %d LINE(S) — PRESS GAMBLE OR START" % [_fmt(total_win), state.winning_lines.size()]
					else:
						if int(state.free_spins) == 0:
							state.expanding = ""
							state.total_free = 0
						status_lbl.text = "✪   PRESS START TO SPIN — 3 BOOKS TRIGGER 10 FREE SPINS   ✪"
					state.spinning = false
					render_board.call()
					sync_ui.call()
					if total_win >= tbet * 15:
						open_big_win.call(total_win, top_sym)
					elif bool(state.autoplay) and (int(state.free_spins) > 0 or GameState.money >= get_total_bet.call()):
						win_panel.get_tree().create_timer(0.85).timeout.connect(func():
							if is_instance_valid(win_panel) and bool(state.autoplay):
								do_spin.call()))

	# --- CONNECTIONS ---
	start_btn.pressed.connect(do_spin)
	paytable_btn.pressed.connect(open_paytable)
	gamble_btn.pressed.connect(open_gamble)
	lines_minus.pressed.connect(func():
		if not state.spinning and int(state.free_spins) == 0 and int(state.lines) > 1:
			state.lines = int(state.lines) - 1
			sync_ui.call())
	lines_plus.pressed.connect(func():
		if not state.spinning and int(state.free_spins) == 0 and int(state.lines) < 9:
			state.lines = int(state.lines) + 1
			sync_ui.call())
	bet_minus.pressed.connect(func():
		if not state.spinning and int(state.free_spins) == 0 and int(state.bet_idx) > 0:
			state.bet_idx = int(state.bet_idx) - 1
			sync_ui.call())
	bet_plus.pressed.connect(func():
		if not state.spinning and int(state.free_spins) == 0 and int(state.bet_idx) < BET_STEPS.size() - 1:
			state.bet_idx = int(state.bet_idx) + 1
			sync_ui.call())
	auto_btn.pressed.connect(func():
		state.autoplay = not bool(state.autoplay)
		auto_btn.text = "↻  STOP AUTO" if state.autoplay else "↻  AUTOPLAY"
		if state.autoplay and not state.spinning:
			do_spin.call())
	snd_btn.pressed.connect(func():
		state.sound = not bool(state.sound)
		snd_btn.text = "🔊" if state.sound else "🔇")

	render_board.call()
	sync_ui.call()
