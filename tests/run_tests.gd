extends SceneTree
## Checks the rules without opening a window. Run from the project folder:
##   godot --headless --import
##   godot --headless --script tests/run_tests.gd
## Or just one part, which is how to run parts side by side:
##   godot --headless --script tests/run_tests.gd -- rules
##   godot --headless --script tests/run_tests.gd -- careful 0 10   (first seed, runs)

const Bot := preload("res://tests/bot.gd")

var failures := 0


func _init() -> void:
	# Everything after "--" on the command line. With nothing, run it all.
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or args[0] == "rules":
		_test_cards()
		_test_maps()
		_test_building()
		_test_culture_and_traditions()
		_test_turning_points()
		_test_crisis()
		_test_starvation()
	if args.is_empty():
		for skill: String in Bot.SKILLS:
			_test_bot(skill, 0, 8)
	elif args[0] in Bot.SKILLS:
		_test_bot(args[0], int(args[1]), int(args[2]))
	print("All tests passed." if failures == 0 else "%d checks FAILED." % failures)
	quit(1 if failures > 0 else 0)


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("FAILED: ", what)


## A run where the opening culture pick is out of the way.
func new_run(random_seed := 1) -> Simulation:
	var sim := Simulation.new(random_seed)
	sim.culture = "curious"
	return sim


func first_spot(sim: Simulation, type: String) -> Vector2i:
	for y in GameData.MAP_HEIGHT:
		for x in GameData.MAP_WIDTH:
			if sim.placement_problem(type, Vector2i(x, y)) == "":
				return Vector2i(x, y)
	return Vector2i(-1, -1)


## Catches typing mistakes in game_data.gd, which would otherwise do nothing silently.
func _test_cards() -> void:
	var decks := [GameData.CULTURES, GameData.INVESTMENTS, GameData.TURNING_POINTS]
	for deck: Dictionary in decks:
		for key: String in deck:
			var card: Dictionary = deck[key]
			check(card.has("name") and card.has("text"), key + " has a name and text")
			for field in ["effects", "tradition"]:
				for effect_key: String in card.get(field, {}):
					check(GameData.EFFECT_KEYS.has(effect_key), "%s uses a known effect: %s" % [key, effect_key])
			for type: String in card.get("free", {}):
				check(GameData.BUILDINGS.has(type), key + " gives a real building")
			if card.get("unlocks", "") != "":
				check(GameData.BUILDINGS.has(card.unlocks), key + " unlocks a real building")
			for other: String in card.get("closes", []):
				check(GameData.TURNING_POINTS.has(other), key + " closes a real card")
	for age: Dictionary in GameData.AGES:
		for crisis: String in age.crises:
			check(GameData.CRISES.has(crisis), age.name + " has a real crisis")


func _test_maps() -> void:
	for i in 300:
		var sim := Simulation.new(i)
		sim.amounts.wood = 999.0
		var best := { "woodcutter": 0.0, "quarry": 0.0 }
		var land := 0
		for y in GameData.MAP_HEIGHT:
			for x in GameData.MAP_WIDTH:
				var cell := Vector2i(x, y)
				if sim.placement_problem("farm", cell) == "":
					land += 1
					best.woodcutter = maxf(best.woodcutter, sim.output_at("woodcutter", cell).wood)
					best.quarry = maxf(best.quarry, sim.output_at("quarry", cell).stone)
		check(best.woodcutter >= 10.0, "map %d has forest near town" % i)
		check(best.quarry >= 8.0, "map %d has hills near town" % i)
		check(land >= 15, "map %d has room to build (%d)" % [i, land])


