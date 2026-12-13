class_name VirtualJoystick
extends Control
## Drawing of the virtual joystick (left half of the screen, GDD 5). Touch handling is done by the
## world, which calls press/drag/release; this control only draws and reports the vector.

const RADIUS := 90.0
const KNOB := 42.0

var active := false
var center := Vector2.ZERO
var knob := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func rest_center() -> Vector2:
	return Vector2(170.0, size.y - 170.0)


func press(p: Vector2) -> void:
	active = true
	center = p
	knob = p
	queue_redraw()


func drag(p: Vector2) -> void:
	knob = center + (p - center).limit_length(RADIUS)
	queue_redraw()


func release() -> void:
	active = false
	queue_redraw()


## x right, y down, length 0..1.
func vector() -> Vector2:
	return (knob - center) / RADIUS if active else Vector2.ZERO


func _draw() -> void:
	var c := center if active else rest_center()
	var k := knob if active else c
	draw_circle(c, RADIUS, Color(1, 1, 1, 0.18))
	draw_arc(c, RADIUS, 0, TAU, 48, Color(1, 1, 1, 0.5), 3.0)
	draw_circle(k, KNOB, Color(1, 1, 1, 0.55))
