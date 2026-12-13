class_name PlanWindow
extends UiWindow
## Weekly plan (GDD 11): 1–2 target segments (with the data the player collected next to them),
## up to 2 actions, targets suggested from last week (not pre-filled), a reason from the data held.

const ACTIONS := ["add_item", "upgrade", "flyers", "social", "delivery", "training", "paper_cups", "local_all"]
const REASONS := ["last_week_sales", "survey_data", "traffic_data", "rival_data", "report_data", "guess"]

var ui: UiRoot
var pend: Dictionary
var segs: Array = []
var acts: Array = []          # action dictionaries
var targets := {"revenue": 0, "customers": 0, "profit": 0, "vitality": 0}
var reason := "guess"
var _new_kind := "add_item"
var _new_item := ""
var _new_district := "old_market"
var _new_staff := ""


static func create(root: UiRoot, pending: Dictionary) -> PlanWindow:
	var w := PlanWindow.new()
	w.ui = root
	w.pend = pending
	w.closable = false
	w.title_text = TranslationServer.translate("PLAN_TITLE") % int(pending.get("week", 1))
	return w


func _fill(c: VBoxContainer, _t: int) -> void:
	var s := Game.state
	var r := Game.runner
	# last week's review, if one was just made
	if not s.plans.is_empty() and (s.plans[-1] as Dictionary).has("accuracy") and int(s.plans[-1].get("reviewed_shown", 0)) == 0:
		c.add_child(UI.title(tr("REVIEW_TITLE")))
		c.add_child(plan_card(s.plans[-1]))
	# segments
	c.add_child(UI.title(tr("PLAN_SEGMENTS")))
	var counts := _survey_counts()
	var g := GridContainer.new()
	g.columns = 2
	for seg: Dictionary in Game.db["segments"]["segments"]:
		var sid := str(seg["id"])
		var cb := UI.check(Locale.pick(seg["name"]), segs.has(sid), _toggle_seg.bind(sid))
		cb.disabled = not segs.has(sid) and segs.size() >= 2
		g.add_child(cb)
		g.add_child(UI.muted(tr("PLAN_SEG_DATA") % [int(counts.get(sid, 0)), Locale.pick(seg["cares"])], false))
	c.add_child(g)
	# actions
	c.add_child(UI.title(tr("PLAN_ACTIONS") % int(r.bal["plan"]["action_limit"])))
	for i in acts.size():
		var k := i
		c.add_child(UI.hbox([UI.label("• " + action_text(acts[i])), UI.spacer(), UI.button(tr("BTN_REMOVE"), func() -> void: acts.remove_at(k); refresh())]))
	if acts.size() < int(r.bal["plan"]["action_limit"]):
		var kinds: Array = []
		for a: String in ACTIONS:
			kinds.append([a, tr("ACT_" + a.to_upper()) + _cost_text(a)])
		var row := UI.hbox([UI.option(kinds, _new_kind, func(v: Variant) -> void: _new_kind = str(v); refresh())])
		match _new_kind:
			"add_item":
				var items: Array = []
				for p: Dictionary in Game.db["products"]["products"]:
					if not s.menu.has(str(p["id"])):
						items.append([str(p["id"]), Locale.pick(p["name"])])
				if not items.is_empty():
					if _new_item == "" or not s.menu.has(_new_item) and items.filter(func(x: Array) -> bool: return x[0] == _new_item).is_empty():
						_new_item = str(items[0][0])
					row.add_child(UI.option(items, _new_item, func(v: Variant) -> void: _new_item = str(v)))
			"flyers":
				var ds: Array = []
				for d: Dictionary in Game.db["districts"]["districts"]:
					ds.append([str(d["id"]), Locale.pick(d["name"])])
				row.add_child(UI.option(ds, _new_district, func(v: Variant) -> void: _new_district = str(v)))
			"training":
				var st: Array = []
				for x: Dictionary in s.staff:
					st.append([str(x["id"]), UI.name_of("staff", str(x["id"]))])
				if not st.is_empty():
					if _new_staff == "":
						_new_staff = str(st[0][0])
					row.add_child(UI.option(st, _new_staff, func(v: Variant) -> void: _new_staff = str(v)))
		row.add_child(UI.button(tr("BTN_ADD"), _add_action, true))
		c.add_child(row)
	c.add_child(UI.muted(tr("PLAN_COST") % [UI.money(_plan_cost()), UI.money(s.cash)]))
	# targets
	c.add_child(UI.title(tr("PLAN_TARGETS")))
	var last := _last_week()
	c.add_child(UI.muted(tr("PLAN_LAST_WEEK") % [UI.money(int(last["revenue"])), int(last["customers"]), UI.money(int(last["profit"]))]))
	var tg := GridContainer.new()
	tg.columns = 2
	for key: String in ["revenue", "customers", "profit"]:
		tg.add_child(UI.label(tr("TARGET_" + key.to_upper())))
		var step := 1 if key == "customers" else 50000
		var lo := -20000000 if key == "profit" else 0
		tg.add_child(UI.spin(lo, 100000000, step, float(targets[key]), func(v: float) -> void: targets[key] = int(v), 200))
	if r.act() >= 2:
		tg.add_child(UI.label(tr("TARGET_VITALITY")))
		if int(targets["vitality"]) == 0:
			targets["vitality"] = roundi(s.vitality)
		tg.add_child(UI.spin(0, 100, 1, float(targets["vitality"]), func(v: float) -> void: targets["vitality"] = int(v), 200))
	c.add_child(tg)
	# reason
	var rs: Array = []
	for k: String in _reasons_available():
		rs.append([k, tr("REASON_" + k.to_upper())])
	c.add_child(UI.hbox([UI.label(tr("PLAN_REASON")), UI.option(rs, reason, func(v: Variant) -> void: reason = str(v))]))
	c.add_child(UI.hbox([UI.button(tr("PLAN_SUBMIT"), submit, true), UI.button(tr("PLAN_SKIP"), _skip)]))


