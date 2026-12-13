class_name SimRng
extends RefCounted
## Seeded RNG with one independent stream per system, derived from the root seed,
## so the order of calls in one system never shifts results in another.

var root_seed: int = 0
var _streams: Dictionary = {}  # name -> RandomNumberGenerator


func _init(seed_value: int = 0) -> void:
	root_seed = seed_value


func stream(stream_name: String) -> RandomNumberGenerator:
	if not _streams.has(stream_name):
		var r := RandomNumberGenerator.new()
		r.seed = _derive_seed(root_seed, stream_name)
		_streams[stream_name] = r
	return _streams[stream_name]


static func _derive_seed(seed_value: int, stream_name: String) -> int:
	return hash("%d|%s" % [seed_value, stream_name]) * 2654435761 + seed_value


func to_dict() -> Dictionary:
	var streams := {}
	for k: String in _streams.keys():
		var r: RandomNumberGenerator = _streams[k]
		streams[k] = {"seed": r.seed, "state": r.state}
	return {"root_seed": root_seed, "streams": streams}


static func from_dict(d: Dictionary) -> SimRng:
	var out := SimRng.new(int(d.get("root_seed", 0)))
	var streams: Dictionary = d.get("streams", {})
	for k: String in streams.keys():
		var s: Dictionary = streams[k]
		var r := RandomNumberGenerator.new()
		r.seed = int(s["seed"])
		r.state = int(s["state"])
		out._streams[k] = r
	return out


# ---------- distributions ----------

static func poisson(r: RandomNumberGenerator, lam: float) -> int:
	if lam <= 0.0:
		return 0
	if lam > 30.0:
		return maxi(0, roundi(r.randfn(lam, sqrt(lam))))
	var l := exp(-lam)
	var k := 0
	var p := 1.0
	while true:
		p *= r.randf()
		if p <= l:
			break
		k += 1
	return k


static func binomial(r: RandomNumberGenerator, n: int, p: float) -> int:
	if n <= 0 or p <= 0.0:
		return 0
	if p >= 1.0:
		return n
	if n < 40:
		var c := 0
		for i in n:
			if r.randf() < p:
				c += 1
		return c
	var mean := n * p
	var sd := sqrt(n * p * (1.0 - p))
	return clampi(roundi(r.randfn(mean, sd)), 0, n)


## Splits n among categories with probabilities probs (sum ≈ 1) by sequential binomials.
static func multinomial(r: RandomNumberGenerator, n: int, probs: Array) -> Array[int]:
	var out: Array[int] = []
	var remaining := n
	var rest := 1.0
	for i in probs.size():
		var p: float = probs[i]
		if i == probs.size() - 1:
			out.append(remaining)
			break
		var q := 0.0 if rest <= 0.0 else clampf(p / rest, 0.0, 1.0)
		var k := binomial(r, remaining, q)
		out.append(k)
		remaining -= k
		rest -= p
	return out


static func weighted_index(r: RandomNumberGenerator, weights: Array) -> int:
	var total := 0.0
	for w: float in weights:
		total += w
	if total <= 0.0:
		return -1
	var x := r.randf() * total
	for i in weights.size():
		x -= float(weights[i])
		if x <= 0.0:
			return i
	return weights.size() - 1
