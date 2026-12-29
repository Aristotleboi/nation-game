class_name Overlay
extends Control
## Everything that covers the map: the start screen, card picks, crisis reports
## and the end of a run.

signal card_chosen(index: int)
signal continue_pressed

const KIND_TITLES := {
	"culture": ["Choose a culture", "It lasts for this age, then leaves a smaller tradition for the rest of the run."],
	"investment": ["Choose an investment", "A small boost you keep for the rest of the run."],
	"turning_point": ["Turning point", "This changes the rules for the rest of the run. Some choices close others."],
}
const KIND_COLOURS := {
	"culture": Color("b79be8"), "investment": Color("8fcf7a"), "turning_point": Color("f0c45c"),
}

var _column := VBoxContainer.new()
var _card_count := 0
var _can_continue := false
var _opened_at := 0

## Ignore card input for this many milliseconds after the cards appear, so a
## click meant for the map can't choose one by accident.
var guard_ms := 400


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0.06, 0.08, 0.1, 0.9)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	_column.add_theme_constant_override("separation", 12)
	centre.add_child(_column)
	hide()


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not event.is_pressed() or event.is_echo():
		return
	var number: int = event.keycode - KEY_1
	if number >= 0 and number < _card_count:
		accept_event()
		_choose(number)
	elif _can_continue and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		accept_event()
		continue_pressed.emit()


func _choose(index: int) -> void:
	if Time.get_ticks_msec() - _opened_at >= guard_ms:
		card_chosen.emit(index)


func close() -> void:
	_clear()
	hide()


func _clear() -> void:
	for child in _column.get_children():
		_column.remove_child(child)
		child.queue_free()
	_card_count = 0
	_can_continue = false


func _title(text: String, colour := Look.INK) -> void:
	_line(text, 30, colour)


