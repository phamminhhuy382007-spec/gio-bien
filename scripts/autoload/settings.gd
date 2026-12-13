extends Node
## Player settings stored in user://settings.cfg.

const PATH := "user://settings.cfg"

var locale: String = ""            # "" = not chosen yet (first launch)
var graphics_level: int = 1        # 0 low, 1 medium, 2 high
var touch_controls: bool = false
var text_speed: float = 1.0
var seed_value: int = 0            # 0 = random
var player_code: String = ""
var first_person: bool = true      # camera view (user request); V switches


func _ready() -> void:
	touch_controls = DisplayServer.is_touchscreen_available()
	if OS.has_feature("web") or OS.has_feature("mobile"):
		graphics_level = 0
	load_settings()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	locale = str(cfg.get_value("general", "locale", locale))
	graphics_level = int(cfg.get_value("general", "graphics_level", graphics_level))
	touch_controls = bool(cfg.get_value("general", "touch_controls", touch_controls))
	text_speed = float(cfg.get_value("general", "text_speed", text_speed))
	seed_value = int(cfg.get_value("general", "seed", seed_value))
	player_code = str(cfg.get_value("general", "player_code", player_code))
	first_person = bool(cfg.get_value("general", "first_person", first_person))


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("general", "locale", locale)
	cfg.set_value("general", "graphics_level", graphics_level)
	cfg.set_value("general", "touch_controls", touch_controls)
	cfg.set_value("general", "text_speed", text_speed)
	cfg.set_value("general", "seed", seed_value)
	cfg.set_value("general", "player_code", player_code)
	cfg.set_value("general", "first_person", first_person)
	cfg.save(PATH)
