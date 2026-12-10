extends Node
## Sound effects. Plays res://assets/audio/<name>.ogg / .wav / .mp3.
## Missing files are skipped silently, so sounds can be added or replaced
## one at a time. Placeholders come from tools/gen_placeholder_audio.py.

const POOL_SIZE := 6

var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _cache: Dictionary = {}
var _ambient: AudioStreamPlayer


func _ready() -> void:
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_ambient = AudioStreamPlayer.new()
	_ambient.volume_db = -10.0
	_ambient.finished.connect(_on_ambient_finished)
	add_child(_ambient)


func play(sound: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var stream := _stream_for(sound)
	if stream == null:
		return
	var p := _players[_next]
	_next = (_next + 1) % POOL_SIZE
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.play()


## Loops a background sound. Calling again with the same name does nothing.
func play_ambient(sound: String) -> void:
	var stream := _stream_for(sound)
	if stream == null:
		return
	if _ambient.stream == stream and _ambient.playing:
		return
	_ambient.stream = stream
	_ambient.play()


func stop_ambient() -> void:
	_ambient.stop()


func _on_ambient_finished() -> void:
	_ambient.play()


func _stream_for(sound: String) -> AudioStream:
	if _cache.has(sound):
		return _cache[sound]
	var stream: AudioStream = null
	for ext in ["ogg", "wav", "mp3"]:
		var path := "res://assets/audio/%s.%s" % [sound, ext]
		if ResourceLoader.exists(path):
			stream = load(path) as AudioStream
			break
	_cache[sound] = stream
	return stream
