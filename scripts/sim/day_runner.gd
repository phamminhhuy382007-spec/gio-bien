class_name DayRunner
extends RefCounted
## Runs the simulation day by day. All game logic lives here or in the pure helper classes.
## UI and the headless simulate tool send commands (cmd_*) and call run_day().
## Optional `strategy` (SimStrategy) answers the decisions the player would make.

const OPEN_MIN := 120      # 08:00 in minutes since 06:00
const SPLIT_MIN := 510     # 14:30
const CLOSE_MIN := 900     # 21:00
const DAY_MINUTES := 960   # 06:00–22:00
## A strategy returns ASK (or {"ask": true} / ASK_INT) when the player answers later through the UI.
## The question is then kept in state.pending until a resolve_* call (GDD 6: dialogs pause the clock).
const ASK := "?ask"
const ASK_INT := -2

var db: Dictionary
var bal: Dictionary
var idx: Dictionary
var state: GameState
var strategy: SimStrategy = null
var verbose_events: Array[String] = []  # short text lines for the simulate table


func _init(data: Dictionary) -> void:
	db = data
	bal = data["balance"]
	idx = data["index"]


# =====================================================================
# Setup
# =====================================================================

func new_state(seed_value: int) -> GameState:
	var s := GameState.new()
	state = s
	s.seed_value = seed_value
	s.rng = SimRng.new(seed_value)
	var st: Dictionary = bal["start"]
	s.cash = int(st["cash"])
	s.debt = int(st["debt"])
	s.quality = float(st["quality"])
	s.ethics_score = int(bal["ethics"]["start"])
	var overrides: Dictionary = st["reputation_overrides"]
	for seg: Dictionary in db["segments"]["segments"]:
		var id := str(seg["id"])
		s.reputation[id] = float(overrides.get(id, st["reputation_default"]))
		s.loyal[id] = {"count": 0, "trust_sum": 0.0}
	for p: Dictionary in db["products"]["products"]:
		var pid := str(p["id"])
		s.prices[pid] = int(p["ref_price"])
		s.supplier_local[pid] = false
		if bool(p["available"]):
			s.menu.append(pid)
			Inventory.add(s.inventory, pid, int(st["initial_stock"]), Inventory.expires_day_for(1, int(p["shelf_days"])))
	# NPCs
	var npc_data: Dictionary = db["npcs"]
	for n: Dictionary in npc_data["npcs"]:
		var base: Dictionary = (npc_data["baseline"] as Dictionary).duplicate()
		base["trust"] = float(n["trust"])
		s.npcs[str(n["id"])] = _make_emotion(base, str(n["temperament"]))
	for sid: String in st["staff"]:
		_add_staff(sid)
	# Small shops
	for shop: Dictionary in db["shops"]["shops"]:
		s.shops[str(shop["id"])] = {"cash": int(shop["cash"]), "open": true, "neg_days": 0, "revenue": 0,
			"local_today": 0, "base_mult": 1.0, "street_card": false, "festival": false}
	# Competitors
	for c: Dictionary in db["competitors"]["competitors"]:
		var prices := {}
		for pid: String in c["menu"]:
			prices[pid] = Economy.clamp_price(roundi(int(idx["products"][pid]["ref_price"]) * float(c["price_mult"])), bal)
		s.competitors[str(c["id"])] = {
			"open": int(c["open_day"]) <= 1, "closed": false, "menu": (c["menu"] as Array).duplicate(), "prices": prices,
			"quality": float(c["quality"]), "reputation": (c["reputation"] as Dictionary).duplicate(),
			"cash": int(c["cash"]), "neg_days": 0, "customers_today": 0, "customers_yesterday": 0,
			"by_segment": {}, "last_tactic_day": {}, "price_war_until": 0, "bogo_until": 0,
			"penalty_until": 0, "revenue_today": 0,
		}
	s.policies = Policies.schedule(s.rng.stream("policies"), db["policies"], _district_ids(), int(bal["time"]["days"]))
	s.research = {"surveys": 0, "evidence": [], "traffic": [], "observations": [], "reports": [], "survey_districts": []}
	for q: Dictionary in db["quests"]["quests"]:
		s.quests[str(q["id"])] = "locked"
	s.festival = {"started": false, "owners": [], "budget_paid": false, "permit": false, "happened": false, "failed": false}
	s.flags = {"support_active": false, "restructure_unlocked": false, "street_card": false, "paper_cups": false,
		"pos_machine": false, "upgraded": false, "delivery": false, "local_all": false, "hailong_strong": 0,
		"q1_discount": false, "q4_discount": false, "hanh_plan": false, "minh_support": false, "tuan_partner": false,
		"tourist_legacy": 1.0, "walking_street": false, "vendor_fund": false, "study_space": false, "first_price_change": false}
	s.lots = 3
	s.week_start_cash = s.cash
	_update_vitality(_tourists_today())
	s.today = _fresh_today()
	return s


func _make_emotion(base: Dictionary, temperament: String) -> EmotionModel:
	var m := EmotionModel.create(base, temperament)
	var e: Dictionary = bal["emotion"]
	m.drift_rate = float(e["drift"])
	m.trust_drift_rate = float(e["trust_drift"])
	m.intensity_scale = float(e["intensity_scale"])
	m.neutral_threshold = float(e["neutral_threshold"])
	return m


func _add_staff(sid: String) -> void:
	var d: Dictionary = idx["staff"][sid]
	state.staff.append({"id": sid, "skill": int(d["skill"]), "wage_mult": 1.0,
		"shift": "afternoon" if bool(d["afternoon_only"]) else "both", "low_days": 0, "quit_day": -1})
	var base: Dictionary = (db["npcs"]["staff_baseline"] as Dictionary).duplicate()
	state.npcs["staff_" + sid] = _make_emotion(base, str(d["temperament"]))


func _district_ids() -> Array:
	var out: Array = []
	for d: Dictionary in db["districts"]["districts"]:
		out.append(str(d["id"]))
	return out


func _fresh_today() -> Dictionary:
	return {"revenue": 0, "customers": 0, "by_segment": {}, "lost": {"price": 0, "stockout": 0, "wait": 0},
		"sold": {}, "income": {}, "expense": {}, "repay": 0, "cash_start": state.cash, "rep_delta": {},
		"delivery_revenue": 0, "spoiled": 0, "spoiled_value": 0, "event": "", "event_choice": "", "tactics": [],
		"policies_new": [], "closed_today": [], "unavailable_machine": false, "machine_half": false,
		"pop_mult": 1.0, "capacity_mult": 1.0, "quality_delta": 0.0, "close_min": CLOSE_MIN, "cost_mult": {},
		"suppliers_paid": [], "temp_worker": false, "paper_cups_cost": 0, "notes": [], "visits": {}}


# =====================================================================
# Money helpers (all cash changes go through these, so the ledger balances)
# =====================================================================

func earn(category: String, amount: int) -> void:
	state.cash += amount
	if category == "revenue":
		state.today["revenue"] = int(state.today["revenue"]) + amount
	else:
		var inc: Dictionary = state.today["income"]
		inc[category] = int(inc.get(category, 0)) + amount


func spend(category: String, amount: int) -> void:
	state.cash -= amount
	var ex: Dictionary = state.today["expense"]
	ex[category] = int(ex.get(category, 0)) + amount


func pay_back(amount: int) -> void:
	state.cash -= amount
	state.today["repay"] = int(state.today["repay"]) + amount


func add_ethics(d: int) -> void:
	var e: Dictionary = bal["ethics"]
	state.ethics_score = clampi(state.ethics_score + d, int(e["min"]), int(e["max"]))


func total_expense() -> int:
	var s := 0
	for k: String in (state.today["expense"] as Dictionary).keys():
		s += int(state.today["expense"][k])
	return s


func total_income() -> int:
	var s := 0
	for k: String in (state.today["income"] as Dictionary).keys():
		s += int(state.today["income"][k])
	return s


# =====================================================================
# Day loop
# =====================================================================

func is_over() -> bool:
	return state.ending != ""


func run_day() -> Dictionary:
	if is_over():
		return {}
	verbose_events.clear()
	start_day()
	if not state.sold:
		run_open_hours()
	return end_day()


func act() -> int:
	for a: Dictionary in db["acts"]["acts"]:
		if state.day >= int(a["first_day"]) and state.day <= int(a["last_day"]):
			return int(a["act"])
	return 4


func start_day() -> void:
	var s := state
	s.minute = 0
	s.today = _fresh_today()
	var day := s.day
	# Competitors opening
	for cid: String in s.competitors.keys():
		var c: Dictionary = s.competitors[cid]
		if not bool(c["closed"]) and not bool(c["open"]) and day >= int(idx["competitors"][cid]["open_day"]):
			c["open"] = true
			verbose_events.append("open:" + cid)
	# Policies: announcements and effects
	for p: Dictionary in s.policies:
		if int(p["announce_day"]) == day:
			s.add_log("policy_announced", {"id": p["id"], "effective_day": p["effective_day"]})
			s.today["policies_new"].append(p["id"])
			verbose_events.append("policy+" + str(p["id"]))
			if strategy != null:
				strategy.on_policy_announced(self, p)
		if int(p["effective_day"]) == day:
			_on_policy_effective(p)
	# Letters
	if day == 1:
		_unlock_letter(1)
	if day == 22:
		_unlock_letter(7)
	# Quests become available
	for q: Dictionary in db["quests"]["quests"]:
		var qid := str(q["id"])
		if s.quests[qid] == "locked" and day >= int(q["available_day"]):
			s.quests[qid] = "available"
			if qid == "Q8":
				s.festival["started"] = true
				_unlock_letter(6)
	# Festival
	if (bal["time"]["festival_days"] as Array).has(day):
		if day == int(bal["time"]["festival_days"][0]):
			if bool(s.festival["permit"]) and Festival.can_happen((s.festival["owners"] as Array).size(), bool(s.festival["budget_paid"]), true, bal):
				s.festival["happened"] = true
				s.quests["Q8"] = "done"
				s.knowledge_points += 1
				# communityTrust +10 that lasts: raise both the value and the baseline trust drifts back to.
				for nid: String in db["npcs"]["community"]:
					var m := s.npc(nid)
					m.add("trust", float(bal["festival"]["trust_bonus"]))
					m.baseline["trust"] = minf(100.0, float(m.baseline.get("trust", 0.0)) + float(bal["festival"]["trust_bonus"]))
				verbose_events.append("festival")
			elif bool(s.festival["started"]):
				s.festival["failed"] = true
				if s.quests["Q8"] != "done":
					s.quests["Q8"] = "failed"
	if day == int(bal["time"]["festival_days"][-1]) + 1 and bool(s.festival["happened"]):
		s.flags["tourist_legacy"] = float(bal["vitality"]["festival_legacy_mult"])
	# Staff leaving
	var keep: Array = []
	for st: Dictionary in s.staff:
		if int(st["quit_day"]) >= 0 and int(st["quit_day"]) <= day:
			s.add_log("fire", {"id": st["id"], "reason": "quit"})
			verbose_events.append("quit:" + str(st["id"]))
			continue
		keep.append(st)
	s.staff = keep
	# Hai Long offers
	for o: Dictionary in db["endings"]["offers"]:
		if int(o["day"]) == day and not s.sold:
			_handle_offer(int(o["price"]))
	# Random event
	var ev := RandomEvents.roll(s.rng.stream("events"), db["events"]["events"], day, s.events_seen, bal)
	if ev != "":
		s.events_seen[ev] = day
		s.today["event"] = ev
		var choice := "none"
		if strategy != null:
			choice = strategy.on_event(self, ev)
		if choice == ASK:
			s.pending.append({"kind": "event", "event": ev, "day": day})
		else:
			apply_event(ev, choice)
	# Morning decisions
	if strategy != null and not s.sold:
		strategy.on_morning(self)
	# Double shift mood hit (before opening so it affects service)
	for st: Dictionary in s.staff:
		if str(st["shift"]) == "both":
			s.npc("staff_" + str(st["id"])).appraise(-0.4, true, 0.1)


