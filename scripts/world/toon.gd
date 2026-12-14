@tool
class_name Toon
extends RefCounted
## Materialien für den Look (Mischung aus Cartoon und semi-realistisch): weiches Licht, keine Glanzlichter,
## Farbe kommt aus den Vertexfarben, optional mit dunkler Umrisslinie.

static var _cache := {}

const TERRAIN_SHADER := """
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	float n_macro = value_noise(v_world_pos.xz * 0.045);
	float n_mid = value_noise(v_world_pos.xz * 0.45);
	float n_micro = value_noise(v_world_pos.xz * 2.8);
	float detail = 0.87 + n_macro * 0.12 + n_mid * 0.09 + n_micro * 0.07;

	vec3 base = COLOR.rgb;
	// Nur grasige/grüne Flächen erhalten Zweiton-Grasvariation, Straßen/Schotter/Sand bleiben sauber
	float is_grass = smoothstep(0.02, 0.09, base.g - max(base.r, base.b) * 0.85);
	float luma = dot(base, vec3(0.299, 0.587, 0.114));
	vec3 muted_grass = mix(base, vec3(luma), 0.16);
	vec3 warm_moss = muted_grass * vec3(1.06, 0.96, 0.82);
	vec3 cool_meadow = muted_grass * vec3(0.90, 1.03, 0.92);
	vec3 grass_col = mix(warm_moss, cool_meadow, smoothstep(0.28, 0.72, n_macro));
	vec3 col = mix(base, grass_col, is_grass);

	// Steigungsschattierung (Erde & Fels an Hängen, auf Straßen durch is_grass gedämpft)
	float slope = 1.0 - clamp(abs(v_world_normal.y), 0.0, 1.0);
	float dirt_w = smoothstep(0.16, 0.34, slope) * (0.25 + 0.75 * is_grass);
	float rock_w = smoothstep(0.34, 0.56, slope) * (0.35 + 0.65 * is_grass);
	float high_rock = smoothstep(140.0, 260.0, v_world_pos.y) * smoothstep(0.12, 0.32, slope) * 0.55;
	vec3 dirt_col = vec3(0.36, 0.29, 0.21) * (0.9 + n_mid * 0.2);
	vec3 rock_col = vec3(0.42, 0.41, 0.40) * (0.88 + n_mid * 0.24);
	col = mix(col, dirt_col, dirt_w * 0.75);
	col = mix(col, rock_col, clamp(rock_w + high_rock, 0.0, 0.92));

	ALBEDO = clamp(col * detail, vec3(0.0), vec3(1.0));
	ROUGHNESS = mix(0.84, 0.95, n_mid);
	SPECULAR = 0.12;
}
"""


static func terrain_material() -> ShaderMaterial:
	if _cache.has("terrain"):
		return _cache["terrain"]
	var sh := Shader.new()
	sh.code = TERRAIN_SHADER
	var sm := ShaderMaterial.new()
	sm.shader = sh
	_cache["terrain"] = sm
	return sm


static func material(outline := false, double_sided := false) -> StandardMaterial3D:
	var key := "%s_%s" % [outline, double_sided]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	m.roughness = 0.85
	if double_sided:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if outline:
		m.next_pass = outline_material()
	_cache[key] = m
	return m


## Einfarbiges Stylized Low-Poly Material (Matte-to-Satin, ohne schwere schwarze Outlines).
static func solid(color: Color, outline := false, outline_width := 0.025) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	m.roughness = 0.82
	if outline:
		m.next_pass = outline_material(outline_width)
	return m


static func outline_material(width := 0.07) -> StandardMaterial3D:
	var o := StandardMaterial3D.new()
	o.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	o.albedo_color = Color(0.13, 0.11, 0.12)
	o.cull_mode = BaseMaterial3D.CULL_FRONT
	o.grow = true
	o.grow_amount = width
	return o


static func water() -> StandardMaterial3D:
	if _cache.has("water"):
		return _cache["water"]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 1.0, 1.0, 0.82)
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	m.roughness = 0.14
	m.emission_enabled = true
	m.emission = Color(0.06, 0.22, 0.34)
	_cache["water"] = m
	return m
