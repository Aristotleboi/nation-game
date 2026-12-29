class_name TopBar
extends PanelContainer
## The strip along the top: resources, people, stability and speed.

signal speed_chosen(index: int)
signal help_pressed

const SPEED_NAMES: Array[String] = ["Pause", "1x", "2x", "4x"]

var _values := {}
var _notes := {}
var _speed_buttons: Array[Button] = []


func _ready() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	var hints := {
		"food": "Eaten by your people. If it runs out they starve.",
		"wood": "Pays for almost every building.",
		"stone": "Pays for defence, shrines and later buildings.",
		"people": "People and how many you have room for. They move in on their own while there is food and room.",
		"defence": "Holds off raiders. Comes from watchtowers.",
		"care": "Holds off plague. Comes from shrines.",
		"stability": "Your nation collapses if this reaches 0. Hunger and crises lower it, shrines raise it.",
	}
	for what: String in hints:
		var cell := VBoxContainer.new()
		cell.tooltip_text = hints[what]
		cell.mouse_filter = Control.MOUSE_FILTER_STOP
		cell.custom_minimum_size.x = 104
		cell.add_theme_constant_override("separation", -2)
		row.add_child(cell)
		_values[what] = Look.label("", 18, Look.RESOURCE_COLOURS[what])
		_notes[what] = Look.label("", 12, Look.DIM)
		cell.add_child(_values[what])
		cell.add_child(_notes[what])
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(gap)
	for i in SPEED_NAMES.size():
		var button := Button.new()
		button.text = SPEED_NAMES[i]
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size.x = 48
		button.tooltip_text = "Space pauses. Tab changes speed."
		button.pressed.connect(func() -> void: speed_chosen.emit(i))
		row.add_child(button)
		_speed_buttons.append(button)
	var help := Button.new()
	help.text = "Help"
	help.focus_mode = Control.FOCUS_NONE
	help.pressed.connect(func() -> void: help_pressed.emit())
	row.add_child(help)


func show_state(sim: Simulation, speed_index: int) -> void:
	for resource in GameData.RESOURCES:
		var amount: float = sim.amounts[resource]
		var rate: float = sim.rates[resource]
		_values[resource].text = "%s %d" % [resource.capitalize(), amount]
		_notes[resource].text = "%+d a min, max %d" % [roundi(rate), sim.storage()]
		var colour := Look.DIM
		if rate < -0.5:
			colour = Look.BAD
		elif amount >= sim.storage():
			colour = Look.GOLD
			_notes[resource].text = "Full, max %d" % sim.storage()
		_notes[resource].add_theme_color_override("font_color", colour)
	_values.people.text = "People %d/%d" % [sim.people, sim.housing()]
	_notes.people.text = "%d without work" % sim.idle_people
	_values.defence.text = "Defence %d" % sim.defence()
	_notes.defence.text = "for raids"
	_values.care.text = "Care %d" % sim.care()
	_notes.care.text = "for plague"
	_values.stability.text = "Stability %d" % ceili(sim.stability)
	_notes.stability.text = "%+.1f a min" % sim.stability_rate()
	_values.stability.add_theme_color_override("font_color",
		Look.GOOD if sim.stability > 50 else Look.GOLD if sim.stability > 25 else Look.BAD)
	_notes.stability.add_theme_color_override("font_color", Look.BAD if sim.stability_rate() < 0 else Look.DIM)
	for i in _speed_buttons.size():
		_speed_buttons[i].button_pressed = i == speed_index
