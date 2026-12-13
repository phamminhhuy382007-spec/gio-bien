class_name CompetitorAI
extends RefCounted
## Rival tactic choice and daily pricing (GDD 12.2).


static func tactic_score(weight: float, threat: float, affordability: float) -> float:
	return weight * threat * affordability


static func affordability(cash: int, cost: int) -> float:
	if cost <= 0:
		return 1.0
	return clampf(float(cash) / float(cost * 4), 0.0, 1.0)


static func threat_level(player_share: float, bal: Dictionary) -> float:
	var c: Dictionary = bal["competitor"]
	return clampf(player_share * float(c["threat_scale"]), 0.0, float(c["threat_max"]))


## ctx: {threat, cash, day, last_tactic_day: Dictionary tactic->day, last_any_day, owner_trust, blocked: Array of tactic ids}
## Returns the tactic id or "" when none scores above the threshold.
static func choose_tactic(weights: Dictionary, tactics: Array, ctx: Dictionary, bal: Dictionary) -> String:
	var c: Dictionary = bal["competitor"]
	var best := ""
	var best_score := float(c["tactic_threshold"])
	var last: Dictionary = ctx.get("last_tactic_day", {})
	var blocked: Array = ctx.get("blocked", [])
	var day := int(ctx["day"])
	# One tactic per rival at most every `cooldown` days (and each tactic has the same cooldown).
	if day - int(ctx.get("last_any_day", -99)) < int(c["cooldown"]):
		return ""
	for t: Dictionary in tactics:
		var id := str(t["id"])
		if blocked.has(id):
			continue
		if last.has(id) and day - int(last[id]) < int(c["cooldown"]):
			continue
		var w := float(weights.get(id, 0.0))
		if bool(t["dirty"]) and float(ctx.get("owner_trust", 0.0)) >= float(c["dirty_trust"]):
			w *= float(c["dirty_mult"])
		var s := tactic_score(w, float(ctx["threat"]), affordability(int(ctx["cash"]), int(t["cost"])))
		if s > best_score:
			best_score = s
			best = id
	return best


## Daily price change: losing customers -> cut 3–5% (floor cost + 15%), gaining -> raise 2–3% (cap).
static func adjust_price(price: int, unit_cost: int, ref_price: int, customers_today: int, customers_yesterday: int,
		r: RandomNumberGenerator, bal: Dictionary) -> int:
	var c: Dictionary = bal["competitor"]
	var p := float(price)
	if customers_today < customers_yesterday:
		p *= 1.0 - r.randf_range(float(c["price_down_min"]), float(c["price_down_max"]))
	elif customers_today > customers_yesterday:
		p *= 1.0 + r.randf_range(float(c["price_up_min"]), float(c["price_up_max"]))
	var floor_p := unit_cost * (1.0 + float(c["price_floor_markup"]))
	var cap := ref_price * float(c["price_cap_mult"])
	p = clampf(p, floor_p, cap)
	return roundi(p / 1000.0) * 1000
