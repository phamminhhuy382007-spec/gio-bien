class_name EmotionModel
extends RefCounted
## Five emotions 0–100 with appraisal and drift toward baseline (GDD 15).

const KEYS: Array[String] = ["joy", "sadness", "anger", "fear", "trust"]
const TEMPERAMENTS := {"calm": 0.6, "normal": 1.0, "hot": 1.5, "sensitive": 1.3}

var values: Dictionary = {}
var baseline: Dictionary = {}
var temperament: String = "normal"

var drift_rate: float = 0.05
var trust_drift_rate: float = 0.005
var intensity_scale: float = 20.0
var neutral_threshold: float = 55.0


static func create(base: Dictionary, temperament_name: String = "normal") -> EmotionModel:
	var m := EmotionModel.new()
	m.temperament = temperament_name
	for k in KEYS:
		var v := float(base.get(k, 0.0))
		m.values[k] = v
		m.baseline[k] = v
	return m


static func temperament_factor(t: String) -> float:
	return float(TEMPERAMENTS.get(t, 1.0))


func get_value(k: String) -> float:
	return float(values.get(k, 0.0))


func set_value(k: String, v: float) -> void:
	values[k] = clampf(v, 0.0, 100.0)


func add(k: String, dv: float) -> void:
	set_value(k, get_value(k) + dv)


func mood() -> float:
	return clampf(50.0 + (get_value("joy") + get_value("trust") - get_value("sadness") - get_value("anger") - get_value("fear")) / 3.0, 0.0, 100.0)


## desirability -1..1, unexpectedness 0..1 (GDD 15.2). Returns the intensity used.
func appraise(desirability: float, caused_by_player: bool, unexpectedness: float) -> float:
	var intensity := intensity_scale * absf(desirability) * (1.0 + unexpectedness) * temperament_factor(temperament)
	if desirability > 0.0:
		add("joy", intensity)
		if caused_by_player:
			add("trust", intensity * 0.5)
	elif desirability < 0.0:
		if caused_by_player:
			add("anger", intensity)
			add("trust", -intensity * 0.5)
		else:
			add("sadness", intensity * 0.7)
			add("fear", intensity * 0.3 * unexpectedness)
	return intensity


## Applies `minutes` steps of e += (baseline - e) * rate. Trust uses its own slower rate and
## its own step count (trust_minutes, defaults to minutes).
func drift(minutes: int, trust_minutes: int = -1) -> void:
	if trust_minutes < 0:
		trust_minutes = minutes
	for k in KEYS:
		var rate := trust_drift_rate if k == "trust" else drift_rate
		var steps := trust_minutes if k == "trust" else minutes
		var b := float(baseline.get(k, 0.0))
		var e := get_value(k)
		values[k] = b + (e - b) * pow(1.0 - rate, steps)


## "neutral" when no emotion is above the threshold, otherwise the strongest one.
func dominant() -> String:
	var best := "neutral"
	var best_v := neutral_threshold
	for k in KEYS:
		var v := get_value(k)
		if v > best_v:
			best_v = v
			best = k
	return best


func to_dict() -> Dictionary:
	return {"values": values.duplicate(), "baseline": baseline.duplicate(), "temperament": temperament,
		"drift_rate": drift_rate, "trust_drift_rate": trust_drift_rate, "intensity_scale": intensity_scale,
		"neutral_threshold": neutral_threshold}


static func from_dict(d: Dictionary) -> EmotionModel:
	var m := EmotionModel.new()
	m.values = (d.get("values", {}) as Dictionary).duplicate()
	m.baseline = (d.get("baseline", {}) as Dictionary).duplicate()
	m.temperament = str(d.get("temperament", "normal"))
	m.drift_rate = float(d.get("drift_rate", m.drift_rate))
	m.trust_drift_rate = float(d.get("trust_drift_rate", m.trust_drift_rate))
	m.intensity_scale = float(d.get("intensity_scale", m.intensity_scale))
	m.neutral_threshold = float(d.get("neutral_threshold", m.neutral_threshold))
	return m
