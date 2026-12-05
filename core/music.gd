extends AudioStreamPlayer

# Background music. Autoloaded as "Music" so it keeps going between levels.
# Browsers only allow sound after a click / key press, so the menu starts it
# on the first click (levels call start() too, for running a level on its own).


const TRACK: AudioStream = preload("res://music/Bum bum bum.ogg")


func _ready() -> void:
	stream = TRACK
	volume_db = -6.0
	process_mode = Node.PROCESS_MODE_ALWAYS

func start() -> void:
	if not playing:
		play()
