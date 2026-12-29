class_name Building
extends RefCounted
## One building that has been placed on the map.

var type: String          ## a key in GameData.BUILDINGS, such as "farm"
var cell: Vector2i        ## which tile it stands on
var workers := 0          ## how many people work here right now
var paused := false       ## the player closed it to free up its workers
var paid := {}            ## what it cost, so demolishing refunds the right amount


func _init(building_type: String, at: Vector2i) -> void:
	type = building_type
	cell = at


func data() -> Dictionary:
	return GameData.BUILDINGS[type]