# ---------------------------------------------------------------------
# Open hours: demand, choice, counter
# ---------------------------------------------------------------------

func pop_multiplier() -> float:
	var d: Dictionary = bal["demand"]
	return float(d["pop_vitality_base"]) + float(d["pop_vitality_slope"]) * state.vitality / 100.0


func _closed_vendor_count() -> int:
	var c := 0
	for sid: String in state.shops.keys():
		if not bool(state.shops[sid]["open"]):
			c += 1
	return c


func _tourists_today() -> float:
	var v: Dictionary = bal["vitality"]
	var t := float(v["tourists_base_per_day"]) * float(state.flags.get("tourist_legacy", 1.0))
	if bool(state.flags.get("walking_street", false)):
		t *= 1.3
	if bool(state.festival.get("happened", false)) and (bal["time"]["festival_days"] as Array).has(state.day):
		t *= float(bal["festival"]["tourist_mult"])
	return t * pop_multiplier()


func district_multiplier(district: String) -> float:
	var m := 1.0
	var rw := Policies.find_active(state.policies, "road_works", state.day)
	if not rw.is_empty() and str(rw["district"]) == district:
		m *= float(idx["policies"]["road_works"]["traffic_mult"])
	if district == "old_market":
		m *= maxf(0.5, 1.0 - float(bal["demand"]["closed_shop_pop_loss"]) * _closed_vendor_count())
		if str(state.flags.get("resort_parking", "")) == "yes":
			m *= 0.95
	return m


func population(district: Dictionary, segment: String) -> float:
	var base := float((district["population"] as Dictionary).get(segment, 0))
	var p := base * pop_multiplier() * district_multiplier(str(district["id"])) * float(state.today["pop_mult"])
	if segment == "tourist":
		p *= _tourists_today() / pop_multiplier() / float(bal["vitality"]["tourists_base_per_day"])
	if segment == "student" and bool(state.flags.get("study_space", false)) and (str(district["id"]) == "old_market" or str(district["id"]) == "school"):
		p *= 1.15
	return p


func player_menu_today(hour: int = 12) -> Array:
	var out: Array = []
	for pid: String in state.menu:
		var p: Dictionary = idx["products"][pid]
		if bool(p.get("machine", false)):
			if bool(state.today["unavailable_machine"]):
				continue
			if bool(state.today["machine_half"]) and hour < 14:
				continue
		out.append(pid)
	return out


func player_shop_spec(segment: String, district: String, distance: float) -> Dictionary:
	var s := state
	var mods := 0.0
	mods += s.modifier_sum("response_bonus")
	if segment == "student" or segment == "tourist":
		mods += s.modifier_sum("social")
	for m: Dictionary in s.modifiers:
		if str(m["kind"]) == "flyers" and s.day <= int(m["until"]) and str(m.get("district", "")) == district:
			mods += float(m["value"])
		if str(m["kind"]) == "copied" and s.day <= int(m["until"]) and (m.get("segments", []) as Array).has(segment):
			mods -= float(m["value"])
		if str(m["kind"]) == "own_event" and s.day <= int(m["until"]) and _is_weekend(s.day):
			mods += float(m["value"])
	if segment == "tourist":
		if bool(s.flags["paper_cups"]):
			mods += 0.3
		for st: Dictionary in s.staff:
			mods += float(idx["staff"][st["id"]].get("tourist_bonus", 0.0))
	if bool(s.flags["street_card"]):
		mods += float(bal["demand"]["street_card_bonus"])
	var loyal: Dictionary = s.loyal[segment]
	var lc := int(loyal["count"])
	var loyalty := 0.0
	if lc > 0:
		loyalty = minf(1.0, float(lc) / float(bal["demand"]["loyal_full_count"])) * (float(loyal["trust_sum"]) / lc) / 250.0
	return {"menu": player_menu_today(), "prices": s.prices, "quality": clampf(s.quality + float(s.today["quality_delta"]), 0.0, 1.0),
		"reputation": s.reputation, "distance": distance, "promo": 0.0, "loyalty": loyalty, "modifiers": mods}


func competitor_shop_spec(cid: String, distance: float) -> Dictionary:
	var c: Dictionary = state.competitors[cid]
	var prices: Dictionary = (c["prices"] as Dictionary).duplicate()
	if state.day <= int(c["price_war_until"]):
		for k: String in prices.keys():
			prices[k] = roundi(int(prices[k]) * float(bal["competitor"]["price_war_mult"]))
	var mods := 0.0
	if state.day <= int(c["bogo_until"]) and _is_weekend(state.day):
		mods += float(bal["competitor"]["bogo_bonus"])
	if state.day <= int(c["penalty_until"]):
		mods -= float(bal["unethical"]["share_penalty"])
	return {"menu": c["menu"], "prices": prices, "quality": c["quality"], "reputation": c["reputation"],
		"distance": distance, "promo": 0.0, "loyalty": 0.0, "modifiers": mods}


func _is_weekend(day: int) -> bool:
	var dow := (day - 1) % 7  # 0 = Monday
	return dow == 5 or dow == 6


func run_open_hours() -> void:
	var s := state
	# An event must be answered before opening; an unanswered one counts as "none".
	for p: Dictionary in pending_of("event"):
		resolve_event("none")
	var r := s.rng.stream("demand")
	var demand: Dictionary = bal["demand"]
	var dist: Dictionary = db["districts"]["distances"]
	var player_d := str(db["districts"]["player_district"])
	var radius := float(demand["radius_m"])
	var arrivals: Array = []  # [minute, segment, delivery]
	for cid: String in s.competitors.keys():
		var c: Dictionary = s.competitors[cid]
		c["customers_yesterday"] = int(c["customers_today"])
		c["customers_today"] = 0
		c["revenue_today"] = 0
		c["by_segment"] = {}
	var player_by_seg := {}
	var close_hour := int(bal["time"]["close_hour"])
	if int(s.today["close_min"]) < CLOSE_MIN:
		close_hour = int(s.today["close_min"] / 60) + int(bal["time"]["day_start_hour"])
	for district: Dictionary in db["districts"]["districts"]:
		var did := str(district["id"])
		var d_player := float(dist[did][player_d])
		for seg: Dictionary in db["segments"]["segments"]:
			var sid := str(seg["id"])
			var pop0 := population(district, sid)
			if pop0 <= 0.0:
				continue
			# Options within radius (utilities constant for the day except machine half-day)
			var ids: Array = []
			var utils: Array = []
			var player_near := d_player <= radius
			if player_near:
				ids.append("_player")
				utils.append(ChoiceModel.utility(player_shop_spec(sid, did, d_player), seg, demand))
			for cid: String in s.competitors.keys():
				var c: Dictionary = s.competitors[cid]
				if not bool(c["open"]):
					continue
				var dc := float(dist[did][str(idx["competitors"][cid]["district"])])
				if dc <= radius:
					ids.append(cid)
					utils.append(ChoiceModel.utility(competitor_shop_spec(cid, dc), seg, demand))
			var probs := ChoiceModel.probabilities(utils)
			var delivery_p := 0.0
			if not player_near and bool(s.flags["delivery"]):
				var u_far := ChoiceModel.utility(player_shop_spec(sid, did, radius), seg, demand)
				var tmp := utils.duplicate()
				tmp.append(u_far)
				var pp := ChoiceModel.probabilities(tmp)
				delivery_p = pp[tmp.size() - 1] * float(demand["delivery_share"])
			for hour in range(int(bal["time"]["open_hour"]), close_hour):
				var need := SimRng.poisson(r, pop0 * ChoiceModel.need_prob(seg, hour, demand))
				if need <= 0:
					continue
				var counts := SimRng.multinomial(r, need, probs)
				for i in ids.size():
					var k: int = counts[i]
					if k <= 0:
						continue
					_record_visit(hour, did, sid, "player" if ids[i] == "_player" else str(ids[i]), k)
					if ids[i] == "_player":
						for j in k:
							arrivals.append([(hour - int(bal["time"]["day_start_hour"])) * 60 + r.randi_range(0, 59), sid, false])
					else:
						var c2: Dictionary = s.competitors[ids[i]]
						c2["customers_today"] = int(c2["customers_today"]) + k
						var bs: Dictionary = c2["by_segment"]
						bs[sid] = int(bs.get(sid, 0)) + k
						c2["revenue_today"] = int(c2["revenue_today"]) + k * _avg_liked_price(c2, seg)
				if delivery_p > 0.0:
					var kd := SimRng.binomial(r, need, delivery_p)
					for j in kd:
						arrivals.append([(hour - int(bal["time"]["day_start_hour"])) * 60 + r.randi_range(0, 59), sid, true])
	arrivals.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]))
	_run_counter(arrivals)


## Shop choices of the day by hour, district and segment, for the 3D crowd (GDD 22, Mốc 2 #3):
## today.visits["<hour>"]["<district>"]["<segment>"]["<shop>"] = people who chose that shop.
func _record_visit(hour: int, district: String, segment: String, shop: String, k: int) -> void:
	var v: Dictionary = state.today["visits"]
	var hk := str(hour)
	if not v.has(hk):
		v[hk] = {}
	var hd: Dictionary = v[hk]
	if not hd.has(district):
		hd[district] = {}
	var dd: Dictionary = hd[district]
	if not dd.has(segment):
		dd[segment] = {}
	var sd: Dictionary = dd[segment]
	sd[shop] = int(sd.get(shop, 0)) + k


func _avg_liked_price(c: Dictionary, seg: Dictionary) -> int:
	var menu: Array = c["menu"]
	var prices: Dictionary = c["prices"]
	var total := 0
	var n := 0
	for p: String in seg["likes"]:
		if menu.has(p):
			total += int(prices[p])
			n += 1
	if n == 0:
		for p: String in menu:
			total += int(prices[p])
			n += 1
	var avg := total / maxi(1, n)
	if state.day <= int(c["price_war_until"]):
		avg = roundi(avg * float(bal["competitor"]["price_war_mult"]))
	return avg


func service_minutes(skill: int, mood: float) -> float:
	return float(bal["staff"]["service_base"]) / (float(skill) * (0.7 + 0.3 * mood / 100.0))


func capacity_multiplier() -> float:
	var m := float(state.today["capacity_mult"])
	if not Policies.find_active(state.policies, "sidewalk_ban", state.day).is_empty() and not bool(state.flags["upgraded"]):
		m *= float(idx["policies"]["sidewalk_ban"]["capacity_mult"])
	return m


