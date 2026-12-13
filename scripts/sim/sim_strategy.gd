class_name SimStrategy
extends RefCounted
## Automatic player used by tools/simulate.gd, tests and the --autoplay mode.
## Four kinds (GDD 22, Mốc 1):
##  idle      – helps nobody, reference prices, restocks, ignores rivals, quests and council.
##  default   – reference prices, restock = yesterday's sales +10%, valid responses,
##              local suppliers from week 2, cheap quests.
##  community – default + puts Town Vitality first (vendors, festival, evidence, local staff).
##  dirty     – like default for running the shop, but answers rivals with unethical actions.

const KINDS: Array[String] = ["idle", "default", "community", "dirty"]

var kind: String = "default"


func _init(kind_name: String = "default") -> void:
	kind = kind_name if KINDS.has(kind_name) else "default"


func _rng(r: DayRunner) -> RandomNumberGenerator:
	return r.state.rng.stream("strategy")


func _helps() -> bool:
	return kind == "default" or kind == "community" or kind == "dirty"


# ---------------------------------------------------------------------
# Morning: prices, stock, shifts
# ---------------------------------------------------------------------

func on_morning(r: DayRunner) -> void:
	var s := r.state
	for pid: String in s.menu:
		r.cmd_set_price(pid, int(r.idx["products"][pid]["ref_price"]))
	var local := false
	if kind == "community":
		local = true
	elif kind == "default" and s.day >= 8:
		local = true
	for pid: String in s.menu:
		if bool(s.supplier_local.get(pid, false)) != local:
			r.cmd_set_supplier(pid, local)
	_restock(r)
	if kind == "community":
		_community_staff(r)


func _restock(r: DayRunner) -> void:
	var s := r.state
	var last: Dictionary = s.history[-1] if not s.history.is_empty() else {}
	var sold: Dictionary = {}
	var lost_stockout := 0
	if not last.is_empty():
		sold = last.get("sold", {})
		lost_stockout = int((last["lost"] as Dictionary).get("stockout", 0))
	var menu: Array = s.menu
	for pid: String in menu:
		var target: int
		if sold.is_empty():
			target = 25
		else:
			var y := int(sold.get(pid, 0))
			target = ceili(y * 1.1) + ceili(float(lost_stockout) / maxf(1.0, menu.size()))
			target = maxi(target, 8)
		var have := Inventory.count(s.inventory, pid)
		var need := target - have
		if need > 0:
			r.cmd_order(pid, need, bool(s.supplier_local.get(pid, false)))


func _community_staff(r: DayRunner) -> void:
	var s := r.state
	# Hire local helpers once the queue loses customers and cash allows it (local jobs count for Vitality).
	var last: Dictionary = s.history[-1] if not s.history.is_empty() else {}
	if last.is_empty() or int((last["lost"] as Dictionary).get("wait", 0)) < 8:
		return
	if s.day >= 3 and s.cash > 2500000 and s.staff.size() < 2:
		r.cmd_hire("khang")
	elif s.day >= 15 and s.cash > 12000000 and s.staff.size() < 3:
		r.cmd_hire("ngoc")


# ---------------------------------------------------------------------
# Events and rival tactics
# ---------------------------------------------------------------------

func on_event(r: DayRunner, ev: String) -> String:
	var s := r.state
	match ev:
		"machine_broken":
			return "repair" if s.cash > 1500000 else "no_coffee_today"
		"milk_price":
			return "absorb"
		"group_order":
			return "accept"
		"heavy_rain":
			return "delivery"
		"raise_request":
			return "refuse" if kind == "idle" else "half"
		"staff_argument":
			return "side_customer" if kind == "idle" else "talk_private"
		"staff_sick":
			return "temp_worker" if s.cash > 1500000 and kind != "idle" else "cover"
		"influencer":
			return "special" if s.cash > 1500000 and kind != "idle" else "normal"
		"vendor_loan":
			if kind == "community" and s.cash > 2500000:
				return "lend"
			if kind == "idle" or kind == "dirty":
				return "refuse"
			return "refer_support"
		"power_cut":
			return "no_power_items"
	return "none"


const RESPONSES := {
	"price_war": "differentiate",
	"copy_item": "improve_item",
	"fake_review": "reply_with_evidence",
	"rumor": "public_test",
	"poach_staff": "recognize",
	"grab_lot": "act_early",
	"report": "stay_compliant",
	"bogo": "own_event",
}


func on_tactic(r: DayRunner, cid: String, tactic: String) -> String:
	var s := r.state
	if kind == "idle":
		return "none"
	if kind == "dirty":
		r.cmd_unethical(cid, "spread_rumor" if tactic == "rumor" else "hire_fake_reviews")
		return "none"
	if tactic == "price_war" and s.trust_of(str(r.idx["competitors"][cid]["owner"])) >= 50.0:
		return "talk_owner"
	if tactic == "rumor" and s.cash < 1500000:
		return "invite_real_reviews"  # not valid for a rumor, the shop cannot afford the test
	return str(RESPONSES.get(tactic, "none"))


