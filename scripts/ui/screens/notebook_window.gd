class_name NotebookWindow
extends UiWindow
## Notebook (GDD 8, 16, 11): research notebook / grandma's notebook / quests / letters / plans.
## The research notebook only shows what the player collected: evidence with mean and 95% interval,
## sample warnings, traffic per hour of counting, rival table with the day seen, reports, price test.

var ui: UiRoot
var _ab_item := "ca_phe_sua"
var _ab_result := {}


static func create(root: UiRoot) -> NotebookWindow:
	var w := NotebookWindow.new()
	w.ui = root
	w.title_text = TranslationServer.translate("NB_TITLE")
	w.tab_keys = ["NB_RESEARCH", "NB_GRANDMA", "NB_QUESTS", "NB_LETTERS", "NB_PLANS"]
	return w


func _fill(c: VBoxContainer, t: int) -> void:
	match t:
		0:
			_research(c)
		1:
			_grandma(c)
		2:
			_quests(c)
		3:
			_letters(c)
		4:
			_plans(c)


# ---------------------------------------------------------------- helpers shared with other panels

static func evidence_line(e: Dictionary) -> String:
	var topic := str(e["topic"])
	var val := float(e["value"])
	var txt: String
	if topic == "budget":
		txt = UI.money(roundi(val))
		if e.has("half_width"):
			txt += " ± " + UI.money(roundi(float(e["half_width"])))
	else:
		txt = UI.pct(val)
		if e.has("half_width"):
			txt += " ± " + UI.pct(float(e["half_width"]))
	var where := tr_s("NB_MIXED") if str(e["district"]) == "mixed" else UI.name_of("districts", str(e["district"]))
	var line := tr_s("NB_EVIDENCE_LINE") % [tr_s("TOPIC_" + topic.to_upper()), where, int(e["n"]), txt, int(e["day"])]
	for w: String in e.get("warnings", []):
		line += "  ⚠ " + tr_s("WARN_" + w.to_upper())
	return line


static func tr_s(k: String) -> String:
	return TranslationServer.translate(k)


static func traffic_row(t: Dictionary) -> Array:
	var counts: Dictionary = t["counts"]
	var total := 0
	var row: Array = [tr_s("HUD_DAY") % int(t["day"]), UI.name_of("districts", str(t["district"]))]
	for seg: String in ["student", "office", "family", "tourist", "worker"]:
		row.append(str(int(counts.get(seg, 0))))
		total += int(counts.get(seg, 0))
	row.append(str(total))
	return row


static func traffic_table(rows: Array) -> GridContainer:
	var head: Array = [tr_s("COL_DAY"), tr_s("COL_DISTRICT")]
	for seg: String in ["student", "office", "family", "tourist", "worker"]:
		head.append(UI.name_of("segments", seg).split(" ")[0])
	head.append(tr_s("COL_TOTAL"))
	return UI.table(head, rows)


static func report_card(rep: Dictionary) -> PanelContainer:
	var v := UI.vbox()
	v.add_child(UI.label(tr_s("REPORT_LINE") % [UI.name_of("districts", str(rep["district"])), int(rep["day"])], 19))
	var parts: Array = []
	for seg: String in (rep["population"] as Dictionary).keys():
		parts.append("%s %d" % [UI.name_of("segments", seg), roundi(float(rep["population"][seg]))])
	v.add_child(UI.muted(", ".join(parts)))
	return UI.card(v)


# ---------------------------------------------------------------- research notebook

