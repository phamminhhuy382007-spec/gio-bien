extends Node
## Holds the GameState and steps the simulation (DayRunner). Scenes only read `state` and send commands
## through `runner` (cmd_*), then call run_day(). No economic logic lives in scenes.

signal state_changed
signal day_finished(summary: Dictionary)
signal game_over(ending: String)

var db: Dictionary = {}
var runner: DayRunner = null
var state: GameState = null


func _ready() -> void:
	db = DataDB.load_all()


## seed_value 0 = random seed (Settings.seed_value overrides when set).
func new_game(seed_value: int = 0) -> void:
	if seed_value == 0:
		seed_value = Settings.seed_value if Settings.seed_value != 0 else randi_range(1, 999999)
	runner = DayRunner.new(db)
	state = runner.new_state(seed_value)
	GameLog.clear()
	state_changed.emit()


## Optional automatic player (headless tools, --autoplay).
func set_strategy(kind: String) -> void:
	if runner != null:
		runner.strategy = SimStrategy.new(kind) if kind != "" else null


func run_day() -> Dictionary:
	if runner == null or runner.is_over():
		return {}
	var log_start := state.log.size()
	var summary := runner.run_day()
	for i in range(log_start, state.log.size()):
		var e: Dictionary = state.log[i]
		GameLog.add(str(e["type"]), e["payload"], int(e["day"]), int(e["game_time"]), state.seed_value)
	SaveSystem.save_state(state)
	day_finished.emit(summary)
	state_changed.emit()
	if runner.is_over():
		game_over.emit(state.ending)
	return summary


func load_game(path: String = SaveSystem.AUTO_PATH) -> bool:
	var s := SaveSystem.load_state(path)
	if s == null:
		return false
	runner = DayRunner.new(db)
	runner.state = s
	state = s
	state_changed.emit()
	return true
