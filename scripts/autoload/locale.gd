extends Node
## Language helper: short UI strings use tr(), long content JSON uses pick().

const SUPPORTED: Array[String] = ["vi", "en"]


func _ready() -> void:
	var chosen: String = Settings.locale
	set_language(chosen if chosen != "" else "vi", false)


func set_language(code: String, persist: bool = true) -> void:
	if not SUPPORTED.has(code):
		code = "vi"
	TranslationServer.set_locale(code)
	if persist:
		Settings.locale = code
		Settings.save_settings()


func current() -> String:
	var loc: String = TranslationServer.get_locale()
	return "en" if loc.begins_with("en") else "vi"


## Picks the vi/en field of a content entry such as {"vi": "...", "en": "..."}.
func pick(entry: Variant) -> String:
	return Texts.pick(entry, current())


func money(amount: int) -> String:
	return Texts.money(amount, current())
