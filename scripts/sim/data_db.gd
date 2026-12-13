class_name DataDB
extends RefCounted
## Loads every JSON file in res://data once and checks required fields.

const FILES := {
	"balance": "res://data/balance.json",
	"segments": "res://data/segments.json",
	"products": "res://data/products.json",
	"staff": "res://data/staff.json",
	"districts": "res://data/districts.json",
	"shops": "res://data/shops.json",
	"competitors": "res://data/competitors.json",
	"tactics": "res://data/tactics.json",
	"policies": "res://data/policies.json",
	"council": "res://data/council.json",
	"events": "res://data/events.json",
	"npcs": "res://data/npcs.json",
	"concepts": "res://data/concepts.json",
	"quests": "res://data/story/quests.json",
	"acts": "res://data/story/acts.json",
	"endings": "res://data/story/endings.json",
	"letters": "res://data/story/letters.json",
	"scenes": "res://data/story/scenes.json",
	"dialogue": "res://data/dialogue/lines.json",
}

const REQUIRED := {
	"segments": ["segments", ["id", "name", "budget", "sensitivity", "peaks", "likes"]],
	"products": ["products", ["id", "name", "cost", "ref_price", "shelf_days", "available", "supplier"]],
	"staff": ["staff", ["id", "name", "skill", "wage", "temperament", "local"]],
	"districts": ["districts", ["id", "name", "population"]],
	"shops": ["shops", ["id", "name", "owner", "base_revenue", "fixed_cost", "cash", "jobs"]],
	"competitors": ["competitors", ["id", "name", "owner", "district", "open_day", "menu", "weights"]],
	"tactics": ["tactics", ["id", "cost", "dirty", "responses"]],
	"policies": ["policies", ["id", "name"]],
	"events": ["events", ["id", "name", "options"]],
	"npcs": ["npcs", ["id", "name", "temperament", "trust"]],
	"concepts": ["concepts", ["id", "name"]],
	"quests": ["quests", ["id", "giver", "available_day", "name"]],
}

static var _cache: Dictionary = {}


static func load_all(force: bool = false) -> Dictionary:
	if not _cache.is_empty() and not force:
		return _cache
	var db := {}
	for key: String in FILES.keys():
		db[key] = load_json(FILES[key])
	_normalize(db)
	var errors := validate(db)
	for e in errors:
		push_error("DataDB: " + e)
	db["index"] = _build_index(db)
	_cache = db
	return db


static func load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("DataDB: missing file %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		push_error("DataDB: invalid JSON in %s" % path)
		return {}
	return parsed


## JSON numbers are floats; day lists are compared with Array.has(int), which does not match 24.0,
## so day lists become int arrays here.
static func _normalize(db: Dictionary) -> void:
	var t: Dictionary = (db.get("balance", {}) as Dictionary).get("time", {})
	for key: String in ["council_days", "festival_days", "offer_days"]:
		if t.has(key):
			var out: Array = []
			for v: Variant in t[key]:
				out.append(int(v))
			t[key] = out


## Returns a list of human-readable errors (empty when everything is fine).
static func validate(db: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	for key: String in REQUIRED.keys():
		var spec: Array = REQUIRED[key]
		var list_key: String = spec[0]
		var fields: Array = spec[1]
		var file: Dictionary = db.get(key, {})
		if not file.has(list_key):
			errors.append("%s: missing list '%s'" % [key, list_key])
			continue
		var items: Array = file[list_key]
		for i in items.size():
			var item: Dictionary = items[i]
			for f: String in fields:
				if not item.has(f):
					errors.append("%s[%d] (%s): missing field '%s'" % [key, i, str(item.get("id", "?")), f])
	return errors


static func _build_index(db: Dictionary) -> Dictionary:
	var idx := {}
	for pair: Array in [["segments", "segments"], ["products", "products"], ["staff", "staff"], ["districts", "districts"],
			["shops", "shops"], ["competitors", "competitors"], ["tactics", "tactics"], ["policies", "policies"],
			["events", "events"], ["npcs", "npcs"], ["quests", "quests"]]:
		var m := {}
		var file: Dictionary = db.get(pair[0], {})
		for item: Dictionary in file.get(pair[1], []):
			m[str(item["id"])] = item
		idx[pair[0]] = m
	return idx
