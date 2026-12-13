class_name ReportWindow
extends UiWindow
## End-of-day report (GDD 18): profit and loss, cash and profit charts, customers by segment, why
## customers were lost, Town Vitality and its parts. The quiz and the weekly plan follow it.

var ui: UiRoot
var sm: Dictionary


static func create(root: UiRoot, summary: Dictionary) -> ReportWindow:
	var w := ReportWindow.new()
	w.ui = root
	w.sm = summary
	w.title_text = TranslationServer.translate("REPORT_TITLE") % int(summary.get("day", 0))
	w.tab_keys = ["REP_MONEY", "REP_CUSTOMERS", "REP_TOWN"]
	return w


func _fill(c: VBoxContainer, t: int) -> void:
	if sm.is_empty():
		c.add_child(UI.muted(tr("REP_NONE")))
		return
	match t:
		0:
			_money(c)
		1:
			_customers(c)
		2:
			_town(c)
	c.add_child(UI.button(tr("REP_CONTINUE"), close, true))


func _money(c: VBoxContainer) -> void:
	var profit := int(sm["profit"])
	c.add_child(UI.label(tr("REP_PROFIT") % UI.signed_money(profit), 26, UI.color_for(profit)))
	var rows: Array = [[tr("REP_REVENUE"), UI.money(int(sm["revenue"]))]]
	var inc: Dictionary = sm.get("income_by", {})
	for k: String in inc.keys():
		rows.append([tr("INC_" + k.to_upper()), "+" + UI.money(int(inc[k]))])
	var ex: Dictionary = sm.get("expense_by", {})
	for k: String in ex.keys():
		rows.append([tr("EXP_" + k.to_upper()), "−" + UI.money(int(ex[k]))])
	if int(sm.get("repay", 0)) > 0:
		rows.append([tr("REP_REPAID"), "−" + UI.money(int(sm["repay"]))])
	rows.append([tr("REP_CASH"), "%s → %s" % [UI.money(int(sm["cash_start"])), UI.money(int(sm["cash"]))]])
	rows.append([tr("HUD_DEBT"), UI.money(int(sm["debt"]))])
	c.add_child(UI.table([tr("COL_WHAT"), tr("COL_AMOUNT")], rows))
	if int(sm.get("spoiled", 0)) > 0:
		c.add_child(UI.label(tr("REP_SPOILED") % int(sm["spoiled"]), 19, UI.WARN))
	var cash: Array = []
	var prof: Array = []
	var labels: Array = []
	for h: Dictionary in Game.state.history:
		cash.append(float(h["cash"]))
		prof.append(float(h["profit"]))
		labels.append(str(int(h["day"])))
	c.add_child(Chart.make("line", [{"name": tr("REP_CASH_LINE"), "values": cash, "color": UI.TEAL}], labels, 200, true))
	c.add_child(Chart.make("bar", [{"name": tr("REP_PROFIT_BARS"), "values": prof, "color": UI.GOOD}], labels, 180, true))


func _customers(c: VBoxContainer) -> void:
	c.add_child(UI.label(tr("REP_SERVED") % int(sm["customers"]), 22))
	var bs: Dictionary = sm.get("by_segment", {})
	var vals: Array = []
	var labels: Array = []
	for seg: Dictionary in Game.db["segments"]["segments"]:
		vals.append(float(bs.get(str(seg["id"]), 0)))
		labels.append(Locale.pick(seg["name"]).split(" ")[0])
	c.add_child(Chart.make("bar", [{"name": tr("REP_BY_SEGMENT"), "values": vals, "color": UI.TEAL}], labels, 180))
	var lost: Dictionary = sm.get("lost", {})
	var total_lost := 0
	for k: String in lost.keys():
		total_lost += int(lost[k])
	c.add_child(UI.title(tr("REP_LOST") % total_lost))
	for k: String in ["price", "stockout", "wait"]:
		var n := int(lost.get(k, 0))
		c.add_child(UI.hbox([UI.label(tr("LOST_" + k.to_upper()), 19), UI.spacer(), UI.label(str(n), 19, UI.BAD if n > 0 else UI.INK),
			UI.bar(n, maxf(1.0, total_lost), UI.CORAL, 200)]))
	var sold: Dictionary = sm.get("sold", {})
	if not sold.is_empty():
		var parts: Array = []
		for pid: String in sold.keys():
			parts.append("%s %d" % [UI.name_of("products", pid), int(sold[pid])])
		c.add_child(UI.muted(tr("REP_SOLD") % ", ".join(parts)))


func _town(c: VBoxContainer) -> void:
	var v := float(sm["vitality"])
	c.add_child(UI.hbox([UI.label(tr("REP_VITALITY") % roundi(v), 22), UI.bar(v, 100.0, UI.GOOD, 300)]))
	var parts: Dictionary = sm.get("vitality_parts", {})
	for k: String in parts.keys():
		var mx := 12.0 if k == "open_shops" else (200.0 if k == "tourists" else 100.0)
		c.add_child(UI.hbox([UI.label(tr("VPART_" + str(k).to_upper()), 19), UI.spacer(), UI.label(str(roundi(float(parts[k]))), 19),
			UI.bar(float(parts[k]), mx, UI.TEAL, 200)]))
	var vals: Array = []
	var labels: Array = []
	for h: Dictionary in Game.state.history:
		vals.append(float(h["vitality"]))
		labels.append(str(int(h["day"])))
	c.add_child(Chart.make("line", [{"name": tr("REP_VITALITY_LINE"), "values": vals, "color": UI.GOOD}], labels, 180))
	c.add_child(UI.label(tr("REP_OPEN_SHOPS") % int(sm["open_shops"]), 19))
	if str(sm.get("event", "")) != "":
		c.add_child(UI.muted(tr("REP_EVENT") % [UI.name_of("events", str(sm["event"])), tr("EVOPT_" + str(sm["event_choice"]).to_upper())]))
	for n: Variant in sm.get("notes", []):
		var txt := str(n)
		if txt.begins_with("inspection:"):
			var rs: Array = []
			for k: String in txt.substr(11).split(",", false):
				rs.append(tr("INSPECT_" + k.to_upper()))
			txt = tr("REP_INSPECTION") % (", ".join(rs) if not rs.is_empty() else tr("INSPECT_OK"))
		c.add_child(UI.label(txt, 19, UI.WARN, true))