func _cost_text(a: String) -> String:
	var ac: Dictionary = Game.runner.bal["actions"]
	if ac.has(a) and int(ac[a]) > 0:
		return " (%s)" % UI.money(int(ac[a]))
	return ""


func _plan_cost() -> int:
	var ac: Dictionary = Game.runner.bal["actions"]
	var t := 0
	for a: Dictionary in acts:
		t += int(ac.get(str(a["kind"]), 0))
	return t


static func action_text(a: Dictionary) -> String:
	var t := TranslationServer.translate("ACT_" + str(a["kind"]).to_upper())
	if a.has("item"):
		t += ": " + UI.name_of("products", str(a["item"]))
	if a.has("district"):
		t += ": " + UI.name_of("districts", str(a["district"]))
	if a.has("staff"):
		t += ": " + UI.name_of("staff", str(a["staff"]))
	return t


func _toggle_seg(on: bool, sid: String) -> void:
	if on and not segs.has(sid) and segs.size() < 2:
		segs.append(sid)
	elif not on:
		segs.erase(sid)
	refresh()


func _add_action() -> void:
	var a := {"kind": _new_kind}
	match _new_kind:
		"add_item":
			if _new_item == "" or Game.state.menu.has(_new_item):
				return
			a["item"] = _new_item
		"flyers":
			a["district"] = _new_district
		"training":
			if _new_staff == "":
				return
			a["staff"] = _new_staff
	acts.append(a)
	refresh()


func _survey_counts() -> Dictionary:
	var out := {}
	for e: Dictionary in Game.state.research["evidence"]:
		for sg: String in (e.get("segments", {}) as Dictionary).keys():
			out[sg] = int(out.get(sg, 0)) + int(e["segments"][sg])
	return out


func _last_week() -> Dictionary:
	var h: Array = Game.state.history.slice(maxi(0, Game.state.history.size() - 7))
	var out := {"revenue": 0, "customers": 0, "profit": 0}
	for e: Dictionary in h:
		out["revenue"] = int(out["revenue"]) + int(e["revenue"])
		out["customers"] = int(out["customers"]) + int(e["customers"])
		out["profit"] = int(out["profit"]) + int(e["profit"])
	if h.size() > 0 and h.size() < 7:
		for k: String in out.keys():
			out[k] = int(out[k]) * 7 / h.size()
	return out


