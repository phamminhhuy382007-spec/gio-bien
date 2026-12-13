class_name GameState
extends RefCounted
## The whole game state. Plain data only, serializable with to_dict()/from_dict().

const PLAIN_FIELDS: Array[String] = [
	"seed_value", "day", "minute", "cash", "debt", "debt_paid_total", "loans", "quality", "reputation",
	"menu", "prices", "inventory", "supplier_local", "staff", "flags", "loyal", "shops", "competitors",
	"policies", "events_seen", "research", "plans", "quests", "festival", "council_results", "letters",
	"concepts", "knowledge_points", "ethics_score", "cumulative_profit", "vitality", "vitality_parts",
	"history", "today", "modifiers", "sold", "bankrupt", "debt_status", "resort_result", "ending",
	"offers", "log", "tactic_log", "unethical_log", "lots", "week_start_cash", "met_borrowers", "quiz_log",
	"vendor_loans", "final_score", "rank", "pending",
]

var seed_value: int = 0
var day: int = 1
var minute: int = 0
var rng: SimRng = null

var cash: int = 0
var debt: int = 0
var debt_paid_total: int = 0
var loans: Array = []
var quality: float = 0.4
var reputation: Dictionary = {}
var menu: Array = []
var prices: Dictionary = {}
var inventory: Dictionary = {}
var supplier_local: Dictionary = {}
var staff: Array = []
var flags: Dictionary = {}
var loyal: Dictionary = {}
var npcs: Dictionary = {}  # id -> EmotionModel
var shops: Dictionary = {}
var competitors: Dictionary = {}
var policies: Array = []
var events_seen: Dictionary = {}
var research: Dictionary = {}
var plans: Array = []
var quests: Dictionary = {}
var festival: Dictionary = {}
var council_results: Array = []
var letters: Array = []
var concepts: Array = []
var knowledge_points: int = 0
var ethics_score: int = 30
var cumulative_profit: int = 0
var vitality: float = 0.0
var vitality_parts: Dictionary = {}
var history: Array = []
var today: Dictionary = {}
var modifiers: Array = []
var sold: bool = false
var bankrupt: bool = false
var debt_status: String = ""
var resort_result: String = ""
var ending: String = ""
var offers: Array = []
var log: Array = []
var tactic_log: Array = []
var unethical_log: Array = []
var lots: int = 3
var week_start_cash: int = 0
var met_borrowers: Array = []
var quiz_log: Array = []
var vendor_loans: Array = []
var final_score: float = 0.0
var rank: String = ""
var pending: Array = []   # questions waiting for the player (DayRunner.ASK)


func npc(id: String) -> EmotionModel:
	return npcs.get(id, null)


func trust_of(id: String) -> float:
	var m: EmotionModel = npcs.get(id, null)
	return m.get_value("trust") if m != null else 50.0


func add_log(type: String, payload: Dictionary) -> void:
	log.append({"day": day, "game_time": minute, "type": type, "payload": payload})


func has_modifier(kind: String) -> bool:
	for m: Dictionary in modifiers:
		if str(m["kind"]) == kind and day <= int(m["until"]):
			return true
	return false


func modifier_sum(kind: String, key: String = "value") -> float:
	var s := 0.0
	for m: Dictionary in modifiers:
		if str(m["kind"]) == kind and day <= int(m["until"]) and day >= int(m.get("from", 0)):
			s += float(m.get(key, 0.0))
	return s


func add_modifier(kind: String, value: float, until_day: int, extra: Dictionary = {}) -> void:
	var m := {"kind": kind, "value": value, "until": until_day, "from": day}
	m.merge(extra, true)
	modifiers.append(m)


func to_dict() -> Dictionary:
	var d := {}
	for f in PLAIN_FIELDS:
		var v: Variant = get(f)
		if v is Dictionary or v is Array:
			d[f] = v.duplicate(true)
		else:
			d[f] = v
	var nd := {}
	for k: String in npcs.keys():
		nd[k] = (npcs[k] as EmotionModel).to_dict()
	d["npcs"] = nd
	d["rng"] = rng.to_dict() if rng != null else {}
	return d


static func from_dict(d: Dictionary) -> GameState:
	var s := GameState.new()
	for f in PLAIN_FIELDS:
		if d.has(f):
			var v: Variant = d[f]
			if v is Dictionary or v is Array:
				s.set(f, v.duplicate(true))
			else:
				s.set(f, v)
	var nd: Dictionary = d.get("npcs", {})
	for k: String in nd.keys():
		s.npcs[k] = EmotionModel.from_dict(nd[k])
	s.rng = SimRng.from_dict(d.get("rng", {}))
	return s


## JSON round trip that keeps ints as ints (JSON.from_native) and floats bit-exact, so a loaded game
## continues exactly like the original (used by save files and tests).
static func to_json(state: GameState) -> String:
	return JSON.stringify(JSON.from_native(_exact(state.to_dict())), "", true, true)


static func from_json(text: String) -> GameState:
	var parsed: Variant = JSON.parse_string(text)
	return from_dict(_unexact(JSON.to_native(parsed)))


## Floats become "x:<16 hex digits of the IEEE-754 double>".
static func _exact(v: Variant) -> Variant:
	if v is float:
		return "x:" + PackedFloat64Array([v]).to_byte_array().hex_encode()
	if v is Dictionary:
		var d := {}
		for k: Variant in (v as Dictionary).keys():
			d[k] = _exact(v[k])
		return d
	if v is Array:
		var a: Array = []
		for e: Variant in v:
			a.append(_exact(e))
		return a
	return v


static func _unexact(v: Variant) -> Variant:
	if v is String and (v as String).begins_with("x:") and (v as String).length() == 18:
		return (v as String).substr(2).hex_decode().decode_double(0)
	if v is Dictionary:
		var d := {}
		for k: Variant in (v as Dictionary).keys():
			d[k] = _unexact(v[k])
		return d
	if v is Array:
		var a: Array = []
		for e: Variant in v:
			a.append(_unexact(e))
		return a
	return v
