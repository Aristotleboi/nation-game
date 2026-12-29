class_name SidePanel
extends PanelContainer
## The right-hand side: the age, the coming crisis, the selected tile and your cards.

signal pause_pressed(building: Building)
signal staff_pressed(building: Building)
signal demolish_pressed(building: Building)

var _age := Look.label("", 19, Look.GOLD)
var _age_bar := ProgressBar.new()
var _next_pick := Look.label("", 13, Look.DIM)
var _crisis := Look.label("", 17, Look.BAD)
var _crisis_text := Look.label("", 13, Look.DIM, true)
var _checks: Array[Label] = []
var _verdict := Look.label("", 13, Look.INK, true)
var _tile_name := Look.label("", 17)
var _tile_text := Look.label("", 13, Look.DIM, true)
var _buttons := HBoxContainer.new()
var _pause := Button.new()
var _staff := Button.new()
var _demolish := Button.new()
var _culture := Look.label("", 14, Look.INK, true)
var _cards := Look.label("", 13, Look.DIM, true)
var _log := Look.label("", 13, Look.DIM, true)
var _log_lines: Array[String] = []
var _building: Building


func _ready() -> void:
	custom_minimum_size.x = 290
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 5)
	scroll.add_child(column)

	_age_bar.show_percentage = false
	_age_bar.custom_minimum_size.y = 10
	_age_bar.add_theme_stylebox_override("background", Look.box(Look.PANEL_LIGHT, 4, 0))
	_age_bar.add_theme_stylebox_override("fill", Look.box(Look.GOLD, 4, 0))
	for node: Control in [_age, _age_bar, _next_pick, HSeparator.new(), _crisis, _crisis_text]:
		column.add_child(node)
	for i in 3:
		_checks.append(Look.label("", 15))
		column.add_child(_checks[i])
	for node: Control in [_verdict, HSeparator.new(), _tile_name, _tile_text, _buttons, HSeparator.new(), _culture, _cards, _log]:
		column.add_child(node)

	_pause.pressed.connect(func() -> void: pause_pressed.emit(_building))
	_staff.text = "Staff first"
	_staff.tooltip_text = "Workers go to this building before any other."
	_staff.pressed.connect(func() -> void: staff_pressed.emit(_building))
	_demolish.text = "Demolish"
	_demolish.tooltip_text = "Gives back half of what it cost."
	_demolish.pressed.connect(func() -> void: demolish_pressed.emit(_building))
	for button: Button in [_pause, _staff, _demolish]:
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 13)
		_buttons.add_child(button)


func add_log(text: String) -> void:
	_log_lines.push_front(text)
	_log_lines.resize(mini(_log_lines.size(), 4))
	_log.text = "\n".join(_log_lines)


func clear_log() -> void:
	_log_lines.clear()
	_log.text = ""


static func clock(seconds: float) -> String:
	var whole := ceili(seconds)
	return "%d:%02d" % [whole / 60, whole % 60]


func show_state(sim: Simulation, focus: Vector2i) -> void:
	_age.text = sim.age_data().name
	_age_bar.max_value = sim.age_data().seconds
	_age_bar.value = sim.time
	_next_pick.text = "Age %d of %d. " % [sim.age + 1, GameData.AGES.size()]
	if sim.next_investment_at() < INF:
		_next_pick.text += "Next pick in %s" % clock(maxf(0.0, sim.next_investment_at() - sim.time))
	else:
		_next_pick.text += "No picks left this age"
	_show_crisis(sim)
	_show_tile(sim, focus)
	_show_cards(sim)


func _show_crisis(sim: Simulation) -> void:
	_crisis.text = "%s in %s" % [sim.crisis_data().name, clock(sim.seconds_left())]
	_crisis_text.text = sim.crisis_data().text
	var checks := sim.crisis_checks()
	for i in _checks.size():
		_checks[i].visible = i < checks.size()
		if i < checks.size():
			var check := checks[i]
			_checks[i].text = "%s  %d / %d" % [check.what.capitalize(), check.have, check.need]
			_checks[i].add_theme_color_override("font_color", Look.GOOD if check.have >= check.need else Look.BAD)
	var loss := sim.crisis_loss()
	if loss < 0.5:
		_verdict.text = "You are ready."
	elif loss >= sim.stability:
		_verdict.text = "Right now this would end your nation."
	else:
		_verdict.text = "Right now this would cost %d stability." % ceili(loss)
	_verdict.add_theme_color_override("font_color",
		Look.GOOD if loss < 0.5 else Look.BAD if loss >= sim.stability else Look.GOLD)


func _show_tile(sim: Simulation, focus: Vector2i) -> void:
	_building = sim.buildings.get(focus)
	_buttons.visible = _building != null and _building.type != "town"
	if focus == MapView.NOWHERE:
		_tile_name.text = "Nothing selected"
		_tile_text.text = "Pick a building below and click a tile, or click a building to manage it."
	elif _building == null:
		_tile_name.text = GameData.TERRAIN_NAMES[sim.terrain_at(focus)]
		_tile_text.text = "" if sim.in_border(focus) else "Outside your land. Your border grows each age."
	else:
		_tile_name.text = _building.data().name
		var text := MapView.describe_output(sim, _building.type, focus)
		var needed := sim.workers_needed(_building.type)
		if needed > 0:
			text += "\nWorkers %d / %d" % [_building.workers, needed]
			if _building.paused:
				text += " (closed)"
			elif _building.workers < needed:
				text += ". It makes less until more people are free."
		_tile_text.text = text
		_pause.visible = needed > 0
		_staff.visible = needed > 0
		_pause.text = "Open" if _building.paused else "Close"
		_pause.tooltip_text = "Closing frees its workers for other buildings."


func _show_cards(sim: Simulation) -> void:
	_culture.text = "Culture: none yet"
	if sim.culture != "":
		var culture: Dictionary = GameData.CULTURES[sim.culture]
		_culture.text = "Culture: %s\n%s" % [culture.name, culture.text]
	var names: Array[String] = []
	for entry in sim.history:
		if entry.kind == "turning_point":
			names.append(GameData.TURNING_POINTS[entry.key].name)
	_cards.visible = not names.is_empty()
	_cards.text = "Turning points: " + ", ".join(names)