func _run_counter(arrivals: Array) -> void:
	var s := state
	var r := s.rng.stream("counter")
	var demand: Dictionary = bal["demand"]
	var cust_base: Dictionary = db["npcs"]["customer_baseline"]
	var servers: Array = []
	for st: Dictionary in s.staff:
		var shift := str(st["shift"])
		var start := OPEN_MIN if shift != "afternoon" else SPLIT_MIN
		var end := CLOSE_MIN if shift != "morning" else SPLIT_MIN
		end = mini(end, int(s.today["close_min"]))
		var mood := s.npc("staff_" + str(st["id"])).mood()
		servers.append({"free": start, "start": start, "end": end,
			"service": service_minutes(int(st["skill"]), mood) / capacity_multiplier()})
	if bool(s.today["temp_worker"]):
		servers.append({"free": OPEN_MIN, "start": OPEN_MIN, "end": int(s.today["close_min"]), "service": service_minutes(2, 60.0)})
	var rep_delta := {}
	var bad_reviews := 0
	for a: Array in arrivals:
		var t := int(a[0])
		var seg_id := str(a[1])
		var delivery := bool(a[2])
		var seg: Dictionary = idx["segments"][seg_id]
		var cust := _make_emotion(cust_base, "normal")
		var patience := r.randi_range(int(demand["patience_min"]), int(demand["patience_max"]))
		# pick server
		var best := -1
		var best_start := 1 << 30
		for i in servers.size():
			var sv: Dictionary = servers[i]
			var st0 := maxi(t, maxi(int(ceil(float(sv["free"]))), int(sv["start"])))
			if st0 < int(sv["end"]) and st0 < best_start:
				best_start = st0
				best = i
		var outcome := ""
		var wait := best_start - t
		if best < 0 or wait > patience:
			outcome = "wait"
			cust.appraise(-0.8, true, 0.3)
		else:
			var hour := t / 60 + int(bal["time"]["day_start_hour"])
			var menu := player_menu_today(hour)
			var liked: Array = []
			for p: String in seg["likes"]:
				if menu.has(p):
					liked.append(p)
			var desired := ""
			if not liked.is_empty():
				desired = str(liked[r.randi_range(0, liked.size() - 1)])
			elif not menu.is_empty():
				desired = str(menu[r.randi_range(0, menu.size() - 1)])
			var item := ""
			if desired != "" and Inventory.count(s.inventory, desired) > 0:
				item = desired
			else:
				if desired != "":
					cust.appraise(-0.5, true, 0.6)
				for p: String in liked:
					if Inventory.count(s.inventory, p) > 0:
						item = p
						break
				if item == "":
					for p: String in menu:
						if Inventory.count(s.inventory, p) > 0:
							item = p
							break
			if item == "":
				outcome = "stockout"
			else:
				var budget: Array = seg["budget"]
				var b := r.randf_range(float(budget[0]), float(budget[1])) * (1.0 + r.randfn(0.0, float(demand["budget_noise_sd"])))
				var price := int(s.prices[item])
				if price > b:
					outcome = "price"
				else:
					outcome = "served"
					Inventory.take(s.inventory, item)
					var sv2: Dictionary = servers[best]
					sv2["free"] = float(best_start) + float(sv2["service"])
					earn("revenue", price)
					if delivery:
						s.today["delivery_revenue"] = int(s.today["delivery_revenue"]) + price
					if bool(s.flags["paper_cups"]):
						s.today["paper_cups_cost"] = int(s.today["paper_cups_cost"]) + int(bal["costs"]["paper_cup_cost"])
					var sold: Dictionary = s.today["sold"]
					sold[item] = int(sold.get(item, 0)) + 1
					s.today["customers"] = int(s.today["customers"]) + 1
					var bs: Dictionary = s.today["by_segment"]
					bs[seg_id] = int(bs.get(seg_id, 0)) + 1
					if wait <= 3:
						cust.appraise(0.6, true, 0.2)
		if outcome != "served":
			var lost: Dictionary = s.today["lost"]
			lost[outcome] = int(lost.get(outcome, 0)) + 1
		# reputation and loyalty
		var mood := cust.mood()
		var dr := 0.0
		if outcome == "served" and mood >= float(demand["happy_mood"]):
			dr += float(bal["reputation"]["happy"])
		if outcome == "wait":
			dr += float(bal["reputation"]["angry"])
		if cust.get_value("anger") >= float(demand["angry_threshold"]):
			dr += float(bal["reputation"]["angry_extra"])
			if r.randf() < float(demand["bad_review_chance"]):
				bad_reviews += 1
		rep_delta[seg_id] = float(rep_delta.get(seg_id, 0.0)) + dr
		if outcome == "served" and mood >= float(demand["loyal_mood"]) and r.randf() < float(demand["loyal_chance"]):
			_add_loyal(seg_id, cust.get_value("trust"))
	var cap := float(bal["reputation"]["daily_cap"])
	for seg_id: String in rep_delta.keys():
		var d := clampf(float(rep_delta[seg_id]), -cap, cap)
		_rep_add(seg_id, d)
		(s.today["rep_delta"] as Dictionary)[seg_id] = d
	if bad_reviews > 0:
		_rep_add("student", -0.5 * bad_reviews)
	s.minute = DAY_MINUTES - 60


func _add_loyal(seg_id: String, trust: float) -> void:
	var total := 0
	for k: String in state.loyal.keys():
		total += int(state.loyal[k]["count"])
	if total >= int(bal["demand"]["loyal_max"]):
		return
	var l: Dictionary = state.loyal[seg_id]
	l["count"] = int(l["count"]) + 1
	l["trust_sum"] = float(l["trust_sum"]) + trust


func _rep_add(seg_id: String, d: float) -> void:
	state.reputation[seg_id] = clampf(float(state.reputation[seg_id]) + d, 0.0, 100.0)


# ---------------------------------------------------------------------
# Evening
# ---------------------------------------------------------------------

func end_day() -> Dictionary:
	var s := state
	var day := s.day
	_expire_pending()
	s.minute = DAY_MINUTES
	if not s.sold:
		# Spoilage
		var spoiled := Inventory.expire(s.inventory, day)
		var sv := 0
		var sq := 0
		for p: String in spoiled.keys():
			sq += int(spoiled[p])
			sv += int(spoiled[p]) * int(idx["products"][p]["cost"])
		s.today["spoiled"] = sq
		s.today["spoiled_value"] = sv
		if sq > 0:
			_unlock_concept("C13")
		# Costs
		var wage_mult := 1.0
		if not Policies.find_active(s.policies, "min_wage", day).is_empty():
			wage_mult = float(idx["policies"]["min_wage"]["wage_mult"])
		var wages := 0
		for st: Dictionary in s.staff:
			var w := float(idx["staff"][st["id"]]["wage"]) * float(st["wage_mult"]) * wage_mult
			if str(st["shift"]) == "both":
				w *= float(bal["staff"]["double_shift_mult"])
			wages += roundi(w)
		if bool(s.today["temp_worker"]):
			wages += int(bal["staff"]["temp_worker_cost"])
		spend("wages", wages)
		var util := float(bal["costs"]["utilities"])
		if not Policies.find_active(s.policies, "power_price", day).is_empty():
			util *= float(idx["policies"]["power_price"]["utility_mult"])
		spend("utilities", roundi(util))
		var tax_pct := not Policies.find_active(s.policies, "tax_percent", day).is_empty()
		spend("tax", Economy.tax(int(s.today["revenue"]), tax_pct, int(bal["costs"]["tax_flat"]), float(bal["costs"]["tax_rate"])))
		if int(s.today["delivery_revenue"]) > 0:
			spend("delivery_fee", roundi(int(s.today["delivery_revenue"]) * float(bal["demand"]["delivery_fee"])))
		if int(s.today["paper_cups_cost"]) > 0:
			spend("paper_cups", int(s.today["paper_cups_cost"]))
		_inspections()
		# Lost to price -> concept
		if int(s.today["lost"]["price"]) >= 10:
			_unlock_concept("C05")
	# Debt interest and loans
	if s.debt > 0:
		s.debt += Bank.daily_debt_interest(s.debt, float(bal["debt"]["daily_interest"]))
	for l: Dictionary in s.loans:
		Bank.accrue_loan(l, bal["bank"]["packages"])
	# Hạnh installments
	if bool(s.flags["hanh_plan"]) and int(s.flags.get("hanh_paid", 0)) < int(bal["quests"]["q2_total"]):
		var every := int(bal["quests"]["q2_every_days"])
		if (day - int(s.flags.get("hanh_plan_day", day))) % every == 0 and day > int(s.flags.get("hanh_plan_day", day)):
			if bool(s.competitors["song"]["open"]):
				var amt := mini(int(bal["quests"]["q2_installment"]), int(bal["quests"]["q2_total"]) - int(s.flags.get("hanh_paid", 0)))
				earn("hanh_repayment", amt)
				s.flags["hanh_paid"] = int(s.flags.get("hanh_paid", 0)) + amt
	# Vendor loan repayments
	var vr := s.rng.stream("vendor_loans")
	for vl: Dictionary in s.vendor_loans:
		if str(vl["status"]) == "open" and day - int(vl["day"]) >= 7:
			if bool(s.shops[vl["shop"]]["open"]) and vr.randf() < float(bal["shops"]["loan_repay_chance"]):
				earn("vendor_repayment", int(vl["amount"]))
				vl["status"] = "repaid"
			else:
				vl["status"] = "lost"
	# Town economy
	_update_competitors()
	_update_small_shops()
	# Staff moods
	_update_staff()
	# Strategy evening actions (quests, research, repay ...)
	if strategy != null:
		strategy.on_evening(self)
	# NPC drift overnight (emotions per minute, trust per hour of the day)
	for nid: String in s.npcs.keys():
		(s.npcs[nid] as EmotionModel).drift(DAY_MINUTES, DAY_MINUTES / 60)
	# Vitality
	var tourists := _tourists_today()
	_update_vitality(tourists)
	# Concepts by day
	if day == 1:
		_unlock_concept("C01")
	if day == 2:
		_unlock_concept("C02")
	if day == 3:
		_unlock_concept("C04")
		_unlock_letter(2)
	# Quiz
	if not s.sold:
		_quiz()
	# Weekly plan / council
	if day == 1:
		_weekly_plan()
	if (bal["time"]["council_days"] as Array).has(day):
		if not bool(s.today.get("council_done", false)):
			_council_session(day)
		_weekly_review()
		_weekly_plan()
	# Profit and bankruptcy
	var profit := int(s.today["revenue"]) - total_expense()
	s.cumulative_profit += profit
	if s.cash < 0 and strategy != null:
		strategy.on_negative_cash(self)
	if s.cash < 0:
		s.bankrupt = true
		s.debt_status = "failed"
		_finish("E5")
	# Final day
	if day == int(bal["time"]["final_day"]) and s.ending == "":
		if not bool(s.today.get("final_done", false)):
			_final_vote()
		_unlock_letter(8)
		if strategy != null:
			strategy.before_debt_due(self)
		_settle_debt()
		_finish(Endings.determine({"bankrupt": s.bankrupt, "sold": s.sold, "debt_status": s.debt_status,
			"vitality": s.vitality, "resort": s.resort_result}, bal))
	var summary := _day_summary(profit)
	s.history.append(summary)
	s.add_log("day_summary", summary)
	if s.ending == "":
		s.day += 1
	return summary


func _day_summary(profit: int) -> Dictionary:
	var s := state
	var open_shops := 0
	for sid: String in s.shops.keys():
		if bool(s.shops[sid]["open"]):
			open_shops += 1
	for cid: String in s.competitors.keys():
		if bool(s.competitors[cid]["open"]):
			open_shops += 1
	return {
		"day": s.day, "cash": s.cash, "debt": s.debt, "revenue": int(s.today["revenue"]), "expenses": total_expense(),
		"profit": profit, "customers": int(s.today["customers"]), "by_segment": (s.today["by_segment"] as Dictionary).duplicate(),
		"lost": (s.today["lost"] as Dictionary).duplicate(), "reputation": s.reputation.duplicate(),
		"staff_mood": _staff_moods(), "vitality": s.vitality, "vitality_parts": s.vitality_parts.duplicate(),
		"open_shops": open_shops, "event": s.today["event"], "event_choice": s.today["event_choice"],
		"tactics": (s.today["tactics"] as Array).duplicate(), "policies_new": (s.today["policies_new"] as Array).duplicate(),
		"closed_today": (s.today["closed_today"] as Array).duplicate(), "spoiled": s.today["spoiled"],
		"cash_start": int(s.today["cash_start"]), "income": total_income(), "repay": int(s.today["repay"]),
		"notes": (s.today["notes"] as Array).duplicate(), "sold": (s.today["sold"] as Dictionary).duplicate(),
		"prices": s.prices.duplicate(), "menu": s.menu.duplicate(),
		"expense_by": (s.today["expense"] as Dictionary).duplicate(), "income_by": (s.today["income"] as Dictionary).duplicate(),
	}


func _staff_moods() -> Dictionary:
	var out := {}
	for st: Dictionary in state.staff:
		out[st["id"]] = roundf(state.npc("staff_" + str(st["id"])).mood())
	return out


