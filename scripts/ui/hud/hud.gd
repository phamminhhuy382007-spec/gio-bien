class_name Hud
extends Control
## HUD (GDD 18): day, weekday, act, time, phase, weather; cash; debt and days left; Town Vitality;
## minimap; panel buttons (counter, notebook, map, phone, bell, menu); start day, speed, skip;
## interact prompt and round touch button; toasts.

signal interact_pressed
signal graphics_changed(level: int)

var ui: UiRoot = null
var info := Label.new()
var money := Label.new()
var fps := Label.new()
var prompt := Label.new()
var toast := Label.new()
var start_btn: Button = null
var skip_btn: Button = null
var bell_btn: Button = null
var speed_btns: Array[Button] = []
var interact_btn := Button.new()
var joystick := TouchJoystick.new()
var minimap: TownMapView = null
var _toast_t := 0.0
var _status: PanelContainer = null
var _mini_panel: PanelContainer = null
var _keyed: Array = []
var tutorial: PanelContainer = null
var _crosshair := Label.new()
var _tut_label := Label.new()
var _tut_skip: Button = null
signal tutorial_skipped   # [Button, translation key]


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(joystick)
	# top-left status
	_status = _panel(Vector2(12, 10))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	_status.add_child(vb)
	vb.add_child(info)
	vb.add_child(money)
	vb.add_child(fps)
	fps.modulate = Color(1, 1, 1, 0.6)
	fps.add_theme_font_size_override("font_size", 16)
	# top-right: panel buttons, then day controls
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 8)
	_anchor(col, Vector4(0.42, 0, 1, 0), Vector4(0, 10, -12, 130))
	var row1 := _row(col)
	for pair: Array in [["HUD_COUNTER", "counter"], ["HUD_NOTEBOOK", "notebook"], ["HUD_MAP", "map"], ["HUD_PHONE", "phone"]]:
		var which: String = pair[1]
		var b0 := _btn(tr(pair[0]), func() -> void: ui.toggle(which))
		_keyed.append([b0, pair[0]])
		row1.add_child(b0)
	bell_btn = _btn("", func() -> void: ui.toggle("notes"))
	row1.add_child(bell_btn)
	var menu := _btn(tr("HUD_MENU"), func() -> void: ui.toggle("settings"))
	_keyed.append([menu, "HUD_MENU"])
	row1.add_child(menu)
	var row2 := _row(col)
	start_btn = _btn(tr("BTN_START_DAY"), _on_start)
	start_btn.add_theme_stylebox_override("normal", UI.sb(Color(UI.CORAL, 0.92), 12, 10))
	start_btn.add_theme_color_override("font_color", UI.INK)
	row2.add_child(start_btn)
	for sp: int in Game.SPEEDS:
		var b := _btn("x%d" % sp, func() -> void: Game.set_speed(sp); refresh())
		b.toggle_mode = true
		b.custom_minimum_size.x = 56
		speed_btns.append(b)
		row2.add_child(b)
	skip_btn = _btn(tr("BTN_SKIP_EVENING"), func() -> void: Game.skip_to_evening())
	row2.add_child(skip_btn)
	var view := _btn(tr("HUD_VIEW"), func() -> void:
		if ui != null and ui.world != null:
			ui.world.rig.set_first_person(not ui.world.rig.first_person))
	_keyed.append([view, "HUD_VIEW"])
	row2.add_child(view)
	# bottom prompt and toast
	_anchor(prompt, Vector4(0, 1, 1, 1), Vector4(0, -110, 0, -70))
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_outline(prompt)
	_anchor(toast, Vector4(0, 0, 1, 0), Vector4(0, 140, 0, 180))
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_outline(toast)
	# Tú's tutorial card (day 1)
	tutorial = PanelContainer.new()
	tutorial.add_theme_stylebox_override("panel", UI.sb(Color(UI.PAPER, 0.95), 14, 12, Color("e6d6bf")))
	_anchor(tutorial, Vector4(0.5, 1, 0.5, 1), Vector4(-330, -250, 330, -130))
	var tb := HBoxContainer.new()
	tb.add_theme_constant_override("separation", 10)
	tutorial.add_child(tb)
	_tut_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tut_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tut_label.add_theme_color_override("font_color", UI.INK)
	tb.add_child(_tut_label)
	_tut_skip = UI.button(tr("TUT_SKIP"), func() -> void: tutorial_skipped.emit())
	tb.add_child(_tut_skip)
	tutorial.visible = false
	# first-person aim dot
	_crosshair.text = "•"
	_crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_crosshair.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_crosshair.add_theme_font_size_override("font_size", 30)
	_outline(_crosshair)
	_anchor(_crosshair, Vector4(0.5, 0.5, 0.5, 0.5), Vector4(-20, -22, 20, 18))
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# round interact button for touch (≥ 48dp)
	interact_btn.custom_minimum_size = Vector2(120, 120)
	_anchor(interact_btn, Vector4(1, 1, 1, 1), Vector4(-150, -150, -30, -30))
	interact_btn.pressed.connect(func() -> void: interact_pressed.emit())
	interact_btn.add_theme_stylebox_override("normal", UI.sb(Color(1, 1, 1, 0.35), 60, 8))
	Game.state_changed.connect(refresh)
	Game.phase_changed.connect(func(_p: String) -> void: refresh())
	Game.minute_changed.connect(func(_m: int) -> void: _refresh_status())
	refresh()


## Called by main after the world exists.
func add_minimap(town: TownMap, player: Node3D) -> void:
	minimap = TownMapView.make(town, player, false)
	minimap.custom_minimum_size = Vector2(150, 150)
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mini_panel = _panel(Vector2(12, 150))
	_mini_panel.add_child(minimap)
	_mini_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_mini_panel.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
			ui.toggle("map"))