func _test_building() -> void:
	var sim := new_run()
	var wood: float = sim.amounts.wood
	var spot := first_spot(sim, "farm")
	check(sim.place("farm", spot), "can place a farm")
	check(sim.amounts.wood == wood - 15, "a farm costs 15 wood")
	check(not sim.place("farm", spot), "can't build on top of a building")
	check(sim.cost_of("farm").wood == 18, "the second farm costs more")
	check(sim.placement_problem("dock", spot) == "Not unlocked yet", "docks start locked")
	var farm: Building = sim.buildings[spot]
	check(farm.workers == 2 and sim.idle_people == 4, "a farm takes 2 workers")
	sim.set_paused(farm, true)
	check(sim.idle_people == 6, "pausing frees the workers")
	sim.demolish(farm)
	check(sim.amounts.wood == wood - 15 + 7, "demolishing refunds half")
	sim.free_buildings["farm"] = 1
	var before: float = sim.amounts.wood
	sim.place("farm", spot)
	check(sim.amounts.wood == before, "a free farm costs nothing")
	sim.demolish(sim.buildings[spot])
	check(sim.amounts.wood == before, "a free farm refunds nothing")


func _test_culture_and_traditions() -> void:
	var sim := Simulation.new(3)
	sim.advance(GameData.CULTURE_PICK_AT + 1.0)
	check(sim.pick_kind == "culture" and sim.phase == Simulation.Phase.PICK, "culture is offered first")
	var frozen := sim.time
	sim.advance(50.0)
	check(sim.time == frozen, "time stops during a pick")
	sim.pick_options.assign(["agrarian"])
	sim.choose(0)
	check(is_equal_approx(sim.effect("farm_output"), 0.4), "culture works during its age")
	sim.time = sim.age_data().seconds
	sim.amounts.food = 999.0
	sim.investments_taken = 99
	sim.advance(1.0)
	sim.continue_after_report()
	check(is_equal_approx(sim.effect("farm_output"), 0.1), "only the tradition stays afterwards")


func _test_turning_points() -> void:
	var sim := new_run()
	sim._offer("turning_point", ["river"], 3)
	sim.choose(0)
	check(sim.age == 1, "a turning point starts the next age")
	check(sim.is_unlocked("dock"), "River Kingdom unlocks docks")
	var left := sim._available_turning_points()
	check("mountain" not in left and "river" not in left, "River Kingdom closes Mountain Hold")
	sim._offer("turning_point", ["skilled"], 3)
	sim.choose(0)
	check(sim.workers_needed("farm") == 1, "Few but Skilled lowers workers")


func _test_crisis() -> void:
	var sim := new_run()
	var need: float = GameData.CRISES.famine.needs.food[0]
	sim.time = sim.age_data().seconds
	sim.investments_taken = 99
	sim.amounts.food = need + 50
	sim.advance(0.25)
	check(sim.report.fully_ready, "enough food survives the winter")
	check(sim.amounts.food > 30 and sim.amounts.food < 60, "the winter uses up food")
	check(sim.stability > GameData.START_STABILITY, "being ready raises stability")
	sim = new_run()
	sim.time = sim.age_data().seconds
	sim.investments_taken = 99
	sim.amounts.food = 0.0
	sim.advance(0.25)
	check(sim.report.loss > 40.0 and sim.report.deaths > 0, "no food hurts")


func _test_starvation() -> void:
	var sim := new_run()
	sim.people = 40
	sim.amounts.food = 0.0
	sim.investments_taken = 99
	sim.advance(60.0)
	check(sim.people < 40, "people starve without food")
	check(sim.stability < GameData.START_STABILITY - 15, "hunger lowers stability")


func _test_bot(skill: String, first_seed: int, runs: int) -> void:
	var wins := 0
	for i in range(first_seed, first_seed + runs):
		var sim := Simulation.new(i)
		var bot := Bot.new(sim, skill, i)
		check(bot.play(), "%s run %d finishes" % [skill, i])
		wins += int(sim.won)
		print("%-8s run %-3d %s | %s" % [skill, i, "WON " if sim.won else "lost", "  ".join(bot.diary)])
	print("%s won %d of %d" % [skill, wins, runs])
	if skill == "idle":
		check(wins == 0, "doing nothing never wins")
