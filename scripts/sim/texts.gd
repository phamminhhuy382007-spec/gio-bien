class_name Texts
extends RefCounted
## Pure text helpers (no Node access) so the sim and tests can format output.


static func pick(entry: Variant, lang: String) -> String:
	if entry is Dictionary:
		var d: Dictionary = entry
		if d.has(lang):
			return str(d[lang])
		if d.has("vi"):
			return str(d["vi"])
		return ""
	return str(entry)


## VI: 25.000đ   EN: 25,000 VND
static func money(amount: int, lang: String) -> String:
	var neg := amount < 0
	var digits := str(absi(amount))
	var sep := "." if lang == "vi" else ","
	var out := ""
	var count := 0
	for i in range(digits.length() - 1, -1, -1):
		out = digits[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = sep + out
	if neg:
		out = "-" + out
	return out + ("đ" if lang == "vi" else " VND")
