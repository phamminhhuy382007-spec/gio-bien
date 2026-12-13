class_name World
extends Node3D
## The 3D town: builds the map, owns player, camera, crowd and day/night, and turns input into
## movement, camera moves and interactions (GDD 4, 5). Reads Game.state only; sends commands to Game.

const INTERACT_DIST := 3.2
const TAP_MAX_MOVE := 18.0
const TAP_MAX_TIME := 0.35

var map: TownMap = null
var pathfinder: Pathfinder = null
var level := 1
var hud: Hud = null
var player := PlayerController.new()
var rig := CameraRig.new()
var npcs := NpcLayer.new()
var day_night := DayNight.new()
var _static_root: Node3D = null
var faces := 0
var build_ms := 0
var _interact_target: Dictionary = {}
var interior: Interior = null    # the room the player is in, or null in town
var _outside := {}               # where to put the player and camera back
var _right_drag := false
# touch state
var _touches: Dictionary = {}   # index -> {start, pos, time, role}
var _pinch_dist := 0.0


static func ensure_input_actions() -> void:
	var keys := {
		"move_up": [KEY_W, KEY_UP], "move_down": [KEY_S, KEY_DOWN], "move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT], "interact": [KEY_E], "zoom_in": [KEY_EQUAL, KEY_KP_ADD],
		"zoom_out": [KEY_MINUS, KEY_KP_SUBTRACT], "toggle_view": [KEY_V],
	}
	for action: String in keys.keys():
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for k: Key in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)


func setup(hud_node: Hud, graphics_level: int) -> void:
	hud = hud_node
	level = graphics_level


func _ready() -> void:
	ensure_input_actions()
	map = TownMap.load_default()
	pathfinder = Pathfinder.new(map)
	add_child(day_night)
	rig.map = map
	add_child(rig)
	player.name = "Player"
	add_child(player)
	player.setup(map, pathfinder, rig, level == 0)
	if Game.state != null and Game.state.flags.has("outfit"):
		apply_outfit.call_deferred()
	rig.target = player
	# start facing away from the café, toward the street
	var home := map.find_building("player", "player")
	if not home.is_empty():
		var hc := Vector3((float(home["x"]) + float(home["w"]) * 0.5) * map.tile_m, 0, (float(home["y"]) + float(home["h"]) * 0.5) * map.tile_m)
		var away := player.position - hc
		if away.length() > 0.1:
			rig.yaw = atan2(-away.x, -away.z)
	rig.first_person = not Settings.first_person  # so set_first_person applies the change
	rig.set_first_person(Settings.first_person)
	rig.view_changed.connect(func(on: bool) -> void:
		Settings.first_person = on
		Settings.save_settings()
		if on and hud != null and not Settings.touch_controls:
			hud.show_toast(tr("HINT_FIRST_PERSON"), 5.0))
	npcs.name = "Npcs"
	npcs.setup(map, pathfinder, player, level)
	add_child(npcs)
	_build_static()
	apply_graphics(level)
	rig.snap()
	Game.minute_changed.connect(func(m: int) -> void: day_night.update_minute(m))
	Game.state_changed.connect(_on_new_day)
	Game.saving.connect(_write_place)
	npcs.reset_day()
	day_night.update_minute(Game.minute)
	if hud != null:
		hud.interact_pressed.connect(interact)
		if rig.first_person and not Settings.touch_controls:
			hud.show_toast.call_deferred(tr("HINT_FIRST_PERSON"), 6.0)


func _build_static() -> void:
	if _static_root != null:
		_static_root.queue_free()
	_static_root = Node3D.new()
	_static_root.name = "Town"
	add_child(_static_root)
	var t0 := Time.get_ticks_msec()
	var info := WorldBuilder.build(_static_root, map, Game.db.get("districts", {}), level)
	day_night.glow_material = info["glow_material"]
	var water: MeshInstance3D = info["water"]
	day_night.water_material = water.material_override as ShaderMaterial
	day_night.clouds = info["clouds"]
	day_night.set_lamps(day_night.lamps_on)
	faces = int(info["faces"])
	build_ms = Time.get_ticks_msec() - t0


