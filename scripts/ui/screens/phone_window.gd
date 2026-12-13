class_name PhoneWindow
extends UiWindow
## Phone (GDD 18): online reviews (fake ones look alike), news, bank (GDD 9.4), messages.

var ui: UiRoot
var _repay := 1000000
var _pkg := "A"
var _amount := 2000000
var _loan_pay := 500000


static func create(root: UiRoot, start_tab: int) -> PhoneWindow:
	var w := PhoneWindow.new()
	w.ui = root
	w.tab = start_tab
	w.title_text = TranslationServer.translate("PHONE_TITLE")
	w.tab_keys = ["PH_REVIEWS", "PH_NEWS", "PH_BANK", "PH_MESSAGES"]
	return w


func _fill(c: VBoxContainer, t: int) -> void:
	match t:
		0:
			_reviews(c)
		1:
			_news(c)
		2:
			_bank(c)
		3:
			_messages(c)


# ---------------------------------------------------------------- reviews

static func stars(v: float) -> String:
	var n := clampi(roundi(1.0 + v / 25.0), 1, 5)
	return "★".repeat(n) + "☆".repeat(5 - n)


func _reviews(c: VBoxContainer) -> void:
	var s := Game.state
	c.add_child(UI.title(tr("PH_MY_SHOP")))
	var avg := 0.0
	for k: String in s.reputation.keys():
		avg += float(s.reputation[k])
	avg /= maxf(1.0, s.reputation.size())
	c.add_child(UI.label("%s  %.1f" % [stars(avg), 1.0 + avg / 25.0], 22, UI.WARN))
	# reviews: one per segment from its reputation, plus fake ones after a fake-review attack
	var rows: Array = []
	for t: Dictionary in s.tactic_log:
		if str(t["tactic"]) == "fake_review":
			for i in 3:
				rows.append({"day": int(t["day"]), "stars": 1, "text": tr("REVIEW_FAKE"), "who": tr("REVIEW_ANON") % (100 + i)})
	for seg: Dictionary in Game.db["segments"]["segments"]:
		var v := float(s.reputation.get(str(seg["id"]), 0.0))
		var band := "GOOD" if v >= 60 else ("MID" if v >= 35 else "BAD")
		rows.append({"day": s.day, "stars": clampi(roundi(1.0 + v / 25.0), 1, 5), "text": tr("REVIEW_%s_%s" % [band, str(seg["id"]).to_upper()]),
			"who": Locale.pick(seg["name"])})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["day"]) > int(b["day"]))
	for rv: Dictionary in rows.slice(0, 10):
		c.add_child(UI.card(UI.vbox([UI.label("%s  ·  %s  ·  %s" % ["★".repeat(int(rv["stars"])) + "☆".repeat(5 - int(rv["stars"])), str(rv["who"]), tr("HUD_DAY") % int(rv["day"])], 18, UI.WARN),
			UI.label(str(rv["text"]), 19, UI.INK, true)])))
	c.add_child(UI.muted(tr("PH_REVIEW_HINT")))
	c.add_child(UI.title(tr("PH_RIVALS")))
	for cid: String in s.competitors.keys():
		var cs: Dictionary = s.competitors[cid]
		if not bool(cs["open"]) and not bool(cs["closed"]):
			continue
		var rep: Dictionary = cs["reputation"]
		var a := 0.0
		for k: String in rep.keys():
			a += float(rep[k])
		a /= maxf(1.0, rep.size())
		c.add_child(UI.label("%s  %s%s" % [UI.name_of("competitors", cid), stars(a), "  (" + tr("SHOP_CLOSED") + ")" if bool(cs["closed"]) else ""], 19))


# ---------------------------------------------------------------- news

func _news(c: VBoxContainer) -> void:
	var s := Game.state
	var items: Array = []
	for p: Dictionary in s.policies:
		if int(p["announce_day"]) <= s.day:
			items.append([int(p["announce_day"]), tr("NEWS_POLICY") % [UI.name_of("policies", str(p["id"])), int(p["effective_day"])]])
	for t: Dictionary in s.tactic_log:
		if ["bogo", "grab_lot", "price_war", "report"].has(str(t["tactic"])):
			items.append([int(t["day"]), tr("NEWS_TACTIC") % [UI.name_of("competitors", str(t["competitor"])), UI.name_of("tactics", str(t["tactic"]))]])
	for h: Dictionary in s.history:
		for sid: String in h.get("closed_today", []):
			var nm := UI.name_of("shops", sid) if Game.runner.idx["shops"].has(sid) else UI.name_of("competitors", sid)
			items.append([int(h["day"]), tr("NEWS_CLOSED") % nm])
	for cid: String in s.competitors.keys():
		var od := int(Game.runner.idx["competitors"][cid]["open_day"])
		if od > 1 and od <= s.day:
			items.append([od, tr("NEWS_OPENED") % UI.name_of("competitors", cid)])
	for res: Dictionary in s.council_results:
		items.append([int(res["day"]), tr("NEWS_COUNCIL") % int(res["day"])])
	for o: Dictionary in s.offers:
		items.append([int(o["day"]), tr("NEWS_OFFER") % UI.money(int(o["price"]))])
	if bool(s.festival["happened"]):
		items.append([24, tr("NEWS_FESTIVAL")])
	items.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) > int(b[0]))
	if items.is_empty():
		c.add_child(UI.muted(tr("NEWS_NONE")))
	for it: Array in items:
		c.add_child(UI.hbox([UI.label(tr("HUD_DAY") % int(it[0]), 18, UI.MUTED), UI.label(str(it[1]), 19, UI.INK, true)]))


