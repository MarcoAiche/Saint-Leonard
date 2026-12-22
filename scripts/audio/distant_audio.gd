class_name DistantAudio
extends RefCounted
## Reine Berechnungen für realistische Fern-Audio-Ausbreitung (Schallgeschwindigkeit, Dämpfung, Reichweite).
## Ohne Autoload-Abhängigkeit, damit sie direkt in Unit-Tests läuft.

const SPEED_OF_SOUND: float = 343.0
const MIN_DELAY_DIST: float = 35.0
const MAX_DELAY_SEC: float = 2.5
const SHOT_MAX_DIST: float = 850.0
const SHOT_FAR_THRESHOLD: float = 75.0
const BOOM_MAX_DIST: float = 1400.0
const BOOM_FAR_THRESHOLD: float = 95.0


static func propagation_delay(dist_m: float) -> float:
	if dist_m < MIN_DELAY_DIST:
		return 0.0
	return minf(dist_m / SPEED_OF_SOUND, MAX_DELAY_SEC)


static func lowpass_hz(dist_m: float, far_threshold: float, max_dist: float) -> float:
	if dist_m <= far_threshold:
		return 3200.0
	var span: float = maxf(max_dist - far_threshold, 1.0)
	var t: float = clampf((dist_m - far_threshold) / span, 0.0, 1.0)
	return lerpf(1800.0, 650.0, t)


static func is_audible(dist_m: float, max_dist: float) -> bool:
	return dist_m <= max_dist
