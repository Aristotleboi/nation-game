extends RefCounted
## A simple computer player, used to test the game and check its difficulty.
## skill "idle" does nothing, "random" builds anything anywhere, "careful"
## plays the way a person who reads the crisis panel would, and "slow" is the
## same but only builds something every 20 seconds.

const SKILLS: Array[String] = ["idle", "random", "slow", "careful"]
const Phase := Simulation.Phase

var sim: Simulation
var skill: String
var diary: Array[String] = []  ## one note per age: crisis, readiness, people, stability
var rng := RandomNumberGenerator.new()


func _init(simulation: Simulation, bot_skill: String, random_seed: int) -> void:
	sim = simulation
	skill = bot_skill
	rng.seed = random_seed


## Play until the run ends. Returns false if it got stuck.
func play() -> bool:
	for i in 20000:
		match sim.phase:
			Phase.OVER: return true
			Phase.REPORT:
				var ready := 0.0
				for check: Dictionary in sim.report.checks:
					ready += minf(1.0, check.have / check.need) / sim.report.checks.size()
				diary.append("%s %d%% p%d s%d" % [sim.crisis, ready * 100, sim.people, sim.stability])
				sim.continue_after_report()
			Phase.PICK: sim.choose(_pick())
			Phase.PLAYING:
				if skill == "random":
					_build_random()
				elif skill == "careful" or skill == "slow" and i % 10 == 0:
					_build_careful()
				sim.advance(2.0)
	return false


func _pick() -> int:
	return rng.randi_range(0, sim.pick_options.size() - 1)


func _build_random() -> void:
	if rng.randf() > 0.15:
		return
	var types := GameData.BUILDINGS.keys().filter(sim.is_unlocked)
	var cell := Vector2i(rng.randi_range(0, 15), rng.randi_range(0, 9))
	sim.place(types[rng.randi_range(0, types.size() - 1)], cell)


func _build_careful() -> void:
	var wanted := _want()
	if wanted == "" or not sim.can_afford(sim.cost_of(wanted)):
		return
	var best := Vector2i(-1, -1)
	var best_score := -1.0
	for y in GameData.MAP_HEIGHT:
		for x in GameData.MAP_WIDTH:
			var cell := Vector2i(x, y)
			if sim.spot_problem(wanted, cell) != "":
				continue
			var score := rng.randf() * 0.1
			for value: float in sim.output_at(wanted, cell).values():
				score += value
			if wanted not in ["farm", "dock"] and sim.terrain_at(cell) == GameData.Terrain.FERTILE:
				score -= 0.5
			if score > best_score:
				best_score = score
				best = cell
	if best.x >= 0:
		sim.place(wanted, best)


func _want() -> String:
	var jobs_open := 0
	for b in sim.staffing_order:
		jobs_open += sim.workers_needed(b.type) - b.workers
	var needs := {}
	for check in sim.crisis_checks():
		needs[check.what] = check.need - check.have
	if sim.rates.food < 3.0 + sim.age * 5.0:
		return "dock" if sim.is_unlocked("dock") and sim.count_of("dock") < 5 else "farm"
	if jobs_open > 1 or sim.people >= sim.housing() - 1 and sim.idle_people < 2:
		if sim.people >= sim.housing() - 1:
			return "tenement" if sim.is_unlocked("tenement") and sim.stability > 50 else "house"
		return ""
	if sim.count_of("woodcutter") < 1 + sim.age:
		return "woodcutter"
	if sim.count_of("quarry") + sim.count_of("mine") < 1 + sim.age:
		return "mine" if sim.is_unlocked("mine") else "quarry"
	if needs.get("defence", 0.0) > 0.0:
		return "barracks" if sim.is_unlocked("barracks") else "tower"
	if needs.get("care", 0.0) > 0.0 or sim.stability < 60.0:
		return "shrine"
	for resource in GameData.RESOURCES:
		if needs.has(resource) and sim.storage() < needs[resource] + sim.amounts[resource]:
			return "storehouse"
	for resource in GameData.RESOURCES:
		if needs.get(resource, 0.0) > 0.0 and sim.seconds_left() < 150.0:
			return ""
	return "house" if sim.rates.food > 10.0 else "farm"
