class_name Chart
extends Control
## Line or bar chart drawn with _draw() (GDD 18: no chart library).
## series: Array of {"name": String, "values": Array[float], "color": Color}. labels: x labels.

var kind := "line"   # "line" or "bar"
var series: Array = []
var labels: Array = []
var money := false
var zero_line := true


static func make(chart_kind: String, data: Array, x_labels: Array, height: float = 220.0, is_money: bool = false) -> Chart:
	var c := Chart.new()
	c.kind = chart_kind
	c.series = data
	c.labels = x_labels
	c.money = is_money
	c.custom_minimum_size = Vector2(300, height)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


func _fmt(v: float) -> String:
	if money:
		if absf(v) >= 1000000.0:
			return "%.1ftr" % (v / 1000000.0) if Locale.current() == "vi" else "%.1fM" % (v / 1000000.0)
		if absf(v) >= 1000.0:
			return "%dk" % roundi(v / 1000.0)
	return str(roundi(v))


func _draw() -> void:
	var font := get_theme_default_font()
	var fs := 15
	var left := 64.0
	var bottom := 26.0
	var top := 22.0
	var w := size.x - left - 10.0
	var h := size.y - bottom - top
	var lo := 0.0
	var hi := 1.0
	var n := 0
	for s: Dictionary in series:
		for v: Variant in s["values"]:
			lo = minf(lo, float(v))
			hi = maxf(hi, float(v))
		n = maxi(n, (s["values"] as Array).size())
	if hi - lo < 1e-6:
		hi = lo + 1.0
	var y_of := func(v: float) -> float: return top + h - (v - lo) / (hi - lo) * h
	draw_rect(Rect2(left, top, w, h), Color(1, 1, 1, 0.55))
	for k in 3:
		var v := lo + (hi - lo) * k / 2.0
		var y: float = y_of.call(v)
		draw_line(Vector2(left, y), Vector2(left + w, y), Color(0, 0, 0, 0.08), 1.0)
		draw_string(font, Vector2(4, y + 5), _fmt(v), HORIZONTAL_ALIGNMENT_LEFT, left - 8, fs, UI.MUTED)
	if zero_line and lo < 0.0:
		var y0: float = y_of.call(0.0)
		draw_line(Vector2(left, y0), Vector2(left + w, y0), Color(0, 0, 0, 0.35), 1.5)
	if n == 0:
		return
	var step := w / float(n)
	var every := maxi(1, ceili(n / 10.0))
	for i in labels.size():
		if i % every == 0 and i < n:
			draw_string(font, Vector2(left + step * (i + 0.5) - 20, size.y - 6), str(labels[i]), HORIZONTAL_ALIGNMENT_CENTER, 40, fs, UI.MUTED)
	var legend_x := left
	for si in series.size():
		var s: Dictionary = series[si]
		var col: Color = s.get("color", UI.TEAL)
		var vals: Array = s["values"]
		if kind == "bar":
			var bw := step * 0.8 / series.size()
			for i in vals.size():
				var v := float(vals[i])
				var x := left + step * i + step * 0.1 + bw * si
				var ya: float = y_of.call(maxf(v, 0.0) if lo < 0.0 else v)
				var yb: float = y_of.call(minf(v, 0.0) if lo < 0.0 else lo)
				draw_rect(Rect2(x, ya, bw - 2, maxf(1.0, yb - ya)), col if v >= 0.0 else UI.BAD)
		else:
			var pts := PackedVector2Array()
			for i in vals.size():
				pts.append(Vector2(left + step * (i + 0.5), y_of.call(float(vals[i]))))
			if pts.size() >= 2:
				draw_polyline(pts, col, 3.0, true)
			for p in pts:
				draw_circle(p, 4.0, col)
		if str(s.get("name", "")) != "":
			draw_rect(Rect2(legend_x, 4, 14, 14), col)
			draw_string(font, Vector2(legend_x + 20, 17), str(s["name"]), HORIZONTAL_ALIGNMENT_LEFT, 220, fs, UI.INK)
			legend_x += 30 + font.get_string_size(str(s["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
