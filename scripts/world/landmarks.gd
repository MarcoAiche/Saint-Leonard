class_name Landmarks
extends Node3D
## Spielorte aus dem Konzept, gesetzt auf die echte Karte:
##  - Saint Leonard (Heimatdorf: Riegersdorf + St. Leonhard) mit Gasthaus Pirtscher, Werkstatt und 10 Bauplätzen
##  - Tankstelle auf halbem Weg (echte Tankstelle bei Hart, an der Gail)
##  - die Stadt Villach im Nordosten: Bauhaus, Supermarkt, Waffengeschäft, Fleischerei und Polizei in
##    den echten Gebäuden (OSM-Namen in CITY_SHOPS, Issue #17)
##  - Polizeikontrolle an der Hauptstraße vor der Stadt
## Alles wird beim Start aus den Weltdaten berechnet (gleiches Ergebnis bei jedem Start).

const CITY_PLACE := "Villach"
const HOME_PLACE := "Sankt Leonhard bei Siebenbrünn"
const PUB_NAME := "Gasthaus Pirtscher"
const GAS_POI := "Eni Austria GmbH"
const SHOP_ORDER := ["bauhaus", "super", "gun", "butcher", "police"]
## Echte Läden in Villach: OSM-Name und ungefähre Lage in Kartenmetern (vor MAP_SCALE), damit bei
## gleichnamigen Orten (z. B. zwei Interspar) der richtige gewählt wird
const CITY_SHOPS := {
	"bauhaus": ["Baumarkt", Vector2(4345, -4565)],
	"super": ["Supermarkt", Vector2(4345, -4735)],
	"gun": ["Waffengeschäft", Vector2(4435, -4760)],
	"butcher": ["Fleischerei", Vector2(4435, -4540)],
	"police": ["Polizei", Vector2(4255, -4685)],
}
const SHOP_SIGNS := {
	"bauhaus": ["BAUHAUS", Color(0.85, 0.10, 0.10)],
	"super": ["SUPERMARKT", Color(0.95, 0.75, 0.10)],
	"gun": ["WAFFEN & JAGD", Color(0.20, 0.35, 0.20)],
	"butcher": ["FLEISCHEREI", Color(0.70, 0.15, 0.15)],
	"police": ["POLIZEI", Color(0.15, 0.30, 0.65)],
}
const SHOP_SCENE_NAMES := {
	"bauhaus": "Bauhaus",
	"super": "Supermarkt",
	"gun": "Waffengeschaeft",
	"butcher": "Fleischerei",
	"police": "Polizei",
}

var world: WorldBuilder
var game: Node
var city_center := Vector2.ZERO
var home_center := Vector2.ZERO
var pub := {}  # {pos: Vector3, door: Vector3}
var gas := {}  # {pos: Vector3, pumps: [Vector3], shop: Vector3}
var garage := {}  # {pos: Vector3, yaw, door: Vector3}
var dealer := {}  # Autohaus Villach: {pos: Vector3, yaw, door: Vector3, bay: Vector3}
var shops := {}  # id -> {pos: Vector3, door: Vector3, yaw}
var plots: Array = []  # [{pos: Vector3, yaw, size: Vector2, idx}]
var checkpoint := {}  # {pos: Vector3, dir: Vector2}
var spawn := {}  # {pos: Vector3, yaw, car_pos: Vector3, car_dir: Vector3}
var atv_spawn := {}  # {pos: Vector3, yaw: float}
var caravan_pos := Vector3.ZERO
var butcher_zones: Array = []  # [{pos: Vector3, ring: MeshInstance3D, fill: MeshInstance3D}]

var _bld_grid := {}  # Gebäude-Mittelpunkte zum schnellen Prüfen freier Flächen
var _rng := RandomNumberGenerator.new()


func setup(w: WorldBuilder, g: Node) -> void:
	world = w
	game = g
	_rng.seed = 4711
	_index_buildings()
	city_center = _place_pos(CITY_PLACE, Vector2(4345, -4650) * WorldBuilder.MAP_SCALE)
	home_center = _place_pos(HOME_PLACE, Vector2(1170, 10))
	_find_pub()
	_find_city_shops()
	_find_dealer()
	_find_gas_station()
	_find_garage()
	_find_plots()
	_find_checkpoint()
	_build_props()
	_setup_jagdwagen_campfire()


func _place_pos(place_name: String, fallback: Vector2) -> Vector2:
	for pl in world.data.places:
		if pl.name == place_name:
			return Vector2(pl.pos[0], pl.pos[1])
	return fallback


func v3(p: Vector2, lift := 0.0) -> Vector3:
	return Vector3(p.x, world.height_at(p.x, p.y) + lift, p.y)


# ------------------------------------------------------------------ freie Flächen

func _index_buildings() -> void:
	for b in world.data.buildings:
		var poly := WorldBuilder.to_v2_array(b.pts)
		var c := Vector2.ZERO
		for p in poly:
			c += p / poly.size()
		var r := 0.0
		for p in poly:
			r = maxf(r, p.distance_to(c))
		var key := Vector2i(floori(c.x / 50.0), floori(c.y / 50.0))
		if not _bld_grid.has(key):
			_bld_grid[key] = []
		_bld_grid[key].append([c, r, b])


func buildings_near(p: Vector2, radius: float) -> Array:
	var out := []
	var k := Vector2i(floori(p.x / 50.0), floori(p.y / 50.0))
	for dx in range(-2, 3):
		for dz in range(-2, 3):
			for e in _bld_grid.get(k + Vector2i(dx, dz), []):
				if e[0].distance_to(p) - e[1] < radius:
					out.append(e)
	return out


## Freier, flacher Platz neben einer Straße. Gibt {} zurück, wenn nichts passt.
func find_spot(center: Vector2, r_min: float, r_max: float, half: float, max_tier := 2, tries := 400, avoid: Array = []) -> Dictionary:
	for t in tries:
		var a := _rng.randf() * TAU
		var d := _rng.randf_range(r_min, r_max)
		var p := center + Vector2(cos(a), sin(a)) * d
		if world.border_distance(p) < 60.0:
			continue
		var kind := world.kind_at(p.x, p.y)
		if kind in ["water", "forest", "industrial", "cemetery", "parking"]:
			continue
		if world.slope_at(p.x, p.y) > 0.12:
			continue
		var road := world.road_info(p, 40.0)
		if road.tier == 0 or road.tier > max_tier or road.dist < half + 3.0 or road.dist > half + 22.0:
			continue
		if not buildings_near(p, half + 6.0).is_empty():
			continue
		var bad := false
		for q in avoid:
			if q.distance_to(p) < half * 2.0 + 14.0:
				bad = true
				break
		if bad:
			continue
		# Fläche frei von Straßen
		var ok := true
		for c in [Vector2(half, half), Vector2(-half, half), Vector2(half, -half), Vector2(-half, -half)]:
			if world.road_info(p + c, 2.0).tier != 0:
				ok = false
		if not ok:
			continue
		var to_road: Vector2 = (road.pos - p).normalized()
		return {pos = p, yaw = atan2(to_road.x, to_road.y), road = road}
	return {}


# ------------------------------------------------------------------ Orte suchen

func _get_marker(marker_name: String) -> Marker3D:
	if game != null and game.has_method("get_map_marker"):
		return game.get_map_marker(marker_name)
	return null


func _get_shop_node(node_name: String) -> Node3D:
	if game != null:
		return game.get_node_or_null("WorldOverlays/Shops/" + node_name) as Node3D
	return null


func _find_pub() -> void:
	var p := world.poi_position(PUB_NAME)
	var road := world.nearest_road(p, ["residential", "unclassified", "tertiary", "primary", "service"])
	var door: Vector2 = p + (road.pos - p).normalized() * 5.0
	for e in buildings_near(p, 2.0):
		door = _door_point(e[2], road.pos)
	pub = {pos = v3(p), door = v3(door)}
	var gasthaus_m := _get_marker("Gasthaus")
	if gasthaus_m != null:
		pub.door = gasthaus_m.global_position
	var side := Vector2(-road.dir.y, road.dir.x)
	if side.dot(p - road.pos) < 0:
		side = -side
	var pp: Vector2 = road.pos + side * 1.5
	var cp: Vector2 = road.pos + road.dir * 7.0 - side * 1.2
	spawn = {pos = v3(pp, 0.5), car_pos = Vector3(cp.x, 0, cp.y), car_dir = Vector3(road.dir.x, 0, road.dir.y), look = (cp - pp).normalized()}
	var player_m := _get_marker("PlayerSpawn")
	if player_m != null:
		spawn.pos = player_m.global_position
	var car_m := _get_marker("CarSpawn")
	if car_m == null:
		car_m = _get_marker("TruckSpawn")
	if car_m != null:
		spawn.car_pos = car_m.global_position
		var cyaw := car_m.global_rotation.y
		spawn.car_dir = Vector3(sin(cyaw), 0.0, cos(cyaw))
	if player_m != null or car_m != null:
		var look2 := Vector2(spawn.car_pos.x - spawn.pos.x, spawn.car_pos.z - spawn.pos.z)
		if look2.length_squared() > 0.01:
			spawn.look = look2.normalized()


## Punkt am Gebäuderand, der einer Straße am nächsten ist (dort ist die Tür)
func _door_point(b: Dictionary, toward: Vector2) -> Vector2:
	var poly := WorldBuilder.to_v2_array(b.pts)
	var best := poly[0]
	for k in poly.size():
		var q := Geometry2D.get_closest_point_to_segment(toward, poly[k], poly[(k + 1) % poly.size()])
		if q.distance_to(toward) < best.distance_to(toward):
			best = q
	return best