func _update_vitality(tourists: float) -> void:
	var s := state
	var open_shops := 0
	var jobs := 0
	for shop: Dictionary in db["shops"]["shops"]:
		var st: Dictionary = s.shops[shop["id"]]
		if bool(st["open"]):
			open_shops += 1
			jobs += int(shop["jobs"])
			if int(st["revenue"]) >= roundi(int(shop["fixed_cost"]) * float(bal["vitality"]["vendor_thriving_ratio"])):
				jobs += 1
	for c: Dictionary in db["competitors"]["competitors"]:
		var cs: Dictionary = s.competitors[c["id"]]
		if bool(cs["open"]):
			open_shops += 1
			jobs += int(c["local_jobs"])
	if not s.sold:
		for st2: Dictionary in s.staff:
			if bool(idx["staff"][st2["id"]]["local"]):
				jobs += 1
	var trust_sum := 0.0
	var community: Array = db["npcs"]["community"]
	for nid: String in community:
		trust_sum += s.trust_of(nid)
	var ct := trust_sum / maxf(1.0, community.size())
	var ji := Town.jobs_index(jobs, bal)
	var ti := Town.tourist_index(tourists, bal)
	s.vitality = Town.vitality(open_shops, ji, ti, ct, bal)
	s.vitality_parts = {"open_shops": open_shops, "jobs_index": ji, "tourist_index": ti, "community_trust": ct, "tourists": tourists}


func community_trust() -> float:
	return float(state.vitality_parts.get("community_trust", 0.0))


func _update_small_shops() -> void:
	var s := state
	var r := s.rng.stream("shops")
	var noise := float(bal["shops"]["revenue_noise"])
	var festival_today := bool(s.festival["happened"]) and (bal["time"]["festival_days"] as Array).has(s.day)
	for shop: Dictionary in db["shops"]["shops"]:
		var id := str(shop["id"])
		var st: Dictionary = s.shops[id]
		if not bool(st["open"]):
			continue
		var mult := 1.0 + r.randf_range(-noise, noise)
		mult *= float(st["base_mult"])
		if festival_today and (s.festival["owners"] as Array).has(id):
			mult *= float(bal["festival"]["shop_revenue_mult"])
		if bool(shop.get("tourist_dependent", false)):
			mult *= clampf(_tourists_today() / float(bal["vitality"]["tourists_base_per_day"]), 0.6, 2.5)
		if bool(st["street_card"]):
			mult *= float(bal["shops"]["street_card_revenue_mult"])
		var fixed := float(shop["fixed_cost"])
		if bool(s.flags["vendor_fund"]):
			fixed *= 1.0 - float(bal["shops"]["council_fund_cost_cut"])
		if bool(s.flags["support_active"]):
			fixed *= 0.95
		var rev := Town.shop_revenue(int(shop["base_revenue"]), s.vitality, int(st["local_today"]), mult, bal)
		st["local_today"] = 0
		if Town.update_shop(st, rev, roundi(fixed), bal):
			st["closed_day"] = s.day
			s.today["closed_today"].append(id)
			verbose_events.append("closed:" + id)
			_unlock_concept("C19")
			for other: Dictionary in db["shops"]["shops"]:
				if bool(s.shops[other["id"]]["open"]):
					s.npc(str(other["owner"])).appraise(-0.6, false, 0.5)
			s.npc(str(shop["owner"])).appraise(-0.8, false, 0.3)


func _update_competitors() -> void:
	var s := state
	var r := s.rng.stream("competitors")
	# player share per segment
	var player_seg: Dictionary = s.today["by_segment"]
	for c: Dictionary in db["competitors"]["competitors"]:
		var cid := str(c["id"])
		var cs: Dictionary = s.competitors[cid]
		if not bool(cs["open"]):
			continue
		# economics (simplified): margin ~ 55% of revenue, minus fixed costs
		var rev := int(cs["revenue_today"])
		cs["cash"] = int(cs["cash"]) + roundi(rev * 0.55) - int(c["fixed_cost"])
		if int(cs["cash"]) < 0:
			cs["neg_days"] = int(cs["neg_days"]) + 1
		else:
			cs["neg_days"] = 0
		if int(cs["neg_days"]) >= int(bal["shops"]["neg_days_close"]):
			cs["open"] = false
			cs["closed"] = true
			s.today["closed_today"].append(cid)
			verbose_events.append("closed:" + cid)
			_unlock_concept("C19")
			continue
		# daily prices
		var prices: Dictionary = cs["prices"]
		for pid: String in prices.keys():
			var p: Dictionary = idx["products"][pid]
			prices[pid] = CompetitorAI.adjust_price(int(prices[pid]), int(p["cost"]), int(p["ref_price"]),
				int(cs["customers_today"]), int(cs["customers_yesterday"]), r, bal)
		# threat: player share in focus segments
		var mine := 0
		var theirs := 0
		var cseg: Dictionary = cs["by_segment"]
		for seg: String in c["focus"]:
			mine += int(player_seg.get(seg, 0))
			theirs += int(cseg.get(seg, 0))
		var share := float(mine) / maxf(1.0, float(mine + theirs))
		var threat := CompetitorAI.threat_level(share, bal)
		if s.day < int(bal["competitor"]["tactics_start_day"]):
			continue
		var blocked: Array = []
		if cid == "song" and bool(s.flags["hanh_plan"]):
			blocked.append("price_war")
		if cid == "may" and bool(s.flags["tuan_partner"]):
			blocked.append("copy_item")
		if s.lots <= 0:
			blocked.append("grab_lot")
		var tactic := CompetitorAI.choose_tactic(c["weights"], db["tactics"]["tactics"], {
			"threat": threat, "cash": int(cs["cash"]), "day": s.day, "last_tactic_day": cs["last_tactic_day"],
			"last_any_day": int(cs.get("last_any_tactic_day", -99)),
			"owner_trust": s.trust_of(str(c["owner"])), "blocked": blocked}, bal)
		if tactic != "":
			_apply_tactic(cid, tactic)


func _apply_tactic(cid: String, tactic: String) -> void:
	var s := state
	var cs: Dictionary = s.competitors[cid]
	var t: Dictionary = idx["tactics"][tactic]
	(cs["last_tactic_day"] as Dictionary)[tactic] = s.day
	cs["last_any_tactic_day"] = s.day
	cs["cash"] = int(cs["cash"]) - int(t["cost"])
	s.today["tactics"].append(cid + ":" + tactic)
	s.tactic_log.append({"day": s.day, "competitor": cid, "tactic": tactic})
	s.add_log("competitor_tactic", {"competitor": cid, "tactic": tactic})
	if s.tactic_log.size() == 1:
		_unlock_letter(4)
		_unlock_concept("C22")
	_unlock_concept(str(t.get("concept", "C22")))
	match tactic:
		"price_war":
			cs["price_war_until"] = s.day + int(bal["competitor"]["price_war_days"])
		"copy_item":
			var target := ""
			for pid: String in s.menu:
				if not (cs["menu"] as Array).has(pid) and not bool(idx["products"][pid]["available"]):
					target = pid
			if target == "":
				for pid: String in s.menu:
					if not (cs["menu"] as Array).has(pid):
						target = pid
			if target != "":
				(cs["menu"] as Array).append(target)
				(cs["prices"] as Dictionary)[target] = Economy.clamp_price(roundi(int(idx["products"][target]["ref_price"]) * 0.95), bal)
				var segs: Array = []
				for seg: Dictionary in db["segments"]["segments"]:
					if (seg["likes"] as Array).has(target):
						segs.append(str(seg["id"]))
				s.add_modifier("copied", float(bal["demand"]["copied_item_penalty"]), s.day + 7, {"segments": segs, "item": target})
		"fake_review":
			_rep_add("student", -6.0)
		"rumor":
			_rep_add("family", -8.0)
			for nid: String in db["npcs"]["community"]:
				s.npc(nid).appraise(-0.4, false, 0.6)
		"poach_staff":
			_unlock_concept("C18")
		"grab_lot":
			s.lots = maxi(0, s.lots - 1)
		"report":
			s.add_modifier("report_inspection", 1.0, s.day + int(bal["inspection"]["report_delay"]), {"from": s.day + int(bal["inspection"]["report_delay"])})
		"bogo":
			var dow := (s.day - 1) % 7
			cs["bogo_until"] = s.day + (6 - dow)
	var response := "none"
	if strategy != null:
		response = strategy.on_tactic(self, cid, tactic)
	if response == ASK:
		s.pending.append({"kind": "tactic", "competitor": cid, "tactic": tactic, "day": s.day})
		return
	respond_tactic(cid, tactic, response)
	_after_tactic_response(cid, tactic)


func _after_tactic_response(_cid: String, tactic: String) -> void:
	var s := state
	if tactic == "poach_staff":
		var r := s.rng.stream("staff")
		var keep: Array = []
		for st: Dictionary in s.staff:
			var mood := s.npc("staff_" + str(st["id"])).mood()
			if mood < float(bal["staff"]["poach_mood"]) and r.randf() < float(bal["staff"]["poach_quit_chance"]):
				st["quit_day"] = s.day + 1
			keep.append(st)
		s.staff = keep


## Applies the player's response to a rival tactic. Valid responses give ethicsScore +5.
func respond_tactic(cid: String, tactic: String, response: String) -> void:
	var s := state
	var t: Dictionary = idx["tactics"][tactic]
	s.add_log("tactic_response", {"competitor": cid, "tactic": tactic, "response": response})
	if not (t["responses"] as Array).has(response):
		return
	add_ethics(int(bal["ethics"]["valid_response"]))
	var cs: Dictionary = s.competitors[cid]
	var days := int(bal["competitor"]["valid_response_days"])
	var bonus := float(bal["competitor"]["valid_response_bonus"])
	match response:
		"talk_owner":
			if s.trust_of(str(idx["competitors"][cid]["owner"])) >= 50.0:
				cs["price_war_until"] = s.day
			else:
				s.add_modifier("response_bonus", bonus * 0.5, s.day + days)
			s.npc(str(idx["competitors"][cid]["owner"])).appraise(0.3, true, 0.3)
		"differentiate", "loyalty_push", "selective_discount", "improve_item", "target_other_segment":
			s.add_modifier("response_bonus", bonus, s.day + days)
		"reply_with_evidence":
			_rep_add("student", 3.0)
		"report_platform":
			if s.rng.stream("tactics").randf() < 0.5:
				_rep_add("student", 6.0)
		"invite_real_reviews":
			_rep_add("student", 2.0)
		"public_test":
			spend("actions", int(bal["actions"]["public_test"]))
			_rep_add("family", 8.0)
		"raise_wage":
			for st: Dictionary in s.staff:
				st["wage_mult"] = float(st["wage_mult"]) * 1.1
				s.npc("staff_" + str(st["id"])).appraise(0.8, true, 0.5)
		"recognize":
			for st: Dictionary in s.staff:
				s.npc("staff_" + str(st["id"])).appraise(0.5, true, 0.3)
		"train":
			for st: Dictionary in s.staff:
				spend("training", int(bal["actions"]["training"]))
				st["skill"] = int(st["skill"]) + 1
				s.npc("staff_" + str(st["id"])).appraise(0.8, true, 0.5)
		"stay_compliant":
			_make_compliant()
		"own_event":
			s.add_modifier("own_event", 0.3, int(cs["bogo_until"]))


func _make_compliant() -> void:
	var s := state
	if not Policies.find_active(s.policies, "e_invoice", s.day).is_empty() and not bool(s.flags["pos_machine"]):
		buy_pos()
	if not Policies.find_active(s.policies, "plastic_limit", s.day).is_empty():
		s.flags["paper_cups"] = true


## Unethical action against a rival (GDD 12.4).
func cmd_unethical(cid: String, kind: String) -> Dictionary:
	var s := state
	var u: Dictionary = bal["unethical"]
	var cs: Dictionary = s.competitors[cid]
	cs["penalty_until"] = s.day + int(u["days"])
	var caught := s.rng.stream("unethical").randf() < float(u["catch_chance"])
	if caught:
		spend("fines", int(u["fine"]))
		for seg: String in s.reputation.keys():
			_rep_add(seg, -float(u["rep_loss"]))
		add_ethics(int(u["ethics_caught"]))
		for nid: String in s.npcs.keys():
			if not nid.begins_with("staff_"):
				s.npc(nid).add("trust", -float(u["trust_loss"]))
	else:
		add_ethics(int(u["ethics_uncaught"]))
	s.npc(str(idx["competitors"][cid]["owner"])).appraise(-0.6, true, 0.4)
	s.unethical_log.append({"day": s.day, "competitor": cid, "kind": kind, "caught": caught})
	s.add_log("tactic_response", {"competitor": cid, "response": "unethical_" + kind, "caught": caught})
	_unlock_concept("C22")
	return {"caught": caught}


