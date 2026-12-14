class_name MonteCarloRoulette
extends RefCounted
## Monte Carlo Prive · EU — European Roulette UI (Table, 3s Pre-Spin Lock Overlay, Wheel Spin, Round Results).

const RED_NUMBERS := [1, 3, 5, 7, 9, 12, 14, 16, 18, 19, 21, 23, 25, 27, 30, 32, 34, 36]
const WHEEL_SEQUENCE := [
	0, 32, 15, 19, 4, 21, 2, 25, 17, 34, 6, 27, 13, 36, 11, 30, 8, 23, 10,
	5, 24, 16, 33, 1, 20, 14, 31, 9, 22, 18, 29, 7, 28, 12, 35, 3, 26,
]
const CHIPS := [1, 5, 25, 100, 500]

const C_CHARCOAL := Color("#141417")
const C_SURF_LOWEST := Color("#0E0E11")
const C_SURF_LOW := Color("#1B1B1E")
const C_SURF := Color("#1F1F22")
const C_SURF_HIGH := Color("#2A2A2D")
const C_SURF_BRIGHT := Color("#39393C")
const C_OUTLINE := Color("#404944")
const C_OUTLINE_LIGHT := Color("#8A938D")
const C_MAHOGANY := Color("#23140E")
const C_MAHOGANY_DARK := Color("#120A07")
const C_MAHOGANY_BORDER := Color("#795905")
const C_FELT := Color("#0B3B2B")
const C_FELT_LIGHT := Color("#12523C")
const C_FELT_DEEP := Color("#06241A")
const C_GOLD_TRIM := Color("#C9A24D")
const C_GOLD_BRIGHT := Color("#EBC168")
const C_MINT := Color("#9DD2B9")
const C_TEXT := Color("#E4E1E6")
const C_TEXT_DIM := Color("#C0C9C2")
const C_RED := Color("#B91C1C")
const C_BLACK := Color("#18181B")
const C_GREEN := Color("#0E7449")
const C_SCRIM := Color(0.055, 0.055, 0.067, 0.78)

static var _serif_font: Font = null
static var _mono_font: Font = null


static func _get_serif() -> Font:
	if _serif_font != null:
		return _serif_font
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["Playfair Display", "Playfair", "Georgia", "Times New Roman", "Serif"])
	_serif_font = sf
	return _serif_font


static func _get_mono() -> Font:
	if _mono_font != null:
		return _mono_font
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["Fragment Mono", "JetBrains Mono", "Menlo", "Consolas", "Monospace"])
	_mono_font = sf
	return _mono_font


static func _num_color_name(num: int) -> String:
	if num == 0:
		return "green"
	return "red" if num in RED_NUMBERS else "black"


static func _num_color(num: int) -> Color:
	if num == 0:
		return C_GREEN
	return C_RED if num in RED_NUMBERS else C_BLACK


static func _chip_bg(amount: int) -> Color:
	if amount >= 500:
		return Color("#6D28D9")
	if amount >= 100:
		return Color("#1F2937")
	if amount >= 25:
		return Color("#0E7449")
	if amount >= 5:
		return Color("#C81E1E")
	return Color("#F3F4F6")


static func _chip_fg(amount: int) -> Color:
	return C_CHARCOAL if amount < 5 else Color.WHITE


static func _chip_border(amount: int) -> Color:
	if amount < 5:
		return C_OUTLINE_LIGHT
	if amount >= 100 and amount < 500:
		return C_GOLD_TRIM
	return C_GOLD_BRIGHT


static func _chip_short(amount: int) -> String:
	if amount >= 1000:
		if amount % 1000 == 0:
			return "$%dk" % int(amount / 1000)
		return "$%.1fk" % (float(amount) / 1000.0)
	return "$%d" % amount


static func _fmt_money(n: int) -> String:
	var s := str(abs(n))
	var out := ""
	for i in s.length():
		if i > 0 and (s.length() - i) % 3 == 0:
			out += ","
		out += s[i]
	return ("-$" + out) if n < 0 else ("$" + out)


