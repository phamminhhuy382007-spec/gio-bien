extends Node
## Saves the GameState as JSON (GameState.to_json keeps ints as ints and floats bit-exact).

const AUTO_PATH := "user://save_auto.json"
const MANUAL_PATH := "user://save_manual.json"


func save_state(state: GameState, path: String = AUTO_PATH) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("SaveSystem: cannot write %s" % path)
		return false
	f.store_string(GameState.to_json(state))
	return true


func load_state(path: String = AUTO_PATH) -> GameState:
	if not FileAccess.file_exists(path):
		return null
	var text := FileAccess.get_file_as_string(path)
	if JSON.parse_string(text) == null:
		push_error("SaveSystem: corrupt save %s" % path)
		return null
	return GameState.from_json(text)


func has_save(path: String = AUTO_PATH) -> bool:
	return FileAccess.file_exists(path)
