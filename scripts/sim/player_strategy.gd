class_name PlayerStrategy
extends SimStrategy
## The human player: every decision is asked through the UI (DayRunner.ASK, state.pending).
## Morning and evening work is done by the player in the panels, so those hooks do nothing.
## With `auto` set (--autoplay), the UI answers each question with that strategy's choice, through the
## same resolve_* commands a player uses, so autoplay checks the whole UI path.

var auto: SimStrategy = null


func _init(auto_kind: String = "") -> void:
	super._init("default")
	kind = "player"
	if auto_kind != "":
		auto = SimStrategy.new(auto_kind)


func on_morning(r: DayRunner) -> void:
	if auto != null:
		auto.on_morning(r)


func on_evening(r: DayRunner) -> void:
	if auto != null:
		auto.on_evening(r)


func on_event(_r: DayRunner, _ev: String) -> String:
	return DayRunner.ASK


func on_tactic(_r: DayRunner, _cid: String, _tactic: String) -> String:
	return DayRunner.ASK


func on_policy_announced(r: DayRunner, p: Dictionary) -> void:
	if auto != null:
		auto.on_policy_announced(r, p)


func on_plan(_r: DayRunner) -> Dictionary:
	return {"ask": true}


## Council sessions are presented through the council room before 22:00 (cmd_council_present).
## A session the player skipped runs without a presentation.
func on_council(_r: DayRunner, _day: int, _proposals: Array) -> Dictionary:
	return {}


func on_final_vote(_r: DayRunner) -> Dictionary:
	return {}


func on_offer(_r: DayRunner, _offer: Dictionary) -> Dictionary:
	return {"ask": true}


func on_quiz(_r: DayRunner, _q: Dictionary) -> int:
	return DayRunner.ASK_INT


func on_negative_cash(r: DayRunner) -> void:
	if auto != null:
		auto.on_negative_cash(r)


# ---------------------------------------------------------------- answers for autoplay

## The automatic answer for one pending question (used by the UI in autoplay).
func auto_answer(r: DayRunner, p: Dictionary) -> Variant:
	var a: SimStrategy = auto if auto != null else SimStrategy.new("default")
	match str(p["kind"]):
		"event":
			return a.on_event(r, str(p["event"]))
		"tactic":
			return a.on_tactic(r, str(p["competitor"]), str(p["tactic"]))
		"offer":
			return a.on_offer(r, {"price": p["price"]})
		"quiz":
			return a.on_quiz(r, p["q"])
		"plan":
			return a.on_plan(r)
	return null