## Läden in ihre echten Gebäude in Villach setzen; fehlt eines, sucht _find_city_shops_generic
## wie früher große Gebäude rund um die Stadt
func _find_city_shops() -> void:
	var used: Array[Vector2] = []
	var sum := Vector2.ZERO
	for id in SHOP_ORDER:
		var info: Array = CITY_SHOPS[id]
		var hint: Vector2 = info[1] * WorldBuilder.MAP_SCALE
		var p := Vector2.INF
		for poi in world.data.pois:
			if poi.name != info[0]:
				continue
			var q := Vector2(poi.pos[0], poi.pos[1])
			if p == Vector2.INF or q.distance_to(hint) < p.distance_to(hint):
				p = q
		if p == Vector2.INF or p.distance_to(hint) > 400.0:
			continue
		# Gebäude, in dem der Ort liegt (oder das nächste)
		var best: Array = []
		var best_d := INF
		for e in buildings_near(p, 60.0):
			var poly := WorldBuilder.to_v2_array(e[2].pts)
			var d: float = 0.0 if Geometry2D.is_point_in_polygon(p, poly) else e[0].distance_to(p)
			if d < best_d:
				best_d = d
				best = e
		if best.is_empty() or best_d > 40.0:
			continue
		var c: Vector2 = best[0]
		var road := world.road_info(c, 80.0)
		if road.tier == 0:
			continue
		var door := _door_point(best[2], road.pos)
		var out: Vector2 = (road.pos - door).normalized()
		shops[id] = {pos = v3(c), door = v3(door + out * 1.5), yaw = atan2(out.x, out.y), wall = door, height = float(best[2].wall)}
		used.append(c)
		sum += c
	if not used.is_empty():
		city_center = sum / used.size()
	if shops.size() < SHOP_ORDER.size():
		_find_city_shops_generic(used)
	var shop_markers := {"super": "Supermarkt", "bauhaus": "Baumarkt"}
	for sid in shop_markers:
		var sm := _get_marker(shop_markers[sid])
		if sm != null and shops.has(sid):
			shops[sid].door = sm.global_position
			shops[sid].yaw = sm.global_rotation.y
	for id in SHOP_SCENE_NAMES:
		var sn := _get_shop_node(SHOP_SCENE_NAMES[id])
		if sn != null:
			var syaw := sn.global_rotation.y
			var sdir := Vector2(sin(syaw), cos(syaw))
			var sp2 := Vector2(sn.global_position.x, sn.global_position.z)
			shops[id] = {
				pos = sn.global_position,
				door = sn.global_transform * Vector3(0, 0, 10.5),
				yaw = syaw,
				wall = sp2 + sdir * 9.0,
				height = 6.0,
				own = true,
				scene_node = sn,
			}
	if not shops.is_empty():
		var shop_sum := Vector2.ZERO
		for sid in shops:
			var sp3: Vector3 = shops[sid].pos
			shop_sum += Vector2(sp3.x, sp3.z)
		city_center = shop_sum / float(shops.size())


func _find_city_shops_generic(used: Array[Vector2]) -> void:
	var cands := []
	for e in buildings_near(city_center, 700.0):
		if e[0].distance_to(city_center) > 700.0:
			continue
		var b: Dictionary = e[2]
		var area := WorldBuilder._poly_area(WorldBuilder.to_v2_array(b.pts))
		if area < 140.0 or area > 4000.0:
			continue
		var road := world.road_info(e[0], 30.0)
		if road.tier == 0 or road.tier > 2:
			continue
		cands.append([area, e, road])
	cands.sort_custom(func(a, b): return a[0] > b[0])
	for id in SHOP_ORDER:
		if shops.has(id):
			continue
		for c in cands:
			var p: Vector2 = c[1][0]
			var ok := true
			for u in used:
				if u.distance_to(p) < 70.0:
					ok = false
			if not ok:
				continue
			used.append(p)
			var door := _door_point(c[1][2], c[2].pos)
			var out: Vector2 = (c[2].pos - door).normalized()
			shops[id] = {pos = v3(p), door = v3(door + out * 1.5), yaw = atan2(out.x, out.y), wall = door, height = float(c[1][2].wall)}
			break
	# Sollte etwas fehlen: freien Platz nehmen und eigene Halle bauen
	for id in SHOP_ORDER:
		if not shops.has(id):
			var s := find_spot(city_center, 50.0, 500.0, 9.0, 2, 400, used)
			if not s.is_empty():
				used.append(s.pos)
				var dir := Vector2(sin(s.yaw), cos(s.yaw))
				shops[id] = {pos = v3(s.pos), door = v3(s.pos + dir * 10.5), yaw = s.yaw, wall = s.pos + dir * 9.0, height = 6.0, own = true}


func _find_dealer() -> void:
	var dealer_sn := _get_shop_node("Autohaus")
	if dealer_sn != null:
		dealer = {
			pos = dealer_sn.global_position,
			yaw = dealer_sn.global_rotation.y,
			door = dealer_sn.global_transform * Vector3(0, 0, 9.0),
			bay = dealer_sn.global_transform * Vector3(0, 0, 14.0),
			scene_node = dealer_sn,
		}
		return
	var avoid: Array[Vector2] = []
	var search_center := city_center
	if not shops.is_empty():
		var ssum := Vector2.ZERO
		for id in shops:
			var sp: Vector3 = shops[id].pos
			var p2 := Vector2(sp.x, sp.z)
			avoid.append(p2)
			ssum += p2
		search_center = ssum / float(shops.size())
	var s := find_spot(search_center, 45.0, 340.0, 11.0, 2, 600, avoid)
	if s.is_empty():
		s = find_spot(search_center, 45.0, 560.0, 9.0, 2, 600, avoid)
	if s.is_empty():
		s = {pos = search_center + Vector2(75.0, -55.0), yaw = 0.0}
	var dp := v3(s.pos)
	var dy: float = float(s.yaw)
	var fwd := Vector3(sin(dy), 0, cos(dy))
	dealer = {
		pos = dp,
		yaw = dy,
		door = v3(Vector2(dp.x + fwd.x * 8.5, dp.z + fwd.z * 8.5)),
		bay = v3(Vector2(dp.x + fwd.x * 14.0, dp.z + fwd.z * 14.0)),
	}


func _find_gas_station() -> void:
	var gas_sn := _get_shop_node("Tankstelle")
	if gas_sn != null:
		var gyaw := gas_sn.global_rotation.y
		var dir2 := Vector2(sin(gyaw), cos(gyaw))
		var side := Vector2(-dir2.y, dir2.x)
		var pumps := [gas_sn.global_transform * Vector3(-18.5, 3.87, -2.2), gas_sn.global_transform * Vector3(-6.5, 3.87, -2.2)]
		gas = {pos = gas_sn.global_position, pumps = pumps, shop = gas_sn.global_transform * Vector3(-12.5, 3.87, -13.8), dir = dir2, side = side, scene_node = gas_sn}
		return
	var p := world.poi_position(GAS_POI)
	if p == Vector2.ZERO:
		p = (home_center + city_center) * 0.5
	var road := world.nearest_road(p, ["primary", "secondary", "tertiary", "trunk"])
	var side: Vector2 = (p - road.pos).normalized()
	var base: Vector2 = road.pos + side * 9.0
	var dir2: Vector2 = road.dir
	var gas_m := _get_marker("Tankstelle")
	if gas_m != null:
		base = Vector2(gas_m.global_position.x, gas_m.global_position.z)
		var gyaw := gas_m.global_rotation.y
		dir2 = Vector2(sin(gyaw), cos(gyaw))
		side = Vector2(-dir2.y, dir2.x)
	var pumps := []
	for k in [-1, 1]:
		var q: Vector2 = base + dir2 * 4.0 * k
		pumps.append(v3(q))
	gas = {pos = gas_m.global_position if gas_m != null else v3(base), pumps = pumps, shop = v3(base + side * 9.0), dir = dir2, side = side}


func _find_garage() -> void:
	var gar_sn := _get_shop_node("Werkstatt")
	if gar_sn != null:
		garage = {
			pos = gar_sn.global_position,
			yaw = gar_sn.global_rotation.y,
			door = gar_sn.global_transform * Vector3(0, 0, 7.0),
			bay = gar_sn.global_transform * Vector3(0, 0, 11.0),
			scene_node = gar_sn,
		}
		return
	var s := find_spot(home_center, 40.0, 450.0, 8.0, 2)
	if s.is_empty():
		s = {pos = home_center + Vector2(30, 30), yaw = 0.0}
	var garage_m := _get_marker("Werkstatt")
	var gpos: Vector3 = garage_m.global_position if garage_m != null else v3(s.pos)
	var gyaw: float = garage_m.global_rotation.y if garage_m != null else s.yaw
	var g2 := Vector2(gpos.x, gpos.z)
	var dir := Vector2(sin(gyaw), cos(gyaw))
	garage = {pos = gpos, yaw = gyaw, door = v3(g2 + dir * 7.0), bay = v3(g2 + dir * 11.0)}


func _find_plots() -> void:
	var avoid: Array = [Vector2(garage.pos.x, garage.pos.z)]
	var centers := [Vector2.ZERO, home_center, (home_center + Vector2.ZERO) * 0.5]
	var k := 0
	while plots.size() < Items.HOUSES.size() and k < 60:
		var c: Vector2 = centers[k % centers.size()]
		var s := find_spot(c, 60.0, 650.0, 9.0, 2, 300, avoid)
		k += 1
		if s.is_empty():
			continue
		avoid.append(s.pos)
		plots.append({pos = v3(s.pos), yaw = s.yaw, idx = plots.size()})


func _find_checkpoint() -> void:
	# Hauptstraße 500 bis 900 m vor der Stadt, Richtung Tankstelle
	var gp := Vector2(gas.pos.x, gas.pos.z)
	var best := {}
	var best_score := INF
	for ri in world.data.roads.size():
		var r: Dictionary = world.data.roads[ri]
		if r.tier != WorldBuilder.TIER_MAIN or r.kind.begins_with("motorway") or r.bridge or r.tunnel:
			continue
		for pt in r.pts:
			var p := Vector2(pt[0], pt[1])
			var dc := p.distance_to(city_center)
			if dc < 450.0 or dc > 1000.0 or world.border_distance(p) < 80.0:
				continue
			var score := absf(dc - 650.0) + p.distance_to(gp) * 0.3
			if score < best_score:
				best_score = score
				best = {p = p}
	if best.is_empty():
		checkpoint = {}
		return
	var info := world.road_info(best.p, 5.0)
	checkpoint = {pos = v3(info.pos), dir = info.dir}


