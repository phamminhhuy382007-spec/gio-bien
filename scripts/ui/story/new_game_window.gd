class_name NewGameWindow
extends UiWindow
## Start of a game (GDD 2.1): the player's name and one of 4 outfit colours.

const OUTFITS := [Color("#3fb0a3"), Color("#e2694b"), Color("#5b7fd6"), Color("#e0b23c")]

var ui: UiRoot
var _name := ""
var _outfit := 0


static func create(root: UiRoot) -> NewGameWindow:
	var w := NewGameWindow.new()
	w.ui = root
	w.wide = false
	w.closable = false
	w.title_text = TranslationServer.translate("NEW_TITLE")
	return w


func _fill(c: VBoxContainer, _t: int) -> void:
	c.add_child(UI.muted(tr("NEW_HINT")))
	var name_edit := LineEdit.new()
	name_edit.placeholder_text = tr("NEW_NAME_HINT")
	name_edit.text = _name
	name_edit.max_length = 16
	name_edit.custom_minimum_size = Vector2(320, UI.BTN_H)
	name_edit.text_changed.connect(func(t: String) -> void: _name = t.strip_edges())
	c.add_child(UI.hbox([UI.label(tr("NEW_NAME")), name_edit]))
	var row := UI.hbox([UI.label(tr("NEW_OUTFIT"))])
	for k in OUTFITS.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2(UI.BTN_H + 8, UI.BTN_H + 8)
		b.add_theme_stylebox_override("normal", UI.sb(OUTFITS[k], 26, 4, UI.INK if k == _outfit else Color(0, 0, 0, 0)))
		b.add_theme_stylebox_override("hover", UI.sb(OUTFITS[k].lightened(0.15), 26, 4, UI.INK))
		b.pressed.connect(func() -> void: _outfit = k; refresh())
		row.add_child(b)
	c.add_child(row)
	c.add_child(UI.button(tr("NEW_START"), _start, true))


func _start() -> void:
	Game.state.flags["player_name"] = _name if _name != "" else tr("NEW_DEFAULT_NAME")
	Game.state.flags["outfit"] = _outfit
	ui.world.apply_outfit()
	closable = true
	close()


func auto_answer() -> void:
	_start()
