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
##   --quit-on-end   print the ending line and quit when the game ends

var world: World = null
var hud: Hud = null
var ui: UiRoot = null
var _args := {}


func _ready() -> void:
	_args = _parse(OS.get_cmdline_user_args())
	if _args.has("level"):
		Settings.graphics_level = clampi(int(_args["level"]), 0, 2)
	var tool_run := _args.has("shot") or _args.has("days") or _args.has("quit-after") or _args.has("autoplay") \
		or _args.has("trace") or _args.has("quit-on-end") or _args.has("seed")
	if tool_run:
		Game.saves_enabled = false  # never touch the player's save from a check or screenshot
	var resumed := false
	if not tool_run and SaveSystem.has_save():
		resumed = Game.load_game() and Game.state.ending == ""
	if not resumed:
		Game.new_game(int(_args.get("seed", "0")))
	if _args.has("days"):
		Game.set_strategy("default", true)
		for i in int(_args["days"]):
			Game.run_day()
		Game.set_strategy("")
	if (_args.has("shot") or _args.has("days") or _args.has("quit-after")) and not _args.has("story"):
		Story.skip_story(Game.state)
	if _args.has("name"):
		Game.state.flags["player_name"] = str(_args["name"])
	if _args.has("autoplay"):
		Game.set_strategy(str(_args.get("strategy", "default")) if _args["autoplay"] == "1" else str(_args["autoplay"]))
		Game.autoplay = true
	var layer := CanvasLayer.new()
	hud = Hud.new()
	layer.add_child(hud)
	world = World.new()
	world.name = "World"
	world.setup(hud, Settings.graphics_level)
	add_child(world)
	ui = UiRoot.new()
	ui.setup(hud, world)
	layer.add_child(ui)
	add_child(layer)
	hud.add_minimap(world.map, world.player)
	if resumed:
		ui.offer_continue = true
		world.restore_place.call_deferred()
	hud.graphics_changed.connect(_on_graphics)
	if _args.has("speed"):
		Game.set_speed(int(_args["speed"]))
	if _args.has("shot"):
		_screenshot.call_deferred()
	if _args.has("trace"):
		var tm := Timer.new()
		tm.wait_time = 5.0
		tm.autostart = true
		tm.timeout.connect(func() -> void:
			print("TRACE day=", Game.state.day, " t=", Game.clock_text(), " phase=", Game.phase, " paused=", Game.paused,
				" windows=", ui._windows.map(func(w: Variant) -> String: return (w as Node).get_class() + ":" + str((w as UiWindow).title_text)),
				" pending=", Game.state.pending.map(func(p: Variant) -> String: return str(p["kind"]))))
		add_child(tm)
	if _args.has("quit-on-end"):
		Game.game_over.connect(func(_e: String) -> void:
			print("END day=", Game.state.day, " ending=", Game.state.ending, " score=", Game.state.final_score, " rank=", Game.state.rank,
				" cash=", Game.state.cash, " vitality=", Game.state.vitality, " plans=", Game.state.plans.size(), " concepts=", Game.state.concepts.size())
			get_tree().create_timer(1.0).timeout.connect(get_tree().quit))
	if _args.has("quit-after"):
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
	hud.refresh()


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
	if _args.has("tp"):
		world.rig.first_person = false  # this run only: the saved setting is left alone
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
	if _args.has("enter"):
		for b: Dictionary in world.map.buildings:
			if str(b["id"]) == str(_args["enter"]):
				world.enter_building(b)
		if _args.has("yaw"):
			world.rig.yaw = deg_to_rad(float(_args["yaw"]))
			world.rig.snap()
	# let the crowd walk a little so people are spread out
	for i in 40:
		world.npcs._process(0.25)
	Game.paused = not _args.has("run")
	if _args.has("npc"):
		var n := world.npcs.nearest_named(world.map.cell_to_world(Vector2i(int(world.map.npc_spots[_args["npc"]][0]), int(world.map.npc_spots[_args["npc"]][1]))), 5.0)
		world.player.position = (n["pos"] as Vector3) + Vector3(1.5, 0, 1.5)
		world.rig.snap()
		ui.open(PlaceWindow.create(ui, "npc", str(n["id"])))
	if _args.has("open"):
		var which := str(_args["open"])
		match which:
			"report":
				ui.open(ReportWindow.create(ui, Game.state.history[-1] if not Game.state.history.is_empty() else {}))
			"council":
				ui.open(CouncilWindow.create(ui, false))
			"plan":
				ui.open(PlanWindow.create(ui, {"kind": "plan", "start_day": Game.state.day, "week": Game.state.plans.size() + 1}))
			"end":
				ui.open(EndWindow.create(ui))
			"pending":
				ui.ask_next()
			_:
				if which.begins_with("letter:"):
					ui.open(LetterWindow.create(ui, int(which.split(":")[1])))
				elif which.begins_with("scene:"):
					var k := which.split(":")[1]
					ui.open(SceneWindow.create(ui, k, Story.scene_panels(Game.db, k)))
				elif which.begins_with("ending:"):
					Game.debug_force_ending(which.split(":")[1].split("+")[0])
					if which.ends_with("+end"):  # skip the scene: show the end window
						await get_tree().process_frame
						for w: UiWindow in ui._windows.duplicate():
							if w is SceneWindow:
								(w as SceneWindow).auto_answer()
				elif which.begins_with("place:"):
					var parts := which.split(":")
					ui.open(PlaceWindow.create(ui, parts[1], parts[2]))
				else:
					ui.toggle(which.split(":")[0])
					if which.contains(":"):
						ui._windows[-1].select_tab(int(which.split(":")[1]))
	for i in 30:
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	var path := str(_args["shot"])
	img.save_png(path)
	print("SHOT ", path, " fps=", Engine.get_frames_per_second(), " visible_npcs=", world.npcs.visible_count(), " agents=", world.npcs.agents.size())
	get_tree().quit()
