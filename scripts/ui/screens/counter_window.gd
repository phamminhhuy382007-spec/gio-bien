class_name CounterWindow
extends UiWindow
## Counter (GDD 18, 9): stock orders with supplier choice (city wholesaler / local vendor), prices with
## the margin shown at once, staff (shifts, hire, fire), quick report of today.

var ui: UiRoot
var _qty := {}


static func create(root: UiRoot) -> CounterWindow:
	var w := CounterWindow.new()
	w.ui = root
	w.title_text = TranslationServer.translate("COUNTER_TITLE")
	w.tab_keys = ["CT_STOCK", "CT_PRICES", "CT_STAFF", "CT_REPORT"]
	return w


func _fill(c: VBoxContainer, t: int) -> void:
	if Game.state.sold:
		c.add_child(UI.label(tr("CT_SOLD"), 20, UI.INK, true))
		return
	match t:
		0:
			_stock(c)
		1:
			_prices(c)
		2:
			_staff(c)
		3:
			_report(c)


func _stock(c: VBoxContainer) -> void:
	var s := Game.state
	var r := Game.runner
	c.add_child(UI.muted(tr("CT_STOCK_HINT")))
	var g := GridContainer.new()
	g.columns = 6
	for h: String in ["COL_ITEM", "COL_HAVE", "COL_SUPPLIER", "COL_UNIT_COST", "COL_QTY", ""]:
		g.add_child(UI.label(tr(h) if h != "" else "", 17, UI.MUTED))
	for pid: String in s.menu:
		var local := bool(s.supplier_local.get(pid, false))
		var p: Dictionary = r.idx["products"][pid]
		g.add_child(UI.label(UI.name_of("products", pid)))
		var shelf := int(p["shelf_days"])
		g.add_child(UI.label("%d  (%s)" % [Inventory.count(s.inventory, pid), tr("CT_SHELF") % shelf if shelf > 0 else tr("CT_SHELF_DAY")], 18))
		g.add_child(UI.option([[false, tr("SUP_CITY")], [true, tr("SUP_LOCAL") % _supplier_name(str(p["supplier"]))]], local,
			func(v: Variant) -> void: r.cmd_set_supplier(pid, bool(v)); refresh()))
		g.add_child(UI.label(UI.money(r.unit_cost(pid, local))))
		var q := int(_qty.get(pid, 20))
		g.add_child(UI.spin(0, 300, 5, q, func(v: float) -> void: _qty[pid] = int(v), 120))
		g.add_child(UI.button(tr("CT_ORDER"), func() -> void:
			var n := int(_qty.get(pid, 20))
			if r.cmd_order(pid, n, local):
				ui.hud.show_toast(tr("CT_ORDERED") % [n, UI.name_of("products", pid)])
			else:
				ui.hud.show_toast(tr("TOAST_NO_CASH"))
			refresh(), true))
	c.add_child(g)
	c.add_child(UI.muted(tr("CT_LOCAL_HINT")))
	# equipment for policies
	var eq := UI.hbox()
	eq.add_child(UI.check(tr("CT_PAPER_CUPS"), bool(s.flags["paper_cups"]), func(on: bool) -> void: r.cmd_paper_cups(on)))
	if bool(s.flags["pos_machine"]):
		eq.add_child(UI.label(tr("CT_POS_HAVE"), 19, UI.GOOD))
	else:
		var cost := int(r.bal["inspection"]["pos_cost"])
		eq.add_child(UI.button(tr("CT_POS_BUY") % UI.money(cost), func() -> void:
			if s.cash >= cost:
				r.buy_pos()
			refresh(), false, s.cash >= cost))
	c.add_child(eq)


func _supplier_name(sup: String) -> String:
	if Game.runner.idx["shops"].has(sup):
		return UI.name_of("shops", sup)
	return UI.npc_name(sup)


func _prices(c: VBoxContainer) -> void:
	var s := Game.state
	var r := Game.runner
	c.add_child(UI.muted(tr("CT_PRICE_HINT")))
	var rival := {}
	for o: Dictionary in s.research["observations"]:
		for pid: String in o["prices"].keys():
			rival[pid] = "%s %s (%s)" % [UI.name_of("competitors", str(o["competitor"])), UI.money(int(o["prices"][pid])), tr("HUD_DAY") % int(o["day"])]
	var g := GridContainer.new()
	g.columns = 5
	for h: String in ["COL_ITEM", "COL_PRICE", "COL_MARGIN", "COL_REF", "COL_RIVAL_SEEN"]:
		g.add_child(UI.label(tr(h), 17, UI.MUTED))
	for pid: String in s.menu:
		var p: Dictionary = r.idx["products"][pid]
		var uc := r.unit_cost(pid, bool(s.supplier_local.get(pid, false)))
		var price := int(s.prices[pid])
		g.add_child(UI.label(UI.name_of("products", pid)))
		var margin_l := UI.label(UI.pct(Economy.margin(price, uc)))
		_color_margin(margin_l, Economy.margin(price, uc))
		g.add_child(UI.spin(5000, 100000, 1000, price, func(v: float) -> void:
			r.cmd_set_price(pid, int(v))
			var m := Economy.margin(int(v), uc)
			margin_l.text = UI.pct(m)
			_color_margin(margin_l, m), 150))
		g.add_child(margin_l)
		g.add_child(UI.label(UI.money(int(p["ref_price"])), 18, UI.MUTED))
		g.add_child(UI.label(str(rival.get(pid, "—")), 17, UI.MUTED))
	c.add_child(g)


