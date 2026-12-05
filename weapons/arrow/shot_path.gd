class_name ShotPath
extends Node2D

# draws the aim preview and the path the arrow took this volley


# VisManager hides the path outside the normal vision mode
const GROUP: StringName = &"shot_path"

const LINE_COLOR := Color(0.5, 1.0, 0.6, 0.9)
const PREVIEW_COLOR := Color(1.0, 1.0, 1.0, 0.3)
const FADE_TIME := 0.6

var _points := PackedVector2Array()
var _tip := Vector2.ZERO
var _has_tip := false

var _preview_from := Vector2.ZERO
var _preview_to := Vector2.ZERO
var _has_preview := false

var _fade: Tween


func _ready() -> void:
	top_level = true
	z_index = 3 # above the world, the vision shader still keeps it dark where unlit
	add_to_group(GROUP)
	add_to_group(Vision.GROUND_GROUP)

# starts a new volley at origin
func begin(origin: Vector2) -> void:
	_cancel_fade()
	_points = PackedVector2Array([origin])
	_has_tip = false
	queue_redraw()

# live position of the arrow while it flies
func set_tip(pos: Vector2) -> void:
	_tip = pos
	_has_tip = true
	queue_redraw()

# locks in the point where the arrow stopped
func commit(pos: Vector2) -> void:
	_points.append(pos)
	_has_tip = false
	queue_redraw()

func set_preview(from: Vector2, to: Vector2) -> void:
	_preview_from = from
	_preview_to = to
	_has_preview = true
	queue_redraw()

func clear_preview() -> void:
	if _has_preview:
		_has_preview = false
		queue_redraw()

func fade_out() -> void:
	_cancel_fade()
	_has_tip = false
	
	_fade = create_tween()
	_fade.tween_property(self, "modulate:a", 0.0, FADE_TIME)
	_fade.tween_callback(func():
		_points = PackedVector2Array()
		modulate.a = 1.0
		queue_redraw()
	)

func _cancel_fade() -> void:
	if _fade and _fade.is_valid():
		_fade.kill()
	
	modulate.a = 1.0


# --- DRAWING ---

# circles are squashed so they lie flat on the ground
func _draw_ground_circle(center: Vector2, radius: float, color: Color, filled: bool) -> void:
	draw_set_transform(center, 0.0, Vector2(1.0, Iso.Y_SCALE))
	
	if filled:
		draw_circle(Vector2.ZERO, radius, color)
	else:
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 20, color, 1.0, true)
	
	draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	if _has_preview:
		draw_dashed_line(_preview_from, _preview_to, PREVIEW_COLOR, 1.0, 4.0)
		_draw_ground_circle(_preview_to, 4.0, LINE_COLOR, false)
	
	if _points.size() >= 2:
		draw_polyline(_points, LINE_COLOR, 1.5, true)
	
	if _has_tip and not _points.is_empty():
		draw_line(_points[-1], _tip, LINE_COLOR, 1.5, true)
	
	for i in _points.size():
		_draw_ground_circle(_points[i], 2.0 if i == 0 else 3.5, LINE_COLOR, true)