func _update_staff() -> void:
	var s := state
	for st: Dictionary in s.staff:
		var m := s.npc("staff_" + str(st["id"]))
		var mood := m.mood()
		if mood < 35.0:
			_unlock_concept("C18")
		if mood < float(bal["staff"]["quit_mood"]):
			st["low_days"] = int(st["low_days"]) + 1
		else:
			st["low_days"] = 0
		if int(st["low_days"]) >= int(bal["staff"]["quit_days"]) and int(st["quit_day"]) < 0:
			st["quit_day"] = s.day + 1


func _inspections() -> void:
	var s := state
	var r := s.rng.stream("inspection")
	var ins: Dictionary = bal["inspection"]
	var inspected := false
	var reasons: Array = []
	var plastic := not Policies.find_active(s.policies, "plastic_limit", s.day).is_empty()
	if plastic and r.randf() < float(ins["plastic_daily_chance"]):
		inspected = true
	var food := Policies.find_active(s.policies, "food_check", s.day)
	if not food.is_empty() and not bool(s.flags.get("food_checked", false)) and r.randf() < float(ins["food_check_chance"]):
		inspected = true
		s.flags["food_checked"] = true
	var report_due := false
	for m: Dictionary in s.modifiers:
		if str(m["kind"]) == "report_inspection" and int(m["until"]) == s.day:
			report_due = true
	if report_due:
		inspected = true
	for p: Dictionary in s.policies:
		if str(p["id"]) == "e_invoice" and int(p["effective_day"]) + int(ins["einvoice_grace_days"]) == s.day:
			inspected = true
	if not inspected:
		return
	if plastic and not bool(s.flags["paper_cups"]):
		spend("fines", int(ins["plastic_fine"]))
		reasons.append("plastic")
	var einv := Policies.find_active(s.policies, "e_invoice", s.day)
	if not einv.is_empty() and s.day >= int(einv["effective_day"]) + int(ins["einvoice_grace_days"]) and not bool(s.flags["pos_machine"]):
		spend("fines", int(ins["einvoice_fine"]))
		reasons.append("e_invoice")
	if int(s.today["spoiled"]) > int(ins["food_spoil_threshold"]) and (not food.is_empty() or report_due):
		spend("fines", int(ins["food_fine"]))
		reasons.append("food")
	s.add_log("inspection", {"fines": reasons})
	s.today["notes"].append("inspection:" + ",".join(reasons))


func _on_policy_effective(p: Dictionary) -> void:
	var s := state
	var id := str(p["id"])
	s.add_log("policy_effective", {"id": id})
	var concept := str(idx["policies"][id].get("concept", ""))
	if id == "tax_percent" or id == "e_invoice":
		_unlock_concept("C17")
	if id == "plastic_limit":
		_unlock_concept("C19")
	if id == "support_package":
		s.flags["support_active"] = true
	if concept != "":
		pass


# ---------------------------------------------------------------------
# Events
# ---------------------------------------------------------------------

func apply_event(ev: String, choice: String) -> void:
	var s := state
	s.today["event_choice"] = choice
	s.add_log("event_choice", {"event": ev, "choice": choice})
	var concept := str(idx["events"][ev].get("concept", ""))
	if concept != "":
		_unlock_concept(concept)
	var staff_id := str(s.staff[0]["id"]) if not s.staff.is_empty() else ""
	match ev:
		"machine_broken":
			match choice:
				"repair":
					spend("repairs", 600000)
				"buy_new":
					spend("repairs", 2000000)
					s.quality = minf(1.0, s.quality + 0.05)
				_:
					s.today["unavailable_machine"] = true
		"milk_price":
			match choice:
				"raise_price":
					for pid: String in s.menu:
						if bool(idx["products"][pid].get("milk", false)):
							s.prices[pid] = Economy.clamp_price(roundi(int(s.prices[pid]) * 1.15), bal)
					s.today["cost_mult"] = {"milk": 1.3}
				"cheap_source":
					s.today["quality_delta"] = -0.1
				_:
					s.today["cost_mult"] = {"milk": 1.3}
		"group_order":
			if choice == "accept":
				s.add_modifier("group_order", 30.0, s.day)
				_fulfil_group_order()
		"heavy_rain":
			s.today["pop_mult"] = 0.6
			if choice == "close_early":
				s.today["close_min"] = 720
			elif choice == "delivery":
				s.today["pop_mult"] = 0.75
		"raise_request":
			if staff_id != "":
				var st: Dictionary = s.staff[0]
				match choice:
					"agree":
						st["wage_mult"] = float(st["wage_mult"]) * 1.15
						s.npc("staff_" + staff_id).appraise(0.8, true, 0.5)
					"half":
						st["wage_mult"] = float(st["wage_mult"]) * 1.07
						s.npc("staff_" + staff_id).appraise(0.3, true, 0.3)
					_:
						s.npc("staff_" + staff_id).appraise(-0.6, true, 0.3)
		"staff_argument":
			if staff_id != "":
				match choice:
					"side_staff":
						s.npc("staff_" + staff_id).appraise(0.5, true, 0.2)
						_rep_add("family", -2.0)
					"side_customer":
						s.npc("staff_" + staff_id).appraise(-0.6, true, 0.3)
						_rep_add("family", 1.0)
					_:
						s.npc("staff_" + staff_id).appraise(0.2, true, 0.2)
		"staff_sick":
			if choice == "temp_worker":
				s.today["temp_worker"] = true
			s.today["capacity_mult"] = float(s.today["capacity_mult"]) * (1.0 if choice == "temp_worker" else 0.6)
		"influencer":
			if choice == "special":
				spend("actions", 300000)
				_rep_add("student", 5.0)
				_rep_add("tourist", 3.0)
			else:
				_rep_add("student", 1.0)
		"vendor_loan":
			var target := _neediest_vendor()
			if target != "":
				match choice:
					"lend":
						cmd_lend_vendor(target)
					"refer_support":
						if bool(s.flags["support_active"]):
							s.shops[target]["cash"] = int(s.shops[target]["cash"]) + 500000
							s.npc(str(idx["shops"][target]["owner"])).appraise(0.3, true, 0.3)
					_:
						s.npc(str(idx["shops"][target]["owner"])).appraise(-0.4, true, 0.3)
		"power_cut":
			if choice == "generator":
				spend("repairs", 400000)
			else:
				s.today["machine_half"] = true


func _fulfil_group_order() -> void:
	var s := state
	var best := ""
	var best_n := 0
	for pid: String in s.menu:
		var n := Inventory.count(s.inventory, pid)
		if n > best_n:
			best_n = n
			best = pid
	var want := 30
	var got := mini(want, best_n)
	if got > 0:
		Inventory.take(s.inventory, best, got)
		earn("revenue", got * int(s.prices[best]))
		var sold: Dictionary = s.today["sold"]
		sold[best] = int(sold.get(best, 0)) + got
		s.today["customers"] = int(s.today["customers"]) + got
	if got < want:
		_rep_add("family", -2.0)


func _neediest_vendor() -> String:
	var best := ""
	var low := 1 << 40
	for sid: String in state.shops.keys():
		var st: Dictionary = state.shops[sid]
		if bool(st["open"]) and int(st["cash"]) < low:
			low = int(st["cash"])
			best = sid
	return best


# ---------------------------------------------------------------------
# Council, plans, offers, final
# ---------------------------------------------------------------------

func council_members() -> Array:
	var out: Array = []
	for mid: String in db["council"]["members"]:
		out.append({"id": mid, "interest": str(idx["npcs"][mid].get("interest", ""))})
	return out


func session_proposals(day: int) -> Array:
	var out: Array = []
	var list: Array = (db["council"]["sessions"] as Dictionary).get(str(day), [])
	for p: Dictionary in list:
		if str(p["by"]) == "player" and community_trust() < float(bal["council"]["player_proposal_trust"]):
			continue
		if str(p.get("requires", "")) == "festival_ready" and not Festival.is_ready_for_permit(
				(state.festival["owners"] as Array).size(), bool(state.festival["budget_paid"]), bal):
			continue
		out.append(p)
	return out


func _council_session(day: int, given: Variant = null) -> void:
	var s := state
	var proposals := session_proposals(day)
	if proposals.is_empty():
		return
	var pres := {}
	if given is Dictionary:
		pres = given
	elif strategy != null:
		pres = strategy.on_council(self, day, proposals)
	var present_id := str(pres.get("proposal", ""))
	var evidence := _evidence_by_ids(pres.get("evidence", []), int(bal["council"]["max_evidence"]))
	if present_id != "":
		_unlock_concept("C20")
		s.add_log("council_presentation", {"day": day, "proposal": present_id, "evidence": pres.get("evidence", [])})
	var r := s.rng.stream("council")
	var results: Array = []
	for p: Dictionary in proposals:
		var pid := str(p["id"])
		var lobbied := {}
		if str(p["by"]) == "hailong":
			lobbied = _lobby(r, float(bal["council"]["lobby_bonus"]))
		var ev: Array = evidence if pid == present_id else []
		var stances: Dictionary = (p["stance"] as Dictionary).duplicate()
		if str(p["by"]) == "player" and bool(s.flags["minh_support"]):
			stances["thay_minh"] = float(stances.get("thay_minh", 0)) + 10.0
		var res := Council.vote(council_members(), stances, _member_trusts(), ev, lobbied,
			db["council"]["topic_relations"], 0.0, bal)
		res["proposal"] = pid
		results.append(res)
		if pid == present_id:
			for m: Dictionary in council_members():
				var good := false
				for e: Dictionary in ev:
					if Research.is_valid_evidence(e):
						good = true
				if good:
					s.npc(str(m["id"])).appraise(0.5, true, 0.3)
		if bool(res["passed"]):
			_apply_proposal_effect(str(p["effect"]))
		s.add_log("council_vote", {"day": day, "proposal": pid, "passed": res["passed"], "yes": res["yes"]})
		verbose_events.append("vote:%s=%s" % [pid, "Y" if bool(res["passed"]) else "N"])
	s.council_results.append({"day": day, "results": results})


func _lobby(r: RandomNumberGenerator, amount: float) -> Dictionary:
	var members: Array = (db["council"]["members"] as Array).duplicate()
	var out := {}
	for i in int(bal["council"]["lobby_members"]):
		if members.is_empty():
			break
		var k := r.randi_range(0, members.size() - 1)
		out[members[k]] = amount
		members.remove_at(k)
	return out


func _member_trusts() -> Dictionary:
	var out := {}
	for mid: String in db["council"]["members"]:
		out[mid] = state.trust_of(mid)
	return out


func _evidence_by_ids(ids: Array, max_n: int) -> Array:
	var out: Array = []
	for e: Dictionary in state.research["evidence"]:
		if ids.has(e["id"]) and out.size() < max_n:
			out.append(e)
	return out


func _apply_proposal_effect(effect: String) -> void:
	var s := state
	match effect:
		"support_package":
			s.flags["support_active"] = true
		"resort_tax_break", "lots_to_hailong":
			s.flags["hailong_strong"] = int(s.flags["hailong_strong"]) + 1
			if effect == "lots_to_hailong":
				s.lots = 0
		"resort_parking":
			s.flags["hailong_strong"] = int(s.flags["hailong_strong"]) + 1
			s.flags["resort_parking"] = "yes"
		"walking_street":
			s.flags["walking_street"] = true
		"vendor_fund":
			s.flags["vendor_fund"] = true
		"festival_permit":
			s.festival["permit"] = true
		"study_space":
			s.flags["study_space"] = true
			s.npc("thay_minh").add("trust", 10.0)


