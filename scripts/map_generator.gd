class_name MapGenerator
extends RefCounted
## Makes a random map: a river, forests, hills and patches of fertile soil.
## It tries again until there is forest and hills close to the town, so no start is hopeless.

const T := GameData.Terrain


static func generate(rng: RandomNumberGenerator) -> Array[int]:
	var map := _attempt(rng)
	while not (_has_spot_beside(map, T.FOREST, 3) and _has_spot_beside(map, T.HILL, 3)):
		map = _attempt(rng)
	return map


## Is there a buildable tile near town with at least this much terrain around it?
static func _has_spot_beside(map: Array[int], terrain: int, wanted: int) -> bool:
	for index in map.size():
		var cell := Vector2i(index % GameData.MAP_WIDTH, index / GameData.MAP_WIDTH)
		if map[index] not in GameData.LAND:
			continue
		if Vector2(cell - GameData.TOWN_CELL).length() > GameData.AGES[0].border:
			continue
		var found := 0
		for other in Simulation.neighbours(cell):
			if map[other.y * GameData.MAP_WIDTH + other.x] == terrain:
				found += 1
		if found >= wanted:
			return true
	return false


static func _attempt(rng: RandomNumberGenerator) -> Array[int]:
	var map: Array[int] = []
	map.resize(GameData.MAP_WIDTH * GameData.MAP_HEIGHT)
	map.fill(T.GRASS)

	# A river wanders from top to bottom, on one side of the town.
	var river_left := rng.randf() < 0.5
	var x := 4 if river_left else 12
	for y in GameData.MAP_HEIGHT:
		_paint(map, Vector2i(x, y), T.WATER)
		var next := clampi(x + rng.randi_range(-1, 1), 3 if river_left else 11, 5 if river_left else 13)
		if next != x:
			_paint(map, Vector2i(next, y), T.WATER)
		x = next

	# One forest and one set of hills near town, above and below in random order.
	var near := [Vector2i(rng.randi_range(6, 7), 2), Vector2i(rng.randi_range(9, 10), 8)]
	if rng.randf() < 0.5:
		near.reverse()
	_blob(map, rng, near[0], T.FOREST, 6)
	_blob(map, rng, near[1], T.HILL, 5)

	# More of everything further out, as a reason to want more land.
	for i in 3:
		_blob(map, rng, _random_cell(rng), T.FOREST, 6)
	for i in 2:
		_blob(map, rng, _random_cell(rng), T.HILL, 4)
	_blob(map, rng, GameData.TOWN_CELL + Vector2i(-2 if river_left else 2, 0), T.FERTILE, 5)
	for i in 4:
		_blob(map, rng, _random_cell(rng), T.FERTILE, 5)

	map[GameData.TOWN_CELL.y * GameData.MAP_WIDTH + GameData.TOWN_CELL.x] = T.GRASS
	return map


static func _random_cell(rng: RandomNumberGenerator) -> Vector2i:
	return Vector2i(rng.randi_range(0, GameData.MAP_WIDTH - 1), rng.randi_range(0, GameData.MAP_HEIGHT - 1))


## Grow a patch of about `size` tiles, starting from one tile.
static func _blob(map: Array[int], rng: RandomNumberGenerator, start: Vector2i, terrain: int, size: int) -> void:
	var cells: Array[Vector2i] = [start]
	_paint(map, start, terrain)
	for i in size * 4:
		if cells.size() >= size:
			return
		var from := cells[rng.randi_range(0, cells.size() - 1)]
		var steps := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
		var next: Vector2i = from + steps[rng.randi_range(0, 3)]
		if next not in cells and _paint(map, next, terrain):
			cells.append(next)


## Only paints over grass, and keeps the tiles touching the town clear of
## anything you can't build on. Returns true if the tile was painted.
static func _paint(map: Array[int], cell: Vector2i, terrain: int) -> bool:
	if not Simulation.in_map(cell):
		return false
	var index := cell.y * GameData.MAP_WIDTH + cell.x
	if map[index] != T.GRASS:
		return false
	var offset := (cell - GameData.TOWN_CELL).abs()
	if terrain != T.FERTILE and maxi(offset.x, offset.y) <= 1:
		return false
	map[index] = terrain
	return true