## Only reasons backed by data the player has (GDD 11.4).
func _reasons_available() -> Array:
	var s := Game.state
	var out: Array = []
	if not s.history.is_empty():
		out.append("last_week_sales")
	if not (s.research["evidence"] as Array).is_empty():
		out.append("survey_data")
	if not (s.research["traffic"] as Array).is_empty():
		out.append("traffic_data")
	if not (s.research["observations"] as Array).is_empty():
		out.append("rival_data")
	if not (s.research["reports"] as Array).is_empty():
		out.append("report_data")
	out.append("guess")
	if not out.has(reason):
		reason = str(out[0])
	return out


func submit() -> void:
	var t := {"revenue": int(targets["revenue"]), "customers": int(targets["customers"]), "profit": int(targets["profit"])}
	if Game.runner.act() >= 2:
		t["vitality"] = int(targets["vitality"])
	Game.runner.resolve_plan({"segments": segs, "actions": acts, "targets": t, "reason": reason})
	closable = true
	close()


func _skip() -> void:
	Game.runner.resolve_plan({"segments": [], "actions": [], "targets": {}, "reason": ""})
	closable = true
	close()


func auto_answer() -> void:
	var ps := Game.runner.strategy as PlayerStrategy
	var p: Variant = ps.auto_answer(Game.runner, pend) if ps != null else {}
	Game.runner.resolve_plan(p if p is Dictionary else {})
	closable = true


## A plan with its review (targets vs actual, accuracy, quality, comments).
static func plan_card(p: Dictionary) -> PanelContainer:
	var tr_ := func(k: String) -> String: return TranslationServer.translate(k)
	var v := UI.vbox()
	v.add_child(UI.label(tr_.call("PLAN_CARD_HEAD") % [int(p["week"]), int(p["start_day"]), int(p["end_day"])], 20))
	var segs_txt: Array = []
	for sg: String in p.get("segments", []):
		segs_txt.append(UI.name_of("segments", sg))
	var acts_txt: Array = []
	for a: Dictionary in p.get("actions", []):
		acts_txt.append(action_text(a))
	v.add_child(UI.muted(tr_.call("PLAN_CARD_BODY") % [", ".join(segs_txt) if not segs_txt.is_empty() else "—",
		", ".join(acts_txt) if not acts_txt.is_empty() else "—", UI.money(int(p.get("cost", 0)))]))
	var targets: Dictionary = p.get("targets", {})
	var actual: Dictionary = p.get("actual", {})
	var rows: Array = []
	for k: String in ["revenue", "customers", "profit", "vitality"]:
		if not targets.has(k) and not actual.has(k):
			continue
		var money := k == "revenue" or k == "profit"
		var fmt := func(x: Variant) -> String: return UI.money(int(x)) if money else str(roundi(float(x)))
		rows.append([tr_.call("TARGET_" + k.to_upper()), fmt.call(targets[k]) if targets.has(k) else "—", fmt.call(actual[k]) if actual.has(k) else "—"])
	if not rows.is_empty():
		v.add_child(UI.table([tr_.call("COL_WHAT"), tr_.call("COL_TARGET"), tr_.call("COL_ACTUAL")], rows))
	if p.has("accuracy"):
		v.add_child(UI.label(tr_.call("PLAN_SCORES") % [roundi(float(p["accuracy"])), int(p.get("quality", 0))], 19))
		for cm: Dictionary in p.get("comments", []):
			var val: Variant = cm.get("value", 0)
			var txt: String = tr_.call(str(cm["key"]))
			if txt.contains("%s"):
				txt = txt % (UI.money(int(val)) if str(cm["key"]) == "REVIEW_LOSS" else str(roundi(float(val))))
			v.add_child(UI.label("• " + txt, 18, UI.INK, true))
	return UI.card(v)