func _final_vote(given: Variant = null) -> void:
	var s := state
	var pres := {}
	if given is Dictionary:
		pres = given
	elif strategy != null:
		pres = strategy.on_final_vote(self)
	var option := str(pres.get("option", ""))
	if option == "" or option == "as_is":
		s.resort_result = "as_is"
		s.add_log("council_vote", {"day": s.day, "proposal": "resort_final", "option": "as_is", "passed": true})
		return
	var evidence := _evidence_by_ids(pres.get("evidence", []), int(bal["council"]["max_evidence_final"]))
	var stances: Dictionary = (db["council"]["final"]["options"][option] as Dictionary).duplicate()
	if bool(s.flags["minh_support"]):
		stances["thay_minh"] = float(stances.get("thay_minh", 0)) + 10.0
	var lobby := _lobby(s.rng.stream("council"), -float(bal["council"]["lobby_bonus"]) - 5.0 * int(s.flags["hailong_strong"]))
	var res := Council.vote(council_members(), stances, _member_trusts(), evidence, lobby,
		db["council"]["topic_relations"], Council.final_vitality_term(s.vitality, bal), bal)
	_unlock_concept("C20")
	s.add_log("council_presentation", {"day": s.day, "proposal": "resort_final", "option": option, "evidence": pres.get("evidence", [])})
	s.add_log("council_vote", {"day": s.day, "proposal": "resort_final", "option": option, "passed": res["passed"], "yes": res["yes"]})
	if bool(res["passed"]):
		s.resort_result = "rejected" if option == "reject" else "amended"
	else:
		s.resort_result = "as_is"
	s.council_results.append({"day": s.day, "results": [res], "option": option})


func _settle_debt() -> void:
	var s := state
	var q7: bool = str(s.quests.get("Q7", "")) == "done"
	var res := Bank.settle_final(s.cash, s.debt, q7, s.vitality, bal)
	var paid := int(res["paid"])
	if paid > 0:
		pay_back(paid)
		s.debt -= paid
		s.debt_paid_total += paid
	s.debt_status = str(res["status"])
	s.add_log("repay", {"amount": paid, "final": true, "status": s.debt_status})
	if s.debt_status == "restructured":
		s.add_log("restructure", {"remaining": s.debt})


## Debug (GDD 22 Mốc 4): end the game now with this ending, setting the state it needs.
func debug_force_ending(ending: String) -> void:
	var s := state
	s.day = int(bal["time"]["final_day"])
	s.pending.clear()
	match ending:
		"E5":
			s.debt_status = "failed"
		"E4":
			s.sold = true
			s.debt_paid_total += s.debt
			s.debt = 0
			s.debt_status = "paid"
			if not s.flags.has("sale_clauses"):
				s.flags["sale_clauses"] = ["keep_market", "local_hiring"]
		"E1":
			s.debt_status = "paid"
			s.vitality = maxf(s.vitality, 70.0)
			s.resort_result = "rejected"
		"E2":
			s.debt_status = "paid"
			s.vitality = clampf(s.vitality, 55.0, 64.0)
			s.resort_result = "amended"
		_:
			s.debt_status = "paid"
			s.resort_result = "as_is"
	_unlock_letter(8)
	_finish(ending)


func _finish(ending: String) -> void:
	var s := state
	s.ending = ending
	var accs: Array = []
	for p: Dictionary in s.plans:
		if p.has("accuracy"):
			accs.append(float(p["accuracy"]))
	var avg := 0.0
	for a: float in accs:
		avg += a
	avg = avg / accs.size() if not accs.is_empty() else 0.0
	s.final_score = Scoring.score(s.cumulative_profit, s.vitality, s.knowledge_points, avg, s.ethics_score, bal)
	s.rank = Scoring.rank(s.final_score, bal)
	s.add_log("ending", {"ending": ending, "score": s.final_score, "rank": s.rank})


func _handle_offer(price: int) -> void:
	var s := state
	_unlock_concept("C16")
	if s.offers.is_empty():
		_unlock_letter(5)
	var offer := {"day": s.day, "price": price, "result": "declined"}
	s.add_log("offer_received", {"price": price})
	var decision := {}
	if strategy != null:
		decision = strategy.on_offer(self, offer)
	if bool(decision.get("ask", false)):
		s.pending.append({"kind": "offer", "price": price, "offer": s.offers.size(), "day": s.day})
	elif bool(decision.get("accept", false)):
		var clauses: Array = decision.get("clauses", [])
		var res := cmd_negotiate(price, clauses)
		if bool(res["accepted"]):
			offer["result"] = "sold"
			offer["final_price"] = res["price"]
			sell_shop(int(res["price"]), clauses)
	s.offers.append(offer)


func sell_shop(price: int, clauses: Array) -> void:
	var s := state
	earn("offer_sale", price)
	var pay := mini(s.cash, s.debt)
	pay_back(pay)
	s.debt -= pay
	s.debt_paid_total += pay
	s.sold = true
	s.flags["sale_clauses"] = clauses
	s.staff = []
	s.add_log("negotiation", {"price": price, "clauses": clauses, "result": "sold"})


func _weekly_plan() -> void:
	var s := state
	_unlock_concept("C12")
	var plan := {}
	if strategy != null:
		plan = strategy.on_plan(self)
	if bool(plan.get("ask", false)):
		s.pending.append({"kind": "plan", "start_day": s.day + 1, "day": s.day, "week": s.plans.size() + 1})
		return
	if plan.is_empty():
		plan = {"segments": [], "actions": [], "targets": {}, "reason": ""}
	cmd_weekly_plan(plan)


func _weekly_review() -> void:
	var s := state
	if s.plans.is_empty():
		return
	var plan: Dictionary = s.plans[-1]
	if plan.has("accuracy"):
		return
	var start := int(plan["start_day"])
	var rev := 0
	var cust := 0
	var prof := 0
	for h: Dictionary in s.history:
		if int(h["day"]) >= start and int(h["day"]) <= s.day:
			rev += int(h["revenue"])
			cust += int(h["customers"])
			prof += int(h["profit"])
	# today's summary is not in history yet
	rev += int(s.today["revenue"])
	cust += int(s.today["customers"])
	prof += int(s.today["revenue"]) - total_expense()
	var actual := {"revenue": rev, "customers": cust, "profit": prof, "vitality": s.vitality}
	var targets: Dictionary = plan.get("targets", {})
	plan["actual"] = actual
	plan["accuracy"] = Planning.plan_accuracy(actual, targets)
	var flags: Dictionary = plan.get("quality_flags", {})
	flags["week_profit_positive"] = prof > 0
	plan["quality"] = Planning.plan_quality(flags)
	plan["comments"] = Planning.review_comments(float(plan["accuracy"]), int(plan["quality"]), actual, targets)
	s.add_log("weekly_review", {"accuracy": plan["accuracy"], "quality": plan["quality"], "actual": actual})


func last_plan_quality() -> int:
	for i in range(state.plans.size() - 1, -1, -1):
		var p: Dictionary = state.plans[i]
		if p.has("quality"):
			return int(p["quality"])
	return 0


func _quiz() -> void:
	var s := state
	var r := s.rng.stream("quiz")
	var p0 := str(s.menu[0]) if not s.menu.is_empty() else "ca_phe_sua"
	var ctx := {"revenue": maxi(1000, int(s.today["revenue"])), "costs": total_expense(), "fixed_costs": 50000 + 100000 + 200000,
		"price": int(s.prices[p0]), "unit_cost": int(idx["products"][p0]["cost"]), "debt": maxi(1000000, s.debt),
		"rate": 0.008, "days": 7, "n": 25, "sd": 5000.0, "shop_weight": float(bal["vitality"]["w_shops"]),
		"shop_norm": float(bal["vitality"]["shop_norm"])}
	var q := QuizGen.generate(r, ctx)
	var answer := -1
	if strategy != null:
		answer = strategy.on_quiz(self, q)
	if answer == ASK_INT:
		s.pending.append({"kind": "quiz", "q": q, "day": s.day})
		return
	_score_quiz(q, answer)


func _score_quiz(q: Dictionary, answer: int) -> void:
	var s := state
	if answer < 0:
		return
	var correct := answer == int(q["correct"])
	if correct:
		s.knowledge_points += 1
	s.quiz_log.append({"day": s.day, "template": q["template"], "correct": correct})
	s.add_log("quiz_answer", {"template": q["template"], "correct": correct})


func _unlock_concept(id: String) -> void:
	if not state.concepts.has(id):
		state.concepts.append(id)


func _unlock_letter(n: int) -> void:
	if not state.letters.has(n):
		state.letters.append(n)


# =====================================================================
# Commands (used by strategies and later by the UI)
# =====================================================================

func unit_cost(pid: String, local: bool) -> int:
	var s := state
	var p: Dictionary = idx["products"][pid]
	var c := float(p["cost"])
	if local:
		if bool(s.flags["local_all"]):
			c *= 1.0 + float(bal["costs"]["local_all_markup"])
		else:
			c *= 1.0 + float(bal["costs"]["local_markup"])
		if pid == "nuoc_dua" and bool(s.flags["q1_discount"]):
			c *= 1.0 - float(bal["quests"]["q1_discount"])
		if pid == "banh_mi" and bool(s.flags["q4_discount"]):
			c *= 1.0 - float(bal["quests"]["q4_bread_discount"])
	var cm: Dictionary = s.today.get("cost_mult", {})
	if bool(p.get("milk", false)) and cm.has("milk"):
		c *= float(cm["milk"])
	return roundi(c)


func cmd_set_price(pid: String, price: int) -> void:
	var p := Economy.clamp_price(price, bal)
	if int(state.prices.get(pid, 0)) != p:
		state.prices[pid] = p
		if bool(state.flags["first_price_change"]) == false and state.day >= 1:
			state.flags["first_price_change"] = true
			_unlock_concept("C03")
		state.add_log("price_set", {"product": pid, "price": p})


func cmd_order(pid: String, qty: int, local: bool) -> bool:
	if qty <= 0 or not state.menu.has(pid):
		return false
	var s := state
	var uc := unit_cost(pid, local)
	var cost := uc * qty
	if cost > s.cash:
		qty = s.cash / maxi(1, uc)
		cost = uc * qty
	if qty <= 0:
		return false
	spend("stock", cost)
	var p: Dictionary = idx["products"][pid]
	Inventory.add(s.inventory, pid, qty, Inventory.expires_day_for(s.day, int(p["shelf_days"])))
	s.add_log("stock_order", {"product": pid, "qty": qty, "local": local, "cost": cost})
	if local:
		var sup := str(p["supplier"])
		if s.shops.has(sup):
			s.shops[sup]["local_today"] = int(s.shops[sup]["local_today"]) + cost
			var owner := str(idx["shops"][sup]["owner"])
			if not (s.today["suppliers_paid"] as Array).has(owner):
				s.today["suppliers_paid"].append(owner)
				s.npc(owner).appraise(0.4, true, 0.2)
		elif sup == "chu_nam" and not (s.today["suppliers_paid"] as Array).has("chu_nam"):
			s.today["suppliers_paid"].append("chu_nam")
			s.npc("chu_nam").appraise(0.4, true, 0.2)
	return true


func cmd_set_supplier(pid: String, local: bool) -> void:
	state.supplier_local[pid] = local
	state.add_log("supplier_choice", {"product": pid, "local": local})


func cmd_set_shift(staff_id: String, shift: String) -> void:
	for st: Dictionary in state.staff:
		if str(st["id"]) == staff_id:
			if bool(idx["staff"][staff_id]["afternoon_only"]):
				shift = "afternoon"
			st["shift"] = shift
			state.add_log("shift_assign", {"staff": staff_id, "shift": shift})


func cmd_hire(staff_id: String) -> bool:
	for st: Dictionary in state.staff:
		if str(st["id"]) == staff_id:
			return false
	if state.staff.size() >= int(bal["staff"]["max_staff"]):
		return false
	_add_staff(staff_id)
	state.add_log("hire", {"staff": staff_id})
	return true


func cmd_fire(staff_id: String) -> void:
	var keep: Array = []
	for st: Dictionary in state.staff:
		if str(st["id"]) != staff_id:
			keep.append(st)
	state.staff = keep
	state.add_log("fire", {"staff": staff_id})


