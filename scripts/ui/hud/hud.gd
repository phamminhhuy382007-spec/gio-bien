class_name Hud
extends Control
## Temporary HUD for Mốc 2 (full UI in Mốc 3): day, time, act, cash, debt, vitality, FPS, start-day,
## speed and skip buttons, graphics level, interact prompt / button, NPC emotion panel.

signal interact_pressed
signal graphics_changed(level: int)

const EMO_KEYS: Array[String] = ["joy", "sadness", "anger", "fear", "trust"]

var info := Label.new()
var money := Label.new()
var fps := Label.new()
var prompt := Label.new()
var toast := Label.new()
var start_btn := Button.new()
var skip_btn := Button.new()
var speed_btns: Array[Button] = []
var gfx_btn := Button.new()
var interact_btn := Button.new()
var joystick := VirtualJoystick.new()
var npc_panel := PanelContainer.new()
var npc_name := Label.new()
var npc_line := Label.new()
var npc_icon := TextureRect.new()
var bars: Dictionary = {}
var _toast_t := 0.0
var _npc_id := ""


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(joystick)
	# top-left status
	var top := _panel(Vector2(16, 12))
	var vb := VBoxContainer.new()
	top.add_child(vb)
	vb.add_child(info)
	vb.add_child(money)
	vb.add_child(fps)
	fps.modulate = Color(1, 1, 1, 0.7)
	# top-right controls
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(col, Vector4(0.45, 0, 1, 0), Vector4(0, 12, -16, 130))
	var right := HBoxContainer.new()
	right.alignment = BoxContainer.ALIGNMENT_END
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(right)
	var right2 := HBoxContainer.new()
	right2.alignment = BoxContainer.ALIGNMENT_END
	right2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(right2)
	right.add_theme_constant_override("separation", 8)
	start_btn.pressed.connect(func() -> void: Game.start_day())
	right.add_child(start_btn)
	for sp: int in Game.SPEEDS:
		var b := Button.new()
		b.text = "x%d" % sp
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(56, 52)
		b.pressed.connect(func() -> void: Game.set_speed(sp); _refresh())
		speed_btns.append(b)
		right.add_child(b)
	skip_btn.pressed.connect(func() -> void: Game.skip_to_evening())
	right.add_child(skip_btn)
	gfx_btn.pressed.connect(func() -> void: graphics_changed.emit((Settings.graphics_level + 1) % 3))
	right2.add_child(gfx_btn)
	for b: Button in [start_btn, skip_btn, gfx_btn]:
		b.custom_minimum_size = Vector2(0, 52)
	# bottom prompt and toast
	_anchor(prompt, Vector4(0, 1, 1, 1), Vector4(0, -110, 0, -70))
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	prompt.add_theme_constant_override("outline_size", 6)
	_anchor(toast, Vector4(0, 0, 1, 0), Vector4(0, 120, 0, 160))
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	toast.add_theme_constant_override("outline_size", 6)
	# round interact button for touch (≥ 48dp)
	interact_btn.custom_minimum_size = Vector2(120, 120)
	_anchor(interact_btn, Vector4(1, 1, 1, 1), Vector4(-150, -150, -30, -30))
	interact_btn.pressed.connect(func() -> void: interact_pressed.emit())
	var round := StyleBoxFlat.new()
	round.bg_color = Color(1, 1, 1, 0.35)
	round.set_corner_radius_all(60)
	interact_btn.add_theme_stylebox_override("normal", round)
	_build_npc_panel()
	Game.state_changed.connect(_refresh)
	Game.phase_changed.connect(func(_p: String) -> void: _refresh())
	Game.minute_changed.connect(func(_m: int) -> void: _refresh_status())
	Game.day_finished.connect(_on_day_finished)
	_refresh()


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
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.13, 0.16, 0.2, 0.62)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	p.add_theme_stylebox_override("panel", sb)
	add_child(p)
	return p


