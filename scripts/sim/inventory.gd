class_name Inventory
extends RefCounted
## Inventory as Dictionary: product_id -> Array of [qty, expires_day] batches (FIFO by expiry).


static func add(inv: Dictionary, product: String, qty: int, expires_day: int) -> void:
	if qty <= 0:
		return
	if not inv.has(product):
		inv[product] = []
	var batches: Array = inv[product]
	batches.append([qty, expires_day])
	batches.sort_custom(func(a: Array, b: Array) -> bool: return int(a[1]) < int(b[1]))


static func count(inv: Dictionary, product: String) -> int:
	var n := 0
	for b: Array in inv.get(product, []):
		n += int(b[0])
	return n


static func take(inv: Dictionary, product: String, qty: int = 1) -> bool:
	if count(inv, product) < qty:
		return false
	var batches: Array = inv[product]
	var need := qty
	while need > 0:
		var b: Array = batches[0]
		var take_n := mini(need, int(b[0]))
		b[0] = int(b[0]) - take_n
		need -= take_n
		if int(b[0]) <= 0:
			batches.remove_at(0)
	return true


## Removes batches whose expires_day <= day. Returns product -> spoiled qty.
static func expire(inv: Dictionary, day: int) -> Dictionary:
	var spoiled := {}
	for p: String in inv.keys():
		var batches: Array = inv[p]
		var keep: Array = []
		for b: Array in batches:
			if int(b[1]) <= day:
				spoiled[p] = int(spoiled.get(p, 0)) + int(b[0])
			else:
				keep.append(b)
		inv[p] = keep
	return spoiled


static func expires_day_for(day: int, shelf_days: int) -> int:
	return day if shelf_days <= 0 else day + shelf_days - 1
