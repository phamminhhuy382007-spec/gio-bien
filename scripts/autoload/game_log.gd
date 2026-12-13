extends Node
## Research/event log (GDD 19). Named GameLog because Godot 4.5+ has a built-in Logger class.

var session_id: String = ""
var records: Array[Dictionary] = []


func _ready() -> void:
	session_id = "%d_%d" % [Time.get_unix_time_from_system(), randi() % 100000]


func add(type: String, payload: Dictionary, day: int = 0, game_time: int = 0, seed_value: int = 0) -> void:
	records.append({
		"session_id": session_id,
		"player_code": Settings.player_code,
		"seed": seed_value,
		"locale": Locale.current(),
		"platform": OS.get_name(),
		"day": day,
		"game_time": game_time,
		"type": type,
		"payload": payload,
	})


func clear() -> void:
	records.clear()