## In den Südbergen (Bären, Riesenhirsch, Bergpfade)
func in_mountains(p: Vector2) -> bool:
	return p.y > 700.0 and world.height_at(p.x, p.y) > 90.0


func near_village(p: Vector2) -> bool:
	return p.distance_to(Vector2.ZERO) < 300.0 or p.distance_to(home_center) < 300.0 or p.distance_to(city_center) < 500.0


# ------------------------------------------------------------------ Bauen

func _mat(c: Color) -> StandardMaterial3D:
	return Toon.solid(c, false)


func _box(parent: Node3D, size: Vector3, pos: Vector3, c: Color, collide := false, rot := 0.0) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = _mat(c)
	mi.position = pos
	mi.rotation.y = rot
	parent.add_child(mi)
	if collide:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		body.add_child(cs)
		mi.add_child(body)
	return mi


func _sign(parent: Node3D, text: String, color: Color, pos: Vector3, yaw: float, width := 7.0) -> void:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = yaw
	parent.add_child(holder)
	_box(holder, Vector3(width, 1.4, 0.2), Vector3.ZERO, color)
	var l := Label3D.new()
	l.text = text
	l.font_size = 96
	l.pixel_size = minf(0.012, width * 0.88 / (text.length() * 96.0 * 0.62))
	l.outline_size = 0
	l.modulate = Color.WHITE
	l.position = Vector3(0, 0, 0.12)
	l.double_sided = false
	holder.add_child(l)


func _npc(parent: Node3D, npc_name: String, pos: Vector3, yaw: float, outfit := {}) -> Npc:
	var n := Npc.new(npc_name, outfit)
	parent.add_child(n)
	n.global_position = pos
	n.rotation.y = yaw
	return n


func _npc_local(parent: Node3D, npc_name: String, local_pos: Vector3, local_yaw: float, outfit := {}) -> Npc:
	var n := Npc.new(npc_name, outfit)
	n.position = local_pos
	n.rotation.y = local_yaw
	parent.add_child(n)
	return n


func _build_props() -> void:
	var I: Interactions = game.interactions

	# Gasthaus Pirtscher: Wirt vor der Tür
	var gh_sn := _get_shop_node("GasthausPirtscher")
	if gh_sn != null:
		var gh_door_local := Vector3(0, 0, 9.5)
		_npc_local(gh_sn, "Wirt Sepp", gh_door_local + Vector3(0, 0, 1.2), 0.0, {shirt = Color(0.9, 0.9, 0.88), pants = Color(0.2, 0.2, 0.2), hat = "none"})
		I.add(gh_door_local + Vector3(0, 0, 1.2), 3.0, "Gasthaus Pirtscher: Wirt Sepp", func(): game.open_shop("pub"), null, gh_sn)
		_slot_machine_local(gh_sn, gh_door_local + Vector3(1.6, 0, 2.4))
	else:
		var wirt_pos: Vector3 = pub.door + (Vector3(spawn.pos) - pub.door).normalized() * 1.2
		_npc(self, "Wirt Sepp", Vector3(wirt_pos.x, world.height_at(wirt_pos.x, wirt_pos.z), wirt_pos.z), 0.0, {shirt = Color(0.9, 0.9, 0.88), pants = Color(0.2, 0.2, 0.2), hat = "none"})
		I.add(wirt_pos, 3.0, "Gasthaus Pirtscher: Wirt Sepp", func(): game.open_shop("pub"))
		_slot_machine(Vector3(wirt_pos.x + 1.6, world.height_at(wirt_pos.x + 1.6, wirt_pos.z + 1.2), wirt_pos.z + 1.2))

	_build_hub_landmarks(I)

	# Stadtläden
	for id in shops:
		var s: Dictionary = shops[id]
		var sn: Node3D = s.get("scene_node", null)
		var outfit := {shirt = SHOP_SIGNS[id][1].lightened(0.3), hat = "none"}
		if id == "police":
			outfit = {uniform = true, hat = "police"}
		var npc_name: String = {"bauhaus": "Bauhaus-Verkäufer", "super": "Kassiererin", "gun": "Büchsenmacher", "butcher": "Fleischer Franz", "police": "Polizeiinspektion"}[id]
		if sn != null:
			var door_local := Vector3(2.0, 0.0, 3.35) if id == "butcher" else (Vector3(0.0, 0.0, 2.5) if id == "gun" else Vector3(0, 0, 10.5))
			_npc_local(sn, npc_name, door_local, 0.0, outfit)
			if id == "police":
				I.add(door_local, 3.0, "Polizei: Strafen bezahlen", func(): game.police_desk(), null, sn)
			else:
				I.add(door_local, 3.0, Items.SHOP_NAMES[id], func(): game.open_shop(id), null, sn)
			if id == "butcher":
				I.add(door_local, 14.0, "Wild von der Ladefläche verkaufen", func(): game.sell_truck_cargo(), func(): game.truck_has_game_near(sn.global_transform * door_local, 14.0), sn)
				_register_existing_butcher_dropzone(sn)
			if id == "super":
				_slot_machine_local(sn, Vector3(2.2, 0, 10.5))
		else:
			var door: Vector3 = s.door
			var dir := Vector2(sin(s.yaw), cos(s.yaw))
			if s.get("own", false):
				_hall(s)
			var sign_pos: Vector2 = s.wall + dir * 0.4
			var top: float = world.height_at(sign_pos.x, sign_pos.y) + minf(float(s.height), 7.0) + 0.9
			_sign(self, SHOP_SIGNS[id][0], SHOP_SIGNS[id][1], Vector3(sign_pos.x, top, sign_pos.y), s.yaw, 8.0)
			_npc(self, npc_name, Vector3(door.x, world.height_at(door.x, door.z), door.z), s.yaw, outfit)
			if id == "police":
				I.add(door, 3.0, "Polizei: Strafen bezahlen", func(): game.police_desk())
			else:
				I.add(door, 3.0, Items.SHOP_NAMES[id], func(): game.open_shop(id))
			if id == "butcher":
				I.add(door, 14.0, "Wild von der Ladefläche verkaufen", func(): game.sell_truck_cargo(), func(): game.truck_has_game_near(door, 14.0))
				_add_butcher_dropzone(Vector2(door.x, door.z) + dir * 2.2)
			if id == "super":
				var sp_s: Vector3 = door + Vector3(sin(s.yaw + PI / 2), 0, cos(s.yaw + PI / 2)) * 2.2
				_slot_machine(Vector3(sp_s.x, world.height_at(sp_s.x, sp_s.z), sp_s.z))

	# Tankstelle
	_build_dealer_props(I)
	var gas_sn: Node3D = gas.get("scene_node", null)
	if gas_sn != null:
		_setup_gas_station_node(I, gas_sn, true)
	else:
		var gnode := Node3D.new()
		gnode.name = "Tankstelle"
		add_child(gnode)
		var gp: Vector3 = gas.pos
		var gdir: Vector2 = gas.dir
		var gyaw := atan2(gdir.x, gdir.y)
		_box(gnode, Vector3(16, 0.6, 9), gp + Vector3(0, 5.2, 0), Color(0.95, 0.95, 0.95), false, gyaw)  # Dach
		_box(gnode, Vector3(16.2, 0.4, 9.2), gp + Vector3(0, 5.6, 0), Color(0.95, 0.75, 0.1), false, gyaw)
		for k in [-1, 1]:
			var post: Vector3 = gp + Vector3(gdir.x, 0, gdir.y) * 6.5 * k
			_box(gnode, Vector3(0.4, 5.2, 0.4), post + Vector3(0, 2.6, 0), Color(0.8, 0.8, 0.8), true)
		for pp in gas.pumps:
			var pump: Vector3 = Vector3(pp.x, world.height_at(pp.x, pp.z), pp.z)
			_box(gnode, Vector3(0.9, 1.8, 0.6), pump + Vector3(0, 0.9, 0), Color(0.9, 0.2, 0.15), true, gyaw)
			_box(gnode, Vector3(0.7, 0.4, 0.62), pump + Vector3(0, 1.4, 0), Color(0.2, 0.2, 0.22), false, gyaw)
			I.add(pump + Vector3(0, 1, 0), 7.0, func(): return game.fuel_prompt(), func(): game.refuel(), func(): game.truck_near(pump, 9.0))
		var shop_p: Vector3 = gas.shop
		_box(gnode, Vector3(9, 3.4, 6), Vector3(shop_p.x, world.height_at(shop_p.x, shop_p.z) + 1.5, shop_p.z), Color(0.92, 0.90, 0.85), true, gyaw)
		var side: Vector2 = gas.side
		var gas_door := Vector3(shop_p.x - side.x * 3.6, 0, shop_p.z - side.y * 3.6)
		gas_door.y = world.height_at(gas_door.x, gas_door.z)
		_sign(gnode, "TANKSTELLE", Color(0.10, 0.45, 0.25), Vector3(shop_p.x - side.x * 3.1, gas_door.y + 3.8, shop_p.z - side.y * 3.1), atan2(-side.x, -side.y), 7.0)
		_npc(gnode, "Tankwart Hias", gas_door, atan2(-side.x, -side.y), {shirt = Color(0.1, 0.45, 0.25), hat = "cap", hat_color = Color(0.1, 0.4, 0.2)})
		I.add(gas_door, 3.0, "Tankstelle (Shop)", func(): game.open_shop("gas"))
		var gsm: Vector3 = gas_door + Vector3(gas.dir.x, 0, gas.dir.y) * 2.2
		_slot_machine(Vector3(gsm.x, world.height_at(gsm.x, gsm.z), gsm.z))
		gas.door = gas_door

	# Tankstelle Shell (Villach-Richtung)
	var shell_sn := _get_shop_node("TankstelleShell")
	if shell_sn != null:
		_setup_gas_station_node(I, shell_sn, false)

	# Werkstatt
	var gar_sn: Node3D = garage.get("scene_node", null)
	if gar_sn != null:
		_npc_local(gar_sn, "Mechaniker Gust", Vector3(-4.5, 0.0, 2.0), 0.0, {shirt = Color(0.2, 0.3, 0.55), pants = Color(0.2, 0.3, 0.55), hat = "none"})
		I.add(Vector3(0, 1, 0), 9.0, "Werkstatt: Pickup umbauen", func(): game.open_garage(), func(): return game.truck_near(gar_sn.global_position, 10.0), gar_sn)
		I.add(Vector3(-4.5, 0.0, 2.0), 3.0, "Mechaniker: Pickup holen / reparieren", func(): game.open_garage(), null, gar_sn)
	else:
		var wnode := Node3D.new()
		wnode.name = "Werkstatt"
		add_child(wnode)
		var wp: Vector3 = garage.pos
		var wy: float = garage.yaw
		var fwd := Vector3(sin(wy), 0, cos(wy))
		var rgt := Vector3(fwd.z, 0, -fwd.x)
		var base_y := world.height_at(wp.x, wp.z) - 0.3
		var c := Vector3(wp.x, base_y, wp.z)
		_box(wnode, Vector3(12, 0.3, 12), c + Vector3(0, 0.15, 0), Color(0.6, 0.6, 0.6), true, wy)  # Boden
		_box(wnode, Vector3(12, 5, 0.4), c - fwd * 6 + Vector3(0, 2.5, 0), Color(0.75, 0.72, 0.68), true, wy)
		for s in [-1, 1]:
			_box(wnode, Vector3(0.4, 5, 12), c + rgt * 6 * s + Vector3(0, 2.5, 0), Color(0.75, 0.72, 0.68), true, wy)
		_box(wnode, Vector3(12.6, 0.4, 12.6), c + Vector3(0, 5.2, 0), Color(0.35, 0.35, 0.38), true, wy)
		_sign(wnode, "WERKSTATT", Color(0.2, 0.2, 0.25), c + fwd * 6.2 + Vector3(0, 5.8, 0), wy, 7.0)
		_npc(wnode, "Mechaniker Gust", c + fwd * 2.0 - rgt * 4.5 + Vector3(0, 0.3, 0), wy, {shirt = Color(0.2, 0.3, 0.55), pants = Color(0.2, 0.3, 0.55), hat = "none"})
		I.add(c + Vector3(0, 1, 0), 9.0, "Werkstatt: Pickup umbauen", func(): game.open_garage(), func(): game.truck_near(c, 10.0))
		I.add(c + fwd * 2.0 - rgt * 4.5, 3.0, "Mechaniker: Pickup holen / reparieren", func(): game.open_garage())

	# Bauplätze
	for pl in plots:
		var pnode := Node3D.new()
		pnode.name = "Bauplatz_%d" % pl.idx
		add_child(pnode)
		pl.node = pnode
		game.refresh_plot(pl)

	# Polizeikontrolle (echte umfahrbare Leitkegel, schlafen bis Aufprall)
	if not checkpoint.is_empty():
		var cnode := Node3D.new()
		cnode.name = "Kontrolle"
		add_child(cnode)
		var cp: Vector3 = checkpoint.pos
		var cd: Vector2 = checkpoint.dir
		var cside := Vector2(-cd.y, cd.x)
		for k in range(-3, 4):
			var q: Vector2 = Vector2(cp.x, cp.z) + cd * k * 3.0 + cside * 0.0
			cnode.add_child(PhysicsProp.make_cone(world, v3(q, 0.0)))
		checkpoint.node = cnode

	# Schlafende Physik-Requisiten (Kisten & Fässer) rund um Werkstatt & Hub (0 FPS im Ruhezustand)
	_build_knockable_village_props()
	_build_night_lighting()


