extends Node
## Sound effects + background music.

const SOUNDS := ["pickup", "fish", "quack", "meow", "hit", "honk", "bark", "quest", "pounce", "gameover",
	"scratch", "hiss", "bite", "yelp", "ouch_m", "ouch_f", "siren", "poop"]

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for s in SOUNDS:
		_streams[s] = load("res://assets/sfx/%s.wav" % s)
	for i in 12:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	var m: AudioStreamWAV = load("res://assets/sfx/music.wav")
	m.loop_mode = AudioStreamWAV.LOOP_FORWARD
	m.loop_begin = 0
	m.loop_end = int(m.get_length() * m.mix_rate)
	_music.stream = m
	_music.volume_db = -9.0
	add_child(_music)


func play(sound: String, pitch_variation: float = 0.08, volume_db: float = 0.0) -> void:
	if not _streams.has(sound):
		return
	for p in _players:
		if not p.playing:
			p.stream = _streams[sound]
			p.pitch_scale = 1.0 + randf_range(-pitch_variation, pitch_variation)
			p.volume_db = volume_db
			p.play()
			return


func music(on: bool) -> void:
	if on and GameState.music_on:
		if not _music.playing:
			_music.play()
	else:
		_music.stop()
