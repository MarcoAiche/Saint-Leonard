class_name VehicleCatalog
extends RefCounted
## Katalog aller kaufbaren (und Polizei-) Fahrzeuge mit exakten Preisen, Fahrphysik-Profilen,
## Sitzplätzen, Ladefläche, Anhängerkupplung und universellem GLB-Loader (inkl. Auto-Rad-Erkennung).

const ORDER := [
	"l200",
	"go_kart",
	"toyota_hilux",
	"van",
	"mazda_rx7",
	"ford_pickup",
	"dodge_charger",
	"ford_pickup_armored",
	"nissan_gtr",
	"camaro_zl1",
	"lambo",
]

const VEHICLES := {
	"l200": {
		id = "l200",
		name = "Mitsubishi L200",
		category = "Offroad / Pickup",
		price = 0,
		buyable = true,
		desc = "Bewährter 4x4-Starter-Pickup mit Ladefläche und Anhängerkupplung.",
		glb = "res://assets/models/vehicles/pickup_truck.glb",
		fallback_color = Color(0.72, 0.16, 0.12),
		length = 5.0,
		width = 1.85,
		height = 1.65,
		body_y = -0.635,
		body_z = -0.30,
		yaw_deg = 0.0,
		wheel_names = ["Mesh3 Model", "Mesh5 Model", "Mesh6 Model", "Mesh7 Model"],
		front_wheel_names = ["Mesh3 Model", "Mesh6 Model"],
		mass = 1950.0,
		com = Vector3(0, -0.42, 0.22),
		engine_force = 7500.0,
		top_speed = 135.0,
		reverse_speed = 26.0,
		max_steer = 0.55,
		base_friction = 2.8,
		front_grip = 1.0,
		rear_grip = 0.96,
		handbrake_slip = 0.42,
		offroad_base = 1.05,
		anti_roll = 5500.0,
		downforce = 1.2,
		susp_stiff = 40.0,
		susp_travel = 0.26,
		susp_rest = 0.28,
		damp_comp = 3.6,
		damp_relax = 4.5,
		wheel_radius = 0.42,
		wheel_x = 0.88,
		wheel_zf = 1.48,
		wheel_zr = -1.62,
		wheel_y = -0.05,
		damage_mult = 1.0,
		tank = 70.0,
		has_bed = true,
		has_hitch = true,
		pickup_bolt_ons = true,
		cargo_slots = [Vector3(-0.25, 0.46, -1.75), Vector3(0.25, 0.46, -1.75), Vector3(-0.25, 0.46, -1.35), Vector3(0.25, 0.46, -2.10)],
		seats = {driver = Vector3(0.42, 0.75, 0.25), passenger = Vector3(-0.42, 0.75, 0.25), bed_l = Vector3(-0.5, 0.9, -1.6), bed_r = Vector3(0.5, 0.9, -1.6)},
		hitch = Vector3(0, 0.04, -2.82),
	},
	"go_kart": {
		id = "go_kart",
		name = "Go-Kart",
		category = "Spaßfahrzeug",
		price = 1800,
		buyable = true,
		desc = "Ultraleicht, messerscharfe Lenkung — perfekt fürs Dorf, hilflos im Matsch.",
		glb = "res://assets/models/vehicles/go_kart.glb",
		fallback_color = Color(0.92, 0.18, 0.14),
		length = 2.25,
		width = 1.30,
		height = 0.85,
		body_y = -0.24,
		body_z = 0.0,
		yaw_deg = 90.0,
		mass = 380.0,
		com = Vector3(0, -0.28, 0.05),
		engine_force = 2400.0,
		top_speed = 95.0,
		reverse_speed = 18.0,
		max_steer = 0.68,
		base_friction = 3.2,
		front_grip = 1.08,
		rear_grip = 0.95,
		handbrake_slip = 0.35,
		offroad_base = 0.42,
		anti_roll = 2600.0,
		downforce = 0.6,
		susp_stiff = 32.0,
		susp_travel = 0.12,
		susp_rest = 0.14,
		damp_comp = 3.4,
		damp_relax = 4.2,
		wheel_radius = 0.22,
		wheel_x = 0.62,
		wheel_zf = 0.72,
		wheel_zr = -0.72,
		wheel_y = -0.04,
		damage_mult = 1.35,
		tank = 22.0,
		has_bed = false,
		has_hitch = false,
		pickup_bolt_ons = false,
		cargo_slots = [],
		seats = {driver = Vector3(0.0, 0.35, -0.1)},
		hitch = Vector3(0, 0, -1.2),
	},
	"toyota_hilux": {
		id = "toyota_hilux",
		name = "Toyota Hilux '97",
		category = "Offroad / Pickup",
		price = 5500,
		buyable = true,
		desc = "Unverwüstliche Bergziege — bester Gelände-Grip und extrem robust auf Forstwegen.",
		glb = "res://assets/models/vehicles/toyota_hilux.glb",
		fallback_color = Color(0.24, 0.38, 0.26),
		length = 4.95,
		width = 1.82,
		height = 1.72,
		body_y = -0.70,
		body_z = -0.20,
		yaw_deg = 180.0,
		mass = 1880.0,
		com = Vector3(0, -0.44, 0.20),
		engine_force = 8200.0,
		top_speed = 140.0,
		reverse_speed = 28.0,
		max_steer = 0.56,
		base_friction = 3.0,
		front_grip = 1.02,
		rear_grip = 1.0,
		handbrake_slip = 0.45,
		offroad_base = 1.45,
		anti_roll = 6000.0,
		downforce = 1.2,
		susp_stiff = 44.0,
		susp_travel = 0.30,
		susp_rest = 0.32,
		damp_comp = 3.8,
		damp_relax = 4.8,
		wheel_radius = 0.44,
		wheel_x = 0.86,
		wheel_zf = 1.45,
		wheel_zr = -1.55,
		wheel_y = -0.04,
		damage_mult = 0.55,
		tank = 75.0,
		has_bed = true,
		has_hitch = true,
		pickup_bolt_ons = true,
		cargo_slots = [Vector3(-0.25, 0.46, -1.65), Vector3(0.25, 0.46, -1.65), Vector3(-0.25, 0.46, -1.25), Vector3(0.25, 0.46, -2.00)],
		seats = {driver = Vector3(0.40, 0.78, 0.25), passenger = Vector3(-0.40, 0.78, 0.25), bed_l = Vector3(-0.5, 0.9, -1.5), bed_r = Vector3(0.5, 0.9, -1.5)},
		hitch = Vector3(0, 0.04, -2.75),
	},
	"van": {
		id = "van",
		name = "Mannschafts-Van",
		category = "Normal / Gruppe",
		price = 8500,
		buyable = true,
		desc = "Platz für die ganze Gruppe (6 Sitze), geschlossener Laderaum und Anhängerkupplung.",
		glb = "res://assets/models/vehicles/van.glb",
		fallback_color = Color(0.86, 0.88, 0.90),
		length = 5.20,
		width = 2.02,
		height = 2.15,
		body_y = -0.61,
		body_z = 0.0,
		yaw_deg = -90.0,
		mass = 2350.0,
		com = Vector3(0, -0.45, 0.15),
		engine_force = 8600.0,
		top_speed = 130.0,
		reverse_speed = 24.0,
		max_steer = 0.52,
		base_friction = 2.75,
		front_grip = 1.0,
		rear_grip = 0.98,
		handbrake_slip = 0.48,
		offroad_base = 0.78,
		anti_roll = 7200.0,
		downforce = 1.4,
		susp_stiff = 46.0,
		susp_travel = 0.24,
		susp_rest = 0.26,
		damp_comp = 4.0,
		damp_relax = 5.0,
		wheel_radius = 0.40,
		wheel_x = 0.92,
		wheel_zf = 1.60,
		wheel_zr = -1.60,
		wheel_y = -0.05,
		damage_mult = 0.85,
		tank = 85.0,
		has_bed = true,
		enclosed_cargo = true,
		has_hitch = true,
		pickup_bolt_ons = false,
		cargo_slots = [Vector3(-0.35, 0.40, -1.35), Vector3(0.35, 0.40, -1.35), Vector3(-0.35, 0.40, -1.95), Vector3(0.35, 0.40, -1.95)],
		seats = {
			driver = Vector3(0.45, 0.85, 0.95),
			passenger = Vector3(-0.45, 0.85, 0.95),
			mid_l = Vector3(0.45, 0.85, -0.10),
			mid_r = Vector3(-0.45, 0.85, -0.10),
			rear_l = Vector3(0.45, 0.85, -1.10),
			rear_r = Vector3(-0.45, 0.85, -1.10),
		},
		hitch = Vector3(0, 0.02, -2.72),
	},
	"mazda_rx7": {
		id = "mazda_rx7",
		name = "Mazda RX-7",
		category = "Normal / Coupé",
		price = 9500,
		buyable = true,
		desc = "Leichtes, wendiges Straßen-Coupé mit sauberem Handling für Dorf & Landstraße.",
		glb = "res://assets/models/vehicles/mazda_rx7.glb",
		fallback_color = Color(0.82, 0.14, 0.16),
		length = 4.35,
		width = 1.78,
		height = 1.26,
		body_y = -0.45,
		body_z = 0.0,
		yaw_deg = 0.0,
		mass = 1320.0,
		com = Vector3(0, -0.36, 0.10),
		engine_force = 6800.0,
		top_speed = 185.0,
		reverse_speed = 30.0,
		max_steer = 0.56,
		base_friction = 3.25,
		front_grip = 1.02,
		rear_grip = 1.02,
		handbrake_slip = 0.45,
		offroad_base = 0.55,
		anti_roll = 6800.0,
		downforce = 2.6,
		susp_stiff = 52.0,
		susp_travel = 0.16,
		susp_rest = 0.18,
		damp_comp = 4.0,
		damp_relax = 4.8,
		wheel_radius = 0.34,
		wheel_x = 0.80,
		wheel_zf = 1.32,
		wheel_zr = -1.28,
		wheel_y = -0.02,
		damage_mult = 1.15,
		tank = 62.0,
		has_bed = false,
		has_hitch = false,
		pickup_bolt_ons = false,
		cargo_slots = [Vector3(0.0, 0.38, -1.55)],
		seats = {driver = Vector3(0.38, 0.52, -0.05), passenger = Vector3(-0.38, 0.52, -0.05)},
		hitch = Vector3(0, 0, -2.2),
	},
	"ford_pickup": {
		id = "ford_pickup",
		name = "Ford Pickup V8",
		category = "Offroad / Schwerlast",
		price = 11000,
		buyable = true,
		desc = "Starker V8-Arbeitspickup mit 6 Ladeplätzen — zieht volle Anhänger locker bergauf.",
		glb = "res://assets/models/vehicles/ford_pickup.glb",
		fallback_color = Color(0.18, 0.32, 0.58),
		length = 5.45,
		width = 2.02,
		height = 1.85,
		body_y = -0.71,
		body_z = -0.20,
		yaw_deg = 0.0,
		mass = 2350.0,
		com = Vector3(0, -0.45, 0.25),
		engine_force = 10400.0,
		top_speed = 150.0,
		reverse_speed = 28.0,
		max_steer = 0.52,
		base_friction = 2.95,
		front_grip = 1.0,
		rear_grip = 0.98,
		handbrake_slip = 0.44,
		offroad_base = 1.30,
		anti_roll = 7000.0,
		downforce = 1.4,
		susp_stiff = 48.0,
		susp_travel = 0.28,
		susp_rest = 0.30,
		damp_comp = 4.2,
		damp_relax = 5.2,
		wheel_radius = 0.46,
		wheel_x = 0.92,
		wheel_zf = 1.62,
		wheel_zr = -1.72,
		wheel_y = -0.04,
		damage_mult = 0.75,
		tank = 95.0,
		has_bed = true,
		has_hitch = true,
		pickup_bolt_ons = true,
		cargo_slots = [
			Vector3(-0.32, 0.48, -1.25), Vector3(0.32, 0.48, -1.25),
			Vector3(-0.32, 0.48, -1.75), Vector3(0.32, 0.48, -1.75),
			Vector3(-0.32, 0.48, -2.25), Vector3(0.32, 0.48, -2.25),
		],
		seats = {driver = Vector3(0.46, 0.82, 0.35), passenger = Vector3(-0.46, 0.82, 0.35), bed_l = Vector3(-0.55, 0.95, -1.7), bed_r = Vector3(0.55, 0.95, -1.7)},
		hitch = Vector3(0, 0.04, -3.02),
	},
	"dodge_charger": {
		id = "dodge_charger",
		name = "Dodge Charger",
		category = "Sport / Muscle",
		price = 20000,
		buyable = true,
		desc = "Brutales 4-Sitzer-V8-Muscle-Car — druckvoller Antritt und langer Power-Slide.",
		glb = "res://assets/models/vehicles/dodge_charger.glb",
		fallback_color = Color(0.14, 0.14, 0.16),
		length = 5.05,
		width = 1.92,
		height = 1.42,
		body_y = -0.49,
		body_z = 0.0,
		yaw_deg = 0.0,
		mass = 1820.0,
		com = Vector3(0, -0.40, 0.18),
		engine_force = 11200.0,
		top_speed = 210.0,
		reverse_speed = 34.0,
		max_steer = 0.54,
		base_friction = 3.2,
		front_grip = 1.05,
		rear_grip = 0.90,
		handbrake_slip = 0.28,
		offroad_base = 0.52,
		anti_roll = 8200.0,
		downforce = 3.4,
		susp_stiff = 56.0,
		susp_travel = 0.17,
		susp_rest = 0.19,
		damp_comp = 4.4,
		damp_relax = 5.2,
		wheel_radius = 0.36,
		wheel_x = 0.86,
		wheel_zf = 1.50,
		wheel_zr = -1.48,
		wheel_y = -0.03,
		damage_mult = 0.95,
		tank = 72.0,
		has_bed = false,
		has_hitch = false,
		pickup_bolt_ons = false,
		cargo_slots = [Vector3(0.0, 0.42, -1.85)],
		seats = {driver = Vector3(0.40, 0.58, 0.15), passenger = Vector3(-0.40, 0.58, 0.15), rear_l = Vector3(0.40, 0.58, -0.75), rear_r = Vector3(-0.40, 0.58, -0.75)},
		hitch = Vector3(0, 0, -2.5),
	},
	"ford_pickup_armored": {
		id = "ford_pickup_armored",
		name = "Armored Ford Pickup",
		category = "Offroad / Panzer",
		price = 25900,
		buyable = true,
		desc = "Schwer gepanzerter Offroad-Koloss — steckt Crashes und Straßensperren locker weg.",
		glb = "res://assets/models/vehicles/ford_pickup_armored.glb",
		fallback_color = Color(0.22, 0.25, 0.22),
		length = 5.55,
		width = 2.12,
		height = 1.98,
		body_y = -0.75,
		body_z = -0.20,
		yaw_deg = 0.0,
		mass = 3100.0,
		com = Vector3(0, -0.48, 0.25),
		engine_force = 13500.0,
		top_speed = 145.0,
		reverse_speed = 28.0,
		max_steer = 0.50,
		base_friction = 3.1,
		front_grip = 1.02,
		rear_grip = 1.02,
		handbrake_slip = 0.50,
		offroad_base = 1.40,
		anti_roll = 9800.0,
		downforce = 1.8,
		susp_stiff = 62.0,
		susp_travel = 0.28,
		susp_rest = 0.30,
		damp_comp = 5.2,
		damp_relax = 6.2,
		wheel_radius = 0.48,
		wheel_x = 0.96,
		wheel_zf = 1.65,
		wheel_zr = -1.75,
		wheel_y = -0.04,
		damage_mult = 0.22,
		tank = 110.0,
		has_bed = true,
		has_hitch = true,
		pickup_bolt_ons = true,
		cargo_slots = [Vector3(-0.30, 0.50, -1.65), Vector3(0.30, 0.50, -1.65), Vector3(-0.30, 0.50, -2.15), Vector3(0.30, 0.50, -2.15)],
		seats = {driver = Vector3(0.46, 0.88, 0.35), passenger = Vector3(-0.46, 0.88, 0.35), bed_l = Vector3(-0.55, 0.98, -1.7), bed_r = Vector3(0.55, 0.98, -1.7)},
		hitch = Vector3(0, 0.04, -3.08),
	},
	"nissan_gtr": {
		id = "nissan_gtr",
		name = "Nissan GT-R",
		category = "Sport / Allrad",
		price = 29000,
		buyable = true,
		desc = "Allrad-Grip-Monster — schnellster Sprint von 0–100 und stabil selbst bei Regen.",
		glb = "res://assets/models/vehicles/nissan_gtr.glb",
		fallback_color = Color(0.76, 0.78, 0.82),
		length = 4.70,
		width = 1.90,
		height = 1.36,
		body_y = -0.47,
		body_z = 0.0,
		yaw_deg = 0.0,
		mass = 1720.0,
		com = Vector3(0, -0.40, 0.14),
		engine_force = 13400.0,
		top_speed = 240.0,
		reverse_speed = 36.0,
		max_steer = 0.54,
		base_friction = 3.75,
		front_grip = 1.06,
		rear_grip = 1.06,
		handbrake_slip = 0.36,
		offroad_base = 0.72,
		anti_roll = 9400.0,
		downforce = 4.6,
		susp_stiff = 64.0,
		susp_travel = 0.15,
		susp_rest = 0.17,
		damp_comp = 4.8,
		damp_relax = 5.6,
		wheel_radius = 0.35,
		wheel_x = 0.85,
		wheel_zf = 1.42,
		wheel_zr = -1.38,
		wheel_y = -0.02,
		damage_mult = 1.05,
		tank = 74.0,
		has_bed = false,
		has_hitch = false,
		pickup_bolt_ons = false,
		cargo_slots = [Vector3(0.0, 0.38, -1.65)],
		seats = {driver = Vector3(0.40, 0.55, 0.0), passenger = Vector3(-0.40, 0.55, 0.0)},
		hitch = Vector3(0, 0, -2.35),
	},
	"camaro_zl1": {
		id = "camaro_zl1",
		name = "Camaro ZL1",
		category = "Sport / Track",
		price = 32000,
		buyable = true,
		desc = "Messerscharfes Kompressor-Coupé — steifes Rennfahrwerk und rasante Kurvenlage.",
		glb = "res://assets/models/vehicles/camaro_zl1.glb",
		fallback_color = Color(0.95, 0.72, 0.08),
		length = 4.78,
		width = 1.92,
		height = 1.35,
		body_y = -0.47,
		body_z = 0.0,
		yaw_deg = -116.3,
		mass = 1760.0,
		com = Vector3(0, -0.40, 0.15),
		engine_force = 12800.0,
		top_speed = 225.0,
		reverse_speed = 34.0,
		max_steer = 0.54,
		base_friction = 3.55,
		front_grip = 1.06,
		rear_grip = 0.98,
		handbrake_slip = 0.30,
		offroad_base = 0.52,
		anti_roll = 9800.0,
		downforce = 4.4,
		susp_stiff = 66.0,
		susp_travel = 0.15,
		susp_rest = 0.17,
		damp_comp = 4.8,
		damp_relax = 5.6,
		wheel_radius = 0.35,
		wheel_x = 0.86,
		wheel_zf = 1.44,
		wheel_zr = -1.40,
		wheel_y = -0.02,
		damage_mult = 1.05,
		tank = 72.0,
		has_bed = false,
		has_hitch = false,
		pickup_bolt_ons = false,
		cargo_slots = [Vector3(0.0, 0.38, -1.70)],
		seats = {driver = Vector3(0.40, 0.55, 0.0), passenger = Vector3(-0.40, 0.55, 0.0)},
		hitch = Vector3(0, 0, -2.4),
	},
	"lambo": {
		id = "lambo",
		name = "Lamborghini",
		category = "Supersportwagen",
		price = 63830,
		buyable = true,
		desc = "Das schnellste Auto in ganz Kärnten — maximaler Abtrieb auf Asphalt, nichts für den Wald.",
		glb = "res://assets/models/vehicles/lambo.glb",
		fallback_color = Color(0.96, 0.45, 0.06),
		length = 4.78,
		width = 2.04,
		height = 1.15,
		body_y = -0.435,
		body_z = 0.0,
		yaw_deg = 0.0,
		mass = 1560.0,
		com = Vector3(0, -0.38, -0.08),
		engine_force = 15800.0,
		top_speed = 275.0,
		reverse_speed = 40.0,
		max_steer = 0.52,
		base_friction = 3.95,
		front_grip = 1.08,
		rear_grip = 1.06,
		handbrake_slip = 0.34,
		offroad_base = 0.38,
		anti_roll = 11200.0,
		downforce = 6.5,
		susp_stiff = 74.0,
		susp_travel = 0.12,
		susp_rest = 0.14,
		damp_comp = 5.4,
		damp_relax = 6.2,
		wheel_radius = 0.34,
		wheel_x = 0.90,
		wheel_zf = 1.40,
		wheel_zr = -1.36,
		wheel_y = -0.02,
		damage_mult = 1.25,
		tank = 85.0,
		has_bed = false,
		has_hitch = false,
		pickup_bolt_ons = false,
		cargo_slots = [],
		seats = {driver = Vector3(0.42, 0.46, 0.05), passenger = Vector3(-0.42, 0.46, 0.05)},
		hitch = Vector3(0, 0, -2.4),
	},
	"police_car": {
		id = "police_car",
		name = "Streifenwagen",
		category = "Polizei",
		price = 0,
		buyable = false,
		desc = "Nur für die Polizei (P2-M7).",
		glb = "res://assets/models/vehicles/police_car.glb",
		fallback_color = Color(0.92, 0.92, 0.95),
		length = 4.85,
		width = 1.88,
		height = 1.48,
		body_y = -0.49,
		body_z = 0.0,
		yaw_deg = 0.0,
		mass = 1780.0,
		com = Vector3(0, -0.40, 0.15),
		engine_force = 9200.0,
		top_speed = 175.0,
		reverse_speed = 30.0,
		max_steer = 0.54,
		base_friction = 3.25,
		front_grip = 1.04,
		rear_grip = 1.0,
		handbrake_slip = 0.38,
		offroad_base = 0.65,
		anti_roll = 7600.0,
		downforce = 2.4,
		susp_stiff = 52.0,
		susp_travel = 0.18,
		susp_rest = 0.20,
		damp_comp = 4.2,
		damp_relax = 5.0,
		wheel_radius = 0.36,
		wheel_x = 0.84,
		wheel_zf = 1.45,
		wheel_zr = -1.42,
		wheel_y = -0.03,
		damage_mult = 0.85,
		tank = 70.0,
		has_bed = false,
		has_hitch = false,
		pickup_bolt_ons = false,
		cargo_slots = [],
		seats = {driver = Vector3(0.40, 0.60, 0.15), passenger = Vector3(-0.40, 0.60, 0.15)},
		hitch = Vector3(0, 0, -2.4),
	},
}


