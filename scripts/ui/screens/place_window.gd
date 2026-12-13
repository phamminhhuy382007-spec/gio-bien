class_name PlaceWindow
extends UiWindow
## What the player can do at a person or a place (GDD 8, 10.3, 2.6, 13):
## npc – feelings, survey, their quest; shop – visit, lend, festival, street card; competitor – observe
## the counter, unethical actions; observation – traffic count; service – consultancy report, town hall;
## bulletin – policies, impact estimate, lots.

const SURVEY_TOPICS := ["budget", "resort_opinion", "jobs", "environment", "education"]

var ui: UiRoot
var kind := ""
var id := ""
var _topic := "budget"
var _n := 5
var _q1 := 15000
var _q2 := 1000000
var _q6 := 300.0
var _q7: Array = []
var _est := 0
var _est_policy := ""
var _report_district := "old_market"
var _last := {}


static func create(root: UiRoot, place_kind: String, place_id: String) -> PlaceWindow:
	var w := PlaceWindow.new()
	w.ui = root
	w.kind = place_kind
	w.id = place_id
	w.wide = place_kind != "npc"
	w.title_text = w._title_for()
	return w


func _title_for() -> String:
	match kind:
		"npc":
			return UI.npc_name(id)
		"shop":
			return UI.name_of("shops", id)
		"competitor":
			return UI.name_of("competitors", id)
		"observation":
			return tr("PLACE_OBS_TITLE") % UI.name_of("districts", _obs_district())
		"bulletin":
			return tr("PLACE_BULLETIN_TITLE")
		"service":
			return tr("PLACE_REPORT_TITLE") if id == "report" else tr("PLACE_TOWN_HALL_TITLE")
	return id


func _ready() -> void:
	super._ready()
	if kind == "npc" and ui.meet_once("npc:" + id):
		var shop := _shop_of(id)
		if shop != "":
			Game.runner.cmd_meet_vendor(shop)


func _fill(c: VBoxContainer, _t: int) -> void:
	match kind:
		"npc":
			_npc(c)
		"shop":
			_shop(c)
		"competitor":
			_competitor(c)
		"observation":
			_observation(c)
		"bulletin":
			_bulletin(c)
		"service":
			if id == "report":
				_consult(c)
			else:
				_town_hall(c)


static func _shop_of(owner: String) -> String:
	for s: Dictionary in Game.db["shops"]["shops"]:
		if str(s["owner"]) == owner:
			return str(s["id"])
	return ""


func _can_spend_time(minutes: int) -> bool:
	if Game.phase != "running" or Game.minute + minutes > int(DayRunner.CLOSE_MIN) + 30:
		ui.hud.show_toast(tr("TOAST_NOT_NOW"))
		return false
	return true


# ---------------------------------------------------------------- person

var _line := ""


func _npc(c: VBoxContainer) -> void:
	if _line == "":
		var r := RandomNumberGenerator.new()
		r.seed = hash(id) + Game.state.day * 31 + Game.minute
		_line = Story.npc_line(Game.db, Game.state, id, r)
	var em: EmotionModel = Game.state.npcs.get(id)
	var info: Dictionary = Game.runner.idx["npcs"].get(id, {})
	var head := UI.hbox()
	var icon := TextureRect.new()
	icon.texture = EmotionIcons.texture(em.dominant() if em != null else "neutral")
	icon.custom_minimum_size = Vector2(56, 56)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	head.add_child(icon)
	var role := str(info.get("role", ""))
	var sub := tr("ROLE_" + role.to_upper())
	if info.has("interest"):
		sub += " · " + tr("TOPIC_" + str(info["interest"]).to_upper())
	head.add_child(UI.vbox([UI.label("“%s”" % _line, 20, UI.INK, true), UI.muted(sub)]))
	c.add_child(head)
	if em != null:
		var g := GridContainer.new()
		g.columns = 4
		for k: String in ["joy", "sadness", "anger", "fear", "trust"]:
			g.add_child(UI.label(tr("EMO_" + k.to_upper()), 18))
			g.add_child(UI.bar(em.get_value(k), 100.0, EmotionIcons.COLORS[k].darkened(0.1), 150))
		c.add_child(g)
	_quest_blocks(c)
	if id == "anh_quang":
		c.add_child(UI.button(tr("PLACE_OPEN_BANK"), func() -> void: close(); ui.toggle("bank"), true))
	if id == "ong_duc":
		for o: Dictionary in Game.state.offers:
			c.add_child(UI.muted(tr("PLACE_OFFER_LINE") % [int(o["day"]), UI.money(int(o["price"])), tr("OFFER_" + str(o["result"]).to_upper())]))
	# survey
	var box := UI.vbox()
	box.add_child(UI.title(tr("SURVEY_TITLE")))
	var d := _player_district()
	box.add_child(UI.muted(tr("SURVEY_HINT") % UI.name_of("districts", d)))
	var topics: Array = []
	for t: String in SURVEY_TOPICS:
		topics.append([t, tr("TOPIC_" + t.to_upper())])
	box.add_child(UI.hbox([UI.label(tr("SURVEY_TOPIC")), UI.option(topics, _topic, func(v: Variant) -> void: _topic = str(v)),
		UI.label(tr("SURVEY_PEOPLE")), UI.option([[5, "5"], [10, "10"], [20, "20"]], _n, func(v: Variant) -> void: _n = int(v))]))
	box.add_child(UI.button(tr("SURVEY_DO") % (_n * 10), _survey, true))
	if not _last.is_empty() and str(_last.get("kind", "")) == "survey":
		box.add_child(UI.label(NotebookWindow.evidence_line(_last), 19, UI.INK, true))
	c.add_child(UI.card(box))


