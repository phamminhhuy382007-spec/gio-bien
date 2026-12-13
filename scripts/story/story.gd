class_name Story
extends RefCounted
## Story content helpers (GDD 2, 15.5), pure functions over the data and the game state so tests can
## call them without the UI: which scene or letter is due, the letter-8 and epilogue text for an
## ending, and what a named NPC says (role, dominant emotion, context, act).

const ROLE_TYPE := {"supplier": "supplier", "rival": "rival", "vendor": "vendor", "council": "council",
	"hailong": "hailong", "bank": "bank"}
const CONTEXTS := ["greet", "survey", "quest", "rumor", "policy", "rival", "resort", "closed"]
const EMOTIONS := ["joy", "sadness", "anger", "fear", "trust", "neutral"]
const ACT_SCENES := {8: "act2", 15: "act3", 22: "act4"}


static func act_of(day: int) -> int:
	return clampi((day - 1) / 7 + 1, 1, 4)


static func player_name(s: GameState) -> String:
	var n := str(s.flags.get("player_name", ""))
	return n if n != "" else Locale.pick({"vi": "cháu", "en": "you"})


static func fill(text: String, s: GameState, extra: Dictionary = {}) -> String:
	var out := text.replace("{name}", player_name(s))
	for k: String in extra.keys():
		out = out.replace("{%s}" % k, str(extra[k]))
	return out


static func seen(s: GameState, key: String) -> bool:
	return (s.flags.get("seen", []) as Array).has(key)


static func mark_seen(s: GameState, key: String) -> void:
	if not s.flags.has("seen"):
		s.flags["seen"] = []
	if not (s.flags["seen"] as Array).has(key):
		(s.flags["seen"] as Array).append(key)


## The next scene to play at this moment, or "" (opening, act intros, festival, Hai Long's offers).
static func due_scene(s: GameState) -> String:
	if s.day == 1 and not seen(s, "opening"):
		return "opening"
	for d: int in ACT_SCENES.keys():
		if s.day >= d and s.day < d + 7 and not seen(s, ACT_SCENES[d]):
			return ACT_SCENES[d]
	if bool(s.festival.get("happened", false)) and s.day >= 24 and not seen(s, "festival"):
		return "festival"
	for p: Dictionary in s.pending:
		if str(p["kind"]) == "offer" and not seen(s, "offer_%d" % int(p["offer"])):
			return "offer_%d" % int(p["offer"])
	return ""


static func scene_panels(db: Dictionary, key: String) -> Array:
	var sc: Dictionary = db["scenes"]["scenes"]
	if key.begins_with("offer_"):
		return sc["offer"]
	return sc.get(key, [])


## Letters unlocked but not opened yet, oldest first.
static func unread_letters(s: GameState) -> Array:
	var out: Array = []
	var read: Array = s.flags.get("letters_read", [])
	for n: Variant in s.letters:
		if not read.has(int(n)):
			out.append(int(n))
	out.sort()
	return out


static func mark_letter_read(s: GameState, n: int) -> void:
	if not s.flags.has("letters_read"):
		s.flags["letters_read"] = []
	if not (s.flags["letters_read"] as Array).has(n):
		(s.flags["letters_read"] as Array).append(n)


## {title, body} of letter n in the current language; letter 8 depends on the ending.
static func letter(db: Dictionary, s: GameState, n: int) -> Dictionary:
	var L: Dictionary = db["letters"]
	if n == 8:
		var e := s.ending if s.ending != "" else "E3"
		return {"title": Locale.pick(L["letter8"]["title"]), "body": fill(Locale.pick(L["letter8"][e]), s)}
	for l: Dictionary in L["letters"]:
		if int(l["id"]) == n:
			return {"title": Locale.pick(l["title"]), "body": fill(Locale.pick(l["body"]), s)}
	return {"title": "", "body": ""}


# ---------------------------------------------------------------- ending and epilogue

## Panels of the ending scene, plus the E4 contract line, ready to show.
static func ending_panels(db: Dictionary, s: GameState) -> Array:
	var e := s.ending if s.ending != "" else "E3"
	var out: Array = (db["scenes"]["endings"][e] as Array).duplicate(true)
	if e == "E4":
		var good := s.vitality >= 50.0 or _clauses(s).size() >= 2
		var t: Dictionary = db["scenes"]["e4_after"]["good" if good else "bad"]
		var last: Dictionary = (out[-1] as Dictionary).duplicate(true)
		last["text"] = {"vi": str(last["text"]["vi"]) + " " + str(t["vi"]), "en": str(last["text"]["en"]) + " " + str(t["en"])}
		out[-1] = last
	return out


static func _clauses(s: GameState) -> Array:
	return s.flags.get("sale_clauses", [])