## Graphics levels (GDD 4.3): Low = no shadows, 20 NPC, no waves, 3D scale 0.75, per-vertex light,
## no fog/glow/clouds/flowers. Medium adds sun shadows, fog, glow, water shader; High adds waves.
func apply_graphics(new_level: int) -> void:
	var rebuild := new_level != level
	level = new_level
	Settings.graphics_level = new_level
	day_night.set_shadows(level >= 1)
	day_night.set_effects(level >= 1)
	npcs.max_visible = [20, 40, 60][level]
	npcs.set_low(level == 0)
	var vp := get_viewport()
	# Low renders at 3/4 size only on phones and the web; on a PC that looked pixelated.
	var small := OS.has_feature("web") or OS.has_feature("mobile")
	vp.scaling_3d_scale = 0.75 if level == 0 and small else 1.0
	# smooth edges of the blocks (Huy: "đồ họa bị pixel quá")
	vp.msaa_3d = [Viewport.MSAA_DISABLED if small else Viewport.MSAA_2X, Viewport.MSAA_2X, Viewport.MSAA_4X][level]
	if rebuild:
		_build_static()
		_static_root.visible = interior == null
	day_night.update_minute(Game.minute)


func _on_new_day() -> void:
	day_night.update_minute(Game.minute)


# ---------------------------------------------------------------- input

func _unhandled_input(event: InputEvent) -> void:
	if hud != null and hud.is_panel_open():
		return
	if event.is_action_pressed("interact"):
		interact()
	elif event.is_action_pressed("toggle_view"):
		rig.set_first_person(not rig.first_person)
	elif event.is_action_pressed("zoom_in"):
		rig.zoom_by(0.85)
	elif event.is_action_pressed("zoom_out"):
		rig.zoom_by(1.18)
	elif event is InputEventScreenTouch:
		_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag:
		_touch_drag(event as InputEventScreenDrag)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION:
			return  # touch already handled
		match mb.button_index:
			MOUSE_BUTTON_LEFT:
				if mb.pressed:
					if _mouse_look():
						# first person: click acts on what is in the middle of the screen
						if not _interact_target.is_empty():
							interact()
						else:
							_tap(get_viewport().get_visible_rect().size * 0.5)
					elif rig.first_person and not Settings.touch_controls:
						_capture = true  # click into the world: look with the mouse again
					else:
						_tap(mb.position)
			MOUSE_BUTTON_RIGHT:
				_right_drag = mb.pressed
			MOUSE_BUTTON_WHEEL_UP:
				rig.zoom_by(0.9)
			MOUSE_BUTTON_WHEEL_DOWN:
				rig.zoom_by(1.1)
	elif event is InputEventMouseMotion and (_right_drag or _mouse_look()):
		var mm := event as InputEventMouseMotion
		if mm.device != InputEvent.DEVICE_ID_EMULATION:
			rig.rotate_by(mm.relative.x, mm.relative.y)
	elif event is InputEventMagnifyGesture:
		rig.zoom_by(1.0 / (event as InputEventMagnifyGesture).factor)


func _touch(e: InputEventScreenTouch) -> void:
	var w := get_viewport().get_visible_rect().size.x
	if e.pressed:
		var role := "joystick" if e.position.x < w * 0.4 and not _role_taken("joystick") else "camera"
		_touches[e.index] = {"start": e.position, "pos": e.position, "time": Time.get_ticks_msec() / 1000.0, "role": role}
		if role == "joystick" and hud != null:
			hud.joystick.press(e.position)
		if _touches.size() == 2:
			_pinch_dist = _pinch_distance()
	else:
		var t: Dictionary = _touches.get(e.index, {})
		_touches.erase(e.index)
		if t.is_empty():
			return
		if str(t["role"]) == "joystick" and hud != null:
			hud.joystick.release()
			player.joystick = Vector2.ZERO
		var short := Time.get_ticks_msec() / 1000.0 - float(t["time"]) < TAP_MAX_TIME
		if short and e.position.distance_to(t["start"]) < TAP_MAX_MOVE and _touches.is_empty():
			_tap(e.position)


func _touch_drag(e: InputEventScreenDrag) -> void:
	if not _touches.has(e.index):
		return
	var t: Dictionary = _touches[e.index]
	t["pos"] = e.position
	if _touches.size() >= 2:
		var d := _pinch_distance()
		if _pinch_dist > 0.0 and d > 0.0:
			rig.zoom_by(_pinch_dist / d)
		_pinch_dist = d
		return
	if str(t["role"]) == "joystick":
		hud.joystick.drag(e.position)
		player.joystick = hud.joystick.vector()
	else:
		rig.rotate_by(e.relative.x, e.relative.y)


