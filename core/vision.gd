class_name Vision
extends Node2D

# Raycast lighting, sits under the player.
# Every physics frame it casts rays all around the player and stores how far
# the first wall is for each angle. iso_light.gdshader reads that to light the
# floor, walls, enemies and anything lying on the ground. No light = pitch black.
# Thickets aren't on the wall layer so light (and arrows) go through them.


# VisManager hides this outside the normal vision mode
const GROUP: StringName = &"vision"

# flat things on the ground that get lit like the floor (shot path, enemy sight)
const GROUND_GROUP: StringName = &"lit_as_ground"

# walls stacked on walls (collision off) are drawn this much higher
const RAISED_LIFT: float = 32.0

const SHADER: Shader = preload("res://core/iso_light.gdshader")


@export_group("Shape")
@export_range(10.0, 360.0) var fov_degrees: float = 100.0
# cone reach, in ground px
@export var view_range: float = 480.0
# always lit circle around the player, in ground px
@export var ambient_range: float = 120.0
# rays around the player (one texel each)
@export_range(90, 720) var ray_count: int = 360

@export_group("Look")
# higher = light dies off faster towards the edge
@export_range(0.5, 4.0) var falloff: float = 1.7
# how gradually light fades out behind a wall, in ground px
@export var shadow_softness: float = 40.0
# sideways blur of shadow edges, in degrees
@export_range(0.0, 20.0) var shadow_spread_degrees: float = 5.0
# how far past a wall's first edge its top stays lit, in ground px
@export var wall_reveal: float = 45.0
# how fast newly seen ground fades in (shadows always close straight away)
@export var open_speed: float = 18.0
# light flicker, 0 = steady
@export_range(0.0, 0.3) var flicker: float = 0.03

var _player: Node2D
var _query := PhysicsRayQueryParameters2D.new()
var _time: float = 0.0

var _dists := PackedFloat32Array() # smoothed wall distance per ray
var _image: Image
var _texture: ImageTexture

var _floor_mat: ShaderMaterial
var _wall_mat: ShaderMaterial
var _raised_mat: ShaderMaterial
var _sprite_mat: ShaderMaterial


func _ready() -> void:
	add_to_group(GROUP)
	
	_player = get_parent() as Node2D
	_query.collision_mask = Bow.WALL_MASK
	
	# half float, filters smoothly on every GPU (webgl too)
	_image = Image.create(ray_count, 1, false, Image.FORMAT_RH)
	_texture = ImageTexture.create_from_image(_image)
	
	# start dark and open up
	_dists.resize(ray_count)
	_dists.fill(0.0)
	
	_floor_mat = _make_material(0, 0.0)
	_wall_mat = _make_material(1, wall_reveal)
	_raised_mat = _make_material(1, wall_reveal)
	_raised_mat.set_shader_parameter("lift", RAISED_LIFT)
	_sprite_mat = _make_material(2, 0.0)
	
	# enemies etc. join their groups in their own _ready, which runs after this
	_assign_materials.call_deferred()
	
	# lighting is only for the normal vision mode
	visibility_changed.connect(_on_visibility_changed)

func _make_material(light_mode: int, reveal: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("vis_tex", _texture)
	mat.set_shader_parameter("vis_count", float(ray_count))
	mat.set_shader_parameter("light_mode", light_mode)
	mat.set_shader_parameter("reveal", reveal)
	mat.set_shader_parameter("soft", shadow_softness)
	mat.set_shader_parameter("spread", deg_to_rad(shadow_spread_degrees))
	mat.set_shader_parameter("half_fov", deg_to_rad(fov_degrees) * 0.5)
	mat.set_shader_parameter("ambient_range", ambient_range)
	mat.set_shader_parameter("view_range", view_range)
	mat.set_shader_parameter("falloff", falloff)
	mat.set_shader_parameter("y_scale", Iso.Y_SCALE)
	return mat

func _assign_materials() -> void:
	var level: Node = _player.get_parent()
	
	for layer: TileMapLayer in level.find_children("*", "TileMapLayer", true, false):
		layer.material = _layer_material(layer)
	
	for enemy in get_tree().get_nodes_in_group(Enemy.GROUP):
		enemy.get_node("Sprite2D").material = _sprite_mat
	
	for node: CanvasItem in get_tree().get_nodes_in_group(GROUND_GROUP):
		node.material = _floor_mat

# floor has no collision, walls do, walls stacked on top have collision off
func _layer_material(layer: TileMapLayer) -> ShaderMaterial:
	if layer.tile_set.get_physics_layers_count() == 0:
		return _floor_mat
	
	if layer.collision_enabled:
		return _wall_mat
	
	return _raised_mat

func _on_visibility_changed() -> void:
	var on: bool = is_visible_in_tree()
	
	set_physics_process(on)
	_set_all("enabled", 1.0 if on else 0.0)

func _set_all(param: StringName, value: Variant) -> void:
	for mat in [_floor_mat, _wall_mat, _raised_mat, _sprite_mat]:
		mat.set_shader_parameter(param, value)


# --- PHYSICS PROCESS ---

func _physics_process(delta: float) -> void:
	_time += delta
	
	var origin: Vector2 = _player.global_position
	var aim: float = Iso.ground_angle(get_global_mouse_position() - origin)
	var half_fov: float = deg_to_rad(fov_degrees) * 0.5
	var open: float = 1.0 - exp(-open_speed * delta)
	var space := get_world_2d().direct_space_state
	
	_query.from = origin
	
	for i in ray_count:
		var angle: float = TAU * i / ray_count
		
		# same reach the shader uses, no point casting further than can be lit
		var off_axis: float = absf(angle_difference(aim, angle))
		var w: float = smoothstep(0.0, 1.0, (half_fov - off_axis) / (half_fov * 0.6))
		var cast_len: float = lerpf(ambient_range, view_range, w) + wall_reveal + shadow_softness
		
		_query.to = origin + Iso.to_screen(Vector2.from_angle(angle)) * cast_len
		var hit: Dictionary = space.intersect_ray(_query)
		
		# nothing hit counts as a wall at the end of the ray, so nothing past
		# what we actually checked can ever light up
		var wall_dist: float = cast_len
		
		if not hit.is_empty():
			wall_dist = Iso.ground_length(hit.position - origin)
		
		# shadows close straight away, newly seen ground fades in
		if wall_dist < _dists[i]:
			_dists[i] = wall_dist
		else:
			_dists[i] = lerpf(_dists[i], wall_dist, open)
		
		_image.set_pixel(i, 0, Color(_dists[i], 0.0, 0.0))
	
	_texture.update(_image)
	
	var flick: float = 1.0 - flicker * (0.5 + 0.5 * sin(_time * 9.0) * sin(_time * 5.3 + 1.3))
	
	_set_all("origin", origin)
	_set_all("aim", aim)
	_set_all("flick", flick)
