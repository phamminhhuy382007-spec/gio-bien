class_name DebugWindow
extends UiWindow
## Debug tools (GDD 22, Mốc 4), only in debug builds (F9): jump to a day, set Vitality and cash,
## force an ending, open any letter or scene.

var ui: UiRoot
var _day := 8
var _vit := 70.0
var _cash := 30000000


static func create(root: UiRoot) -> DebugWindow:
	var w := DebugWindow.new()
	w.ui = root
	w.wide = false
	w.title_text = "Debug"
	return w


func _fill(c: VBoxContainer, _t: int) -> void:
	var s := Game.state
	c.add_child(UI.muted("day %d · cash %s · vitality %.1f · ending %s" % [s.day, UI.money(s.cash), s.vitality, s.ending]))
	c.add_child(UI.hbox([UI.label("Day"), UI.spin(s.day + 1, 28, 1, maxi(_day, s.day + 1), func(v: float) -> void: _day = int(v)),
		UI.button("Jump", func() -> void: close(); Game.debug_jump(_day))]))
	c.add_child(UI.hbox([UI.label("Vitality"), UI.spin(0, 100, 1, _vit, func(v: float) -> void: _vit = v),
		UI.button("Set", func() -> void: s.vitality = _vit; ui.hud.refresh(); refresh())]))
	c.add_child(UI.hbox([UI.label("Cash"), UI.spin(-5000000, 100000000, 500000, _cash, func(v: float) -> void: _cash = int(v), 220),
		UI.button("Set", func() -> void: s.cash = _cash; ui.hud.refresh(); refresh())]))
	var row := UI.hbox([UI.label("Ending")])
	for e: String in ["E1", "E2", "E3", "E4", "E5"]:
		row.add_child(UI.button(e, func() -> void: close(); Game.debug_force_ending(e)))
	c.add_child(row)
	var lr := UI.hbox([UI.label("Letter")])
	for n in range(1, 9):
		lr.add_child(UI.button(str(n), func() -> void: close(); ui.open(LetterWindow.create(ui, n))))
	c.add_child(lr)
	var sr := UI.hbox([UI.label("Scene")])
	for k: String in ["opening", "act2", "act3", "act4", "festival", "offer_0"]:
		sr.add_child(UI.button(k, func() -> void: close(); ui.open(SceneWindow.create(ui, k, Story.scene_panels(Game.db, k)))))
	c.add_child(sr)
