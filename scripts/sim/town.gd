class_name Town
extends RefCounted
## Town Vitality and small shop economics (GDD 10).


static func vitality(open_shops: int, jobs_index: float, tourist_index: float, community_trust: float, bal: Dictionary) -> float:
	var v: Dictionary = bal["vitality"]
	var shops_part := float(open_shops) / float(v["shop_norm"]) * 100.0
	return clampf(float(v["w_shops"]) * shops_part + float(v["w_jobs"]) * jobs_index
		+ float(v["w_tourist"]) * tourist_index + float(v["w_trust"]) * community_trust, 0.0, 100.0)


static func jobs_index(local_jobs: int, bal: Dictionary) -> float:
	return clampf(float(local_jobs) / float(bal["vitality"]["jobs_norm"]) * 100.0, 0.0, 100.0)


static func tourist_index(tourists_per_day: float, bal: Dictionary) -> float:
	return clampf(tourists_per_day / float(bal["vitality"]["tourist_norm"]) * 100.0, 0.0, 100.0)


static func shop_revenue(base_revenue: int, vitality_value: float, local_purchases: int, event_mult: float, bal: Dictionary) -> int:
	var s: Dictionary = bal["shops"]
	var f := float(s["revenue_base"]) + vitality_value / float(s["revenue_vitality_div"])
	return roundi(base_revenue * f * (1.0 + float(local_purchases) / maxf(1.0, base_revenue)) * event_mult)


## Updates one shop state for the evening: {cash, open, neg_days, revenue}. Returns true if it closed today.
static func update_shop(shop: Dictionary, revenue: int, fixed_cost: int, bal: Dictionary) -> bool:
	if not bool(shop["open"]):
		return false
	shop["revenue"] = revenue
	shop["cash"] = int(shop["cash"]) + revenue - fixed_cost
	if int(shop["cash"]) < 0:
		shop["neg_days"] = int(shop["neg_days"]) + 1
	else:
		shop["neg_days"] = 0
	if int(shop["neg_days"]) >= int(bal["shops"]["neg_days_close"]):
		shop["open"] = false
		return true
	return false
