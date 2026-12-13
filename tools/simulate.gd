extends SceneTree
## Headless simulation (GDD 20, Mốc 1).
## godot_console --headless --script res://tools/simulate.gd -- --seed 42 --strategy default --days 28
## Extra: --seeds N runs N seeds (max 10) starting at --seed and prints a summary table.
##        --quiet hides the per-day table.

const MAX_SEEDS := 10

var args_detail := false


func _initialize() -> void:
	var args := _parse(OS.get_cmdline_user_args())
	var seed0 := int(args.get("seed", "42"))
	var strategy := str(args.get("strategy", "default"))
	var days := int(args.get("days", "28"))
	var n := clampi(int(args.get("seeds", "1")), 1, MAX_SEEDS)
	var quiet := args.has("quiet") or n > 1
	args_detail = args.has("detail")
	var db := DataDB.load_all()
	var rows: Array = []
	for i in n:
		rows.append(run_one(db, seed0 + i, strategy, days, quiet))
	if n > 1:
		_print_summary(strategy, rows)
	quit()


static func _parse(argv: PackedStringArray) -> Dictionary:
	var out := {}
	var i := 0
	while i < argv.size():
		var a := argv[i]
		if a.begins_with("--"):
			var key := a.substr(2)
			if i + 1 < argv.size() and not argv[i + 1].begins_with("--"):
				out[key] = argv[i + 1]
				i += 1
			else:
				out[key] = "1"
		i += 1
	return out


func run_one(db: Dictionary, seed_value: int, strategy: String, days: int, quiet: bool) -> Dictionary:
	var runner := DayRunner.new(db)
	runner.new_state(seed_value)
	runner.strategy = SimStrategy.new(strategy)
	if not quiet:
		print("seed=%d strategy=%s days=%d" % [seed_value, strategy, days])
		print("%-3s %11s %11s %10s %10s %5s %4s %4s %-11s  %s" % ["day", "cash", "debt", "revenue", "profit", "vital", "open", "cust", "lost p/s/w", "events"])
	while not runner.is_over() and runner.state.day <= days:
		var sm := runner.run_day()
		if not quiet:
			var ev: Array = []
			for t: String in sm["tactics"]:
				ev.append("tactic " + t)
			for p: String in sm["policies_new"]:
				ev.append("policy " + p)
			for c: String in sm["closed_today"]:
				ev.append("CLOSED " + c)
			if str(sm["event"]) != "":
				ev.append("event %s/%s" % [sm["event"], sm["event_choice"]])
			for v: String in runner.verbose_events:
				if v.begins_with("vote:") or v == "festival" or v.begins_with("quit:") or v.begins_with("open:"):
					ev.append(v)
			var lost: Dictionary = sm["lost"]
			print("%-3d %11d %11d %10d %10d %5.1f %4d %4d %-11s  %s" % [sm["day"], sm["cash"], sm["debt"], sm["revenue"],
				sm["profit"], sm["vitality"], sm["open_shops"], sm["customers"],
				"%d/%d/%d" % [lost.get("price", 0), lost.get("stockout", 0), lost.get("wait", 0)], ", ".join(ev)])
			if args_detail:
				var vp: Dictionary = sm["vitality_parts"]
				print("     parts shops=%d jobs=%.0f tour=%.0f trust=%.1f seg=%s" % [vp["open_shops"], vp["jobs_index"],
					vp["tourist_index"], vp["community_trust"], JSON.stringify(sm["by_segment"])])
	var s := runner.state
	var closed := 0
	for sid: String in s.shops.keys():
		if not bool(s.shops[sid]["open"]):
			closed += 1
	for cid: String in s.competitors.keys():
		if bool(s.competitors[cid]["closed"]):
			closed += 1
	var row := {"seed": seed_value, "ending": s.ending if s.ending != "" else "-", "cash": s.cash, "debt": s.debt,
		"debt_status": s.debt_status, "vitality": s.vitality, "ethics": s.ethics_score, "closed": closed,
		"resort": s.resort_result, "festival": bool(s.festival.get("happened", false)), "score": s.final_score,
		"rank": s.rank, "profit": s.cumulative_profit, "bankrupt": s.bankrupt, "tactics": s.tactic_log.size()}
	if not quiet:
		print("ENDING %s  debt=%s  resort=%s  vitality=%.1f  ethics=%d  closed=%d  festival=%s  score=%.1f rank=%s" % [
			row["ending"], row["debt_status"], row["resort"], row["vitality"], row["ethics"], closed, row["festival"],
			row["score"], row["rank"]])
		print("  festival=%s quests=%s trust_owners=%s" % [JSON.stringify(s.festival), JSON.stringify(s.quests), _owner_trusts(runner)])
	return row


func _owner_trusts(runner: DayRunner) -> String:
	var parts: Array = []
	for shop: Dictionary in runner.db["shops"]["shops"]:
		parts.append("%s:%.0f" % [shop["id"], runner.state.trust_of(str(shop["owner"]))])
	return " ".join(parts)


func _print_summary(strategy: String, rows: Array) -> void:
	print("strategy=%s seeds=%d" % [strategy, rows.size()])
	print("%-5s %-3s %-13s %-9s %11s %11s %5s %4s %4s %4s %6s %s" % ["seed", "end", "debt", "resort", "cash", "profit",
		"vital", "eth", "shut", "tact", "score", "fest"])
	var endings := {}
	var vit := 0.0
	var eth := 0.0
	var closed := 0.0
	var bankrupt := 0
	for row: Dictionary in rows:
		print("%-5d %-3s %-13s %-9s %11d %11d %5.1f %4d %4d %4d %6.1f %s" % [row["seed"], row["ending"], row["debt_status"],
			row["resort"], row["cash"], row["profit"], row["vitality"], row["ethics"], row["closed"], row["tactics"],
			row["score"], "Y" if bool(row["festival"]) else "-"])
		endings[row["ending"]] = int(endings.get(row["ending"], 0)) + 1
		vit += float(row["vitality"])
		eth += float(row["ethics"])
		closed += float(row["closed"])
		if bool(row["bankrupt"]):
			bankrupt += 1
	var n := float(rows.size())
	print("SUMMARY %s endings=%s bankrupt=%d avg_vitality=%.1f avg_ethics=%.1f avg_closed=%.1f" % [
		strategy, JSON.stringify(endings), bankrupt, vit / n, eth / n, closed / n])