func _setup_gas_station_node(I: Interactions, gas_sn: Node3D, is_primary: bool) -> void:
	var s: float = float(gas_sn.get("model_scale")) / 6.2758265 if "model_scale" in gas_sn else 1.0
	for px in [-18.5, -6.5]:
		var pump_local := Vector3(px, 4.87, -2.2) * s
		I.add(pump_local, 8.5 * s, func(): return game.fuel_prompt(), func(): game.refuel(), func(): return game.truck_near(gas_sn.global_transform * pump_local, 10.0 * s), gas_sn)
		# Helle Dach-Leuchtstoffröhren über jeder Zapfsäule (nachts aktiv)
		var tube := MeshInstance3D.new()
		var tm := BoxMesh.new()
		tm.size = Vector3(2.8, 0.12, 0.6) * s
		tube.mesh = tm
		tube.position = Vector3(px, 8.0, -2.2) * s
		tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var tmat := StandardMaterial3D.new()
		tmat.albedo_color = Color(1.0, 0.96, 0.88)
		tmat.emission = Color(1.0, 0.96, 0.88)
		tmat.emission_enabled = false
		tube.material_override = tmat
		tube.set_meta("night_energy", 3.0)
		tube.add_to_group("night_emissive")
		gas_sn.add_child(tube)
		var gl := OmniLight3D.new()
		gl.position = Vector3(px, 7.2, -2.2) * s
		gl.omni_range = 24.0
		gl.light_energy = 2.8
		gl.light_color = Color(1.0, 0.94, 0.84)
		gl.shadow_enabled = false
		gl.distance_fade_enabled = true
		gl.distance_fade_begin = 65.0
		gl.distance_fade_length = 20.0
		gl.visible = false
		gl.add_to_group("night_light")
		gas_sn.add_child(gl)
	var gas_door_local := Vector3(-12.5, 3.87, -13.8) * s
	var dl := OmniLight3D.new()
	dl.position = gas_door_local + Vector3(0, 2.6, 1.2) * s
	dl.omni_range = 14.0
	dl.light_energy = 1.8
	dl.light_color = Color(1.0, 0.85, 0.58)
	dl.shadow_enabled = false
	dl.distance_fade_enabled = true
	dl.distance_fade_begin = 50.0
	dl.distance_fade_length = 15.0
	dl.visible = false
	dl.add_to_group("night_light")
	gas_sn.add_child(dl)
	var npc_name := "Tankwart Hias" if is_primary else "Shell Tankwart"
	_npc_local(gas_sn, npc_name, gas_door_local, 0.0, {shirt = Color(0.1, 0.45, 0.25), hat = "cap", hat_color = Color(0.1, 0.4, 0.2)})
	I.add(gas_door_local, 3.5 * s, "Tankstelle (Shop)", func(): game.open_shop("gas"), null, gas_sn)
	_slot_machine_local(gas_sn, Vector3(-9.5, 3.87, -14.2) * s)
	if is_primary:
		gas.door = gas_sn.global_transform * gas_door_local


func _slot_machine_local(parent: Node3D, local_pos: Vector3) -> void:
	var n := Node3D.new()
	n.position = local_pos
	parent.add_child(n)
	var visual := AssetLoader.load_model("res://assets/models/landmarks/lucky_buck_slot.fbx", 1.8, func() -> Node3D:
		var fb := Node3D.new()
		Placeables.box(fb, Vector3(0.8, 1.7, 0.6), Vector3(0, 0.85, 0), Color(0.659, 0.125, 0.125), Vector3.ZERO, true)
		Placeables.box(fb, Vector3(0.6, 0.35, 0.62), Vector3(0, 1.25, 0), Color(0.95, 0.95, 0.9))
		Placeables.box(fb, Vector3(0.7, 0.2, 0.62), Vector3(0, 1.6, 0), Color(1.0, 0.85, 0.2))
		return fb
	)
	n.add_child(visual)
	game.interactions.add(Vector3(0, 1, 0), 2.0, func() -> String:
		var pl = game.get("player")
		if pl and pl.carrying is Carcass:
			return "LUCKY BUCK: Kadaver einwerfen (+$%d Pot)" % (pl.carrying as Carcass).sell_value()
		return "Spielautomat (LUCKY BUCK)"
	, func():
		var pl = game.get("player")
		if pl and pl.carrying is Carcass:
			var c := pl.carrying as Carcass
			pl.carrying = null
			var pot := c.sell_value()
			Net.carcass_removed(c.net_id)
			c.queue_free()
			GameState.add_money(pot)
			game.hud.toast("LUCKY BUCK: +$%d POT eingeworfen!" % pot, 3.0)
		game.casino.open_slots()
	, null, n)


func _slot_machine(p: Vector3) -> void:
	var n := Node3D.new()
	add_child(n)
	n.global_position = p
	var visual := AssetLoader.load_model("res://assets/models/landmarks/lucky_buck_slot.fbx", 1.8, func() -> Node3D:
		var fb := Node3D.new()
		Placeables.box(fb, Vector3(0.8, 1.7, 0.6), Vector3(0, 0.85, 0), Color(0.659, 0.125, 0.125), Vector3.ZERO, true)
		Placeables.box(fb, Vector3(0.6, 0.35, 0.62), Vector3(0, 1.25, 0), Color(0.95, 0.95, 0.9))
		Placeables.box(fb, Vector3(0.7, 0.2, 0.62), Vector3(0, 1.6, 0), Color(1.0, 0.85, 0.2))
		return fb
	)
	n.add_child(visual)
	game.interactions.add(Vector3(0, 1, 0), 2.0, func() -> String:
		var pl = game.get("player")
		if pl and pl.carrying is Carcass:
			return "LUCKY BUCK: Kadaver einwerfen (+$%d Pot)" % (pl.carrying as Carcass).sell_value()
		return "Spielautomat (LUCKY BUCK)"
	, func():
		var pl = game.get("player")
		if pl and pl.carrying is Carcass:
			var c := pl.carrying as Carcass
			pl.carrying = null
			var pot := c.sell_value()
			Net.carcass_removed(c.net_id)
			c.queue_free()
			GameState.add_money(pot)
			game.hud.toast("LUCKY BUCK: +$%d POT eingeworfen!" % pot, 3.0)
		game.casino.open_slots()
	, null, n)