static func get_spec(id: String) -> Dictionary:
	return VEHICLES.get(id, VEHICLES["l200"])


static func display_name(id: String) -> String:
	return str(get_spec(id).name)


static func buyable_ids() -> Array:
	return ORDER.duplicate()


## Lädt ein Fahrzeug-GLB normalisiert (+Z vorne, Länge = spec.length, Boden bei body_y).
## Gibt {root: Node3D, wheels: Array[Node3D], front_wheels: Array[Node3D]} zurück (root == null wenn GLB fehlt).
static func load_vehicle_glb(id: String, for_preview := false, render_layer := 1) -> Dictionary:
	var spec := get_spec(id)
	var glb_path := str(spec.get("glb", ""))
	if glb_path.is_empty() or not ResourceLoader.exists(glb_path):
		return {root = null, wheels = [], front_wheels = []}
	var scene := ResourceLoader.load(glb_path) as PackedScene
	if scene == null:
		return {root = null, wheels = [], front_wheels = []}
	var inst := scene.instantiate() as Node3D
	if inst == null:
		return {root = null, wheels = [], front_wheels = []}

	# Auto-Ausrichtung: Längsachse auf +Z ausrichten (plus optionaler yaw_deg-Feinabgleich)
	var raw_bounds := AssetLoader._compute_visual_aabb(inst)
	var yaw_rad := deg_to_rad(float(spec.get("yaw_deg", 0.0)))
	if is_zero_approx(yaw_rad) and raw_bounds.size.x > raw_bounds.size.z * 1.12:
		yaw_rad = PI * 0.5

	var orient := Node3D.new()
	orient.name = "Orient"
	orient.rotation.y = yaw_rad
	orient.add_child(inst)

	var wrapper := Node3D.new()
	wrapper.name = "VehicleVisual_" + id
	wrapper.add_child(orient)

	var bounds := _compute_exact_aabb(wrapper) if absf(fmod(float(spec.get("yaw_deg", 0.0)), 90.0)) > 1.0 else AssetLoader._compute_visual_aabb(wrapper)
	var target_len := float(spec.get("length", 4.8))
	var ref_z := maxf(bounds.size.z, 0.001)
	var sc := target_len / ref_z
	orient.scale = Vector3.ONE * sc
	var center := bounds.position + bounds.size * 0.5
	var body_y := 0.0 if for_preview else float(spec.get("body_y", -0.40))
	var body_z := 0.0 if for_preview else float(spec.get("body_z", 0.0))
	orient.position = Vector3(-center.x * sc, body_y - bounds.position.y * sc, body_z - center.z * sc)
	AssetLoader._configure_meshes(orient, false, render_layer)

	var spin_wheels: Array[Node3D] = []
	var steer_wheels: Array[Node3D] = []
	if not for_preview:
		_bind_glb_wheels(inst, orient, spec, spin_wheels, steer_wheels)
	return {root = wrapper, wheels = spin_wheels, front_wheels = steer_wheels}


