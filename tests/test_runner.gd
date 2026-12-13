extends GutTest
## Whole-simulation tests: data, determinism, cash ledger, save/load, rules inside the day loop.

var db: Dictionary


func before_all() -> void:
	db = DataDB.load_all()


func _runner(seed_value: int, kind: String = "default") -> DayRunner:
	var r := DayRunner.new(db)
	r.new_state(seed_value)
	r.strategy = SimStrategy.new(kind)
	return r


func _run(r: DayRunner, days: int) -> void:
	for i in days:
		if r.is_over():
			return
		r.run_day()


func test_data_files_valid() -> void:
	assert_eq(DataDB.validate(db).size(), 0, str(DataDB.validate(db)))
	assert_eq((db["segments"]["segments"] as Array).size(), 5)
	assert_eq((db["products"]["products"] as Array).size(), 10)
	assert_eq((db["shops"]["shops"] as Array).size(), 9)
	assert_eq((db["concepts"]["concepts"] as Array).size(), 22)


func test_validate_reports_missing_field() -> void:
	var bad := db.duplicate(true)
	(bad["products"]["products"][0] as Dictionary).erase("cost")
	var errs := DataDB.validate(bad)
	assert_eq(errs.size(), 1)
	assert_string_contains(errs[0], "cost")


func test_day_lists_are_ints() -> void:
	assert_true((db["balance"]["time"]["council_days"] as Array).has(7))
	assert_true((db["balance"]["time"]["festival_days"] as Array).has(24))


func test_start_state_matches_gdd() -> void:
	var s := _runner(1).state
	assert_eq(s.cash, 6000000)
	assert_eq(s.debt, 20000000)
	assert_almost_eq(s.quality, 0.4, 0.0001)
	assert_eq(float(s.reputation["student"]), 35.0)
	assert_eq(float(s.reputation["family"]), 45.0)
	assert_eq(s.staff.size(), 1)
	assert_eq(s.menu, ["ca_phe_sua", "ca_phe_den", "banh_mi"])


func test_same_seed_same_result() -> void:
	var a := _runner(42)
	var b := _runner(42)
	_run(a, 9)
	_run(b, 9)
	assert_eq(GameState.to_json(a.state), GameState.to_json(b.state))


func test_different_seed_different_result() -> void:
	var a := _runner(1)
	var b := _runner(2)
	_run(a, 3)
	_run(b, 3)
	assert_ne(a.state.cash, b.state.cash)


func test_cash_end_equals_start_plus_in_minus_out() -> void:
	var r := _runner(7)
	for i in 10:
		var sm := r.run_day()
		var expected := int(sm["cash_start"]) + int(sm["revenue"]) + int(sm["income"]) - int(sm["expenses"]) - int(sm["repay"])
		assert_eq(int(sm["cash"]), expected, "day %d" % sm["day"])


func test_save_load_round_trip_is_identical() -> void:
	var a := _runner(11)
	_run(a, 8)
	var text := GameState.to_json(a.state)
	var loaded := GameState.from_json(text)
	assert_eq(GameState.to_json(loaded), text)
	# continuing both gives the same future
	var b := DayRunner.new(db)
	b.state = loaded
	b.strategy = SimStrategy.new("default")
	_run(a, 4)
	_run(b, 4)
	assert_eq(GameState.to_json(b.state), GameState.to_json(a.state))


func test_debt_interest_applied_each_day() -> void:
	var r := _runner(3, "idle")
	r.run_day()
	assert_eq(r.state.debt, 20020000)


func test_no_rival_tactics_in_act_1() -> void:
	var r := _runner(5)
	_run(r, 7)
	assert_eq(r.state.tactic_log.size(), 0)


func test_valid_response_raises_ethics() -> void:
	var r := _runner(5)
	var before := r.state.ethics_score
	r.respond_tactic("song", "price_war", "differentiate")
	assert_eq(r.state.ethics_score, before + 5)
	r.respond_tactic("song", "price_war", "public_test")  # not a valid answer to a price war
	assert_eq(r.state.ethics_score, before + 5)


func test_unethical_action_lowers_ethics() -> void:
	var r := _runner(5)
	var res := r.cmd_unethical("song", "spread_rumor")
	if bool(res["caught"]):
		assert_eq(r.state.ethics_score, 10)
	else:
		assert_eq(r.state.ethics_score, 20)


func test_survey_one_district_is_flagged_biased() -> void:
	var r := _runner(9)
	var ev := r.cmd_survey("school", 12, "education")
	assert_has(ev["warnings"], "biased_sample")
	r.cmd_survey("residential", 6, "education")
	r.cmd_survey("old_market", 6, "education")
	var pooled := r.cmd_pool_evidence("education")
	assert_does_not_have(pooled["warnings"], "biased_sample")


func test_policy_effect_starts_on_effective_day() -> void:
	var r := _runner(2)
	var p: Dictionary = r.state.policies[0]
	var announced_logged := false
	while r.state.day <= int(p["effective_day"]):
		r.run_day()
		for e: Dictionary in r.state.log:
			if str(e["type"]) == "policy_announced" and str(e["payload"]["id"]) == str(p["id"]):
				assert_eq(int(e["day"]), int(p["effective_day"]) - 3)
				announced_logged = true
	assert_true(announced_logged)


func test_council_sessions_run_on_sundays() -> void:
	var r := _runner(4)
	_run(r, 7)
	assert_eq(r.state.council_results.size(), 1)
	assert_eq(int(r.state.council_results[0]["day"]), 7)


func test_full_game_ends_on_day_28() -> void:
	var r := _runner(1, "default")
	_run(r, 40)
	assert_true(r.is_over())
	assert_has(["E1", "E2", "E3", "E4", "E5"], r.state.ending)
	if not r.state.bankrupt:
		assert_eq(r.state.day, 28)


func test_save_file_round_trip() -> void:
	var r := _runner(21)
	_run(r, 2)
	var path := "user://test_save_round_trip.json"
	assert_true(SaveSystem.save_state(r.state, path))
	var loaded := SaveSystem.load_state(path)
	assert_not_null(loaded)
	assert_eq(GameState.to_json(loaded), GameState.to_json(r.state))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
