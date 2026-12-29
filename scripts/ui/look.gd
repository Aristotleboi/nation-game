class_name Look
extends RefCounted
## Colours, the shared theme, and the plain shapes that stand in for art.
## To use real pictures later, replace the draw_ functions with draw_texture_rect().

const INK := Color("f1ead9")
const DIM := Color("a9a797")
const PANEL := Color("23282f")
const PANEL_LIGHT := Color("323942")
const GOOD := Color("8fcf7a")
const BAD := Color("ef7d62")
const GOLD := Color("f0c45c")

const RESOURCE_COLOURS := {
	"food": Color("e8b84a"), "wood": Color("c08a56"), "stone": Color("b4bcc6"),
	"people": Color("f1ead9"), "stability": Color("8fcf7a"),
	"defence": Color("e58a76"), "care": Color("b79be8"),
}

const TERRAIN_COLOURS := {
	GameData.Terrain.GRASS: Color("6f9a57"),
	GameData.Terrain.FERTILE: Color("93a94c"),
	GameData.Terrain.FOREST: Color("4d7d4b"),
	GameData.Terrain.HILL: Color("8c8f80"),
	GameData.Terrain.WATER: Color("4a88b5"),
}

const WALL := Color("e6d2a8")
const ROOF := Color("b9573f")
const TIMBER := Color("7a5638")
const ROCK := Color("c3c8cd")


static func make_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 15
	theme.set_color("font_color", "Label", INK)
	theme.set_stylebox("panel", "PanelContainer", box(PANEL, 0, 12))
	theme.set_stylebox("normal", "Button", box(PANEL_LIGHT, 6, 8))
	theme.set_stylebox("hover", "Button", box(PANEL_LIGHT.lightened(0.12), 6, 8))
	theme.set_stylebox("pressed", "Button", box(Color("55687a"), 6, 8))
	theme.set_stylebox("disabled", "Button", box(Color("2a2f36"), 6, 8))
	theme.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	theme.set_color("font_color", "Button", INK)
	theme.set_color("font_disabled_color", "Button", Color("77766c"))
	return theme


static func box(colour: Color, radius: int, padding: int, border := Color.TRANSPARENT) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = colour
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(padding)
	if border.a > 0.0:
		style.set_border_width_all(2)
		style.border_color = border
	return style


static func label(text := "", size := 15, colour := INK, wrap := false) -> Label:
	var result := Label.new()
	result.text = text
	result.add_theme_font_size_override("font_size", size)
	result.add_theme_color_override("font_color", colour)
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap:
		result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return result


## "20 wood, 10 stone"
static func cost_text(cost: Dictionary) -> String:
	if cost.is_empty():
		return "Free"
	var parts: Array[String] = []
	for resource: String in cost:
		parts.append("%d %s" % [cost[resource], resource])
	return ", ".join(parts)


## "+20 food, +8 wood"
static func output_text(output: Dictionary) -> String:
	var parts: Array[String] = []
	for resource: String in output:
		parts.append("+%d %s" % [roundi(output[resource]), resource])
	return ", ".join(parts)


# --- Shapes ------------------------------------------------------------------
# "on" is whatever is being drawn on. Positions go from 0 to 1 across the tile.

static func _rect(on: CanvasItem, r: Rect2, x: float, y: float, w: float, h: float, c: Color) -> void:
	on.draw_rect(Rect2(r.position + Vector2(x, y) * r.size, Vector2(w, h) * r.size), c)


static func _poly(on: CanvasItem, r: Rect2, points: Array, c: Color) -> void:
	var moved := PackedVector2Array()
	for point: Vector2 in points:
		moved.append(r.position + point * r.size)
	on.draw_colored_polygon(moved, c)


static func _dot(on: CanvasItem, r: Rect2, x: float, y: float, radius: float, c: Color) -> void:
	on.draw_circle(r.position + Vector2(x, y) * r.size, radius * r.size.x, c, true, -1.0, true)


static func _hut(on: CanvasItem, r: Rect2, x: float, y: float, w: float, h: float, wall: Color, roof: Color) -> void:
	_rect(on, r, x + w * 0.1, y + h * 0.45, w * 0.8, h * 0.55, wall)
	_poly(on, r, [Vector2(x, y + h * 0.48), Vector2(x + w * 0.5, y), Vector2(x + w, y + h * 0.48)], roof)


