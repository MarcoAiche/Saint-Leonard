class_name ChestMenu
extends RefCounted
## Truhe: Dinge aus dem Rucksack einlagern und wieder herausnehmen.
## storage ist ein Dictionary id -> Anzahl (eingebaute Truhe: GameState.house_chest,
## aufgestellte Truhen: data.items des Eintrags). on_change wird nach jeder Änderung aufgerufen.

static func open(game: Node, title: String, storage: Dictionary, on_change: Callable) -> void:
	var hud: Hud = game.hud
	var body := Menus.window(hud, title, 720)
	var reopen := func(): open(game, title, storage, on_change)
	Menus.heading(body, "In der Truhe")
	if storage.is_empty():
		Menus.text(body, "Leer.", 14)
	var stored := storage.keys()
	stored.sort()
	for id in stored:
		var n := int(storage[id])
		_qty_transfer_row(body, "%s  x%d" % [Items.display(id), n], n, "Herausnehmen", func(q: int):
			GameState.give(id, q)
			var rem := n - q
			if rem <= 0:
				storage.erase(id)
			else:
				storage[id] = rem
			on_change.call()
			reopen.call())
	Menus.heading(body, "Im Rucksack")
	var ids := GameState.inv.keys()
	ids.sort()
	for key in ids:
		var id := str(key)
		if id in ["bolt_action", "sniper", "knife"]:
			continue  # Ausrüstung bleibt am Mann
		var n := GameState.count(id)
		_qty_transfer_row(body, "%s  x%d" % [Items.display(id), n], n, "Einlagern", func(q: int):
			if GameState.take(id, q):
				storage[id] = int(storage.get(id, 0)) + q
				on_change.call()
			reopen.call())


static func _qty_transfer_row(body: VBoxContainer, label_txt: String, max_n: int, verb: String, on_apply: Callable) -> void:
	if max_n <= 1:
		Menus.row(body, label_txt, verb, func(): on_apply.call(1))
		return
	var qty := [1]
	var h := HBoxContainer.new()
	body.add_child(h)
	var lbl := Label.new()
	lbl.text = label_txt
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
	var action_btn := Button.new()
	action_btn.custom_minimum_size.x = 155
	var update_ui := func():
		qty_lbl.text = str(qty[0])
		action_btn.text = "%s (%dx)" % [verb, qty[0]]
	minus_btn.pressed.connect(func():
		Sfx.play_2d(body, Sfx.click(), -8.0)
		qty[0] = maxi(1, qty[0] - 1)
		update_ui.call())
	plus_btn.pressed.connect(func():
		Sfx.play_2d(body, Sfx.click(), -8.0)
		qty[0] = mini(max_n, qty[0] + 1)
		update_ui.call())
	action_btn.pressed.connect(func():
		Sfx.play_2d(body, Sfx.click(), -6.0)
		on_apply.call(qty[0]))
	update_ui.call()
	h.add_child(action_btn)
	var all_btn := Button.new()
	all_btn.text = "Alle (%d)" % max_n
	all_btn.custom_minimum_size.x = 84
	all_btn.pressed.connect(func():
		Sfx.play_2d(body, Sfx.click(), -6.0)
		on_apply.call(max_n))
	h.add_child(all_btn)
