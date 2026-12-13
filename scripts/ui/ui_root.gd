class_name UiRoot
extends Control
## Owns the HUD and every panel (GDD 18). Opens windows from keys, HUD buttons, interactions and game
## events; asks the player the pending questions (state.pending) one at a time; keeps the clock
## paused while a window is open (GDD 6). In autoplay each window answers itself like the default
## strategy, through the same commands a player uses.

const ORDER := ["quiz", "plan", "tactic", "event", "offer"]

var hud: Hud = null
var world: World = null
var notes: Array = []          # {day, text, read}
var met_today := {}            # npc/shop id -> day met (one visit per day counts)
var _dim := ColorRect.new()
var _layer := Control.new()
var _windows: Array[UiWindow] = []
var _concepts_seen := 0
var _letters_seen := 0
var _quests_seen := {}
var _auto_t := 0.0


func setup(h: Hud, w: World) -> void:
	hud = h
	world = w


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.color = Color(0.1, 0.08, 0.06, 0.35)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_dim.visible = false
	add_child(_dim)
	_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_layer)
	hud.ui = self
	Game.day_finished.connect(_on_day_finished)
	Game.state_changed.connect(_on_state_changed)
	Game.council_called.connect(func(final: bool) -> void: open(CouncilWindow.create(self, final)))
	Game.game_over.connect(func(_e: String) -> void: _open_end.call_deferred())
	Game.interacted.connect(_on_interacted)
	_remember_progress()
	_on_state_changed()


func _process(delta: float) -> void:
	var vs := get_viewport_rect().size
	if size != vs:
		position = Vector2.ZERO
		size = vs
	_dim.size = vs
	for w: UiWindow in _windows:
		if is_instance_valid(w):
			w.position = ((vs - w.size) * 0.5).round()
	if Game.autoplay and not _windows.is_empty():
		_auto_t += delta
		if _auto_t > 0.15:  # let each window draw once, then answer it
			_auto_t = 0.0
			var top := _windows[-1]
			# windows the player opened (E, buttons, keys) stay open for reading even in autoplay
			if is_instance_valid(top) and not top.has_meta("which") and not top.has_meta("manual"):
				if top.has_method("auto_answer"):
					top.call("auto_answer")
				if is_instance_valid(top) and not top.is_queued_for_deletion():
					top.close()


func has_window() -> bool:
	return not _windows.is_empty()


func open(w: UiWindow) -> UiWindow:
	for o: UiWindow in _windows.duplicate():
		if is_instance_valid(o) and o.get_script() == w.get_script() and o.closable:
			o.close()
	_windows.append(w)
	w.closed.connect(_on_closed.bind(w))
	_layer.add_child(w)
	w.fit(get_viewport_rect().size - Vector2(40, 40))
	_dim.visible = true
	Game.paused = true
	hud.close_transient()
	return w


func _on_closed(w: UiWindow) -> void:
	_windows.erase(w)
	if _windows.is_empty():
		_dim.visible = false
		Game.paused = false
		hud.refresh()
		ask_next.call_deferred()


func close_top() -> bool:
	if _windows.is_empty():
		return false
	var top := _windows[-1]
	if top.closable:
		top.close()
	return true


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	match k.keycode:
		KEY_ESCAPE:
			if not close_top():
				open(SettingsWindow.create(self))
		KEY_TAB:
			toggle("notebook")
		KEY_M:
			toggle("map")
		KEY_P:
			toggle("phone")
		KEY_C:
			toggle("counter")
		_:
			return
	get_viewport().set_input_as_handled()


func toggle(which: String) -> void:
	if not _windows.is_empty():
		var top := _windows[-1]
		if top.closable and str(top.get_meta("which", "")) == which:
			top.close()
			return
		if not top.closable:
			return
	var w: UiWindow = null
	match which:
		"notebook":
			w = NotebookWindow.create(self)
		"map":
			w = MapWindow.create(self)
		"phone":
			w = PhoneWindow.create(self, 0)
		"bank":
			w = PhoneWindow.create(self, 2)
		"counter":
			w = CounterWindow.create(self)
		"notes":
			w = PhoneWindow.create(self, 3)
		"settings":
			w = SettingsWindow.create(self)
	if w != null:
		w.set_meta("which", which)
		open(w)


# ---------------------------------------------------------------- game events

func _on_day_finished(summary: Dictionary) -> void:
	_collect_notes(summary)
	if Game.phase == "over" or Game.runner.is_over():
		return
	open(ReportWindow.create(self, summary))


