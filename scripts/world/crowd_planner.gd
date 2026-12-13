class_name CrowdPlanner
extends RefCounted
## Turns the sim's shop choices for one hour (today.visits) into a small list of NPCs to show.
## Shop-bound NPCs are a scaled-down copy of what the choice model decided, so the share of people
## walking to each shop equals the model's result (GDD 22, Mốc 2 #3). Wanderers fill the streets
## in proportion to each district's population at that hour.


## visits_hour: {district: {segment: {shop: count}}}. Returns Array of {district, segment, shop}.
## `budget` = how many shop-bound NPCs to show this hour.
static func shop_orders(visits_hour: Dictionary, budget: int) -> Array:
	var keys: Array = []
	var counts: Array = []
	var total := 0
	for d: String in visits_hour.keys():
		var dd: Dictionary = visits_hour[d]
		for g: String in dd.keys():
			var gd: Dictionary = dd[g]
			for shop: String in gd.keys():
				var k := int(gd[shop])
				if k > 0:
					keys.append([d, g, shop])
					counts.append(k)
					total += k
	var out: Array = []
	if total == 0 or budget <= 0:
		return out
	var n := mini(budget, total)
	# largest remainder: each cell gets floor(share) then the biggest remainders get one more
	var alloc: Array[int] = []
	var rema: Array = []
	var used := 0
	for i in counts.size():
		var exact := float(counts[i]) * n / total
		var f := floori(exact)
		alloc.append(f)
		used += f
		rema.append([exact - f, i])
	rema.sort_custom(func(a: Array, b: Array) -> bool:
		return float(a[0]) > float(b[0]) or (float(a[0]) == float(b[0]) and int(a[1]) < int(b[1])))
	for j in n - used:
		alloc[int(rema[j][1])] += 1
	for i in keys.size():
		for c in alloc[i]:
			out.append({"district": keys[i][0], "segment": keys[i][1], "shop": keys[i][2]})
	return out


## Total chosen per shop in one hour (for checks and tests).
static func shop_totals(visits_hour: Dictionary) -> Dictionary:
	var out := {}
	for d: String in visits_hour.keys():
		for g: String in (visits_hour[d] as Dictionary).keys():
			var gd: Dictionary = visits_hour[d][g]
			for shop: String in gd.keys():
				out[shop] = int(out.get(shop, 0)) + int(gd[shop])
	return out


## Wanderers: pops = {district: {segment: people}}; returns `n` orders spread by population.
static func wander_orders(r: RandomNumberGenerator, pops: Dictionary, n: int) -> Array:
	var keys: Array = []
	var weights: Array = []
	for d: String in pops.keys():
		for g: String in (pops[d] as Dictionary).keys():
			var w := float(pops[d][g])
			if w > 0.0:
				keys.append([d, g])
				weights.append(w)
	var out: Array = []
	if keys.is_empty():
		return out
	for i in n:
		var k: Array = keys[SimRng.weighted_index(r, weights)]
		out.append({"district": k[0], "segment": k[1], "shop": ""})
	return out
