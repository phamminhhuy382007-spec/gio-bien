class_name Planning
extends RefCounted
## Weekly plan scoring (GDD 11).


## targets/actuals: Dictionary metric -> number. Metrics with target 0 are skipped.
static func plan_accuracy(actuals: Dictionary, targets: Dictionary) -> float:
	var errs: Array[float] = []
	for k: String in targets.keys():
		var t := float(targets[k])
		if absf(t) < 0.0001:
			continue
		var a := float(actuals.get(k, 0.0))
		errs.append(absf(a - t) / absf(t) * 100.0)
	if errs.is_empty():
		return 0.0
	var mean := 0.0
	for e in errs:
		mean += e
	mean /= errs.size()
	return clampf(100.0 - mean, 0.0, 100.0)


## flags: survey_target_n10, competitor_observed, actions_match_segment, cost_within_half_cash, week_profit_positive
static func plan_quality(flags: Dictionary) -> int:
	var q := 0
	for k: String in ["survey_target_n10", "competitor_observed", "actions_match_segment", "cost_within_half_cash", "week_profit_positive"]:
		if bool(flags.get(k, false)):
			q += 20
	return q


## 2–3 rule-based comments as translation keys with values.
static func review_comments(accuracy: float, quality: int, actuals: Dictionary, targets: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if accuracy >= 80.0:
		out.append({"key": "REVIEW_ACCURATE", "value": accuracy})
	elif accuracy >= 50.0:
		out.append({"key": "REVIEW_SOMEWHAT", "value": accuracy})
	else:
		out.append({"key": "REVIEW_OFF", "value": accuracy})
	if float(actuals.get("profit", 0.0)) < 0.0:
		out.append({"key": "REVIEW_LOSS", "value": actuals.get("profit", 0)})
	if quality < 60:
		out.append({"key": "REVIEW_LOW_QUALITY", "value": quality})
	elif out.size() < 3:
		out.append({"key": "REVIEW_GOOD_QUALITY", "value": quality})
	return out
