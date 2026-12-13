extends GutTest
## Emotion model, endings table 2.7, scoring, quiz.

var bal: Dictionary


func before_all() -> void:
	bal = DataDB.load_all()["balance"]


func _m(t: String = "normal") -> EmotionModel:
	return EmotionModel.create({"joy": 30, "sadness": 10, "anger": 10, "fear": 10, "trust": 40}, t)


func test_mood_formula() -> void:
	var m := _m()
	assert_almost_eq(m.mood(), 50.0 + (30.0 + 40.0 - 10.0 - 10.0 - 10.0) / 3.0, 0.0001)


func test_appraisal_positive_caused_by_player() -> void:
	var m := _m()
	var i := m.appraise(0.6, true, 0.2)
	assert_almost_eq(i, 20.0 * 0.6 * 1.2, 0.0001)
	assert_almost_eq(m.get_value("joy"), 30.0 + i, 0.0001)
	assert_almost_eq(m.get_value("trust"), 40.0 + i * 0.5, 0.0001)


func test_appraisal_negative_caused_by_player() -> void:
	var m := _m()
	var i := m.appraise(-0.8, true, 0.3)
	assert_almost_eq(m.get_value("anger"), 10.0 + i, 0.0001)
	assert_almost_eq(m.get_value("trust"), 40.0 - i * 0.5, 0.0001)


func test_appraisal_negative_not_caused() -> void:
	var m := _m()
	var i := m.appraise(-0.6, false, 0.5)
	assert_almost_eq(m.get_value("sadness"), 10.0 + i * 0.7, 0.0001)
	assert_almost_eq(m.get_value("fear"), 10.0 + i * 0.3 * 0.5, 0.0001)
	assert_almost_eq(m.get_value("trust"), 40.0, 0.0001)


func test_temperament_scales_intensity() -> void:
	assert_almost_eq(_m("hot").appraise(0.5, true, 0.0), 15.0, 0.0001)
	assert_almost_eq(_m("calm").appraise(0.5, true, 0.0), 6.0, 0.0001)
	assert_almost_eq(_m("sensitive").appraise(0.5, true, 0.0), 13.0, 0.0001)


func test_emotions_clamped_0_100() -> void:
	var m := _m("hot")
	for i in 10:
		m.appraise(1.0, true, 1.0)
	assert_eq(m.get_value("joy"), 100.0)


func test_drift_toward_baseline_trust_slower() -> void:
	var m := _m()
	m.set_value("joy", 80.0)
	m.set_value("trust", 80.0)
	m.drift(1)
	assert_almost_eq(m.get_value("joy"), 80.0 + (30.0 - 80.0) * 0.05, 0.0001)
	assert_almost_eq(m.get_value("trust"), 80.0 + (40.0 - 80.0) * 0.005, 0.0001)
	m.drift(600)
	assert_almost_eq(m.get_value("joy"), 30.0, 0.01)
	assert_gt(m.get_value("trust"), 41.0)


func test_dominant_neutral_below_threshold() -> void:
	var m := _m()
	assert_eq(m.dominant(), "neutral")
	m.set_value("anger", 70.0)
	assert_eq(m.dominant(), "anger")


func test_emotion_round_trip() -> void:
	var m := _m("sensitive")
	m.appraise(-0.4, false, 0.6)
	var m2 := EmotionModel.from_dict(m.to_dict())
	assert_eq(m2.to_dict(), m.to_dict())


func _end(bankrupt: bool, sold: bool, debt: String, v: float, resort: String) -> String:
	return Endings.determine({"bankrupt": bankrupt, "sold": sold, "debt_status": debt, "vitality": v, "resort": resort}, bal)


func test_endings_table() -> void:
	assert_eq(_end(true, false, "paid", 80.0, "rejected"), "E5", "bankrupt first")
	assert_eq(_end(false, false, "failed", 80.0, "rejected"), "E5", "debt not settled")
	assert_eq(_end(false, true, "paid", 80.0, "rejected"), "E4", "sold")
	assert_eq(_end(false, false, "paid", 65.0, "rejected"), "E1")
	assert_eq(_end(false, false, "restructured", 70.0, "amended"), "E1")
	assert_eq(_end(false, false, "paid", 64.9, "amended"), "E2")
	assert_eq(_end(false, false, "paid", 50.0, "amended"), "E2")
	assert_eq(_end(false, false, "paid", 64.0, "rejected"), "E3", "rejected but below 65")
	assert_eq(_end(false, false, "paid", 49.0, "amended"), "E3")
	assert_eq(_end(false, false, "paid", 90.0, "as_is"), "E3")


func test_score_and_rank() -> void:
	var s := Scoring.score(5000000, 60.0, 10, 80.0, 50, bal)
	assert_almost_eq(s, 50.0 + 60.0 + 50.0 + 40.0 + 50.0, 0.0001)
	assert_eq(Scoring.rank(s, bal), "S")
	assert_eq(Scoring.rank(170.0, bal), "A")
	assert_eq(Scoring.rank(110.0, bal), "B")
	assert_eq(Scoring.rank(109.0, bal), "C")


func test_quiz_has_exactly_one_correct_answer() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 3
	var ctx := {"revenue": 1800000, "costs": 1300000, "fixed_costs": 350000, "price": 20000, "unit_cost": 8000,
		"debt": 20000000, "rate": 0.008, "days": 7, "n": 25, "sd": 5000.0, "shop_weight": 0.35, "shop_norm": 12.0}
	for t: String in QuizGen.TEMPLATES:
		for i in 5:
			var q := QuizGen.generate(r, ctx, t)
			var choices: Array = q["choices"]
			assert_eq(choices.size(), 4, t)
			var uniq := {}
			for c: float in choices:
				uniq[c] = true
			assert_eq(uniq.size(), 4, t + ": choices are distinct")
			assert_between(int(q["correct"]), 0, 3, t)


func test_quiz_correct_values() -> void:
	var r := RandomNumberGenerator.new()
	var ctx := {"revenue": 1800000, "costs": 1300000, "price": 20000, "unit_cost": 8000, "fixed_costs": 350000}
	var q := QuizGen.generate(r, ctx, "profit")
	assert_eq(float(q["choices"][q["correct"]]), 500000.0)
	q = QuizGen.generate(r, ctx, "tax")
	assert_eq(float(q["choices"][q["correct"]]), 81000.0)
	q = QuizGen.generate(r, ctx, "breakeven")
	assert_eq(float(q["choices"][q["correct"]]), 30.0)