# ---------------------------------------------------------------- bank

func _bank(c: VBoxContainer) -> void:
	var s := Game.state
	var r := Game.runner
	var b: Dictionary = r.bal
	if not s.concepts.has("C14"):
		s.concepts.append("C14")  # opening the bank screen unlocks compound interest (GDD 16.1)
	c.add_child(UI.title(tr("BANK_DEBT") % [UI.money(s.debt), int(b["time"]["final_day"])]))
	c.add_child(UI.muted(tr("BANK_DEBT_RATE") % [snappedf(float(b["debt"]["daily_interest"]) * 100.0, 0.01), UI.money(Bank.daily_debt_interest(s.debt, float(b["debt"]["daily_interest"])))]))
	c.add_child(UI.hbox([UI.label(tr("BANK_REPAY")), UI.spin(100000, 30000000, 100000, _repay, func(v: float) -> void: _repay = int(v), 200),
		UI.button(tr("BANK_REPAY_BTN"), func() -> void:
			var paid := r.cmd_repay_debt(_repay)
			ui.hud.show_toast(tr("BANK_PAID") % UI.money(paid) if paid > 0 else tr("TOAST_NO_CASH"))
			refresh(), true)]))
	if bool(s.flags["restructure_unlocked"]):
		c.add_child(UI.label(tr("BANK_RESTRUCTURE") % [roundi(float(b["bank"]["restructure_min_paid"]) * 100.0), int(b["bank"]["restructure_min_vitality"])], 19, UI.GOOD, true))
	else:
		c.add_child(UI.muted(tr("BANK_RESTRUCTURE_LOCKED")))
	# loans
	c.add_child(UI.title(tr("BANK_LOANS")))
	if s.loans.is_empty():
		c.add_child(UI.muted(tr("BANK_NO_LOANS")))
	for i in s.loans.size():
		var l: Dictionary = s.loans[i]
		var k := i
		c.add_child(UI.hbox([UI.label(tr("BANK_LOAN_LINE") % [str(l["pkg"]), UI.money(int(l["principal"])), UI.money(int(l["balance"])), int(l["day_taken"])], 19),
			UI.spacer(), UI.spin(100000, 20000000, 100000, _loan_pay, func(v: float) -> void: _loan_pay = int(v), 170),
			UI.button(tr("BANK_REPAY_BTN"), func() -> void: r.cmd_repay_loan(k, _loan_pay); refresh())]))
	# new loan with comparison
	c.add_child(UI.title(tr("BANK_NEW")))
	var pk: Array = []
	for p: String in (b["bank"]["packages"] as Dictionary).keys():
		var pd: Dictionary = b["bank"]["packages"][p]
		pk.append([p, tr("BANK_PKG") % [p, snappedf(float(pd["rate"]) * 100.0, 0.01), tr("BANK_COMPOUND") if bool(pd["compound"]) else tr("BANK_SIMPLE")]])
	c.add_child(UI.hbox([UI.option(pk, _pkg, func(v: Variant) -> void: _pkg = str(v); refresh()),
		UI.spin(500000, int(b["bank"]["loan_limit"]), 500000, _amount, func(v: float) -> void: _amount = int(v); refresh(), 200)]))
	var table := Bank.comparison_table(_amount, b)
	var rows: Array = []
	for p: String in table.keys():
		var row: Dictionary = table[p]
		rows.append([p, UI.money(int(row[7])), UI.money(int(row[14])), UI.money(int(row[28]))])
	c.add_child(UI.table([tr("BANK_COL_PKG"), tr("BANK_COL_7"), tr("BANK_COL_14"), tr("BANK_COL_28")], rows))
	var can := Bank.can_borrow(_pkg, _amount, s.loans, b, bool(s.flags["support_active"]), r.last_plan_quality())
	if _pkg == "C" and not can:
		c.add_child(UI.muted(tr("BANK_C_RULE")))
	c.add_child(UI.button(tr("BANK_TAKE") % [UI.money(_amount), _pkg], func() -> void:
		if r.cmd_take_loan(_pkg, _amount):
			ui.notify(tr("BANK_TAKEN") % [UI.money(_amount), _pkg])
		refresh(), true, can))


# ---------------------------------------------------------------- messages

func _messages(c: VBoxContainer) -> void:
	if ui.notes.is_empty():
		c.add_child(UI.muted(tr("PH_NO_MESSAGES")))
	for i in range(ui.notes.size() - 1, maxi(-1, ui.notes.size() - 60), -1):
		var e: Dictionary = ui.notes[i]
		c.add_child(UI.hbox([UI.label(tr("HUD_DAY") % int(e["day"]), 18, UI.MUTED),
			UI.label(str(e["text"]), 19, UI.INK if bool(e["read"]) else UI.TEAL.darkened(0.3), true)]))
	ui.mark_read.call_deferred()
