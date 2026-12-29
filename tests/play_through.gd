extends SceneTree
## Plays the real game window with fake mouse clicks and key presses, and saves
## pictures of each screen. It needs a display, so it is run by hand:
##   godot --script tests/play_through.gd -- some/folder

const Bot := preload("res://tests/bot.gd")

var main: Control
var folder := "user://"
var failures := 0


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		folder = args[0]
	_run()


func check(ok: bool, what: String) -> void:
	print("ok      " if ok else "FAILED  ", what)
	failures += int(not ok)


func frames(count := 3) -> void:
	for i in count:
		await process_frame


func photo(photo_name: String) -> void:
	await frames(4)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(photo_name + ".png"))


func click(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var move := InputEventMouseMotion.new()
	move.position = at
	root.push_input(move, true)
	await frames(1)
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.button_index = button
		event.pressed = down
		root.push_input(event, true)
		await frames(1)


func press(key: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = down
		root.push_input(event, true)
		await frames(1)


func centre_of(cell: Vector2i) -> Vector2:
	return main.map_view.global_position + main.map_view.cell_rect(cell).get_center()


func find_button(node: Node, text: String) -> Button:
	if node is Button and node.text == text and node.is_visible_in_tree():
		return node
	for child in node.get_children():
		var found := find_button(child, text)
		if found:
			return found
	return null


func best_spot(type: String) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_total := -1.0
	for y in GameData.MAP_HEIGHT:
		for x in GameData.MAP_WIDTH:
			var cell := Vector2i(x, y)
			if main.sim.spot_problem(type, cell) == "":
				var total := 0.0
				for value: float in main.sim.output_at(type, cell).values():
					total += value
				if total > best_total:
					best_total = total
					best = cell
	return best


func _run() -> void:
	seed(5)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await frames()
	await photo("1_start")
	check(main.sim.time == 0.0, "time waits for the start screen")
	await click(find_button(main, "Start").get_global_rect().get_center())
	check(not main.overlay.visible, "Start closes the start screen")

	# Build with a click on the bar, then with a number key.
	var farm_spot := best_spot("farm")
	await click(main.build_bar._buttons[1].get_global_rect().get_center())
	check(main.placing == "farm", "clicking Farm starts placing")
	await click(centre_of(farm_spot))
	check(main.sim.buildings.has(farm_spot), "clicking a tile builds a farm")
	await press(KEY_3)
	check(main.placing == "woodcutter", "key 3 picks the woodcutter")
	var wood_spot := best_spot("woodcutter")
	await click(centre_of(wood_spot))
	check(main.sim.buildings.has(wood_spot), "a woodcutter is built")
	await photo("2_placing")
	await click(centre_of(farm_spot), MOUSE_BUTTON_RIGHT)
	check(main.placing == "", "right click stops placing")

	# Manage a building.
	await click(centre_of(farm_spot))
	check(main.map_view.selected == farm_spot, "clicking a building selects it")
	await photo("3_selected")
	await click(find_button(main, "Close").get_global_rect().get_center())
	check(main.sim.buildings[farm_spot].paused, "Close frees its workers")
	await click(find_button(main, "Open").get_global_rect().get_center())
	check(not main.sim.buildings[farm_spot].paused, "Open brings them back")

	await click(centre_of(wood_spot))
	await click(find_button(main, "Demolish").get_global_rect().get_center())
	check(not main.sim.buildings.has(wood_spot), "Demolish removes a building")

	await press(KEY_SPACE)
	var frozen: float = main.sim.time
	await frames(20)
	check(main.sim.time == frozen, "Space pauses")
	await press(KEY_SPACE)
	await press(KEY_TAB)
	check(main.speed_index == 2, "Tab changes speed")

	# Let the bot do the building from here, but answer every screen by hand.
	var bot := Bot.new(main.sim, "careful", 5)
	var seen := {}
	var ages_shown := {}
	for i in 5000:
		var sim: Simulation = main.sim
		if sim.phase == Simulation.Phase.OVER:
			break
		if sim.phase == Simulation.Phase.PLAYING:
			sim.stability = maxf(sim.stability, 60.0)  # keep going so every screen is seen
			bot._build_careful()
			sim.advance(2.0)
			if sim.phase == Simulation.Phase.PLAYING and sim.time > sim.age_data().seconds * 0.9 and not ages_shown.has(sim.age):
				ages_shown[sim.age] = true
				await photo("map_age_%d" % (sim.age + 1))
			continue
		await frames(2)
		var kind := sim.pick_kind if sim.phase == Simulation.Phase.PICK else "report"
		if not seen.has(kind):
			seen[kind] = true
			await photo("4_" + kind)
		if kind == "culture" and main.overlay.guard_ms > 0:
			main.overlay.show_pick(sim)
			await press(KEY_1)
			check(sim.phase == Simulation.Phase.PICK, "a key pressed as cards appear is ignored")
			main.overlay.guard_ms = 0
		if kind == "report":
			await press(KEY_ENTER)
		elif i % 2 == 0:
			await press(KEY_1)
		else:
			var row: Node = main.overlay._column.get_child(3)
			await click(row.get_child(1).get_global_rect().get_center())
		check(sim.phase != Simulation.Phase.PICK or sim.pick_kind != kind, "answered " + kind)
	check(main.sim.phase == Simulation.Phase.OVER, "the run ends")
	await photo("5_end")
	var old: Simulation = main.sim
	await click(find_button(main, "Start a new run").get_global_rect().get_center())
	check(main.sim != old and main.sim.age == 0 and not main.overlay.visible, "a new run starts")
	await photo("6_new_run")
	print("%d failures" % failures)
	quit(1 if failures > 0 else 0)
