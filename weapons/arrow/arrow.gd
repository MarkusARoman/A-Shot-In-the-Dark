class_name Arrow
extends Node2D

signal finished # for bow

# Private vars
var _start: Vector2
var _dir: 	Vector2

var _len:	float
var _speed: float
var _dist:  float

# screen px travelled per frame is scaled by this so the arrow moves at the same
# *ground* speed in every direction
var _speed_scale: float = 1.0

func _ready() -> void:
	top_level = true # don't move with the player
	_dist = 0.0

func shoot(start: Vector2, end: Vector2, speed: float):
	_start = start
	_speed = speed
	_dist = 0.0
	
	_len = start.distance_to(end)
	_dir = start.direction_to(end)
	
	# a vertical shot covers half as many screen px per ground unit as a sideways
	# one, so slow it down by the same ratio
	_speed_scale = 1.0
	
	if _len > 0.0:
		_speed_scale = _len / Iso.ground_length(end - start)
	
	global_position = start
	rotation = _dir.angle()
	
	_add_glow() # after the rotation is set
	
	set_physics_process(true) # runs until it stops itself

# glowing arrowhead: a soft additive blob that shines in the dark
func _add_glow() -> void:
	var glow := Sprite2D.new()
	glow.texture = Iso.glow_texture()
	glow.material = Iso.additive_material()
	glow.modulate = Color(1.0, 0.75, 0.4, 0.85)
	glow.scale = Vector2(0.45, 0.225) # flattened, it's a light on the ground
	glow.rotation = -rotation # undo the arrow's rotation so the squash stays put
	add_child(glow)

func _physics_process(delta: float) -> void:
	# just a standard count-up loop
	_dist = minf(_dist + _speed * _speed_scale * delta, _len)
	global_position = _start + _dir * _dist
	
	# when the arrow has traveled all of its intended distance, break loop
	if _dist >= _len:
		set_physics_process(false)
		finished.emit() # tell
