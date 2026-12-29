class_name BuildBar
extends PanelContainer
## The row of buildings along the bottom. New ones appear when unlocked.

signal building_chosen(type: String)

var _row := HBoxContainer.new()
var _buttons: Array[BuildButton] = []


func _ready() -> void:
	add_theme_stylebox_override("panel", Look.box(Look.PANEL, 0, 6))
	_row.add_theme_constant_override("separation", 6)
	add_child(_row)


## The building on a number key, or "" if there isn't one.
func type_at(index: int) -> String:
	return _buttons[index].type if index < _buttons.size() else ""


func rebuild(sim: Simulation) -> void:
	for button in _buttons:
		button.queue_free()
	_buttons.clear()
	for type: String in GameData.BUILDINGS:
		if sim.is_unlocked(type):
			var button := BuildButton.new(type, _buttons.size() + 1)
			button.pressed.connect(func() -> void: building_chosen.emit(type))
			_row.add_child(button)
			_buttons.append(button)


func show_state(sim: Simulation, placing: String) -> void:
	for button in _buttons:
		button.show_state(sim, button.type == placing)
