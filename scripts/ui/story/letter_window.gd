class_name LetterWindow
extends UiWindow
## One of Grandma's letters on a sheet of paper (GDD 2.5). Opening it marks it read.

var ui: UiRoot
var n := 1


static func create(root: UiRoot, letter_id: int) -> LetterWindow:
	var w := LetterWindow.new()
	w.ui = root
	w.n = letter_id
	w.wide = false
	w.title_text = TranslationServer.translate("LETTER_TITLE") % letter_id
	Story.mark_letter_read(Game.state, letter_id)
	return w


func _ready() -> void:
	super._ready()
	add_theme_stylebox_override("panel", UI.sb(Color("fbf3dc"), 10, 26, Color("d9c49a")))


func _fill(c: VBoxContainer, _t: int) -> void:
	var L := Story.letter(Game.db, Game.state, n)
	c.add_child(UI.label(str(L["title"]), 24, Color("6b4a2b")))
	var body := UI.label(str(L["body"]), 21, Color("3b2f25"), true)
	body.custom_minimum_size = Vector2(560, 0)
	c.add_child(body)
	c.add_child(UI.button(tr("BTN_OK"), close, true))
