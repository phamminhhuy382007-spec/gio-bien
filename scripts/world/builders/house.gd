class_name HouseBuilder
extends RefCounted
## Building = box + prism roof + thin boxes for door, windows, awning (GDD 4.2).

const WALLS: Array[Color] = [Color("#fdf6e3"), Color("#f7e7ce"), Color("#e8f1f2"), Color("#fbe3e8"), Color("#e6f4ea"), Color("#fff1c9")]
const AWNINGS := {"player": Color("#4fb3a9"), "rival": Color("#e07a5f"), "vendor": Color("#f2cc8f")}
const ROOF_H := 1.6
const MARGIN := 0.35


static func add(batch: MeshBatch, map: TownMap, b: Dictionary, roof_color: Color) -> void:
	var t := map.tile_m
	var x0 := int(b["x"]) * t + MARGIN
	var z0 := int(b["y"]) * t + MARGIN
	var sx := int(b["w"]) * t - 2.0 * MARGIN
	var sz := int(b["h"]) * t - 2.0 * MARGIN
	var hgt := TownMap.building_height(b)
	var center := Vector3(x0 + sx * 0.5, 0.0, z0 + sz * 0.5)
	var v := Prims.hash01(int(b["x"]), int(b["y"]))
	var wall := WALLS[int(v * WALLS.size()) % WALLS.size()]
	var kind := str(b["kind"])
	if kind == "civic":
		wall = Color("#f4f1de")
	elif kind == "office" or kind == "bank":
		wall = Color("#dfe7ef").lerp(Color("#c9d6e3"), v)
	batch.box(center, Vector3(sx, hgt, sz), wall)
	# Roof: ridge along the longer side
	var roof := roof_color.lerp(Color.WHITE, 0.15 * v)
	var along_x := sx > sz
	var across := (sz if along_x else sx) + 0.6
	var length := (sx if along_x else sz) + 0.6
	var basis := Basis(Vector3.UP, PI * 0.5 if along_x else 0.0).scaled(Vector3(across, ROOF_H, length))
	if kind == "office" or kind == "bank":
		batch.box(center + Vector3(0, hgt, 0), Vector3(sx + 0.3, 0.4, sz + 0.3), roof)  # flat roof
	else:
		batch.add("prism", Prims.prism(), Transform3D(basis, center + Vector3(0, hgt + ROOF_H * 0.5, 0)), roof)
	# Facade: side that faces the door cell
	var door := map.cell_to_world(map.door_cell(b))
	var dir := door - center
	var normal: Vector3
	var half: float
	var face_w: float
	if absf(dir.x) / sx > absf(dir.z) / sz:
		normal = Vector3(signf(dir.x), 0, 0)
		half = sx * 0.5
		face_w = sz
	else:
		normal = Vector3(0, 0, signf(dir.z))
		half = sz * 0.5
		face_w = sx
	var side := normal.cross(Vector3.UP)
	var yaw := atan2(normal.x, normal.z)
	var face := center + normal * (half + 0.04)
	# door slides along the facade towards the door cell
	var off := clampf((door - center).dot(side), -face_w * 0.5 + 0.8, face_w * 0.5 - 0.8)
	batch.box(face + side * off, Vector3(1.1, 2.1, 0.12), Color("#8d6e63"), yaw)
	# windows on each floor
	var floors := int(b.get("floors", 1))
	var n_win := maxi(1, int(face_w / 2.2))
	for f in floors:
		for i in n_win:
			var s := -face_w * 0.5 + (i + 0.5) * face_w / n_win
			if f == 0 and absf(s - off) < 1.2:
				continue
			batch.box(face + side * s + Vector3(0, f * 3.0 + 1.2, 0), Vector3(0.9, 0.9, 0.1), Color("#9fd3e6"), yaw)
	# shop awning and sign
	if AWNINGS.has(kind):
		var col: Color = AWNINGS[kind]
		batch.box(face + normal * 0.6 + Vector3(0, 2.3, 0), Vector3(face_w * 0.9, 0.15, 1.2), col, yaw)
		batch.box(face + Vector3(0, 2.6, 0) + normal * 0.02, Vector3(face_w * 0.6, 0.6, 0.08), col.darkened(0.25), yaw)
