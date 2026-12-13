class_name NpcLayer
extends Node3D
## Town crowd (GDD 4.3, 5, 22 Mốc 2 #3).
## - Wanderers: each hour, people appear in each district in proportion to its population of each
##   segment at that hour (segment peaks), walk somewhere in their district and leave.
## - Shop-bound people: a scaled copy of the sim's choices (today.visits): they walk to the door of
##   the shop the choice model picked, stay inside a while, then walk home.
## - Named NPCs stand at their spots with an emotion icon from their EmotionModel.
## Only logic runs for far people; at most `max_visible` people within 50 m are drawn (pooled nodes).

const VIEW_DIST := 50.0
const WALK_SPEED := 2.4           # m per real second at x1
const GAME_MIN_PER_SEC := 6.0     # x1: 1 game hour = 10 s
const SHOP_BUDGET := 16           # shop-bound people shown per hour (scaled copy of the sim)
const WANDER_PER_HOUR := 12
const MAX_AGENTS := 140
const MAX_TRIP_CELLS := 30
const ROLE_SEGMENT := {"rival": "vendor", "vendor": "vendor", "council": "council", "supplier": "worker",
	"staff": "worker", "bank": "office", "hailong": "office"}

var map: TownMap = null
var pathfinder: Pathfinder = null
var player: Node3D = null
var low := false
var max_visible := 40
var agents: Array = []       # {pos, path, shop, segment, district, mode, wait, node, emotion, at_minute}
var named: Array = []        # {id, pos, yaw, node, emotion}
var pending: Array = []      # orders of the current hour, each with "minute"
var rng := RandomNumberGenerator.new()
var _pool: Array[Node3D] = []
var _door_cache: Dictionary = {}
var _cells_cache: Dictionary = {}
var _vis_timer := 0.0
var _t := 0.0
var planned_hour := -1
var stats := {}              # shop -> people sent this day (checks / debug)


func setup(m: TownMap, pf: Pathfinder, player_node: Node3D, level: int) -> void:
	map = m
	pathfinder = pf
	player = player_node
	low = level == 0
	max_visible = [20, 40, 60][clampi(level, 0, 2)]
	for d: Dictionary in map.districts:
		_cells_cache[str(d["id"])] = map.walkable_cells_in(str(d["id"]))


func _ready() -> void:
	Game.minute_changed.connect(_on_minute)
	Game.state_changed.connect(reset_day)


func reset_day() -> void:
	for a: Dictionary in agents:
		_release(a)
	agents.clear()
	pending.clear()
	planned_hour = -1
	stats.clear()
	if Game.state != null:
		rng.seed = hash([Game.state.seed_value, Game.state.day, "crowd"])
	_spawn_named()


# ---------------------------------------------------------------- named NPCs

func _spawn_named() -> void:
	for n: Dictionary in named:
		if n["node"] != null:
			(n["node"] as Node3D).queue_free()
	named.clear()
	if Game.state == null:
		return
	var roles := {}
	for e: Dictionary in Game.db.get("npcs", {}).get("npcs", []):
		roles[str(e["id"])] = e
	for id: String in map.npc_spots.keys():
		var sp: Array = map.npc_spots[id]
		var c := Vector2i(int(sp[0]), int(sp[1]))
		var info: Dictionary = roles.get(id, {})
		var seg: String = ROLE_SEGMENT.get(str(info.get("role", "")), "named")
		var v := Prims.hash01(c.x, c.y, 11)
		var elder := id.begins_with("ong_") or id.begins_with("ba_") or id.begins_with("bac_")
		named.append({"id": id, "name": str(info.get("name", id)), "pos": map.cell_to_world(c) + Vector3(v - 0.5, 0, 0.6 - v),
			"yaw": v * TAU, "segment": seg, "node": null, "emotion": "neutral",
			"look": CharacterBuilder.look_for(seg, hash(id), elder)})


func emotion_of(id: String) -> String:
	if Game.state == null or not Game.state.npcs.has(id):
		return "neutral"
	return (Game.state.npcs[id] as EmotionModel).dominant()


# ---------------------------------------------------------------- planning

## Orders for one hour: shop-bound people from today.visits + wanderers by district population.
static func plan_hour(visits_hour: Dictionary, pops: Dictionary, r: RandomNumberGenerator, shop_budget: int, wander_n: int) -> Array:
	var out := CrowdPlanner.shop_orders(visits_hour, shop_budget)
	out.append_array(CrowdPlanner.wander_orders(r, pops, wander_n))
	return out


