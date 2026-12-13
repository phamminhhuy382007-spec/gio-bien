class_name CharacterBuilder
extends RefCounted
## Chibi people made of rounded primitives (GDD 4.2): big round head with hair and eyes, small
## rounded body, short arms and legs; shirt colour by segment; the player wears a white bucket hat,
## some people a nón lá. Static parts are merged into one mesh per look (one draw call); arms and
## legs swing when walking on Medium/High, and are merged in too on Low.

const SEGMENT_COLORS := {
	"student": Color("#5aa9e6"), "office": Color("#8d9db6"), "family": Color("#f28ab2"),
	"tourist": Color("#ffa94d"), "worker": Color("#a1785c"), "named": Color("#9575cd"),
	"vendor": Color("#6cc47a"), "council": Color("#6c7bd1"), "player": Color("#3fb0a3"),
}
const PANTS := {
	"student": Color("#2f3e66"), "office": Color("#3b3f4a"), "family": Color("#6b7fa8"),
	"tourist": Color("#e8dcc0"), "worker": Color("#4a5a3a"), "player": Color("#38485f"),
}
const SKINS: Array[Color] = [Color("#f7d3b5"), Color("#eec09a"), Color("#d9a77f"), Color("#c68c62")]
const HAIRS: Array[Color] = [Color("#1f1a17"), Color("#2e2420"), Color("#4a3426"), Color("#1a1a22")]
const GRAY_HAIR := Color("#c9c6c2")
const HAT_NON_LA := Color("#efe2b8")
const HAT_BUCKET := Color("#fbfaf4")

static var _meshes: Dictionary = {}
static var _limbs: Dictionary = {}
static var _mats: Dictionary = {}


static func material(low: bool) -> StandardMaterial3D:
	var k := "l" if low else "h"
	if not _mats.has(k):
		var m := Prims.vertex_color_material(low)
		m.roughness = 0.85
		_mats[k] = m
	return _mats[k]


## A look: {shirt, pants, skin, hair, hat ("", "non_la", "bucket")}.
static func look_for(segment: String, seed_i: int, elder: bool = false) -> Dictionary:
	var h := Prims.hash01(seed_i, 17, 3)
	var h2 := Prims.hash01(seed_i, 5, 11)
	var shirt: Color = SEGMENT_COLORS.get(segment, SEGMENT_COLORS["named"])
	shirt = shirt.lerp(Color.WHITE, h * 0.25)
	var hat := ""
	if segment == "player":
		hat = "bucket"
	elif (segment == "worker" or segment == "vendor") and h2 < 0.45:
		hat = "non_la"
	elif segment == "tourist" and h2 < 0.5:
		hat = "bucket"
	return {"shirt": shirt, "pants": PANTS.get(segment, Color("#4b4e5c")), "skin": SKINS[int(h2 * 40.0) % SKINS.size()],
		"hair": GRAY_HAIR if elder else HAIRS[int(h * 40.0) % HAIRS.size()], "hat": hat}


static func _key(look: Dictionary, low: bool) -> String:
	return "%s|%s|%s|%s|%s|%s" % [(look["shirt"] as Color).to_html(), (look["pants"] as Color).to_html(),
		(look["skin"] as Color).to_html(), (look["hair"] as Color).to_html(), look["hat"], low]


static func _xf(pos: Vector3, scale: Vector3, rot: Vector3 = Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(rot).scaled(scale), pos)


static func _sphere(r: float) -> Vector3:
	return Vector3.ONE * r * 2.0