static func draw_terrain(on: CanvasItem, r: Rect2, terrain: int, cell: Vector2i) -> void:
	var colour: Color = TERRAIN_COLOURS[terrain]
	if (cell.x + cell.y) % 2 == 0:
		colour = colour.lightened(0.035)
	on.draw_rect(r, colour)
	var wobble := float((cell.x * 7 + cell.y * 13) % 5) * 0.03
	match terrain:
		GameData.Terrain.FOREST:
			for spot: Vector2 in [Vector2(0.28, 0.12), Vector2(0.68, 0.2), Vector2(0.46, 0.46)]:
				var p := spot + Vector2(wobble - 0.06, wobble * 0.5)
				_rect(on, r, p.x - 0.03, p.y + 0.36, 0.06, 0.1, TIMBER)
				_poly(on, r, [p, p + Vector2(0.19, 0.38), p + Vector2(-0.19, 0.38)], Color("2f5a37"))
		GameData.Terrain.HILL:
			_poly(on, r, [Vector2(0.08, 0.82), Vector2(0.36 + wobble, 0.22), Vector2(0.66, 0.82)], Color("6d7068"))
			_poly(on, r, [Vector2(0.42, 0.82), Vector2(0.68, 0.4 - wobble), Vector2(0.94, 0.82)], Color("a5a89b"))
		GameData.Terrain.WATER:
			for y: float in [0.3, 0.65]:
				_rect(on, r, 0.18 + wobble, y, 0.3, 0.04, Color("7fb2d4"))
				_rect(on, r, 0.55 - wobble, y + 0.12, 0.25, 0.04, Color("7fb2d4"))
		GameData.Terrain.FERTILE:
			for p: Vector2 in [Vector2(0.25, 0.3), Vector2(0.7, 0.25), Vector2(0.45, 0.62), Vector2(0.8, 0.72)]:
				_rect(on, r, p.x, p.y, 0.035, 0.12, Color("5f7a2e"))
				_rect(on, r, p.x + 0.06, p.y + 0.03, 0.035, 0.09, Color("5f7a2e"))


