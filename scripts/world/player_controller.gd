class_name PlayerController
extends Node3D
## The player: walks with keys / virtual joystick (camera-relative) or follows an A* path after a
## click or tap. Collision is a grid check (houses, water, trees are not walkable), GDD 5.

const SPEED := 6.0
const RADIUS := 0.35

var map: TownMap = null
var pathfinder: Pathfinder = null
var rig: CameraRig = null
var joystick := Vector2.ZERO        # set by the touch joystick, x right, y down
var path: Array[Vector3] = []
var body: Node3D = null
var _t := 0.0
var moving := false


func setup(m: TownMap, pf: Pathfinder, camera_rig: CameraRig, low: bool) -> void:
	map = m
	pathfinder = pf
	rig = camera_rig
	body = CharacterBuilder.make(CharacterBuilder.look_for("player", 1), low)
	add_child(body)
	position = map.cell_to_world(map.player_spawn)


func move_to(world_target: Vector3) -> void:
	var goal := map.world_to_cell(world_target)
	var cells := pathfinder.find_path(map.world_to_cell(position), goal)
	path.clear()
	for i in range(1, cells.size()):
		path.append(map.cell_to_world(cells[i]))
	# finish on the exact spot when it is walkable
	if map.can_stand(world_target, RADIUS) and map.world_to_cell(world_target) == goal:
		if not path.is_empty():
			path[path.size() - 1] = world_target
		else:
			path.append(world_target)


func input_vector() -> Vector2:
	var v := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if joystick.length() > 0.1:
		v = joystick
	return v.limit_length(1.0)


func _process(delta: float) -> void:
	if map == null:
		return
	var v := input_vector()
	var step := Vector3.ZERO
	if v != Vector2.ZERO:
		path.clear()
		step = (rig.ground_right() * v.x - rig.ground_forward() * v.y) * SPEED * delta
	elif not path.is_empty():
		var to := path[0] - position
		to.y = 0
		var d := to.length()
		if d < 0.15:
			path.remove_at(0)
		else:
			step = to / d * minf(SPEED * delta, d)
	moving = step.length() > 0.0001
	if moving:
		_slide(step)
		var look := step.normalized()
		body.rotation.y = lerp_angle(body.rotation.y, atan2(look.x, look.z), 1.0 - exp(-delta * 14.0))
	_t += delta
	CharacterBuilder.bob(body, _t, moving)


## Move per axis so the player slides along walls instead of stopping.
func _slide(step: Vector3) -> void:
	var p := position
	if map.can_stand(p + Vector3(step.x, 0, 0), RADIUS):
		p.x += step.x
	if map.can_stand(p + Vector3(0, 0, step.z), RADIUS):
		p.z += step.z
	if p == position and not path.is_empty():
		path.clear()  # stuck on a corner while following a path: give up
	position = p