func _color_margin(l: Label, m: float) -> void:
	l.add_theme_color_override("font_color", UI.BAD if m < 0.2 else (UI.WARN if m < 0.4 else UI.GOOD))


func _staff(c: VBoxContainer) -> void:
	var s := Game.state
	var r := Game.runner
	var g := GridContainer.new()
	g.columns = 6
	for h: String in ["COL_NAME", "COL_SKILL", "COL_WAGE", "COL_MOOD", "COL_SHIFT", ""]:
		g.add_child(UI.label(tr(h) if h != "" else "", 17, UI.MUTED))
	for st: Dictionary in s.staff:
		var sid := str(st["id"])
		var d: Dictionary = r.idx["staff"][sid]
		var mood := s.npc("staff_" + sid).mood()
		g.add_child(UI.label(str(d["name"]) + (" ⚠" if int(st["quit_day"]) >= 0 else "")))
		g.add_child(UI.label(str(int(st["skill"]))))
		g.add_child(UI.label(UI.money(roundi(float(d["wage"]) * float(st["wage_mult"])))))
		g.add_child(UI.bar(mood, 100.0, UI.GOOD if mood >= 50 else (UI.WARN if mood >= 25 else UI.BAD), 120))
		var shifts: Array = [["morning", tr("SHIFT_MORNING")], ["afternoon", tr("SHIFT_AFTERNOON")], ["both", tr("SHIFT_BOTH")]]
		if bool(d["afternoon_only"]):
			shifts = [["afternoon", tr("SHIFT_AFTERNOON")]]
		g.add_child(UI.option(shifts, str(st["shift"]), func(v: Variant) -> void: r.cmd_set_shift(sid, str(v)); refresh()))
		g.add_child(UI.button(tr("CT_FIRE"), func() -> void: r.cmd_fire(sid); refresh(), false, s.staff.size() > 1))
	c.add_child(g)
	c.add_child(UI.muted(tr("CT_SHIFT_HINT")))
	c.add_child(UI.title(tr("CT_HIRE_TITLE")))
	var hired: Array = s.staff.map(func(x: Dictionary) -> String: return str(x["id"]))
	for d2: Dictionary in Game.db["staff"]["staff"]:
		var sid2 := str(d2["id"])
		if hired.has(sid2):
			continue
		var tags: Array = [tr("CT_SKILL") % int(d2["skill"]), UI.money(int(d2["wage"])) + tr("CT_PER_DAY"), tr("TEMPER_" + str(d2["temperament"]).to_upper())]
		if bool(d2["local"]):
			tags.append(tr("CT_LOCAL"))
		if bool(d2["afternoon_only"]):
			tags.append(tr("SHIFT_AFTERNOON"))
		c.add_child(UI.hbox([UI.vbox([UI.label(str(d2["name"])), UI.muted(", ".join(tags) + " · " + Locale.pick(d2["note"]))]), UI.spacer(),
			UI.button(tr("CT_HIRE"), func() -> void: r.cmd_hire(sid2); refresh(), true, s.staff.size() < int(r.bal["staff"]["max_staff"]))]))


func _report(c: VBoxContainer) -> void:
	var s := Game.state
	var td := s.today
	c.add_child(UI.label(tr("CT_TODAY") % [UI.money(int(td["revenue"])), int(td["customers"])], 20))
	var lost: Dictionary = td["lost"]
	c.add_child(UI.muted(tr("CT_LOST") % [int(lost["price"]), int(lost["stockout"]), int(lost["wait"])]))
	c.add_child(UI.muted(tr("CT_SPENT") % UI.money(Game.runner.total_expense())))
	if not s.history.is_empty():
		var h: Dictionary = s.history[-1]
		c.add_child(UI.label(tr("CT_YESTERDAY") % [UI.money(int(h["revenue"])), int(h["customers"]), UI.signed_money(int(h["profit"]))], 19))
	var rep := UI.vbox()
	for seg: Dictionary in Game.db["segments"]["segments"]:
		var v := float(s.reputation.get(str(seg["id"]), 0))
		rep.add_child(UI.hbox([UI.label(Locale.pick(seg["name"]), 18), UI.spacer(), UI.bar(v, 100.0, UI.TEAL, 240), UI.label(str(roundi(v)), 18)]))
	c.add_child(UI.title(tr("CT_REPUTATION")))
	c.add_child(rep)
	c.add_child(UI.label(tr("CT_QUALITY") % roundi(s.quality * 100.0), 19))