static func draw_building(on: CanvasItem, r: Rect2, type: String) -> void:
	match type:
		"town":
			_hut(on, r, 0.06, 0.22, 0.88, 0.7, WALL, ROOF)
			_rect(on, r, 0.42, 0.66, 0.16, 0.26, TIMBER)
			_rect(on, r, 0.48, 0.02, 0.03, 0.24, TIMBER)
			_poly(on, r, [Vector2(0.51, 0.02), Vector2(0.74, 0.09), Vector2(0.51, 0.16)], GOLD)
		"house":
			_hut(on, r, 0.18, 0.2, 0.64, 0.64, WALL, ROOF)
			_rect(on, r, 0.44, 0.62, 0.13, 0.22, TIMBER)
		"farm":
			_rect(on, r, 0.08, 0.1, 0.84, 0.8, Color("8a6338"))
			for i in 4:
				_rect(on, r, 0.13, 0.17 + i * 0.19, 0.74, 0.09, Color("e3c14f"))
		"woodcutter":
			_hut(on, r, 0.08, 0.16, 0.5, 0.6, TIMBER.lightened(0.25), Color("54713f"))
			for p: Vector2 in [Vector2(0.6, 0.78), Vector2(0.8, 0.78), Vector2(0.7, 0.62)]:
				_dot(on, r, p.x, p.y, 0.1, TIMBER)
				_dot(on, r, p.x, p.y, 0.055, Color("dcb27e"))
		"quarry":
			_rect(on, r, 0.12, 0.54, 0.36, 0.3, ROCK)
			_rect(on, r, 0.52, 0.54, 0.36, 0.3, ROCK.darkened(0.15))
			_rect(on, r, 0.32, 0.22, 0.36, 0.3, ROCK.lightened(0.15))
		"storehouse":
			_poly(on, r, [Vector2(0.08, 0.42), Vector2(0.28, 0.16), Vector2(0.72, 0.16), Vector2(0.92, 0.42)], Color("8a5a35"))
			_rect(on, r, 0.12, 0.42, 0.76, 0.42, Color("c9995e"))
			_rect(on, r, 0.36, 0.52, 0.28, 0.32, TIMBER)
		"tower":
			_rect(on, r, 0.34, 0.24, 0.32, 0.64, ROCK.darkened(0.12))
			for i in 3:
				_rect(on, r, 0.27 + i * 0.18, 0.08, 0.1, 0.12, ROCK)
			_rect(on, r, 0.27, 0.18, 0.46, 0.12, ROCK)
			_rect(on, r, 0.46, 0.42, 0.08, 0.18, Color("3c4046"))
		"shrine":
			_poly(on, r, [Vector2(0.12, 0.36), Vector2(0.5, 0.1), Vector2(0.88, 0.36)], Color("b79be8"))
			for i in 4:
				_rect(on, r, 0.18 + i * 0.19, 0.38, 0.08, 0.36, Color("eee7f7"))
			_rect(on, r, 0.12, 0.76, 0.76, 0.1, Color("d5c9e8"))
		"dock":
			_rect(on, r, 0.1, 0.42, 0.8, 0.16, Color("a87a4d"))
			_rect(on, r, 0.2, 0.36, 0.07, 0.42, TIMBER)
			_rect(on, r, 0.7, 0.36, 0.07, 0.42, TIMBER)
			_poly(on, r, [Vector2(0.36, 0.12), Vector2(0.62, 0.38), Vector2(0.36, 0.38)], INK)
		"mine":
			_poly(on, r, [Vector2(0.05, 0.86), Vector2(0.5, 0.12), Vector2(0.95, 0.86)], Color("74776f"))
			_rect(on, r, 0.34, 0.5, 0.32, 0.36, TIMBER)
			_rect(on, r, 0.4, 0.57, 0.2, 0.29, Color("1f2226"))
		"lodge":
			_poly(on, r, [Vector2(0.3, 0.05), Vector2(0.5, 0.5), Vector2(0.1, 0.5)], Color("2f5a37"))
			_hut(on, r, 0.28, 0.24, 0.64, 0.64, Color("a87a4d"), Color("5d3f28"))
		"market":
			_rect(on, r, 0.16, 0.46, 0.68, 0.38, Color("c9995e"))
			for i in 5:
				_rect(on, r, 0.1 + i * 0.16, 0.22, 0.16, 0.24, ROOF if i % 2 == 0 else INK)
		"barracks":
			_rect(on, r, 0.1, 0.36, 0.8, 0.48, Color("a4483a"))
			for i in 4:
				_rect(on, r, 0.1 + i * 0.22, 0.24, 0.14, 0.14, Color("a4483a"))
			_poly(on, r, [Vector2(0.34, 0.46), Vector2(0.66, 0.46), Vector2(0.66, 0.62), Vector2(0.5, 0.78), Vector2(0.34, 0.62)], GOLD)
		"monument":
			_poly(on, r, [Vector2(0.4, 0.78), Vector2(0.43, 0.18), Vector2(0.5, 0.05), Vector2(0.57, 0.18), Vector2(0.6, 0.78)], INK)
			_rect(on, r, 0.2, 0.78, 0.6, 0.1, GOLD)
		"tenement":
			_rect(on, r, 0.12, 0.3, 0.36, 0.56, WALL.darkened(0.12))
			_rect(on, r, 0.48, 0.12, 0.4, 0.74, WALL)
			for i in 6:
				_rect(on, r, 0.56 + (i % 2) * 0.16, 0.2 + (i / 2) * 0.2, 0.08, 0.1, TIMBER)
		"mill":
			_poly(on, r, [Vector2(0.34, 0.88), Vector2(0.42, 0.36), Vector2(0.58, 0.36), Vector2(0.66, 0.88)], WALL)
			_poly(on, r, [Vector2(0.18, 0.06), Vector2(0.26, 0.04), Vector2(0.82, 0.66), Vector2(0.74, 0.7)], INK)
			_poly(on, r, [Vector2(0.82, 0.06), Vector2(0.74, 0.04), Vector2(0.18, 0.66), Vector2(0.26, 0.7)], INK)
		"wall":
			_rect(on, r, 0.02, 0.4, 0.96, 0.44, ROCK.darkened(0.1))
			for i in 4:
				_rect(on, r, 0.04 + i * 0.25, 0.26, 0.15, 0.16, ROCK.darkened(0.1))
			_rect(on, r, 0.02, 0.6, 0.96, 0.03, ROCK.darkened(0.35))
