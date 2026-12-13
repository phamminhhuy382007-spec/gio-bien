extends Node
## Main scene: 3D world + HUD (Mốc 2). Optional user args after "--" (for checks and screenshots):
##   --seed N        game seed            --level 0|1|2   graphics level
##   --days N        play N days first (default strategy) before showing the town
##   --minute M      start the day and jump the clock to minute M (0 = 06:00)
##   --cell X,Y      put the player on this cell        --yaw / --pitch DEG, --dist M  camera
##   --npc ID        open the emotion panel of this NPC
##   --shot PATH     save a screenshot to PATH after a short wait, then quit
##   --autoplay      start each day automatically with the default strategy
##   --speed 1|2|4   clock speed          --quit-after S  print a status line and quit after S seconds

var world: World = null
var hud: Hud = null
var _args := {}


func _ready() -> void:
	_args = _parse(OS.get_cmdline_user_args())
	if _args.has("level"):
		Settings.graphics_level = clampi(int(_args["level"]), 0, 2)
	Game.new_game(int(_args.get("seed", "0")))
	if _args.has("days"):
		Game.set_strategy("default")
		for i in int(_args["days"]):
			Game.run_day()
		Game.set_strategy("")
	if _args.has("autoplay"):
		Game.set_strategy("default")
		Game.autoplay = true
	var layer := CanvasLayer.new()
	hud = Hud.new()
	layer.add_child(hud)
	world = World.new()
	world.name = "World"
	world.setup(hud, Settings.graphics_level)
	add_child(world)
	add_child(layer)
	hud.graphics_changed.connect(_on_graphics)
	if _args.has("speed"):
		Game.set_speed(int(_args["speed"]))
	if _args.has("shot"):
		_screenshot.call_deferred()
	elif _args.has("quit-after"):
		get_tree().create_timer(float(_args["quit-after"])).timeout.connect(_report_and_quit)


func _report_and_quit() -> void:
	print("RUN day=", Game.state.day, " time=", Game.clock_text(), " fps=", Engine.get_frames_per_second(),
		" visible_npcs=", world.npcs.visible_count(), " agents=", world.npcs.agents.size(), " faces=", world.faces, " build_ms=", world.build_ms,
		" draw_calls=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		" prims=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " sent=", world.npcs.stats)
	get_tree().quit()


func _on_graphics(lv: int) -> void:
	world.apply_graphics(lv)
	Settings.save_settings()
	hud._refresh()


func _parse(args: PackedStringArray) -> Dictionary:
	var out := {}
	var i := 0
	while i < args.size():
		var a := args[i]
		if a.begins_with("--"):
			var k := a.substr(2)
			if i + 1 < args.size() and not args[i + 1].begins_with("--"):
				out[k] = args[i + 1]
				i += 1
			else:
				out[k] = "1"
		i += 1
	return out


func _screenshot() -> void:
	if _args.has("minute"):
		Game.start_day()
		Game._advance_to(int(_args["minute"]))
	if _args.has("cell"):
		var c := str(_args["cell"]).split(",")
		world.player.position = world.map.cell_to_world(Vector2i(int(c[0]), int(c[1])))
	if _args.has("yaw"):
		world.rig.yaw = deg_to_rad(float(_args["yaw"]))
	if _args.has("pitch"):
		world.rig.pitch = deg_to_rad(float(_args["pitch"]))
	if _args.has("dist"):
		world.rig.distance = float(_args["dist"])
	world.rig.snap()
	if _args.has("gfx"):
		_on_graphics(int(_args["gfx"]))
	if _args.has("sunk"):
		world.day_night.sun_k = float(_args["sunk"])
		world.day_night.update_minute(Game.minute)
	if _args.has("noshadow"):
		world.day_night.set_shadows(false)
	# let the crowd walk a little so people are spread out
	for i in 40:
		world.npcs._process(0.25)
	Game.paused = not _args.has("run")
	if _args.has("npc"):
		var n := world.npcs.nearest_named(world.map.cell_to_world(Vector2i(int(world.map.npc_spots[_args["npc"]][0]), int(world.map.npc_spots[_args["npc"]][1]))), 5.0)
		world.player.position = (n["pos"] as Vector3) + Vector3(1.5, 0, 1.5)
		world.rig.snap()
		hud.show_npc(str(n["id"]), str(n["name"]))
	for i in 30:
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	var path := str(_args["shot"])
	img.save_png(path)
	print("SHOT ", path, " fps=", Engine.get_frames_per_second(), " visible_npcs=", world.npcs.visible_count(), " agents=", world.npcs.agents.size())
	get_tree().quit()