func _research(c: VBoxContainer) -> void:
	var s := Game.state
	var r := Game.runner
	c.add_child(UI.title(tr("NB_EVIDENCE")))
	var ev: Array = s.research["evidence"]
	if ev.is_empty():
		c.add_child(UI.muted(tr("NB_EMPTY")))
	for e: Dictionary in ev:
		var ok := Research.is_valid_evidence(e)
		c.add_child(UI.label(("✓ " if ok else "· ") + evidence_line(e), 18, UI.INK if ok else UI.MUTED, true))
	# pool surveys of one topic
	var topics := {}
	for e: Dictionary in ev:
		if str(e.get("kind", "")) == "survey":
			topics[str(e["topic"])] = int(topics.get(str(e["topic"]), 0)) + 1
	var pool := UI.hbox()
	for t: String in topics.keys():
		if int(topics[t]) >= 2:
			pool.add_child(UI.button(tr("NB_POOL") % tr("TOPIC_" + t.to_upper()), func() -> void: r.cmd_pool_evidence(t); refresh()))
	if pool.get_child_count() > 0:
		c.add_child(UI.muted(tr("NB_POOL_HINT")))
		c.add_child(pool)
	# traffic
	var traffic: Array = s.research["traffic"]
	c.add_child(UI.title(tr("NB_TRAFFIC")))
	if traffic.is_empty():
		c.add_child(UI.muted(tr("NB_TRAFFIC_EMPTY")))
	else:
		var rows: Array = []
		var totals: Array = []
		var labels: Array = []
		for t: Dictionary in traffic:
			var row := traffic_row(t)
			rows.append(row)
			totals.append(float(row[-1]))
			labels.append("%d·%s" % [int(t["day"]), UI.name_of("districts", str(t["district"])).left(4)])
		c.add_child(traffic_table(rows))
		c.add_child(Chart.make("bar", [{"name": tr("NB_PEOPLE_PER_HOUR"), "values": totals, "color": UI.TEAL}], labels, 180))
	# rivals
	c.add_child(UI.title(tr("NB_RIVALS")))
	var obs: Array = s.research["observations"]
	if obs.is_empty():
		c.add_child(UI.muted(tr("NB_RIVALS_EMPTY")))
	else:
		var rows2: Array = []
		for o: Dictionary in obs:
			var items: Array = []
			for pid: String in o["menu"]:
				items.append("%s %s" % [UI.name_of("products", pid), UI.money(int(o["prices"][pid]))])
			rows2.append([tr("HUD_DAY") % int(o["day"]), UI.name_of("competitors", str(o["competitor"])), str(int(o["customers"])),
				UI.label(", ".join(items), 17, UI.INK, true)])
		c.add_child(UI.table([tr("COL_DAY"), tr("COL_RIVAL"), tr("COL_CUSTOMERS"), tr("COL_MENU")], rows2))
	# reports
	if not (s.research["reports"] as Array).is_empty():
		c.add_child(UI.title(tr("NB_REPORTS")))
		for rep: Dictionary in s.research["reports"]:
			c.add_child(report_card(rep))
	# price test
	c.add_child(UI.title(tr("NB_PRICE_TEST")))
	c.add_child(UI.muted(tr("NB_PRICE_TEST_HINT")))
	var items2: Array = []
	for pid: String in s.menu:
		items2.append([pid, UI.name_of("products", pid)])
	if not s.menu.has(_ab_item) and not s.menu.is_empty():
		_ab_item = str(s.menu[0])
	c.add_child(UI.hbox([UI.option(items2, _ab_item, func(v: Variant) -> void: _ab_item = str(v); _ab_result = {}; refresh()),
		UI.button(tr("NB_COMPARE"), func() -> void:
			_ab_result = r.cmd_ab_test(_ab_item)
			if _ab_result.is_empty():
				ui.hud.show_toast(tr("NB_NEED_TWO_PRICES"))
			refresh(), true)]))
	var rows3: Array = []
	for row: Dictionary in r.price_test_rows(_ab_item).slice(-7):
		rows3.append([tr("HUD_DAY") % int(row["day"]), UI.money(int(row["price"])), str(int(row["sold"])), str(int(row["customers"]))])
	if not rows3.is_empty():
		c.add_child(UI.table([tr("COL_DAY"), tr("COL_PRICE"), tr("COL_SOLD"), tr("COL_CUSTOMERS")], rows3))
	if not _ab_result.is_empty():
		var a: Dictionary = _ab_result["a"]
		var b: Dictionary = _ab_result["b"]
		c.add_child(UI.label(tr("NB_AB_RESULT") % [UI.money(int(a["price"])), int(a["sold"]), UI.money(int(b["price"])), int(b["sold"])], 19, UI.INK, true))
		for k: String in _ab_result["confounders"]:
			c.add_child(UI.label("⚠ " + tr("CONFOUND_" + k.to_upper()), 18, UI.WARN, true))
		if (_ab_result["confounders"] as Array).is_empty():
			c.add_child(UI.muted(tr("CONFOUND_NONE")))


# ---------------------------------------------------------------- grandma's notebook

func _grandma(c: VBoxContainer) -> void:
	var s := Game.state
	c.add_child(UI.muted(tr("NB_GRANDMA_HINT") % [s.concepts.size(), (Game.db["concepts"]["concepts"] as Array).size(), s.knowledge_points]))
	var g := GridContainer.new()
	g.columns = 2
	for e: Dictionary in Game.db["concepts"]["concepts"]:
		var cid := str(e["id"])
		var open := s.concepts.has(cid)
		g.add_child(UI.label(cid, 18, UI.MUTED))
		g.add_child(UI.label(Locale.pick(e["name"]) if open else tr("NB_LOCKED") % tr("UNLOCK_" + cid), 19, UI.INK if open else UI.MUTED, true))
	c.add_child(g)


# ---------------------------------------------------------------- quests

func _quests(c: VBoxContainer) -> void:
	var s := Game.state
	for qd: Dictionary in Game.db["quests"]["quests"]:
		var qid := str(qd["id"])
		var st := str(s.quests.get(qid, "locked"))
		var v := UI.vbox()
		v.add_child(UI.label("%s · %s" % [Locale.pick(qd["name"]), tr("QSTATE_" + st.to_upper())], 20,
			UI.GOOD if st == "done" else (UI.BAD if st == "failed" else UI.INK)))
		if st == "locked":
			v.add_child(UI.muted(tr("QUEST_FROM_DAY") % int(qd["available_day"])))
		else:
			v.add_child(UI.muted(tr("QUEST_GIVER") % UI.npc_name(str(qd["giver"]))))
			v.add_child(UI.label(tr("QUEST_HINT_" + qid), 18, UI.INK, true))
		c.add_child(UI.card(v, Color("e5f2ea") if st == "available" else UI.CARD))


# ---------------------------------------------------------------- letters

func _letters(c: VBoxContainer) -> void:
	var s := Game.state
	if s.letters.is_empty():
		c.add_child(UI.muted(tr("NB_NO_LETTERS")))
	for n: Variant in s.letters:
		var L := Story.letter(Game.db, s, int(n))
		var nn := int(n)
		c.add_child(UI.card(UI.hbox([UI.vbox([UI.title(tr("LETTER_TITLE") % nn), UI.muted(str(L["title"]))]),
			UI.button(tr("LETTER_READ"), func() -> void: ui.open(LetterWindow.create(ui, nn)), true)])))


# ---------------------------------------------------------------- plans

func _plans(c: VBoxContainer) -> void:
	var s := Game.state
	if s.plans.is_empty():
		c.add_child(UI.muted(tr("NB_NO_PLANS")))
	for p: Dictionary in s.plans:
		c.add_child(PlanWindow.plan_card(p))