## Erstellt eine komplette Vorschau-/Park-Figur (GLB oder stilisierter Fallback) mit Boden bei y = 0.
static func make_showcase_model(id: String, render_layer := 1, world_prop := false) -> Node3D:
	var loaded := load_vehicle_glb(id, true, render_layer)
	if loaded.root != null:
		if world_prop:
			_optimize_world_showcase(loaded.root)
		return loaded.root
	var spec := get_spec(id)
	var root := Node3D.new()
	var col: Color = spec.get("fallback_color", Color(0.6, 0.2, 0.15))
	var l := float(spec.get("length", 4.6))
	var w := float(spec.get("width", 1.85))
	var h := float(spec.get("height", 1.45))
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(w, h * 0.45, l)
	body.mesh = bm
	body.position = Vector3(0, h * 0.35, 0)
	body.material_override = Toon.solid(col, true, 0.02)
	body.layers = render_layer
	root.add_child(body)
	var cab := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(w * 0.88, h * 0.42, l * 0.48)
	cab.mesh = cm
	cab.position = Vector3(0, h * 0.72, -l * 0.05)
	cab.material_override = Toon.solid(col.darkened(0.08), true, 0.02)
	cab.layers = render_layer
	root.add_child(cab)
	return root


static func _bind_glb_wheels(inst: Node3D, orient: Node3D, spec: Dictionary, spin_out: Array[Node3D], steer_out: Array[Node3D]) -> void:
	var explicit_names: Array = spec.get("wheel_names", [])
	var explicit_front: Array = spec.get("front_wheel_names", [])
	var candidates: Array[Node3D] = []
	if not explicit_names.is_empty():
		for wname in explicit_names:
			var wn := inst.find_child(str(wname), true, false)
			if wn is Node3D:
				candidates.append(wn as Node3D)
	else:
		# Automatische Erkennung nach Namen (wheel, tire, circle.00x)
		var stack: Array[Node] = [inst]
		while not stack.is_empty():
			var cur: Node = stack.pop_back()
			if cur is MeshInstance3D:
				var low := cur.name.to_lower()
				if low.contains("wheel") or low.contains("tire") or low.begins_with("circle"):
					if not low.contains("backwheels"):
						candidates.append(cur as Node3D)
			for ch in cur.get_children():
				stack.append(ch)
	if candidates.size() < 2 or candidates.size() > 6:
		return

	# Vorne/Hinten anhand der Position im orient-Raum (+Z = vorne) bestimmen
	var z_vals: Array[float] = []
	for wn in candidates:
		var mi: MeshInstance3D = wn as MeshInstance3D if wn is MeshInstance3D else wn.find_child("*", true, false) as MeshInstance3D
		if mi == null:
			z_vals.append(0.0)
			continue
		var lp := orient.transform * _local_point_in(mi, inst, mi.get_aabb().get_center())
		z_vals.append(lp.z)
	var z_mid := 0.0
	for zv in z_vals:
		z_mid += zv / float(z_vals.size())

	for i in candidates.size():
		var wn := candidates[i]
		var mi: MeshInstance3D = wn as MeshInstance3D if wn is MeshInstance3D else wn.find_child("*", true, false) as MeshInstance3D
		var low := wn.name.to_lower()
		var is_front := false
		if not explicit_front.is_empty():
			is_front = wn.name in explicit_front
		elif low.contains("front") or low.contains("_fl") or low.contains("_fr") or low.begins_with("fl_") or low.begins_with("fr_"):
			is_front = true
		elif low.contains("rear") or low.contains("back") or low.contains("_rl") or low.contains("_rr") or low.begins_with("rl_") or low.begins_with("rr_"):
			is_front = false
		else:
			is_front = z_vals[i] > z_mid + 0.1

		if mi:
			var center: Vector3 = mi.get_aabb().get_center()
			var steer_pivot := Node3D.new()
			steer_pivot.name = wn.name + "_SteerPivot"
			var parent := wn.get_parent()
			if parent == null:
				continue
			var idx := wn.get_index()
			steer_pivot.transform = wn.transform
			steer_pivot.translate_object_local(center)
			parent.add_child(steer_pivot)
			parent.move_child(steer_pivot, idx)
			parent.remove_child(wn)
			wn.owner = null
			var spin_pivot := Node3D.new()
			spin_pivot.name = wn.name + "_SpinPivot"
			steer_pivot.add_child(spin_pivot)
			spin_pivot.add_child(wn)
			wn.transform = Transform3D(Basis.IDENTITY, -center)
			spin_out.append(spin_pivot)
			if is_front:
				steer_out.append(steer_pivot)
		else:
			spin_out.append(wn)
			if is_front:
				steer_out.append(wn)