func _hall(s: Dictionary) -> void:
	var p: Vector3 = s.pos
	_box(self, Vector3(18, 6, 14), Vector3(p.x, world.height_at(p.x, p.z) + 2.8, p.z), Color(0.85, 0.85, 0.82), true, s.yaw)


## Plakat bzw. Haus auf einem Bauplatz (wird nach dem Kauf neu gebaut)
func plot_sign(pl: Dictionary) -> void:
	var n: Node3D = pl.node
	var p: Vector3 = pl.pos
	var dir := Vector2(sin(pl.yaw), cos(pl.yaw))
	var front: Vector2 = Vector2(p.x, p.z) + dir * 7.0
	_box(n, Vector3(0.15, 1.6, 0.15), v3(front, 0.8), WorldBuilder.WOOD)
	_sign(n, "BAUPLATZ %d" % (pl.idx + 1), Color(0.85, 0.10, 0.10), v3(front, 1.9), pl.yaw, 3.6)


func _find_hub_spot(center: Vector2, r_min: float, r_max: float, half: float, avoid: Array) -> Dictionary:
	for max_slope in [0.22, 0.45]:
		for t in 500:
			var a := _rng.randf() * TAU
			var d := _rng.randf_range(r_min, r_max)
			var p := center + Vector2(cos(a), sin(a)) * d
			if world.border_distance(p) < 60.0:
				continue
			var kind := world.kind_at(p.x, p.y)
			if kind in ["water", "industrial", "cemetery", "parking"]:
				continue
			if world.slope_at(p.x, p.y) > max_slope:
				continue
			var road := world.road_info(p, 45.0)
			if road.tier == 0 or road.dist < half + 4.0 or road.dist > half + 32.0:
				continue
			if not buildings_near(p, half + 6.5).is_empty():
				continue
			var ok := true
			for c in [Vector2(half, half), Vector2(-half, half), Vector2(half, -half), Vector2(-half, -half)]:
				if world.road_info(p + c, 2.5).tier != 0:
					ok = false
					break
			if not ok:
				continue
			for q in avoid:
				if (q as Vector2).distance_to(p) < half * 2.0 + 9.0:
					ok = false
					break
			if not ok:
				continue
			var to_road: Vector2 = (road.pos - p).normalized()
			return {pos = p, yaw = atan2(to_road.x, to_road.y)}
	return {}


func _foundation_skirt(parent: Node3D, w: float, d: float, col: Color) -> void:
	_box(parent, Vector3(w, 1.4, d), Vector3(0, -0.65, 0), col, true)