func cmd_take_loan(pkg: String, amount: int) -> bool:
	var s := state
	_unlock_concept("C14")
	if not Bank.can_borrow(pkg, amount, s.loans, bal, bool(s.flags["support_active"]), last_plan_quality()):
		return false
	s.loans.append({"pkg": pkg, "principal": amount, "balance": amount, "day_taken": s.day})
	earn("loan", amount)
	s.add_log("loan", {"pkg": pkg, "amount": amount})
	return true


func cmd_repay_debt(amount: int) -> int:
	var s := state
	var pay := mini(amount, mini(s.cash, s.debt))
	if pay <= 0:
		return 0
	pay_back(pay)
	s.debt -= pay
	s.debt_paid_total += pay
	s.add_log("repay", {"amount": pay})
	return pay


func cmd_repay_loan(i: int, amount: int) -> int:
	var s := state
	if i < 0 or i >= s.loans.size():
		return 0
	var l: Dictionary = s.loans[i]
	var pay := mini(amount, mini(s.cash, int(l["balance"])))
	if pay <= 0:
		return 0
	pay_back(pay)
	var interest_part := int(l["balance"]) - int(l["principal"])
	l["balance"] = int(l["balance"]) - pay
	if pay > interest_part:
		l["principal"] = maxi(0, int(l["principal"]) - (pay - interest_part))
	if int(l["balance"]) <= 0:
		s.loans.remove_at(i)
	s.add_log("repay", {"loan": i, "amount": pay})
	return pay


## Survey `n` people in a district about `topic`. Returns the evidence entry.
func cmd_survey(district: String, n: int, topic: String) -> Dictionary:
	var s := state
	var r := s.rng.stream("research")
	var dist: Dictionary = idx["districts"][district]
	var pops: Dictionary = dist["population"]
	var segs: Array = []
	var weights: Array = []
	for k: String in pops.keys():
		segs.append(k)
		weights.append(float(pops[k]))
	var values: Array = []
	var districts: Array = []
	var seg_counts := {}
	var refuse := Research.refuse_chance(50.0 + (community_trust() - 40.0) * 0.3, float(bal["research"]["refuse_base"]))
	var noise := float(bal["research"]["survey_noise"])
	var attempts := 0
	while values.size() < n and attempts < n * 4:
		attempts += 1
		if r.randf() < refuse:
			continue
		var seg := str(segs[SimRng.weighted_index(r, weights)])
		seg_counts[seg] = int(seg_counts.get(seg, 0)) + 1
		values.append(Research.noisy(r, _true_answer(topic, seg, r), noise))
		districts.append(district)
	var st := Research.stats(values)
	var prior_districts: Array = s.research["survey_districts"]
	for d in districts:
		prior_districts.append(d)
	s.research["surveys"] = int(s.research["surveys"]) + values.size()
	var ev := {"id": "ev%d" % (s.research["evidence"] as Array).size(), "kind": "survey", "topic": topic, "district": district,
		"n": values.size(), "value": st["mean"], "sd": st["sd"], "half_width": st["half_width"], "segments": seg_counts,
		"warnings": Research.warnings(districts, int(bal["research"]["small_sample"]), float(bal["research"]["bias_share"])),
		"day": s.day}
	(s.research["evidence"] as Array).append(ev)
	s.add_log("research_survey", {"district": district, "topic": topic, "n": ev["n"], "value": ev["value"]})
	if int(s.research["surveys"]) >= 5:
		_unlock_concept("C06")
	if int(s.research["surveys"]) >= 10:
		_unlock_concept("C07")
	if (ev["warnings"] as Array).has("biased_sample"):
		_unlock_concept("C08")
	return ev


## Combines several surveys on one topic into one evidence entry (the notebook pools them).
func cmd_pool_evidence(topic: String) -> Dictionary:
	var s := state
	var n := 0
	var weighted := 0.0
	var districts: Array = []
	for e: Dictionary in s.research["evidence"]:
		if str(e["topic"]) == topic and str(e.get("kind", "")) == "survey":
			n += int(e["n"])
			weighted += float(e["value"]) * int(e["n"])
			for i in int(e["n"]):
				districts.append(e["district"])
	if n == 0:
		return {}
	var ev := {"id": "ev%d" % (s.research["evidence"] as Array).size(), "kind": "pooled", "topic": topic, "district": "mixed",
		"n": n, "value": weighted / n, "warnings": Research.warnings(districts, int(bal["research"]["small_sample"]), float(bal["research"]["bias_share"])),
		"day": s.day}
	(s.research["evidence"] as Array).append(ev)
	return ev


func _true_answer(topic: String, seg: String, r: RandomNumberGenerator) -> float:
	match topic:
		"resort_opinion":
			var oppose := 0.55 + (state.vitality - 40.0) / 200.0
			if seg == "office":
				oppose -= 0.15
			return 1.0 if r.randf() < oppose else 0.0
		"education":
			return 1.0 if r.randf() < (0.75 if seg == "student" else 0.35) else 0.0
		"environment":
			return 1.0 if r.randf() < (0.7 if seg == "tourist" or seg == "student" else 0.5) else 0.0
		"jobs":
			return 1.0 if r.randf() < (0.7 if seg == "worker" or seg == "family" else 0.45) else 0.0
		_:
			var budget: Array = idx["segments"][seg]["budget"]
			return (float(budget[0]) + float(budget[1])) / 2.0


func cmd_traffic_count(district: String) -> Dictionary:
	var s := state
	var r := s.rng.stream("research")
	var d: Dictionary = idx["districts"][district]
	var counts := {}
	for seg: String in (d["population"] as Dictionary).keys():
		counts[seg] = Research.traffic_count(r, population(d, seg))
	var rec := {"day": s.day, "district": district, "counts": counts}
	(s.research["traffic"] as Array).append(rec)
	s.add_log("research_traffic", rec)
	return rec


func cmd_observe(cid: String) -> Dictionary:
	var s := state
	var cs: Dictionary = s.competitors[cid]
	var rec := {"day": s.day, "competitor": cid, "menu": (cs["menu"] as Array).duplicate(), "prices": (cs["prices"] as Dictionary).duplicate(),
		"price_war": s.day <= int(cs["price_war_until"]), "customers": int(cs["customers_today"])}
	(s.research["observations"] as Array).append(rec)
	s.add_log("research_competitor", {"competitor": cid})
	_unlock_concept("C10")
	return rec


func cmd_buy_report(district: String) -> Dictionary:
	var s := state
	spend("research", int(bal["research"]["report_cost"]))
	var r := s.rng.stream("research")
	var d: Dictionary = idx["districts"][district]
	var pops := {}
	for seg: String in (d["population"] as Dictionary).keys():
		pops[seg] = Research.report_value(r, population(d, seg), float(bal["research"]["report_noise"]))
	var rec := {"day": s.day, "district": district, "population": pops}
	(s.research["reports"] as Array).append(rec)
	s.add_log("research_report", rec)
	return rec


func cmd_meet_vendor(shop_id: String) -> void:
	var s := state
	if not bool(s.shops[shop_id]["open"]):
		return
	var owner := str(idx["shops"][shop_id]["owner"])
	s.npc(owner).appraise(0.3, true, 0.3)
	if bool(idx["shops"][shop_id].get("borrowed_from_grandma", false)) and not s.met_borrowers.has(shop_id):
		s.met_borrowers.append(shop_id)
		if s.met_borrowers.size() >= 3:
			_unlock_letter(3)


func cmd_lend_vendor(shop_id: String) -> bool:
	var s := state
	var amt := int(bal["shops"]["loan_amount"])
	if s.cash < amt or not bool(s.shops[shop_id]["open"]):
		return false
	spend("vendor_loan", amt)
	s.shops[shop_id]["cash"] = int(s.shops[shop_id]["cash"]) + amt
	s.npc(str(idx["shops"][shop_id]["owner"])).appraise(0.8, true, 0.5)
	s.vendor_loans.append({"shop": shop_id, "amount": amt, "day": s.day, "status": "open"})
	return true


func cmd_street_card_join() -> void:
	var s := state
	if not bool(s.flags["street_card"]):
		return
	for shop: Dictionary in db["shops"]["shops"]:
		var id := str(shop["id"])
		if bool(s.shops[id]["open"]) and s.trust_of(str(shop["owner"])) >= float(bal["festival"]["owner_trust"]):
			s.shops[id]["street_card"] = true


func cmd_festival_ask_owners() -> int:
	var s := state
	if not bool(s.festival["started"]):
		return 0
	var owners: Array = s.festival["owners"]
	for shop: Dictionary in db["shops"]["shops"]:
		var id := str(shop["id"])
		if bool(s.shops[id]["open"]) and not owners.has(id) and s.trust_of(str(shop["owner"])) >= float(bal["festival"]["owner_trust"]):
			owners.append(id)
	s.add_log("quest_progress", {"quest": "Q8", "owners": owners.size()})
	return owners.size()


func cmd_festival_pay() -> bool:
	var s := state
	if bool(s.festival["budget_paid"]):
		return true
	var share := Festival.player_share((s.festival["owners"] as Array).size(), bal)
	if s.cash < share:
		return false
	spend("festival", share)
	for id: String in s.festival["owners"]:
		s.shops[id]["cash"] = int(s.shops[id]["cash"]) - int(bal["festival"]["owner_contribution"])
	s.festival["budget_paid"] = true
	return true


func cmd_complete_quest(qid: String, answer: Variant) -> bool:
	var s := state
	if str(s.quests.get(qid, "")) != "available":
		return false
	var ok := false
	var reward := float(bal["quests"]["trust_reward"])
	match qid:
		"Q1":
			var p := int(answer)
			var nam_margin := Economy.margin(p, 9000)
			var shop_margin := Economy.margin(int(idx["products"]["nuoc_dua"]["ref_price"]), p)
			ok = nam_margin >= 0.2 and shop_margin >= 0.4
			if ok:
				s.flags["q1_discount"] = true
				s.npc("chu_nam").add("trust", reward)
		"Q2":
			var inst := int(answer)
			ok = inst >= 500000 and inst <= 1500000
			if ok:
				s.flags["hanh_plan"] = true
				s.flags["hanh_plan_day"] = s.day
				s.npc("co_hanh").add("trust", reward + 5.0)
				s.competitors["song"]["price_war_until"] = s.day
				_unlock_concept("C15")
		"Q3":
			for e: Dictionary in s.research["evidence"]:
				if str(e["topic"]) == "education" and str(e["district"]) == "school" and int(e["n"]) >= 20:
					ok = true
			if ok:
				s.flags["minh_support"] = true
				s.npc("thay_minh").add("trust", reward + 5.0)
		"Q4":
			var counted := false
			for t: Dictionary in s.research["traffic"]:
				if str(t["district"]) == "old_market":
					counted = true
			ok = counted and not (s.research["observations"] as Array).is_empty()
			if ok:
				s.flags["q4_discount"] = true
				s.shops["tiem_banh"]["base_mult"] = float(s.shops["tiem_banh"]["base_mult"]) * 1.1
				s.npc("co_ba").add("trust", reward)
		"Q5":
			ok = true
			if str(answer) == "cooperate":
				s.flags["street_card"] = true
				s.flags["tuan_partner"] = true
				s.npc("tuan").add("trust", reward + 5.0)
				cmd_street_card_join()
		"Q6":
			var cups := 0
			for h: Dictionary in s.history.slice(maxi(0, s.history.size() - 7)):
				cups += int(h["customers"])
			ok = cups > 0 and absf(float(answer) - cups) <= 0.2 * cups
			if ok:
				s.npc("chi_thu").add("trust", reward)
				(s.research["evidence"] as Array).append({"id": "ev%d" % (s.research["evidence"] as Array).size(), "kind": "estimate",
					"topic": "environment", "district": "mixed", "n": 14, "value": float(answer), "warnings": [], "day": s.day})
		"Q7":
			ok = answer is Array and (answer as Array).size() == 7
			if ok:
				s.flags["restructure_unlocked"] = true
				s.npc("anh_quang").add("trust", 10.0)
				_unlock_concept("C15")
	s.add_log("quest_progress", {"quest": qid, "ok": ok})
	if ok:
		s.quests[qid] = "done"
		s.knowledge_points += 1
	return ok


