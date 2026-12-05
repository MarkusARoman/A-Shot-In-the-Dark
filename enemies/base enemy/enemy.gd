class_name Enemy
extends Area2D

# emits once the player has been in sight for too long
signal spotted

# emits when health runs out
signal died


# for soul sight
const GROUP: StringName = &"enemies"

const FLASH_COLOR := Color(1.0, 0.3, 0.3)
const FLASH_IN := 0.2
const FLASH_OUT := 0.12
const DEATH_TIME := 0.3

# sight cone look
const CONE_COLOR := Color(1.0, 0.15, 0.1, 0.18)
const CONE_ALERT_COLOR := Color(1.0, 0.1, 0.05, 0.55)
const CONE_RAYS: int = 32


@export var MAX_HEALTH: int = 1

@export_group("Sight")
# which way it looks, on the ground (0 = screen right, 90 = screen down)
@export_range(-180.0, 180.0) var facing_degrees: float = 90.0
@export_range(10.0, 360.0) var fov_degrees: float = 70.0
# how far it sees, in ground px
@export var sight_range: float = 220.0
# seconds the player can be in view before getting caught
@export var spot_time: float = 0.3

@onready var _sprite: Sprite2D = $Sprite2D

var health: int
var is_flashing: bool = false

var _flash_anim: Tween
var _player: Node2D
var _cone: Node2D
var _cone_points := PackedVector2Array()
var _alert: float = 0.0 # 0..1, how close to being spotted


func _ready() -> void:
	health = MAX_HEALTH
	
	# for soul sight
	add_to_group(GROUP)
	
	# face where it looks
	_sprite.flip_h = absf(facing_degrees) > 90.0
	
	# sight cone lies on the ground under the enemy
	_cone = Node2D.new()
	_cone.add_to_group(Vision.GROUND_GROUP)
	_cone.draw.connect(_draw_cone)
	add_child(_cone)
	move_child(_cone, 0)

func damage(amount: int) -> void:
	health -= amount
	
	_damage_flash()
	
	if health <= 0:
		die()

func _damage_flash() -> void:
	if is_flashing:
		return
	
	is_flashing = true
	
	_sprite.modulate = Color.WHITE
	
	_flash_anim = create_tween()
	_flash_anim.tween_property(_sprite, "modulate", FLASH_COLOR, FLASH_IN)
	_flash_anim.tween_property(_sprite, "modulate", Color.WHITE, FLASH_OUT)
	
	_flash_anim.finished.connect(func():
		is_flashing = false
	)

func die() -> void:
	# out of the group straight away so the level can count what's left
	remove_from_group(GROUP)
	set_physics_process(false)
	set_deferred("monitorable", false)
	died.emit()
	
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, DEATH_TIME)
	tween.tween_callback(queue_free)


# --- SIGHT ---

func _physics_process(delta: float) -> void:
	# cone needs the walls' physics, which isn't there yet in _ready
	if _cone_points.is_empty():
		_player = get_tree().get_first_node_in_group(Player.GROUP) as Node2D
		_build_cone()
	
	if _player and sees(_player.global_position):
		_alert += delta / spot_time
	else:
		_alert = maxf(_alert - delta / spot_time, 0.0)
	
	_cone.queue_redraw()
	
	if _alert >= 1.0:
		set_physics_process(false)
		spotted.emit()

# can it see this spot on the ground
func sees(point: Vector2) -> bool:
	var to_point: Vector2 = point - global_position
	
	if Iso.ground_length(to_point) > sight_range:
		return false
	
	var facing: float = deg_to_rad(facing_degrees)
	
	if absf(angle_difference(facing, Iso.ground_angle(to_point))) > deg_to_rad(fov_degrees) * 0.5:
		return false
	
	# walls block sight, thickets don't (same as light)
	var query := PhysicsRayQueryParameters2D.create(global_position, point, Bow.WALL_MASK)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()

# fan of points on the ground, cut short by walls
func _build_cone() -> void:
	var space := get_world_2d().direct_space_state
	var facing: float = deg_to_rad(facing_degrees)
	var fov: float = deg_to_rad(fov_degrees)
	
	_cone_points = PackedVector2Array([Vector2.ZERO])
	
	for i in CONE_RAYS + 1:
		var angle: float = facing - fov * 0.5 + fov * i / CONE_RAYS
		var end: Vector2 = global_position + Iso.to_screen(Vector2.from_angle(angle)) * sight_range
		
		var query := PhysicsRayQueryParameters2D.create(global_position, end, Bow.WALL_MASK)
		var hit: Dictionary = space.intersect_ray(query)
		
		if not hit.is_empty():
			end = hit.position
		
		_cone_points.append(end - global_position)

func _draw_cone() -> void:
	if _cone_points.size() < 3:
		return
	
	_cone.draw_colored_polygon(_cone_points, CONE_COLOR.lerp(CONE_ALERT_COLOR, _alert))
