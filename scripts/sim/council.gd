class_name Council
extends RefCounted
## Town council support formula and votes (GDD 13.2).


static func support(stance: float, trust: float, evidence_bonus: float, lobbying: float, vitality_term: float, bal: Dictionary) -> float:
	var c: Dictionary = bal["council"]
	return float(c["base"]) + stance + float(c["trust_weight"]) * (trust - 50.0) + evidence_bonus + lobbying + vitality_term


## Bonus one piece of evidence gives a member with `interest`.
static func evidence_bonus_one(interest: String, ev: Dictionary, relations: Dictionary, bal: Dictionary) -> float:
	var c: Dictionary = bal["council"]
	var warns: Array = ev.get("warnings", [])
	if warns.has("small_sample") or warns.has("biased_sample"):
		return float(c["evidence_bad"])
	var topic := str(ev.get("topic", ""))
	if topic == interest:
		return float(c["evidence_match"])
	var rel: Array = relations.get(topic, [])
	if rel.has(interest):
		return float(c["evidence_related"])
	return 0.0


static func evidence_bonus(interest: String, evidence: Array, relations: Dictionary, bal: Dictionary) -> float:
	var s := 0.0
	for ev: Dictionary in evidence:
		s += evidence_bonus_one(interest, ev, relations, bal)
	return s


static func final_vitality_term(vitality: float, bal: Dictionary) -> float:
	return (vitality - 50.0) * float(bal["council"]["final_vitality_weight"])


## members: Array of {id, interest}. stances: member -> stance. trusts: member -> trust.
## lobbied: member -> lobbying modifier. Returns {supports, yes, passed}.
static func vote(members: Array, stances: Dictionary, trusts: Dictionary, evidence: Array, lobbied: Dictionary,
		relations: Dictionary, vitality_term: float, bal: Dictionary) -> Dictionary:
	var supports := {}
	var yes := 0
	for m: Dictionary in members:
		var id := str(m["id"])
		var s := support(float(stances.get(id, 0.0)), float(trusts.get(id, 50.0)),
			evidence_bonus(str(m.get("interest", "")), evidence, relations, bal), float(lobbied.get(id, 0.0)), vitality_term, bal)
		supports[id] = s
		if s > 50.0:
			yes += 1
	return {"supports": supports, "yes": yes, "passed": yes >= int(bal["council"]["pass_votes"])}
