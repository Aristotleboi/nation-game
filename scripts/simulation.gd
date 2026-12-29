class_name Simulation
extends RefCounted
## The rules of the game, with no graphics at all.
##
## The screen calls advance() every frame, reads the variables below to draw
## them, and calls place(), choose() and so on when the player does something.
## Because nothing here touches the screen, tests can play whole runs in seconds.

signal map_changed
signal phase_changed
signal logged(text: String)

## PLAYING is the only phase where time passes.
enum Phase { PLAYING, PICK, REPORT, OVER }

const STEP := 0.25  ## the game moves forward in steps of this many seconds

var rng := RandomNumberGenerator.new()
var phase := Phase.PLAYING
var won := false

var age := 0
var time := 0.0                     ## seconds into the current age
var crisis := ""                    ## key in GameData.CRISES
var investments_taken := 0          ## this age
var pick_kind := ""                 ## "culture", "investment" or "turning_point"
var pick_options: Array[String] = []
var report := {}                    ## how the last crisis went

var terrain: Array[int] = []
var buildings := {}                 ## Vector2i -> Building
var staffing_order: Array[Building] = []  ## the front of this list gets workers first

var amounts := {}
var rates := {}                     ## net change per minute, after eating and trade
var people := GameData.START_PEOPLE
var idle_people := 0
var stability := GameData.START_STABILITY
var peak_people := GameData.START_PEOPLE

var culture := ""
var taken := {}                     ## card key -> times taken, every kind of card
var history: Array[Dictionary] = [] ## every card taken, in order, for the end screen
var free_buildings := {}            ## building type -> free copies left

var _permanent := {}                ## effect key -> total from cards
var _pending_time := 0.0
var _growth_timer := 0.0
var _death_timer := 0.0
var _base_rates := {}
var _storage := 0.0
var _housing := 0
var _calm := 0.0                    ## stability per minute, before hunger
var _trade := 0.0
var _dirty := true                  ## true when production has to be worked out again


func _init(random_seed := -1) -> void:
	if random_seed >= 0:
		rng.seed = random_seed
	else:
		rng.randomize()
	for resource in GameData.RESOURCES:
		amounts[resource] = GameData.START_RESOURCES[resource]
		rates[resource] = 0.0
	terrain = MapGenerator.generate(rng)
	var town := Building.new("town", GameData.TOWN_CELL)
	buildings[town.cell] = town
	staffing_order.append(town)
	_start_age(0)


# --- Time --------------------------------------------------------------------

## Move the game forward. Does nothing while a card pick or report is open.
func advance(seconds: float) -> void:
	_pending_time += seconds
	while _pending_time >= STEP and phase == Phase.PLAYING:
		_pending_time -= STEP
		_step()
	if phase != Phase.PLAYING:
		_pending_time = 0.0


func _step() -> void:
	time += STEP
	refresh()
	for resource in GameData.RESOURCES:
		_change_amount(resource, rates[resource] * STEP / 60.0)
	_update_people()
	stability = minf(stability + stability_rate() * STEP / 60.0, GameData.MAX_STABILITY)
	if stability <= 0.0:
		_end_run(false)
		return
	if time >= age_data().seconds:
		_resolve_crisis()
	elif culture == "" and time >= GameData.CULTURE_PICK_AT:
		_offer("culture", GameData.CULTURES.keys(), 3)
	elif time >= next_investment_at():
		_offer("investment", _available_investments(), 3 + int(effect("choices")))


func _update_people() -> void:
	if is_hungry():
		_growth_timer = 0.0
		_death_timer += STEP
		if _death_timer >= GameData.HUNGER_SECONDS_PER_DEATH and people > 1:
			_death_timer = 0.0
			_set_people(people - 1)
			logged.emit("Someone starved.")
		return
	_death_timer = 0.0
	if people < housing():
		_growth_timer += STEP * maxf(0.1, 1.0 + effect("growth"))
		if _growth_timer >= GameData.SECONDS_PER_NEW_PERSON:
			_growth_timer = 0.0
			_set_people(people + 1)


func _set_people(count: int) -> void:
	people = maxi(1, count)
	peak_people = maxi(peak_people, people)
	_dirty = true


