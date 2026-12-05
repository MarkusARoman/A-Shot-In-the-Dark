extends Node2D

# Title screen, click or press any key to start.


const FIRST_LEVEL: String = "res://levels/level_1.tscn"

var _started: bool = false


func _unhandled_input(event: InputEvent) -> void:
	if _started:
		return
	
	var pressed: bool = (event is InputEventMouseButton or event is InputEventKey) and event.is_pressed()
	
	if not pressed:
		return
	
	_started = true
	Music.start() # first click, the browser lets us play sound now
	
	var tween := create_tween()
	tween.tween_property(self, "modulate", Color.BLACK, 0.5)
	await tween.finished
	
	get_tree().change_scene_to_file(FIRST_LEVEL)
