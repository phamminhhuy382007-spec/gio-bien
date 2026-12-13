class_name Exporter
extends RefCounted
## Research data export (GDD 19): log_<session>.json, day_summary_<session>.csv, weekly_<session>.csv.
## Web: browser download. Android: the Downloads folder (fallback: text to copy). Desktop: user://exports.



static func session(s: GameState) -> String:
	return "%d_%s" % [s.seed_value, GameLog.session_id]


## The log rebuilt from the saved state, so it survives save/load.
static func log_json(s: GameState) -> String:
	var out: Array = []
	for e: Dictionary in s.log:
		out.append({"session_id": GameLog.session_id, "player_code": Settings.player_code, "seed": s.seed_value,
			"locale": Locale.current(), "platform": OS.get_name(), "day": int(e["day"]), "game_time": int(e.get("game_time", 0)),
			"type": str(e["type"]), "payload": e["payload"]})
	return JSON.stringify(out, " ")


static func _csv_line(cells: Array) -> String:
	var parts: PackedStringArray = []
	for c: Variant in cells:
		var t := str(c)
		if t.contains(",") or t.contains("\"") or t.contains("\n"):
			t = "\"" + t.replace("\"", "\"\"") + "\""
		parts.append(t)
	return ",".join(parts)


static func _keys(s: GameState, field: String) -> Array:
	var ks: Array = []
	for h: Dictionary in s.history:
		var d: Variant = h.get(field, {})
		if d is Dictionary:
			for k: Variant in (d as Dictionary).keys():
				if not ks.has(str(k)):
					ks.append(str(k))
	ks.sort()
	return ks


static func day_csv(s: GameState) -> String:
	var segs := _keys(s, "by_segment")
	var lost := _keys(s, "lost")
	var parts := _keys(s, "vitality_parts")
	var head := ["day", "cash", "debt", "revenue", "expenses", "profit", "customers"]
	for k: String in segs:
		head.append("cust_" + k)
	for k: String in lost:
		head.append("lost_" + k)
	head.append_array(["reputation_avg", "staff_mood_avg", "vitality"])
	for k: String in parts:
		head.append("vit_" + k)
	head.append("open_shops")
	var lines: PackedStringArray = [_csv_line(head)]
	for h: Dictionary in s.history:
		var row: Array = [h["day"], h["cash"], h["debt"], h["revenue"], h["expenses"], h["profit"], h["customers"]]
		for k: String in segs:
			row.append(_num((h.get("by_segment", {}) as Dictionary).get(k, 0)))
		for k: String in lost:
			row.append(_num((h.get("lost", {}) as Dictionary).get(k, 0)))
		row.append("%.2f" % _avg((h.get("reputation", {}) as Dictionary).values()))
		var moods: Variant = h.get("staff_mood", {})
		row.append("%.2f" % _avg((moods as Dictionary).values() if moods is Dictionary else moods))
		row.append("%.2f" % float(h["vitality"]))
		for k: String in parts:
			row.append(_num((h.get("vitality_parts", {}) as Dictionary).get(k, 0)))
		row.append(h["open_shops"])
		lines.append(_csv_line(row))
	return "\n".join(lines) + "\n"


static func _num(v: Variant) -> String:
	if v is float:
		return "%.2f" % v
	return str(v)


static func weekly_csv(s: GameState) -> String:
	var lines: PackedStringArray = [_csv_line(["week", "start_day", "end_day", "segments", "actions", "cost",
		"target_revenue", "target_customers", "target_profit", "actual_revenue", "actual_customers", "actual_profit",
		"accuracy", "quality"])]
	for p: Dictionary in s.plans:
		var t: Dictionary = p.get("targets", {})
		var a: Dictionary = p.get("actual", {})
		var acts: Array = []
		for x: Variant in p.get("actions", []):
			acts.append(str(x.get("id", x)) if x is Dictionary else str(x))
		lines.append(_csv_line([p["week"], p["start_day"], p["end_day"], " ".join(PackedStringArray(p.get("segments", []))),
			" ".join(PackedStringArray(acts)), p.get("cost", 0), t.get("revenue", ""), t.get("customers", ""), t.get("profit", ""),
			a.get("revenue", ""), a.get("customers", ""), a.get("profit", ""), p.get("accuracy", ""), p.get("quality", "")]))
	return "\n".join(lines) + "\n"


static func _avg(vals: Array) -> float:
	var t := 0.0
	var n := 0
	for v: Variant in vals:
		if v is float or v is int:
			t += float(v)
			n += 1
	return t / n if n > 0 else 0.0


static func files(s: GameState) -> Dictionary:
	var id := session(s)
	return {"log_%s.json" % id: log_json(s), "day_summary_%s.csv" % id: day_csv(s), "weekly_%s.csv" % id: weekly_csv(s)}


## Saves the 3 files. Returns {"ok": bool, "where": String, "text": String (fallback content)}.
static func export_all(s: GameState) -> Dictionary:
	var fs := files(s)
	if OS.has_feature("web"):
		for name: String in fs.keys():
			var mime := "application/json" if name.ends_with(".json") else "text/csv"
			JavaScriptBridge.download_buffer((fs[name] as String).to_utf8_buffer(), name, mime)
		return {"ok": true, "where": "download"}
	var dir := "user://exports"
	if OS.has_feature("android"):
		dir = OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	DirAccess.make_dir_recursive_absolute(dir)
	var ok := true
	for name: String in fs.keys():
		var f := FileAccess.open(dir.path_join(name), FileAccess.WRITE)
		if f == null:
			ok = false
			break
		f.store_string(fs[name])
		f.close()
	if not ok:
		var all := ""
		for name: String in fs.keys():
			if name.ends_with(".csv"):
				all += "# " + name + "\n" + str(fs[name]) + "\n"
		return {"ok": false, "where": dir, "text": all}
	if not OS.has_feature("android") and DisplayServer.get_name() != "headless":
		OS.shell_open(ProjectSettings.globalize_path(dir))
	return {"ok": true, "where": ProjectSettings.globalize_path(dir) if dir.begins_with("user://") else dir}