## Parts that never move: body, head, hair, face, hat (and the limbs on Low).
static func body_mesh(look: Dictionary, low: bool) -> ArrayMesh:
	var key := _key(look, low)
	if _meshes.has(key):
		return _meshes[key]
	var shirt: Color = look["shirt"]
	var skin: Color = look["skin"]
	var hair: Color = look["hair"]
	var eye := Color("#2b211d")
	var blush := Color("#f29a9a")
	var parts: Array = [
		[Prims.sphere(), _xf(Vector3(0, 0.5, 0), Vector3(0.44, 0.48, 0.36)), shirt],
		[Prims.sphere(), _xf(Vector3(0, 0.33, 0), Vector3(0.40, 0.22, 0.33)), look["pants"]],
		[Prims.sphere(), _xf(Vector3(0, 1.0, 0), _sphere(0.31)), skin],
		[Prims.sphere(), _xf(Vector3(0, 1.07, -0.05), _sphere(0.325)), hair],
		[Prims.sphere(), _xf(Vector3(0, 1.17, 0.1), Vector3(0.5, 0.22, 0.42)), hair],
		[Prims.sphere(), _xf(Vector3(-0.105, 0.98, 0.275), Vector3(0.07, 0.1, 0.05)), eye],
		[Prims.sphere(), _xf(Vector3(0.105, 0.98, 0.275), Vector3(0.07, 0.1, 0.05)), eye],
		[Prims.sphere(), _xf(Vector3(-0.17, 0.91, 0.245), Vector3(0.09, 0.05, 0.04)), blush],
		[Prims.sphere(), _xf(Vector3(0.17, 0.91, 0.245), Vector3(0.09, 0.05, 0.04)), blush],
	]
	match str(look["hat"]):
		"non_la":
			parts.append([Prims.cone(), _xf(Vector3(0, 1.36, 0), Vector3(0.9, 0.26, 0.9)), HAT_NON_LA])
		"bucket":
			parts.append([Prims.cylinder(), _xf(Vector3(0, 1.25, -0.02), Vector3(0.78, 0.05, 0.78)), HAT_BUCKET])
			parts.append([Prims.sphere(), _xf(Vector3(0, 1.3, -0.02), Vector3(0.6, 0.3, 0.6)), HAT_BUCKET])
	if low:
		for side: float in [-1.0, 1.0]:
			parts.append([Prims.capsule(), _xf(Vector3(0.1 * side, 0.16, 0), Vector3(0.35, 0.3, 0.35)), look["pants"]])
			parts.append([Prims.capsule(), _xf(Vector3(0.25 * side, 0.52, 0), Vector3(0.26, 0.3, 0.26), Vector3(0, 0, 0.25 * side)), shirt])
	var mesh := Prims.merge(parts)
	_meshes[key] = mesh
	return mesh


## Limb mesh with its pivot (hip or shoulder) at the origin, hanging down.
static func limb_mesh(color: Color, skin: Color, arm: bool) -> ArrayMesh:
	var key := color.to_html() + skin.to_html() + ("a" if arm else "l")
	if not _limbs.has(key):
		var s := Vector3(0.26, 0.3, 0.26) if arm else Vector3(0.35, 0.3, 0.35)
		var parts: Array = [[Prims.capsule(), _xf(Vector3(0, -0.16, 0), s), color]]
		if arm:
			parts.append([Prims.sphere(), _xf(Vector3(0, -0.3, 0), _sphere(0.06)), skin])
		_limbs[key] = Prims.merge(parts)
	return _limbs[key]


## Returns a Node3D whose origin is at the feet.
static func make(look: Dictionary, low: bool) -> Node3D:
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	body.name = "Body"
	root.add_child(body)
	if not low:
		for n: String in ["LegL", "LegR", "ArmL", "ArmR"]:
			var mi := MeshInstance3D.new()
			mi.name = n
			mi.material_override = material(low)
			body.add_child(mi)
	apply_look(root, look, low)
	return root


static func apply_look(root: Node3D, look: Dictionary, low: bool) -> void:
	var body: MeshInstance3D = root.get_node("Body")
	body.mesh = body_mesh(look, low)
	body.material_override = material(low)
	if body.has_node("LegL"):
		var legs: Array[String] = ["LegL", "LegR"]
		var arms: Array[String] = ["ArmL", "ArmR"]
		for i in 2:
			var leg: MeshInstance3D = body.get_node(legs[i])
			leg.mesh = limb_mesh(look["pants"], look["skin"], false)
			leg.position = Vector3(-0.1 if i == 0 else 0.1, 0.3, 0)
			var arm: MeshInstance3D = body.get_node(arms[i])
			arm.mesh = limb_mesh(look["shirt"], look["skin"], true)
			arm.position = Vector3(-0.25 if i == 0 else 0.25, 0.66, 0)
			arm.rotation.z = -0.25 if i == 0 else 0.25


## Bob and swing while walking (the only animation in the MVP, GDD 23).
static func bob(node: Node3D, t: float, moving: bool) -> void:
	var body := node.get_node_or_null("Body") as Node3D
	if body == null:
		return
	var ph := t * 10.0
	body.position.y = absf(sin(ph)) * 0.05 if moving else 0.0
	if body.has_node("LegL"):
		var sw := sin(ph) * 0.6 if moving else 0.0
		(body.get_node("LegL") as Node3D).rotation.x = sw
		(body.get_node("LegR") as Node3D).rotation.x = -sw
		(body.get_node("ArmL") as Node3D).rotation.x = -sw * 0.8
		(body.get_node("ArmR") as Node3D).rotation.x = sw * 0.8
