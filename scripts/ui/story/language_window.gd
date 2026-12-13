class_name LanguageWindow
extends UiWindow
## First launch (GDD 18, Mốc 5): pick the language. Can be changed later in Settings.

var ui: UiRoot


static func create(root: UiRoot) -> LanguageWindow:
	var w := LanguageWindow.new()
	w.ui = root
	w.wide = false
	w.closable = false
	w.title_text = "Ngôn ngữ · Language"
	return w


func _fill(c: VBoxContainer, _t: int) -> void:
	c.add_child(UI.button("Tiếng Việt", _pick.bind("vi"), true))
	c.add_child(UI.button("English", _pick.bind("en"), true))


func _pick(lang: String) -> void:
	Locale.set_language(lang)
	Settings.locale = lang
	Settings.save_settings()
	ui.relabel()
	closable = true
	close()


func auto_answer() -> void:
	_pick(Locale.current())