func _build_hub_landmarks(I: Interactions) -> void:
	var pub_2d := Vector2(pub.pos.x, pub.pos.z)
	var avoid: Array = [Vector2(pub.door.x, pub.door.z), Vector2(spawn.pos.x, spawn.pos.z)]

	# 2. Butcher "GASTON" Food Truck
	var gaston_sn := _get_shop_node("ButcherFoodTruck")
	if gaston_sn != null:
		_npc_local(gaston_sn, "GASTON", Vector3(3.35, 0.0, 2.0), PI * 0.5, {shirt = Color(0.941, 0.941, 0.925), pants = Color(0.18, 0.18, 0.20), hat = "none"})
		I.add(Vector3(3.35, 0.0, 2.0), 3.5, "Butcher Gaston: Wild verkaufen", func(): game.open_shop("butcher"), null, gaston_sn)
		_register_existing_butcher_dropzone(gaston_sn)
		_log_hub_pos("GASTON Food Truck", Vector2(gaston_sn.global_position.x, gaston_sn.global_position.z))
	else:
		var gspot := _find_hub_spot(pub_2d, 14.0, 55.0, 4.2, avoid)
		if not gspot.is_empty():
			avoid.append(gspot.pos)
			var gp2: Vector2 = gspot.pos
			var gy := world.height_at(gp2.x, gp2.y)
			var tn := Node3D.new()
			tn.name = "ButcherFoodTruck"
			tn.position = Vector3(gp2.x, gy, gp2.y)
			tn.rotation.y = gspot.yaw
			add_child(tn)
			_foundation_skirt(tn, 6.2, 3.2, Color(0.48, 0.46, 0.42))
			var truck_vis := AssetLoader.load_model("res://assets/models/landmarks/gaston_food_truck.glb", 3.6, func() -> Node3D:
				var fb := Node3D.new()
				_box(fb, Vector3(5.6, 2.4, 2.5), Vector3(0, 1.55, 0), Color(0.937, 0.910, 0.847), true)   # #EFE8D8 Cream van
				_box(fb, Vector3(5.7, 0.55, 2.56), Vector3(0, 0.65, 0), Color(0.722, 0.157, 0.157), true) # #B82828 Crimson skirt
				_box(fb, Vector3(1.6, 1.7, 2.4), Vector3(3.4, 1.2, 0), Color(0.937, 0.910, 0.847), true)  # Cab
				_box(fb, Vector3(3.2, 0.18, 1.1), Vector3(0.2, 2.35, 1.75), Color(0.722, 0.157, 0.157))   # Awning
				_box(fb, Vector3(2.0, 0.9, 0.28), Vector3(0.0, 3.2, 0), Color(0.784, 0.220, 0.220))       # #C83838 Steak sign
				_box(fb, Vector3(0.45, 0.45, 0.34), Vector3(1.1, 3.2, 0), Color(0.941, 0.929, 0.902))     # #F0EDE6 Bone
				for wx in [-1.8, 2.6]:
					for wz in [-1.2, 1.2]:
						_box(fb, Vector3(0.75, 0.75, 0.32), Vector3(wx, 0.38, wz), Color(0.165, 0.173, 0.188))
				return fb
			)
			tn.add_child(truck_vis)
			_sign(tn, "GASTON BUTCHER", Color(0.722, 0.157, 0.157), Vector3(0, 3.9, 1.3), 0.0, 4.4)
			var g_npc_pos := tn.to_global(Vector3(0.4, 0.0, 2.1))
			g_npc_pos.y = world.height_at(g_npc_pos.x, g_npc_pos.z)
			_npc(self, "GASTON", g_npc_pos, gspot.yaw, {shirt = Color(0.941, 0.941, 0.925), pants = Color(0.18, 0.18, 0.20), hat = "none"})
			I.add(g_npc_pos, 3.5, "Butcher Gaston: Wild verkaufen", func(): game.open_shop("butcher"))
			var g_fwd := Vector2(sin(gspot.yaw), cos(gspot.yaw))
			var dz_2d := Vector2(g_npc_pos.x, g_npc_pos.z) + g_fwd * 2.0
			if world.road_info(dz_2d, 3.5).tier != 0:
				dz_2d = Vector2(g_npc_pos.x, g_npc_pos.z) - g_fwd * 1.2
			_add_butcher_dropzone(dz_2d)
			_log_hub_pos("GASTON Drop-Zone (Roter Kreis)", dz_2d)
			print("Hub [GASTON Food Truck]: (%.1f, %.1f) | %.1fm von Gasthaus Pirtscher" % [gp2.x, gp2.y, gp2.distance_to(pub_2d)])

	# 3. Outdoor Weapon Shack
	var ws_sn := _get_shop_node("WeaponShack")
	if ws_sn != null:
		_npc_local(ws_sn, "Gunsmith", Vector3(0, 0, 2.5), 0.0, {shirt = Color(0.306, 0.353, 0.220), pants = Color(0.165, 0.173, 0.188), hat = "none"})
		I.add(Vector3(0, 0, 2.5), 3.5, "Weapon Shack: Waffen & Munition", func(): game.open_shop("gun"), null, ws_sn)
		_log_hub_pos("Weapon Shack", Vector2(ws_sn.global_position.x, ws_sn.global_position.z))
	else:
		var wspot := _find_hub_spot(pub_2d, 16.0, 65.0, 4.0, avoid)
		if not wspot.is_empty():
			avoid.append(wspot.pos)
			var wp2: Vector2 = wspot.pos
			var wy := world.height_at(wp2.x, wp2.y)
			var wn := Node3D.new()
			wn.name = "WeaponShack"
			wn.position = Vector3(wp2.x, wy, wp2.y)
			wn.rotation.y = wspot.yaw
			add_child(wn)
			_foundation_skirt(wn, 5.4, 4.2, Color(0.38, 0.32, 0.26))
			var shack_vis := AssetLoader.load_model("res://assets/models/landmarks/weapon_shack.glb", 3.4, func() -> Node3D:
				var fb := Node3D.new()
				_box(fb, Vector3(5.0, 3.0, 0.3), Vector3(0, 1.5, -1.7), Color(0.431, 0.294, 0.184), true)  # #6E4B2F Back wall
				for sx in [-2.35, 2.35]:
					_box(fb, Vector3(0.3, 3.0, 3.4), Vector3(sx, 1.5, 0), Color(0.431, 0.294, 0.184), true)
				_box(fb, Vector3(5.6, 0.28, 4.2), Vector3(0, 3.2, 0), Color(0.361, 0.239, 0.133), true)    # Roof
				_box(fb, Vector3(4.2, 1.0, 0.9), Vector3(0, 0.5, 1.35), Color(0.549, 0.384, 0.220), true)   # Counter
				_box(fb, Vector3(0.9, 0.55, 0.6), Vector3(-1.1, 1.28, 1.35), Color(0.306, 0.408, 0.220))  # #4E6838 Olive ammo crate
				_box(fb, Vector3(0.8, 0.50, 0.55), Vector3(0.9, 1.25, 1.35), Color(0.659, 0.157, 0.157))  # #A82828 Red crate
				_box(fb, Vector3(0.75, 1.0, 0.75), Vector3(2.9, 0.5, 1.1), Color(0.549, 0.384, 0.220), true)  # #8C6238 Barrel
				return fb
			)
			wn.add_child(shack_vis)
			_sign(wn, "WEAPON SHACK", Color(0.306, 0.408, 0.220), Vector3(0, 3.9, 1.9), 0.0, 4.4)
			var gs_pos := wn.to_global(Vector3(0, 0, 2.3))
			gs_pos.y = world.height_at(gs_pos.x, gs_pos.z)
			_npc(self, "Gunsmith", gs_pos, wspot.yaw, {shirt = Color(0.306, 0.353, 0.220), pants = Color(0.165, 0.173, 0.188), hat = "none"})
			I.add(gs_pos, 3.5, "Weapon Shack: Waffen & Munition", func(): game.open_shop("gun"))
			print("Hub [Weapon Shack]: (%.1f, %.1f) | %.1fm von Gasthaus Pirtscher" % [wp2.x, wp2.y, wp2.distance_to(pub_2d)])

	# 4. Camper RV
	var rv_sn := _get_shop_node("CamperRV")
	if rv_sn != null:
		_log_hub_pos("Camper RV", Vector2(rv_sn.global_position.x, rv_sn.global_position.z))
	else:
		var rvspot := _find_hub_spot(pub_2d, 18.0, 75.0, 4.2, avoid)
		if not rvspot.is_empty():
			avoid.append(rvspot.pos)
			var rp2: Vector2 = rvspot.pos
			var ry := world.height_at(rp2.x, rp2.y)
			var rn := Node3D.new()
			rn.name = "CamperRV"
			rn.position = Vector3(rp2.x, ry, rp2.y)
			rn.rotation.y = rvspot.yaw
			add_child(rn)
			_foundation_skirt(rn, 6.2, 2.8, Color(0.45, 0.45, 0.44))
			var rv_vis := AssetLoader.load_model("res://assets/models/landmarks/camper_rv.glb", 2.9, func() -> Node3D:
				var fb := Node3D.new()
				_box(fb, Vector3(5.8, 2.3, 2.4), Vector3(0, 1.55, 0), Color(0.918, 0.925, 0.910), true)   # #EAECE8 White RV
				_box(fb, Vector3(5.85, 0.55, 2.44), Vector3(0, 0.95, 0), Color(0.298, 0.651, 0.659))      # #4CA6A8 Turquoise stripe
				for wx in [-1.6, 1.6]:
					for wz in [-1.15, 1.15]:
						_box(fb, Vector3(0.7, 0.7, 0.28), Vector3(wx, 0.35, wz), Color(0.14, 0.14, 0.16))
				return fb
			)
			rn.add_child(rv_vis)
			print("Hub [Camper RV]: (%.1f, %.1f) | %.1fm von Gasthaus Pirtscher" % [rp2.x, rp2.y, rp2.distance_to(pub_2d)])

	# 5. Campfire & Wooden Rocking Chair
	var cf_sn := _get_shop_node("CampfireSpot")
	if cf_sn != null:
		var sparks := GPUParticles3D.new()
		sparks.amount = 16
		sparks.lifetime = 1.4
		sparks.position = Vector3(0, 0.5, 0)
		var spm := ParticleProcessMaterial.new()
		spm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		spm.emission_sphere_radius = 0.25
		spm.direction = Vector3.UP
		spm.spread = 22.0
		spm.initial_velocity_min = 0.9
		spm.initial_velocity_max = 1.8
		spm.gravity = Vector3(0, 0.2, 0)
		sparks.process_material = spm
		var sm := SphereMesh.new()
		sm.radius = 0.03
		sm.height = 0.06
		var smat := StandardMaterial3D.new()
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smat.albedo_color = Color(1.0, 0.933, 0.533)
		sm.material = smat
		sparks.draw_pass_1 = sm
		cf_sn.add_child(sparks)
		var fire_sfx := AudioStreamPlayer3D.new()
		fire_sfx.stream = Sfx.campfire()
		fire_sfx.bus = &"Ambience" if AudioServer.get_bus_index(&"Ambience") >= 0 else &"Master"
		fire_sfx.unit_size = 4.0
		fire_sfx.max_distance = 18.0
		fire_sfx.volume_db = -4.0
		fire_sfx.autoplay = true
		cf_sn.add_child(fire_sfx)
		var chair := cf_sn.find_child("RockingChair", true, false) as Node3D
		I.add(Vector3(1.6, 0.5, 0), 2.4, "Schaukelstuhl (Sitzen & Schaukeln)", func():
			var pl = game.get("player")
			if pl and pl.has_method("knockdown"):
				pl.sitting = true
				var cw := cf_sn.global_transform * Vector3(1.6, 0.1, 0)
				pl.global_position = cw
				if chair:
					var tw := create_tween()
					tw.tween_property(chair, "rotation:x", deg_to_rad(-18.0), 0.55)
					tw.tween_property(chair, "rotation:x", deg_to_rad(28.0), 0.65)
					tw.tween_property(chair, "rotation:x", deg_to_rad(-42.0), 0.55)
					tw.tween_callback(func():
						pl.sitting = false
						pl.knockdown(2.0, "Schaukelstuhl gekippt!", Vector3(0, 2.2, 0))
						var rtw := create_tween()
						rtw.tween_property(chair, "rotation:x", 0.0, 1.0).set_delay(1.5)
					)
				else:
					pl.sitting = false
		, null, cf_sn)
		_log_hub_pos("Campfire & Rocking Chair", Vector2(cf_sn.global_position.x, cf_sn.global_position.z))
	else:
		var cfspot := _find_hub_spot(pub_2d, 10.0, 45.0, 2.8, avoid)
		if not cfspot.is_empty():
			var cp2: Vector2 = cfspot.pos
			var cy := world.height_at(cp2.x, cp2.y)
			var cn := Node3D.new()
			cn.name = "CampfireSpot"
			cn.position = Vector3(cp2.x, cy, cp2.y)
			cn.rotation.y = cfspot.yaw
			add_child(cn)
			var cf_vis := AssetLoader.load_model("res://assets/models/props/campfire.glb", 0.6, func() -> Node3D:
				var fb := Node3D.new()
				_box(fb, Vector3(1.2, 0.25, 1.2), Vector3(0, 0.1, 0), Color(0.478, 0.510, 0.549), true)
				_box(fb, Vector3(0.45, 0.65, 0.45), Vector3(0, 0.45, 0), Color(1.0, 0.467, 0.067))  # #FF7711
				return fb
			)
			cn.add_child(cf_vis)
			var fl := OmniLight3D.new()
			fl.position = Vector3(0, 0.6, 0)
			fl.light_color = Color(0.910, 0.416, 0.125)  # #E86A20
			fl.light_energy = 1.8
			fl.omni_range = 10.0
			cn.add_child(fl)
			var fl_tw := cn.create_tween().set_loops()
			fl_tw.tween_property(fl, "light_energy", 2.3, 0.18)
			fl_tw.tween_property(fl, "light_energy", 1.4, 0.22)
			var sparks := GPUParticles3D.new()
			sparks.amount = 16
			sparks.lifetime = 1.4
			sparks.position = Vector3(0, 0.5, 0)
			var spm := ParticleProcessMaterial.new()
			spm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
			spm.emission_sphere_radius = 0.25
			spm.direction = Vector3.UP
			spm.spread = 22.0
			spm.initial_velocity_min = 0.9
			spm.initial_velocity_max = 1.8
			spm.gravity = Vector3(0, 0.2, 0)
			sparks.process_material = spm
			var sm := SphereMesh.new()
			sm.radius = 0.03
			sm.height = 0.06
			var smat := StandardMaterial3D.new()
			smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			smat.albedo_color = Color(1.0, 0.933, 0.533)  # #FFEE88
			sm.material = smat
			sparks.draw_pass_1 = sm
			cn.add_child(sparks)
			var fire_sfx := AudioStreamPlayer3D.new()
			fire_sfx.stream = Sfx.campfire()
			fire_sfx.bus = &"Ambience" if AudioServer.get_bus_index(&"Ambience") >= 0 else &"Master"
			fire_sfx.unit_size = 4.0
			fire_sfx.max_distance = 18.0
			fire_sfx.volume_db = -4.0
			fire_sfx.autoplay = true
			cn.add_child(fire_sfx)
			var chair := AssetLoader.load_model("res://assets/models/props/rocking_chair.glb", 1.1, func() -> Node3D:
				var fb := Node3D.new()
				_box(fb, Vector3(0.7, 0.12, 0.7), Vector3(0, 0.48, 0), Color(0.549, 0.369, 0.204), true)
				_box(fb, Vector3(0.7, 0.75, 0.12), Vector3(0, 0.9, -0.3), Color(0.549, 0.369, 0.204), true)
				_box(fb, Vector3(0.1, 0.12, 1.0), Vector3(-0.3, 0.08, 0), Color(0.361, 0.239, 0.133))
				_box(fb, Vector3(0.1, 0.12, 1.0), Vector3(0.3, 0.08, 0), Color(0.361, 0.239, 0.133))
				return fb
			)
			chair.position = Vector3(1.6, 0, 0)
			cn.add_child(chair)
			var chair_world := cn.to_global(Vector3(1.6, 0.5, 0))
			I.add(chair_world, 2.4, "Schaukelstuhl (Sitzen & Schaukeln)", func():
				var pl = game.get("player")
				if pl and pl.has_method("knockdown"):
					pl.sitting = true
					pl.global_position = Vector3(chair_world.x, world.height_at(chair_world.x, chair_world.z) + 0.1, chair_world.z)
					var tw := create_tween()
					tw.tween_property(chair, "rotation:x", deg_to_rad(-18.0), 0.55)
					tw.tween_property(chair, "rotation:x", deg_to_rad(28.0), 0.65)
					tw.tween_property(chair, "rotation:x", deg_to_rad(-42.0), 0.55)
					tw.tween_callback(func():
						pl.sitting = false
						pl.knockdown(2.0, "Schaukelstuhl gekippt!", Vector3(0, 2.2, 0))
						var rtw := create_tween()
						rtw.tween_property(chair, "rotation:x", 0.0, 1.0).set_delay(1.5)
					)
			)
			_log_hub_pos("Campfire & Rocking Chair", cp2)

	# 7. Green 4x4 ATV / Quad Bike am Camp Hub
	var atv_m := _get_marker("AtvSpawn")
	if atv_m != null:
		atv_spawn = {pos = atv_m.global_position, yaw = atv_m.global_rotation.y}
		_log_hub_pos("Green 4x4 ATV", Vector2(atv_m.global_position.x, atv_m.global_position.z))
	else:
		var aspot := _find_hub_spot(pub_2d, 10.0, 38.0, 2.2, avoid)
		if not aspot.is_empty():
			var ap2: Vector2 = aspot.pos
			atv_spawn = {pos = Vector3(ap2.x, world.height_at(ap2.x, ap2.y) + 0.6, ap2.y), yaw = aspot.yaw}
			_log_hub_pos("Green 4x4 ATV", ap2)
	_log_hub_pos("Swamp Biome (West/NW Gail)", Vector2(-220.0, -180.0))
	_log_hub_pos("Southern Mountains (Bear/Bigfoot)", Vector2(200.0, 1400.0))


