extends Node
## Звук: короткие эффекты, фоновая атмосфера и музыка (хомус и бубен-дюнгюр).
## Все звуки синтезированы и лежат в res://assets/audio/.

const DIR := "res://assets/audio/"
const POOL_SIZE := 12
const FADE_TIME := 1.6

## Громкость эффектов по именам (дБ), чтобы мелочи не перекрывали важное.
const VOLUME := {
	"step": -14.0, "ui_text": -12.0, "ui_click": -8.0, "jump": -9.0, "land": -8.0,
	"dash": -6.0, "slash": -4.0, "hit": -3.0, "hurt": -2.0, "pickup": -6.0,
	"drink": -5.0, "creature_growl": -8.0, "creature_die": -6.0, "boss_roar": 0.0,
	"claw": -3.0, "shock": -1.0, "door": -6.0, "checkpoint": -6.0, "transform": -2.0,
	"ending": 0.0,
}

var _cache := {}
var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _music: AudioStreamPlayer
var _music_name := ""
var _amb: AudioStreamPlayer
var _amb_name := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_music = AudioStreamPlayer.new()
	add_child(_music)
	_amb = AudioStreamPlayer.new()
	add_child(_amb)


func _stream(sound: String, looped := false) -> AudioStream:
	if _cache.has(sound):
		return _cache[sound]
	var path := DIR + sound + ".wav"
	if not ResourceLoader.exists(path):
		_cache[sound] = null
		return null
	var stream: AudioStream = load(path)
	if looped and stream is AudioStreamWAV:
		var wav := (stream as AudioStreamWAV).duplicate() as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(wav.get_length() * wav.mix_rate)
		stream = wav
	_cache[sound] = stream
	return stream


## Короткий эффект. pitch_jitter — небольшой разброс высоты, чтобы повторы не резали слух.
func play(sound: String, pitch_jitter := 0.08, volume_offset := 0.0) -> void:
	var stream := _stream(sound)
	if stream == null:
		return
	var p := _pool[_next]
	_next = (_next + 1) % POOL_SIZE
	p.stream = stream
	p.volume_db = float(VOLUME.get(sound, -6.0)) + volume_offset
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	p.play()


func music(sound: String, volume := -10.0) -> void:
	_crossfade(_music, sound, volume, true)


func ambience(sound: String, volume := -12.0) -> void:
	_crossfade(_amb, sound, volume, false)


func stop_music(fade := FADE_TIME) -> void:
	_music_name = ""
	_fade_out(_music, fade)


func stop_all(fade := FADE_TIME) -> void:
	stop_music(fade)
	_amb_name = ""
	_fade_out(_amb, fade)


func _fade_out(player: AudioStreamPlayer, fade: float) -> void:
	if not player.playing:
		return
	var tw := create_tween()
	tw.tween_property(player, "volume_db", -60.0, fade)
	tw.tween_callback(player.stop)


func _crossfade(player: AudioStreamPlayer, sound: String, volume: float, is_music: bool) -> void:
	var current := _music_name if is_music else _amb_name
	if current == sound and player.playing:
		return
	if is_music:
		_music_name = sound
	else:
		_amb_name = sound
	var stream := _stream(sound, true)
	if stream == null:
		return
	var tw := create_tween()
	if player.playing:
		tw.tween_property(player, "volume_db", -50.0, FADE_TIME * 0.5)
	tw.tween_callback(func():
		player.stream = stream
		player.volume_db = -50.0
		player.play())
	tw.tween_property(player, "volume_db", volume, FADE_TIME)