func on_policy_announced(r: DayRunner, p: Dictionary) -> void:
	if kind == "idle":
		return
	match str(p["id"]):
		"plastic_limit":
			r.cmd_paper_cups(true)
		"e_invoice":
			if r.state.cash > 1500000:
				r.buy_pos()


# ---------------------------------------------------------------------
# Evening: quests, research, community work
# ---------------------------------------------------------------------

func on_evening(r: DayRunner) -> void:
	var s := r.state
	if kind == "idle":
		return
	var day := s.day
	# Late e-invoice purchase if it could not be afforded when announced.
	for p: Dictionary in s.policies:
		if str(p["id"]) == "e_invoice" and day >= int(p["announce_day"]) and not bool(s.flags["pos_machine"]) and s.cash > 1500000:
			r.buy_pos()
	# Meet grandma's borrowers early in act 2 (story) – default and community.
	if day >= 8 and day <= 10:
		for sid: String in ["tiem_banh", "pho", "hoa", "may"]:
			r.cmd_meet_vendor(sid)
	_quests(r)
	_research(r)
	if kind == "community":
		_community(r)
	if kind == "dirty" and day >= 5 and day % 5 == 0:
		var target := _biggest_rival(r)
		if target != "":
			r.cmd_unethical(target, "below_cost")


func _biggest_rival(r: DayRunner) -> String:
	var best := ""
	var best_n := -1
	for cid: String in r.state.competitors.keys():
		var c: Dictionary = r.state.competitors[cid]
		if bool(c["open"]) and int(c["customers_today"]) > best_n:
			best_n = int(c["customers_today"])
			best = cid
	return best


func _quests(r: DayRunner) -> void:
	var s := r.state
	var q: Dictionary = s.quests
	if q.get("Q1", "") == "available":
		r.cmd_complete_quest("Q1", 16000)
	if q.get("Q2", "") == "available" and kind != "dirty":
		r.cmd_complete_quest("Q2", 1000000)
	if q.get("Q4", "") == "available":
		r.cmd_traffic_count("old_market")
		r.cmd_observe("song")
		r.cmd_complete_quest("Q4", null)
	if q.get("Q5", "") == "available":
		r.cmd_complete_quest("Q5", "cooperate" if kind != "dirty" else "alone")
	if q.get("Q6", "") == "available" and s.history.size() >= 7:
		var cups := 0
		for h: Dictionary in s.history.slice(maxi(0, s.history.size() - 7)):
			cups += int(h["customers"])
		r.cmd_complete_quest("Q6", float(cups))
	if q.get("Q7", "") == "available":
		r.cmd_complete_quest("Q7", _cash_flow_table(r))
	if q.get("Q3", "") == "available" and kind == "community":
		r.cmd_survey("school", 22, "education")
		r.cmd_complete_quest("Q3", null)


## Seven-day cash flow forecast from the last week's average (what Q7 asks for).
func _cash_flow_table(r: DayRunner) -> Array:
	var s := r.state
	var rows: Array = []
	var avg := 0
	var n := 0
	for h: Dictionary in s.history.slice(maxi(0, s.history.size() - 7)):
		avg += int(h["profit"])
		n += 1
	avg = avg / maxi(1, n)
	var cash := s.cash
	for i in 7:
		cash += avg
		rows.append(cash)
	return rows


func _research(r: DayRunner) -> void:
	var s := r.state
	var day := s.day
	# Observe a rival once a week so plans can count it.
	if day % 7 == 6:
		var cid := _biggest_rival(r)
		if cid != "":
			r.cmd_observe(cid)
	# Resort opinion survey across districts, pooled (evidence for negotiation and the final vote).
	if day == 12 or (kind == "community" and day == 20):
		for d: String in ["old_market", "residential", "harbor", "school"]:
			r.cmd_survey(d, 6, "resort_opinion")
		r.cmd_pool_evidence("resort_opinion")
	if kind == "community":
		if day == 5:
			for d: String in ["old_market", "residential", "new_street"]:
				r.cmd_survey(d, 5, "jobs")
			r.cmd_pool_evidence("jobs")
		if day == 13:
			for d: String in ["harbor", "old_market", "school"]:
				r.cmd_survey(d, 5, "environment")
			r.cmd_pool_evidence("environment")
		if day == 19:
			for d: String in ["school", "residential", "old_market"]:
				r.cmd_survey(d, 5, "education")
			r.cmd_pool_evidence("education")