static func _box(bg: Color, border: Color, bw := 1, rad := 8, pad_x := 10, pad_y := 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(rad)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


static func _btn(text: String, bg: Color, fg: Color, border: Color, bw := 1, rad := 999, pad_x := 16, pad_y := 8) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var n := _box(bg, border, bw, rad, pad_x, pad_y)
	var h := _box(bg.lightened(0.08), C_GOLD_BRIGHT, bw, rad, pad_x, pad_y)
	var p := _box(bg.darkened(0.10), C_GOLD_BRIGHT, bw, rad, pad_x, pad_y)
	var d := _box(C_SURF_HIGH, C_OUTLINE, bw, rad, pad_x, pad_y)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("disabled", d)
	b.add_theme_color_override("font_color", fg)
	b.add_theme_color_override("font_hover_color", fg)
	b.add_theme_color_override("font_pressed_color", fg)
	b.add_theme_color_override("font_disabled_color", C_TEXT_DIM.darkened(0.35))
	return b


static func _icon_btn(text: String, tip: String) -> Button:
	var b := _btn(text, C_SURF_HIGH, C_TEXT_DIM, C_OUTLINE, 1, 999, 0, 0)
	b.custom_minimum_size = Vector2(34, 34)
	b.tooltip_text = tip
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_color_override("font_hover_color", C_GOLD_BRIGHT)
	return b


static func _label(text: String, sz := 13, col := C_TEXT, font_res: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	if font_res != null:
		l.add_theme_font_override("font", font_res)
	return l


static func _make_chip_badge(amount: int, sz := 26) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(sz, sz)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := _box(_chip_bg(amount), _chip_border(amount), 2, 999, 2, 2)
	sb.shadow_size = 3
	sb.shadow_color = Color(0, 0, 0, 0.65)
	p.add_theme_stylebox_override("panel", sb)
	var l := _label(_chip_short(amount), 10, _chip_fg(amount), _get_mono())
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


class WheelCanvas extends Control:
	var wheel_angle := 0.0
	var ball_angle := 0.0
	var ball_radius_frac := 0.80
	var spinning := false
	var highlight_num := -1
	var on_phase_changed: Callable = Callable()
	var on_spin_finished: Callable = Callable()

	var _spin_t := 0.0
	var _spin_dur := 3.8
	var _w_start := 0.0
	var _w_end := 0.0
	var _b_start := 0.0
	var _b_end := 0.0
	var _drop_started := false
	var _target_num := 0
	var mono_font: Font = null

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_settled(win_num: int) -> void:
		spinning = false
		var idx := WHEEL_SEQUENCE.find(win_num)
		var slice_rad := TAU / float(WHEEL_SEQUENCE.size())
		wheel_angle = -float(maxi(0, idx)) * slice_rad
		ball_angle = 0.0
		ball_radius_frac = 0.67
		highlight_num = win_num
		queue_redraw()

	func start_spin(win_num: int, duration := 3.8) -> void:
		_target_num = win_num
		_spin_t = 0.0
		_spin_dur = duration
		_drop_started = false
		highlight_num = -1
		var idx := maxi(0, WHEEL_SEQUENCE.find(win_num))
		var slice_rad := TAU / float(WHEEL_SEQUENCE.size())
		_w_start = wheel_angle
		var align_delta := fposmod(-float(idx) * slice_rad - _w_start, TAU)
		_w_end = _w_start + TAU * 3.0 + align_delta
		_b_start = ball_angle
		var ball_align := fposmod(_b_start, TAU)
		_b_end = _b_start - TAU * 4.0 - ball_align
		ball_radius_frac = 0.83
		spinning = true
		queue_redraw()

	func _process(delta: float) -> void:
		if not spinning:
			return
		_spin_t += delta
		var t := clampf(_spin_t / maxf(0.1, _spin_dur), 0.0, 1.0)
		var ease_t := 1.0 - pow(1.0 - t, 3.0)
		wheel_angle = lerpf(_w_start, _w_end, ease_t)
		ball_angle = lerpf(_b_start, _b_end, ease_t)
		if t >= 0.62:
			if not _drop_started:
				_drop_started = true
				if on_phase_changed.is_valid():
					on_phase_changed.call("dropping")
			var dt := clampf((t - 0.62) / 0.28, 0.0, 1.0)
			var drop_ease := 1.0 - pow(1.0 - dt, 2.0)
			ball_radius_frac = lerpf(0.83, 0.67, drop_ease)
		queue_redraw()
		if t >= 1.0:
			spinning = false
			wheel_angle = _w_end
			ball_angle = _b_end
			ball_radius_frac = 0.67
			highlight_num = _target_num
			if on_spin_finished.is_valid():
				on_spin_finished.call(_target_num)

	func _draw() -> void:
		var c := size * 0.5
		var rad := minf(size.x, size.y) * 0.47
		if rad < 20.0:
			return

		# Outer mahogany bowl & brass rim
		draw_circle(c + Vector2(0, 4), rad * 1.02, Color(0, 0, 0, 0.45))
		draw_circle(c, rad, C_MAHOGANY)
		draw_circle(c, rad * 0.92, Color("#190C07"))
		draw_arc(c, rad, 0.0, TAU, 64, C_GOLD_TRIM, 3.5, true)
		draw_arc(c, rad * 0.88, 0.0, TAU, 56, Color(C_GOLD_TRIM, 0.45), 1.2, true)

		# 8 Brass ball deflectors
		for k in 8:
			var da := TAU * float(k) / 8.0
			var dp := c + Vector2(cos(da), sin(da)) * (rad * 0.90)
			var dir := Vector2(cos(da), sin(da))
			var perp := Vector2(-dir.y, dir.x)
			var pts := PackedVector2Array([
				dp - dir * 3.5 - perp * 2.2,
				dp + dir * 3.5 - perp * 2.2,
				dp + dir * 3.5 + perp * 2.2,
				dp - dir * 3.5 + perp * 2.2,
			])
			draw_colored_polygon(pts, C_GOLD_BRIGHT)

		# 37 European Pockets
		var total := WHEEL_SEQUENCE.size()
		var slice_rad := TAU / float(total)
		var r_outer := rad * 0.79
		var r_inner := rad * 0.56
		var r_text := rad * 0.695
		var font: Font = mono_font if mono_font != null else get_theme_default_font()
		var fsize := clampi(int(rad * 0.082), 7, 13)

		for i in total:
			var num: int = WHEEL_SEQUENCE[i]
			var a_mid := -PI * 0.5 + wheel_angle + float(i) * slice_rad
			var a0 := a_mid - slice_rad * 0.5
			var a1 := a_mid + slice_rad * 0.5
			var col := C_GREEN if num == 0 else (C_RED if num in RED_NUMBERS else C_BLACK)
			var p0 := c + Vector2(cos(a0), sin(a0)) * r_outer
			var p1 := c + Vector2(cos(a1), sin(a1)) * r_outer
			var p2 := c + Vector2(cos(a1), sin(a1)) * r_inner
			var p3 := c + Vector2(cos(a0), sin(a0)) * r_inner
			draw_colored_polygon(PackedVector2Array([p0, p1, p2, p3]), col)
			var border_c := C_GOLD_BRIGHT if num == highlight_num else C_GOLD_TRIM
			var bw := 2.0 if num == highlight_num else 1.0
			draw_line(p0, p3, border_c, bw, true)
			draw_line(p0, p1, border_c, bw, true)
			var tp := c + Vector2(cos(a_mid), sin(a_mid)) * r_text
			var txt := str(num)
			var ts := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize)
			draw_set_transform(tp, a_mid + PI * 0.5, Vector2.ONE)
			draw_string(font, Vector2(-ts.x * 0.5, ts.y * 0.34), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color("#F9FAFB"))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# Inner brass ring, dark track & turret
		draw_arc(c, r_inner, 0.0, TAU, 56, C_GOLD_TRIM, 2.0, true)
		draw_circle(c, rad * 0.49, C_BLACK)
		draw_arc(c, rad * 0.49, 0.0, TAU, 48, C_GOLD_TRIM, 1.8, true)
		draw_circle(c, rad * 0.30, C_MAHOGANY)
		draw_arc(c, rad * 0.30, 0.0, TAU, 36, C_GOLD_TRIM, 1.8, true)
		for arm in [wheel_angle, wheel_angle + PI * 0.5]:
			var off := Vector2(cos(arm), sin(arm)) * (rad * 0.24)
			draw_line(c - off, c + off, C_GOLD_BRIGHT, maxf(2.5, rad * 0.025), true)
		draw_circle(c, rad * 0.095, C_GOLD_TRIM)
		draw_circle(c, rad * 0.042, C_MAHOGANY)

		# Ivory ball
		var ba := -PI * 0.5 + ball_angle
		var bp := c + Vector2(cos(ba), sin(ba)) * (rad * ball_radius_frac)
		var br := maxf(3.8, rad * 0.042)
		draw_circle(bp + Vector2(1.2, 1.5), br, Color(0, 0, 0, 0.45))
		draw_circle(bp, br, Color("#E5E7EB"))
		draw_circle(bp - Vector2(br * 0.25, br * 0.25), br * 0.45, Color.WHITE)


static func _build_bet_defs() -> Dictionary:
	var defs := {}
	defs["straight-0"] = {label = "0", full = "ZERO", badge = "0", kind = "straight", odds = "35:1", pays = 36, numbers = [0]}
	for n in range(1, 37):
		defs["straight-%d" % n] = {
			label = str(n),
			full = "STRAIGHT UP",
			badge = str(n),
			kind = "straight",
			odds = "35:1",
			pays = 36,
			numbers = [n],
		}
	defs["col-3"] = {label = "2:1 (Top)", full = "COLUMN 3", badge = "2:1", kind = "column", odds = "2:1", pays = 3, numbers = [3, 6, 9, 12, 15, 18, 21, 24, 27, 30, 33, 36]}
	defs["col-2"] = {label = "2:1 (Mid)", full = "COLUMN 2", badge = "2:1", kind = "column", odds = "2:1", pays = 3, numbers = [2, 5, 8, 11, 14, 17, 20, 23, 26, 29, 32, 35]}
	defs["col-1"] = {label = "2:1 (Bot)", full = "COLUMN 1", badge = "2:1", kind = "column", odds = "2:1", pays = 3, numbers = [1, 4, 7, 10, 13, 16, 19, 22, 25, 28, 31, 34]}
	defs["dozen-1"] = {label = "1st 12", full = "1ST 12 (1-12)", badge = "D1", kind = "dozen", odds = "2:1", pays = 3, numbers = range(1, 13)}
	defs["dozen-2"] = {label = "2nd 12", full = "2ND 12 (13-24)", badge = "D2", kind = "dozen", odds = "2:1", pays = 3, numbers = range(13, 25)}
	defs["dozen-3"] = {label = "3rd 12", full = "3RD 12 (25-36)", badge = "D3", kind = "dozen", odds = "2:1", pays = 3, numbers = range(25, 37)}
	defs["low"] = {label = "1-18", full = "1-18 LOW", badge = "1-18", kind = "outside", odds = "1:1", pays = 2, numbers = range(1, 19)}
	defs["even"] = {label = "EVEN", full = "EVEN", badge = "EVEN", kind = "outside", odds = "1:1", pays = 2, numbers = range(2, 37, 2)}
	defs["red"] = {label = "RED", full = "RED", badge = "RED", kind = "outside", odds = "1:1", pays = 2, numbers = RED_NUMBERS.duplicate()}
	defs["black"] = {label = "BLACK", full = "BLACK", badge = "BLK", kind = "outside", odds = "1:1", pays = 2, numbers = range(1, 37).filter(func(x): return not x in RED_NUMBERS)}
	defs["odd"] = {label = "ODD", full = "ODD", badge = "ODD", kind = "outside", odds = "1:1", pays = 2, numbers = range(1, 37, 2)}
	defs["high"] = {label = "19-36", full = "19-36 HIGH", badge = "19+", kind = "outside", odds = "1:1", pays = 2, numbers = range(19, 37)}
	return defs


static func _format_sec(sec: int) -> String:
	var s := maxi(0, sec)
	return "00:%02d" % s


static func open(casino: Node) -> void:
	var game: Node = casino.game
	var hud: Hud = game.hud
	Menus.close_all(hud)
	var rng := RandomNumberGenerator.new()
	rng.randomize()

	var bet_defs := _build_bet_defs()
	var init_hist: Array = casino.get("roulette_history") if casino.get("roulette_history") != null else [17, 32, 0, 23, 8, 14, 36, 5, 19, 11, 27, 2]
	if init_hist.is_empty():
		init_hist = [17, 32, 0, 23, 8, 14, 36, 5, 19, 11, 27, 2]
	var prev_saved: Dictionary = casino.get("roulette_prev_bets").duplicate() if casino.get("roulette_prev_bets") is Dictionary else {}
	var last_win_init: int = int(casino.get("roulette_last_win")) if casino.get("roulette_last_win") != null else 0

	var state := {
		selected_chip = 25,
		all_in = false,
		bets = {},
		history_stack = [],
		prev_bets = prev_saved,
		recent = init_hist.duplicate(),
		last_win = last_win_init,
		view = "table", # table | lock | spin | results
		countdown = 30.0,
		lock_t = 0.0,
		lock_total = 3.0,
		results_t = 8.0,
		winning_num = int(init_hist[0]),
		winning_cell_pulse = -1,
		hovered_nums = {},
		locked_snapshot = {},
		preset_num = -1,
		sound = true,
	}

	var backdrop := ColorRect.new()
	backdrop.color = Color(0.03, 0.035, 0.045, 0.84)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	hud.menu_root.add_child(backdrop)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	var vp_sz := backdrop.get_viewport_rect().size
	if vp_sz.x < 100.0:
		vp_sz = Vector2(1280, 720)
	var cab_w := clampf(vp_sz.x - 32.0, 920.0, 1240.0)
	var compact := vp_sz.y < 690.0

	var shell := PanelContainer.new()
	shell.custom_minimum_size = Vector2(cab_w, 0)
	shell.add_theme_stylebox_override("panel", _box(C_CHARCOAL, C_OUTLINE, 2, 12, 12, 10))
	backdrop.add_child(shell)
	Hud._anchor(shell, Control.PRESET_CENTER, 0)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 10 if not compact else 6)
	shell.add_child(root_vb)

	# ==================== TOP BAR ====================
	var top_bar := PanelContainer.new()
	top_bar.add_theme_stylebox_override("panel", _box(C_SURF_LOW, C_OUTLINE, 1, 8, 14, 7))
	root_vb.add_child(top_bar)
	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 12)
	top_bar.add_child(top_hb)

	var status_dot := Panel.new()
	status_dot.custom_minimum_size = Vector2(10, 10)
	status_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	status_dot.add_theme_stylebox_override("panel", _box(C_GREEN, C_GOLD_BRIGHT, 1, 999, 0, 0))
	top_hb.add_child(status_dot)

	var brand_lbl := _label("MONTE CARLO PRIVE · EU", 12, C_GOLD_BRIGHT)
	top_hb.add_child(brand_lbl)

	var div_top := ColorRect.new()
	div_top.custom_minimum_size = Vector2(1, 20)
	div_top.color = C_OUTLINE
	top_hb.add_child(div_top)

	top_hb.add_child(_label("HISTORY", 11, C_TEXT_DIM))
	var hist_hb := HBoxContainer.new()
	hist_hb.add_theme_constant_override("separation", 4)
	hist_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hb.add_child(hist_hb)

	var banner_pill := PanelContainer.new()
	banner_pill.add_theme_stylebox_override("panel", _box(C_SURF_HIGH, C_OUTLINE, 1, 999, 12, 5))
	top_hb.add_child(banner_pill)
	var banner_hb := HBoxContainer.new()
	banner_hb.add_theme_constant_override("separation", 8)
	banner_pill.add_child(banner_hb)
	var banner_txt := _label("PLACE YOUR BETS", 11, C_GOLD_BRIGHT)
	banner_hb.add_child(banner_txt)
	var banner_sep := ColorRect.new()
	banner_sep.custom_minimum_size = Vector2(1, 14)
	banner_sep.color = C_OUTLINE
	banner_hb.add_child(banner_sep)
	var banner_cd := _label("00:30", 14, C_TEXT, _get_mono())
	banner_hb.add_child(banner_cd)

	var sound_btn := _icon_btn("♪", "Sound an/aus")
	top_hb.add_child(sound_btn)
	var exit_btn := _icon_btn("✕", "Tisch verlassen [Esc]")
	exit_btn.pressed.connect(func(): Menus.close_all(hud))
	top_hb.add_child(exit_btn)

	# ==================== CENTER STAGE (MAHOGANY + FELT) ====================
	var mahogany := PanelContainer.new()
	mahogany.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mahogany.add_theme_stylebox_override("panel", _box(C_MAHOGANY, C_MAHOGANY_BORDER, 2, 12, 10, 10))
	root_vb.add_child(mahogany)

	var felt := PanelContainer.new()
	felt.add_theme_stylebox_override("panel", _box(C_FELT, C_GOLD_TRIM, 1, 8, 18, 14 if not compact else 10))
	mahogany.add_child(felt)

	var stage_stack := Control.new()
	stage_stack.custom_minimum_size = Vector2(0, 392 if not compact else 330)
	felt.add_child(stage_stack)

	# ---- VIEW 1: TABLE VIEW ----
	var table_hb := HBoxContainer.new()
	table_hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	table_hb.add_theme_constant_override("separation", 22)
	stage_stack.add_child(table_hb)

	var table_left := VBoxContainer.new()
	table_left.custom_minimum_size = Vector2(280 if not compact else 235, 0)
	table_left.alignment = BoxContainer.ALIGNMENT_CENTER
	table_left.add_theme_constant_override("separation", 10)
	table_hb.add_child(table_left)

	var table_wheel := WheelCanvas.new()
	table_wheel.mono_font = _get_mono()
	var tw_sz := 250.0 if not compact else 210.0
	table_wheel.custom_minimum_size = Vector2(tw_sz, tw_sz)
	table_wheel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	table_left.add_child(table_wheel)

	var last_pill := PanelContainer.new()
	last_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	last_pill.add_theme_stylebox_override("panel", _box(C_FELT_DEEP, C_GOLD_TRIM, 1, 999, 14, 5))
	table_left.add_child(last_pill)
	var last_hb := HBoxContainer.new()
	last_hb.add_theme_constant_override("separation", 8)
	last_pill.add_child(last_hb)
	last_hb.add_child(_label("LAST RESULT", 11, C_TEXT_DIM))
	var last_res_lbl := _label("17 BLACK", 13, C_GOLD_BRIGHT, _get_mono())
	last_hb.add_child(last_res_lbl)

	# Right: European Betting Grid
	var grid_vb := VBoxContainer.new()
	grid_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	grid_vb.add_theme_constant_override("separation", 8)
	table_hb.add_child(grid_vb)

	var main_grid_frame := PanelContainer.new()
	main_grid_frame.add_theme_stylebox_override("panel", _box(C_GOLD_TRIM, C_GOLD_TRIM, 1, 6, 1, 1))
	grid_vb.add_child(main_grid_frame)

	var main_grid_hb := HBoxContainer.new()
	main_grid_hb.add_theme_constant_override("separation", 2)
	main_grid_frame.add_child(main_grid_hb)

	var cell_h := 52 if not compact else 44
	var spot_widgets := {} # bet_id -> {btn, anchor, bg, hover_col, num_pill, base_style, type}

	var register_spot := func(bet_id: String, btn: Button, anchor: Control, base_col: Color, hover_col: Color, kind: String) -> void:
		spot_widgets[bet_id] = {
			btn = btn,
			anchor = anchor,
			base_col = base_col,
			hover_col = hover_col,
			kind = kind,
			hovered = false,
		}

	# ZERO (0) spanning 3 rows
	var zero_btn := Button.new()
	zero_btn.focus_mode = Control.FOCUS_NONE
	zero_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	zero_btn.custom_minimum_size = Vector2(54, cell_h * 3 + 4)
	zero_btn.add_theme_stylebox_override("normal", _box(C_GREEN, Color(0, 0, 0, 0), 0, 4, 2, 2))
	zero_btn.add_theme_stylebox_override("hover", _box(C_GREEN.lightened(0.12), C_GOLD_BRIGHT, 1, 4, 2, 2))
	zero_btn.add_theme_stylebox_override("pressed", _box(C_GREEN.darkened(0.1), C_GOLD_BRIGHT, 1, 4, 2, 2))
	main_grid_hb.add_child(zero_btn)
	var z_lbl := _label("0", 24, Color.WHITE, _get_serif())
	z_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	z_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	z_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	z_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zero_btn.add_child(z_lbl)
	var z_anchor := CenterContainer.new()
	z_anchor.set_anchors_preset(Control.PRESET_FULL_RECT)
	z_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zero_btn.add_child(z_anchor)
	register_spot.call("straight-0", zero_btn, z_anchor, C_GREEN, C_GREEN.lightened(0.14), "straight")

	# 3x12 Numbers Grid
	var nums_grid := GridContainer.new()
	nums_grid.columns = 12
	nums_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nums_grid.add_theme_constant_override("h_separation", 2)
	nums_grid.add_theme_constant_override("v_separation", 2)
	main_grid_hb.add_child(nums_grid)

	for row in 3:
		for col in 12:
			var num := col * 3 + (3 - row)
			var bid := "straight-%d" % num
			var nb := Button.new()
			nb.focus_mode = Control.FOCUS_NONE
			nb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			nb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nb.custom_minimum_size = Vector2(46, cell_h)
			nb.add_theme_stylebox_override("normal", _box(C_FELT, Color(0, 0, 0, 0), 0, 0, 0, 0))
			nb.add_theme_stylebox_override("hover", _box(C_FELT_LIGHT, C_GOLD_BRIGHT, 1, 0, 0, 0))
			nb.add_theme_stylebox_override("pressed", _box(C_FELT_DEEP, C_GOLD_BRIGHT, 1, 0, 0, 0))
			nums_grid.add_child(nb)

			var cc := CenterContainer.new()
			cc.set_anchors_preset(Control.PRESET_FULL_RECT)
			cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
			nb.add_child(cc)

			var pill := PanelContainer.new()
			pill.custom_minimum_size = Vector2(36 if not compact else 32, 36 if not compact else 32)
			pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pill.add_theme_stylebox_override("panel", _box(_num_color(num), C_GOLD_TRIM, 1, 999, 0, 0))
			cc.add_child(pill)

			var nl := _label(str(num), 18 if not compact else 16, Color.WHITE, _get_serif())
			nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			pill.add_child(nl)

			var anchor := CenterContainer.new()
			anchor.set_anchors_preset(Control.PRESET_FULL_RECT)
			anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
			nb.add_child(anchor)
			register_spot.call(bid, nb, anchor, C_FELT, C_FELT_LIGHT, "straight")

	# 2:1 Column Bets (right side)
	var col_vb := VBoxContainer.new()
	col_vb.add_theme_constant_override("separation", 2)
	main_grid_hb.add_child(col_vb)
	for cid in ["col-3", "col-2", "col-1"]:
		var cb := Button.new()
		cb.focus_mode = Control.FOCUS_NONE
		cb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		cb.custom_minimum_size = Vector2(50, cell_h)
		cb.add_theme_stylebox_override("normal", _box(C_FELT, Color(0, 0, 0, 0), 0, 2, 2, 2))
		cb.add_theme_stylebox_override("hover", _box(C_FELT_LIGHT, C_GOLD_BRIGHT, 1, 2, 2, 2))
		cb.add_theme_stylebox_override("pressed", _box(C_FELT_DEEP, C_GOLD_BRIGHT, 1, 2, 2, 2))
		col_vb.add_child(cb)
		var cl := _label("2:1", 13, C_GOLD_BRIGHT)
		cl.set_anchors_preset(Control.PRESET_FULL_RECT)
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cb.add_child(cl)
		var ca := CenterContainer.new()
		ca.set_anchors_preset(Control.PRESET_FULL_RECT)
		ca.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cb.add_child(ca)
		register_spot.call(cid, cb, ca, C_FELT, C_FELT_LIGHT, "column")

	# Dozens Row (aligned under 12 columns: 56px left spacer, 3x expand, 52px right spacer)
	var make_aligned_row := func() -> HBoxContainer:
		var outer := HBoxContainer.new()
		outer.add_theme_constant_override("separation", 6)
		grid_vb.add_child(outer)
		var sp_l := Control.new()
		sp_l.custom_minimum_size = Vector2(52, 0)
		outer.add_child(sp_l)
		var inner := HBoxContainer.new()
		inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		inner.add_theme_constant_override("separation", 6)
		outer.add_child(inner)
		var sp_r := Control.new()
		sp_r.custom_minimum_size = Vector2(48, 0)
		outer.add_child(sp_r)
		return inner

	var dozens_row: HBoxContainer = make_aligned_row.call()
	for did in ["dozen-1", "dozen-2", "dozen-3"]:
		var db := Button.new()
		db.focus_mode = Control.FOCUS_NONE
		db.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		db.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		db.custom_minimum_size = Vector2(0, 40 if not compact else 36)
		db.add_theme_stylebox_override("normal", _box(C_FELT, C_GOLD_TRIM, 1, 6, 8, 4))
		db.add_theme_stylebox_override("hover", _box(C_FELT_LIGHT, C_GOLD_BRIGHT, 1, 6, 8, 4))
		db.add_theme_stylebox_override("pressed", _box(C_FELT_DEEP, C_GOLD_BRIGHT, 1, 6, 8, 4))
		dozens_row.add_child(db)
		var d_title := str(bet_defs[did].label).to_upper()
		var dl := _label(d_title, 14, C_TEXT)
		dl.set_anchors_preset(Control.PRESET_FULL_RECT)
		dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		dl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		db.add_child(dl)
		var da := HBoxContainer.new()
		da.set_anchors_preset(Control.PRESET_FULL_RECT)
		da.alignment = BoxContainer.ALIGNMENT_END
		da.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var dpad := MarginContainer.new()
		dpad.add_theme_constant_override("margin_right", 8)
		dpad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		da.add_child(dpad)
		var dslot := CenterContainer.new()
		dslot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dpad.add_child(dslot)
		db.add_child(da)
		register_spot.call(did, db, dslot, C_FELT, C_FELT_LIGHT, "dozen")

	# Outside Even-Money Row
	var out_row: HBoxContainer = make_aligned_row.call()
	for oid in ["low", "even", "red", "black", "odd", "high"]:
		var ob := Button.new()
		ob.focus_mode = Control.FOCUS_NONE
		ob.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ob.custom_minimum_size = Vector2(0, 40 if not compact else 36)
		ob.add_theme_stylebox_override("normal", _box(C_FELT, C_GOLD_TRIM, 1, 6, 6, 4))
		ob.add_theme_stylebox_override("hover", _box(C_FELT_LIGHT, C_GOLD_BRIGHT, 1, 6, 6, 4))
		ob.add_theme_stylebox_override("pressed", _box(C_FELT_DEEP, C_GOLD_BRIGHT, 1, 6, 6, 4))
		out_row.add_child(ob)
		var ohb := HBoxContainer.new()
		ohb.set_anchors_preset(Control.PRESET_FULL_RECT)
		ohb.alignment = BoxContainer.ALIGNMENT_CENTER
		ohb.add_theme_constant_override("separation", 6)
		ohb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ob.add_child(ohb)
		if oid == "red" or oid == "black":
			var swatch := Panel.new()
			swatch.custom_minimum_size = Vector2(13, 13)
			swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
			swatch.add_theme_stylebox_override("panel", _box(C_RED if oid == "red" else C_BLACK, C_GOLD_BRIGHT, 1, 2, 0, 0))
			ohb.add_child(swatch)
		ohb.add_child(_label(str(bet_defs[oid].label), 14, C_TEXT))

		var oa := HBoxContainer.new()
		oa.set_anchors_preset(Control.PRESET_FULL_RECT)
		oa.alignment = BoxContainer.ALIGNMENT_END
		oa.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var opad := MarginContainer.new()
		opad.add_theme_constant_override("margin_right", 6)
		opad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		oa.add_child(opad)
		var oslot := CenterContainer.new()
		oslot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		opad.add_child(oslot)
		ob.add_child(oa)
		register_spot.call(oid, ob, oslot, C_FELT, C_FELT_LIGHT, "outside")

	# ---- VIEW 2: 3S PRE-SPIN LOCK OVERLAY (over table) ----
	var lock_scrim := ColorRect.new()
	lock_scrim.color = C_SCRIM
	lock_scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	lock_scrim.visible = false
	stage_stack.add_child(lock_scrim)

	var lock_cc := CenterContainer.new()
	lock_cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	lock_scrim.add_child(lock_cc)

	var lock_card := PanelContainer.new()
	lock_card.custom_minimum_size = Vector2(460, 0)
	lock_card.add_theme_stylebox_override("panel", _box(C_SURF_LOW, C_GOLD_TRIM, 2, 12, 24, 20))
	lock_cc.add_child(lock_card)

	var lock_vb := VBoxContainer.new()
	lock_vb.add_theme_constant_override("separation", 12)
	lock_card.add_child(lock_vb)

	var lock_badge := PanelContainer.new()
	lock_badge.custom_minimum_size = Vector2(52, 52)
	lock_badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	lock_badge.add_theme_stylebox_override("panel", _box(C_RED, C_GOLD_BRIGHT, 2, 999, 0, 0))
	lock_vb.add_child(lock_badge)
	var lock_icon := _label("🔒", 22, Color.WHITE)
	lock_icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lock_icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lock_badge.add_child(lock_icon)

	var lock_cap := _label("3-SECOND PRE-SPIN LOCK", 11, C_GOLD_BRIGHT)
	lock_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lock_vb.add_child(lock_cap)

	var lock_title := _label("No More Bets", 34, C_TEXT, _get_serif())
	lock_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lock_vb.add_child(lock_title)

	var lock_sub := _label("Table wagers are locked. Wheel spin begins automatically when the countdown reaches zero.", 13, C_TEXT_DIM)
	lock_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lock_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lock_vb.add_child(lock_sub)

	var lock_meter := PanelContainer.new()
	lock_meter.add_theme_stylebox_override("panel", _box(C_SURF, C_OUTLINE, 1, 8, 12, 10))
	lock_vb.add_child(lock_meter)
	var lm_vb := VBoxContainer.new()
	lm_vb.add_theme_constant_override("separation", 6)
	lock_meter.add_child(lm_vb)
	var lm_hb := HBoxContainer.new()
	lm_vb.add_child(lm_hb)
	var lm_cap := _label("WHEEL SPINS IN", 11, C_TEXT_DIM)
	lm_cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lm_hb.add_child(lm_cap)
	var lock_cd_lbl := _label("00:03", 18, C_GOLD_BRIGHT, _get_mono())
	lm_hb.add_child(lock_cd_lbl)

	var lock_bar_bg := Panel.new()
	lock_bar_bg.custom_minimum_size = Vector2(0, 8)
	lock_bar_bg.add_theme_stylebox_override("panel", _box(C_SURF_BRIGHT, C_OUTLINE, 0, 999, 0, 0))
	lm_vb.add_child(lock_bar_bg)
	var lock_bar_fill := Panel.new()
	lock_bar_fill.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	lock_bar_fill.anchor_right = 1.0
	lock_bar_fill.add_theme_stylebox_override("panel", _box(C_RED, C_RED, 0, 999, 0, 0))
	lock_bar_bg.add_child(lock_bar_fill)

	var lock_sum_box := PanelContainer.new()
	lock_sum_box.add_theme_stylebox_override("panel", _box(C_FELT_DEEP, C_GOLD_TRIM, 1, 8, 14, 9))
	lock_vb.add_child(lock_sum_box)
	var lock_sum_hb := HBoxContainer.new()
	lock_sum_box.add_child(lock_sum_hb)
	var lock_spots_lbl := _label("0 ACTIVE SPOTS LOCKED", 12, C_TEXT)
	lock_spots_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lock_sum_hb.add_child(lock_spots_lbl)
	var lock_total_lbl := _label("$0", 17, C_GOLD_BRIGHT, _get_mono())
	lock_sum_hb.add_child(lock_total_lbl)

	# ---- VIEW 3: WHEEL SPIN VIEW ----
	var spin_hb := HBoxContainer.new()
	spin_hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	spin_hb.add_theme_constant_override("separation", 24)
	spin_hb.visible = false
	stage_stack.add_child(spin_hb)

	var spin_left := CenterContainer.new()
	spin_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spin_hb.add_child(spin_left)
	var spin_wheel := WheelCanvas.new()
	spin_wheel.mono_font = _get_mono()
	var sw_sz := 350.0 if not compact else 290.0
	spin_wheel.custom_minimum_size = Vector2(sw_sz, sw_sz)
	spin_left.add_child(spin_wheel)

	var spin_right := VBoxContainer.new()
	spin_right.custom_minimum_size = Vector2(430, 0)
	spin_right.alignment = BoxContainer.ALIGNMENT_CENTER
	spin_right.add_theme_constant_override("separation", 14)
	spin_hb.add_child(spin_right)

	var callout_card := PanelContainer.new()
	callout_card.add_theme_stylebox_override("panel", _box(C_FELT_DEEP, C_GOLD_TRIM, 1, 10, 18, 16))
	spin_right.add_child(callout_card)
	var call_vb := VBoxContainer.new()
	call_vb.add_theme_constant_override("separation", 12)
	callout_card.add_child(call_vb)
	var call_top := HBoxContainer.new()
	call_vb.add_child(call_top)
	var call_cap := _label("POCKET CALLOUT", 11, C_TEXT_DIM)
	call_cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	call_top.add_child(call_cap)
	var call_phase_lbl := _label("BALL IN TRACK", 11, C_GOLD_BRIGHT)
	call_top.add_child(call_phase_lbl)

	var call_main := HBoxContainer.new()
	call_main.add_theme_constant_override("separation", 14)
	call_vb.add_child(call_main)
	var call_badge := PanelContainer.new()
	call_badge.custom_minimum_size = Vector2(62, 62)
	call_badge.add_theme_stylebox_override("panel", _box(C_SURF_HIGH, C_GOLD_BRIGHT, 2, 10, 4, 4))
	call_main.add_child(call_badge)
	var call_num_lbl := _label("?", 34, C_GOLD_BRIGHT, _get_serif())
	call_num_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	call_num_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	call_badge.add_child(call_num_lbl)

	var call_txt_vb := VBoxContainer.new()
	call_txt_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	call_txt_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	call_txt_vb.add_theme_constant_override("separation", 2)
	call_main.add_child(call_txt_vb)
	var call_title_lbl := _label("Spinning Wheel...", 22, C_TEXT, _get_serif())
	call_txt_vb.add_child(call_title_lbl)
	var call_sub_lbl := _label("Awaiting ivory ball drop into pocket", 13, C_TEXT_DIM)
	call_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	call_txt_vb.add_child(call_sub_lbl)

	var locked_card := PanelContainer.new()
	locked_card.add_theme_stylebox_override("panel", _box(C_FELT_DEEP, C_OUTLINE, 1, 10, 14, 12))
	spin_right.add_child(locked_card)
	var locked_vb := VBoxContainer.new()
	locked_vb.add_theme_constant_override("separation", 8)
	locked_card.add_child(locked_vb)
	var locked_head := HBoxContainer.new()
	locked_vb.add_child(locked_head)
	var lh_cap := _label("LOCKED WAGERS", 11, C_TEXT_DIM)
	lh_cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	locked_head.add_child(lh_cap)
	var locked_tot_lbl := _label("$0 TOTAL", 13, C_GOLD_BRIGHT, _get_mono())
	locked_head.add_child(locked_tot_lbl)
	var locked_sep := ColorRect.new()
	locked_sep.custom_minimum_size = Vector2(0, 1)
	locked_sep.color = C_OUTLINE
	locked_vb.add_child(locked_sep)
	var locked_scroll := ScrollContainer.new()
	locked_scroll.custom_minimum_size = Vector2(0, 118 if not compact else 92)
	locked_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	locked_vb.add_child(locked_scroll)
	var locked_grid := GridContainer.new()
	locked_grid.columns = 2
	locked_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	locked_grid.add_theme_constant_override("h_separation", 8)
	locked_grid.add_theme_constant_override("v_separation", 6)
	locked_scroll.add_child(locked_grid)

	# ---- VIEW 4: ROUND RESULTS & PAYOUT ----
	var res_hb := HBoxContainer.new()
	res_hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	res_hb.add_theme_constant_override("separation", 24)
	res_hb.visible = false
	stage_stack.add_child(res_hb)

	var res_left := VBoxContainer.new()
	res_left.custom_minimum_size = Vector2(280 if not compact else 235, 0)
	res_left.alignment = BoxContainer.ALIGNMENT_CENTER
	res_left.add_theme_constant_override("separation", 10)
	res_hb.add_child(res_left)

	var res_wheel := WheelCanvas.new()
	res_wheel.mono_font = _get_mono()
	res_wheel.custom_minimum_size = Vector2(tw_sz, tw_sz)
	res_wheel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	res_left.add_child(res_wheel)

	var res_pocket_pill := PanelContainer.new()
	res_pocket_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	res_pocket_pill.add_theme_stylebox_override("panel", _box(C_FELT_DEEP, C_GOLD_BRIGHT, 1, 999, 14, 5))
	res_left.add_child(res_pocket_pill)
	var rp_hb := HBoxContainer.new()
	rp_hb.add_theme_constant_override("separation", 8)
	res_pocket_pill.add_child(rp_hb)
	rp_hb.add_child(_label("WINNING POCKET", 11, C_TEXT_DIM))
	var res_pocket_lbl := _label("17 BLACK", 13, C_GOLD_BRIGHT, _get_mono())
	rp_hb.add_child(res_pocket_lbl)

	var res_right := VBoxContainer.new()
	res_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	res_right.alignment = BoxContainer.ALIGNMENT_CENTER
	res_right.add_theme_constant_override("separation", 12)
	res_hb.add_child(res_right)

	var hero_card := PanelContainer.new()
	hero_card.add_theme_stylebox_override("panel", _box(C_FELT_DEEP, C_GOLD_TRIM, 2, 12, 18, 14))
	res_right.add_child(hero_card)
	var hero_hb := HBoxContainer.new()
	hero_hb.add_theme_constant_override("separation", 14)
	hero_card.add_child(hero_hb)

	var hero_badge := PanelContainer.new()
	hero_badge.custom_minimum_size = Vector2(62, 62)
	hero_badge.add_theme_stylebox_override("panel", _box(C_BLACK, C_GOLD_BRIGHT, 2, 10, 4, 4))
	hero_hb.add_child(hero_badge)
	var hero_num_lbl := _label("17", 34, C_TEXT, _get_serif())
	hero_num_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hero_num_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hero_badge.add_child(hero_num_lbl)

	var hero_mid := VBoxContainer.new()
	hero_mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_mid.alignment = BoxContainer.ALIGNMENT_CENTER
	hero_mid.add_theme_constant_override("separation", 4)
	hero_hb.add_child(hero_mid)
	var hero_tags := HBoxContainer.new()
	hero_tags.add_theme_constant_override("separation", 8)
	hero_mid.add_child(hero_tags)
	hero_tags.add_child(_label("WINNING RESULT", 11, C_GOLD_BRIGHT))
	var trait_pill := PanelContainer.new()
	trait_pill.add_theme_stylebox_override("panel", _box(C_SURF_HIGH, C_OUTLINE, 1, 4, 6, 2))
	hero_tags.add_child(trait_pill)
	var trait_lbl := _label("BLACK · ODD · 2ND 12", 11, C_TEXT)
	trait_pill.add_child(trait_lbl)
	var hero_headline := _label("House Payout Settled", 22, C_TEXT, _get_serif())
	hero_mid.add_child(hero_headline)

	var hero_pay_vb := VBoxContainer.new()
	hero_pay_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	hero_pay_vb.add_theme_constant_override("separation", 1)
	hero_hb.add_child(hero_pay_vb)
	var hp_cap := _label("TOTAL PAYOUT", 11, C_TEXT_DIM)
	hp_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hero_pay_vb.add_child(hp_cap)
	var hero_payout_lbl := _label("+$0", 30, C_GOLD_BRIGHT, _get_serif())
	hero_payout_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hero_pay_vb.add_child(hero_payout_lbl)
	var hero_net_lbl := _label("NET +$0", 11, C_MINT, _get_mono())
	hero_net_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hero_pay_vb.add_child(hero_net_lbl)

	# Itemized Wager Breakdown Table
	var bd_card := PanelContainer.new()
	bd_card.add_theme_stylebox_override("panel", _box(C_FELT_DEEP, C_OUTLINE, 1, 8, 0, 0))
	res_right.add_child(bd_card)
	var bd_vb := VBoxContainer.new()
	bd_vb.add_theme_constant_override("separation", 0)
	bd_card.add_child(bd_vb)

	var bd_head := PanelContainer.new()
	bd_head.add_theme_stylebox_override("panel", _box(C_SURF_LOW, C_OUTLINE, 0, 0, 14, 7))
	bd_vb.add_child(bd_head)
	var bd_h_row := HBoxContainer.new()
	bd_head.add_child(bd_h_row)
	var h_pos := _label("BET POSITION", 11, C_TEXT_DIM)
	h_pos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bd_h_row.add_child(h_pos)
	for col_spec in [["WAGER", 90], ["ODDS", 70], ["PAYOUT", 110]]:
		var hl := _label(col_spec[0], 11, C_TEXT_DIM)
		hl.custom_minimum_size = Vector2(col_spec[1], 0)
		hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		bd_h_row.add_child(hl)

	var bd_scroll := ScrollContainer.new()
	bd_scroll.custom_minimum_size = Vector2(0, 185 if not compact else 145)
	bd_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bd_vb.add_child(bd_scroll)
	var bd_list := VBoxContainer.new()
	bd_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bd_list.add_theme_constant_override("separation", 1)
	bd_scroll.add_child(bd_list)

	# ==================== BOTTOM BAR ====================
	var bot_bar := PanelContainer.new()
	bot_bar.add_theme_stylebox_override("panel", _box(C_SURF_LOW, C_OUTLINE, 1, 8, 14, 8))
	root_vb.add_child(bot_bar)
	var bot_hb := HBoxContainer.new()
	bot_hb.add_theme_constant_override("separation", 14)
	bot_bar.add_child(bot_hb)

	# Left readouts: BALANCE | CURRENT BET | LAST WIN
	var readouts_hb := HBoxContainer.new()
	readouts_hb.add_theme_constant_override("separation", 14)
	readouts_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot_hb.add_child(readouts_hb)

	var make_readout := func(cap: String, val_col: Color) -> Label:
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 0)
		readouts_hb.add_child(vb)
		vb.add_child(_label(cap, 10, C_TEXT_DIM))
		var vl := _label("$0", 19, val_col, _get_mono())
		vb.add_child(vl)
		return vl

	var add_bot_div := func():
		var d := ColorRect.new()
		d.custom_minimum_size = Vector2(1, 30)
		d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		d.color = C_OUTLINE
		readouts_hb.add_child(d)

	var lbl_balance: Label = make_readout.call("BALANCE", C_TEXT)
	add_bot_div.call()
	var lbl_bet: Label = make_readout.call("CURRENT BET", C_GOLD_BRIGHT)
	add_bot_div.call()
	var lbl_win: Label = make_readout.call("LAST WIN", C_MINT)

	# Center: Chip Tray ($1, $5, $25, $100, $500)
	var tray_panel := PanelContainer.new()
	tray_panel.add_theme_stylebox_override("panel", _box(C_SURF, C_OUTLINE, 1, 999, 14, 5))
	bot_hb.add_child(tray_panel)
	var tray_hb := HBoxContainer.new()
	tray_hb.add_theme_constant_override("separation", 10)
	tray_panel.add_child(tray_hb)
	var chip_btns := {}
	for cv in CHIPS:
		var cb := Button.new()
		cb.focus_mode = Control.FOCUS_NONE
		cb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		cb.text = "$%d" % cv
		cb.custom_minimum_size = Vector2(44, 44)
		cb.add_theme_font_override("font", _get_mono())
		cb.add_theme_font_size_override("font_size", 11)
		tray_hb.add_child(cb)
		chip_btns[cv] = cb

	var btn_all_in := _btn("ALL IN", C_MAHOGANY, C_GOLD_BRIGHT, C_GOLD_TRIM, 2, 999, 12, 8)
	btn_all_in.custom_minimum_size = Vector2(70, 42)
	btn_all_in.add_theme_font_override("font", _get_mono())
	btn_all_in.add_theme_font_size_override("font_size", 11)
	tray_hb.add_child(btn_all_in)

	# Right: Action buttons (bet controls vs results controls)
	var act_hb := HBoxContainer.new()
	act_hb.add_theme_constant_override("separation", 6)
	act_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	act_hb.alignment = BoxContainer.ALIGNMENT_END
	bot_hb.add_child(act_hb)

	var btn_clear := _btn("CLEAR", C_SURF_HIGH, C_TEXT, C_OUTLINE, 1, 999, 13, 8)
	var btn_undo := _btn("UNDO", C_SURF_HIGH, C_TEXT, C_OUTLINE, 1, 999, 13, 8)
	var btn_rebet := _btn("REBET", C_SURF_HIGH, C_TEXT, C_OUTLINE, 1, 999, 13, 8)
	var btn_double := _btn("DOUBLE", C_SURF_HIGH, C_TEXT, C_OUTLINE, 1, 999, 13, 8)
	var btn_spin := _btn("SPIN", C_GOLD_TRIM, C_CHARCOAL, C_GOLD_BRIGHT, 1, 999, 22, 10)
	btn_spin.add_theme_font_size_override("font_size", 13)
	var btn_res_rebet := _btn("REBET $0", C_SURF_HIGH, C_TEXT, C_OUTLINE, 1, 999, 14, 8)
	var btn_new_round := _btn("NEW ROUND", C_GOLD_TRIM, C_CHARCOAL, C_GOLD_BRIGHT, 1, 999, 20, 10)
	btn_new_round.add_theme_font_size_override("font_size", 13)

	for b in [btn_clear, btn_undo, btn_rebet, btn_double, btn_spin, btn_res_rebet, btn_new_round]:
		act_hb.add_child(b)

	# ==================== STATE SYNC & LOGIC ====================
	var get_total_bet := func(bet_map: Dictionary = state.bets) -> int:
		var sum := 0
		for v in bet_map.values():
			sum += int(v)
		return sum

	var refresh_history := func() -> void:
		for c in hist_hb.get_children():
			c.queue_free()
		var cnt := mini(12, state.recent.size())
		for i in cnt:
			var n: int = int(state.recent[i])
			var bg := _num_color(n)
			var brd := C_GOLD_BRIGHT if i == 0 else C_OUTLINE
			var fg := Color.WHITE if n == 0 or n in RED_NUMBERS else C_TEXT
			var b := PanelContainer.new()
			b.custom_minimum_size = Vector2(30, 30)
			b.add_theme_stylebox_override("panel", _box(bg, brd, 1, 5, 2, 2))
			var l := _label(str(n), 13, fg, _get_mono())
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			b.add_child(l)
			hist_hb.add_child(b)

	var refresh_chip_tray := func() -> void:
		var locked: bool = (state.view == "lock" or state.view == "spin")
		for cv in CHIPS:
			var cb: Button = chip_btns[cv]
			var sel: bool = (not bool(state.all_in)) and int(cv) == int(state.selected_chip)
			cb.disabled = locked
			var sz := 46 if sel else 40
			cb.custom_minimum_size = Vector2(sz, sz)
			var bg := _chip_bg(cv)
			var fg := _chip_fg(cv)
			var brd := _chip_border(cv)
			var bw := 4 if sel else 2
			if locked:
				bg = bg.darkened(0.35)
				fg = fg.darkened(0.3)
			elif not sel:
				bg = bg.darkened(0.08)
			cb.add_theme_stylebox_override("normal", _box(bg, brd, bw, 999, 0, 0))
			cb.add_theme_stylebox_override("hover", _box(bg.lightened(0.12), C_GOLD_BRIGHT, bw, 999, 0, 0))
			cb.add_theme_stylebox_override("pressed", _box(bg, C_GOLD_BRIGHT, bw, 999, 0, 0))
			cb.add_theme_stylebox_override("disabled", _box(bg, brd.darkened(0.3), bw, 999, 0, 0))
			cb.add_theme_color_override("font_color", fg)
			cb.add_theme_color_override("font_hover_color", fg)
			cb.add_theme_color_override("font_disabled_color", fg)
		var all_sel: bool = bool(state.all_in)
		btn_all_in.disabled = locked or GameState.money <= 0
		var ai_bg := C_GOLD_TRIM if all_sel else C_MAHOGANY
		var ai_fg := C_CHARCOAL if all_sel else C_GOLD_BRIGHT
		var ai_brd := C_GOLD_BRIGHT if all_sel else C_GOLD_TRIM
		var ai_bw := 3 if all_sel else 2
		btn_all_in.add_theme_stylebox_override("normal", _box(ai_bg, ai_brd, ai_bw, 999, 12, 8))
		btn_all_in.add_theme_stylebox_override("hover", _box(ai_bg.lightened(0.1), C_GOLD_BRIGHT, ai_bw, 999, 12, 8))
		btn_all_in.add_theme_stylebox_override("pressed", _box(ai_bg.darkened(0.1), C_GOLD_BRIGHT, ai_bw, 999, 12, 8))
		btn_all_in.add_theme_color_override("font_color", ai_fg)
		btn_all_in.add_theme_color_override("font_hover_color", ai_fg)
		btn_all_in.add_theme_color_override("font_pressed_color", ai_fg)

	var refresh_table_spots := func() -> void:
		for bid in spot_widgets:
			var w: Dictionary = spot_widgets[bid]
			var btn: Button = w.btn
			var anchor: Control = w.anchor
			for ch in anchor.get_children():
				ch.queue_free()
			var amt: int = int(state.bets.get(bid, 0))
			if amt > 0:
				anchor.add_child(_make_chip_badge(amt, 26))

			if w.kind == "straight":
				var n_str: String = str(bid).substr(9)
				var is_pulse: bool = (int(state.winning_cell_pulse) >= 0 and n_str == str(int(state.winning_cell_pulse)))
				var is_hi: bool = state.hovered_nums.has(n_str)
				var base_c: Color = w.base_col
				var bg_c := Color(0.92, 0.76, 0.41, 0.25) if is_hi else base_c
				if bid == "straight-0" and is_hi:
					bg_c = C_GREEN.lightened(0.16)
				var brd_c := C_GOLD_BRIGHT if (is_pulse or is_hi) else Color(0, 0, 0, 0)
				var bw := 2 if is_pulse else (1 if is_hi else 0)
				var rad := 4 if bid == "straight-0" else 0
				btn.add_theme_stylebox_override("normal", _box(bg_c, brd_c, bw, rad, 0, 0))

	var refresh_readouts := func() -> void:
		lbl_balance.text = _fmt_money(GameState.money)
		lbl_bet.text = _fmt_money(get_total_bet.call())
		lbl_win.text = _fmt_money(int(state.last_win))
		lbl_win.add_theme_color_override("font_color", C_GOLD_BRIGHT if state.view == "results" and int(state.last_win) > 0 else C_MINT)

	var refresh_header_and_controls := func() -> void:
		var v := str(state.view)
		var locked: bool = (v == "lock" or v == "spin")
		table_hb.visible = (v == "table" or v == "lock")
		lock_scrim.visible = (v == "lock")
		spin_hb.visible = (v == "spin")
		res_hb.visible = (v == "results")

		var show_bet_btns: bool = (v != "results")
		btn_clear.visible = show_bet_btns
		btn_undo.visible = show_bet_btns
		btn_rebet.visible = show_bet_btns
		btn_double.visible = show_bet_btns
		btn_spin.visible = show_bet_btns
		btn_res_rebet.visible = not show_bet_btns
		btn_new_round.visible = not show_bet_btns

		for b in [btn_clear, btn_undo, btn_rebet, btn_double, btn_spin]:
			b.disabled = locked
		if Net.active() and show_bet_btns:
			btn_spin.text = "AUTO (%ds)" % maxi(0, ceili(float(state.countdown)))
			btn_spin.disabled = true
		else:
			btn_spin.text = "SPIN"
			btn_spin.disabled = locked or get_total_bet.call() == 0

		var prev_tot: int = get_total_bet.call(state.prev_bets)
		btn_res_rebet.text = "REBET %s" % _fmt_money(prev_tot)
		btn_res_rebet.disabled = (prev_tot == 0 or GameState.money < prev_tot)

		match v:
			"table":
				status_dot.add_theme_stylebox_override("panel", _box(C_GREEN, C_GOLD_BRIGHT, 1, 999, 0, 0))
				banner_pill.add_theme_stylebox_override("panel", _box(C_SURF_HIGH, C_OUTLINE, 1, 999, 12, 5))
				banner_txt.text = "PLACE YOUR BETS"
				banner_txt.add_theme_color_override("font_color", C_GOLD_BRIGHT)
				banner_cd.text = _format_sec(ceili(float(state.countdown)))
				banner_cd.add_theme_color_override("font_color", C_TEXT)
			"lock":
				status_dot.add_theme_stylebox_override("panel", _box(C_RED, C_GOLD_BRIGHT, 1, 999, 0, 0))
				banner_pill.add_theme_stylebox_override("panel", _box(C_RED, C_GOLD_BRIGHT, 1, 999, 12, 5))
				banner_txt.text = "BETS CLOSED"
				banner_txt.add_theme_color_override("font_color", Color.WHITE)
				banner_cd.text = _format_sec(ceili(float(state.lock_t)))
				banner_cd.add_theme_color_override("font_color", Color.WHITE)
			"spin":
				status_dot.add_theme_stylebox_override("panel", _box(C_GOLD_BRIGHT, C_GOLD_TRIM, 1, 999, 0, 0))
				banner_pill.add_theme_stylebox_override("panel", _box(C_SURF_HIGH, C_GOLD_TRIM, 1, 999, 12, 5))
				banner_txt.text = "NO MORE BETS · SPINNING"
				banner_txt.add_theme_color_override("font_color", C_GOLD_BRIGHT)
				banner_cd.text = "LIVE"
				banner_cd.add_theme_color_override("font_color", C_GOLD_BRIGHT)
			"results":
				status_dot.add_theme_stylebox_override("panel", _box(C_GREEN, C_GOLD_BRIGHT, 1, 999, 0, 0))
				banner_pill.add_theme_stylebox_override("panel", _box(C_SURF_HIGH, C_GOLD_TRIM, 1, 999, 12, 5))
				banner_txt.text = "ROUND SETTLED"
				banner_txt.add_theme_color_override("font_color", C_GOLD_BRIGHT)
				banner_cd.text = _format_sec(ceili(float(state.results_t)))
				banner_cd.add_theme_color_override("font_color", C_TEXT)

	var sync_all := func() -> void:
		refresh_history.call()
		refresh_chip_tray.call()
		refresh_table_spots.call()
		refresh_readouts.call()
		refresh_header_and_controls.call()

	# ---- SPIN & PAYOUT SEQUENCE ----
	var populate_locked_wagers := func(snap: Dictionary) -> void:
		for c in locked_grid.get_children():
			c.queue_free()
		var total := 0
		for bid in snap:
			var amt: int = int(snap[bid])
			if amt <= 0:
				continue
			total += amt
			var info: Dictionary = bet_defs.get(bid, {label = bid, badge = "?", kind = "outside"})
			var card := PanelContainer.new()
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			card.add_theme_stylebox_override("panel", _box(C_SURF_LOW, C_OUTLINE, 1, 6, 10, 7))
			locked_grid.add_child(card)
			var rhb := HBoxContainer.new()
			rhb.add_theme_constant_override("separation", 8)
			card.add_child(rhb)

			var bid_s: String = str(bid)
			if bid_s.begins_with("straight-"):
				var n_val := int(bid_s.substr(9))
				var nb := PanelContainer.new()
				nb.custom_minimum_size = Vector2(22, 22)
				nb.add_theme_stylebox_override("panel", _box(_num_color(n_val), C_GOLD_TRIM, 1, 999, 0, 0))
				var nb_lbl := _label(str(n_val), 10, Color.WHITE, _get_mono())
				nb_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				nb_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				nb.add_child(nb_lbl)
				rhb.add_child(nb)
			elif bid == "red" or bid == "black":
				var sw := Panel.new()
				sw.custom_minimum_size = Vector2(12, 12)
				sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				sw.add_theme_stylebox_override("panel", _box(C_RED if bid == "red" else C_BLACK, C_GOLD_BRIGHT, 1, 2, 0, 0))
				rhb.add_child(sw)

			var nl := _label(str(info.full), 12, C_TEXT)
			nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rhb.add_child(nl)
			rhb.add_child(_label(_fmt_money(amt), 13, C_GOLD_BRIGHT, _get_mono()))
		locked_tot_lbl.text = "%s TOTAL" % _fmt_money(total)

	var start_spin_phase := func(win_num: int) -> void:
		state.view = "spin"
		state.winning_num = win_num
		var snap: Dictionary = state.bets.duplicate()
		state.locked_snapshot = snap
		if get_total_bet.call(snap) > 0:
			state.prev_bets = snap.duplicate()
			casino.roulette_prev_bets = snap.duplicate()
		casino.roulette_bets.clear()
		casino.roulette_feed.clear()
		casino.roulette_phase = "spin"
		casino.roulette_last = -2

		call_phase_lbl.text = "BALL IN TRACK"
		call_num_lbl.text = "?"
		call_num_lbl.add_theme_color_override("font_color", C_GOLD_BRIGHT)
		call_badge.add_theme_stylebox_override("panel", _box(C_SURF_HIGH, C_GOLD_BRIGHT, 2, 10, 4, 4))
		call_title_lbl.text = "Spinning Wheel..."
		call_sub_lbl.text = "Awaiting ivory ball drop into pocket"
		populate_locked_wagers.call(snap)

		if state.sound:
			Sfx.play_2d(backdrop, Sfx.roulette_ball(), -4.0)
		if casino.hall and game.player and casino.hall.inside(game.player.global_position):
			casino.noise += 0.3

		sync_all.call()
		spin_wheel.start_spin(win_num, 3.8)

	var begin_lock_phase := func(duration: float, preset_num := -1) -> void:
		if state.view != "table":
			return
		var snap: Dictionary = state.bets
		var spot_cnt := snap.size()
		var tot: int = get_total_bet.call(snap)
		state.view = "lock"
		state.lock_t = duration
		state.lock_total = duration
		state.preset_num = preset_num
		lock_spots_lbl.text = "%d ACTIVE SPOT%s LOCKED" % [spot_cnt, "" if spot_cnt == 1 else "S"]
		lock_total_lbl.text = _fmt_money(tot)
		lock_cd_lbl.text = _format_sec(ceili(duration))
		lock_bar_fill.anchor_right = 1.0
		sync_all.call()

	spin_wheel.on_phase_changed = func(ph: String):
		if ph == "dropping":
			call_phase_lbl.text = "BALL DROPPING"

	spin_wheel.on_spin_finished = func(win_num: int):
		var col_name := _num_color_name(win_num).to_upper()
		var snap: Dictionary = state.locked_snapshot
		var total_wagered := 0
		var total_payout := 0
		var rows := []

		for bid in snap:
			var wager: int = int(snap[bid])
			if wager <= 0:
				continue
			total_wagered += wager
			var info: Dictionary = bet_defs.get(bid, {label = bid, full = bid, badge = "?", kind = "outside", odds = "1:1", pays = 2, numbers = []})
			var nums: Array = info.numbers
			var won: bool = win_num in nums
			var payout: int = wager * int(info.pays) if won else 0
			total_payout += payout
			rows.append({bid = bid, info = info, wager = wager, won = won, payout = payout})

		# Sort winning rows first
		rows.sort_custom(func(a, b):
			if a.won != b.won:
				return a.won
			return int(a.payout) > int(b.payout))

		if total_payout > 0:
			GameState.add_money(total_payout)
		state.last_win = total_payout
		casino.roulette_last_win = total_payout
		casino.roulette_last = win_num
		casino.roulette_phase = "bets"
		casino.roulette_t = Casino.ROULETTE_BET_TIME

		state.recent.push_front(win_num)
		if state.recent.size() > 12:
			state.recent.resize(12)
		casino.roulette_history = state.recent.duplicate()

		state.bets = {}
		state.history_stack = []
		state.winning_cell_pulse = win_num
		last_res_lbl.text = "%d %s" % [win_num, col_name]

		# Populate Screen 4 (Results View)
		res_wheel.set_settled(win_num)
		table_wheel.set_settled(win_num)
		res_pocket_lbl.text = "%d %s" % [win_num, col_name]
		hero_num_lbl.text = str(win_num)
		hero_badge.add_theme_stylebox_override("panel", _box(_num_color(win_num), C_GOLD_BRIGHT, 2, 10, 4, 4))

		var traits := [col_name]
		if win_num == 0:
			traits.append("ZERO")
		else:
			traits.append("EVEN" if win_num % 2 == 0 else "ODD")
			if win_num <= 12:
				traits.append("1ST 12")
			elif win_num <= 24:
				traits.append("2ND 12")
			else:
				traits.append("3RD 12")
		trait_lbl.text = " · ".join(traits)
		hero_headline.text = "House Payout Settled" if total_payout > 0 else ("No Winning Bets" if total_wagered > 0 else "Result Settled")
		hero_payout_lbl.text = ("+%s" % _fmt_money(total_payout)) if total_payout > 0 else "$0"
		hero_payout_lbl.add_theme_color_override("font_color", C_GOLD_BRIGHT if total_payout > 0 else C_TEXT_DIM)
		var net := total_payout - total_wagered
		hero_net_lbl.text = ("NET PROFIT +%s" % _fmt_money(net)) if net >= 0 else ("NET %s" % _fmt_money(net))
		hero_net_lbl.add_theme_color_override("font_color", C_MINT if net >= 0 else Color("#FBB5AF"))

		for c in bd_list.get_children():
			c.queue_free()
		if rows.is_empty():
			var empty_row := PanelContainer.new()
			empty_row.add_theme_stylebox_override("panel", _box(C_SURF_LOW, C_OUTLINE, 0, 0, 14, 14))
			empty_row.add_child(_label("Keine eigenen Einsaetze in dieser Runde platziert.", 13, C_TEXT_DIM))
			bd_list.add_child(empty_row)
		else:
			for r in rows:
				var row_p := PanelContainer.new()
				row_p.add_theme_stylebox_override("panel", _box(C_SURF if r.won else C_SURF_LOW, C_OUTLINE, 0, 0, 14, 9))
				bd_list.add_child(row_p)
				var rhb := HBoxContainer.new()
				rhb.add_theme_constant_override("separation", 8)
				row_p.add_child(rhb)

				var pos_hb := HBoxContainer.new()
				pos_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				pos_hb.add_theme_constant_override("separation", 8)
				rhb.add_child(pos_hb)
				var bid_str: String = r.bid
				if bid_str.begins_with("straight-"):
					var n_v := int(bid_str.substr(9))
					var nb := PanelContainer.new()
					nb.custom_minimum_size = Vector2(24, 24)
					nb.add_theme_stylebox_override("panel", _box(_num_color(n_v), C_GOLD_BRIGHT if r.won else C_OUTLINE, 1, 999, 0, 0))
					var nbl := _label(str(n_v), 10, Color.WHITE, _get_mono())
					nbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
					nbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
					nb.add_child(nbl)
					pos_hb.add_child(nb)
				elif bid_str == "red" or bid_str == "black":
					var sw := Panel.new()
					sw.custom_minimum_size = Vector2(14, 14)
					sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
					sw.add_theme_stylebox_override("panel", _box(C_RED if bid_str == "red" else C_BLACK, C_GOLD_TRIM, 1, 2, 0, 0))
					pos_hb.add_child(sw)
				else:
					var db := PanelContainer.new()
					db.custom_minimum_size = Vector2(28, 22)
					db.add_theme_stylebox_override("panel", _box(C_FELT, C_GOLD_TRIM if r.won else C_OUTLINE, 1, 4, 3, 2))
					var dbl := _label(str(r.info.badge), 10, C_GOLD_BRIGHT if r.won else C_TEXT_DIM)
					dbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
					dbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
					db.add_child(dbl)
					pos_hb.add_child(db)

				pos_hb.add_child(_label(str(r.info.full), 13, C_TEXT if r.won else C_TEXT_DIM))
				var wl := _label(_fmt_money(int(r.wager)), 13, C_TEXT if r.won else C_TEXT_DIM, _get_mono())
				wl.custom_minimum_size = Vector2(90, 0)
				wl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				rhb.add_child(wl)
				var ol := _label(str(r.info.odds), 13, C_TEXT_DIM, _get_mono())
				ol.custom_minimum_size = Vector2(70, 0)
				ol.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				rhb.add_child(ol)
				var pl := _label(("+" + _fmt_money(int(r.payout))) if r.won else "$0", 13, C_GOLD_BRIGHT if r.won else C_TEXT_DIM, _get_mono())
				pl.custom_minimum_size = Vector2(110, 0)
				pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				rhb.add_child(pl)

		if state.sound and total_payout > 0:
			Sfx.play_2d(backdrop, Sfx.jingle(total_payout >= 100), -4.0)

		state.view = "results"
		state.results_t = 8.0
		state.countdown = 30.0
		sync_all.call()

	# ---- BUTTON CONNECTIONS ----
	for cv in CHIPS:
		var cb: Button = chip_btns[cv]
		cb.pressed.connect(func():
			if state.view == "lock" or state.view == "spin":
				return
			state.all_in = false
			state.selected_chip = cv
			refresh_chip_tray.call())

	btn_all_in.pressed.connect(func():
		if state.view == "lock" or state.view == "spin" or GameState.money <= 0:
			return
		state.all_in = not bool(state.all_in)
		refresh_chip_tray.call())

	for bid in spot_widgets:
		var w: Dictionary = spot_widgets[bid]
		var btn: Button = w.btn
		var nums: Array = bet_defs[bid].numbers
		btn.mouse_entered.connect(func():
			if state.view != "table":
				return
			if nums.size() > 1:
				state.hovered_nums.clear()
				for n in nums:
					state.hovered_nums[str(int(n))] = true
				refresh_table_spots.call())
		btn.mouse_exited.connect(func():
			if not state.hovered_nums.is_empty():
				state.hovered_nums.clear()
				refresh_table_spots.call())
		btn.pressed.connect(func():
			if state.view != "table":
				return
			var chip_amt := GameState.money if bool(state.all_in) else int(state.selected_chip)
			if chip_amt <= 0 or not GameState.pay(chip_amt):
				game.hud.toast("Zu wenig Geld!")
				return
			if bool(state.all_in):
				state.all_in = false
			state.bets[bid] = int(state.bets.get(bid, 0)) + chip_amt
			state.history_stack.append({bid = bid, amount = chip_amt})
			if state.sound:
				Sfx.play_2d(backdrop, Sfx.chips(), -6.0)
			if Net.active():
				Net.roulette_bet("%s: $%d auf %s" % [GameState.player_name, chip_amt, str(bet_defs[bid].label)])
			sync_all.call())

	btn_clear.pressed.connect(func():
		if state.view != "table":
			return
		var tot: int = get_total_bet.call()
		if tot <= 0:
			return
		GameState.add_money(tot)
		state.bets = {}
		state.history_stack = []
		sync_all.call())

	btn_undo.pressed.connect(func():
		if state.view != "table" or state.history_stack.is_empty():
			return
		var last: Dictionary = state.history_stack.pop_back()
		var bid := str(last.bid)
		var amt := int(last.amount)
		var rem := maxi(0, int(state.bets.get(bid, 0)) - amt)
		if rem == 0:
			state.bets.erase(bid)
		else:
			state.bets[bid] = rem
		GameState.add_money(amt)
		sync_all.call())

	var apply_rebet := func() -> bool:
		var needed: int = get_total_bet.call(state.prev_bets)
		if needed <= 0 or not GameState.pay(needed):
			if needed > 0:
				game.hud.toast("Zu wenig Geld fuer Rebet!")
			return false
		for bid in state.prev_bets:
			var amt: int = int(state.prev_bets[bid])
			if amt > 0:
				state.bets[bid] = int(state.bets.get(bid, 0)) + amt
				state.history_stack.append({bid = bid, amount = amt})
		if state.sound:
			Sfx.play_2d(backdrop, Sfx.chips(), -6.0)
		return true

	btn_rebet.pressed.connect(func():
		if state.view != "table":
			return
		if apply_rebet.call():
			sync_all.call())

	btn_double.pressed.connect(func():
		if state.view != "table":
			return
		var tot: int = get_total_bet.call()
		if tot <= 0 or not GameState.pay(tot):
			if tot > 0:
				game.hud.toast("Zu wenig Geld zum Verdoppeln!")
			return
		for bid in state.bets.keys():
			var amt: int = int(state.bets[bid])
			state.bets[bid] = amt * 2
			state.history_stack.append({bid = bid, amount = amt})
		if state.sound:
			Sfx.play_2d(backdrop, Sfx.chips(), -6.0)
		sync_all.call())

	btn_spin.pressed.connect(func():
		if state.view != "table" or Net.active() or get_total_bet.call() == 0:
			return
		begin_lock_phase.call(1.2, -1))

	btn_new_round.pressed.connect(func():
		if state.view != "results":
			return
		state.view = "table"
		state.countdown = 30.0
		sync_all.call())

	btn_res_rebet.pressed.connect(func():
		if state.view != "results":
			return
		if apply_rebet.call():
			state.view = "table"
			state.countdown = 30.0
			sync_all.call())

	sound_btn.pressed.connect(func():
		state.sound = not bool(state.sound)
		sound_btn.text = "♪" if state.sound else "🔇")

	# ---- TIMER TICKER FOR COUNTDOWNS ----
	var tick := Timer.new()
	tick.wait_time = 0.05
	tick.autostart = true
	backdrop.add_child(tick)
	var on_tick := func() -> void:
		if not is_instance_valid(backdrop):
			return
		var dt := 0.05
		var cur_v := str(state.view)
		if cur_v == "table":
			if Net.active():
				state.countdown = maxf(0.0, float(casino.roulette_t))
			else:
				state.countdown = maxf(0.0, float(state.countdown) - dt)
			if state.countdown <= 3.0 and (Net.active() or get_total_bet.call() > 0):
				begin_lock_phase.call(maxf(0.5, float(state.countdown)), -1)
			elif state.countdown <= 0.0 and not Net.active():
				state.countdown = 30.0
			banner_cd.text = _format_sec(ceili(float(state.countdown)))
		elif cur_v == "lock":
			state.lock_t = maxf(0.0, float(state.lock_t) - dt)
			var frac := clampf(float(state.lock_t) / maxf(0.1, float(state.lock_total)), 0.0, 1.0)
			lock_bar_fill.anchor_right = frac
			lock_cd_lbl.text = _format_sec(ceili(float(state.lock_t)))
			banner_cd.text = lock_cd_lbl.text
			if state.lock_t <= 0.0 and not Net.active():
				var preset := int(state.preset_num)
				var res_num := preset if preset >= 0 else rng.randi_range(0, 36)
				start_spin_phase.call(res_num)
		elif cur_v == "results":
			state.results_t = maxf(0.0, float(state.results_t) - dt)
			banner_cd.text = _format_sec(ceili(float(state.results_t)))
			if state.results_t <= 0.0:
				state.view = "table"
				state.countdown = 30.0
				sync_all.call()
	tick.timeout.connect(on_tick)

	# Multiplayer spin hook + safe refund on close
	casino._roulette_spin_cb = func(net_result: int):
		if not is_instance_valid(backdrop):
			return
		start_spin_phase.call(net_result)

	backdrop.tree_exiting.connect(func():
		casino._roulette_spin_cb = Callable()
		var unspun: int = get_total_bet.call()
		if unspun > 0 and state.view != "spin" and state.view != "results":
			GameState.add_money(unspun)
		state.bets = {})

	# Initial render
	var latest_n := int(state.recent[0])
	last_res_lbl.text = "%d %s" % [latest_n, _num_color_name(latest_n).to_upper()]
	table_wheel.set_settled(latest_n)
	sync_all.call()
