class_name Research
extends RefCounted
## Market research tools and the research notebook statistics (GDD 8).


static func refuse_chance(mood: float, base: float = 0.3) -> float:
	return clampf(base + (50.0 - mood) / 200.0, 0.0, 1.0)


## Value observed by a survey: true value with ±noise uniform error.
static func noisy(r: RandomNumberGenerator, true_value: float, noise: float) -> float:
	return true_value * (1.0 + r.randf_range(-noise, noise))


static func traffic_count(r: RandomNumberGenerator, true_count: float) -> int:
	return SimRng.poisson(r, true_count)


static func report_value(r: RandomNumberGenerator, true_value: float, noise: float) -> float:
	return true_value * (1.0 + r.randf_range(-noise, noise))


## {n, mean, sd, ci_low, ci_high, half_width}
static func stats(values: Array) -> Dictionary:
	var n := values.size()
	if n == 0:
		return {"n": 0, "mean": 0.0, "sd": 0.0, "half_width": 0.0, "ci_low": 0.0, "ci_high": 0.0}
	var mean := 0.0
	for v: float in values:
		mean += v
	mean /= n
	var ss := 0.0
	for v: float in values:
		ss += (v - mean) * (v - mean)
	var sd := sqrt(ss / (n - 1)) if n > 1 else 0.0
	var hw := confidence_half_width(sd, n)
	return {"n": n, "mean": mean, "sd": sd, "half_width": hw, "ci_low": mean - hw, "ci_high": mean + hw}


static func confidence_half_width(sd: float, n: int) -> float:
	if n <= 0:
		return 0.0
	return 1.96 * sd / sqrt(float(n))


## districts: Array of district ids, one per respondent. Returns warnings list.
static func warnings(districts: Array, small_n: int = 10, bias_share: float = 0.7) -> Array[String]:
	var w: Array[String] = []
	var n := districts.size()
	if n < small_n:
		w.append("small_sample")
	if n > 0:
		var counts := {}
		for d: String in districts:
			counts[d] = int(counts.get(d, 0)) + 1
		for d: String in counts.keys():
			if float(counts[d]) / n > bias_share:
				w.append("biased_sample")
				break
	return w


## Evidence usable in council: n >= 10 and no bias warning.
static func is_valid_evidence(ev: Dictionary) -> bool:
	var warns: Array = ev.get("warnings", [])
	return int(ev.get("n", 0)) >= 10 and not warns.has("biased_sample") and not warns.has("small_sample")
