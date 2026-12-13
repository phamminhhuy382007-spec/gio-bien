class_name VoxelGrid
extends RefCounted
## Dense grid of 1 m blocks (0 = air). Block (x, y, z) fills [x, x+1] × [y, y+1] × [z, z+1].
## Only used to build the static town mesh once (GDD 4.2: built in code, no textures).

var ox: int
var oy: int
var oz: int
var sx: int
var sy: int
var sz: int
var data := PackedByteArray()
var solid_count := 0


func _init(origin: Vector3i, size: Vector3i) -> void:
	ox = origin.x
	oy = origin.y
	oz = origin.z
	sx = size.x
	sy = size.y
	sz = size.z
	data.resize(sx * sy * sz)
	data.fill(0)


func inside(x: int, y: int, z: int) -> bool:
	return x >= ox and y >= oy and z >= oz and x < ox + sx and y < oy + sy and z < oz + sz


func index(x: int, y: int, z: int) -> int:
	return (x - ox) + sx * ((z - oz) + sz * (y - oy))


func get_block(x: int, y: int, z: int) -> int:
	if not inside(x, y, z):
		return 0
	return data[index(x, y, z)]


func set_block(x: int, y: int, z: int, t: int) -> void:
	if not inside(x, y, z):
		return
	var i := index(x, y, z)
	if data[i] == 0 and t != 0:
		solid_count += 1
	elif data[i] != 0 and t == 0:
		solid_count -= 1
	data[i] = t


## Fill an axis-aligned box of blocks, both corners included.
func fill(a: Vector3i, b: Vector3i, t: int) -> void:
	for y in range(mini(a.y, b.y), maxi(a.y, b.y) + 1):
		for z in range(mini(a.z, b.z), maxi(a.z, b.z) + 1):
			for x in range(mini(a.x, b.x), maxi(a.x, b.x) + 1):
				set_block(x, y, z, t)


## Highest solid block in a column (oy - 1 when empty).
func top(x: int, z: int) -> int:
	for y in range(oy + sy - 1, oy - 1, -1):
		if get_block(x, y, z) != 0:
			return y
	return oy - 1
