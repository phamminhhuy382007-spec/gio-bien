class_name UI
extends RefCounted
## Small helpers to build the panels in code (GDD 18: pastel, text ≥ 18 px at 720p, rounded,
## semi-transparent panels, touch targets ≥ 48 px).

const INK := Color("3b3631")
const MUTED := Color("7a6f64")
const PAPER := Color(1.0, 0.973, 0.925, 0.97)
const CARD := Color("f3e7d6")
const TEAL := Color("3a9e96")
const MINT := Color("cdeee8")
const CORAL := Color("f2a07f")
const GOOD := Color("3f9d6a")
const BAD := Color("cf5246")
const WARN := Color("d68a1c")
const BTN_H := 52

static var _theme: Theme = null


static func sb(color: Color, radius: int = 14, margin: int = 12, border: Color = Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	if border.a > 0.0:
		s.set_border_width_all(2)
		s.border_color = border
	return s


## Theme for the panels (the HUD keeps its own dark look over the 3D town).
static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font = load("res://assets/fonts/BeVietnamPro-Regular.ttf")
	t.default_font_size = 20
	t.set_color("font_color", "Label", INK)
	for cls: String in ["Button", "OptionButton", "CheckBox", "CheckButton", "MenuButton"]:
		t.set_color("font_color", cls, INK)
		t.set_color("font_hover_color", cls, INK)
		t.set_color("font_pressed_color", cls, INK)
		t.set_color("font_focus_color", cls, INK)
		t.set_color("font_hover_pressed_color", cls, INK)
		t.set_color("font_disabled_color", cls, Color(INK, 0.45))
	t.set_stylebox("normal", "Button", sb(MINT, 12, 10))
	t.set_stylebox("hover", "Button", sb(MINT.darkened(0.06), 12, 10))
	t.set_stylebox("pressed", "Button", sb(Color("9fd8cf"), 12, 10))
	t.set_stylebox("hover_pressed", "Button", sb(Color("9fd8cf"), 12, 10))
	t.set_stylebox("disabled", "Button", sb(Color(0.85, 0.83, 0.8, 0.7), 12, 10))
	t.set_stylebox("focus", "Button", sb(Color(0, 0, 0, 0), 12, 10, TEAL))
	for cls: String in ["OptionButton"]:
		t.set_stylebox("normal", cls, sb(Color.WHITE, 10, 10, Color("d8cbb8")))
		t.set_stylebox("hover", cls, sb(Color("fffaf2"), 10, 10, TEAL))
		t.set_stylebox("pressed", cls, sb(Color("fffaf2"), 10, 10, TEAL))
	t.set_stylebox("panel", "PanelContainer", sb(CARD, 12, 12))
	t.set_stylebox("panel", "PopupMenu", sb(Color("fffaf2"), 10, 8, Color("d8cbb8")))
	t.set_color("font_color", "PopupMenu", INK)
	t.set_color("font_hover_color", "PopupMenu", INK)
	t.set_stylebox("hover", "PopupMenu", sb(MINT, 8, 4))
	t.set_stylebox("normal", "LineEdit", sb(Color.WHITE, 10, 10, Color("d8cbb8")))
	t.set_stylebox("focus", "LineEdit", sb(Color.WHITE, 10, 10, TEAL))
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("font_color", "TabBar", MUTED)
	t.set_color("font_selected_color", "TabBar", INK)
	t.set_color("font_hovered_color", "TabBar", INK)
	t.set_stylebox("tab_selected", "TabBar", sb(CORAL.lightened(0.35), 12, 14))
	t.set_stylebox("tab_unselected", "TabBar", sb(Color(1, 1, 1, 0.0), 12, 14))
	t.set_stylebox("tab_hovered", "TabBar", sb(Color(CORAL, 0.2), 12, 14))
	t.set_stylebox("background", "ProgressBar", sb(Color("e6dccd"), 6, 0))
	t.set_stylebox("fill", "ProgressBar", sb(TEAL, 6, 0))
	t.set_constant("separation", "VBoxContainer", 8)
	t.set_constant("separation", "HBoxContainer", 10)
	t.set_constant("h_separation", "GridContainer", 18)
	t.set_constant("v_separation", "GridContainer", 6)
	_theme = t
	return t


static func label(text: String, size: int = 20, color: Color = INK, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	if size != 20:
		l.add_theme_font_size_override("font_size", size)
	if color != INK:
		l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.custom_minimum_size.x = 200
	return l


static func title(text: String) -> Label:
	var l := label(text, 24)
	l.add_theme_font_override("font", load("res://assets/fonts/BeVietnamPro-SemiBold.ttf"))
	return l


static func muted(text: String, wrap: bool = true) -> Label:
	return label(text, 18, MUTED, wrap)


static func button(text: String, cb: Callable, primary: bool = false, enabled: bool = true) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, BTN_H)
	if primary:
		b.add_theme_stylebox_override("normal", sb(CORAL, 12, 10))
		b.add_theme_stylebox_override("hover", sb(CORAL.lightened(0.1), 12, 10))
		b.add_theme_stylebox_override("pressed", sb(CORAL.darkened(0.1), 12, 10))
	b.disabled = not enabled
	b.pressed.connect(cb)
	return b


static func hbox(children: Array = [], sep: int = 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	for c: Control in children:
		h.add_child(c)
	return h


static func vbox(children: Array = [], sep: int = 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	for c: Control in children:
		v.add_child(c)
	return v


static func card(content: Control, color: Color = CARD) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", sb(color, 12, 12))
	p.add_child(content)
	return p


static func spacer(w: float = 0.0, h: float = 0.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, h)
	if w == 0.0 and h == 0.0:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


static func grid(columns: int, cells: Array) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns
	for c: Variant in cells:
		g.add_child(c if c is Control else label(str(c)))
	return g


## Table: header row (muted) + rows of strings or Controls.
static func table(header: Array, rows: Array) -> GridContainer:
	var cells: Array = []
	for h: Variant in header:
		cells.append(label(str(h), 17, MUTED))
	for r: Array in rows:
		for c: Variant in r:
			cells.append(c if c is Control else label(str(c), 19))
	return grid(header.size(), cells)


static func spin(min_v: float, max_v: float, step: float, value: float, cb: Callable, width: float = 150.0) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = min_v
	s.max_value = max_v
	s.step = step
	s.value = value
	s.custom_minimum_size = Vector2(width, BTN_H - 6)
	s.get_line_edit().add_theme_color_override("font_color", INK)
	s.value_changed.connect(cb)
	return s


## items: Array of [id, text]. cb(id).
static func option(items: Array, selected_id: Variant, cb: Callable) -> OptionButton:
	var o := OptionButton.new()
	o.custom_minimum_size = Vector2(0, BTN_H - 4)
	var sel := 0
	for i in items.size():
		o.add_item(str(items[i][1]), i)
		o.set_item_metadata(i, items[i][0])
		if items[i][0] == selected_id:
			sel = i
	if not items.is_empty():
		o.select(sel)
	o.item_selected.connect(func(i: int) -> void: cb.call(o.get_item_metadata(i)))
	return o


static func check(text: String, on: bool, cb: Callable) -> CheckBox:
	var c := CheckBox.new()
	c.text = text
	c.button_pressed = on
	c.custom_minimum_size = Vector2(0, BTN_H - 8)
	c.toggled.connect(cb)
	return c


static func bar(value: float, max_v: float = 100.0, color: Color = TEAL, width: float = 220.0) -> ProgressBar:
	var b := ProgressBar.new()
	b.max_value = max_v
	b.value = value
	b.show_percentage = false
	b.custom_minimum_size = Vector2(width, 18)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if color != TEAL:
		b.add_theme_stylebox_override("fill", sb(color, 6, 0))
	return b


static func clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()


static func money(v: int) -> String:
	return Locale.money(v)


static func signed_money(v: int) -> String:
	return ("+" if v > 0 else "") + Locale.money(v)


static func color_for(v: float) -> Color:
	return GOOD if v > 0.0 else (BAD if v < 0.0 else INK)


static func pct(v: float) -> String:
	return "%d%%" % roundi(v * 100.0)


## Name of a data entry (product, shop, policy ...) in the current language.
static func name_of(group: String, id: String) -> String:
	var e: Dictionary = (Game.db.get("index", {}) as Dictionary).get(group, {}).get(id, {})
	if e.has("name"):
		return Locale.pick(e["name"])
	return id


static func concept_name(id: String) -> String:
	for c: Dictionary in Game.db.get("concepts", {}).get("concepts", []):
		if str(c["id"]) == id:
			return Locale.pick(c["name"])
	return id


static func npc_name(id: String) -> String:
	return name_of("npcs", id)
