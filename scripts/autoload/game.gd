extends Node
## Holds the GameState, runs the game clock and steps the simulation (DayRunner).
## Scenes only read `state` / `minute` and send commands through `runner` (cmd_*). No economic logic in scenes.
##
## Clock (GDD 6): a day runs 06:00–22:00 (minute 0–960). x1: 1 game hour = 10 s. Phases:
##   "prep"    06:00, clock stopped until start_day() ("Bắt đầu ngày").
##   "running" clock runs; at 08:00 the open hours are simulated (customers per hour are then known,
##             the 3D crowd plays them back); at 22:00 the evening runs (costs, report, autosave).
##   "over"    the game has ended.

signal state_changed
signal minute_changed(minute: int)
signal phase_changed(phase: String)
signal day_opened                      # 08:00, today.visits is ready
signal day_finished(summary: Dictionary)
signal game_over(ending: String)
signal interacted(kind: String, id: String)

const SECONDS_PER_GAME_HOUR := 10.0
const SPEEDS: Array[int] = [1, 2, 4]

var db: Dictionary = {}
var runner: DayRunner = null
var state: GameState = null
var minute: int = 0
var phase: String = "prep"
var speed: int = 1
var paused: bool = false   # dialogs and panels pause the clock (GDD 6)
var autoplay: bool = false # start days by itself (headless/autoplay checks)
var _acc: float = 0.0
var _opened: bool = false


func _ready() -> void:
	db = DataDB.load_all()


## seed_value 0 = random seed (Settings.seed_value overrides when set).
func new_game(seed_value: int = 0) -> void:
	if seed_value == 0:
		seed_value = Settings.seed_value if Settings.seed_value != 0 else randi_range(1, 999999)
	runner = DayRunner.new(db)
	state = runner.new_state(seed_value)
	GameLog.clear()
	_begin_day()


## Optional automatic player (headless tools, --autoplay).
func set_strategy(kind: String) -> void:
	if runner != null:
		runner.strategy = SimStrategy.new(kind) if kind != "" else null


func hour() -> int:
	return 6 + minute / 60


func clock_text() -> String:
	return "%02d:%02d" % [6 + minute / 60, minute % 60]


func weekday() -> int:  # 0 = Monday
	return (state.day - 1) % 7 if state != null else 0


func _begin_day() -> void:
	minute = 0
	_acc = 0.0
	_opened = false
	runner.verbose_events.clear()
	runner.start_day()
	state.minute = 0
	_set_phase("prep" if not runner.is_over() else "over")
	state_changed.emit()


func start_day() -> void:
	if phase == "prep":
		_set_phase("running")


func set_speed(s: int) -> void:
	speed = s if SPEEDS.has(s) else 1


## "Bỏ qua tới tối": jump to 21:00 (the open hours are still simulated).
func skip_to_evening() -> void:
	if phase != "running":
		return
	_advance_to(int(DayRunner.CLOSE_MIN))


func _set_phase(p: String) -> void:
	phase = p
	phase_changed.emit(p)


func _process(delta: float) -> void:
	if runner == null:
		return
	if phase == "prep" and autoplay:
		start_day()
	if phase != "running" or paused:
		return
	_acc += delta * speed * 60.0 / SECONDS_PER_GAME_HOUR
	var steps := int(_acc)
	if steps <= 0:
		return
	_acc -= steps
	_advance_to(mini(minute + steps, int(DayRunner.DAY_MINUTES)))


## Fixed 1-minute steps, independent of the frame rate (GDD 6).
func _advance_to(target: int) -> void:
	while minute < target and phase == "running":
		minute += 1
		state.minute = minute
		if minute >= int(DayRunner.OPEN_MIN) and not _opened:
			_opened = true
			if not state.sold:
				runner.run_open_hours()
			state.minute = minute
			day_opened.emit()
		minute_changed.emit(minute)
		if minute >= int(DayRunner.DAY_MINUTES):
			_finish_day()


func _finish_day() -> void:
	var log_start := state.log.size()
	var summary := runner.end_day()
	for i in range(log_start, state.log.size()):
		var e: Dictionary = state.log[i]
		GameLog.add(str(e["type"]), e["payload"], int(e["day"]), int(e["game_time"]), state.seed_value)
	SaveSystem.save_state(state)
	day_finished.emit(summary)
	if runner.is_over():
		_set_phase("over")
		state_changed.emit()
		game_over.emit(state.ending)
		return
	_begin_day()


## Runs a whole day at once (tests, tools). Same result as letting the clock run.
func run_day() -> Dictionary:
	if runner == null or runner.is_over():
		return {}
	start_day()
	var out := {}
	var cb := func(s: Dictionary) -> void: out.merge(s)
	day_finished.connect(cb, CONNECT_ONE_SHOT)
	_advance_to(int(DayRunner.DAY_MINUTES))
	return out


func load_game(path: String = SaveSystem.AUTO_PATH) -> bool:
	var s := SaveSystem.load_state(path)
	if s == null:
		return false
	runner = DayRunner.new(db)
	runner.state = s
	state = s
	_begin_day()
	return true
