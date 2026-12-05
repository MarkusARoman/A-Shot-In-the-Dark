class_name Iso
extends RefCounted

# Shared helpers for the isometric projection.
# Tiles are 64x32, so a circle on the ground shows up as an ellipse half as
# tall as it is wide. All gameplay happens in screen space on the ground plane,
# these convert between screen px and distance walked on the ground.


# tile height / tile width
const Y_SCALE: float = 0.5


# length a screen vector covers on the ground
# (a 100px sideways step and a 50px vertical step are the same distance)
static func ground_length(screen_vec: Vector2) -> float:
	return Vector2(screen_vec.x, screen_vec.y / Y_SCALE).length()

# angle of a screen vector on the ground plane
static func ground_angle(screen_vec: Vector2) -> float:
	return atan2(screen_vec.y / Y_SCALE, screen_vec.x)

# ground direction -> screen vector
static func to_screen(ground_vec: Vector2) -> Vector2:
	return Vector2(ground_vec.x, ground_vec.y * Y_SCALE)


# --- GLOW ---

static var _glow: GradientTexture2D

# soft round white blob, used for the arrow glow
# tint it with modulate and draw it with additive_material()
static func glow_texture() -> GradientTexture2D:
	if _glow:
		return _glow
	
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	gradient.colors = PackedColorArray([
		Color(1, 1, 1, 1.0),
		Color(1, 1, 1, 0.3),
		Color(1, 1, 1, 0.0),
	])
	
	_glow = GradientTexture2D.new()
	_glow.gradient = gradient
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(1.0, 0.5)
	_glow.width = 128
	_glow.height = 128
	
	return _glow

static func additive_material() -> CanvasItemMaterial:
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return mat
