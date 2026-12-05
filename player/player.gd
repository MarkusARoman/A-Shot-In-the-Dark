class_name Player
extends CharacterBody2D

# for vision modes / enemies
const GROUP: StringName = &"player"

# rig faces screen left by default (bow in that hand)
const RIG_SCALE: float = 0.062


@export var speed: float = 125.0

@onready var _rig: Node2D = $Satyr
@onready var _anim: AnimationPlayer = $Satyr/AnimationPlayer
@onready var _bow: Bow = $Bow
@onready var _steps_grass: AudioStreamPlayer = $StepsGrass
@onready var _steps_dirt: AudioStreamPlayer = $StepsDirt
@onready var vis_manager: VisManager = $"../VisManager"

# floor tiles carry a "dirt" flag in the tileset, everything else sounds like grass
@onready var _floor: TileMapLayer = get_parent().get_node_or_null("Floor")

var _shooting: bool = false


func _ready() -> void:
	add_to_group(GROUP)
	
	_bow.arrow_shot.connect(_on_arrow_shot)
	_anim.animation_finished.connect(func(anim_name: StringName):
		if anim_name == &"shoot":
			_shooting = false
	)

func _physics_process(_delta: float) -> void:
	var direction: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	
	# squash after normalizing so every direction has the same ground speed
	direction.y *= 0.85
	
	if not vis_manager.is_normal_mode():
		direction = Vector2.ZERO
		
	
	velocity = direction * speed
	move_and_slide()
	
	var moving: bool = get_real_velocity().length() > 1.0
	
	_animate(moving)
	_footsteps(moving)

# stops everything when the round is over
func freeze() -> void:
	process_mode = Node.PROCESS_MODE_DISABLED
	_steps_grass.stop()
	_steps_dirt.stop()


# --- ANIMATION ---

func _animate(moving: bool) -> void:
	# look where you aim
	var look_x: float = get_global_mouse_position().x - global_position.x
	
	if absf(look_x) > 2.0:
		_rig.scale = Vector2(-RIG_SCALE if look_x > 0.0 else RIG_SCALE, RIG_SCALE)
	
	if _shooting:
		return
	
	var next: StringName = &"walk" if moving else &"idle"
	
	if _anim.current_animation != next:
		_anim.play(next)

func _on_arrow_shot(_arrow: Arrow) -> void:
	_shooting = true
	_anim.stop() # restart even if already shooting
	_anim.play(&"shoot")


# --- SOUND ---

func _footsteps(moving: bool) -> void:
	var dirt: bool = moving and _on_dirt()
	
	_set_steps(_steps_dirt, dirt)
	_set_steps(_steps_grass, moving and not dirt)

func _set_steps(steps: AudioStreamPlayer, on: bool) -> void:
	if on and not steps.playing:
		# long recordings, start somewhere random so it doesn't repeat
		steps.play(randf() * steps.stream.get_length())
	elif not on and steps.playing:
		steps.stop()

func _on_dirt() -> bool:
	if _floor == null:
		return false
	
	var cell: Vector2i = _floor.local_to_map(_floor.to_local(global_position))
	var tile: TileData = _floor.get_cell_tile_data(cell)
	
	return tile != null and tile.get_custom_data("dirt")