## Population of each district and segment at this hour (segment peaks get full weight).
static func hour_populations(runner: DayRunner, db: Dictionary, hour: int) -> Dictionary:
	var out := {}
	for d: Dictionary in db["districts"]["districts"]:
		var dd := {}
		for seg: Dictionary in db["segments"]["segments"]:
			var peak := false
			for pk: Array in seg["peaks"]:
				if hour >= int(pk[0]) and hour < int(pk[1]):
					peak = true
			dd[str(seg["id"])] = runner.population(d, str(seg["id"])) * (1.0 if peak else 0.35)
		out[str(d["id"])] = dd
	return out


func _plan(hour: int) -> void:
	planned_hour = hour
	var s := Game.state
	var visits: Dictionary = s.today.get("visits", {}).get(str(hour), {})
	var wander := WANDER_PER_HOUR if hour < 21 else 3
	if hour < 7:
		wander = 5
	var orders := plan_hour(visits, hour_populations(Game.runner, Game.db, hour), rng, SHOP_BUDGET, wander)
	for o: Dictionary in orders:
		o["minute"] = (hour - 6) * 60 + rng.randi_range(0, 59)
		pending.append(o)


func _on_minute(minute: int) -> void:
	if Game.state == null:
		return
	var hour := 6 + minute / 60
	if hour != planned_hour and hour < 22:
		_plan(hour)
	var still: Array = []
	for o: Dictionary in pending:
		var m := int(o["minute"])
		if m > minute:
			still.append(o)
		elif minute - m <= 3 and agents.size() < MAX_AGENTS:
			_spawn(o)   # orders skipped by "skip to evening" (more than 3 minutes late) are dropped
	pending = still


# ---------------------------------------------------------------- agents

func _random_cell(district: String) -> Vector2i:
	var cells: Array = _cells_cache.get(district, [])
	if cells.is_empty():
		return map.player_spawn
	return cells[rng.randi_range(0, cells.size() - 1)]


func door_of(shop: String) -> Vector2i:
	if not _door_cache.has(shop):
		var b := map.find_building("player", "player") if shop == "player" else map.find_building("competitor", shop)
		if b.is_empty():
			b = map.find_building("shop", shop)
		_door_cache[shop] = map.door_cell(b) if not b.is_empty() else map.player_spawn
	return _door_cache[shop]


func _trip(from: Vector2i, to: Vector2i, keep_end: bool) -> Array[Vector3]:
	var cells := pathfinder.find_path(from, to)
	if cells.size() > MAX_TRIP_CELLS:
		cells = cells.slice(cells.size() - MAX_TRIP_CELLS) if keep_end else cells.slice(0, MAX_TRIP_CELLS)
	var out: Array[Vector3] = []
	for c in cells:
		var jitter := Vector3(rng.randf_range(-1.2, 1.2), 0, rng.randf_range(-1.2, 1.2))
		var p := map.cell_to_world(c) + jitter
		out.append(p if map.can_stand(p, 0.2) else map.cell_to_world(c))
	return out


func _spawn(o: Dictionary) -> void:
	var district := str(o["district"])
	var shop := str(o["shop"])
	var start := _random_cell(district)
	var path: Array[Vector3]
	if shop != "":
		path = _trip(start, door_of(shop), true)
		stats[shop] = int(stats.get(shop, 0)) + 1
	else:
		path = _trip(start, _random_cell(district), false)
	if path.is_empty():
		return
	var a := {"pos": path[0], "path": path, "shop": shop, "segment": str(o["segment"]), "district": district,
		"mode": "in" if shop != "" else "wander", "wait": 0.0, "ph": rng.randf() * 10.0, "yaw": 0.0,
		"look": CharacterBuilder.look_for(str(o["segment"]), rng.randi()), "node": null, "emotion": ""}
	agents.append(a)


func _leave_shop(a: Dictionary) -> void:
	a["mode"] = "out"
	var home: Vector2i = _random_cell(str(a["district"]))
	a["path"] = _trip(door_of(str(a["shop"])), home, false)
	if str(a["shop"]) == "player":
		a["emotion"] = _customer_feeling()


## Feeling of a customer leaving the player's shop, drawn from today's results.
func _customer_feeling() -> String:
	var t: Dictionary = Game.state.today
	var served := int(t.get("customers", 0))
	var lost: Dictionary = t.get("lost", {})
	var bad := int(lost.get("wait", 0)) + int(lost.get("stockout", 0)) + int(lost.get("price", 0))
	if served + bad == 0:
		return ""
	var x := rng.randf()
	if x < float(bad) / float(served + bad):
		return "anger" if int(lost.get("wait", 0)) * 2 >= bad else "sadness"
	return "joy" if x < 0.75 else ""