func _build_npc_panel() -> void:
	npc_panel.custom_minimum_size = Vector2(460, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.13, 0.16, 0.2, 0.92)
	sb.set_corner_radius_all(18)
	sb.set_content_margin_all(18)
	npc_panel.add_theme_stylebox_override("panel", sb)
	add_child(npc_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	npc_panel.add_child(vb)
	var head := HBoxContainer.new()
	npc_icon.custom_minimum_size = Vector2(48, 48)
	npc_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	npc_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	head.add_child(npc_icon)
	npc_name.add_theme_font_size_override("font_size", 26)
	head.add_child(npc_name)
	vb.add_child(head)
	for k: String in EMO_KEYS:
		var row := HBoxContainer.new()
		var l := Label.new()
		l.text = tr("EMO_" + k.to_upper())
		l.custom_minimum_size = Vector2(130, 0)
		row.add_child(l)
		var bar := ProgressBar.new()
		bar.max_value = 100
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(260, 22)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var fill := StyleBoxFlat.new()
		fill.bg_color = EmotionIcons.COLORS[k].darkened(0.1)
		fill.set_corner_radius_all(6)
		bar.add_theme_stylebox_override("fill", fill)
		row.add_child(bar)
		bars[k] = bar
		vb.add_child(row)
	npc_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	npc_line.custom_minimum_size = Vector2(420, 0)
	vb.add_child(npc_line)
	var close := Button.new()
	close.text = tr("BTN_CLOSE")
	close.custom_minimum_size = Vector2(0, 52)
	close.pressed.connect(close_npc_panel)
	vb.add_child(close)
	npc_panel.visible = false


func show_npc(id: String, display_name: String) -> void:
	_npc_id = id
	npc_name.text = display_name
	var em: EmotionModel = Game.state.npcs.get(id)
	var dom := "neutral"
	if em != null:
		for k: String in EMO_KEYS:
			(bars[k] as ProgressBar).value = em.get_value(k)
		dom = em.dominant()
	npc_icon.texture = EmotionIcons.texture(dom)
	npc_line.text = "“%s”" % tr("NPC_LINE_" + dom.to_upper())
	npc_panel.visible = true
	npc_panel.reset_size()
	npc_panel.position = (get_viewport_rect().size - npc_panel.get_combined_minimum_size()) * 0.5
	Game.paused = true  # panels pause the clock (GDD 6)


func close_npc_panel() -> void:
	npc_panel.visible = false
	_npc_id = ""
	Game.paused = false


func is_panel_open() -> bool:
	return npc_panel.visible


func set_prompt(text: String) -> void:
	prompt.text = text
	interact_btn.visible = Settings.touch_controls and text != ""
	interact_btn.text = tr("BTN_INTERACT")


func show_toast(text: String, seconds: float = 3.0) -> void:
	toast.text = text
	_toast_t = seconds


func _on_day_finished(summary: Dictionary) -> void:
	show_toast(tr("TOAST_DAY_END") % [int(summary.get("day", 0)), Locale.money(int(summary.get("profit", 0)))], 4.0)


func _refresh() -> void:
	start_btn.text = tr("BTN_START_DAY")
	start_btn.visible = Game.phase == "prep"
	skip_btn.text = tr("BTN_SKIP_EVENING")
	skip_btn.visible = Game.phase == "running" and Game.minute < int(DayRunner.CLOSE_MIN)
	for i in speed_btns.size():
		speed_btns[i].button_pressed = Game.SPEEDS[i] == Game.speed
	gfx_btn.text = tr("HUD_GFX") % tr(["GFX_LOW", "GFX_MEDIUM", "GFX_HIGH"][Settings.graphics_level])
	joystick.visible = Settings.touch_controls
	_refresh_status()


func _refresh_status() -> void:
	var s := Game.state
	if s == null:
		return
	var phase := tr("PHASE_PREP") if Game.minute < int(DayRunner.OPEN_MIN) else (tr("PHASE_OPEN") if Game.minute < int(DayRunner.CLOSE_MIN) else tr("PHASE_CLOSED"))
	if Game.phase == "over":
		phase = tr("PHASE_OVER")
	info.text = "%s · %s · %s · %s  %s" % [tr("HUD_DAY") % s.day, tr("WEEKDAY_%d" % Game.weekday()), tr("HUD_ACT") % Game.runner.act(), Game.clock_text(), phase]
	money.text = "%s %s   %s %s (%s)\n%s %d" % [tr("HUD_CASH"), Locale.money(s.cash), tr("HUD_DEBT"), Locale.money(s.debt),
		tr("HUD_DAYS_LEFT") % maxi(0, 28 - s.day), tr("HUD_VITALITY"), roundi(s.vitality)]
	skip_btn.visible = Game.phase == "running" and Game.minute < int(DayRunner.CLOSE_MIN)


func _process(delta: float) -> void:
	var vs := get_viewport_rect().size
	if size != vs:  # anchors under a CanvasLayer did not always resolve, keep the HUD full screen
		position = Vector2.ZERO
		size = vs
	fps.text = "FPS %d" % Engine.get_frames_per_second()
	if _toast_t > 0.0:
		_toast_t -= delta
		toast.visible = _toast_t > 0.0
	if joystick.visible:
		joystick.queue_redraw()
	if npc_panel.visible and _npc_id != "" and Game.state != null:
		var em: EmotionModel = Game.state.npcs.get(_npc_id)
		if em != null:
			for k: String in EMO_KEYS:
				(bars[k] as ProgressBar).value = em.get_value(k)
