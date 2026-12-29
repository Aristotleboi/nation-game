class_name MapView
extends Control
## Draws the map and turns mouse clicks into "this tile was clicked".

signal cell_clicked(cell: Vector2i)
signal cancelled

const NOWHERE := Vector2i(-1, -1)

var sim: Simulation
var placing := ""                ## the building type being placed, or ""
var selected := NOWHERE
var hovered := NOWHERE


func _ready() -> void:
	clip_contents = true
	mouse_exited.connect(func() -> void: hovered = NOWHERE)


func _process(_delta: float) -> void:
	queue_redraw()  # ask Godot to call _draw() again this frame


func _tile_size() -> float:
	return floorf(minf(size.x / GameData.MAP_WIDTH, size.y / GameData.MAP_HEIGHT))


func _origin() -> Vector2:
	var map_size := Vector2(GameData.MAP_WIDTH, GameData.MAP_HEIGHT) * _tile_size()
	return ((size - map_size) / 2.0).floor()


func cell_rect(cell: Vector2i) -> Rect2:
	return Rect2(_origin() + Vector2(cell) * _tile_size(), Vector2.ONE * _tile_size())


func _cell_under(point: Vector2) -> Vector2i:
	var cell := Vector2i(((point - _origin()) / _tile_size()).floor())
	return cell if Simulation.in_map(cell) else NOWHERE


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		hovered = _cell_under(event.position)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			hovered = _cell_under(event.position)
			if hovered != NOWHERE:
				cell_clicked.emit(hovered)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			cancelled.emit()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("171b20"))
	if sim == null:
		return
	for y in GameData.MAP_HEIGHT:
		for x in GameData.MAP_WIDTH:
			_draw_cell(Vector2i(x, y))
	_draw_border()
	if selected != NOWHERE:
		draw_rect(cell_rect(selected), Look.GOLD, false, 3.0)
	if hovered != NOWHERE:
		if placing != "":
			_draw_preview()
		else:
			draw_rect(cell_rect(hovered), Color(1, 1, 1, 0.5), false, 2.0)


func _draw_cell(cell: Vector2i) -> void:
	var rect := cell_rect(cell)
	Look.draw_terrain(self, rect, sim.terrain_at(cell), cell)
	if sim.buildings.has(cell):
		var building: Building = sim.buildings[cell]
		Look.draw_building(self, rect.grow(-rect.size.x * 0.04), building.type)
		_draw_workers(building, rect)
	elif placing != "" and sim.spot_problem(placing, cell) == "":
		draw_rect(rect.grow(-3), Color(1, 1, 1, 0.16))
	if not sim.in_border(cell):
		draw_rect(rect, Color(0.07, 0.09, 0.11, 0.55))


## A dot for each job along the bottom: filled, empty, or red when closed.
func _draw_workers(building: Building, rect: Rect2) -> void:
	var needed := sim.workers_needed(building.type)
	var radius := rect.size.x * 0.055
	for i in needed:
		var centre := rect.position + Vector2(rect.size.x * 0.12 + i * radius * 2.7, rect.size.y * 0.91)
		draw_circle(centre, radius + 1.5, Color("1b1e22"))
		var colour := Look.INK if i < building.workers else Color("555a60")
		if building.paused:
			colour = Look.BAD
		draw_circle(centre, radius, colour)
	if building.workers < needed:
		draw_rect(rect, Color(0.07, 0.09, 0.11, 0.35))


## A line wherever land you own meets land you don't.
func _draw_border() -> void:
	for y in GameData.MAP_HEIGHT:
		for x in GameData.MAP_WIDTH:
			var cell := Vector2i(x, y)
			for step: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
				var other := cell + step
				if Simulation.in_map(other) and sim.in_border(cell) != sim.in_border(other):
					var rect := cell_rect(other)
					var end := rect.position + (Vector2(0, rect.size.y) if step.x == 1 else Vector2(rect.size.x, 0))
					draw_line(rect.position, end, Look.GOLD, 2.0)


func _draw_preview() -> void:
	var rect := cell_rect(hovered)
	var problem := sim.placement_problem(placing, hovered)
	Look.draw_building(self, rect.grow(-rect.size.x * 0.04), placing)
	draw_rect(rect, Look.GOOD if problem == "" else Look.BAD, false, 3.0)
	var text := problem if not sim.buildings.has(hovered) else ""
	if problem == "":
		text = describe_output(sim, placing, hovered)
	if text == "":
		return
	var font := get_theme_default_font()
	var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
	var place := Vector2(rect.get_center().x - text_size.x / 2.0, rect.position.y - 12.0)
	if place.y < 24.0:
		place.y = rect.end.y + 24.0
	place.x = clampf(place.x, 8.0, size.x - text_size.x - 8.0)
	draw_rect(Rect2(place + Vector2(-7, -18), text_size + Vector2(14, 6)), Color(0.08, 0.1, 0.12, 0.92))
	draw_string(font, place, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Look.GOOD if problem == "" else Look.BAD)


## Everything a building gives at this spot when fully staffed.
static func describe_output(simulation: Simulation, type: String, cell: Vector2i) -> String:
	var parts: Array[String] = []
	var output := simulation.output_at(type, cell)
	if not output.is_empty():
		parts.append(Look.output_text(output) + " a minute")
	var data: Dictionary = GameData.BUILDINGS[type]
	var room: int = data.get("room", 0) + (int(simulation.effect("house_room")) if type == "house" else 0)
	if room > 0:
		parts.append("room for %d" % room)
	var stored: float = data.get("storage", 0) + (simulation.effect("house_storage") if type == "house" else 0.0)
	if stored > 0.0:
		parts.append("stores %d" % stored)
	if simulation.defence_at(type, cell) > 0.0:
		parts.append("%d defence" % simulation.defence_at(type, cell))
	if simulation.care_of(type) > 0.0:
		parts.append("%d care" % simulation.care_of(type))
	return ", ".join(parts)
