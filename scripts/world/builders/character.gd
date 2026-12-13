class_name CharacterBuilder
extends RefCounted
## People: capsule body + sphere head, shirt colour by segment; the player wears a hat (GDD 4.2).

const SEGMENT_COLORS := {
	"student": Color("#64b5f6"), "office": Color("#90a4ae"), "family": Color("#f48fb1"),
	"tourist": Color("#ffb74d"), "worker": Color("#a1887f"), "named": Color("#9575cd"),
	"vendor": Color("#81c784"), "council": Color("#7986cb"),
}
const OUTFITS: Array[Color] = [Color("#e57373"), Color("#4db6ac"), Color("#ffd54f"), Color("#7986cb")]
const SKIN := Color("#f1c8a5")

static var _mats: Dictionary = {}


static func mat(c: Color, low: bool) -> StandardMaterial3D:
	var key := c.to_html() + ("l" if low else "h")
	if not _mats.has(key):
		_mats[key] = Prims.flat(c, low)
	return _mats[key]


## Returns a Node3D whose origin is at the feet.
static func make(shirt: Color, low: bool, hat: bool = false, scale_k: float = 1.0) -> Node3D:
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = Prims.capsule()
	body.material_override = mat(shirt, low)
	body.position = Vector3(0, 0.55, 0)
	root.add_child(body)
	var head := MeshInstance3D.new()
	head.name = "Head"
	head.mesh = Prims.sphere()
	head.scale = Vector3.ONE * 0.42
	head.material_override = mat(SKIN, low)
	head.position = Vector3(0, 1.32, 0)
	root.add_child(head)
	if hat:
		var brim := MeshInstance3D.new()
		brim.mesh = Prims.cylinder()
		brim.scale = Vector3(0.62, 0.05, 0.62)
		brim.position = Vector3(0, 1.5, 0)
		brim.material_override = mat(Color("#fff3e0"), low)
		root.add_child(brim)
		var top := MeshInstance3D.new()
		top.mesh = Prims.cylinder()
		top.scale = Vector3(0.36, 0.22, 0.36)
		top.position = Vector3(0, 1.6, 0)
		top.material_override = mat(Color("#fff3e0"), low)
		root.add_child(top)
	root.scale = Vector3.ONE * scale_k
	return root


## Small bob while walking (the only animation in the MVP, GDD 23).
static func bob(node: Node3D, t: float, moving: bool) -> void:
	var body := node.get_child(0) as Node3D
	if body == null:
		return
	body.position.y = 0.55 + (absf(sin(t * 9.0)) * 0.06 if moving else 0.0)
	body.rotation.z = sin(t * 9.0) * 0.05 if moving else 0.0
