class_name RandomEvents
extends RefCounted
## Daily incident roll (GDD 14): from day 3, 25%/day, no repeat within 7 days, never on council days.


## last_seen: event id -> last day it happened.
static func roll(r: RandomNumberGenerator, events: Array, day: int, last_seen: Dictionary, bal: Dictionary) -> String:
	var e: Dictionary = bal["events"]
	var council_days: Array = bal["time"]["council_days"]
	if day < int(e["start_day"]) or council_days.has(day) or day == int(bal["time"]["final_day"]):
		return ""
	if r.randf() >= float(e["chance"]):
		return ""
	var pool: Array = []
	for ev: Dictionary in events:
		var id := str(ev["id"])
		if last_seen.has(id) and day - int(last_seen[id]) < int(e["no_repeat_days"]):
			continue
		pool.append(id)
	if pool.is_empty():
		return ""
	return str(pool[r.randi_range(0, pool.size() - 1)])
