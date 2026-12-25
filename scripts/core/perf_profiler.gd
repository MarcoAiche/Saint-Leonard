class_name PerfProfiler
extends RefCounted
## Frame-Time-Messung (60-FPS-Budget: 16.7 ms) und Live-Pass-Umschalter für das F3-Overlay.
## Hilft beim Messen, welcher Effekt auf Laptops am meisten Frame-Zeit kostet.

const BUDGET_MS: float = 16.67
const WARN_MS: float = 25.0

static var disable_shadows: bool = false
static var disable_fog: bool = false
static var disable_clouds: bool = false
static var disable_rain: bool = false

var avg_ms: float = BUDGET_MS
var peak_ms: float = 0.0
var baseline_ms: float = -1.0
var _peak_t: float = 0.0


static func reset_overrides() -> void:
	disable_shadows = false
	disable_fog = false
	disable_clouds = false
	disable_rain = false


static func has_any_override() -> bool:
	return disable_shadows or disable_fog or disable_clouds or disable_rain


static func budget_status(frame_ms: float) -> String:
	if frame_ms <= BUDGET_MS:
		return "OK"
	if frame_ms <= WARN_MS:
		return "WARN"
	return "SLOW"


static func budget_color(frame_ms: float) -> Color:
	if frame_ms <= BUDGET_MS:
		return Color(0.68, 0.98, 0.68)
	if frame_ms <= WARN_MS:
		return Color(1.0, 0.86, 0.45)
	return Color(1.0, 0.52, 0.48)


func reset() -> void:
	avg_ms = BUDGET_MS
	peak_ms = 0.0
	baseline_ms = -1.0
	_peak_t = 0.0


func record_frame(delta: float) -> void:
	var frame_ms: float = maxf(0.0, delta * 1000.0)
	avg_ms = lerpf(avg_ms, frame_ms, 0.12)
	_peak_t += delta
	if _peak_t >= 2.0:
		_peak_t = 0.0
		peak_ms = frame_ms
	else:
		peak_ms = maxf(peak_ms, frame_ms)


## Schaltet einen Render-Pass aus/an und merkt sich beim ersten AUS den Basiswert.
## Gibt true zurück, wenn der Pass jetzt deaktiviert (AUS) ist.
func toggle_pass(pass_name: String) -> bool:
	var was_any: bool = has_any_override()
	var is_off: bool = false
	match pass_name:
		"shadows":
			disable_shadows = not disable_shadows
			is_off = disable_shadows
		"fog":
			disable_fog = not disable_fog
			is_off = disable_fog
		"clouds":
			disable_clouds = not disable_clouds
			is_off = disable_clouds
		"rain":
			disable_rain = not disable_rain
			is_off = disable_rain
		_:
			return false
	if not was_any and has_any_override():
		baseline_ms = avg_ms
	elif not has_any_override():
		baseline_ms = -1.0
	return is_off


func delta_vs_baseline_ms() -> float:
	if baseline_ms <= 0.0:
		return 0.0
	return avg_ms - baseline_ms


func pass_summary() -> String:
	var line: String = "[F4] Schatten: %s | [F5] Nebel: %s | [F6] Wolken: %s | [F7] Regen: %s" % [
		"AUS" if disable_shadows else "AN",
		"AUS" if disable_fog else "AN",
		"AUS" if disable_clouds else "AN",
		"AUS" if disable_rain else "AN",
	]
	if has_any_override() and baseline_ms > 0.0:
		line += "\nBasis: %.1f ms -> Jetzt: %.1f ms (Δ %+.1f ms)" % [
			baseline_ms, avg_ms, delta_vs_baseline_ms()
		]
	return line
