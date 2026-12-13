class_name MapWindow
extends UiWindow
## Big map (GDD 18): districts, the shop, rivals, vendors (grey when closed), empty lots, observation
## points. Tap a spot to walk there.

var ui: UiRoot


static func create(root: UiRoot) -> MapWindow:
	var w := MapWindow.new()
	w.ui = root
	w.title_text = TranslationServer.translate("MAP_TITLE")
	return w


func _fill(c: VBoxContainer, _t: int) -> void:
	var row := UI.hbox()
	var view := TownMapView.make(ui.world.map, ui.world.player, true)
	view.custom_minimum_size = Vector2(500, 500)
	view.cell_tapped.connect(_go)
	row.add_child(view)
	var legend := UI.vbox()
	legend.add_child(UI.muted(tr("MAP_HINT")))
	for pair: Array in [["player", "MAP_MY_SHOP"], ["competitor", "MAP_RIVAL"], ["shop", "MAP_VENDOR"], ["service", "MAP_SERVICE"]]:
		legend.add_child(_key(TownMapView.TYPE_COLORS[pair[0]], tr(pair[1])))
	legend.add_child(_key(Color("9a9a9a"), tr("MAP_CLOSED")))
	legend.add_child(_key(Color("c9a77c"), tr("MAP_LOT")))
	legend.add_child(_key(Color("f2c14e"), tr("MAP_OBS")))
	legend.add_child(_key(UI.BAD, tr("MAP_YOU")))
	row.add_child(legend)
	c.add_child(row)


func _key(col: Color, text: String) -> HBoxContainer:
	var sw := ColorRect.new()
	sw.color = col
	sw.custom_minimum_size = Vector2(22, 22)
	sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return UI.hbox([sw, UI.label(text, 19)])


func _go(cell: Vector2i) -> void:
	ui.world.exit_interior()
	var map := ui.world.map
	var target := cell if map.is_walkable(cell) else map.nearest_walkable(cell)
	var b := map.building_at(cell)
	if not b.is_empty():
		target = map.door_cell(b)
	ui.world.player.move_to(map.cell_to_world(target))
	close()
