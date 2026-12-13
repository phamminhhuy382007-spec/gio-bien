class_name ExportWindow
extends UiWindow
## Result of the data export; when files cannot be written, the CSV text to copy (GDD 19).

var ui: UiRoot
var res := {}


static func create(root: UiRoot, result: Dictionary) -> ExportWindow:
	var w := ExportWindow.new()
	w.ui = root
	w.res = result
	w.wide = false
	w.title_text = TranslationServer.translate("EXPORT_TITLE")
	return w


func _fill(c: VBoxContainer, _t: int) -> void:
	if bool(res.get("ok", false)):
		c.add_child(UI.label(tr("EXPORT_OK") % str(res.get("where", "")), 20, UI.INK, true))
		return
	c.add_child(UI.label(tr("EXPORT_FAIL"), 20, UI.INK, true))
	var box := TextEdit.new()
	box.text = str(res.get("text", ""))
	box.editable = false
	box.custom_minimum_size = Vector2(560, 300)
	c.add_child(box)
	c.add_child(UI.button(tr("EXPORT_COPY"), func() -> void:
		DisplayServer.clipboard_set(box.text)
		ui.hud.show_toast(tr("EXPORT_COPIED")), true))
