extends GutTest
## Rival AI, policy schedule, council support and votes, negotiation, planning.

var db: Dictionary
var bal: Dictionary
var tactics: Array


func before_all() -> void:
	db = DataDB.load_all()
	bal = db["balance"]
	tactics = db["tactics"]["tactics"]


func _ctx(threat: float, day: int = 10, last: Dictionary = {}, trust: float = 30.0) -> Dictionary:
	return {"threat": threat, "cash": 100000000, "day": day, "last_tactic_day": last, "last_any_day": -99,
		"owner_trust": trust, "blocked": []}


func test_rival_no_tactic_below_threshold() -> void:
	assert_eq(CompetitorAI.choose_tactic({"price_war": 1.0}, tactics, _ctx(0.4), bal), "")
	assert_eq(CompetitorAI.choose_tactic({"price_war": 1.0}, tactics, _ctx(0.6), bal), "price_war")


func test_rival_picks_highest_score() -> void:
	assert_eq(CompetitorAI.choose_tactic({"price_war": 0.8, "bogo": 1.2}, tactics, _ctx(1.0), bal), "bogo")


func test_rival_tactic_cooldown() -> void:
	var w := {"price_war": 1.0}
	assert_eq(CompetitorAI.choose_tactic(w, tactics, _ctx(1.0, 10, {"price_war": 8}), bal), "")
	assert_eq(CompetitorAI.choose_tactic(w, tactics, _ctx(1.0, 11, {"price_war": 8}), bal), "price_war")
	var c := _ctx(1.0, 10)
	c["last_any_day"] = 9
	assert_eq(CompetitorAI.choose_tactic(w, tactics, c, bal), "", "one tactic per rival every 3 days")


func test_trust_cuts_dirty_tactics_by_70_percent() -> void:
	var w := {"fake_review": 1.0, "price_war": 0.5}
	assert_eq(CompetitorAI.choose_tactic(w, tactics, _ctx(1.2, 10, {}, 30.0), bal), "fake_review")
	assert_eq(CompetitorAI.choose_tactic(w, tactics, _ctx(1.2, 10, {}, 65.0), bal), "price_war")


func test_affordability() -> void:
	assert_almost_eq(CompetitorAI.affordability(1000000, 500000), 0.5, 0.0001)
	assert_almost_eq(CompetitorAI.affordability(0, 500000), 0.0, 0.0001)


func test_rival_price_floor_and_cap() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 1
	var p := 10000
	for i in 40:
		p = CompetitorAI.adjust_price(p, 8000, 20000, 1, 5, r, bal)
	assert_gte(p, 9000, "never below cost + 15% (rounded)")
	for i in 80:
		p = CompetitorAI.adjust_price(p, 8000, 20000, 9, 5, r, bal)
	assert_lte(p, 28000)


func test_policies_announced_three_days_before() -> void:
	var r := RandomNumberGenerator.new()
	for seed_value in [1, 2, 3, 42]:
		r.seed = seed_value
		var sched := Policies.schedule(r, db["policies"], ["old_market", "school"], 28)
		assert_between(sched.size(), 5, 6)
		for e: Dictionary in sched:
			assert_eq(int(e["effective_day"]) - int(e["announce_day"]), 3)
			assert_gte(int(e["announce_day"]), 1)


func test_policies_every_week_has_one() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var sched := Policies.schedule(r, db["policies"], ["old_market"], 28)
	var weeks := {}
	for e: Dictionary in sched:
		weeks[(int(e["effective_day"]) - 1) / 7] = true
	assert_eq(weeks.size(), 4)


func test_policy_active_window() -> void:
	var e := {"id": "road_works", "announce_day": 4, "effective_day": 7, "end_day": 11}
	assert_false(Policies.is_active(e, 6))
	assert_true(Policies.is_active(e, 7))
	assert_true(Policies.is_active(e, 11))
	assert_false(Policies.is_active(e, 12))


func test_council_support_formula() -> void:
	# 50 + stance + 0.3 × (trust − 50) + evidence + lobbying
	assert_almost_eq(Council.support(10.0, 70.0, 15.0, 10.0, 0.0, bal), 50.0 + 10.0 + 6.0 + 15.0 + 10.0, 0.0001)


