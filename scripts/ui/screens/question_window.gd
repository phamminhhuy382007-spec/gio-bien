class_name QuestionWindow
extends UiWindow
## Event, rival tactic, buy offer (negotiation) and end-of-day quiz boxes (GDD 12, 14, 9.6, 16.2).
## Answers go to DayRunner.resolve_*.

var ui: UiRoot
var q: Dictionary
var _answered := false
var _result := {}
var _clauses: Array = []
var _quiz_pick := -1


static func create(root: UiRoot, pending: Dictionary) -> QuestionWindow:
	var w := QuestionWindow.new()
	w.ui = root
	w.q = pending
	w.wide = false
	w.closable = false
	match str(pending["kind"]):
		"event":
			w.title_text = tr_static("Q_EVENT_TITLE") % UI.name_of("events", str(pending["event"]))
		"tactic":
			w.title_text = tr_static("Q_TACTIC_TITLE") % UI.name_of("competitors", str(pending["competitor"]))
		"offer":
			w.title_text = tr_static("Q_OFFER_TITLE")
		"quiz":
			w.title_text = tr_static("Q_QUIZ_TITLE")
	return w


static func tr_static(key: String) -> String:
	return TranslationServer.translate(key)


func _fill(c: VBoxContainer, _t: int) -> void:
	match str(q["kind"]):
		"event":
			_event(c)
		"tactic":
			_tactic(c)
		"offer":
			_offer(c)
		"quiz":
			_quiz(c)


# ---------------------------------------------------------------- event

func _event(c: VBoxContainer) -> void:
	var ev := str(q["event"])
	c.add_child(UI.label(tr("EVENT_DESC_" + ev.to_upper()), 20, UI.INK, true))
	var e: Dictionary = Game.runner.idx["events"][ev]
	if e.has("concept"):
		c.add_child(UI.muted(tr("Q_CONCEPT") % UI.concept_name(str(e["concept"]))))
	for opt: String in e["options"]:
		c.add_child(UI.button(tr("EVOPT_" + opt.to_upper()), _pick_event.bind(opt)))


func _pick_event(opt: String) -> void:
	Game.runner.resolve_event(opt)
	ui.hud.show_toast(tr("Q_CHOSEN") % tr("EVOPT_" + opt.to_upper()))
	_finish()


# ---------------------------------------------------------------- rival tactic

func _tactic(c: VBoxContainer) -> void:
	var t := str(q["tactic"])
	c.add_child(UI.label(tr("Q_TACTIC_DESC") % [UI.name_of("competitors", str(q["competitor"])), UI.name_of("tactics", t)], 20, UI.INK, true))
	c.add_child(UI.muted(tr("TACTIC_SIGN_" + t.to_upper())))
	c.add_child(UI.label(tr("Q_TACTIC_ASK")))
	var td: Dictionary = Game.runner.idx["tactics"][t]
	for r: String in td["responses"]:
		var cost := _response_cost(r)
		var txt := tr("RESP_" + r.to_upper()) + ("  (%s)" % UI.money(cost) if cost > 0 else "")
		c.add_child(UI.button(txt, _pick_tactic.bind(r), false, cost <= Game.state.cash))
	c.add_child(UI.button(tr("RESP_NONE"), _pick_tactic.bind("none")))
	var dirty := UI.vbox()
	dirty.add_child(UI.muted(tr("Q_DIRTY_HINT")))
	for u: Dictionary in Game.db["tactics"]["unethical"]:
		var uid := str(u["id"])
		dirty.add_child(UI.button(Locale.pick(u["name"]), _dirty.bind(uid)))
	c.add_child(UI.card(dirty, Color("f6e0dc")))


func _response_cost(r: String) -> int:
	var a: Dictionary = Game.runner.bal["actions"]
	match r:
		"public_test":
			return int(a.get("public_test", 0))
		"train":
			return int(a.get("training", 0))
	return 0


func _pick_tactic(r: String) -> void:
	Game.runner.resolve_tactic(r)
	_finish()


func _dirty(kind: String) -> void:
	var res := Game.runner.cmd_unethical(str(q["competitor"]), kind)
	Game.runner.resolve_tactic("none")
	ui.notify(tr("Q_DIRTY_CAUGHT") if bool(res.get("caught", false)) else tr("Q_DIRTY_DONE"))
	_finish()


# ---------------------------------------------------------------- Hai Long offer and negotiation