func _player_district() -> String:
	var d := ui.world.map.district_at(ui.world.map.world_to_cell(ui.world.player.position))
	return d if d != "" else "old_market"


func _survey() -> void:
	if not _can_spend_time(_n * 10):
		return
	_last = Game.runner.cmd_survey(_player_district(), _n, _topic)
	_last["kind"] = "survey"
	Game.spend_minutes(_n * 10)
	refresh()


# ---------------------------------------------------------------- quests (GDD 2.6)

func _quest_blocks(c: VBoxContainer) -> void:
	for qd: Dictionary in Game.db["quests"]["quests"]:
		if str(qd["giver"]) != id:
			continue
		var qid := str(qd["id"])
		var st := str(Game.state.quests.get(qid, "locked"))
		if st == "locked":
			continue
		var box := UI.vbox()
		box.add_child(UI.title("%s · %s" % [Locale.pick(qd["name"]), tr("QSTATE_" + st.to_upper())]))
		box.add_child(UI.label(tr("QUEST_HINT_" + qid), 19, UI.INK, true))
		if st == "available":
			_quest_input(box, qid)
		c.add_child(UI.card(box, Color("e5f2ea")))


func _quest_input(box: VBoxContainer, qid: String) -> void:
	var r := Game.runner
	match qid:
		"Q1":
			box.add_child(UI.hbox([UI.label(tr("Q1_PRICE")), UI.spin(5000, 30000, 500, _q1, func(v: float) -> void: _q1 = int(v))]))
			box.add_child(UI.button(tr("QUEST_SUBMIT"), _submit.bind(qid, func() -> Variant: return _q1), true))
		"Q2":
			box.add_child(UI.hbox([UI.label(tr("Q2_AMOUNT")), UI.spin(100000, 3000000, 100000, _q2, func(v: float) -> void: _q2 = int(v), 180)]))
			box.add_child(UI.button(tr("QUEST_SUBMIT"), _submit.bind(qid, func() -> Variant: return _q2), true))
		"Q3", "Q4":
			box.add_child(UI.button(tr("QUEST_SUBMIT"), _submit.bind(qid, func() -> Variant: return null), true))
		"Q5":
			box.add_child(UI.hbox([UI.button(tr("Q5_COOP"), _submit.bind(qid, func() -> Variant: return "cooperate"), true),
				UI.button(tr("Q5_ALONE"), _submit.bind(qid, func() -> Variant: return "alone"))]))
		"Q6":
			box.add_child(UI.hbox([UI.label(tr("Q6_CUPS")), UI.spin(0, 5000, 10, _q6, func(v: float) -> void: _q6 = v)]))
			box.add_child(UI.button(tr("QUEST_SUBMIT"), _submit.bind(qid, func() -> Variant: return _q6), true))
		"Q7":
			if _q7.is_empty():
				for i in 7:
					_q7.append(Game.state.cash)
			var g := GridContainer.new()
			g.columns = 4
			for i in 7:
				var k := i
				g.add_child(UI.label(tr("HUD_DAY") % (Game.state.day + i + 1), 18))
				g.add_child(UI.spin(-20000000, 80000000, 50000, float(_q7[i]), func(v: float) -> void: _q7[k] = int(v), 170))
			box.add_child(g)
			box.add_child(UI.muted(tr("Q7_DATA") % UI.money(_avg_profit())))
			box.add_child(UI.button(tr("QUEST_SUBMIT"), _submit.bind(qid, func() -> Variant: return _q7.duplicate()), true))
		"Q8":
			var f: Dictionary = Game.state.festival
			var need := int(r.bal["festival"]["min_owners"])
			box.add_child(UI.label(tr("Q8_STATUS") % [(f["owners"] as Array).size(), need,
				tr("YES") if bool(f["budget_paid"]) else tr("NO"), tr("YES") if bool(f["permit"]) else tr("NO")], 19, UI.INK, true))
			box.add_child(UI.hbox([UI.button(tr("Q8_ASK"), func() -> void: r.cmd_festival_ask_owners(); refresh()),
				UI.button(tr("Q8_PAY") % UI.money(Festival.player_share((f["owners"] as Array).size(), r.bal)),
					func() -> void:
						if not r.cmd_festival_pay():
							ui.hud.show_toast(tr("TOAST_NO_CASH"))
						refresh(),
					false, not bool(f["budget_paid"]))]))


