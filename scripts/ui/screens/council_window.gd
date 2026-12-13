class_name CouncilWindow
extends UiWindow
## Council room (GDD 13.2): the proposals, pick one to present with up to 3 pieces of evidence (5 and
## an option at the final session), support bar of each member, then the vote.

var ui: UiRoot
var final := false
var _proposal := ""
var _option := "amend"
var _picked: Array = []
var _result := {}


static func create(root: UiRoot, is_final: bool) -> CouncilWindow:
	var w := CouncilWindow.new()
	w.ui = root
	w.final = is_final
	w.closable = false
	w.title_text = TranslationServer.translate("COUNCIL_FINAL_TITLE" if is_final else "COUNCIL_TITLE") % Game.state.day
	return w


func _max_ev() -> int:
	return int(Game.runner.bal["council"]["max_evidence_final" if final else "max_evidence"])


func _fill(c: VBoxContainer, _t: int) -> void:
	var r := Game.runner
	if not _result.is_empty():
		c.add_child(result_card(_result))
		c.add_child(UI.button(tr("BTN_OK"), close, true))
		return
	var proposals: Array = [] if final else r.session_proposals(Game.state.day)
	if final:
		c.add_child(UI.label(tr("COUNCIL_FINAL_DESC"), 19, UI.INK, true))
		for opt: String in ["reject", "amend", "as_is"]:
			var cb := UI.check(tr("FINAL_" + opt.to_upper()), _option == opt, func(on: bool) -> void:
				if on:
					_option = opt
				refresh())
			c.add_child(cb)
	else:
		c.add_child(UI.label(tr("COUNCIL_DESC"), 19, UI.INK, true))
		if _proposal == "" and not proposals.is_empty():
			_proposal = str(proposals[0]["id"])
		for p: Dictionary in proposals:
			var pid := str(p["id"])
			var txt := "%s · %s · %s" % [Locale.pick(p["name"]), tr("BY_" + str(p["by"]).to_upper()), tr("TOPIC_" + str(p["topic"]).to_upper())]
			c.add_child(UI.check(txt, _proposal == pid, func(on: bool) -> void:
				if on:
					_proposal = pid
				refresh()))
	# evidence cards
	c.add_child(UI.title(tr("COUNCIL_EVIDENCE") % [_picked.size(), _max_ev()]))
	var ev: Array = Game.state.research["evidence"]
	if ev.is_empty():
		c.add_child(UI.muted(tr("COUNCIL_NO_EVIDENCE")))
	for e: Dictionary in ev:
		var eid := str(e["id"])
		var cb2 := UI.check(NotebookWindow.evidence_line(e), _picked.has(eid), func(on: bool) -> void:
			if on and not _picked.has(eid) and _picked.size() < _max_ev():
				_picked.append(eid)
			elif not on:
				_picked.erase(eid)
			refresh())
		c.add_child(cb2)
	# support preview (without lobbying, which nobody sees before the vote)
	c.add_child(UI.title(tr("COUNCIL_SUPPORT")))
	var stances := _stances(proposals)
	var chosen: Array = []
	for e: Dictionary in ev:
		if _picked.has(str(e["id"])):
			chosen.append(e)
	var vit := Council.final_vitality_term(Game.state.vitality, r.bal) if final else 0.0
	var prev := Council.vote(r.council_members(), stances, r._member_trusts(), chosen, {}, Game.db["council"]["topic_relations"], vit, r.bal)
	c.add_child(_support_bars(prev))
	c.add_child(UI.muted(tr("COUNCIL_LOBBY_HINT")))
	c.add_child(UI.hbox([UI.button(tr("COUNCIL_PRESENT"), present, true), UI.button(tr("COUNCIL_SKIP"), _skip)]))


func _stances(proposals: Array) -> Dictionary:
	if final:
		return (Game.db["council"]["final"]["options"][_option] as Dictionary).duplicate()
	for p: Dictionary in proposals:
		if str(p["id"]) == _proposal:
			var st: Dictionary = (p["stance"] as Dictionary).duplicate()
			if str(p["by"]) == "player" and bool(Game.state.flags["minh_support"]):
				st["thay_minh"] = float(st.get("thay_minh", 0)) + 10.0
			return st
	return {}


static func _support_bars(res: Dictionary) -> GridContainer:
	var g := GridContainer.new()
	g.columns = 3
	var sup: Dictionary = res.get("supports", {})
	for mid: String in sup.keys():
		var v := float(sup[mid])
		g.add_child(UI.label(UI.npc_name(mid), 19))
		g.add_child(UI.bar(clampf(v, 0.0, 100.0), 100.0, UI.GOOD if v > 50.0 else UI.CORAL, 260))
		g.add_child(UI.label(str(roundi(v)), 19, UI.GOOD if v > 50.0 else UI.BAD))
	return g


func present() -> void:
	var r := Game.runner
	if final:
		_result = r.cmd_final_present({"option": _option, "evidence": _picked})
	else:
		_result = r.cmd_council_present({"proposal": _proposal, "evidence": _picked})
	closable = true
	if _result.is_empty():
		close()
		return
	refresh()


func _skip() -> void:
	var r := Game.runner
	_result = r.cmd_final_present({}) if final else r.cmd_council_present({})
	closable = true
	if _result.is_empty():
		close()
		return
	refresh()


## A session result: each proposal, yes votes, passed or not, with the members' support.
static func result_card(res: Dictionary) -> PanelContainer:
	var t := func(k: String) -> String: return TranslationServer.translate(k)
	var v := UI.vbox()
	v.add_child(UI.title(t.call("COUNCIL_RESULT") % int(res.get("day", Game.state.day))))
	if res.has("option"):
		v.add_child(UI.label(t.call("FINAL_" + str(res["option"]).to_upper()), 19))
	for one: Dictionary in res.get("results", []):
		var pid := str(one.get("proposal", "resort_final"))
		var name := pid
		for list: Variant in (Game.db["council"]["sessions"] as Dictionary).values():
			for p: Dictionary in list:
				if str(p["id"]) == pid:
					name = Locale.pick(p["name"])
		if pid == "resort_final":
			name = t.call("COUNCIL_RESORT")
		var passed := bool(one["passed"])
		v.add_child(UI.label("%s: %s (%d/5)" % [name, t.call("VOTE_PASSED") if passed else t.call("VOTE_FAILED"), int(one["yes"])], 20,
			UI.GOOD if passed else UI.BAD))
		v.add_child(_support_bars(one))
	return UI.card(v)


func auto_answer() -> void:
	var ps := Game.runner.strategy as PlayerStrategy
	if ps == null or ps.auto == null:
		_skip()
		return
	var pres: Dictionary
	if final:
		pres = ps.auto.on_final_vote(Game.runner)
		Game.runner.cmd_final_present(pres)
	else:
		pres = ps.auto.on_council(Game.runner, Game.state.day, Game.runner.session_proposals(Game.state.day))
		Game.runner.cmd_council_present(pres)
	closable = true
