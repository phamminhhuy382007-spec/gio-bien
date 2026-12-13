class_name Scoring
extends RefCounted
## Final score and rank (GDD 3).


static func score(cumulative_profit: int, vitality: float, knowledge_points: int, avg_plan_accuracy: float, ethics_score: int, bal: Dictionary) -> float:
	var s: Dictionary = bal["score"]
	return float(cumulative_profit) / float(s["profit_div"]) + vitality + knowledge_points * float(s["knowledge_mult"]) \
		+ avg_plan_accuracy * float(s["plan_mult"]) + ethics_score


static func rank(value: float, bal: Dictionary) -> String:
	var s: Dictionary = bal["score"]
	if value >= float(s["rank_s"]):
		return "S"
	if value >= float(s["rank_a"]):
		return "A"
	if value >= float(s["rank_b"]):
		return "B"
	return "C"
