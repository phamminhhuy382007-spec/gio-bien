extends GutTest
## Story content (GDD 2, 15.5, Mốc 4): letters, scenes, endings, epilogue and dialogue.

var db: Dictionary


func before_all() -> void:
	db = DataDB.load_all()


func _game(seed_value: int = 7) -> DayRunner:
	var r := DayRunner.new(db)
	r.state = r.new_state(seed_value)
	r.strategy = SimStrategy.new("default")
	return r


func test_letters_have_both_languages_and_length() -> void:
	var L: Dictionary = db["letters"]
	assert_eq((L["letters"] as Array).size(), 7)
	for l: Dictionary in L["letters"]:
		for lang: String in ["vi", "en"]:
			var n := str(l["body"][lang]).split(" ", false).size()
			assert_between(n, 120, 210, "letter %d %s has %d words" % [int(l["id"]), lang, n])
	for e: String in ["E1", "E2", "E3", "E4", "E5"]:
		assert_true(str(L["letter8"][e]["vi"]).length() > 300, "letter 8 %s" % e)
		assert_true(str(L["letter8"][e]["en"]).length() > 300, "letter 8 %s en" % e)


func test_every_ending_shows_its_scene_letter_and_epilogue() -> void:
	for e: String in ["E1", "E2", "E3", "E4", "E5"]:
		var r := _game()
		r.debug_force_ending(e)
		var s := r.state
		assert_eq(s.ending, e)
		assert_true(s.letters.has(8), "letter 8 unlocked for %s" % e)
		var panels := Story.ending_panels(db, s)
		assert_gt(panels.size(), 1, "%s has scene panels" % e)
		var L := Story.letter(db, s, 8)
		assert_eq(str(L["body"]), Story.fill(Locale.pick(db["letters"]["letter8"][e]), s))
		var ep := Story.epilogue(db, s)
		assert_eq(ep.size(), 4, "%s epilogue: ethics + Hạnh + Tuấn + chú Năm" % e)


func test_debug_endings_follow_the_rules() -> void:
	var r := _game()
	r.debug_force_ending("E4")
	assert_true(r.state.sold)
	assert_eq(r.state.debt, 0)


func test_scenes_come_in_story_order() -> void:
	var r := _game()
	var s := r.state
	assert_eq(Story.due_scene(s), "opening")
	Story.mark_seen(s, "opening")
	assert_eq(Story.due_scene(s), "")
	s.day = 8
	assert_eq(Story.due_scene(s), "act2")
	Story.mark_seen(s, "act2")
	s.day = 15
	assert_eq(Story.due_scene(s), "act3")
	s.pending.append({"kind": "offer", "offer": 0, "price": 30000000, "day": 15})
	Story.mark_seen(s, "act3")
	assert_eq(Story.due_scene(s), "offer_0")


func test_dialogue_covers_every_combination() -> void:
	var D: Dictionary = db["dialogue"]
	for emo: String in Story.EMOTIONS:
		assert_gte((D["openers"][emo] as Array).size(), 2, "openers " + emo)
	for t: String in D["bodies"].keys():
		for ctx: String in Story.CONTEXTS:
			var lines: Array = D["bodies"][t].get(ctx, [])
			assert_gte(lines.size(), 2, "%s/%s" % [t, ctx])
			for l: Dictionary in lines:
				assert_true(str(l["vi"]) != "" and str(l["en"]) != "")
	for npc: String in D["named"].keys():
		for act in range(1, 5):
			assert_gte((D["named"][npc][str(act)] as Array).size(), 2, "%s act %d" % [npc, act])


func test_npc_line_fills_placeholders() -> void:
	var r := _game()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for npc: Dictionary in db["npcs"]["npcs"]:
		for ctx: String in Story.CONTEXTS:
			var line := Story.npc_line(db, r.state, str(npc["id"]), rng, {"context": ctx, "policy": "P", "rival": "R", "shop": "S"})
			assert_false(line.contains("{"), "%s/%s: %s" % [npc["id"], ctx, line])
			assert_gt(line.length(), 5)


func test_letters_read_and_unread() -> void:
	var s := _game().state
	s.letters = [1, 2]
	assert_eq(Story.unread_letters(s), [1, 2])
	Story.mark_letter_read(s, 1)
	assert_eq(Story.unread_letters(s), [2])