func _process(delta: float) -> void:
	if map == null:
		return
	_t += delta
	var running := Game.state != null and not Game.paused and Game.phase != "over"
	var mult := float(Game.speed) if Game.phase == "running" else 1.0
	if running:
		var keep: Array = []
		for a: Dictionary in agents:
			if _step(a, delta * mult):
				keep.append(a)
			else:
				_release(a)
		agents = keep
	_vis_timer -= delta
	if _vis_timer <= 0.0:
		_vis_timer = 0.25
		_update_visibility()
	for a: Dictionary in agents:
		if a["node"] != null:
			var n: Node3D = a["node"]
			n.position = a["pos"]
			CharacterBuilder.bob(n, _t + float(a["ph"]), running and str(a["mode"]) != "inside")


## Returns false when the agent is done and should be removed.
func _step(a: Dictionary, dt: float) -> bool:
	if str(a["mode"]) == "inside":
		a["wait"] = float(a["wait"]) - dt * GAME_MIN_PER_SEC
		if float(a["wait"]) <= 0.0:
			_leave_shop(a)
		return true
	var path: Array = a["path"]
	var budget := WALK_SPEED * dt
	while budget > 0.0 and not path.is_empty():
		var to: Vector3 = (path[0] as Vector3) - (a["pos"] as Vector3)
		var d := to.length()
		if d <= budget:
			a["pos"] = path[0]
			path.remove_at(0)
			budget -= d
		else:
			a["pos"] = (a["pos"] as Vector3) + to / d * budget
			a["yaw"] = atan2(to.x, to.z)
			budget = 0.0
	if not path.is_empty():
		return true
	if str(a["mode"]) == "in":
		a["mode"] = "inside"
		a["wait"] = rng.randf_range(8.0, 20.0)
		return true
	return false


func _update_visibility() -> void:
	if player == null:
		return
	var pp := player.global_position
	var cand: Array = []
	for n: Dictionary in named:
		var d := (n["pos"] as Vector3).distance_to(pp)
		if d < VIEW_DIST:
			cand.append([d, n])
		else:
			_release(n)
	for a: Dictionary in agents:
		var d := (a["pos"] as Vector3).distance_to(pp)
		if d < VIEW_DIST and str(a["mode"]) != "inside":
			cand.append([d, a])
		else:
			_release(a)
	cand.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
	for i in cand.size():
		var e: Dictionary = cand[i][1]
		if i >= max_visible:
			_release(e)
			continue
		if e["node"] == null:
			_acquire(e)
		var n: Node3D = e["node"]
		n.position = e["pos"]
		n.rotation.y = float(e.get("yaw", 0.0))
		var emo := emotion_of(str(e["id"])) if e.has("id") else str(e["emotion"])
		var icon: Sprite3D = n.get_node("Icon")
		icon.visible = emo != ""
		if emo != "":
			icon.texture = EmotionIcons.texture(emo)


func _acquire(e: Dictionary) -> void:
	var n: Node3D
	if _pool.is_empty():
		n = CharacterBuilder.make(e["look"], low)
		var icon := EmotionIcons.make_sprite()
		icon.name = "Icon"
		n.add_child(icon)
		add_child(n)
	else:
		n = _pool.pop_back()
		n.visible = true
	CharacterBuilder.apply_look(n, e["look"], low)
	e["node"] = n


func _release(e: Dictionary) -> void:
	if e["node"] == null:
		return
	var n: Node3D = e["node"]
	n.visible = false
	_pool.append(n)
	e["node"] = null


## Named NPC nearest to a world position within max_d (for "E" / tap interaction).
func nearest_named(p: Vector3, max_d: float) -> Dictionary:
	var best := {}
	var bd := max_d
	for n: Dictionary in named:
		var d := (n["pos"] as Vector3).distance_to(p)
		if d < bd:
			bd = d
			best = n
	return best


## Graphics level changed: rebuild pooled people (limbs are merged on Low).
func set_low(v: bool) -> void:
	if v == low:
		return
	low = v
	for e: Dictionary in named:
		_release(e)
	for a: Dictionary in agents:
		_release(a)
	for n in _pool:
		n.queue_free()
	_pool.clear()


func visible_count() -> int:
	var k := 0
	for n: Dictionary in named:
		if n["node"] != null:
			k += 1
	for a: Dictionary in agents:
		if a["node"] != null:
			k += 1
	return k
