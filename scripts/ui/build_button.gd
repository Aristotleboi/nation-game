class_name BuildButton
extends Button
## One building in the bar at the bottom, with its picture, name and price.

var type := ""
var _name := Look.label("", 13)
var _cost := Look.label("", 12)


func _init(building_type: String, hotkey: int) -> void:
	type = building_type
	toggle_mode = true
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(96, 88)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tooltip_text = GameData.BUILDINGS[type].text
	var workers: int = GameData.BUILDINGS[type].workers
	if workers > 0:
		tooltip_text += "\nNeeds %d worker%s." % [workers, "" if workers == 1 else "s"]
	if hotkey <= 9:
		tooltip_text += "\nKey: %d" % hotkey
	for label: Label in [_name, _cost]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(label)
	_name.text = GameData.BUILDINGS[type].name
	_name.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_name.offset_top = -42
	_name.offset_bottom = -22
	_cost.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_cost.offset_top = -23
	_cost.offset_bottom = -4


func _draw() -> void:
	Look.draw_building(self, Rect2(size.x / 2.0 - 20.0, 5, 40, 40), type)


func show_state(sim: Simulation, active: bool) -> void:
	var cost := sim.cost_of(type)
	button_pressed = active
	_cost.text = Look.cost_text(cost)
	if sim.free_buildings.get(type, 0) > 0:
		_cost.text = "Free x%d" % sim.free_buildings[type]
	_cost.add_theme_color_override("font_color", Look.DIM if sim.can_afford(cost) else Look.BAD)
