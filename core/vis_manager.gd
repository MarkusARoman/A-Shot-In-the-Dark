class_name VisManager
extends Node

# Vision modes:
# NORMAL     -> raycast lighting
# BIRDS_EYE  -> zoomed out, no lighting, no enemies
# SOUL_SIGHT -> no lighting, no map, enemies (and where they look) lit up


enum Mode {
	NORMAL,
	BIRDS_EYE,
	SOUL_SIGHT
}

const MAP_GROUP: StringName = &"map"


@export_group("Camera Zoom")
@export var normal_zoom := Vector2(1.5, 1.5)
@export var birds_eye_zoom := Vector2(0.8, 0.8)
@export var soul_sight_zoom := Vector2(1.0, 1.0)

@export var zoom_trans_time := 0.35
@export var zoom_trans := Tween.TRANS_SINE
@export var zoom_ease := Tween.EASE_OUT

var mode: Mode = Mode.NORMAL

var _tween: Tween


func _ready() -> void:
	# deferred so every enemy / camera in the level is in the tree first
	_apply_mode.call_deferred()

# Check for 1/2/3 when not handeled by other systems
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("vision_normal"):
		set_mode(Mode.NORMAL)
	elif event.is_action_pressed("vision_birds_eye"):
		set_mode(Mode.BIRDS_EYE)
	elif event.is_action_pressed("vision_soul_sight"):
		set_mode(Mode.SOUL_SIGHT)

func set_mode(new_mode: Mode) -> void:
	if new_mode == mode:
		return
	
	mode = new_mode
	_apply_mode()

func is_normal_mode() -> bool:
	return mode == Mode.NORMAL

func _apply_mode() -> void:
	var normal: bool = mode == Mode.NORMAL
	
	for node: CanvasItem in get_tree().get_nodes_in_group(MAP_GROUP):
		node.visible = mode != Mode.SOUL_SIGHT
	
	for node: CanvasItem in get_tree().get_nodes_in_group(Enemy.GROUP):
		node.visible = mode != Mode.BIRDS_EYE
	
	# lighting only in normal mode
	for node: CanvasItem in get_tree().get_nodes_in_group(Vision.GROUP):
		node.visible = normal
	
	# the shot path would spoil the map / enemy views
	for node: CanvasItem in get_tree().get_nodes_in_group(ShotPath.GROUP):
		node.visible = normal
	
	_update_zoom()


# --- ZOOM ---

func _get_mode_zoom() -> Vector2:
	match mode:
		Mode.BIRDS_EYE:
			return birds_eye_zoom
		Mode.SOUL_SIGHT:
			return soul_sight_zoom
	
	return normal_zoom

func _update_zoom() -> void:
	var cam: Camera2D = get_viewport().get_camera_2d()
	
	if cam == null:
		return
	
	# kill active tween
	if _tween and _tween.is_running():
		_tween.kill()
	
	_tween = create_tween()
	_tween.set_trans(zoom_trans)
	_tween.set_ease(zoom_ease)
	_tween.tween_property(cam, "zoom", _get_mode_zoom(), zoom_trans_time)