func _avg_profit() -> int:
	var h: Array = Game.state.history.slice(maxi(0, Game.state.history.size() - 7))
	var s := 0
	for e: Dictionary in h:
		s += int(e["profit"])
	return s / maxi(1, h.size())


func _submit(qid: String, value: Callable) -> void:
	var ok := Game.runner.cmd_complete_quest(qid, value.call())
	ui.notify(tr("QUEST_DONE") % qid if ok else tr("QUEST_NOT_YET"))
	refresh()


# ---------------------------------------------------------------- vendor shop

func _shop(c: VBoxContainer) -> void:
	var r := Game.runner
	var sd: Dictionary = r.idx["shops"][id]
	var st: Dictionary = Game.state.shops[id]
	var owner := str(sd["owner"])
	var open := bool(st["open"])
	c.add_child(UI.label(tr("SHOP_OWNER") % [UI.npc_name(owner), UI.name_of("districts", str(sd["district"]))]))
	c.add_child(UI.label(tr("SHOP_OPEN") if open else tr("SHOP_CLOSED"), 20, UI.GOOD if open else UI.BAD))
	c.add_child(UI.hbox([UI.label(tr("SHOP_TRUST")), UI.bar(Game.state.trust_of(owner), 100.0, EmotionIcons.COLORS["trust"])]))
	var goods: Array = []
	for p: Dictionary in Game.db["products"]["products"]:
		if str(p["supplier"]) == id:
			goods.append(Locale.pick(p["name"]))
	if not goods.is_empty():
		c.add_child(UI.muted(tr("SHOP_SUPPLIES") % ", ".join(goods)))
	if bool(sd.get("borrowed_from_grandma", false)):
		c.add_child(UI.muted(tr("SHOP_GRANDMA")))
	if not open:
		return
	var acts := UI.hbox()
	acts.add_child(UI.button(tr("SHOP_VISIT"), func() -> void:
		if ui.meet_once("shop:" + id):
			r.cmd_meet_vendor(id)
			ui.hud.show_toast(tr("SHOP_VISITED") % UI.npc_name(owner))
		else:
			ui.hud.show_toast(tr("SHOP_ALREADY"))
		refresh(), true))
	var amt := int(r.bal["shops"]["loan_amount"])
	acts.add_child(UI.button(tr("SHOP_LEND") % UI.money(amt), func() -> void:
		if r.cmd_lend_vendor(id):
			ui.notify(tr("SHOP_LENT") % [UI.money(amt), UI.npc_name(owner)])
		else:
			ui.hud.show_toast(tr("TOAST_NO_CASH"))
		refresh(), false, Game.state.cash >= amt))
	c.add_child(acts)
	c.add_child(UI.muted(tr("SHOP_LEND_HINT")))
	if bool(Game.state.flags["street_card"]):
		c.add_child(UI.label(tr("SHOP_CARD_IN") if bool(st["street_card"]) else tr("SHOP_CARD_OUT")))
		c.add_child(UI.button(tr("SHOP_CARD_INVITE"), func() -> void: r.cmd_street_card_join(); refresh()))
	if bool(Game.state.festival["started"]) and not bool(Game.state.festival["happened"]):
		var joined := (Game.state.festival["owners"] as Array).has(id)
		c.add_child(UI.label(tr("SHOP_FEST_IN") if joined else tr("SHOP_FEST_OUT")))
		if not joined:
			c.add_child(UI.button(tr("Q8_ASK"), func() -> void: r.cmd_festival_ask_owners(); refresh()))


