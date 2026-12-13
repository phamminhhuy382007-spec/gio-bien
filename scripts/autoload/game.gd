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
signal place_changed(building_id: String)  # "" = back in town
signal interacted(kind: String, id: String)
signal council_called(final: bool)     # 19:00 on council days (7, 14, 21) and the final session (28)
signal minutes_spent(minutes: int)     # research actions that take game time

const COUNCIL_MIN := 780               # 19:00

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
var saves_enabled: bool = true
var _js_cb: Variant = null   # off for tests and tool runs, so they never overwrite the player's save
signal saving                    # the world writes the player's place into state.flags


func _ready() -> void:
	db = DataDB.load_all()
	for a: String in OS.get_cmdline_args():
		if a.contains("gut"):
			saves_enabled = false
	if OS.has_feature("web"):
		# a browser tab can close at any time: save when it is hidden or left
		_js_cb = JavaScriptBridge.create_callback(func(_args: Array) -> void: save_now())
		var win: JavaScriptObject = JavaScriptBridge.get_interface("window")
		win.addEventListener("pagehide", _js_cb)
		JavaScriptBridge.get_interface("document").addEventListener("visibilitychange", _js_cb)


## seed_value 0 = random seed (Settings.seed_value overrides when set).
func new_game(seed_value: int = 0) -> void:
	if seed_value == 0:
		seed_value = Settings.seed_value if Settings.seed_value != 0 else randi_range(1, 999999)
	runner = DayRunner.new(db)
	state = runner.new_state(seed_value)
	runner.strategy = PlayerStrategy.new()
	GameLog.clear()
	_begin_day()


## Automatic answers (--autoplay, --days): PlayerStrategy asks the UI, which then answers like `kind`.
## "" = the human player. `direct` = answer inside the sim without the UI (fast-forwarding days).
func set_strategy(kind: String, direct: bool = false) -> void:
	if runner == null:
		return
	if direct and kind != "":
		runner.strategy = SimStrategy.new(kind)
	else:
		runner.strategy = PlayerStrategy.new(kind)


func auto_kind() -> String:
	var ps := runner.strategy as PlayerStrategy if runner != null else null
	return ps.auto.kind if ps != null and ps.auto != null else ""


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
	state.flags["begun_day"] = state.day
	_set_phase("prep" if not runner.is_over() else "over")
	state_changed.emit()


func start_day() -> void:
	if phase == "prep" and runner.pending_of("event").is_empty():
		_set_phase("running")


## Research and errands take game time (GDD 8). Only while the day is running; stops at 21:00.
func spend_minutes(n: int) -> bool:
	if phase != "running" or minute >= int(DayRunner.CLOSE_MIN):
		return false
	_advance_to(mini(minute + n, int(DayRunner.CLOSE_MIN)))
	minutes_spent.emit(n)
	return true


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
	if phase == "prep" and autoplay and not paused:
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
	while minute < target and phase == "running" and not paused:
		minute += 1
		state.minute = minute
		if minute == COUNCIL_MIN and _council_tonight():
			paused = true  # the council room opens; the UI unpauses when it closes
			council_called.emit(state.day == int(runner.bal["time"]["final_day"]))
		if minute >= int(DayRunner.OPEN_MIN) and not _opened:
			_opened = true
			if not state.sold:
				runner.run_open_hours()
			state.minute = minute
			day_opened.emit()
		minute_changed.emit(minute)
		if minute % 60 == 30 and (OS.has_feature("web") or OS.has_feature("mobile")):
			save_now.call_deferred()  # phones and browsers may close the game without warning
		if minute >= int(DayRunner.DAY_MINUTES):
			_finish_day()


func _finish_day() -> void:
	var log_start := state.log.size()
	var summary := runner.end_day()
	for i in range(log_start, state.log.size()):
		var e: Dictionary = state.log[i]
		GameLog.add(str(e["type"]), e["payload"], int(e["day"]), int(e["game_time"]), state.seed_value)
	day_finished.emit(summary)
	if saves_enabled and not runner.is_over():
		state.flags.erase("begun_day")  # the next day starts fresh on load
		state.flags.erase("pos")
		state.flags.erase("inside")
		SaveSystem.save_state(state)
	if runner.is_over():
		_set_phase("over")
		state_changed.emit()
		game_over.emit(state.ending)
		return
	_begin_day()


func _council_tonight() -> bool:
	if state.sold and state.day != int(runner.bal["time"]["final_day"]):
		return false
	if state.day == int(runner.bal["time"]["final_day"]):
		return not bool(state.today.get("final_done", false))
	return runner.is_council_day() and not bool(state.today.get("council_done", false)) \
		and not runner.session_proposals(state.day).is_empty()


## Runs a whole day at once (tests, tools). Same result as letting the clock run.
func run_day() -> Dictionary:
	if runner == null or runner.is_over():
		return {}
	if not runner.pending_of("event").is_empty():
		runner.resolve_event("none")  # no UI here: an open question counts as no answer
	start_day()
	var out := {}
	var cb := func(s: Dictionary) -> void: out.merge(s)
	day_finished.connect(cb, CONNECT_ONE_SHOT)
	while phase == "running" and out.is_empty():
		_advance_to(int(DayRunner.DAY_MINUTES))
		paused = false  # no council room without a UI: the session runs at 22:00
	return out


## Debug: play days with the default strategy until `day` starts.
func debug_jump(day: int) -> void:
	var keep := runner.strategy
	runner.strategy = SimStrategy.new("default")
	while state.day < day and not runner.is_over():
		run_day()
	runner.strategy = keep
	paused = false
	state_changed.emit()


## Debug: end the game now with this ending.
func debug_force_ending(ending: String) -> void:
	runner.debug_force_ending(ending)
	_set_phase("over")
	state_changed.emit()
	game_over.emit(state.ending)


func load_game(path: String = SaveSystem.AUTO_PATH) -> bool:
	var s := SaveSystem.load_state(path)
	if s == null:
		return false
	runner = DayRunner.new(db)
	runner.state = s
	runner.strategy = PlayerStrategy.new()
	state = s
	if s.ending == "" and int(s.flags.get("begun_day", -1)) == s.day and s.minute < int(DayRunner.DAY_MINUTES):
		# saved during a day: carry on from the same minute
		minute = s.minute
		_acc = 0.0
		_opened = minute >= int(DayRunner.OPEN_MIN)
		paused = false
		runner.verbose_events.clear()
		_set_phase("running" if minute > 0 else "prep")
		state_changed.emit()
	else:
		_begin_day()
	return true


## Saves now (day, minute, the player's place and everything in the state).
func save_now(path: String = SaveSystem.AUTO_PATH) -> bool:
	if state == null or (path == SaveSystem.AUTO_PATH and (not saves_enabled or state.ending != "")):
		return false
	state.minute = minute
	saving.emit()
	return SaveSystem.save_state(state, path)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED \
			or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		save_now()