## Epilogue lines (GDD 2.7): one on ethics, one each on Ms Hạnh, Tuấn and Uncle Năm.
static func epilogue(db: Dictionary, s: GameState) -> Array[String]:
	var ep: Dictionary = db["scenes"]["epilogue"]
	var keys: Array[String] = []
	keys.append("ethics_high" if s.ethics_score >= 50 else ("ethics_low" if s.ethics_score < 20 or not s.unethical_log.is_empty() and s.ethics_score < 30 else "ethics_mid"))
	if _competitor_closed(s, "song"):
		keys.append("hanh_closed")
	else:
		keys.append("hanh_good" if bool(s.flags.get("hanh_plan", false)) or _trust(s, "co_hanh") >= 60.0 else "hanh_cold")
	if _competitor_closed(s, "may"):
		keys.append("tuan_closed")
	else:
		keys.append("tuan_partner" if bool(s.flags.get("tuan_partner", false)) or bool(s.flags.get("street_card", false)) else "tuan_rival")
	keys.append("nam_good" if _trust(s, "chu_nam") >= 55.0 or str(s.quests.get("Q1", "")) == "done" else "nam_cold")
	var out: Array[String] = []
	for k in keys:
		out.append(fill(Locale.pick(ep[k]), s))
	return out


static func _competitor_closed(s: GameState, cid: String) -> bool:
	var c: Dictionary = s.competitors.get(cid, {})
	return bool(c.get("closed", false))


static func _trust(s: GameState, id: String) -> float:
	var m: EmotionModel = s.npcs.get(id, null)
	return m.get_value("trust") if m != null else 0.0


# ---------------------------------------------------------------- dialogue (GDD 15.5)

## What is going on around this NPC today, most specific first.
static func context_for(db: Dictionary, s: GameState, npc_id: String) -> Dictionary:
	var idx: Dictionary = db["index"]
	for qid: String in s.quests.keys():
		var q: Dictionary = idx["quests"].get(qid, {})
		if str(q.get("giver", "")) == npc_id and str(s.quests[qid]) == "available":
			return {"context": "quest"}
	for t: Dictionary in s.tactic_log:
		if int(t.get("day", -99)) >= s.day - 2:
			var tid := str(t.get("tactic", ""))
			var rival := Locale.pick(idx["competitors"][str(t["competitor"])]["name"]) if idx["competitors"].has(str(t.get("competitor", ""))) else ""
			return {"context": "rumor" if tid == "rumor" or tid == "fake_review" else "rival", "rival": rival}
	for sid: String in s.shops.keys():
		var sh: Dictionary = s.shops[sid]
		if not bool(sh.get("open", true)) and int(sh.get("closed_day", -99)) >= s.day - 3:
			return {"context": "closed", "shop": Locale.pick(idx["shops"][sid]["name"])}
	for p: Dictionary in s.policies:
		var ad := int(p.get("announce_day", -99))
		if ad <= s.day and ad >= s.day - 2:
			return {"context": "policy", "policy": Locale.pick(idx["policies"][str(p["id"])]["name"]) if idx["policies"].has(str(p["id"])) else ""}
	if s.day >= 15:
		return {"context": "resort"}
	return {"context": "greet"}


static func npc_type(db: Dictionary, npc_id: String) -> String:
	var n: Dictionary = db["index"]["npcs"].get(npc_id, {})
	return str(ROLE_TYPE.get(str(n.get("role", "vendor")), "vendor"))


## One line for this NPC now. `ctx` overrides the detected context (tests use it).
static func npc_line(db: Dictionary, s: GameState, npc_id: String, rng: RandomNumberGenerator, ctx: Dictionary = {}) -> String:
	var D: Dictionary = db["dialogue"]
	var c := ctx if not ctx.is_empty() else context_for(db, s, npc_id)
	var context := str(c["context"])
	var m: EmotionModel = s.npcs.get(npc_id, null)
	var emo := m.dominant() if m != null else "neutral"
	var named: Dictionary = D["named"].get(npc_id, {})
	if context == "greet" and not named.is_empty() and rng.randf() < 0.6:
		var acts: Array = named[str(act_of(s.day))]
		return fill(Locale.pick(acts[rng.randi() % acts.size()]), s)
	var openers: Array = D["openers"][emo]
	var bodies: Array = D["bodies"][npc_type(db, npc_id)][context]
	var text := Locale.pick(openers[rng.randi() % openers.size()]) + " " + Locale.pick(bodies[rng.randi() % bodies.size()])
	return fill(text, s, {"policy": c.get("policy", ""), "rival": c.get("rival", ""), "shop": c.get("shop", "")})



## For tools and screenshots: act as if every story moment up to today was already seen.
static func skip_story(s: GameState) -> void:
	if not s.flags.has("player_name"):
		s.flags["player_name"] = "An"
	for k: String in ["opening", "act2", "act3", "act4", "festival", "offer_0", "offer_1"]:
		mark_seen(s, k)
	for n: Variant in s.letters:
		mark_letter_read(s, int(n))
	s.flags["tutorial_done"] = true