func _role_taken(role: String) -> bool:
	for t: Dictionary in _touches.values():
		if str(t["role"]) == role:
			return true
	return false


func _pinch_distance() -> float:
	var ps: Array = []
	for t: Dictionary in _touches.values():
		ps.append(t["pos"])
	return (ps[0] as Vector2).distance_to(ps[1]) if ps.size() >= 2 else 0.0


## Click / tap: on a named NPC → walk there (interact when close); on the ground → walk there.
func _tap(screen_pos: Vector2) -> void:
	var hit := _npc_at_screen(screen_pos)
	if not hit.is_empty():
		if (hit["pos"] as Vector3).distance_to(player.position) <= INTERACT_DIST:
			_open_npc(hit)
		else:
			player.move_to(hit["pos"])
		return
	var g: Variant = rig.ground_point(screen_pos)
	if g != null:
		player.move_to(g)


func _npc_at_screen(screen_pos: Vector2) -> Dictionary:
	var best := {}
	var bd := 48.0
	for n: Dictionary in npcs.named:
		if n["node"] == null:
			continue
		var p: Vector3 = n["pos"] + Vector3(0, 1.0, 0)
		if rig.camera.is_position_behind(p):
			continue
		var d := rig.camera.unproject_position(p).distance_to(screen_pos)
		if d < bd:
			bd = d
			best = n
	return best


# ---------------------------------------------------------------- interaction

## First person on a computer: the cursor is hidden and the mouse looks around while no window
## is open. Hold Alt (or press Esc for the menu) to get the cursor back for the buttons.
var _capture := true


func _mouse_look() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


func _update_mouse_mode() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var want := rig.first_person and not Settings.touch_controls and _capture and not rig.free_view \
		and (hud == null or not hud.is_panel_open()) and not Input.is_key_pressed(KEY_ALT) \
		and get_window().has_focus()
	var mode := Input.MOUSE_MODE_CAPTURED if want else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode != mode:
		Input.mouse_mode = mode
	if hud != null:
		hud.set_crosshair(rig.first_person and not rig.free_view and not hud.is_panel_open())


func _process(_delta: float) -> void:
	player.body.visible = not rig.first_person or rig.free_view
	_update_mouse_mode()
	if interior != null and interior.map.world_to_cell(player.position) == interior.door:
		exit_interior()
	_interact_target = _find_interactable()
	if hud == null:
		return
	if _interact_target.is_empty() or hud.is_panel_open():
		hud.set_prompt("")
	else:
		match str(_interact_target["kind"]):
			"npc":
				hud.set_prompt(tr("PROMPT_TALK") % str(_interact_target["label"]))
			"enter":
				hud.set_prompt(tr("PROMPT_ENTER") % str(_interact_target["label"]))
			"exit":
				hud.set_prompt(tr("PROMPT_EXIT"))
			_:
				hud.set_prompt(tr("PROMPT_VIEW") % str(_interact_target["label"]))


func _find_interactable() -> Dictionary:
	var p := player.position
	if interior != null:
		return interior.find(p)
	var n := npcs.nearest_named(p, INTERACT_DIST)
	if not n.is_empty():
		return {"kind": "npc", "id": n["id"], "label": n["name"], "npc": n}
	var cell := map.world_to_cell(p)
	for b: Dictionary in map.buildings:
		var r: Dictionary = b.get("ref", {})
		if map.door_cell(b).distance_to(cell) <= 1.0:
			return {"kind": "enter", "id": str(b["id"]), "label": Locale.pick(b["name"]), "building": b}
	var bb: Array = map.props.get("bulletin_board", [])
	if bb.size() == 2 and Vector2i(int(bb[0]), int(bb[1])).distance_to(cell) <= 1.0:
		return {"kind": "bulletin", "id": "bulletin_board", "label": tr("PLACE_BULLETIN")}
	for o: Dictionary in map.observation_points:
		if Vector2i(int(o["x"]), int(o["y"])).distance_to(cell) <= 0.0:
			return {"kind": "observation", "id": str(o["id"]), "label": tr("PLACE_OBSERVATION")}
	return {}