func _line(text: String, size_px := 16, colour := Look.INK, wrap_width := 0) -> void:
	var label := Look.label(text, size_px, colour, wrap_width > 0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if wrap_width > 0:
		label.custom_minimum_size.x = wrap_width
	_column.add_child(label)


func _continue_button(text: String) -> void:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(220, 46)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.focus_mode = Control.FOCUS_NONE
	button.tooltip_text = "Enter"
	button.pressed.connect(func() -> void: continue_pressed.emit())
	_column.add_child(button)
	_can_continue = true


func show_help(button_text: String) -> void:
	_clear()
	_title("Nation Game", Look.GOLD)
	_line("Lead a young nation through %d ages. Each age ends in a crisis you can see coming." % GameData.AGES.size())
	var help := Look.label("\n".join([
		"Pick a building at the bottom, then click a bright tile to place it.",
		"Farms like fertile soil. Woodcutters go beside forest, quarries beside hills.",
		"People move in while there is food and room, and take jobs on their own.",
		"The right side shows the next crisis and what it will ask of you.",
		"You collapse if stability reaches 0.",
		"",
		"Good first steps: a woodcutter, a farm, then a house.",
		"",
		"Space  pause          Tab  change speed          1 to 9  choose a building or card",
		"Right click or Esc  stop placing",
	]), 16, Look.INK)
	help.add_theme_constant_override("line_spacing", 5)
	_column.add_child(help)
	_continue_button(button_text)
	show()


func show_pick(sim: Simulation) -> void:
	_clear()
	var kind := sim.pick_kind
	_title(KIND_TITLES[kind][0], KIND_COLOURS[kind])
	_line(KIND_TITLES[kind][1], 15, Look.DIM)
	_line(_situation(sim), 15, Look.DIM)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	_column.add_child(row)
	for i in sim.pick_options.size():
		row.add_child(_card(sim, kind, sim.pick_options[i], i))
	_card_count = sim.pick_options.size()
	_opened_at = Time.get_ticks_msec()
	show()


## One line on how things stand, so you can choose without closing the cards.
func _situation(sim: Simulation) -> String:
	if sim.pick_kind == "turning_point":
		return "Next: %s" % GameData.AGES[sim.age + 1].name
	var parts: Array[String] = []
	for check in sim.crisis_checks():
		parts.append("%s %d / %d" % [check.what, check.have, check.need])
	return "%s in %s: %s" % [sim.crisis_data().name, SidePanel.clock(sim.seconds_left()), ", ".join(parts)]


func _card(sim: Simulation, kind: String, key: String, index: int) -> Button:
	var data := Simulation.card_data(kind, key)
	var colour: Color = KIND_COLOURS[kind]
	var card := Button.new()
	var big := kind == "turning_point"
	card.custom_minimum_size = Vector2(290, 330) if big else Vector2(222, 230)
	card.focus_mode = Control.FOCUS_NONE
	card.add_theme_stylebox_override("normal", Look.box(Look.PANEL_LIGHT, 10, 14, colour.darkened(0.45)))
	card.add_theme_stylebox_override("hover", Look.box(Look.PANEL_LIGHT.lightened(0.08), 10, 14, colour))
	card.pressed.connect(_choose.bind(index))
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 14)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 8)
	card.add_child(column)
	column.add_child(Look.label("%d   %s" % [index + 1, data.get("group", "")], 13, colour))
	column.add_child(Look.label(data.name, 20, Look.INK, true))
	column.add_child(Look.label(sim.card_text(kind, key), 15, Look.INK, true))
	if data.has("tradition_text"):
		column.add_child(Look.label("Tradition: %s." % data.tradition_text.to_lower().trim_suffix("."), 13, colour, true))
	if data.get("unlocks", "") != "":
		var building: Dictionary = GameData.BUILDINGS[data.unlocks]
		column.add_child(Look.label("Unlocks %s: %s" % [building.name, building.text], 15, Look.GOOD, true))
	var closes: Array[String] = []
	for other: String in data.get("closes", []):
		if not sim.taken.has(other):
			closes.append(GameData.TURNING_POINTS[other].name)
	if not closes.is_empty():
		column.add_child(Look.label("Closes: %s" % ", ".join(closes), 13, Look.BAD, true))
	var owned: int = sim.taken.get(key, 0)
	if owned > 0:
		column.add_child(Look.label("Taken %d time%s" % [owned, "" if owned == 1 else "s"], 13, Look.DIM))
	return card


func show_report(sim: Simulation) -> void:
	_clear()
	var report := sim.report
	_title(GameData.CRISES[report.crisis].name, Look.GOOD if report.fully_ready else Look.BAD)
	for check: Dictionary in report.checks:
		var met: bool = check.have >= check.need
		_line("%s: had %d, needed %d" % [check.what.capitalize(), check.have, check.need], 18, Look.GOOD if met else Look.BAD)
	if report.fully_ready:
		_line("You were ready. Stability rises by %d." % GameData.CRISIS_REWARD)
	else:
		_line("You lost %d stability and %d people." % [ceili(report.loss), report.deaths])
	if report.survived and report.loot > 0:
		_line("Your warriors plundered %d of each resource." % report.loot, 16, Look.GOLD)
	_continue_button("Continue")
	show()


func show_end(sim: Simulation) -> void:
	_clear()
	if sim.won:
		_title("Your nation endures", Look.GOLD)
		_line("You made it through all %d ages." % GameData.AGES.size())
	else:
		_title("Your nation collapsed", Look.BAD)
		_line("It fell in the %s, age %d of %d." % [sim.age_data().name, sim.age + 1, GameData.AGES.size()])
	_line("Most people at once: %d" % sim.peak_people)
	var names: Array[String] = []
	for kind: String in ["culture", "turning_point", "investment"]:
		names.clear()
		for entry in sim.history:
			if entry.kind == kind:
				names.append(Simulation.card_data(kind, entry.key).name)
		if not names.is_empty():
			var heading: String = { "culture": "Cultures", "turning_point": "Turning points", "investment": "Investments" }[kind]
			_line("%s: %s" % [heading, ", ".join(names)], 15, KIND_COLOURS[kind], 760)
	_continue_button("Start a new run")
	show()
