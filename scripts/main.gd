extends Control
## Connects the rules (Simulation) to the screen (everything in scripts/ui).
##
## Godot calls _ready() once when the game starts and _process() every frame.
## "Signals" are Godot's version of event listeners: x.connect(f) means
## "call f whenever x happens".

const SPEEDS: Array[float] = [0.0, 1.0, 2.0, 4.0]

var sim: Simulation
var speed_index := 1
var speed_before_pause := 1
var placing := ""
var help_open := true

@onready var top_bar: TopBar = $Layout/TopBar
@onready var map_view: MapView = $Layout/Middle/MapView
@onready var side_panel: SidePanel = $Layout/Middle/SidePanel
@onready var build_bar: BuildBar = $Layout/BuildBar
@onready var overlay: Overlay = $Overlay


func _ready() -> void:
	theme = Look.make_theme()
	top_bar.speed_chosen.connect(_set_speed)
	top_bar.help_pressed.connect(_open_help)
	map_view.cell_clicked.connect(_on_cell_clicked)
	map_view.cancelled.connect(_stop_placing)
	build_bar.building_chosen.connect(_choose_building)
	side_panel.pause_pressed.connect(func(b: Building) -> void: sim.set_paused(b, not b.paused))
	side_panel.staff_pressed.connect(func(b: Building) -> void: sim.staff_first(b))
	side_panel.demolish_pressed.connect(_demolish)
	overlay.card_chosen.connect(func(index: int) -> void: sim.choose(index))
	overlay.continue_pressed.connect(_on_continue)
	new_run()
	overlay.show_help("Start")


func new_run() -> void:
	sim = Simulation.new()
	sim.phase_changed.connect(_on_phase_changed)
	sim.map_changed.connect(func() -> void: build_bar.rebuild(sim))
	sim.logged.connect(side_panel.add_log)
	side_panel.clear_log()
	map_view.sim = sim
	map_view.selected = MapView.NOWHERE
	build_bar.rebuild(sim)
	_stop_placing()
	_set_speed(1)


func _process(delta: float) -> void:
	if not help_open:
		sim.advance(delta * SPEEDS[speed_index])
	top_bar.show_state(sim, speed_index)
	build_bar.show_state(sim, placing)
	side_panel.show_state(sim, map_view.selected if map_view.selected != MapView.NOWHERE else map_view.hovered)


func _on_phase_changed() -> void:
	match sim.phase:
		Simulation.Phase.PLAYING: overlay.close()
		Simulation.Phase.PICK: overlay.show_pick(sim)
		Simulation.Phase.REPORT: overlay.show_report(sim)
		Simulation.Phase.OVER: overlay.show_end(sim)


## The big button on the help, report and end screens.
func _on_continue() -> void:
	if help_open:
		help_open = false
		overlay.close()
	elif sim.phase == Simulation.Phase.REPORT:
		sim.continue_after_report()
	elif sim.phase == Simulation.Phase.OVER:
		overlay.close()
		new_run()


func _open_help() -> void:
	if sim.phase == Simulation.Phase.PLAYING:
		help_open = true
		overlay.show_help("Back to the game")


func _set_speed(index: int) -> void:
	speed_index = index
	if index > 0:
		speed_before_pause = index


func _demolish(building: Building) -> void:
	sim.demolish(building)
	map_view.selected = MapView.NOWHERE


func _choose_building(type: String) -> void:
	placing = "" if type == placing else type
	map_view.placing = placing
	map_view.selected = MapView.NOWHERE


func _stop_placing() -> void:
	placing = ""
	map_view.placing = ""
	map_view.selected = MapView.NOWHERE


func _on_cell_clicked(cell: Vector2i) -> void:
	if placing != "":
		sim.place(placing, cell)  # keep placing, so you can put down several
	else:
		map_view.selected = cell if sim.buildings.has(cell) and cell != map_view.selected else MapView.NOWHERE


func _unhandled_key_input(event: InputEvent) -> void:
	if overlay.visible or not event.is_pressed() or event.is_echo():
		return
	match event.keycode:
		KEY_SPACE: _set_speed(speed_before_pause if speed_index == 0 else 0)
		KEY_TAB: _set_speed(speed_index % 3 + 1)
		KEY_ESCAPE: _stop_placing()
		_:
			var number: int = event.keycode - KEY_1
			if number >= 0 and number < 9 and build_bar.type_at(number) != "":
				_choose_building(build_bar.type_at(number))
