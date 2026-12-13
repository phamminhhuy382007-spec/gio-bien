class_name EmotionIcons
extends RefCounted
## Emotion icons drawn in code (coloured circle + simple face), no emoji fonts (GDD 4.2, 15.4).

const STATES: Array[String] = ["joy", "sadness", "anger", "fear", "trust", "neutral"]
const COLORS := {
	"joy": Color("#ffd54f"), "sadness": Color("#64b5f6"), "anger": Color("#e57373"),
	"fear": Color("#b39ddb"), "trust": Color("#81c784"), "neutral": Color("#e0e0e0"),
}
const SIZE := 64

static var _tex: Dictionary = {}


static func texture(state_name: String) -> Texture2D:
	if not COLORS.has(state_name):
		state_name = "neutral"
	if not _tex.has(state_name):
		_tex[state_name] = ImageTexture.create_from_image(draw(state_name))
	return _tex[state_name]


static func draw(state_name: String) -> Image:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c: Color = COLORS.get(state_name, COLORS["neutral"])
	var ink := Color("#3e2723")
	var r := SIZE * 0.5 - 2.0
	var mid := Vector2(SIZE * 0.5, SIZE * 0.5)
	for y in SIZE:
		for x in SIZE:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(mid)
			if d <= r:
				img.set_pixel(x, y, ink if d > r - 2.5 else c)
	# eyes
	var eye_y := 25
	for ex: int in [22, 42]:
		if state_name == "anger":
			_line(img, Vector2(ex - 6, eye_y - 7), Vector2(ex + 4, eye_y - 3) if ex < 32 else Vector2(ex - 4, eye_y - 3), ink)
		_disc(img, Vector2(ex, eye_y), 3.5 if state_name != "fear" else 5.0, ink)
	# mouth
	match state_name:
		"joy", "trust":
			for i in 21:
				var t := float(i) / 20.0
				_disc(img, Vector2(20 + 24 * t, 40 + sin(t * PI) * 8.0), 1.6, ink)
		"sadness", "anger":
			for i in 21:
				var t := float(i) / 20.0
				_disc(img, Vector2(20 + 24 * t, 48 - sin(t * PI) * 7.0), 1.6, ink)
		"fear":
			_disc(img, Vector2(32, 45), 5.0, ink)
		_:
			_line(img, Vector2(22, 44), Vector2(42, 44), ink)
	if state_name == "trust":  # little heart above
		_disc(img, Vector2(29, 12), 3.0, Color("#e91e63"))
		_disc(img, Vector2(35, 12), 3.0, Color("#e91e63"))
		_disc(img, Vector2(32, 15), 3.0, Color("#e91e63"))
	return img


static func _disc(img: Image, p: Vector2, rad: float, col: Color) -> void:
	for y in range(int(p.y - rad), int(p.y + rad) + 1):
		for x in range(int(p.x - rad), int(p.x + rad) + 1):
			if x >= 0 and y >= 0 and x < SIZE and y < SIZE and Vector2(x, y).distance_to(p) <= rad:
				img.set_pixel(x, y, col)


static func _line(img: Image, a: Vector2, b: Vector2, col: Color) -> void:
	for i in 21:
		_disc(img, a.lerp(b, float(i) / 20.0), 1.6, col)


## Billboard sprite to put above a head.
static func make_sprite() -> Sprite3D:
	var s := Sprite3D.new()
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.pixel_size = 0.012
	s.shaded = false
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	s.position = Vector3(0, 1.95, 0)
	s.texture = texture("neutral")
	return s
