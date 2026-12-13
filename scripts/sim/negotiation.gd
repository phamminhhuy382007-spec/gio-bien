class_name Negotiation
extends RefCounted
## Hai Long offer negotiation (GDD 9.6).


## clauses_data: Array of {id, cut}. chosen: Array of clause ids (max 2).
## Returns {accepted, price, total_cut, reason}.
static func evaluate(offer_price: int, chosen: Array, clauses_data: Array, has_evidence: bool, bal: Dictionary) -> Dictionary:
	var n: Dictionary = bal["negotiation"]
	if chosen.size() > int(n["max_clauses"]):
		return {"accepted": false, "price": offer_price, "total_cut": 0, "reason": "too_many_clauses"}
	var cut := 0
	for c: Dictionary in clauses_data:
		if chosen.has(c["id"]):
			cut += int(c["cut"])
	var limit := int(n["limit_with_evidence"]) if has_evidence else int(n["limit"])
	if cut > limit:
		return {"accepted": false, "price": offer_price, "total_cut": cut, "reason": "cut_over_limit"}
	return {"accepted": true, "price": offer_price - cut, "total_cut": cut, "reason": ""}


## Evidence qualifies when a survey with n >= 20 shows most residents oppose the resort.
static func has_opposition_evidence(evidence: Array, min_n: int) -> bool:
	for ev: Dictionary in evidence:
		if str(ev.get("topic", "")) == "resort_opinion" and int(ev.get("n", 0)) >= min_n and float(ev.get("value", 0.0)) > 0.5 \
				and Research.is_valid_evidence(ev):
			return true
	return false
