class_name StartWindow
extends UiWindow
## On launch with a saved game: continue it or start a new one.

var ui: UiRoot


static func create(root: UiRoot) -> StartWindow:
	var w := StartWindow.new()
	w.ui = root
	w.wide = false
	w.closable = false
	w.title_text = TranslationServer.translate("START_TITLE")
	return w


func _fill(c: VBoxContainer, _t: int) -> void:
	var s := Game.state
	c.add_child(UI.muted(tr("START_SAVED") % [str(s.flags.get("player_name", "")), s.day, Game.clock_text()]))
	c.add_child(UI.button(tr("START_CONTINUE"), func() -> void:
		closable = true
		close(), true))
	c.add_child(UI.button(tr("SET_NEW_GAME"), func() -> void:
		closable = true
		close()
		ui.new_game(0)))


func auto_answer() -> void:
	closable = true