func _log_hub_pos(label: String, p2: Vector2) -> void:
	var sp2 := Vector2(spawn.pos.x, spawn.pos.z)
	var d := p2 - sp2
	var ang := rad_to_deg(atan2(d.x, -d.y))
	if ang < 0.0:
		ang += 360.0
	var dirs := ["N", "NO", "O", "SO", "S", "SW", "W", "NW"]
	var compass: String = dirs[int(round(ang / 45.0)) % 8]
	print("HUB_POS | %s | (%.1f, %.1f) | %.1fm | %s" % [label, p2.x, p2.y, d.length(), compass])


func _register_existing_butcher_dropzone(parent: Node3D) -> void:
	var dz := parent.find_child("ButcherDropZone", true, false) as Node3D
	if dz != null:
		butcher_zones.append({pos = dz.global_position, node = dz, ring = dz.get_meta("ring", null), fill = dz.get_meta("fill", null)})


func _add_butcher_dropzone_local(parent: Node3D, local_pos: Vector3) -> void:
	var holder := _create_dropzone_node()
	holder.position = local_pos
	parent.add_child(holder)
	butcher_zones.append({pos = holder.global_position, node = holder, ring = holder.get_meta("ring"), fill = holder.get_meta("fill")})


func _add_butcher_dropzone(p2: Vector2) -> void:
	var y := world.height_at(p2.x, p2.y) + 0.04
	var holder := _create_dropzone_node()
	holder.position = Vector3(p2.x, y, p2.y)
	var h_x := world.height_at(p2.x + 1.0, p2.y) - world.height_at(p2.x - 1.0, p2.y)
	var h_z := world.height_at(p2.x, p2.y + 1.0) - world.height_at(p2.x, p2.y - 1.0)
	var nrm := Vector3(-h_x, 2.0, -h_z).normalized()
	if nrm.y > 0.5:
		var up := nrm
		var fwd := Vector3.FORWARD.slide(up).normalized()
		if fwd.length_squared() > 0.01:
			holder.basis = Basis(fwd.cross(up).normalized(), up, fwd)
	add_child(holder)
	butcher_zones.append({pos = Vector3(p2.x, y, p2.y), node = holder, ring = holder.get_meta("ring"), fill = holder.get_meta("fill")})


func _create_dropzone_node() -> Node3D:
	var holder := Node3D.new()
	holder.name = "ButcherDropZone"

	var fill_mesh := CylinderMesh.new()
	fill_mesh.top_radius = 1.05
	fill_mesh.bottom_radius = 1.05
	fill_mesh.height = 0.025
	fill_mesh.radial_segments = 28
	var fill_mat := StandardMaterial3D.new()
	fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fill_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fill_mat.albedo_color = Color(0.851, 0.169, 0.169, 0.36)  # #D92B2B
	var fill_mi := MeshInstance3D.new()
	fill_mi.mesh = fill_mesh
	fill_mi.material_override = fill_mat
	fill_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(fill_mi)

	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.96
	ring_mesh.outer_radius = 1.08
	ring_mesh.rings = 28
	ring_mesh.ring_segments = 8
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.albedo_color = Color(0.851, 0.169, 0.169, 1.0)  # #D92B2B
	var ring_mi := MeshInstance3D.new()
	ring_mi.mesh = ring_mesh
	ring_mi.position.y = 0.02
	ring_mi.material_override = ring_mat
	ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(ring_mi)

	var lbl := Label3D.new()
	lbl.text = "WILD HIER ABLEGEN"
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 44
	lbl.outline_size = 10
	lbl.modulate = Color(1.0, 0.92, 0.88)
	lbl.position = Vector3(0, 0.55, 0)
	holder.add_child(lbl)
	holder.set_meta("ring", ring_mi)
	holder.set_meta("fill", fill_mi)
	return holder


func flash_butcher_zone(zone: Dictionary) -> void:
	var ring_mi: MeshInstance3D = zone.ring
	var fill_mi: MeshInstance3D = zone.fill
	if ring_mi and fill_mi:
		(ring_mi.material_override as StandardMaterial3D).albedo_color = Color(0.20, 0.92, 0.38, 1.0)
		(fill_mi.material_override as StandardMaterial3D).albedo_color = Color(0.95, 0.80, 0.20, 0.55)
		get_tree().create_timer(0.65).timeout.connect(func():
			if is_instance_valid(ring_mi) and is_instance_valid(fill_mi):
				(ring_mi.material_override as StandardMaterial3D).albedo_color = Color(0.851, 0.169, 0.169, 1.0)
				(fill_mi.material_override as StandardMaterial3D).albedo_color = Color(0.851, 0.169, 0.169, 0.36)
		)


func _setup_jagdwagen_campfire() -> void:
	var parent := get_parent()
	if parent == null:
		return
	var cf_node: Node3D = null
	for ch in parent.get_children():
		if ch is Node3D and str(ch.name).to_lower().begins_with("camp fire"):
			cf_node = ch as Node3D
			break
	if cf_node == null:
		var overlays := parent.get_node_or_null("WorldOverlays")
		if overlays != null:
			for ch in overlays.get_children():
				if ch is Node3D and str(ch.name).to_lower().begins_with("camp fire"):
					cf_node = ch as Node3D
					break
	if cf_node == null:
		return
	var fx := Node3D.new()
	fx.name = "JagdwagenCampfireFX"
	fx.position = cf_node.global_position
	add_child(fx)

	var flame_mesh := SphereMesh.new()
	flame_mesh.radius = 0.22
	flame_mesh.height = 0.52
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.albedo_color = Color(1.0, 0.467, 0.067)
	flame_mesh.material = fmat
	var flame := MeshInstance3D.new()
	flame.name = "Flame"
	flame.mesh = flame_mesh
	flame.position = Vector3(0, 0.35, 0)
	fx.add_child(flame)
	var ftw := fx.create_tween().set_loops()
	ftw.tween_property(flame, "scale", Vector3(1.12, 1.25, 1.12), 0.16)
	ftw.tween_property(flame, "scale", Vector3(0.88, 0.85, 0.88), 0.19)

	var fl := OmniLight3D.new()
	fl.name = "FireLight"
	fl.position = Vector3(0, 0.6, 0)
	fl.light_color = Color(0.910, 0.416, 0.125)
	fl.light_energy = 1.8
	fl.omni_range = 10.0
	fx.add_child(fl)
	var fl_tw := fx.create_tween().set_loops()
	fl_tw.tween_property(fl, "light_energy", 2.3, 0.18)
	fl_tw.tween_property(fl, "light_energy", 1.4, 0.22)

	var sparks := GPUParticles3D.new()
	sparks.name = "Sparks"
	sparks.amount = 16
	sparks.lifetime = 1.4
	sparks.position = Vector3(0, 0.5, 0)
	var spm := ParticleProcessMaterial.new()
	spm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	spm.emission_sphere_radius = 0.25
	spm.direction = Vector3.UP
	spm.spread = 22.0
	spm.initial_velocity_min = 0.9
	spm.initial_velocity_max = 1.8
	spm.gravity = Vector3(0, 0.2, 0)
	sparks.process_material = spm
	var sm := SphereMesh.new()
	sm.radius = 0.03
	sm.height = 0.06
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = Color(1.0, 0.933, 0.533)
	sm.material = smat
	sparks.draw_pass_1 = sm
	fx.add_child(sparks)

	var fire_sfx := AudioStreamPlayer3D.new()
	fire_sfx.name = "FireAudio"
	fire_sfx.stream = Sfx.campfire()
	fire_sfx.bus = &"Ambience" if AudioServer.get_bus_index(&"Ambience") >= 0 else &"Master"
	fire_sfx.unit_size = 4.0
	fire_sfx.max_distance = 18.0
	fire_sfx.volume_db = -4.0
	fire_sfx.autoplay = true
	fx.add_child(fire_sfx)
	print("  Campfire-FX aktiviert: %s at (%.2f, %.2f, %.2f) (Flame + OmniLight3D + Sparks + AudioStreamPlayer3D)" % [cf_node.name, fx.position.x, fx.position.y, fx.position.z])