## Production never pushes you over your storage limit, but gifts can.
func _change_amount(resource: String, change: float) -> void:
	var now: float = amounts[resource]
	if change > 0.0:
		change = clampf(storage() - now, 0.0, change)
	amounts[resource] = maxf(0.0, now + change)


# --- Ages and crises ---------------------------------------------------------

func age_data() -> Dictionary:
	return GameData.AGES[age]


func crisis_data() -> Dictionary:
	return GameData.CRISES[crisis]


func seconds_left() -> float:
	return maxf(0.0, age_data().seconds - time)


## Investments are spread evenly over the age. INF means none are left.
func next_investment_at() -> float:
	var total: int = age_data().investments
	if investments_taken >= total:
		return INF
	return age_data().seconds * (investments_taken + 1) / (total + 1)


func _start_age(index: int) -> void:
	var last_crisis := crisis
	age = index
	time = 0.0
	culture = ""
	investments_taken = 0
	var choices: Array = age_data().crises.duplicate()
	if choices.size() > 1:
		choices.erase(last_crisis)
	crisis = choices[rng.randi_range(0, choices.size() - 1)]
	_dirty = true
	refresh()
	_set_phase(Phase.PLAYING)
	map_changed.emit()
	logged.emit("%s begins." % age_data().name)


## What the coming crisis asks for: a list of { what, have, need }.
func crisis_checks() -> Array[Dictionary]:
	var checks: Array[Dictionary] = []
	var needs: Dictionary = crisis_data().needs
	for what: String in needs:
		var have := 0.0
		match what:
			"defence": have = defence()
			"care": have = care()
			_: have = amounts[what]
		checks.append({ "what": what, "have": have, "need": roundf(needs[what][age] * GameData.CRISIS_STRENGTH) })
	return checks


## How ready you are, from 0 (not at all) to 1 (fully).
func readiness() -> float:
	var total := 0.0
	var checks := crisis_checks()
	for check in checks:
		total += clampf(check.have / check.need, 0.0, 1.0)
	return total / checks.size()


## Stability you would lose if the crisis struck right now.
func crisis_loss() -> float:
	return (1.0 - readiness()) * age_data().severity * maxf(0.2, 1.0 + effect("crisis_damage"))


func _resolve_crisis() -> void:
	var checks := crisis_checks()
	var ready_share := readiness()
	var loss := crisis_loss()
	var deaths := int((1.0 - ready_share) * GameData.CRISIS_DEATHS * people)
	for check in checks:
		if check.what in GameData.RESOURCES:
			amounts[check.what] = maxf(0.0, amounts[check.what] - check.need)
	var fully_ready := ready_share >= 0.999
	if fully_ready:
		stability = minf(GameData.MAX_STABILITY, stability + GameData.CRISIS_REWARD)
	else:
		stability = maxf(0.0, stability - loss)
		_set_people(people - deaths)
	var loot := int(defence() * effect("loot"))
	if stability > 0.0 and loot > 0:
		for resource in GameData.RESOURCES:
			amounts[resource] += loot
	report = {
		"crisis": crisis, "checks": checks, "fully_ready": fully_ready,
		"loss": loss, "deaths": deaths, "loot": loot, "survived": stability > 0.0,
	}
	refresh()
	_set_phase(Phase.REPORT)


## The player has read the crisis report.
func continue_after_report() -> void:
	if phase != Phase.REPORT:
		return
	if stability <= 0.0:
		_end_run(false)
	elif age == GameData.AGES.size() - 1:
		_end_run(true)
	else:
		if culture != "":
			_add_effects(GameData.CULTURES[culture].tradition)
			culture = ""
		_offer("turning_point", _available_turning_points(), 3)


func _end_run(victory: bool) -> void:
	won = victory
	_set_phase(Phase.OVER)


func _set_phase(new_phase: Phase) -> void:
	phase = new_phase
	phase_changed.emit()


# --- Cards -------------------------------------------------------------------

func _offer(kind: String, pool: Array, count: int) -> void:
	pick_options.clear()
	while pick_options.size() < count and not pool.is_empty():
		pick_options.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	pick_kind = kind
	_set_phase(Phase.PICK)