func set_minimap_visible(v: bool) -> void:
	if _mini_panel != null:
		_mini_panel.visible = v


func _row(parent: Control) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.alignment = BoxContainer.ALIGNMENT_END
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_constant_override("separation", 6)
	parent.add_child(r)
	return r


func _btn(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 50)
	b.add_theme_stylebox_override("normal", UI.sb(Color(0.13, 0.16, 0.2, 0.62), 12, 10))
	b.add_theme_stylebox_override("hover", UI.sb(Color(0.2, 0.24, 0.3, 0.75), 12, 10))
	b.add_theme_stylebox_override("pressed", UI.sb(Color(0.25, 0.45, 0.45, 0.85), 12, 10))
	b.add_theme_stylebox_override("hover_pressed", UI.sb(Color(0.25, 0.45, 0.45, 0.85), 12, 10))
	b.add_theme_font_size_override("font_size", 19)
	b.pressed.connect(cb)
	return b


func _outline(l: Label) -> void:
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 6)


## Anchors (left, top, right, bottom) and offsets in pixels.
func _anchor(c: Control, a: Vector4, o: Vector4) -> void:
	if c.get_parent() == null:
		add_child(c)
	c.anchor_left = a.x
	c.anchor_top = a.y
	c.anchor_right = a.z
	c.anchor_bottom = a.w
	c.offset_left = o.x
	c.offset_top = o.y
	c.offset_right = o.z
	c.offset_bottom = o.w


func _panel(pos: Vector2) -> PanelContainer:
	var p := PanelContainer.new()
	p.position = pos
	p.add_theme_stylebox_override("panel", UI.sb(Color(0.13, 0.16, 0.2, 0.62), 14, 10))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(p)
	return p


func _on_start() -> void:
	if not Game.runner.pending_of("event").is_empty():
		ui.ask_next()
		return
	Game.start_day()


func relabel() -> void:
	for pair: Array in _keyed:
		(pair[0] as Button).text = tr(str(pair[1]))
	refresh()


func is_panel_open() -> bool:
	return ui != null and ui.has_window()


func close_transient() -> void:
	prompt.text = ""
	interact_btn.visible = false


func set_crosshair(on: bool) -> void:
	_crosshair.visible = on


func set_tutorial(text: String) -> void:
	if tutorial == null:
		return
	tutorial.visible = text != ""
	_tut_label.text = text
	_tut_skip.text = tr("TUT_SKIP")


func set_prompt(text: String) -> void:
	prompt.text = text
	interact_btn.visible = Settings.touch_controls and text != ""
	interact_btn.text = tr("BTN_INTERACT")


func show_toast(text: String, seconds: float = 3.0) -> void:
	toast.text = text
	_toast_t = seconds


func refresh() -> void:
	if start_btn == null:
		return
	start_btn.text = tr("BTN_START_DAY")
	start_btn.visible = Game.phase == "prep"
	skip_btn.text = tr("BTN_SKIP_EVENING")
	for i in speed_btns.size():
		speed_btns[i].button_pressed = Game.SPEEDS[i] == Game.speed
	var n := ui.unread() if ui != null else 0
	bell_btn.text = tr("HUD_BELL") % n if n > 0 else tr("HUD_BELL_NONE")
	bell_btn.add_theme_color_override("font_color", UI.CORAL.lightened(0.3) if n > 0 else Color.WHITE)
	joystick.visible = Settings.touch_controls
	_refresh_status()


static func weather_key() -> String:
	var s := Game.state
	if s == null:
		return "WEATHER_SUN"
	if str(s.today.get("event", "")) == "heavy_rain":
		return "WEATHER_RAIN"
	return ["WEATHER_SUN", "WEATHER_SUN", "WEATHER_CLOUD", "WEATHER_SUN", "WEATHER_WIND"][(s.day * 7 + s.seed_value) % 5]


func _refresh_status() -> void:
	var s := Game.state
	if s == null:
		return
	var phase := tr("PHASE_PREP") if Game.minute < int(DayRunner.OPEN_MIN) else (tr("PHASE_OPEN") if Game.minute < int(DayRunner.CLOSE_MIN) else tr("PHASE_CLOSED"))
	if s.sold:
		phase = tr("PHASE_SOLD")
	if Game.phase == "over":
		phase = tr("PHASE_OVER")
	info.text = "%s · %s · %s · %s  %s · %s" % [tr("HUD_DAY") % s.day, tr("WEEKDAY_%d" % Game.weekday()), tr("HUD_ACT") % Game.runner.act(),
		Game.clock_text(), phase, tr(weather_key())]
	money.text = "%s %s   %s %s (%s)\n%s %d" % [tr("HUD_CASH"), Locale.money(s.cash), tr("HUD_DEBT"), Locale.money(s.debt),
		tr("HUD_DAYS_LEFT") % maxi(0, 28 - s.day), tr("HUD_VITALITY"), roundi(s.vitality)]
	money.add_theme_color_override("font_color", Color("ffb4a6") if s.cash < 300000 else Color.WHITE)
	skip_btn.visible = Game.phase == "running" and Game.minute < int(DayRunner.CLOSE_MIN)


func _process(delta: float) -> void:
	var vs := get_viewport_rect().size
	if size != vs:  # anchors under a CanvasLayer did not always resolve, keep the HUD full screen
		position = Vector2.ZERO
		size = vs
	if _mini_panel != null:
		_mini_panel.position = Vector2(12, _status.position.y + _status.size.y + 8)
	fps.text = "FPS %d" % Engine.get_frames_per_second()
	if _toast_t > 0.0:
		_toast_t -= delta
		toast.visible = _toast_t > 0.0
	if joystick.visible:
		joystick.queue_redraw()
