extends Node
## Mezcla ambientes, pasos textiles y efectos tridimensionales mediante reproductores reutilizables.

const FOLDER = "res://assets/audio/"
const Design = preload("res://scripts/sound_design.gd")
const EFFECTS: Array[String] = ["door", "rumble", "motor", "wet", "knot",
	"pull", "seam", "breath", "whisper", "rip", "bite", "key", "click", "drip"]
const LEVELS: Dictionary[String, float] = {
	"step": -4.0, "run": -1.0, "stalk": -1.0, "motor": -3.0, "drip": -9.0,
	"rumble": -4.0, "breath": -5.0, "whisper": -7.0, "click": -7.0,
	"cell_fit": -3.0, "echo_press": -1.0, "echo_reel": -2.0, "echo_thread": -2.0,
}
const DEFAULT_EFFECT_LEVEL = -3.0
const ROOM_LEVEL = -11.0
const BLACKOUT_LEVEL = -8.0
const VOLUME_THRESHOLD = 0.25
const SPATIAL_VOICES = 12
const CENTERED_VOICES = 6

var ambient: AudioStreamPlayer
var _resonance: AudioStreamPlayer
var _sounds: Dictionary[String, AudioStream] = {}
var _footsteps: Dictionary[String, AudioStreamWAV] = {}
var _spatial: Array[AudioStreamPlayer3D] = []
var _centered: Array[AudioStreamPlayer] = []
var _spatial_index: int = 0
var _centered_index: int = 0
var _room_level: float = ROOM_LEVEL

## Carga las muestras y reserva los reproductores para evitar asignaciones durante la exploración.
func _ready() -> void:
	for kind in EFFECTS:
		_sounds[kind] = load(FOLDER + kind + ".wav") as AudioStream
	for kind: String in Design.LAYERS:
		_sounds[kind] = Design.detail(kind)
	ambient = _centered_player(_load_room_loop(), ROOM_LEVEL)
	_resonance = _centered_player(Design.echo_loop(), -22.0)
	for _slot in SPATIAL_VOICES:
		var voice := AudioStreamPlayer3D.new()
		voice.unit_size = 4.0
		voice.max_distance = 27.0
		voice.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		add_child(voice)
		_spatial.append(voice)
	for _slot in CENTERED_VOICES:
		_centered.append(_centered_player())

## El bucle de un WAV importado se mide en muestras, incluso con compresión.
func _load_room_loop() -> AudioStreamWAV:
	var loop := load(FOLDER + "room.wav") as AudioStreamWAV
	if loop != null:
		loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
		loop.loop_begin = 0
		loop.loop_end = roundi(loop.get_length() * loop.mix_rate)
	return loop

func _centered_player(stream: AudioStream = null, level: float = 0.0) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = level
	add_child(player)
	return player

## Arranca o detiene las capas de ambiente y adapta su volumen al apagón.
func room(active: bool, blackout: bool = false) -> void:
	if active:
		_room_level = BLACKOUT_LEVEL if blackout else ROOM_LEVEL
		ambient.volume_db = _room_level
	for layer: AudioStreamPlayer in [ambient, _resonance]:
		if not active:
			layer.stop()
		elif not layer.playing:
			layer.play()

## Retira parte del ambiente antes de un corte y lo devuelve de forma continua.
func anticipate_blackout(amount: float) -> void:
	var level := _room_level - 12.0 * clampf(amount, 0.0, 1.0)
	_set_volume_if_audible(ambient, level)

## Gradúa la capa de tensión solo al superar una diferencia audible.
func pressure(amount: float) -> void:
	var level := lerpf(-24.0, -9.0, clampf(amount, 0.0, 1.0))
	_set_volume_if_audible(_resonance, level)

func _set_volume_if_audible(player: AudioStreamPlayer, level: float) -> void:
	if absf(player.volume_db - level) > VOLUME_THRESHOLD:
		player.volume_db = level

## Detiene los efectos situados y centrados durante una transición.
func stop_effects() -> void:
	for voice in _spatial:
		voice.stop()
	for voice in _centered:
		voice.stop()

## Busca una muestra y aplica el nivel del efecto antes de reproducirla.
func play(kind: String, at: Variant = null, gain: float = 0.0) -> void:
	var stream: AudioStream = _sounds.get(kind)
	if stream == null:
		return
	var pitch := randf_range(0.9, 1.1) if kind == "drip" else 1.0
	_play_stream(kind, stream, at, gain, pitch)

## Elige una de dos pisadas por superficie y solo sintetiza la toma si falta.
func footstep(kind: String, surface: String, at: Variant = null, gain: float = 0.0) -> void:
	var take := randi_range(0, 1)
	var key := "%s:%s:%d" % [kind, surface, take]
	var sample: AudioStreamWAV = _footsteps.get(key)
	if sample == null:
		sample = Design.footfall(kind, surface, take)
		_footsteps[key] = sample
	_play_stream(kind, sample, at, gain, randf_range(0.93, 1.08))

## Reutiliza un reproductor centrado o tridimensional según la posición del sonido.
func _play_stream(kind: String, stream: AudioStream, at: Variant, gain: float, pitch: float) -> void:
	# Ambos reproductores comparten controles de audio, pero solo el 3D tiene posición.
	var voice: Node
	if at is Vector3:
		var source := _spatial[_spatial_index]
		_spatial_index = (_spatial_index + 1) % _spatial.size()
		source.global_position = at
		voice = source
	else:
		voice = _centered[_centered_index]
		_centered_index = (_centered_index + 1) % _centered.size()
	voice.stream = stream
	voice.volume_db = float(LEVELS.get(kind, DEFAULT_EFFECT_LEVEL)) + gain
	voice.pitch_scale = pitch
	voice.play()
