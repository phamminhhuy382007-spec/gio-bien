extends GutTest
## Survey noise, confidence intervals, sample warnings; Town Vitality, shops, festival.

var bal: Dictionary


func before_all() -> void:
	bal = DataDB.load_all()["balance"]


func test_survey_noise_stays_within_15_percent() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 7
	for i in 200:
		var v := Research.noisy(r, 20000.0, 0.15)
		assert_between(v, 17000.0, 23000.0)


func test_confidence_interval_formula() -> void:
	var st := Research.stats([10.0, 12.0, 14.0, 16.0, 18.0])
	assert_almost_eq(float(st["mean"]), 14.0, 0.0001)
	var sd := sqrt(40.0 / 4.0)
	assert_almost_eq(float(st["sd"]), sd, 0.0001)
	assert_almost_eq(float(st["half_width"]), 1.96 * sd / sqrt(5.0), 0.0001)
	assert_almost_eq(Research.confidence_half_width(5000.0, 25), 1960.0, 0.001)


func test_small_sample_warning() -> void:
	var d: Array = ["a", "b", "a", "b", "c"]
	assert_has(Research.warnings(d, 10, 0.7), "small_sample")
	var big: Array = []
	for i in 12:
		big.append(["a", "b", "c"][i % 3])
	assert_eq(Research.warnings(big, 10, 0.7).size(), 0)


func test_biased_sample_warning_over_70_percent() -> void:
	var d: Array = []
	for i in 8:
		d.append("school")
	d.append("harbor")
	d.append("harbor")
	d.append("old_market")
	assert_has(Research.warnings(d, 10, 0.7), "biased_sample")  # 8/11 = 73%
	d.append("old_market")
	assert_does_not_have(Research.warnings(d, 10, 0.7), "biased_sample")  # 8/12 = 67%


func test_valid_evidence_rules() -> void:
	assert_true(Research.is_valid_evidence({"n": 12, "warnings": []}))
	assert_false(Research.is_valid_evidence({"n": 8, "warnings": ["small_sample"]}))
	assert_false(Research.is_valid_evidence({"n": 30, "warnings": ["biased_sample"]}))


func test_refuse_chance_by_mood() -> void:
	assert_almost_eq(Research.refuse_chance(50.0), 0.3, 0.0001)
	assert_almost_eq(Research.refuse_chance(10.0), 0.5, 0.0001)


func test_vitality_formula() -> void:
	var v: Dictionary = bal["vitality"]
	var expected := float(v["w_shops"]) * 10.0 / float(v["shop_norm"]) * 100.0 + float(v["w_jobs"]) * 40.0 \
		+ float(v["w_tourist"]) * 25.0 + float(v["w_trust"]) * 50.0
	assert_almost_eq(Town.vitality(10, 40.0, 25.0, 50.0, bal), expected, 0.0001)
	assert_almost_eq(Town.vitality(12, 100.0, 100.0, 100.0, bal), 100.0, 0.0001)


func test_tourist_and_jobs_index_clamped() -> void:
	assert_almost_eq(Town.tourist_index(100.0, bal), 50.0, 0.0001)
	assert_almost_eq(Town.tourist_index(500.0, bal), 100.0, 0.0001)
	assert_almost_eq(Town.jobs_index(1000, bal), 100.0, 0.0001)


func test_shop_revenue_formula() -> void:
	# baseRevenue × (0.6 + vitality/125) × (1 + local/base) × event
	assert_eq(Town.shop_revenue(400000, 50.0, 100000, 1.0, bal), roundi(400000 * 1.0 * 1.25))


func test_shop_closes_after_three_negative_days() -> void:
	var shop := {"cash": 0, "open": true, "neg_days": 0, "revenue": 0}
	assert_false(Town.update_shop(shop, 100, 200, bal))
	assert_false(Town.update_shop(shop, 100, 200, bal))
	assert_true(bool(shop["open"]))
	assert_true(Town.update_shop(shop, 100, 200, bal))
	assert_false(bool(shop["open"]))


func test_shop_negative_streak_resets() -> void:
	var shop := {"cash": 0, "open": true, "neg_days": 0, "revenue": 0}
	Town.update_shop(shop, 100, 200, bal)
	Town.update_shop(shop, 100, 200, bal)
	Town.update_shop(shop, 1000, 200, bal)  # back above zero
	assert_eq(int(shop["neg_days"]), 0)
	assert_false(Town.update_shop(shop, 100, 200, bal))


func test_festival_conditions() -> void:
	assert_true(Festival.can_happen(5, true, true, bal))
	assert_false(Festival.can_happen(4, true, true, bal), "needs 5 owners")
	assert_false(Festival.can_happen(5, false, true, bal), "needs budget")
	assert_false(Festival.can_happen(5, true, false, bal), "needs the council permit")
	assert_eq(Festival.agreeing_owners([59.0, 60.0, 75.0], 60.0), 2)


func test_festival_player_share() -> void:
	assert_eq(Festival.player_share(5, bal), 3000000 - 5 * 300000)
