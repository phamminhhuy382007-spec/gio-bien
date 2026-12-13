class_name EndWindow
extends UiWindow
## End screen (GDD 18): the ending, score and rank, how the debt ended, ethics, town, concepts learned.
## The ending scene plays before this window; letter 8 and the epilogue are here. Data export (GDD 19).

var ui: UiRoot


static func create(root: UiRoot) -> EndWindow:
	var w := EndWindow.new()
	w.ui = root
	w.closable = false
	w.title_text = TranslationServer.translate("END_TITLE")
	return w


func _fill(c: VBoxContainer, _t: int) -> void:
	var s := Game.state
	var name := s.ending
	for e: Dictionary in Game.db["endings"]["endings"]:
		if str(e["id"]) == s.ending:
			name = Locale.pick(e["name"])
	c.add_child(UI.label("%s · %s" % [s.ending, name], 30))
	c.add_child(UI.label(tr("END_SCORE") % [roundi(s.final_score), s.rank], 24, UI.TEAL.darkened(0.2)))
	var ep := UI.vbox()
	for line: String in Story.epilogue(Game.db, s):
		ep.add_child(UI.label(line, 19, UI.INK, true))
	c.add_child(UI.card(ep))
	c.add_child(UI.button(tr("END_LETTER"), func() -> void: ui.open(LetterWindow.create(ui, 8)), true))
	var rows: Array = [
		[tr("END_PROFIT"), UI.signed_money(s.cumulative_profit)],
		[tr("END_DEBT"), tr("DEBT_" + (s.debt_status if s.debt_status != "" else "open").to_upper())],
		[tr("HUD_VITALITY"), str(roundi(s.vitality))],
		[tr("END_KNOWLEDGE"), str(s.knowledge_points)],
		[tr("END_ETHICS"), str(s.ethics_score)],
		[tr("END_RESORT"), tr("RESORT_" + (s.resort_result if s.resort_result != "" else "as_is").to_upper())],
		[tr("END_FESTIVAL"), tr("YES") if bool(s.festival["happened"]) else tr("NO")],
	]
	c.add_child(UI.table([tr("COL_WHAT"), tr("COL_RESULT")], rows))
	c.add_child(UI.title(tr("END_CONCEPTS") % s.concepts.size()))
	var names: Array = []
	for cid: Variant in s.concepts:
		names.append(UI.concept_name(str(cid)))
	c.add_child(UI.label(", ".join(names), 18, UI.INK, true))
	var vals: Array = []
	var labels: Array = []
	for h: Dictionary in s.history:
		vals.append(float(h["cash"]))
		labels.append(str(int(h["day"])))
	c.add_child(Chart.make("line", [{"name": tr("REP_CASH_LINE"), "values": vals, "color": UI.TEAL}], labels, 180, true))
	c.add_child(UI.button(tr("EXPORT_BUTTON"), func() -> void:
		ui.open(ExportWindow.create(ui, Exporter.export_all(Game.state)))))
	c.add_child(UI.button(tr("END_AGAIN"), func() -> void:
		closable = true
		close()
		ui.new_game(0), true))
