class_name CameraRig
extends Node3D
## Camera that follows the player. First person (default, user request): eyes at the chibi's head
## height, mouse / drag looks around. Third person: follows smoothly, rotates, zooms, and pulls
## in when a house is in the way (ray march over the grid heights: no physics, GDD 5).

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
var free_view := false   # story scenes use preset cameras: no pulling in front of houses
var first_person := true
var look_pitch := 0.0      # first person: up (+) / down (-)
const EYE := 1.05
const FP_PITCH := deg_to_rad(70.0)


func _ready() -> void:
	camera.fov = 55.0
	camera.near = 0.3
	camera.far = 400.0
	add_child(camera)
	camera.current = true


func rotate_by(dx: float, dy: float) -> void:
	if first_person:
		yaw -= dx * 0.005
		look_pitch = clampf(look_pitch - dy * 0.004, -FP_PITCH, FP_PITCH)
		return
	yaw -= dx * 0.008
	pitch = clampf(pitch + dy * 0.006, MIN_PITCH, MAX_PITCH)


## Zooming out of first person goes to third person; zooming all the way in comes back.
func zoom_by(factor: float) -> void:
	if first_person:
		if factor > 1.0:
			set_first_person(false)
			distance = MIN_DIST * 1.5
			snap()
		return
	if factor < 1.0 and distance <= MIN_DIST + 0.01:
		set_first_person(true)
		return
	distance = clampf(distance * factor, MIN_DIST, MAX_DIST)


signal view_changed(first: bool)


func set_first_person(on: bool) -> void:
	if on == first_person:
		return
	first_person = on
	look_pitch = 0.0
	camera.near = 0.05 if on else 0.3
	view_changed.emit(on)
	snap()


## Unit vectors on the ground for "forward" (away from the camera) and "right".
func ground_forward() -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))


func ground_right() -> Vector3:
	return Vector3(cos(yaw), 0, -sin(yaw))


func snap() -> void:
	if first_person and target != null:
		_place_fp()
		return
	if target != null:
		_focus = target.global_position + Vector3(0, 1.4, 0)
	_cur_dist = distance
	_cur_pitch = pitch
	_place(1.0)


func _process(delta: float) -> void:
	if target == null:
		return
	if first_person:
		_place_fp()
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
	if map == null or free_view:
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



func _place_fp() -> void:
	var eye := target.global_position + Vector3(0, EYE, 0)
	camera.global_position = eye
	var f := ground_forward() * cos(look_pitch) + Vector3.UP * sin(look_pitch)
	camera.look_at(eye + f, Vector3.UP)
