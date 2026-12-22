class_name Economy
extends RefCounted
## Server-autoritäre Validierungslogik für Kauf, Verkauf, Spieler-Überweisungen und Tod-Abzug.
## Ohne Autoload-Abhängigkeit, damit sie direkt in Unit-Tests läuft.

const DEATH_CASH_LOSS_RATE: float = 0.10
const MAX_BUY_QTY: int = 99
const IMPORTANT_NPC_PENALTY: int = 1000
const IMPORTANT_NPCS: Array[String] = [
	"Hubert",
	"Wirtin Bibi",
	"Tschauli",
	"Kommandant Freddy Galle",
	"Nolte",
	"Fleischer Franz",
	"Tankwart Dejan",
	"Tankwart Willy",
	"Büchsenmacher Toni",
	"Kassiererin Susi",
	"Bauhaus-Verkäufer Kinke",
	"Autohändler Rudi",
	"GASTON",
	"Gunsmith",
]


static func validate_buy(wallet: int, item_id: String, shop_id: String, qty: int) -> Dictionary:
	if qty < 1 or qty > MAX_BUY_QTY:
		return {ok = false, error = "Ungültige Menge"}
	if not Items.ITEMS.has(item_id):
		return {ok = false, error = "Unbekannter Gegenstand"}
	var it: Dictionary = Items.ITEMS[item_id]
	if not shop_id.is_empty():
		var shops: Variant = it.get("shops", [])
		if not (shops is Array) or not (shop_id in (shops as Array)):
			return {ok = false, error = "Hier nicht erhältlich"}
	var unit_price: int = int(it.get("price", 0))
	if not shop_id.is_empty() and unit_price <= 0:
		return {ok = false, error = "Nicht verkäuflich"}
	var total_cost: int = unit_price * qty
	if wallet < total_cost:
		return {ok = false, error = "Zu wenig Geld ($%d benötigt)" % total_cost}
	var gives_qty: int = int(it.get("gives", 1)) * qty
	return {
		ok = true,
		error = "",
		total_cost = total_cost,
		gives_qty = gives_qty,
		new_wallet = wallet - total_cost,
	}


static func validate_sell(inv: Dictionary, item_id: String, shop_id: String, qty: int) -> Dictionary:
	if qty < 1:
		return {ok = false, error = "Ungültige Menge"}
	if not Items.ITEMS.has(item_id):
		return {ok = false, error = "Unbekannter Gegenstand"}
	var it: Dictionary = Items.ITEMS[item_id]
	var sell_map: Variant = it.get("sell", {})
	if not (sell_map is Dictionary) or not (sell_map as Dictionary).has(shop_id):
		return {ok = false, error = "Dieser Laden kauft das nicht an"}
	var have: int = int(inv.get(item_id, 0))
	if have < qty:
		return {ok = false, error = "Nicht genug im Inventar"}
	var unit_price: int = int((sell_map as Dictionary)[shop_id])
	var payout: int = unit_price * qty
	return {
		ok = true,
		error = "",
		payout = payout,
		sold_qty = qty,
		remaining = have - qty,
	}


static func validate_transfer(sender_wallet: int, amount: int) -> Dictionary:
	if amount <= 0:
		return {ok = false, error = "Betrag muss größer als 0 sein"}
	if sender_wallet < amount:
		return {ok = false, error = "Zu wenig Geld"}
	return {
		ok = true,
		error = "",
		new_sender_wallet = sender_wallet - amount,
	}


static func death_cash_loss(wallet: int) -> int:
	return int(floor(float(maxi(wallet, 0)) * DEATH_CASH_LOSS_RATE))


static func is_important_npc(npc_name: String) -> bool:
	var needle: String = npc_name.strip_edges().to_lower()
	if needle.is_empty():
		return false
	for candidate: String in IMPORTANT_NPCS:
		if candidate.to_lower() == needle:
			return true
	return false


static func apply_npc_penalty(wallet: int) -> int:
	return maxi(0, wallet - IMPORTANT_NPC_PENALTY)