func _available_investments() -> Array:
	return GameData.INVESTMENTS.keys().filter(func(key: String) -> bool:
		return taken.get(key, 0) < GameData.INVESTMENTS[key].get("max", 1))


func _available_turning_points() -> Array:
	var closed := []
	for key: String in GameData.TURNING_POINTS:
		if taken.has(key):
			closed.append(key)
			closed.append_array(GameData.TURNING_POINTS[key].closes)
	return GameData.TURNING_POINTS.keys().filter(func(key: String) -> bool:
		return key not in closed)


## All cards of the kind currently on offer.
static func card_data(kind: String, key: String) -> Dictionary:
	match kind:
		"culture": return GameData.CULTURES[key]
		"investment": return GameData.INVESTMENTS[key]
		_: return GameData.TURNING_POINTS[key]


## A card's text with {food} and so on replaced by the real numbers.
func card_text(kind: String, key: String) -> String:
	var card := card_data(kind, key)
	return card.text.format(_gains(card))


func _gains(card: Dictionary) -> Dictionary:
	var gains: Dictionary = card.get("gain", {}).duplicate()
	for what: String in gains:
		if what in GameData.RESOURCES:
			gains[what] = roundi(gains[what] * (1.0 + GameData.GAIN_GROWTH_PER_AGE * age))
	return gains


## Take one of the cards on offer, by its position.
func choose(index: int) -> void:
	if phase != Phase.PICK or index < 0 or index >= pick_options.size():
		return
	var key := pick_options[index]
	var kind := pick_kind
	var card := card_data(kind, key)
	taken[key] = taken.get(key, 0) + 1
	history.append({ "kind": kind, "key": key, "age": age })
	logged.emit("Chose %s." % card.name)
	match kind:
		"culture":
			culture = key  # its effects are read straight from the card, see effect()
		"investment":
			investments_taken += 1
			_add_effects(card.get("effects", {}))
			_give(_gains(card))
			var free: Dictionary = card.get("free", {})
			for type: String in free:
				free_buildings[type] = free_buildings.get(type, 0) + free[type]
		"turning_point":
			_add_effects(card.effects)
	_dirty = true
	refresh()
	map_changed.emit()
	if kind == "turning_point":
		_start_age(age + 1)
	else:
		_set_phase(Phase.PLAYING)


func _add_effects(effects: Dictionary) -> void:
	for key: String in effects:
		_permanent[key] = _permanent.get(key, 0.0) + effects[key]
	_dirty = true


func _give(gains: Dictionary) -> void:
	for what: String in gains:
		match what:
			"stability": stability = minf(GameData.MAX_STABILITY, stability + gains[what])
			"people": _set_people(people + gains[what])
			_: amounts[what] += gains[what]


## The total of one effect from every card you hold. See GameData.EFFECT_KEYS.
func effect(key: String) -> float:
	var total: float = _permanent.get(key, 0.0)
	if culture != "":
		total += GameData.CULTURES[culture].effects.get(key, 0.0)
	return total


# --- Map ---------------------------------------------------------------------