func cmd_policy_estimate(policy_id: String, estimate: float) -> bool:
	var truth := policy_true_cost_change(policy_id)
	var ok := absf(truth) > 0.0 and absf(estimate - truth) <= 0.2 * absf(truth)
	if ok:
		state.knowledge_points += 1
	state.add_log("policy_estimate", {"policy": policy_id, "estimate": estimate, "truth": truth, "ok": ok})
	return ok


## True change in daily cost for the shop as it is today (used by the estimate tool).
func policy_true_cost_change(policy_id: String) -> float:
	var s := state
	var avg_rev := 0.0
	var n := 0
	for h: Dictionary in s.history.slice(maxi(0, s.history.size() - 7)):
		avg_rev += float(h["revenue"])
		n += 1
	avg_rev = avg_rev / n if n > 0 else 0.0
	match policy_id:
		"min_wage":
			var w := 0.0
			for st: Dictionary in s.staff:
				w += float(idx["staff"][st["id"]]["wage"]) * float(st["wage_mult"]) * (1.5 if str(st["shift"]) == "both" else 1.0)
			return w * 0.1
		"tax_percent":
			return avg_rev * float(bal["costs"]["tax_rate"]) - float(bal["costs"]["tax_flat"])
		"power_price":
			return float(bal["costs"]["utilities"]) * 0.15
		"plastic_limit":
			var c := 0.0
			for h2: Dictionary in s.history.slice(maxi(0, s.history.size() - 7)):
				c += float(h2["customers"])
			return c / maxf(1.0, float(mini(7, s.history.size()))) * float(bal["costs"]["paper_cup_cost"])
	return 0.0


func cmd_weekly_plan(plan: Dictionary, start_day: int = -1) -> void:
	var s := state
	if start_day < 0:
		start_day = s.day + 1
	var actions: Array = plan.get("actions", [])
	actions = actions.slice(0, int(bal["plan"]["action_limit"]))
	var cost := 0
	var applied: Array = []
	for a: Dictionary in actions:
		var c := _apply_plan_action(a)
		if c >= 0:
			cost += c
			applied.append(a)
	var seg_targets: Array = plan.get("segments", [])
	var survey_ok := false
	for e: Dictionary in s.research["evidence"]:
		var segs: Dictionary = e.get("segments", {})
		var cnt := 0
		for sg: String in seg_targets:
			cnt += int(segs.get(sg, 0))
		if cnt >= int(bal["plan"]["survey_n"]):
			survey_ok = true
	var observed := false
	for o: Dictionary in s.research["observations"]:
		if s.day - int(o["day"]) <= 7:
			observed = true
	var match_seg := false
	for a2: Dictionary in applied:
		match_seg = match_seg or _action_matches_segments(a2, seg_targets)
	var entry := {"week": s.plans.size() + 1, "start_day": start_day, "end_day": start_day + 6, "segments": seg_targets,
		"actions": applied, "targets": plan.get("targets", {}), "reason": plan.get("reason", ""), "cost": cost,
		"quality_flags": {"survey_target_n10": survey_ok, "competitor_observed": observed, "actions_match_segment": match_seg,
		"cost_within_half_cash": cost <= s.cash / 2 + cost}}
	s.plans.append(entry)
	s.add_log("weekly_plan", {"segments": seg_targets, "actions": applied, "targets": entry["targets"], "cost": cost})


func _action_matches_segments(a: Dictionary, segs: Array) -> bool:
	var kind := str(a.get("kind", ""))
	if kind == "add_item":
		for sg: String in segs:
			if (idx["segments"][sg]["likes"] as Array).has(str(a.get("item", ""))):
				return true
		return false
	if kind == "social":
		return segs.has("student") or segs.has("tourist")
	if kind == "paper_cups":
		return segs.has("tourist")
	if kind == "flyers":
		return true
	if kind == "upgrade":
		return segs.has("family") or segs.has("office")
	return false


## Returns the cost spent, or -1 if the action could not be applied.
func _apply_plan_action(a: Dictionary) -> int:
	var s := state
	var ac: Dictionary = bal["actions"]
	var kind := str(a.get("kind", ""))
	var week_end := s.day + 7
	match kind:
		"add_item":
			var item := str(a.get("item", ""))
			if s.menu.has(item) or not idx["products"].has(item) or s.cash < int(ac["add_item"]):
				return -1
			spend("actions", int(ac["add_item"]))
			s.menu.append(item)
			return int(ac["add_item"])
		"upgrade":
			if bool(s.flags["upgraded"]) or s.cash < int(ac["upgrade"]):
				return -1
			spend("actions", int(ac["upgrade"]))
			s.quality = minf(1.0, s.quality + float(ac["upgrade_quality"]))
			s.flags["upgraded"] = true
			return int(ac["upgrade"])
		"flyers":
			if s.cash < int(ac["flyers"]):
				return -1
			spend("marketing", int(ac["flyers"]))
			s.add_modifier("flyers", float(ac["flyers_bonus"]), week_end, {"district": str(a.get("district", "old_market"))})
			return int(ac["flyers"])
		"social":
			if s.cash < int(ac["social"]):
				return -1
			spend("marketing", int(ac["social"]))
			s.add_modifier("social", float(ac["social_bonus"]), week_end)
			return int(ac["social"])
		"delivery":
			s.flags["delivery"] = true
			return 0
		"training":
			var sid := str(a.get("staff", ""))
			for st: Dictionary in s.staff:
				if str(st["id"]) == sid and s.cash >= int(ac["training"]):
					spend("training", int(ac["training"]))
					st["skill"] = int(st["skill"]) + 1
					s.npc("staff_" + sid).appraise(0.8, true, 0.5)
					return int(ac["training"])
			return -1
		"paper_cups":
			s.flags["paper_cups"] = true
			return 0
		"local_all":
			s.flags["local_all"] = true
			for pid: String in s.supplier_local.keys():
				s.supplier_local[pid] = true
			for shop: Dictionary in db["shops"]["shops"]:
				if str(shop["id"]) == "tap_hoa" or str(shop["id"]) == "tiem_banh":
					s.npc(str(shop["owner"])).appraise(0.6, true, 0.4)
			return 0
	return -1


func cmd_negotiate(price: int, clauses: Array) -> Dictionary:
	var s := state
	_unlock_concept("C21")
	var has_ev := Negotiation.has_opposition_evidence(s.research["evidence"], int(bal["negotiation"]["evidence_min_n"]))
	var res := Negotiation.evaluate(price, clauses, db["endings"]["negotiation_clauses"], has_ev, bal)
	s.add_log("negotiation", {"price": price, "clauses": clauses, "accepted": res["accepted"], "final": res["price"]})
	return res


func cmd_paper_cups(on: bool) -> void:
	state.flags["paper_cups"] = on
	state.add_log("supplier_choice", {"product": "cups", "paper": on})


func buy_pos() -> void:
	if not bool(state.flags["pos_machine"]):
		spend("equipment", int(bal["inspection"]["pos_cost"]))
		state.flags["pos_machine"] = true


# =====================================================================
# Questions answered later by the player (state.pending)
# =====================================================================

func pending_of(kind: String) -> Array:
	var out: Array = []
	for p: Dictionary in state.pending:
		if str(p["kind"]) == kind:
			out.append(p)
	return out


func _take_pending(kind: String) -> Dictionary:
	for i in state.pending.size():
		var p: Dictionary = state.pending[i]
		if str(p["kind"]) == kind:
			state.pending.remove_at(i)
			return p
	return {}


## Questions from earlier days that were never answered: tactics count as no response, offers as
## declined, quizzes and plans as skipped.
func _expire_pending() -> void:
	var keep: Array = []
	for p: Dictionary in state.pending:
		if int(p.get("day", state.day)) >= state.day:
			keep.append(p)
		elif str(p["kind"]) == "tactic":
			respond_tactic(str(p["competitor"]), str(p["tactic"]), "none")
			_after_tactic_response(str(p["competitor"]), str(p["tactic"]))
	state.pending = keep


func resolve_event(choice: String) -> bool:
	var p := _take_pending("event")
	if p.is_empty():
		return false
	apply_event(str(p["event"]), choice)
	return true


func resolve_tactic(response: String) -> bool:
	var p := _take_pending("tactic")
	if p.is_empty():
		return false
	respond_tactic(str(p["competitor"]), str(p["tactic"]), response)
	_after_tactic_response(str(p["competitor"]), str(p["tactic"]))
	return true


## Accept with clauses runs the negotiation; returns its result ({} when declined).
func resolve_offer(accept: bool, clauses: Array) -> Dictionary:
	var p := _take_pending("offer")
	if p.is_empty() or not accept:
		return {}
	var res := cmd_negotiate(int(p["price"]), clauses)
	if bool(res["accepted"]):
		var o: Dictionary = state.offers[int(p["offer"])]
		o["result"] = "sold"
		o["final_price"] = res["price"]
		sell_shop(int(res["price"]), clauses)
	return res


## Returns true when the answer is correct.
func resolve_quiz(answer: int) -> bool:
	var p := _take_pending("quiz")
	if p.is_empty():
		return false
	_score_quiz(p["q"], answer)
	return answer == int(p["q"]["correct"])


func resolve_plan(plan: Dictionary) -> void:
	var p := _take_pending("plan")
	cmd_weekly_plan(plan, int(p.get("start_day", state.day)))


func is_council_day(day: int = -1) -> bool:
	return (bal["time"]["council_days"] as Array).has(state.day if day < 0 else day)


## The player presents at tonight's council session (it then does not run again at 22:00).
func cmd_council_present(pres: Dictionary) -> Dictionary:
	var s := state
	if not is_council_day() or bool(s.today.get("council_done", false)):
		return {}
	_council_session(s.day, pres)
	s.today["council_done"] = true
	return s.council_results[-1] if not s.council_results.is_empty() and int(s.council_results[-1]["day"]) == s.day else {}


## Final session on day 28 at 19:00.
func cmd_final_present(pres: Dictionary) -> Dictionary:
	var s := state
	if s.day != int(bal["time"]["final_day"]) or bool(s.today.get("final_done", false)):
		return {}
	_final_vote(pres)
	s.today["final_done"] = true
	return s.council_results[-1] if not s.council_results.is_empty() else {}


## Price test (GDD 8): compares two days with different prices for one item.
func price_test_rows(pid: String) -> Array:
	var rows: Array = []
	for h: Dictionary in state.history:
		var prices: Dictionary = h.get("prices", {})
		if not prices.has(pid) or not (h.get("menu", []) as Array).has(pid):
			continue
		rows.append({"day": int(h["day"]), "price": int(prices[pid]), "sold": int((h["sold"] as Dictionary).get(pid, 0)),
			"customers": int(h["customers"]), "event": str(h.get("event", "")), "tactics": (h.get("tactics", []) as Array).size(),
			"weekday": (int(h["day"]) - 1) % 7})
	return rows


func cmd_ab_test(pid: String) -> Dictionary:
	var rows := price_test_rows(pid)
	var a := {}
	var b := {}
	for i in range(rows.size() - 1, -1, -1):
		if a.is_empty():
			a = rows[i]
		elif int(rows[i]["price"]) != int(a["price"]):
			b = rows[i]
			break
	if b.is_empty():
		return {}
	_unlock_concept("C09")
	var confounders: Array = []
	if str(a["event"]) != "" or str(b["event"]) != "":
		confounders.append("event")
	if int(a["tactics"]) > 0 or int(b["tactics"]) > 0:
		confounders.append("rival")
	if (int(a["weekday"]) >= 5) != (int(b["weekday"]) >= 5):
		confounders.append("weekend")
	var rec := {"product": pid, "a": b, "b": a, "confounders": confounders}
	state.add_log("ab_test", rec)
	return rec