func interact() -> void:
	if _interact_target.is_empty():
		return
	player.path.clear()
	match str(_interact_target["kind"]):
		"enter":
			enter_building(_interact_target["building"])
			return
		"exit":
			exit_interior()
			return
	Game.interacted.emit(str(_interact_target["kind"]), str(_interact_target["id"]))


func _open_npc(n: Dictionary) -> void:
	player.path.clear()
	Game.interacted.emit("npc", str(n["id"]))


# ---------------------------------------------------------------- inside buildings

## Walks into a building: the town is hidden (kept in memory, nothing rebuilt) and a small room
## of its own is built; nothing of it exists while the player is outside.
func enter_building(b: Dictionary) -> void:
	if interior != null:
		exit_interior()
	_outside = {"pos": map.cell_to_world(map.door_cell(b)), "yaw": rig.yaw, "pitch": rig.pitch, "dist": rig.distance}
	interior = Interior.new()
	interior.name = "Interior"
	interior.plan(b)
	interior.build(level == 0)
	add_child(interior)
	_static_root.visible = false
	npcs.visible = false
	npcs.process_mode = Node.PROCESS_MODE_DISABLED
	player.map = interior.map
	player.pathfinder = Pathfinder.new(interior.map)
	player.path.clear()
	player.position = interior.cell_to_world(interior.spawn)
	player.body.rotation.y = PI
	rig.map = interior.map
	rig.yaw = 0.0
	rig.pitch = deg_to_rad(58.0)
	var rs := Interior.room_size(b)
	rig.distance = clampf(maxf(rs.x, rs.y) * 1.05, 12.0, 24.0)
	rig.snap()
	if hud != null:
		hud.set_minimap_visible(false)
	Game.place_changed.emit(str(b["id"]))


func exit_interior() -> void:
	if interior == null:
		return
	interior.queue_free()
	interior = null
	_static_root.visible = true
	npcs.visible = true
	npcs.process_mode = Node.PROCESS_MODE_INHERIT
	player.map = map
	player.pathfinder = pathfinder
	player.path.clear()
	player.position = _outside.get("pos", map.cell_to_world(map.player_spawn))
	rig.map = map
	rig.yaw = float(_outside.get("yaw", rig.yaw))
	rig.pitch = float(_outside.get("pitch", rig.pitch))
	rig.distance = float(_outside.get("dist", rig.distance))
	rig.snap()
	if hud != null:
		hud.set_minimap_visible(true)
	Game.place_changed.emit("")


## Player outfit colour chosen at the start (GDD 2.1).
func apply_outfit() -> void:
	var look := CharacterBuilder.look_for("player", 1)
	look["shirt"] = NewGameWindow.OUTFITS[clampi(int(Game.state.flags.get("outfit", 0)), 0, NewGameWindow.OUTFITS.size() - 1)]
	CharacterBuilder.apply_look(player.body, look, level == 0)


# ---------------------------------------------------------------- save / load of the player's place

func _write_place() -> void:
	var at: Vector3 = player.position if interior == null else _outside.get("pos", player.position)
	Game.state.flags["pos"] = [snappedf(at.x, 0.01), snappedf(at.z, 0.01), snappedf(rig.yaw, 0.001)]
	Game.state.flags["inside"] = str(interior.building["id"]) if interior != null else ""
	if interior != null:
		Game.state.flags["inside_pos"] = [snappedf(player.position.x, 0.01), snappedf(player.position.z, 0.01)]


## After loading a save: put the player back where they were (inside a building too).
func restore_place() -> void:
	exit_interior()
	var f: Dictionary = Game.state.flags
	if f.has("pos"):
		var p: Array = f["pos"]
		player.position = Vector3(float(p[0]), 0, float(p[1]))
		player.path.clear()
		rig.yaw = float(p[2]) if p.size() > 2 else rig.yaw
	var inside := str(f.get("inside", ""))
	if inside != "":
		for b: Dictionary in map.buildings:
			if str(b["id"]) == inside:
				enter_building(b)
				if f.has("inside_pos"):
					var q: Array = f["inside_pos"]
					player.position = Vector3(float(q[0]), 0, float(q[1]))
	rig.snap()
	day_night.update_minute(Game.minute)
	npcs.reset_day()