static func in_map(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < GameData.MAP_WIDTH and cell.y < GameData.MAP_HEIGHT


func terrain_at(cell: Vector2i) -> int:
	return terrain[cell.y * GameData.MAP_WIDTH + cell.x]


func in_border(cell: Vector2i) -> bool:
	var reach: float = age_data().border + effect("border")
	return Vector2(cell - GameData.TOWN_CELL).length() <= reach


## The up to 8 tiles around a tile.
static func neighbours(cell: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for y in range(-1, 2):
		for x in range(-1, 2):
			var other := cell + Vector2i(x, y)
			if other != cell and in_map(other):
				result.append(other)
	return result


# --- Building ----------------------------------------------------------------

func is_unlocked(type: String) -> bool:
	if GameData.BUILDINGS[type].unlocked:
		return true
	for key: String in GameData.TURNING_POINTS:
		if GameData.TURNING_POINTS[key].unlocks == type and taken.has(key):
			return true
	return false


func count_of(type: String) -> int:
	var count := 0
	for building in staffing_order:
		if building.type == type:
			count += 1
	return count


func cost_of(type: String) -> Dictionary:
	if free_buildings.get(type, 0) > 0:
		return {}
	var factor := (1.0 + GameData.COST_GROWTH * count_of(type)) * maxf(0.3, 1.0 + effect("build_cost"))
	var cost := {}
	var base: Dictionary = GameData.BUILDINGS[type].cost
	for resource: String in base:
		cost[resource] = ceili(base[resource] * factor)
	return cost


func can_afford(cost: Dictionary) -> bool:
	for resource: String in cost:
		if amounts[resource] < cost[resource]:
			return false
	return true


## Why this building can't go here, or "" if it can.
func placement_problem(type: String, cell: Vector2i) -> String:
	var problem := spot_problem(type, cell)
	if problem == "" and not can_afford(cost_of(type)):
		return "Not enough resources"
	return problem


## The same, but only about the spot itself and not the price.
func spot_problem(type: String, cell: Vector2i) -> String:
	if not in_map(cell):
		return "Off the map"
	if not is_unlocked(type):
		return "Not unlocked yet"
	if not in_border(cell):
		return "Outside your land"
	if buildings.has(cell):
		return "Something is already here"
	var allowed: Array = GameData.BUILDINGS[type].on
	if terrain_at(cell) not in allowed:
		return "Can't build on %s" % GameData.TERRAIN_NAMES[terrain_at(cell)].to_lower()
	if type == "dock":
		var beside_land := neighbours(cell).any(func(c: Vector2i) -> bool:
			return terrain_at(c) != GameData.Terrain.WATER)
		if not beside_land:
			return "Must be beside land"
	return ""


func place(type: String, cell: Vector2i) -> bool:
	if phase != Phase.PLAYING or placement_problem(type, cell) != "":
		return false
	var building := Building.new(type, cell)
	building.paid = cost_of(type)
	for resource: String in building.paid:
		amounts[resource] -= building.paid[resource]
	if free_buildings.get(type, 0) > 0:
		free_buildings[type] -= 1
	buildings[cell] = building
	staffing_order.append(building)
	_buildings_changed()
	return true


func demolish(building: Building) -> void:
	if building.type == "town":
		return
	for resource: String in building.paid:
		amounts[resource] += floorf(building.paid[resource] * GameData.DEMOLISH_REFUND)
	buildings.erase(building.cell)
	staffing_order.erase(building)
	_buildings_changed()


func set_paused(building: Building, value: bool) -> void:
	building.paused = value
	_buildings_changed()


## Put a building at the front of the queue for workers.
func staff_first(building: Building) -> void:
	staffing_order.erase(building)
	staffing_order.push_front(building)
	building.paused = false
	_buildings_changed()


func _buildings_changed() -> void:
	_dirty = true
	refresh()
	map_changed.emit()


# --- Working things out ------------------------------------------------------

func workers_needed(type: String) -> int:
	var base: int = GameData.BUILDINGS[type].workers
	if base == 0:
		return 0
	return maxi(1, base - int(effect("fewer_workers")))


## 0 when nobody works here, 1 when every job is filled.
func staffed_share(building: Building) -> float:
	if building.paused:
		return 0.0
	var needed := workers_needed(building.type)
	return 1.0 if needed == 0 else float(building.workers) / needed


## What a building of this type makes here per minute when fully staffed.
## Used both for real buildings and for the preview before you place one.
func output_at(type: String, cell: Vector2i) -> Dictionary:
	var data: Dictionary = GameData.BUILDINGS[type]
	var output: Dictionary = data.get("makes", {}).duplicate()
	var around := neighbours(cell)
	if data.has("per_tile"):
		var rule: Dictionary = data.per_tile
		var tiles := 0
		for other in around:
			if terrain_at(other) == rule.terrain:
				tiles += 1
		output[rule.resource] = rule.each * mini(tiles, rule.max)
	if type == "house" and effect("house_food") > 0.0:
		output.food = effect("house_food")
	if output.is_empty():
		return output

	var bonus := 1.0 + effect("all_output")
	if type == "farm":
		bonus += effect("farm_output")
		if terrain_at(cell) == GameData.Terrain.FERTILE:
			bonus += GameData.FERTILE_BONUS
		if around.any(func(c: Vector2i) -> bool: return terrain_at(c) == GameData.Terrain.WATER):
			bonus += effect("farm_near_water")
	for other in around:
		if not buildings.has(other):
			continue
		var neighbour: Building = buildings[other]
		var share := staffed_share(neighbour)
		bonus += neighbour.data().get("boost_all", 0.0) * share
		if type == "farm":
			bonus += neighbour.data().get("boost_farm", 0.0) * share
			if neighbour.type == "farm":
				bonus += effect("farm_near_farm")
	for resource: String in output:
		output[resource] *= maxf(0.1, bonus + effect(resource + "_output"))
	return output


## Hand out workers and work out production again, if anything changed.
func refresh() -> void:
	if _dirty:
		_dirty = false
		idle_people = people
		for building in staffing_order:
			building.workers = 0
			if not building.paused:
				building.workers = mini(idle_people, workers_needed(building.type))
				idle_people -= building.workers
		for resource in GameData.RESOURCES:
			_base_rates[resource] = 0.0
		for building in staffing_order:
			var share := staffed_share(building)
			if share > 0.0:
				var output := output_at(building.type, building.cell)
				for resource: String in output:
					_base_rates[resource] += output[resource] * share
		_base_rates.food -= food_eaten()
		_add_up_totals()
	rates = _base_rates.duplicate()
	_apply_trade()


## Totals that are read many times a second, so they are only added up when
## something changes.
func _add_up_totals() -> void:
	_storage = effect("storage")
	_housing = 0
	_calm = effect("stability_per_min") - age_data().unrest
	_trade = 0.0
	for building in staffing_order:
		var data := building.data()
		var share := staffed_share(building)
		_storage += data.get("storage", 0)
		_housing += data.get("room", 0)
		_calm += data.get("stability", 0.0) * share
		_trade += data.get("trade", 0.0) * share
		if building.type == "house":
			_storage += effect("house_storage")
			_housing += int(effect("house_room"))


func _apply_trade() -> void:
	if _trade <= 0.0:
		return
	var most := GameData.RESOURCES[0]
	var least := GameData.RESOURCES[0]
	for resource in GameData.RESOURCES:
		if amounts[resource] > amounts[most]:
			most = resource
		if amounts[resource] < amounts[least]:
			least = resource
	if amounts[most] - amounts[least] > 10.0:
		rates[most] -= _trade
		rates[least] += _trade * 0.9


func food_eaten() -> float:
	return people * GameData.FOOD_PER_PERSON * age_data().appetite * maxf(0.3, 1.0 + effect("eat"))


func is_hungry() -> bool:
	return amounts.food <= 0.0 and rates.food < 0.0


func housing() -> int:
	return _housing


func storage() -> float:
	return _storage


func defence() -> float:
	var total := floorf(people / 5.0) * effect("militia")
	for building in staffing_order:
		total += defence_at(building.type, building.cell) * staffed_share(building)
	return total * maxf(0.1, 1.0 + effect("defence"))


## Defence from one building, before nationwide bonuses.
func defence_at(type: String, cell: Vector2i) -> float:
	var total: float = GameData.BUILDINGS[type].get("defence", 0.0)
	match type:
		"tower":
			total += effect("tower_defence")
		"quarry", "mine":
			total += effect("rock_defence")
		"wall":
			for other in neighbours(cell):
				if buildings.has(other) and buildings[other].type in ["wall", "tower"]:
					total += 3.0
	return total


func care() -> float:
	var total := 0.0
	for building in staffing_order:
		total += care_of(building.type) * staffed_share(building)
	return total


func care_of(type: String) -> float:
	var total: float = GameData.BUILDINGS[type].get("care", 0.0)
	return total + effect("shrine_care") if type == "shrine" else total


## Stability gained or lost per minute.
func stability_rate() -> float:
	return _calm - (GameData.HUNGER_STABILITY_LOSS if is_hungry() else 0.0)
