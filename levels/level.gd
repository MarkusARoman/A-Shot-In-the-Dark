class_name Level
extends Node2D

# One puzzle level: arrows, win / lose and moving on to the next level.
# Put this on the root of a level scene (see level_base.tscn).
# Win: every enemy dead. Lose: an enemy spots you, or the quiver runs dry.


const MENU_SCENE: String = "res://main_menu/menu.tscn"

const FADE_TIME: float = 0.6
const WIN_DELAY: float = 1.0
const LOSE_DELAY: float = 0.8
const LOSE_COLOR := Color(0.45, 0.0, 0.0, 0.55)

# quiver hud
const ARROW_ICON: Texture2D = preload("res://weapons/arrow/arrow.png")
const ICON_SIZE := Vector2(28, 28)
const ICON_GAP: float = 6.0
const HUD_MARGIN := Vector2(24, 20)
const SPENT_COLOR := Color(1, 1, 1, 0.18)
const PIP_COLOR := Color(0.5, 1.0, 0.6, 0.9) # same green as the shot path


# arrows in the quiver for this level
@export var arrows: int = 3
# how many times one arrow can ricochet
@export var ricochets: int = 2
# scene to load once every enemy is dead (empty = back to the menu)
@export_file("*.tscn") var next_level: String = ""

@onready var _player: Player = $Player
@onready var _bow: Bow = $Player/Bow

var _over: bool = false
var _leaving: bool = false
var _ricochets_left: int = -1 # -1 = not ricocheting

var _hud: Control
var _fade: ColorRect


func _ready() -> void:
	Music.start()
	
	_bow.arrows = arrows
	_bow.max_ricochets = ricochets
	
	_build_hud()
	
	_bow.arrows_changed.connect(func(_left: int): _hud.queue_redraw())
	_bow.ricochet.connect(func(_pos: Vector2, left: int):
		_ricochets_left = left
		_hud.queue_redraw()
	)
	_bow.arrow_shot.connect(func(_arrow: Arrow):
		_ricochets_left = -1
		_hud.queue_redraw()
	)
	_bow.shot_end.connect(_on_shot_end)
	
	# enemies join the group in their own _ready, which runs before this one
	for enemy: Enemy in get_tree().get_nodes_in_group(Enemy.GROUP):
		enemy.spotted.connect(_lose)
		enemy.died.connect(_on_enemy_died)
	
	# fade in from black
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", 0.0, FADE_TIME)

func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	
	if key == null or not key.pressed or key.echo:
		return
	
	match key.keycode:
		KEY_R: # restart
			_go_to(scene_file_path)
		KEY_N: # skip
			_go_to(_next_scene())


# --- WIN / LOSE ---

func _on_enemy_died() -> void:
	if get_tree().get_nodes_in_group(Enemy.GROUP).is_empty():
		_win()

# out of arrows with enemies left = lost
func _on_shot_end() -> void:
	_ricochets_left = -1
	_hud.queue_redraw()
	
	if _bow.arrows <= 0 and not get_tree().get_nodes_in_group(Enemy.GROUP).is_empty():
		_lose()

func _win() -> void:
	if _over:
		return
	
	_over = true
	
	await get_tree().create_timer(WIN_DELAY).timeout
	_go_to(_next_scene())

func _lose() -> void:
	if _over:
		return
	
	_over = true
	_player.freeze()
	
	# flash red, then try again
	_fade.color = LOSE_COLOR
	
	await get_tree().create_timer(LOSE_DELAY).timeout
	_go_to(scene_file_path)

func _next_scene() -> String:
	return next_level if next_level != "" else MENU_SCENE

func _go_to(path: String) -> void:
	if _leaving:
		return
	
	_leaving = true
	_over = true
	
	var tween := create_tween()
	tween.tween_property(_fade, "color", Color.BLACK, FADE_TIME)
	await tween.finished
	
	get_tree().change_scene_to_file(path)


# --- HUD (no text, just the quiver) ---

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	
	_hud = Control.new()
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud.draw.connect(_draw_hud)
	layer.add_child(_hud)
	
	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_fade)

# one arrow per shot left (spent ones faded), dots under it for ricochets left
func _draw_hud() -> void:
	for i in arrows:
		var pos := HUD_MARGIN + Vector2((ICON_SIZE.x + ICON_GAP) * i, 0.0)
		var color := Color.WHITE if i < _bow.arrows else SPENT_COLOR
		_hud.draw_texture_rect(ARROW_ICON, Rect2(pos, ICON_SIZE), false, color)
	
	for i in maxi(_ricochets_left, 0):
		var center := HUD_MARGIN + Vector2(6.0 + 14.0 * i, ICON_SIZE.y + 14.0)
		_hud.draw_circle(center, 4.0, PIP_COLOR)
