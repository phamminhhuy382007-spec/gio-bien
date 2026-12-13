extends Node
## Saves a Dictionary (GameState.to_dict()) as JSON. Uses JSON.from_native so ints stay ints.

const AUTO_PATH := "user://save_auto.json"
const MANUAL_PATH := "user://save_manual.json"


func save_dict(data: Dictionary, path: String = AUTO_PATH) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("SaveSystem: cannot write %s" % path)
		return false
	f.store_string(JSON.stringify(JSON.from_native(data)))
	return true


func load_dict(path: String = AUTO_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if parsed == null:
		push_error("SaveSystem: corrupt save %s" % path)
		return {}
	var native: Variant = JSON.to_native(parsed)
	return native if native is Dictionary else {}


func has_save(path: String = AUTO_PATH) -> bool:
	return FileAccess.file_exists(path)
