class_name Policies
extends RefCounted
## Policy schedule: announced `notice_days` before taking effect (GDD 13.1).
## Scheduled entry: {id, announce_day, effective_day, end_day, district}


## Picks 5–6 policies so each week has at least one taking effect.
static func schedule(r: RandomNumberGenerator, data: Dictionary, districts: Array, days: int) -> Array[Dictionary]:
	var notice := int(data["notice_days"])
	var pool: Array = []
	for p: Dictionary in data["policies"]:
		pool.append(p)
	# deterministic shuffle
	for i in range(pool.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var tmp: Variant = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	var count := r.randi_range(int(data["per_game_min"]), int(data["per_game_max"]))
	var out: Array[Dictionary] = []
	var weeks := ceili(days / 7.0)
	for k in count:
		var p: Dictionary = pool[k]
		var week := k % weeks
		var first := maxi(week * 7 + 1, notice + 1)
		var last := mini(week * 7 + 7, days - 1)
		var eff := r.randi_range(first, maxi(first, last))
		var dur := int(p.get("duration", 0))
		var entry := {
			"id": str(p["id"]),
			"announce_day": eff - notice,
			"effective_day": eff,
			"end_day": (eff + dur - 1) if dur > 0 else 999,
			"district": "",
		}
		if str(p["id"]) == "road_works":
			entry["district"] = str(districts[r.randi_range(0, districts.size() - 1)])
		out.append(entry)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["effective_day"]) < int(b["effective_day"]))
	return out


static func is_active(entry: Dictionary, day: int) -> bool:
	return day >= int(entry["effective_day"]) and day <= int(entry["end_day"])


static func is_announced(entry: Dictionary, day: int) -> bool:
	return day >= int(entry["announce_day"])


static func active_ids(scheduled: Array, day: int) -> Array[String]:
	var out: Array[String] = []
	for e: Dictionary in scheduled:
		if is_active(e, day):
			out.append(str(e["id"]))
	return out


static func find_active(scheduled: Array, id: String, day: int) -> Dictionary:
	for e: Dictionary in scheduled:
		if str(e["id"]) == id and is_active(e, day):
			return e
	return {}