# ---------------------------------------------------------------- rival

func _competitor(c: VBoxContainer) -> void:
	var r := Game.runner
	var cd: Dictionary = r.idx["competitors"][id]
	var cs: Dictionary = Game.state.competitors[id]
	c.add_child(UI.label(tr("SHOP_OWNER") % [UI.npc_name(str(cd["owner"])), UI.name_of("districts", str(cd["district"]))]))
	if bool(cs["closed"]):
		c.add_child(UI.label(tr("SHOP_CLOSED"), 20, UI.BAD))
		return
	if not bool(cs["open"]):
		c.add_child(UI.label(tr("RIVAL_NOT_OPEN") % int(cd["open_day"])))
		return
	c.add_child(UI.button(tr("RIVAL_OBSERVE"), func() -> void:
		if _can_spend_time(30):
			_last = r.cmd_observe(id)
			_last["kind"] = "observe"
			Game.spend_minutes(30)
			refresh(), true))
	var obs := {}
	for o: Dictionary in Game.state.research["observations"]:
		if str(o["competitor"]) == id:
			obs = o
	if not obs.is_empty():
		c.add_child(UI.muted(tr("RIVAL_SEEN") % int(obs["day"])))
		var rows: Array = []
		for pid: String in obs["menu"]:
			var mine := int(Game.state.prices.get(pid, 0)) if Game.state.menu.has(pid) else 0
			rows.append([UI.name_of("products", pid), UI.money(int(obs["prices"][pid])), UI.money(mine) if mine > 0 else "—"])
		c.add_child(UI.table([tr("COL_ITEM"), tr("COL_THEIR_PRICE"), tr("COL_MY_PRICE")], rows))
		c.add_child(UI.label(tr("RIVAL_CUSTOMERS") % int(obs["customers"]) + ("   " + tr("RIVAL_PRICE_WAR") if bool(obs["price_war"]) else "")))
	var dirty := UI.vbox()
	dirty.add_child(UI.muted(tr("Q_DIRTY_HINT")))
	for u: Dictionary in Game.db["tactics"]["unethical"]:
		var uid := str(u["id"])
		dirty.add_child(UI.button(Locale.pick(u["name"]), func() -> void:
			var res := r.cmd_unethical(id, uid)
			ui.notify(tr("Q_DIRTY_CAUGHT") if bool(res.get("caught", false)) else tr("Q_DIRTY_DONE"))
			refresh()))
	c.add_child(UI.card(dirty, Color("f6e0dc")))


# ---------------------------------------------------------------- research places

func _obs_district() -> String:
	for o: Dictionary in ui.world.map.observation_points:
		if str(o["id"]) == id:
			return str(o["district"])
	return "old_market"


func _observation(c: VBoxContainer) -> void:
	var d := _obs_district()
	c.add_child(UI.label(tr("OBS_HINT"), 19, UI.INK, true))
	c.add_child(UI.button(tr("OBS_COUNT"), func() -> void:
		if _can_spend_time(60):
			_last = Game.runner.cmd_traffic_count(d)
			Game.spend_minutes(60)
			refresh(), true))
	var rows: Array = []
	for t: Dictionary in Game.state.research["traffic"]:
		if str(t["district"]) == d:
			rows.append(NotebookWindow.traffic_row(t))
	if not rows.is_empty():
		c.add_child(NotebookWindow.traffic_table(rows))


func _consult(c: VBoxContainer) -> void:
	var cost := int(Game.runner.bal["research"]["report_cost"])
	c.add_child(UI.label(tr("REPORT_HINT") % UI.money(cost), 19, UI.INK, true))
	var ds: Array = []
	for d: Dictionary in Game.db["districts"]["districts"]:
		ds.append([str(d["id"]), Locale.pick(d["name"])])
	c.add_child(UI.hbox([UI.option(ds, _report_district, func(v: Variant) -> void: _report_district = str(v)),
		UI.button(tr("REPORT_BUY") % UI.money(cost), func() -> void:
			if Game.state.cash < cost:
				ui.hud.show_toast(tr("TOAST_NO_CASH"))
				return
			Game.runner.cmd_buy_report(_report_district)
			refresh(), true)]))
	for rep: Dictionary in Game.state.research["reports"]:
		c.add_child(NotebookWindow.report_card(rep))


