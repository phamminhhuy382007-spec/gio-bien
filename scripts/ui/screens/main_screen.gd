extends Control
## Placeholder main screen until Mốc 2/3 build the world and UI.


func _ready() -> void:
	var label := Label.new()
	label.text = tr("GAME_TITLE") + "\n" + tr("MAIN_PLACEHOLDER")
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(label)