func _on_state_changed() -> void:
	_collect_morning_notes()
	if _windows.is_empty():
		ask_next.call_deferred()


## Opens the next pending question (quiz, plan, tactic, event, offer).
func ask_next() -> void:
	if not _windows.is_empty() or Game.state == null or Game.phase == "over":
		return
	for kind: String in ORDER:
		var list := Game.runner.pending_of(kind)
		if list.is_empty():
			continue
		var p: Dictionary = list[0]
		if kind == "plan":
			open(PlanWindow.create(self, p))
		else:
			open(QuestionWindow.create(self, p))
		return


func _open_end() -> void:
	for w: UiWindow in _windows.duplicate():
		if is_instance_valid(w):
			w.closable = true
			w.close()
	open(EndWindow.create(self))


func _on_interacted(kind: String, id: String) -> void:
	if kind == "player":
		toggle("counter")
		return
	var w := PlaceWindow.create(self, kind, id)
	w.set_meta("manual", true)
	open(w)


# ---------------------------------------------------------------- notifications (bell)

func notify(text: String) -> void:
	notes.append({"day": Game.state.day if Game.state != null else 0, "text": text, "read": false})
	hud.show_toast(text, 4.0)
	hud.refresh()


func unread() -> int:
	var n := 0
	for e: Dictionary in notes:
		if not bool(e["read"]):
			n += 1
	return n


func mark_read() -> void:
	for e: Dictionary in notes:
		e["read"] = true
	hud.refresh()


func _remember_progress() -> void:
	var s := Game.state
	if s == null:
		return
	_concepts_seen = s.concepts.size()
	_letters_seen = s.letters.size()
	_quests_seen = s.quests.duplicate()


func _collect_notes(summary: Dictionary) -> void:
	var s := Game.state
	for t: String in summary.get("tactics", []):
		var parts := t.split(":")
		notify(tr("NOTE_TACTIC") % [UI.name_of("competitors", parts[0]), UI.name_of("tactics", parts[1])])
	for sid: String in summary.get("closed_today", []):
		notify(tr("NOTE_CLOSED") % (UI.name_of("shops", sid) if Game.runner.idx["shops"].has(sid) else UI.name_of("competitors", sid)))
	for st: Dictionary in s.staff:
		if int(st["quit_day"]) == s.day:
			notify(tr("NOTE_STAFF_QUIT") % UI.name_of("staff", str(st["id"])))
	_progress_notes()


func _collect_morning_notes() -> void:
	var s := Game.state
	if s == null:
		return
	for pid: String in s.today.get("policies_new", []):
		var key := "pol:%s:%d" % [pid, s.day]
		if not met_today.has(key):
			met_today[key] = s.day
			notify(tr("NOTE_POLICY") % UI.name_of("policies", pid))
	_progress_notes()


func _progress_notes() -> void:
	var s := Game.state
	if s.concepts.size() > _concepts_seen:
		for i in range(_concepts_seen, s.concepts.size()):
			notify(tr("NOTE_CONCEPT") % UI.concept_name(str(s.concepts[i])))
	if s.letters.size() > _letters_seen:
		notify(tr("NOTE_LETTER"))
	for qid: String in s.quests.keys():
		if str(s.quests[qid]) == "available" and str(_quests_seen.get(qid, "")) != "available":
			var q: Dictionary = Game.runner.idx["quests"][qid]
			notify(tr("NOTE_QUEST") % [UI.name_of("npcs", str(q["giver"])), Locale.pick(q["name"])])
	_remember_progress()


## Marks that the player met someone today; returns false if already met today.
func meet_once(id: String) -> bool:
	if int(met_today.get(id, -1)) == Game.state.day:
		return false
	met_today[id] = Game.state.day
	return true


# ---------------------------------------------------------------- language, new game, load

## Language changed: HUD texts and open windows follow at once (GDD 17).
func relabel() -> void:
	hud.relabel()
	for w: UiWindow in _windows:
		if is_instance_valid(w):
			w.refresh()


func new_game(seed_value: int) -> void:
	for w: UiWindow in _windows.duplicate():
		if is_instance_valid(w):
			w.closable = true
			w.close()
	notes.clear()
	met_today.clear()
	Game.new_game(seed_value)
	_remember_progress()
	hud.refresh()


func reset_after_load() -> void:
	notes.clear()
	met_today.clear()
	_remember_progress()
	hud.refresh()