func test_evidence_bonus_match_related_bad() -> void:
	var rel: Dictionary = db["council"]["topic_relations"]
	var good := {"topic": "jobs", "n": 15, "warnings": []}
	assert_eq(Council.evidence_bonus_one("jobs", good, rel, bal), 15.0)
	assert_eq(Council.evidence_bonus_one("development", good, rel, bal), 5.0)
	assert_eq(Council.evidence_bonus_one("education", good, rel, bal), 0.0)
	var bad := {"topic": "jobs", "n": 6, "warnings": ["small_sample"]}
	assert_eq(Council.evidence_bonus_one("jobs", bad, rel, bal), -10.0)


func test_council_vote_needs_three_of_five() -> void:
	var members: Array = [{"id": "a", "interest": "jobs"}, {"id": "b", "interest": ""}, {"id": "c", "interest": ""},
		{"id": "d", "interest": ""}, {"id": "e", "interest": ""}]
	var trusts := {"a": 50.0, "b": 50.0, "c": 50.0, "d": 50.0, "e": 50.0}
	var res := Council.vote(members, {"a": 1, "b": 1, "c": 0, "d": 0, "e": 0}, trusts, [], {}, {}, 0.0, bal)
	assert_eq(int(res["yes"]), 2)
	assert_false(bool(res["passed"]))
	res = Council.vote(members, {"a": 1, "b": 1, "c": 1, "d": 0, "e": 0}, trusts, [], {}, {}, 0.0, bal)
	assert_true(bool(res["passed"]))


func test_bad_evidence_can_flip_a_vote() -> void:
	var members: Array = [{"id": "a", "interest": "jobs"}]
	var bad: Array = [{"topic": "jobs", "n": 5, "warnings": ["small_sample"]}]
	var res := Council.vote(members, {"a": 5}, {"a": 50.0}, bad, {}, {}, 0.0, bal)
	assert_lt(float(res["supports"]["a"]), 50.0)


func test_final_vitality_term() -> void:
	assert_almost_eq(Council.final_vitality_term(70.0, bal), 8.0, 0.0001)
	assert_almost_eq(Council.final_vitality_term(40.0, bal), -4.0, 0.0001)


func test_negotiation_limits() -> void:
	var clauses: Array = db["endings"]["negotiation_clauses"]
	var r := Negotiation.evaluate(30000000, ["keep_market", "fund_festival"], clauses, false, bal)
	assert_true(bool(r["accepted"]))
	assert_eq(int(r["price"]), 19000000)
	r = Negotiation.evaluate(30000000, ["keep_market", "local_hiring"], clauses, false, bal)
	assert_false(bool(r["accepted"]), "13M cut is over 12M")
	r = Negotiation.evaluate(30000000, ["keep_market", "local_hiring"], clauses, true, bal)
	assert_true(bool(r["accepted"]), "survey evidence raises the limit to 15M")
	r = Negotiation.evaluate(30000000, ["keep_name", "fund_festival", "local_hiring"], clauses, true, bal)
	assert_false(bool(r["accepted"]), "max 2 clauses")


func test_negotiation_evidence_needs_n20_opposing() -> void:
	assert_true(Negotiation.has_opposition_evidence([{"topic": "resort_opinion", "n": 24, "value": 0.6, "warnings": []}], 20))
	assert_false(Negotiation.has_opposition_evidence([{"topic": "resort_opinion", "n": 12, "value": 0.6, "warnings": []}], 20))
	assert_false(Negotiation.has_opposition_evidence([{"topic": "resort_opinion", "n": 24, "value": 0.4, "warnings": []}], 20))


func test_plan_accuracy() -> void:
	var acc := Planning.plan_accuracy({"revenue": 9000000, "customers": 500}, {"revenue": 10000000, "customers": 400})
	assert_almost_eq(acc, 100.0 - (10.0 + 25.0) / 2.0, 0.0001)
	assert_eq(Planning.plan_accuracy({"revenue": 1}, {"revenue": 100}), 1.0)
	assert_eq(Planning.plan_accuracy({"revenue": 500}, {"revenue": 100}), 0.0, "clamped at 0")


func test_plan_quality() -> void:
	assert_eq(Planning.plan_quality({"survey_target_n10": true, "competitor_observed": true}), 40)
	assert_eq(Planning.plan_quality({"survey_target_n10": true, "competitor_observed": true, "actions_match_segment": true,
		"cost_within_half_cash": true, "week_profit_positive": true}), 100)
	assert_between(Planning.review_comments(90.0, 80, {"profit": 1}, {}).size(), 2, 3)
