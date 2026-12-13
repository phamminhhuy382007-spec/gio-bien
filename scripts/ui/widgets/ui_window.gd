class_name UiWindow
extends PanelContainer
## A modal panel: title, optional tabs, scrolling content and a close button. Subclasses override
## _fill(content, tab). While any window is open the game clock is paused (UiRoot).

signal closed

var title_text := ""
var tab_keys: Array = []     # translation keys of the tabs
var tab := 0
var closable := true
var wide := true
var content := VBoxContainer.new()
var _tabbar: TabBar = null
var _scroll := ScrollContainer.new()
var _title := Label.new()
var _max_h := 0.0


func _init() -> void:
	theme = UI.theme()


func _ready() -> void:
	add_theme_stylebox_override("panel", UI.sb(UI.PAPER, 22, 20, Color("e6d6bf")))
	custom_minimum_size = Vector2(1040 if wide else 640, 0)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	add_child(root)
	var head := HBoxContainer.new()
	_title = UI.title(title_text)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	if closable:
		head.add_child(UI.button(tr("BTN_CLOSE"), close))
	root.add_child(head)
	if not tab_keys.is_empty():
		_tabbar = TabBar.new()
		for k: String in tab_keys:
			_tabbar.add_tab(tr(k))
		_tabbar.current_tab = tab
		_tabbar.custom_minimum_size = Vector2(0, UI.BTN_H)
		_tabbar.tab_changed.connect(func(i: int) -> void: tab = i; refresh())
		root.add_child(_tabbar)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_scroll)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	_scroll.add_child(content)
	refresh()


func set_title(t: String) -> void:
	title_text = t
	_title.text = t


func select_tab(i: int) -> void:
	tab = i
	if _tabbar != null:
		_tabbar.current_tab = i
	refresh()


func refresh() -> void:
	UI.clear(content)
	_fill(content, tab)
	if _max_h > 0.0:
		_fit_height.call_deferred()


## Override: add the controls of `tab` to `c`.
func _fill(_c: VBoxContainer, _tab: int) -> void:
	pass


## Height the scroll area may take (UiRoot sets it from the screen size).
func fit(max_size: Vector2) -> void:
	var w := minf(custom_minimum_size.x, max_size.x)
	custom_minimum_size.x = w
	_max_h = maxf(160.0, max_size.y - (150.0 if _tabbar != null else 90.0))
	_scroll.custom_minimum_size = Vector2(0, _max_h)
	reset_size()
	_fit_height.call_deferred()


## Short windows shrink to their content; long ones scroll inside the screen height.
func _fit_height() -> void:
	if not is_inside_tree():
		return
	var want := content.get_combined_minimum_size().y + 6.0
	_scroll.custom_minimum_size.y = clampf(want, 60.0, _max_h)
	reset_size()


func close() -> void:
	closed.emit()
	queue_free()
