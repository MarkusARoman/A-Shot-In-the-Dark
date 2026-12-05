class_name Bow
extends Node2D

# emits when new arrow is fired
signal arrow_shot(arrow: Arrow)

# emits when hits bouncable surface
signal ricochet(pos: Vector2, ricochets_left: int)

# emits when shots finished
signal shot_end

# emits when an arrow is taken from the quiver
signal arrows_changed(arrows_left: int)


# Preload arrow scene
const ARROW_SCENE = preload("res://weapons/arrow/arrow.tscn")

# walls on collision layer 2, enemies on layer 4
const WALL_MASK: int = 2
const ENEMY_MASK: int = 8
const MAX_HITS_PER_STEP: int = 25 # arbitrary large number

# How far the arrow sits off the wall as to not re-collide
const WALL_OFFSET: float = 1.0

# arbitrary large max dist 
const MAX_RANGE: float = 1000.0


@export var max_ricochets := 3
@export var arrow_speed := 900.0

# arrows left in the quiver (the level sets this)
@export var arrows := 3

@onready var _shoot_sound: AudioStreamPlayer = $ShootSound

var _arrow: Arrow = null
var _path: ShotPath # defined in _ready

var _flying: bool = false
var _ricocheting: bool = false

var _ricochets_left: int = 0

var _prev_pos: Vector2 = Vector2.ZERO
var _rest_pos: Vector2 = Vector2.ZERO

var _hit_enemies: Array[Enemy] = []

func _ready() -> void:
	_path = ShotPath.new()
	add_child(_path)

# Check for right/left click when not handeled by other systems
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("shoot"):
		_shoot()
	elif event.is_action_pressed("cancel_shot"):
		_cancel()

func _shoot() -> void:
	if _flying:
		return
	
	_hit_enemies.clear() # no enemy has been hit yet
	
	var first_shot: bool = not _ricocheting
	
	# empty quiver, ricochets are still fine
	if first_shot and arrows <= 0:
		return
	
	var pos: Vector2 = _get_pos()
	var aim_dir: Vector2 = _get_aim_dir(pos)
	
	if aim_dir == Vector2.ZERO:
		return
	
	if first_shot:
		arrows -= 1
		arrows_changed.emit(arrows)
		
		_ricochets_left = max_ricochets
		_path.begin(pos)
	else:
		_ricochets_left -= 1
	
	var wall_hit: Dictionary = _get_wall_hit()
	var end: Vector2 = _get_preview_end(wall_hit)
	
	_ricocheting = false
	
	# Remove previous arrow
	if is_instance_valid(_arrow):
		_arrow.queue_free()
	
	# Create new arrow
	_arrow = ARROW_SCENE.instantiate() as Arrow
	get_tree().current_scene.add_child(_arrow)
	
	_arrow.finished.connect(
		_on_finish.bind(wall_hit, end), 
		CONNECT_ONE_SHOT
	)
	
	# Shoot arrow
	_flying = true
	_prev_pos = pos # damage ray starts here, not where the last arrow ended
	_arrow.shoot(pos, end, arrow_speed)
	_shoot_sound.play()
	
	# Notify other systems
	arrow_shot.emit(_arrow)

func _damage_enemies(start: Vector2, end: Vector2) -> void:
	var space := get_world_2d().direct_space_state
	
	var exclude: Array[RID] = []
	
	var query := PhysicsRayQueryParameters2D.create(
		start, end, ENEMY_MASK
	)
	
	query.collide_with_areas = true
	query.collide_with_bodies = false
	query.hit_from_inside = true
	
	# Check next -> if none, quit -> damage -> remove from list
	for _i in MAX_HITS_PER_STEP:
		var result: Dictionary = space.intersect_ray(query)
		
		if result.is_empty():
			return
		
		var enemy = result.collider as Enemy
		
		exclude.append(result.rid)
		query.exclude = exclude
		
		# Avoid double hitting
		if enemy and not _hit_enemies.has(enemy):
			_hit_enemies.append(enemy)
			enemy.damage(1)

func _cancel():
	if _flying:
		return
	
	# Stop ricocheting
	_ricocheting = false
	
	# Remove path
	_path.fade_out()
	
	# Remove arrow
	if is_instance_valid(_arrow):
		_arrow.queue_free()
		_arrow = null
	
	# Notify other systems
	shot_end.emit()

# --- ARROW HELPERS ---

func _get_pos() -> Vector2:
	if _ricocheting: # if at rest
		return _rest_pos
	else:
		return global_position

func _get_aim_dir(pos: Vector2) -> Vector2:
	# Find angle between pos and mouse
	return (get_global_mouse_position() - pos).normalized()


# --- RAYCASTING ---

# Get wall hit and hit position
func _get_wall_hit() -> Dictionary:
	var origin: Vector2 = _get_pos()
	var dir: Vector2 = _get_aim_dir(origin)

	if dir == Vector2.ZERO:
		return {}

	var end: Vector2 = origin + dir * MAX_RANGE

	var query := PhysicsRayQueryParameters2D.create(
		origin,
		end,
		WALL_MASK
	)

	var result := get_world_2d().direct_space_state.intersect_ray(query)

	if result.is_empty():
		return {}

	return {
		"obj": result.collider,
		"pos": result.position,
		"norm": result.normal
	}

# get the endpoint for the aim preview
func _get_preview_end(wall_hit: Dictionary) -> Vector2:
	if wall_hit.is_empty():
		return _get_pos() + _get_aim_dir(_get_pos()) * MAX_RANGE

	return wall_hit.pos


# --- PHYSICS PROCESS ---

func _physics_process(_delta: float) -> void:
	if _flying:
		# safe check
		if is_instance_valid(_arrow):
			_path.set_tip(_arrow.global_position)
			
			var curr_pos: Vector2 = _arrow.global_position
			
			_damage_enemies(_prev_pos, curr_pos)

			_prev_pos = curr_pos
		
		_path.clear_preview()
		return
	
	# nothing to aim with
	if arrows <= 0 and not _ricocheting:
		_path.clear_preview()
		return
	
	var pos: Vector2 = _get_pos()
	var wall_hit: Dictionary = _get_wall_hit()
	var preview_end: Vector2 = _get_preview_end(wall_hit)

	_path.set_preview(pos, preview_end)

func _on_finish(wall_hit: Dictionary, end: Vector2) -> void:
	_flying = false
	
	_path.commit(end)
	
	if _ricochets_left <= 0 or wall_hit.is_empty():
		_cancel()
		return
	
	_rest_pos = wall_hit.pos + wall_hit.norm * WALL_OFFSET
	
	_ricocheting = true
	ricochet.emit(_rest_pos, _ricochets_left)