func _community(r: DayRunner) -> void:
	var s := r.state
	# Visit every open vendor in the market each day (like grandma used to).
	for shop: Dictionary in r.db["shops"]["shops"]:
		r.cmd_meet_vendor(str(shop["id"]))
	# Lend to a vendor about to close (like grandma did).
	for shop: Dictionary in r.db["shops"]["shops"]:
		var st: Dictionary = s.shops[shop["id"]]
		if bool(st["open"]) and int(st["cash"]) < 0 and int(st["neg_days"]) >= 1 and s.cash > 3000000:
			var open_loan := false
			for vl: Dictionary in s.vendor_loans:
				if str(vl["shop"]) == str(shop["id"]) and str(vl["status"]) == "open":
					open_loan = true
			if not open_loan:
				r.cmd_lend_vendor(str(shop["id"]))
	if bool(s.flags["street_card"]):
		r.cmd_street_card_join()
	if bool(s.festival["started"]) and not bool(s.festival["happened"]) and s.day <= 21:
		r.cmd_festival_ask_owners()
		if (s.festival["owners"] as Array).size() >= int(r.bal["festival"]["min_owners"]) and s.cash > 4000000:
			r.cmd_festival_pay()


# ---------------------------------------------------------------------
# Weekly plan, council, offers, final
# ---------------------------------------------------------------------

func on_plan(r: DayRunner) -> Dictionary:
	if kind == "idle":
		return {}
	var s := r.state
	var week := s.plans.size() + 1
	var actions: Array = []
	var segments: Array = ["worker", "family"]
	match week:
		1:
			actions = [{"kind": "add_item", "item": "nuoc_ep_cam"}]
		2:
			actions = [{"kind": "flyers", "district": "old_market"}]
			if kind == "community":
				actions.append({"kind": "local_all"})
			else:
				actions.append({"kind": "add_item", "item": "tra_dao"})
		3:
			if s.cash > 6000000:
				actions = [{"kind": "upgrade"}]
			else:
				actions = [{"kind": "flyers", "district": "old_market"}]
			actions.append({"kind": "add_item", "item": "nuoc_dua"})
			segments = ["family", "tourist"]
		_:
			actions = [{"kind": "flyers", "district": "old_market"}, {"kind": "paper_cups"}]
			segments = ["family", "tourist"]
	# Targets: last 7 days (or day 1 x 7) as the estimate.
	var rev := 0
	var cust := 0
	var prof := 0
	var hist: Array = s.history.slice(maxi(0, s.history.size() - 6))
	var n := hist.size() + 1
	for h: Dictionary in hist:
		rev += int(h["revenue"])
		cust += int(h["customers"])
		prof += int(h["profit"])
	rev += int(s.today["revenue"])
	cust += int(s.today["customers"])
	prof += int(s.today["revenue"]) - r.total_expense()
	var targets := {"revenue": rev * 7 / n, "customers": cust * 7 / n, "profit": prof * 7 / n}
	if week >= 2:
		targets["vitality"] = roundi(s.vitality + (3.0 if kind == "community" else 0.0))
	return {"segments": segments, "actions": actions, "targets": targets, "reason": "last_week_sales"}


func _valid_evidence(r: DayRunner) -> Array:
	var out: Array = []
	for e: Dictionary in r.state.research["evidence"]:
		if Research.is_valid_evidence(e):
			out.append(e)
	return out


func on_council(r: DayRunner, _day: int, proposals: Array) -> Dictionary:
	if kind == "idle":
		return {}
	var target := ""
	for p: Dictionary in proposals:
		if str(p["by"]) == "player":
			target = str(p["id"])
	if target == "":
		for p: Dictionary in proposals:
			if str(p["by"]) == "citizens":
				target = str(p["id"])
				break
	if target == "":
		return {}
	var ids: Array = []
	for e: Dictionary in _valid_evidence(r):
		if ids.size() < int(r.bal["council"]["max_evidence"]):
			ids.append(e["id"])
	return {"proposal": target, "evidence": ids}


func on_final_vote(r: DayRunner) -> Dictionary:
	if kind == "idle":
		return {}
	var ids: Array = []
	var ev: Array = _valid_evidence(r)
	for e: Dictionary in ev:
		if ids.size() < int(r.bal["council"]["max_evidence_final"]):
			ids.append(e["id"])
	var option := "amend"
	if kind == "community":
		# Ask for an outright rejection only when it would clearly pass without lobbying.
		var stances: Dictionary = r.db["council"]["final"]["options"]["reject"]
		var res := Council.vote(r.council_members(), stances, r._member_trusts(), ev.slice(0, 5), {},
			r.db["council"]["topic_relations"], Council.final_vitality_term(r.state.vitality, r.bal), r.bal)
		if int(res["yes"]) >= 5:
			option = "reject"
	return {"option": option, "evidence": ids}


func on_offer(_r: DayRunner, _offer: Dictionary) -> Dictionary:
	return {"accept": false}


func on_quiz(r: DayRunner, q: Dictionary) -> int:
	if kind == "idle":
		return -1
	var p := 0.8 if kind == "community" else 0.65
	if _rng(r).randf() < p:
		return int(q["correct"])
	return (int(q["correct"]) + 1) % (q["choices"] as Array).size()


func on_negative_cash(r: DayRunner) -> void:
	if kind == "idle":
		return
	var s := r.state
	var need := -s.cash + 500000
	need = ceili(need / 100000.0) * 100000
	if not r.cmd_take_loan("C", need):
		r.cmd_take_loan("A", need)


func before_debt_due(_r: DayRunner) -> void:
	pass
