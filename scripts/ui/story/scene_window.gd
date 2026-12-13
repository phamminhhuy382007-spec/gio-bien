class_name SceneWindow
extends UiWindow
## A short story scene (GDD 2.4): still pictures built from the town's blocks with a preset camera,
## and a text box at the bottom with the text typed out (text speed from Settings). The player
## and camera go back where they were when the scene ends.

var ui: UiRoot
var key := ""
var panels: Array = []
var i := 0
var _shown := 0.0
var _text := ""
var _body: Label = null
var _saved := {}
var _was_inside := ""
var _was_fp := false


static func create(root: UiRoot, scene_key: String, scene_panels: Array) -> SceneWindow:
	var w := SceneWindow.new()
	w.ui = root
	w.key = scene_key
	w.panels = scene_panels
	w.closable = false
	w.set_meta("bottom", true)
	return w


func _ready() -> void:
	var r := ui.world.rig
	_saved = {"pos": ui.world.player.position, "yaw": r.yaw, "pitch": r.pitch, "dist": r.distance}
	if ui.world.interior != null:
		_was_inside = str(ui.world.interior.building["id"])
	super._ready()
	_title.get_parent().visible = false
	_was_fp = ui.world.rig.first_person
	ui.world.rig.first_person = false  # scenes are framed from outside (no signal: keeps the setting)
	ui.world.rig.free_view = true
	add_theme_stylebox_override("panel", UI.sb(Color(0.12, 0.11, 0.1, 0.88), 18, 22))
	ui.hud.visible = false
	_show_panel()


func _fill(c: VBoxContainer, _t: int) -> void:
	if panels.is_empty():
		return
	var p: Dictionary = panels[i]
	if p.has("title"):
		c.add_child(UI.label(Locale.pick(p["title"]), 26, Color("f6d58e")))
	if p.has("speaker"):
		c.add_child(UI.label(UI.npc_name(str(p["speaker"])) if str(p["speaker"]) != "tu" else UI.name_of("staff", "tu"), 20, Color("9fd8cf")))
	_body = UI.label("", 22, Color("fbf6ec"), true)
	_body.custom_minimum_size = Vector2(900, 90)
	c.add_child(_body)
	var row := UI.hbox()
	row.add_child(UI.spacer(1, 0))
	(row.get_child(0) as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if i == 0 and panels.size() > 1:
		row.add_child(UI.button(tr("SCENE_SKIP"), _finish))
	row.add_child(UI.button(tr("SCENE_NEXT") if i < panels.size() - 1 else tr("SCENE_DONE"), _next, true))
	c.add_child(row)
	_text = Story.fill(Locale.pick(p["text"]), Game.state)
	_shown = 0.0
	_body.text = _text
	_body.visible_characters = 0


func _process(delta: float) -> void:
	if _body == null or _body.visible_characters < 0:
		return
	_shown += delta * 45.0 * Settings.text_speed
	_body.visible_characters = int(_shown)
	if _shown >= _text.length():
		_body.visible_characters = -1


func _show_panel() -> void:
	var p: Dictionary = panels[i]
	var w := ui.world
	if p.has("enter"):
		if w.interior == null or str(w.interior.building["id"]) != str(p["enter"]):
			for b: Dictionary in w.map.buildings:
				if str(b["id"]) == str(p["enter"]):
					w.enter_building(b)
	else:
		w.exit_interior()
		var cam: Dictionary = p.get("cam", {})
		if cam.has("cell"):
			var cell: Array = cam["cell"]
			w.player.position = w.map.cell_to_world(Vector2i(int(cell[0]), int(cell[1])))
			w.rig.yaw = deg_to_rad(float(cam.get("yaw", 0)))
			w.rig.pitch = deg_to_rad(float(cam.get("pitch", 35)))
			w.rig.distance = float(cam.get("dist", 18))
			w.rig.snap()
	var minute := int(p.get("cam", {}).get("minute", p.get("minute", -1)))
	if minute >= 0:
		w.day_night.update_minute(minute)
	refresh()


func _next() -> void:
	if _body != null and _body.visible_characters >= 0:
		_body.visible_characters = -1  # first tap shows the whole text
		return
	if i < panels.size() - 1:
		i += 1
		_show_panel()
	else:
		_finish()


func _finish() -> void:
	Story.mark_seen(Game.state, key)
	var w := ui.world
	if _was_inside != "":
		for b: Dictionary in w.map.buildings:
			if str(b["id"]) == _was_inside:
				w.enter_building(b)
	else:
		w.exit_interior()
		w.player.position = _saved["pos"]
	w.rig.free_view = false
	w.rig.first_person = _was_fp
	w.rig.yaw = _saved["yaw"]
	w.rig.pitch = _saved["pitch"]
	w.rig.distance = _saved["dist"]
	w.rig.snap()
	w.day_night.update_minute(Game.minute)
	ui.hud.visible = true
	closable = true
	close()


## Autoplay: skip through.
func auto_answer() -> void:
	_finish()
