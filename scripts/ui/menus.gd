class_name Menus
extends RefCounted
## Fenster für Läden, Werkstatt, Inventar, Werkbank und Brennkessel.
## Alle Fenster liegen in hud.menu_root; Esc oder "Schließen" macht sie zu.

static func window(hud: Hud, title: String, width := 620.0) -> VBoxContainer:
	close_all(hud)
	var p := hud.panel(hud.menu_root)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.custom_minimum_size = Vector2(width, 0)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	p.add_child(outer)
	var head := HBoxContainer.new()
	outer.add_child(head)
	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 26)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var money := Label.new()
	money.text = "$%d" % GameState.money
	money.add_theme_color_override("font_color", Color(0.1, 0.45, 0.15))
	money.name = "Geld"
	head.add_child(money)
	var close := Button.new()
	close.text = "Schließen"
	close.pressed.connect(func(): close_all(hud))
	head.add_child(close)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(width - 30, 560 if width > 800 else 480)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 6)
	scroll.add_child(body)
	Hud._anchor(p, Control.PRESET_CENTER, 0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	return body


static func close_all(hud: Hud) -> void:
	for c in hud.menu_root.get_children():
		c.queue_free()
	hud._restore_mouse()
	var game := hud.get_parent()
	if game and game.get("player") and game.player.get("hand") and game.player.hand.has_method("lock_shoot"):
		game.player.hand.lock_shoot(0.22)


static func heading(body: VBoxContainer, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", Color(0.45, 0.25, 0.1))
	body.add_child(l)


static func row(body: VBoxContainer, text: String, button: String, cb: Callable, enabled := true) -> Button:
	var h := HBoxContainer.new()
	body.add_child(h)
	var l := Label.new()
	l.text = text
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.add_child(l)
	var b := Button.new()
	b.text = button
	b.disabled = not enabled
	b.custom_minimum_size.x = 140
	b.pressed.connect(func():
		Sfx.play_2d(body, Sfx.click(), -6.0)
		cb.call())
	h.add_child(b)
	return b


static func text(body: VBoxContainer, t: String, size := 16) -> Label:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	body.add_child(l)
	return l


# ------------------------------------------------------------------ Laden

static func shop(game: Node, id: String) -> void:
	if id == "gun":
		load("res://scripts/ui/weapon_shop_menu.gd").open(game)
		return
	var hud: Hud = game.hud
	var body := window(hud, Items.SHOP_NAMES.get(id, id))
	var reopen := func(): shop(game, id)
	if id == "pub":
		text(body, "\"Griaß di! Was darf's sein?\"  (Wirtin Bibi & Tschauli)")
		var story_line: String = game.missions.pub_talk_text()
		if not story_line.is_empty():
			row(body, story_line, "Reden", func():
				close_all(hud)
				game.missions.talk_to_pub())
	if id == "butcher":
		_butcher_sell_ui(game, body, hud, reopen)
	else:
		heading(body, "Kaufen")
		for item in Items.stock(id):
			var it := Items.info(item)
			var have := GameState.count(item)
			var unit_price: int = int(it.get("price", 0))
			var label := "%s  ($%d)" % [it.name, unit_price]
			if have > 0:
				label += "   hast: %d" % have
			var stackable: bool = str(it.get("kind", "")) != "weapon" and not (item in ["scope8", "binoculars", "flashlight", "knife"])
			if not stackable:
				row(body, label, "Kaufen", func():
					if Net.is_client():
						Net.economy_updated.connect(func(_m: String):
							if is_instance_valid(body):
								reopen.call(), CONNECT_ONE_SHOT)
						Net.request_buy(id, item, 1)
						return
					var err := GameState.buy(item)
					if err.is_empty():
						game.on_bought(item, id)
					else:
						hud.toast(err)
					reopen.call(), GameState.can_pay(unit_price))
			else:
				var max_q := mini(99, maxi(1, int(GameState.money / maxi(1, unit_price))))
				var qty := [1]
				var h := HBoxContainer.new()
				body.add_child(h)
				var lbl := Label.new()
				lbl.text = label
				lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				h.add_child(lbl)
				var minus_btn := Button.new()
				minus_btn.text = "-"
				minus_btn.custom_minimum_size.x = 34
				h.add_child(minus_btn)
				var qty_lbl := Label.new()
				qty_lbl.text = "1"
				qty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				qty_lbl.custom_minimum_size.x = 32
				h.add_child(qty_lbl)
				var plus_btn := Button.new()
				plus_btn.text = "+"
				plus_btn.custom_minimum_size.x = 34
				h.add_child(plus_btn)
				var buy_btn := Button.new()
				buy_btn.custom_minimum_size.x = 175
				var update_buy_ui := func():
					qty_lbl.text = str(qty[0])
					var cost: int = qty[0] * unit_price
					buy_btn.text = "Kaufen (%dx = $%d)" % [qty[0], cost]
					buy_btn.disabled = not GameState.can_pay(cost)
				minus_btn.pressed.connect(func():
					Sfx.play_2d(body, Sfx.click(), -8.0)
					qty[0] = maxi(1, qty[0] - 1)
					update_buy_ui.call())
				plus_btn.pressed.connect(func():
					Sfx.play_2d(body, Sfx.click(), -8.0)
					qty[0] = mini(max_q, qty[0] + 1)
					update_buy_ui.call())
				buy_btn.pressed.connect(func():
					Sfx.play_2d(body, Sfx.click(), -6.0)
					if Net.is_client():
						Net.economy_updated.connect(func(_m: String):
							if is_instance_valid(body):
								reopen.call(), CONNECT_ONE_SHOT)
						Net.request_buy(id, item, int(qty[0]))
						return
					var bought_n := 0
					for _i in qty[0]:
						var err := GameState.buy(item)
						if err.is_empty():
							game.on_bought(item, id)
							bought_n += 1
						else:
							hud.toast(err)
							break
					if bought_n > 1:
						hud.toast("%dx %s gekauft" % [bought_n, it.name], 2.0)
					reopen.call())
				update_buy_ui.call()
				h.add_child(buy_btn)
	var buys := Items.buys(id)
	var any := false
	for b in buys:
		var item_id: String = b[0]
		var unit_price: int = int(b[1])
		var inv_n := GameState.count(item_id)
		var carried_keg: bool = item_id == "moonshine_keg" and game.player.carrying != null and game.player.carrying.get_meta("kind", "") == "moonshine_keg"
		var total_n := inv_n if inv_n > 0 else (1 if carried_keg else 0)
		if total_n > 0:
			if not any:
				heading(body, "Verkaufen")
				any = true
			var qty := [total_n]
			var h := HBoxContainer.new()
			body.add_child(h)
			var lbl := Label.new()
			lbl.text = "%s  x%d  (je $%d)" % [Items.display(item_id), total_n, unit_price]
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			h.add_child(lbl)
			var sell_btn := Button.new()
			var update_sell_ui := func():
				sell_btn.text = "Verkaufen (%dx = $%d)" % [qty[0], qty[0] * unit_price]
			if total_n > 1:
				var minus_btn := Button.new()
				minus_btn.text = "-"
				minus_btn.custom_minimum_size.x = 34
				h.add_child(minus_btn)
				var qty_lbl := Label.new()
				qty_lbl.text = str(qty[0])
				qty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				qty_lbl.custom_minimum_size.x = 32
				h.add_child(qty_lbl)
				var plus_btn := Button.new()
				plus_btn.text = "+"
				plus_btn.custom_minimum_size.x = 34
				h.add_child(plus_btn)
				minus_btn.pressed.connect(func():
					qty[0] = maxi(1, qty[0] - 1)
					qty_lbl.text = str(qty[0])
					update_sell_ui.call())
				plus_btn.pressed.connect(func():
					qty[0] = mini(total_n, qty[0] + 1)
					qty_lbl.text = str(qty[0])
					update_sell_ui.call())
			update_sell_ui.call()
			sell_btn.custom_minimum_size.x = 175
			sell_btn.pressed.connect(func():
				var sell_q: int = qty[0]
				if inv_n > 0:
					if Net.is_client():
						Net.economy_updated.connect(func(_m: String):
							if is_instance_valid(body):
								reopen.call(), CONNECT_ONE_SHOT)
						Net.request_sell(id, item_id, mini(sell_q, inv_n))
						return
					GameState.sell(item_id, unit_price, mini(sell_q, inv_n))
				else:
					GameState.add_money(unit_price)
				if carried_keg and (inv_n == 0 or sell_q >= total_n) and is_instance_valid(game.player.carrying):
					game.player.carrying.queue_free()
					game.player.carrying = null
				game.on_sold(item_id, sell_q, id)
				reopen.call())
			h.add_child(sell_btn)
	if id == "bauhaus":
		heading(body, "Häuser für Saint Leonard (Bauplatz wird zugewiesen)")
		for i in Items.HOUSES.size():
			var h: Dictionary = Items.HOUSES[i]
			var owned := GameState.house >= 0
			row(body, "%s  ($%d)" % [h.name, h.price], "Gekauft" if owned else "Kaufen", func():
				game.buy_house(i)
				reopen.call(), not owned and GameState.can_pay(h.price))
	if id == "gas":
		text(body, "Tanken & Reparieren: mit dem Fahrzeug an die Tankstelle fahren und [F] drücken.", 14)


# ------------------------------------------------------------------ Werkstatt (entfernt)
static func garage(_game: Node) -> void:
	pass


# ------------------------------------------------------------------ Inventar und Werkbank

static func inventory(game: Node) -> void:
	var hud: Hud = game.hud
	var body := window(hud, "Rucksack und Ausrüstung", 900)
	var reopen := func(): inventory(game)
	var view := InventoryView.new()
	view.setup(game)
	view.action.connect(func(id, what): _inv_action(game, view, id, what))
	body.add_child(view)
	if game.inside_own_house(game.player.global_position):
		heading(body, "Werkbank (zu Hause)")
		for out_id in Items.RECIPES:
			var need: Dictionary = Items.RECIPES[out_id]
			var parts := []
			var ok := true
			for k in need:
				parts.append("%dx %s" % [need[k], Items.display(k)])
				if GameState.count(k) < need[k]:
					ok = false
			row(body, "%s  (aus %s)" % [Items.display(out_id), ", ".join(parts)], "Herstellen", func():
				for k in need:
					GameState.take(k, need[k])
				GameState.give(out_id)
				hud.toast("%s hergestellt" % Items.display(out_id))
				reopen.call(), ok)
	var at_home: bool = game.inside_own_house(game.player.global_position)
	row(body, "Kleiderschrank: Figur und Kleidung" + ("" if at_home else "  (nur zu Hause)"), "Öffnen", func(): game.open_wardrobe(), at_home)
	var s: Dictionary = GameState.stats
	text(body, "Strecke: Rehe %d, Wildschweine %d, Hasen %d, Bären %d   Gebrannt: %d Flaschen   Strafen: $%d" % [s.deer, s.boar, s.rabbit, s.bear, s.bottles, s.fines], 14)


static func _inv_action(game: Node, view: InventoryView, id: String, what: String) -> void:
	var hud: Hud = game.hud
	match what:
		"use":
			close_all(hud)
			game.use_item(id)
		"place":
			close_all(hud)
			game.start_placing(id)
		"wear":
			game.wear(id)
			inventory(game)
		"jerrycan":
			if game.truck_near(game.player.global_position, 6.0):
				game.use_jerrycan()
			else:
				hud.toast("Pickup ist nicht in der Nähe")
			inventory(game)
		"equip":
			if id in ["sniper", "pistol", "assault_rifle"]:
				game._select_slot(id, Items.display(id))
			view.queue_redraw()
		"drop":
			var total_cnt := GameState.count(id)
			if total_cnt <= 1:
				GameState.take(id, 1)
				hud.toast("%s weggeworfen" % Items.display(id))
				inventory(game)
			else:
				_drop_qty_dialog(game, id, total_cnt)


static func _drop_qty_dialog(game: Node, id: String, total_cnt: int) -> void:
	var hud: Hud = game.hud
	var body := window(hud, "%s wegwerfen" % Items.display(id), 460)
	text(body, "Vorhanden im Rucksack: %d Stk." % total_cnt, 16)
	var qty := [1]
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	body.add_child(h)
	var minus_btn := Button.new()
	minus_btn.text = "-"
	minus_btn.custom_minimum_size = Vector2(44, 38)
	h.add_child(minus_btn)
	var qty_lbl := Label.new()
	qty_lbl.text = "1"
	qty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	qty_lbl.custom_minimum_size.x = 46
	qty_lbl.add_theme_font_size_override("font_size", 18)
	h.add_child(qty_lbl)
	var plus_btn := Button.new()
	plus_btn.text = "+"
	plus_btn.custom_minimum_size = Vector2(44, 38)
	h.add_child(plus_btn)
	var drop_btn := Button.new()
	drop_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(drop_btn)
	var update_ui := func():
		qty_lbl.text = str(qty[0])
		drop_btn.text = "Wegwerfen (%dx)" % qty[0]
	minus_btn.pressed.connect(func():
		Sfx.play_2d(body, Sfx.click(), -8.0)
		qty[0] = maxi(1, qty[0] - 1)
		update_ui.call())
	plus_btn.pressed.connect(func():
		Sfx.play_2d(body, Sfx.click(), -8.0)
		qty[0] = mini(total_cnt, qty[0] + 1)
		update_ui.call())
	drop_btn.pressed.connect(func():
		Sfx.play_2d(body, Sfx.click(), -6.0)
		var q: int = qty[0]
		if GameState.take(id, q):
			hud.toast("%dx %s weggeworfen" % [q, Items.display(id)])
		inventory(game))
	update_ui.call()
	row(body, "Gesamten Stapel wegwerfen", "Alle (%d)" % total_cnt, func():
		if GameState.take(id, total_cnt):
			hud.toast("%dx %s weggeworfen" % [total_cnt, Items.display(id)])
		inventory(game))
	row(body, "Zurück zum Rucksack", "Abbrechen", func(): inventory(game))


# ------------------------------------------------------------------ Brennkessel

static func still(game: Node, entry: Dictionary) -> void:
	if entry.get("permanent", false):
		_permanent_still_menu(game, entry)
		return
	var hud: Hud = game.hud
	var body := window(hud, "Brennkessel", 560)
	var d: Dictionary = entry.data
	var reopen := func(): still(game, entry)
	var legacy := not d.has("has_pot") and not d.has("has_condenser")
	var has_pot: bool = bool(d.get("has_pot", legacy))
	var has_cond: bool = bool(d.get("has_condenser", legacy))
	if not has_pot or not has_cond:
		text(body, "Brennanlage aufbauen: Für den Betrieb werden Kupferkessel (Teil 1) und Kühlfässer & Rohre (Teil 2) benötigt.")
		if not has_pot:
			row(body, "Kupferkessel (Teil 1) montieren", "Verbaut", func():
				if GameState.take("still_pot"):
					d.has_pot = true
					game.placed_changed(entry)
				reopen.call(), GameState.has("still_pot"))
		if not has_cond:
			row(body, "Kühlfässer & Rohre (Teil 2) anbauen", "Anbauen", func():
				if GameState.take("still_condenser"):
					d.has_condenser = true
					game.placed_changed(entry)
				reopen.call(), GameState.has("still_condenser"))
		row(body, "Anlage abbauen (verbaute Teile zurück ins Inventar)", "Abbauen", func():
			if has_pot:
				GameState.give("still_pot")
			if has_cond:
				GameState.give("still_condenser")
			Net.request_remove(int(entry.uid))
			close_all(hud))
		return
	var mash: String = d.get("mash", "")
	var ready_mash: String = d.get("ready_mash", "")
	if not ready_mash.is_empty():
		text(body, "Der Brand ist fertig! Fülle den Schwarzgebrannten in einen leeren 10-l-Bottich ab.")
		row(body, "In 10-l-Moonshine-Bottich abfüllen (benötigt 1x Leerer 10-l-Bottich)", "10-l-Bottich", func():
			if not GameState.take("empty_keg"):
				return
			GameState.give("moonshine_keg", 1)
			GameState.stats.bottles += 10
			d.ready_mash = ""
			game.placed_changed(entry)
			game.missions.event("brewed", {bottles = 10})
			if game.car and is_instance_valid(game.car) and game.car.global_position.distance_to(game.player.global_position) <= 8.0 and game.car.has_space():
				var keg := Placeables.model("moonshine_keg")
				keg.set_meta("kind", "moonshine_keg")
				game.car.load_cargo(keg)
				hud.toast("10-l-Bottich abgefüllt & auf den Pickup geladen!", 3.5)
			else:
				hud.toast("10-l-Moonshine-Bottich abgefüllt!", 3.0)
			close_all(hud), GameState.has("empty_keg"))
		return
	if mash.is_empty():
		text(body, "Brand starten: Benötigt 1x Maische (Ansatz) und 1x Brennholz.")
		row(body, "Brennvorgang starten (1x Maische + 1x Brennholz)", "Feuer entfachen", func():
			if GameState.take("mash") and GameState.take("firewood"):
				d.mash = "mash"
				d.temp = 20.0
				d.progress = 0.0
				game.placed_changed(entry)
			reopen.call(), GameState.has("mash") and GameState.has("firewood"))
		row(body, "Brennanlage abbauen (Teil 1 & 2 zurück ins Inventar)", "Abbauen", func():
			GameState.give("still_pot")
			GameState.give("still_condenser")
			Net.request_remove(int(entry.uid))
			close_all(hud))
		return
	text(body, "Brennvorgang läuft: Halte die Temperatur im grünen Bereich (78 bis 92 °C).\nÜber 100 °C fliegt der Kessel in die Luft!")
	var temp_l := text(body, "", 22)
	var bar := ProgressBar.new()
	bar.max_value = 120
	bar.show_percentage = false
	bar.custom_minimum_size.y = 26
	body.add_child(bar)
	var prog := ProgressBar.new()
	prog.show_percentage = false
	prog.custom_minimum_size.y = 18
	body.add_child(prog)
	var heat := Button.new()
	heat.text = "Feuer schüren (gedrückt halten)"
	heat.custom_minimum_size.y = 60
	body.add_child(heat)
	var timer := Timer.new()
	timer.wait_time = 0.05
	timer.autostart = true
	body.add_child(timer)
	var over := [0.0]
	timer.timeout.connect(func():
		var dt := 0.05
		var hot: bool = heat.button_pressed
		d.temp = float(d.temp) + (22.0 if hot else -9.0) * dt + randf_range(-0.6, 0.6)
		d.temp = clampf(float(d.temp), 15.0, 130.0)
		var t: float = d.temp
		var limit := 100.0 if mash == "fruit" else 96.0
		if t >= 78.0 and t <= 92.0:
			d.progress = float(d.progress) + dt / 30.0
		if t > limit:
			over[0] += dt
		else:
			over[0] = maxf(0.0, over[0] - dt)
		temp_l.text = "%d °C" % int(t)
		temp_l.add_theme_color_override("font_color", Color(0.1, 0.55, 0.15) if t >= 78.0 and t <= 92.0 else (Color(0.85, 0.1, 0.05) if t > 92.0 else Hud.INK))
		bar.value = t
		prog.value = float(d.progress) * 100.0
		if over[0] > 2.5:
			timer.stop()
			d.mash = ""
			d.progress = 0.0
			game.placed_changed(entry)
			close_all(hud)
			game.still_explode(entry)
		elif float(d.progress) >= 1.0:
			timer.stop()
			d.ready_mash = mash
			d.mash = ""
			d.progress = 0.0
			game.placed_changed(entry)
			reopen.call())


static func _permanent_still_menu(game: Node, entry: Dictionary) -> void:
	var hud: Hud = game.hud
	var body := window(hud, "Popcorn Sutton Brennerei (50 l · Vollautomatik)", 600)
	var d: Dictionary = entry.data
	var reopen := func(): _permanent_still_menu(game, entry)
	var cap := int(d.get("max_kegs", 5))
	var dur := maxf(1.0, float(d.get("batch_duration", 45.0)))
	var left := int(d.get("batches_left", 0))
	var ready_kegs := int(d.get("ready_kegs", 0))

	var tap_kegs := func(amount: int):
		var tapped := 0
		var loaded := 0
		for _i in amount:
			if int(d.get("ready_kegs", 0)) <= 0 or not GameState.take("empty_keg"):
				break
			GameState.give("moonshine_keg", 1)
			GameState.stats.bottles += 10
			d["ready_kegs"] = int(d["ready_kegs"]) - 1
			game.missions.event("brewed", {bottles = 10})
			tapped += 1
			if game.car and is_instance_valid(game.car) and game.car.global_position.distance_to(game.player.global_position) <= 8.0 and game.car.has_space():
				var keg := Placeables.model("moonshine_keg")
				keg.set_meta("kind", "moonshine_keg")
				game.car.load_cargo(keg)
				loaded += 1
		if tapped > 0:
			game.placed_changed(entry)
			if loaded > 0:
				hud.toast("%d× 10-l-Bottich abgefüllt (%d auf den Pickup geladen)!" % [tapped, loaded], 3.5)
			else:
				hud.toast("%d× 10-l-Moonshine-Bottich abgefüllt!" % tapped, 3.0)
		reopen.call()

	if ready_kegs > 0:
		var empty_kegs := GameState.count("empty_keg")
		text(body, "Abfüllbereit: %d× 10-l-Bottich (%d l)  |  Leere 10-l-Bottiche: %d" % [ready_kegs, ready_kegs * 10, empty_kegs], 17)
		row(body, "1× 10-l-Moonshine-Bottich abfüllen (benötigt 1× Leerer 10-l-Bottich)", "1× 10-l-Bottich", func():
			tap_kegs.call(1), empty_kegs >= 1)
		if ready_kegs > 1:
			var max_tap := mini(ready_kegs, empty_kegs)
			row(body, "Alle verfügbaren abfüllen (%d× 10-l-Bottich)" % maxi(1, max_tap), "Alle (%d)" % maxi(1, max_tap), func():
				tap_kegs.call(max_tap), max_tap >= 1)

	if left > 0:
		text(body, "Vollautomatik läuft stabil bei 85 °C (explosionssicher — du kannst das Menü schließen und weiterlaufen).\nAlle %d Sek. wird 1× 10-l-Bottich fertig." % int(dur))
		var status_l := text(body, "", 18)
		status_l.add_theme_color_override("font_color", Color(0.1, 0.55, 0.15))
		var prog := ProgressBar.new()
		prog.max_value = 100.0
		prog.show_percentage = false
		prog.custom_minimum_size.y = 22
		body.add_child(prog)
		var timer := Timer.new()
		timer.wait_time = 0.25
		timer.autostart = true
		body.add_child(timer)
		var last_ready := [ready_kegs]
		var last_left := [left]
		var update_ui := func():
			var cur_left := int(d.get("batches_left", 0))
			var cur_ready := int(d.get("ready_kegs", 0))
			if cur_ready != last_ready[0] or cur_left != last_left[0]:
				timer.stop()
				reopen.call()
				return
			var el := clampf(float(d.get("batch_elapsed", 0.0)), 0.0, dur)
			var rem := int(ceil(dur - el))
			status_l.text = "85 °C · Nächster 10-l-Bottich in %d s  (noch %d× 10 l im Kessel)" % [rem, cur_left]
			prog.value = (el / dur) * 100.0
		update_ui.call()
		timer.timeout.connect(update_ui)
		return

	if ready_kegs == 0:
		var mash_cnt := GameState.count("mash")
		var wood_cnt := GameState.count("firewood")
		text(body, "Große Steinofen-Brennerei (%d× Volumen, vollautomatisch, explosionssicher).\nAlle %d Sek. wird 1× 10-l-Bottich fertig (insgesamt %d× 10 l = %d Liter)." % [cap, int(dur), cap, cap * 10])
		text(body, "Dein Vorrat: Maische %d / %d  |  Brennholz %d / %d" % [mash_cnt, cap, wood_cnt, cap])
		row(body, "Vollautomatik-Brand starten (%d× Maische + %d× Brennholz → %d× 10 l)" % [cap, cap, cap], "Automatik starten", func():
			if GameState.count("mash") >= cap and GameState.count("firewood") >= cap:
				if GameState.take("mash", cap) and GameState.take("firewood", cap):
					d["mash"] = "mash"
					d["batches_left"] = cap
					d["batch_elapsed"] = 0.0
					d["ready_kegs"] = 0
					game.placed_changed(entry)
			reopen.call(), mash_cnt >= cap and wood_cnt >= cap)


static func bottling_table(game: Node, entry: Dictionary) -> void:
	var hud: Hud = game.hud
	var body := window(hud, "Abfülltisch", 560)
	var carried_keg: Node3D = game.player.carrying if (game.player.carrying != null and game.player.carrying.get_meta("kind", "") == "moonshine_keg") else null
	var keg_car: Node3D = null
	if game.car and is_instance_valid(game.car) and game.car.global_position.distance_to(game.player.global_position) <= 8.0:
		for n in game.car.cargo:
			if n.get_meta("kind", "") == "moonshine_keg":
				keg_car = n
				break
	var has_keg: bool = GameState.has("moonshine_keg") or keg_car != null or carried_keg != null
	var empty_bottles := GameState.count("empty_bottle")
	text(body, "Schütte einen 10-l-Moonshine-Bottich (in der Hand, im Inventar oder auf Pickup in 8 m Nähe) in 10 leere Flaschen um.\nVorhanden: %s | Leere Flaschen: %d / 10" % ["10-l-Bottich bereit" if has_keg else "kein Bottich", empty_bottles])
	row(body, "10-l-Bottich in 10 Flaschen abfüllen (+1x Leerer Bottich zurück)", "Abfüllen", func():
		if not GameState.take("empty_bottle", 10):
			return
		if GameState.has("moonshine_keg"):
			GameState.take("moonshine_keg", 1)
		if carried_keg != null and is_instance_valid(carried_keg):
			carried_keg.queue_free()
			game.player.carrying = null
		if keg_car != null and is_instance_valid(keg_car):
			game.car.cargo.erase(keg_car)
			keg_car.queue_free()
		GameState.give("moonshine", 10)
		GameState.give("empty_keg", 1)
		close_all(hud)
		hud.toast("10 Flaschen Schwarzgebrannter abgefüllt (+1x Leerer Bottich zurück)!", 3.5), has_keg and empty_bottles >= 10)
	row(body, "Abfülltisch abbauen (zurück ins Inventar)", "Abbauen", func():
		game.pick_up_placed(entry)
		close_all(hud))


# ------------------------------------------------------------------ Einstellungen

## Schieberegler und Schalter für Settings (im Hauptmenü und im Pausemenü)
static func settings_ui(body: Control) -> void:
	var slider := func(label: String, key: String, lo: float, hi: float, stp: float, fmt: String):
		var h := HBoxContainer.new()
		body.add_child(h)
		var l := Label.new()
		l.text = label
		l.custom_minimum_size.x = 190
		h.add_child(l)
		var s := HSlider.new()
		s.min_value = lo
		s.max_value = hi
		s.step = stp
		s.value = float(Settings.get_v(key))
		s.custom_minimum_size = Vector2(220, 24)
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(s)
		var v := Label.new()
		v.text = fmt % s.value
		v.custom_minimum_size.x = 60
		h.add_child(v)
		s.value_changed.connect(func(x):
			v.text = fmt % x
			Settings.set_v(key, x))
	var toggle := func(label: String, key: String):
		var c := CheckBox.new()
		c.text = label
		c.button_pressed = bool(Settings.get_v(key))
		c.add_theme_color_override("font_color", Hud.INK)
		c.add_theme_color_override("font_pressed_color", Hud.INK)
		c.add_theme_color_override("font_hover_color", Hud.INK)
		c.toggled.connect(func(on): Settings.set_v(key, on))
		body.add_child(c)
	slider.call("Mausempfindlichkeit", "sensitivity", 0.2, 3.0, 0.05, "%.2f")
	toggle.call("Maus invertieren (oben/unten)", "invert_y")
	slider.call("Sichtfeld (FOV)", "fov", 55.0, 100.0, 1.0, "%d°")
	slider.call("Gesamtlautstärke", "volume", 0.0, 1.0, 0.05, "%.2f")
	slider.call("SFX-Lautstärke", "sfx_volume", 0.0, 1.0, 0.05, "%.2f")
	slider.call("Ambience-Lautstärke", "ambience_volume", 0.0, 1.0, 0.05, "%.2f")
	slider.call("Voice-Lautstärke", "voice_volume", 0.0, 1.0, 0.05, "%.2f")
	slider.call("Radio-Lautstärke", "radio_volume", 0.0, 1.0, 0.05, "%.2f")
	toggle.call("Vollbild", "fullscreen")
	toggle.call("VSync", "vsync")
	slider.call("Auflösung (Skalierung)", "render_scale", 0.5, 1.0, 0.05, "%.2f")
	slider.call("Schatten (0 aus, 2 hoch)", "shadows", 0.0, 2.0, 1.0, "%d")
	slider.call("Sichtweite Bäume", "view_distance", 0.4, 1.5, 0.05, "%.2f")


static func _butcher_sell_ui(game: Node, body: VBoxContainer, _hud: Hud, reopen: Callable) -> void:
	text(body, "GASTON: \"You bring me something to cook, oui?\"")
	text(body, "Tipp: Wild einfach in den roten Kreis legen oder hier vom Pickup verkaufen!")
	heading(body, "Wild-Verkauf (Hand & Pickup)")
	var entries: Array = []
	var ppos: Vector3 = game.player.global_position
	if game.player.carrying is Carcass:
		entries.append({c = game.player.carrying, holder = game.player, src = "In der Hand"})
	if game.car and game.car.global_position.distance_to(ppos) < 25.0:
		for n in game.car.cargo:
			if n is Carcass:
				entries.append({c = n, holder = game.car, src = "Pickup"})

	if entries.is_empty():
		text(body, "Bring erlegte Tiere her! (Per Hand tragen oder auf Pickup laden)")
		heading(body, "GASTON Preisliste")
		for pair in [
			["Reh / Hirsch", 300], ["Wildschwein", 220], ["Mutanten-Hase", 120],
			["Hase", 25], ["Braunbär", 450], ["Riesenhirsch", 650], ["Bigfoot", 1000]
		]:
			text(body, "  • %s: $%d" % [pair[0], pair[1]])
	else:
		var total := 0
		for e in entries:
			var c: Carcass = e.c
			var val := c.sell_value()
			total += val
			var label := "%s (%.0f kg, %s)  —  $%d" % [c.display_name(), c.mass, e.src, val]
			row(body, label, "Einzeln verkaufen", func():
				game.sell_single_carcass(c, e.holder)
				reopen.call())
		row(body, "Gesamte Ladung (%d Stück)" % entries.size(), "Alle verkaufen (+$%d)" % total, func():
			game.sell_truck_cargo()
			reopen.call())
