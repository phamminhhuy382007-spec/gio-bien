class_name SettingsWindow
extends UiWindow
## Settings (GDD 18): language, graphics, controls, text speed, seed, player code; save and new game.

var ui: UiRoot
var _seed := 0


static func create(root: UiRoot) -> SettingsWindow:
	var w := SettingsWindow.new()
	w.ui = root
	w.wide = false
	w.title_text = TranslationServer.translate("SET_TITLE")
	return w


func _fill(c: VBoxContainer, _t: int) -> void:
	var g := GridContainer.new()
	g.columns = 2
	g.add_child(UI.label(tr("SET_LANGUAGE")))
	g.add_child(UI.option([["vi", tr("LANG_VI")], ["en", tr("LANG_EN")]], Locale.current(), func(v: Variant) -> void:
		Locale.set_language(str(v))
		ui.relabel()
		set_title(tr("SET_TITLE"))
		refresh()))
	g.add_child(UI.label(tr("SET_GRAPHICS")))
	g.add_child(UI.option([[0, tr("GFX_LOW")], [1, tr("GFX_MEDIUM")], [2, tr("GFX_HIGH")]], Settings.graphics_level, func(v: Variant) -> void:
		ui.hud.graphics_changed.emit(int(v))))
	g.add_child(UI.label(tr("SET_CONTROLS")))
	g.add_child(UI.option([[false, tr("SET_MOUSE")], [true, tr("SET_TOUCH")]], Settings.touch_controls, func(v: Variant) -> void:
		Settings.touch_controls = bool(v)
		Settings.save_settings()
		ui.hud.refresh()))
	g.add_child(UI.label(tr("SET_TEXT_SPEED")))
	g.add_child(UI.option([[0.5, tr("SPEED_SLOW")], [1.0, tr("SPEED_NORMAL")], [2.0, tr("SPEED_FAST")]], Settings.text_speed, func(v: Variant) -> void:
		Settings.text_speed = float(v)
		Settings.save_settings()))
	g.add_child(UI.label(tr("SET_PLAYER_CODE")))
	var code := LineEdit.new()
	code.text = Settings.player_code
	code.placeholder_text = tr("SET_PLAYER_CODE_HINT")
	code.custom_minimum_size = Vector2(240, UI.BTN_H - 6)
	code.text_changed.connect(func(t: String) -> void:
		Settings.player_code = t.strip_edges().left(24)
		Settings.save_settings())
	g.add_child(code)
	g.add_child(UI.label(tr("SET_SEED")))
	if _seed == 0:
		_seed = Settings.seed_value
	g.add_child(UI.spin(0, 999999, 1, _seed, func(v: float) -> void: _seed = int(v), 180))
	c.add_child(g)
	c.add_child(UI.muted(tr("SET_SEED_HINT") % Game.state.seed_value))
	c.add_child(UI.hbox([UI.button(tr("SET_SAVE"), func() -> void:
		Game.save_now(SaveSystem.MANUAL_PATH)
		ui.hud.show_toast(tr("SET_SAVED"))),
		UI.button(tr("SET_LOAD"), func() -> void:
			if Game.load_game(SaveSystem.MANUAL_PATH):
				close()
				ui.reset_after_load()
			else:
				ui.hud.show_toast(tr("SET_NO_SAVE")))]))
	c.add_child(UI.button(tr("EXPORT_BUTTON"), func() -> void:
		ui.open(ExportWindow.create(ui, Exporter.export_all(Game.state)))))
	c.add_child(UI.button(tr("SET_NEW_GAME"), func() -> void:
		Settings.seed_value = _seed
		Settings.save_settings()
		close()
		ui.new_game(_seed), true))
	c.add_child(UI.muted(tr("SET_KEYS")))
