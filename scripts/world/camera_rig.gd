class_name CameraRig
extends Node3D
## Third-person camera that follows the player smoothly, rotates, zooms, and pulls in when a house
## is in the way (ray march over the grid heights: no physics, GDD 5).

const MIN_DIST := 6.0
const MAX_DIST := 40.0
const MIN_PITCH := deg_to_rad(20.0)
const MAX_PITCH := deg_to_rad(82.0)

var map: TownMap = null
var target: Node3D = null
var yaw := deg_to_rad(90.0)
var pitch := deg_to_rad(48.0)
var distance := 20.0
var camera := Camera3D.new()
var _focus := Vector3.ZERO
var _cur_dist := 18.0
var _cur_pitch := deg_to_rad(48.0)


func _ready() -> void:
	camera.fov = 55.0
	camera.near = 0.3
	camera.far = 400.0
	add_child(camera)
	camera.current = true


func rotate_by(dx: float, dy: float) -> void:
	yaw -= dx * 0.008
	pitch = clampf(pitch + dy * 0.006, MIN_PITCH, MAX_PITCH)


func zoom_by(factor: float) -> void:
	distance = clampf(distance * factor, MIN_DIST, MAX_DIST)


## Unit vectors on the ground for "forward" (away from the camera) and "right".
func ground_forward() -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))


func ground_right() -> Vector3:
	return Vector3(cos(yaw), 0, -sin(yaw))


func snap() -> void:
	if target != null:
		_focus = target.global_position + Vector3(0, 1.4, 0)
	_cur_dist = distance
	_cur_pitch = pitch
	_place(1.0)


func _process(delta: float) -> void:
	if target == null:
		return
	var k := 1.0 - exp(-delta * 8.0)
	_focus = _focus.lerp(target.global_position + Vector3(0, 1.4, 0), k)
	_place(k)


func _place(k: float) -> void:
	# When a house is in the way, first look from higher up (keeps the view wide), and only
	# pull the camera in when even the steepest angle is blocked.
	var p := pitch
	var want := clear_distance(_focus, _dir(p), distance)
	while want < distance and p < MAX_PITCH:
		p = minf(p + deg_to_rad(5.0), MAX_PITCH)
		want = clear_distance(_focus, _dir(p), distance)
	_cur_pitch = p if p > _cur_pitch else lerpf(_cur_pitch, p, k * 0.5)
	var dir := _dir(_cur_pitch)
	want = clear_distance(_focus, dir, distance)
	_cur_dist = want if want < _cur_dist else lerpf(_cur_dist, want, k * 0.5)
	camera.global_position = _focus + dir * _cur_dist
	camera.look_at(_focus, Vector3.UP)


func _dir(p: float) -> Vector3:
	return Vector3(sin(yaw) * cos(p), sin(p), cos(yaw) * cos(p))


## Longest distance along dir from `from` that does not go through a building.
func clear_distance(from: Vector3, dir: Vector3, max_d: float) -> float:
	if map == null:
		return max_d
	var step := 0.5
	var d := step
	while d <= max_d:
		var p := from + dir * d
		for off: Vector3 in [Vector3.ZERO, Vector3(0.7, 0, 0), Vector3(-0.7, 0, 0), Vector3(0, 0, 0.7), Vector3(0, 0, -0.7)]:
			if p.y < map.height_at(map.world_to_cell(p + off)) + 0.5:
				return maxf(1.5, d - 0.8)
		d += step
	return max_d


## Point on the ground plane (y = 0) under a screen position.
func ground_point(screen_pos: Vector2) -> Variant:
	var o := camera.project_ray_origin(screen_pos)
	var n := camera.project_ray_normal(screen_pos)
	if absf(n.y) < 0.0001:
		return null
	var t := -o.y / n.y
	if t <= 0.0:
		return null
	return o + n * t
