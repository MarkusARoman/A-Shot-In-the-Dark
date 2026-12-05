extends Camera2D

# follows the arrow while it flies, rests on the ricochet point, then back to the player


@export var follow_speed := 6.0
@export var max_focus_distance := 800.0

@onready var player: Node2D = get_parent() as Node2D
@onready var bow: Bow = player.get_node("Bow") as Bow

var arrow: Arrow = null
var rest_pos := Vector2.ZERO
var resting: bool = false


func _ready() -> void:
	# follow new arrow
	bow.arrow_shot.connect(func(new_arrow: Arrow):
		arrow = new_arrow
		resting = false
	)
	
	# focus on ricochet position
	bow.ricochet.connect(func(pos: Vector2, _ricochets_left: int):
		arrow = null
		rest_pos = pos
		resting = true
	)
	
	# return focus to player
	bow.shot_end.connect(func():
		arrow = null
		resting = false
	)

func _process(delta: float) -> void:
	var target := Vector2.ZERO
	
	if is_instance_valid(arrow):
		target = arrow.global_position - player.global_position
	elif resting:
		target = rest_pos - player.global_position
	
	target = target.limit_length(max_focus_distance)
	
	offset = offset.lerp(target, 1.0 - exp(-follow_speed * delta))