func _town_hall(c: VBoxContainer) -> void:
	var r := Game.runner
	var days: Array = r.bal["time"]["council_days"]
	c.add_child(UI.label(tr("HALL_SCHEDULE") % ", ".join(days.map(func(x: Variant) -> String: return str(int(x)))), 19, UI.INK, true))
	var next := -1
	for d: Variant in days:
		if int(d) >= Game.state.day:
			next = int(d)
			break
	if next > 0:
		c.add_child(UI.title(tr("HALL_NEXT") % next))
		for p: Dictionary in r.session_proposals(next):
			c.add_child(UI.label("• %s (%s)" % [Locale.pick(p["name"]), tr("BY_" + str(p["by"]).to_upper())]))
		if r.community_trust() < float(r.bal["council"]["player_proposal_trust"]):
			c.add_child(UI.muted(tr("HALL_TRUST_NEEDED") % [roundi(r.community_trust()), int(r.bal["council"]["player_proposal_trust"])]))
	c.add_child(UI.title(tr("HALL_MEMBERS")))
	for m: Dictionary in r.council_members():
		c.add_child(UI.hbox([UI.label("%s · %s" % [UI.npc_name(str(m["id"])), tr("TOPIC_" + str(m["interest"]).to_upper())]),
			UI.spacer(), UI.bar(Game.state.trust_of(str(m["id"])), 100.0, EmotionIcons.COLORS["trust"], 160)]))
	for res: Dictionary in Game.state.council_results:
		c.add_child(CouncilWindow.result_card(res))


func _bulletin(c: VBoxContainer) -> void:
	var r := Game.runner
	var s := Game.state
	c.add_child(UI.title(tr("BULLETIN_POLICIES")))
	var est_ids: Array = []
	for p: Dictionary in s.policies:
		if int(p["announce_day"]) > s.day:
			continue
		var pid := str(p["id"])
		var state_key := "POL_ACTIVE" if int(p["effective_day"]) <= s.day else "POL_SOON"
		var line := "%s · %s" % [UI.name_of("policies", pid), tr(state_key) % int(p["effective_day"])]
		if str(p.get("district", "")) != "":
			line += " · " + UI.name_of("districts", str(p["district"]))
		c.add_child(UI.label(line, 19))
		c.add_child(UI.muted(tr("POLICY_DESC_" + pid.to_upper())))
		if ["min_wage", "tax_percent", "power_price", "plastic_limit"].has(pid) and not est_ids.has(pid):
			est_ids.append([pid, UI.name_of("policies", pid)])
	if est_ids.is_empty():
		c.add_child(UI.muted(tr("BULLETIN_NONE")))
	else:
		if _est_policy == "":
			_est_policy = str(est_ids[0][0])
		var box := UI.vbox()
		box.add_child(UI.title(tr("ESTIMATE_TITLE")))
		box.add_child(UI.muted(tr("ESTIMATE_HINT")))
		box.add_child(UI.hbox([UI.option(est_ids, _est_policy, func(v: Variant) -> void: _est_policy = str(v)),
			UI.spin(-2000000, 2000000, 1000, _est, func(v: float) -> void: _est = int(v), 180),
			UI.button(tr("ESTIMATE_SEND"), func() -> void:
				var ok := r.cmd_policy_estimate(_est_policy, float(_est))
				ui.notify(tr("ESTIMATE_OK") if ok else tr("ESTIMATE_OFF") % UI.money(roundi(r.policy_true_cost_change(_est_policy))))
				refresh(), true)]))
		c.add_child(UI.card(box))
	c.add_child(UI.title(tr("BULLETIN_LOTS") % s.lots))
	for t: Dictionary in s.tactic_log:
		if ["grab_lot", "bogo"].has(str(t["tactic"])):
			c.add_child(UI.muted(tr("BULLETIN_NEWS") % [int(t["day"]), UI.name_of("competitors", str(t["competitor"])), UI.name_of("tactics", str(t["tactic"]))]))
