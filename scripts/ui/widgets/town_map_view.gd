class_name TownMapView
extends Control
## Top-down town map for the HUD minimap and the big map (GDD 18): districts, shops, rivals,
## vendors (grey when closed), empty lots, observation points, the player. A tap on the big map
## sends the player walking there (signal cell_tapped).

signal cell_tapped(cell: Vector2i)

const TILE_COLORS := {".": Color("a9d98b"), "=": Color("8e8f94"), "p": Color("e8dcc4"), ",": Color("f0dca5"),
	"D": Color("b08a5e"), "W": Color("6fb6d9"), "B": Color("d9cfc2"), "L": Color("c9a77c"), "T": Color("7fbf6a")}
const TYPE_COLORS := {"player": Color("f2a07f"), "competitor": Color("8b6cc9"), "shop": Color("3a9e96"),
	"npc": Color("4f7fc9"), "service": Color("4f7fc9")}

var map: TownMap = null
var player: Node3D = null
var big := false           # labels and markers for the big map
var _tex: ImageTexture = null


static func make(town: TownMap, player_node: Node3D, is_big: bool) -> TownMapView:
	var v := TownMapView.new()
	v.map = town
	v.player = player_node
	v.big = is_big
	v.mouse_filter = Control.MOUSE_FILTER_STOP if is_big else Control.MOUSE_FILTER_PASS
	return v


func _ready() -> void:
	var img := Image.create(map.size, map.size, false, Image.FORMAT_RGBA8)
	for y in map.size:
		for x in map.size:
			img.set_pixel(x, y, TILE_COLORS.get(map.tile(Vector2i(x, y)), Color.MAGENTA))
	_tex = ImageTexture.create_from_image(img)


func _cell_px() -> float:
	return minf(size.x, size.y) / float(map.size)


func _origin() -> Vector2:
	var s := _cell_px() * map.size
	return (size - Vector2(s, s)) * 0.5


func _process(_d: float) -> void:
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if not big:
		return
	var pos := Vector2(-1, -1)
	if e is InputEventMouseButton and (e as InputEventMouseButton).pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		pos = (e as InputEventMouseButton).position
	elif e is InputEventScreenTouch and (e as InputEventScreenTouch).pressed:
		pos = (e as InputEventScreenTouch).position
	if pos.x < 0:
		return
	var c := Vector2i(((pos - _origin()) / _cell_px()).floor())
	if map.in_bounds(c):
		cell_tapped.emit(c)
		accept_event()


func _draw() -> void:
	if _tex == null:
		return
	var cp := _cell_px()
	var o := _origin()
	draw_texture_rect(_tex, Rect2(o, Vector2(cp, cp) * map.size), false)
	var font := get_theme_default_font()
	var s := Game.state
	# districts
	if big:
		for d: Dictionary in map.districts:
			var r: Array = d["rect"]
			var rect := Rect2(o + Vector2(float(r[0]), float(r[1])) * cp, Vector2(float(r[2]) - float(r[0]) + 1.0, float(r[3]) - float(r[1]) + 1.0) * cp)
			draw_rect(rect, Color(0.2, 0.2, 0.25, 0.35), false, 2.0)
			draw_string_outline(font, rect.position + Vector2(6, 20), UI.name_of("districts", str(d["id"])), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 5, Color.WHITE)
			draw_string(font, rect.position + Vector2(6, 20), UI.name_of("districts", str(d["id"])), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UI.INK)
	# buildings with a role
	for b: Dictionary in map.buildings:
		var ref: Dictionary = b.get("ref", {})
		var t := str(ref.get("type", "none"))
		if not TYPE_COLORS.has(t):
			continue
		var col: Color = TYPE_COLORS[t]
		var closed := false
		if s != null and t == "shop" and s.shops.has(str(ref["id"])):
			closed = not bool(s.shops[str(ref["id"])]["open"])
		if s != null and t == "competitor" and s.competitors.has(str(ref["id"])):
			var cs: Dictionary = s.competitors[str(ref["id"])]
			closed = bool(cs["closed"]) or not bool(cs["open"])
		if closed:
			col = Color("9a9a9a")
		var rect := Rect2(o + Vector2(float(b["x"]), float(b["y"])) * cp, Vector2(float(b["w"]), float(b["h"])) * cp)
		draw_rect(rect.grow(-1), col)
		if big:
			var txt := Locale.pick(b["name"])
			draw_string_outline(font, rect.position + Vector2(2, rect.size.y * 0.5 + 6), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color.WHITE)
			draw_string(font, rect.position + Vector2(2, rect.size.y * 0.5 + 6), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UI.INK)
	if big:
		var lots_left := s.lots if s != null else 3
		for i in map.lots.size():
			var l: Dictionary = map.lots[i]
			var rect := Rect2(o + Vector2(float(l["x"]), float(l["y"])) * cp, Vector2(float(l["w"]), float(l["h"])) * cp)
			draw_rect(rect, Color("c9a77c") if i < lots_left else Color("9a9a9a"), false, 3.0)
		for op: Dictionary in map.observation_points:
			var c := o + (Vector2(float(op["x"]), float(op["y"])) + Vector2(0.5, 0.5)) * cp
			draw_circle(c, cp * 0.32, Color("f2c14e"))
			draw_circle(c, cp * 0.32, UI.INK, false, 1.5)
	if player != null:
		var pc := map.world_to_cell(player.global_position)
		var fp := Vector2(player.global_position.x, player.global_position.z) / map.tile_m
		var c2 := o + fp * cp
		if not big:
			c2 = o + (Vector2(pc) + Vector2(0.5, 0.5)) * cp
		draw_circle(c2, maxf(4.0, cp * 0.45), Color.WHITE)
		draw_circle(c2, maxf(3.0, cp * 0.32), UI.BAD)
