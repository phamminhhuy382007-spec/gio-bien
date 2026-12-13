extends GutTest
## Mốc 3: decisions asked through the UI (state.pending, resolve_*), council presentation before 22:00,
## price test.

var db: Dictionary


func before_all() -> void:
	db = DataDB.load_all()


func _runner(seed_value: int) -> DayRunner:
	var r := DayRunner.new(db)
	r.new_state(seed_value)
	r.strategy = PlayerStrategy.new("default")
	return r


## Answers every pending question like the UI does in autoplay.
func _answer_all(r: DayRunner) -> void:
	var ps: PlayerStrategy = r.strategy
	var guard := 0
	while not r.state.pending.is_empty() and guard < 20:
		guard += 1
		var p: Dictionary = r.state.pending[0]
		var a: Variant = ps.auto_answer(r, p)
		match str(p["kind"]):
			"event":
				r.resolve_event(str(a))
			"tactic":
				r.resolve_tactic(str(a))
			"offer":
				r.resolve_offer(bool((a as Dictionary).get("accept", false)), (a as Dictionary).get("clauses", []))
			"quiz":
				r.resolve_quiz(int(a))
			"plan":
				r.resolve_plan(a)


func test_events_wait_for_the_player_and_apply_when_answered() -> void:
	var r := _runner(7)
	var asked := 0
	for i in 12:
		r.start_day()
		var evs := r.pending_of("event")
		if not evs.is_empty():
			asked += 1
			var ev := str(evs[0]["event"])
			assert_eq(str(r.state.today["event_choice"]), "", "not applied before the answer")
			var choice := str((r.strategy as PlayerStrategy).auto_answer(r, evs[0]))
			assert_true(r.resolve_event(choice))
			assert_eq(str(r.state.today["event_choice"]), choice, ev)
			assert_true(r.pending_of("event").is_empty())
		r.run_open_hours()
		r.end_day()
		_answer_all(r)
	assert_gt(asked, 0, "some event in 12 days")


func test_unanswered_event_counts_as_none_at_opening() -> void:
	var r := _runner(7)
	for i in 20:
		r.start_day()
		if not r.pending_of("event").is_empty():
			r.run_open_hours()
			assert_true(r.pending_of("event").is_empty())
			assert_eq(str(r.state.today["event_choice"]), "none")
			return
		r.run_open_hours()
		r.end_day()
		r.state.pending.clear()
	fail_test("no event in 20 days")


func test_quiz_and_plan_are_asked_after_the_day() -> void:
	var r := _runner(3)
	r.start_day()
	r.run_open_hours()
	r.end_day()
	assert_eq(r.pending_of("quiz").size(), 1)
	assert_eq(r.pending_of("plan").size(), 1, "first weekly plan on the evening of day 1")
	var q: Dictionary = r.pending_of("quiz")[0]["q"]
	var kp := r.state.knowledge_points
	assert_true(r.resolve_quiz(int(q["correct"])))
	assert_eq(r.state.knowledge_points, kp + 1)
	r.resolve_plan({"segments": ["worker"], "actions": [{"kind": "add_item", "item": "tra_dao"}], "targets": {"revenue": 1000000}})
	assert_eq(r.state.plans.size(), 1)
	assert_eq(int(r.state.plans[0]["start_day"]), 2, "the week starts the day after the plan evening")
	assert_has(r.state.menu, "tra_dao")
	# unanswered questions disappear at the next evening
	r.start_day()
	r.run_open_hours()
	r.end_day()
	r.start_day()
	r.run_open_hours()
	r.end_day()
	for p: Dictionary in r.state.pending:
		assert_eq(int(p["day"]), r.state.day - 1, "only last evening's questions remain")


func test_council_presented_before_night_does_not_run_twice() -> void:
	var r := _runner(11)
	while r.state.day < 7:
		r.run_day()
		_answer_all(r)
	r.start_day()
	_answer_all(r)
	r.run_open_hours()
	assert_true(r.is_council_day())
	var props := r.session_proposals(7)
	assert_gt(props.size(), 0)
	var res := r.cmd_council_present({"proposal": str(props[0]["id"]), "evidence": []})
	assert_false(res.is_empty())
	var n := r.state.council_results.size()
	assert_true(r.cmd_council_present({}).is_empty(), "only one presentation per session")
	r.end_day()
	assert_eq(r.state.council_results.size(), n, "no second vote at 22:00")


func test_whole_game_through_the_player_path_reaches_an_ending() -> void:
	var r := _runner(42)
	var guard := 0
	while not r.is_over() and guard < 40:
		guard += 1
		r.start_day()
		_answer_all(r)
		if not r.state.sold:
			r.run_open_hours()
		var ps: PlayerStrategy = r.strategy
		if r.is_council_day() and r.state.day < 28:
			r.cmd_council_present(ps.auto.on_council(r, r.state.day, r.session_proposals(r.state.day)))
		if r.state.day == 28:
			r.cmd_final_present(ps.auto.on_final_vote(r))
		r.end_day()
		_answer_all(r)
	assert_true(r.is_over())
	assert_ne(r.state.ending, "")
	assert_eq(r.state.plans.size(), 4, "plans on days 1, 7, 14, 21")
	assert_gt(r.state.quiz_log.size(), 20)


func test_pending_questions_survive_save_and_load() -> void:
	var r := _runner(3)
	r.run_day()
	assert_false(r.state.pending.is_empty())
	var copy := GameState.from_json(GameState.to_json(r.state))
	assert_eq(copy.pending.size(), r.state.pending.size())
	assert_eq(str(copy.pending[0]["kind"]), str(r.state.pending[0]["kind"]))


func test_price_test_compares_two_prices() -> void:
	var r := _runner(5)
	r.strategy = PlayerStrategy.new()  # no automatic morning (it would reset prices)
	r.run_day()
	_answer_all(r)
	assert_true(r.cmd_ab_test("ca_phe_sua").is_empty(), "one price only")
	r.cmd_set_price("ca_phe_sua", 25000)
	r.run_day()
	_answer_all(r)
	var rec := r.cmd_ab_test("ca_phe_sua")
	assert_false(rec.is_empty())
	assert_eq(int(rec["a"]["price"]), 20000)
	assert_eq(int(rec["b"]["price"]), 25000)
	assert_has(r.state.concepts, "C09")