func _build_dealer_props(I: Interactions) -> void:
	if dealer.is_empty():
		return
	var d_sn: Node3D = dealer.get("scene_node", null)
	if d_sn != null:
		_npc_local(d_sn, "Autohändler Rudi", Vector3(0, 0, 9.0), 0.0, {shirt = Color(0.14, 0.36, 0.78), pants = Color(0.16, 0.18, 0.22), hat = "none"})
		I.add(Vector3(0, 0, 9.0), 3.5, "Autohaus Villach: Fahrzeuge kaufen & wechseln", func(): game.open_dealer(), null, d_sn)
		return
	var dnode := Node3D.new()
	dnode.name = "AutohausVillach"
	add_child(dnode)
	var dp: Vector3 = dealer.pos
	var dy: float = float(dealer.yaw)
	var fwd := Vector3(sin(dy), 0, cos(dy))
	var rgt := Vector3(fwd.z, 0, -fwd.x)
	var base_y := world.height_at(dp.x, dp.z) - 0.2
	var c := Vector3(dp.x, base_y, dp.z)
	# Modernes Autohaus-Gebäude (Halle mit Glasfront & Blau-Gold-Blende)
	_box(dnode, Vector3(18.0, 0.3, 14.0), c + Vector3(0, 0.15, 0), Color(0.32, 0.34, 0.38), true, dy)
	_box(dnode, Vector3(16.0, 5.2, 8.0), c - fwd * 2.5 + Vector3(0, 2.7, 0), Color(0.92, 0.93, 0.95), true, dy)
	_box(dnode, Vector3(14.8, 3.6, 0.2), c + fwd * 1.55 + Vector3(0, 2.2, 0), Color(0.45, 0.68, 0.85), false, dy)
	_box(dnode, Vector3(16.6, 0.6, 8.8), c - fwd * 2.5 + Vector3(0, 5.5, 0), Color(0.12, 0.26, 0.58), false, dy)
	_box(dnode, Vector3(16.8, 0.22, 9.0), c - fwd * 2.5 + Vector3(0, 5.9, 0), Color(0.95, 0.75, 0.18), false, dy)
	_sign(dnode, "AUTOHAUS VILLACH", Color(0.12, 0.30, 0.68), c + fwd * 2.2 + Vector3(0, 6.2, 0), dy, 10.5)
	var npc_pos := Vector3(dealer.door.x, world.height_at(dealer.door.x, dealer.door.z), dealer.door.z)
	_npc(dnode, "Autohändler Rudi", npc_pos, dy, {shirt = Color(0.14, 0.36, 0.78), pants = Color(0.16, 0.18, 0.22), hat = "none"})
	I.add(npc_pos, 3.8, "Autohaus Villach: Fahrzeuge kaufen & wechseln", func(): game.open_dealer())
	# 4 Ausstellungsfahrzeuge direkt vor dem Autohaus
	var showcase_ids: Array[String] = ["lambo", "nissan_gtr", "camaro_zl1", "ford_pickup_armored"]
	var offsets: Array[float] = [-6.5, -2.5, 2.5, 6.5]
	for i in showcase_ids.size():
		var vid: String = showcase_ids[i]
		var sp: Vector3 = c + fwd * 5.2 + rgt * offsets[i]
		sp.y = world.height_at(sp.x, sp.z)
		var m := VehicleCatalog.make_showcase_model(vid, 1, true)
		m.position = sp
		m.rotation.y = dy + (0.35 if offsets[i] < 0.0 else -0.35)
		dnode.add_child(m)
		var spec := VehicleCatalog.get_spec(vid)
		var sb := StaticBody3D.new()
		sb.position = sp + Vector3(0, float(spec.get("height", 1.4)) * 0.5, 0)
		sb.rotation.y = m.rotation.y
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(float(spec.get("width", 1.9)), float(spec.get("height", 1.4)), float(spec.get("length", 4.8)))
		cs.shape = bs
		sb.add_child(cs)
		dnode.add_child(sb)
		I.add(sp + Vector3(0, 0.9, 0), 3.2, "Autohaus: %s ansehen" % str(spec.name), func(): game.open_dealer(vid))


func _build_knockable_village_props() -> void:
	var holder := Node3D.new()
	holder.name = "PhysicsProps"
	add_child(holder)
	# Ein paar schlafende Kisten & Fässer an der Werkstatt und beim Hub (0 FPS bis Aufprall)
	if not garage.is_empty():
		var gp: Vector3 = garage.pos
		var gy: float = float(garage.yaw)
		var fwd := Vector3(sin(gy), 0, cos(gy))
		var rgt := Vector3(fwd.z, 0, -fwd.x)
		var g_side := gp + rgt * 7.2 + fwd * 2.5
		holder.add_child(PhysicsProp.make_barrel(world, v3(Vector2(g_side.x, g_side.z)), Color(0.75, 0.18, 0.14)))
		var g_side2 := g_side + fwd * 0.9 + rgt * 0.3
		holder.add_child(PhysicsProp.make_barrel(world, v3(Vector2(g_side2.x, g_side2.z)), Color(0.18, 0.36, 0.56)))
		var g_cr := g_side - fwd * 1.1
		holder.add_child(PhysicsProp.make_crate(world, v3(Vector2(g_cr.x, g_cr.z)), gy + 0.2))
		for k in 2:
			var cone_p := gp + fwd * 8.2 + rgt * (-4.8 if k == 0 else 4.8)
			holder.add_child(PhysicsProp.make_cone(world, v3(Vector2(cone_p.x, cone_p.z))))
	if not pub.is_empty():
		var pp: Vector3 = pub.door
		var c1 := Vector2(pp.x + 4.8, pp.z + 2.2)
		holder.add_child(PhysicsProp.make_crate(world, v3(c1), 0.15))
		var c2 := Vector2(pp.x + 5.7, pp.z + 2.5)
		holder.add_child(PhysicsProp.make_barrel(world, v3(c2), Color(0.22, 0.42, 0.24)))


func _add_night_lamp(parent: Node3D, pos: Vector3, col: Color, light_range: float, energy: float, with_pole := false, fade_begin := 45.0) -> void:
	var holder := Node3D.new()
	holder.position = pos
	parent.add_child(holder)
	var bulb_pos := Vector3.ZERO
	if with_pole:
		var metal := StandardMaterial3D.new()
		metal.albedo_color = Color(0.18, 0.20, 0.22)
		metal.roughness = 0.7
		var pole := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.08
		pm.bottom_radius = 0.08
		pm.height = 4.6
		pole.mesh = pm
		pole.position = Vector3(0, 2.3, 0)
		pole.material_override = metal
		pole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(pole)
		var arm := MeshInstance3D.new()
		var am := BoxMesh.new()
		am.size = Vector3(0.7, 0.08, 0.08)
		arm.mesh = am
		arm.position = Vector3(0.3, 4.55, 0)
		arm.material_override = metal
		arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(arm)
		bulb_pos = Vector3(0.55, 4.45, 0)
	var bulb := MeshInstance3D.new()
	var bm := SphereMesh.new()
	bm.radius = 0.16
	bm.height = 0.32
	bulb.mesh = bm
	bulb.position = bulb_pos
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = col
	bmat.emission = col
	bmat.emission_enabled = false
	bulb.material_override = bmat
	bulb.set_meta("night_energy", 3.2)
	bulb.add_to_group("night_emissive")
	holder.add_child(bulb)
	var l := OmniLight3D.new()
	l.position = bulb_pos
	l.omni_range = light_range
	l.light_energy = energy
	l.light_color = col
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = fade_begin
	l.distance_fade_length = 15.0
	l.visible = false
	l.add_to_group("night_light")
	holder.add_child(l)


func _build_night_lighting() -> void:
	var lights_root := Node3D.new()
	lights_root.name = "NightLights"
	add_child(lights_root)
	var warm := Color(1.0, 0.80, 0.48)
	var bright := Color(1.0, 0.92, 0.74)
	var placed: Array[Vector2] = []
	var avoid_pts: Array[Vector2] = []
	if spawn.has("pos"):
		avoid_pts.append(Vector2(spawn.pos.x, spawn.pos.z))
	if spawn.has("car_pos"):
		avoid_pts.append(Vector2(spawn.car_pos.x, spawn.car_pos.z))
	if pub.has("door"):
		avoid_pts.append(Vector2(pub.door.x, pub.door.z))
		_add_night_lamp(lights_root, (pub.door as Vector3) + Vector3(0, 3.2, 0), warm, 16.0, 2.0, false, 55.0)
	if atv_spawn.has("pos"):
		avoid_pts.append(Vector2(atv_spawn.pos.x, atv_spawn.pos.z))
	var fh: Node3D = game.get("hall") as Node3D if game != null else null
	if fh != null and is_instance_valid(fh):
		_add_night_lamp(lights_root, fh.to_global(Vector3(0, 3.4, 7.5)), warm, 16.0, 1.9, false, 55.0)
	if dealer.has("bay"):
		var db := dealer.bay as Vector3
		avoid_pts.append(Vector2(db.x, db.z))
		var dp2 := Vector2(db.x + 7.5, db.z + 6.5)
		if world.road_info(dp2, 6.5).tier == 0:
			_add_night_lamp(lights_root, v3(dp2), bright, 20.0, 2.4, true, 60.0)
			placed.append(dp2)
	for sid in shops:
		if shops[sid].has("door"):
			_add_night_lamp(lights_root, (shops[sid].door as Vector3) + Vector3(0, 3.2, 0), warm, 15.0, 1.8, false, 50.0)

	# Straßenlaternen entlang der Dorf-Hauptstraße (sauber auf dem Grünstreifen neben dem Asphalt)
	var center2 := home_center if home_center != Vector2.ZERO else (Vector2(spawn.pos.x, spawn.pos.z) if spawn.has("pos") else Vector2.ZERO)
	for i in 6:
		var probe := center2 + Vector2((i - 2.5) * 32.0, 14.0 if (i % 2 == 0) else -14.0)
		var ri: Dictionary = world.nearest_road(probe, [], 90.0)
		if ri.is_empty() or not ri.has("pos"):
			continue
		var rpos: Vector2 = ri.pos
		var rdir: Vector2 = ri.get("dir", Vector2.RIGHT)
		var side := Vector2(-rdir.y, rdir.x) * (1.0 if i % 2 == 0 else -1.0)
		var lp := rpos + side * 9.5
		if world.road_info(lp, 6.5).tier != 0:
			continue
		var blocked := false
		for ap in avoid_pts:
			if ap.distance_to(lp) < 12.0:
				blocked = true
				break
		if blocked:
			continue
		for p in placed:
			if p.distance_to(lp) < 18.0:
				blocked = true
				break
		if blocked:
			continue
		_add_night_lamp(lights_root, v3(lp), warm, 16.0, 1.7, true, 48.0)
		placed.append(lp)