static func _local_point_in(node: Node3D, ancestor: Node3D, pt: Vector3) -> Vector3:
	var p := pt
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			p = (cur as Node3D).transform * p
		cur = cur.get_parent()
	return p


## Exakte Vertex-AABB nach beliebiger Rotation (für schräg exportierte Meshes wie Camaro ZL1)
static func _compute_exact_aabb(root: Node3D) -> AABB:
	var first := true
	var out := AABB()
	var stack: Array = [[root, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var n: Node = item[0]
		var xf: Transform3D = item[1]
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			var mesh := (n as MeshInstance3D).mesh
			for si in mesh.get_surface_count():
				var arrs := mesh.surface_get_arrays(si)
				if arrs.size() > Mesh.ARRAY_VERTEX and arrs[Mesh.ARRAY_VERTEX] is PackedVector3Array:
					var verts: PackedVector3Array = arrs[Mesh.ARRAY_VERTEX]
					for v in verts:
						var wp := xf * v
						if first:
							out = AABB(wp, Vector3.ZERO)
							first = false
						else:
							out = out.expand(wp)
		for ch in n.get_children():
			var cxf := xf * (ch as Node3D).transform if ch is Node3D else xf
			stack.append([ch, cxf])
	return out if not first else AssetLoader._compute_visual_aabb(root)


static func _optimize_world_showcase(root: Node3D) -> void:
	for n in root.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.visibility_range_end = 180.0
		g.visibility_range_end_margin = 20.0
