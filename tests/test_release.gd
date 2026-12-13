extends GutTest
## Mốc 5: every text key exists in both languages, save/load keeps the day, minute and place,
## and the 3 export files are built.


func _csv() -> Dictionary:
	var f := FileAccess.open("res://translations/strings.csv", FileAccess.READ)
	var head := f.get_csv_line()
	var vi := head.find("vi")
	var en := head.find("en")
	var out := {}
	while not f.eof_reached():
		var row := f.get_csv_line()
		if row.size() > maxi(vi, en) and row[0] != "":
			out[row[0]] = [row[vi], row[en]]
	return out


func _keys_in_code() -> Array:
	var keys: Array = []
	var re := RegEx.new()
	re.compile("tr(?:anslate)?\\(\"([A-Z][A-Z0-9_]+)\"\\)")
	var stack: Array = ["res://scripts"]
	while not stack.is_empty():
		var dir: String = stack.pop_back()
		for d: String in DirAccess.get_directories_at(dir):
			stack.append(dir.path_join(d))
		for fn: String in DirAccess.get_files_at(dir):
			if not fn.ends_with(".gd"):
				continue
			for m: RegExMatch in re.search_all(FileAccess.get_file_as_string(dir.path_join(fn))):
				if not keys.has(m.get_string(1)):
					keys.append(m.get_string(1))
	return keys


func test_every_key_has_vi_and_en() -> void:
	var table := _csv()
	var keys := _keys_in_code()
	assert_gt(keys.size(), 200)
	var missing: Array = []
	for k: String in keys:
		if not table.has(k) or str(table[k][0]) == "" or str(table[k][1]) == "":
			missing.append(k)
	assert_eq(missing, [], "keys missing a language")


func test_all_rows_complete() -> void:
	var table := _csv()
	for k: String in table.keys():
		assert_true(str(table[k][0]) != "" and str(table[k][1]) != "", k)


func test_save_load_keeps_day_minute_and_place() -> void:
	Game.new_game(11)
	Game.run_day()
	Game.start_day()
	Game.spend_minutes(200)
	var day := Game.state.day
	var minute := Game.minute
	Game.state.flags["pos"] = [12.5, 30.25, 1.2]
	Game.state.flags["inside"] = "b_quan_gio"
	var cash := Game.state.cash
	var path := "user://test_save_release.json"
	assert_true(SaveSystem.save_state(Game.state, path))
	Game.new_game(99)
	assert_true(Game.load_game(path))
	assert_eq(Game.state.day, day)
	assert_eq(Game.minute, minute)
	assert_eq(Game.phase, "running")
	assert_eq(Game.state.cash, cash)
	assert_eq(Game.state.flags["pos"], [12.5, 30.25, 1.2])
	assert_eq(Game.state.flags["inside"], "b_quan_gio")
	# the day goes on to the end without starting over
	var summary := Game.run_day()
	assert_eq(int(summary["day"]), day)
	DirAccess.remove_absolute(path)


func test_export_files() -> void:
	Game.new_game(5)
	for i in 8:
		Game.run_day()
	var fs := Exporter.files(Game.state)
	assert_eq(fs.size(), 3)
	for name: String in fs.keys():
		var text: String = fs[name]
		assert_gt(text.length(), 50, name)
		if name.begins_with("day_summary"):
			assert_eq(text.strip_edges().split("\n").size(), 9, "header + 8 days")
			assert_true(text.begins_with("day,cash,debt,revenue"))
		if name.begins_with("weekly"):
			assert_true(text.begins_with("week,start_day"))
		if name.begins_with("log"):
			var data: Variant = JSON.parse_string(text)
			assert_true(data is Array and (data as Array).size() > 10)
			var rec: Dictionary = data[0]
			for k: String in ["session_id", "player_code", "seed", "locale", "platform", "day", "game_time", "type", "payload"]:
				assert_true(rec.has(k), k)