func _offer(c: VBoxContainer) -> void:
	var price := int(q["price"])
	c.add_child(UI.label(tr("Q_OFFER_DESC") % UI.money(price), 20, UI.INK, true))
	if _answered:
		var ok := bool(_result.get("accepted", false))
		c.add_child(UI.title(tr("Q_OFFER_SOLD") % UI.money(int(_result["price"])) if ok else tr("Q_OFFER_REFUSED")))
		c.add_child(UI.button(tr("BTN_OK"), close, true))
		return
	c.add_child(UI.label(tr("Q_OFFER_CLAUSES")))
	var cut := 0
	for cl: Dictionary in Game.db["endings"]["negotiation_clauses"]:
		var id := str(cl["id"])
		var on := _clauses.has(id)
		if on:
			cut += int(cl["cut"])
		var cb := UI.check("%s  (−%s)" % [Locale.pick(cl["name"]), UI.money(int(cl["cut"]))], on, _toggle_clause.bind(id))
		cb.disabled = not on and _clauses.size() >= int(Game.runner.bal["negotiation"]["max_clauses"])
		c.add_child(cb)
	c.add_child(UI.label(tr("Q_OFFER_PRICE") % UI.money(price - cut), 22))
	c.add_child(UI.muted(tr("Q_OFFER_HINT")))
	c.add_child(UI.hbox([UI.button(tr("Q_OFFER_ACCEPT"), _accept, true), UI.button(tr("Q_OFFER_DECLINE"), _decline)]))


func _toggle_clause(on: bool, id: String) -> void:
	if on and not _clauses.has(id):
		_clauses.append(id)
	elif not on:
		_clauses.erase(id)
	refresh()


func _accept() -> void:
	_result = Game.runner.resolve_offer(true, _clauses)
	_answered = true
	closable = true
	refresh()


func _decline() -> void:
	Game.runner.resolve_offer(false, [])
	_finish()


# ---------------------------------------------------------------- quiz

func _quiz(c: VBoxContainer) -> void:
	var qq: Dictionary = q["q"]
	c.add_child(UI.label(Locale.pick(qq["prompt"]), 21, UI.INK, true))
	var choices: Array = qq["choices"]
	for i in choices.size():
		var txt := _choice_text(float(choices[i]), str(qq.get("unit", "")))
		if _answered:
			var col := UI.GOOD if i == int(qq["correct"]) else (UI.BAD if i == _quiz_pick else UI.INK)
			c.add_child(UI.label(("✓ " if i == int(qq["correct"]) else "   ") + txt, 20, col))
		else:
			c.add_child(UI.button(txt, _answer_quiz.bind(i)))
	if _answered:
		var right := _quiz_pick == int(qq["correct"])
		c.add_child(UI.title(tr("QUIZ_RIGHT") if right else tr("QUIZ_WRONG")))
		c.add_child(UI.label(tr("QUIZ_EXPLAIN_" + str(qq["template"]).to_upper()), 19, UI.INK, true))
		c.add_child(UI.button(tr("BTN_OK"), close, true))
	else:
		c.add_child(UI.button(tr("QUIZ_SKIP"), _skip_quiz))


func _choice_text(v: float, unit: String) -> String:
	match unit:
		"money":
			return UI.money(roundi(v))
		"percent":
			return "%d%%" % roundi(v)
		"count":
			return str(roundi(v))
	return str(snappedf(v, 0.01))


func _answer_quiz(i: int) -> void:
	_quiz_pick = i
	Game.runner.resolve_quiz(i)
	_answered = true
	closable = true
	refresh()


func _skip_quiz() -> void:
	Game.runner.resolve_quiz(-1)
	_finish()


func _finish() -> void:
	closable = true
	ui.hud.refresh()
	close()


## Autoplay: answer like the automatic strategy.
func auto_answer() -> void:
	var ps := Game.runner.strategy as PlayerStrategy
	var a: Variant = ps.auto_answer(Game.runner, q) if ps != null else null
	match str(q["kind"]):
		"event":
			_pick_event(str(a) if a != null else "none")
		"tactic":
			_pick_tactic(str(a) if a != null else "none")
		"offer":
			var d: Dictionary = a if a is Dictionary else {}
			if bool(d.get("accept", false)):
				_clauses = d.get("clauses", [])
				_accept()
			else:
				_decline()
		"quiz":
			_answer_quiz(int(a) if a != null else -1)
	closable = true
