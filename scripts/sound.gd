extends Node
## Mezcla ambientes, pasos textiles y efectos tridimensionales mediante reproductores reutilizables.

const FOLDER = "res://assets/audio/"
const Design = preload("res://scripts/sound_design.gd")
const EFFECTS = ["door", "rumble", "motor", "wet", "knot",
	"pull", "seam", "breath", "whisper", "rip", "bite", "key", "click", "drip"]
const LEVELS = {
	"step": -4.0, "run": -1.0, "stalk": -1.0, "motor": -3.0, "drip": -9.0,
	"rumble": -4.0, "breath": -5.0, "whisper": -7.0, "click": -7.0,
	"cell_fit": -3.0, "echo_press": -1.0, "echo_reel": -2.0, "echo_thread": -2.0,
}

var sounds = {}
var footsteps = {}
var spatial: Array[AudioStreamPlayer3D] = []
var centered: Array[AudioStreamPlayer] = []
var ambient: AudioStreamPlayer
var resonance: AudioStreamPlayer
var index = 0
var center_index = 0

## Carga las muestras y reserva los reproductores para evitar asignaciones durante la exploración.
func _ready() -> void:
	for kind in EFFECTS:
		sounds[kind] = load(FOLDER + kind + ".wav")
	for kind in Design.LAYERS:
		sounds[kind] = Design.detail(kind)
	ambient = AudioStreamPlayer.new()
	var loop: AudioStreamWAV = load(FOLDER + "room.wav")
	if loop != null:
		loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
		loop.loop_end = loop.data.size() / 2
	ambient.stream = loop
	ambient.volume_db = -11
	add_child(ambient)
	resonance = AudioStreamPlayer.new()
	resonance.stream = Design.echo_loop()
	resonance.volume_db = -22
	add_child(resonance)
	for slot in range(12):
		var voice = AudioStreamPlayer3D.new()
		voice.unit_size = 4.0
		voice.max_distance = 27.0
		voice.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		add_child(voice)
		spatial.append(voice)
	for slot in range(6):
		var voice = AudioStreamPlayer.new()
		add_child(voice)
		centered.append(voice)

## Arranca o detiene las capas de ambiente y adapta su volumen al apagón.
func room(active: bool, blackout: bool = false) -> void:
	if active:
		ambient.volume_db = -8.0 if blackout else -11.0
		if not ambient.playing:
			ambient.play()
		if not resonance.playing:
			resonance.play()
	else:
		ambient.stop()
		resonance.stop()

## Gradúa la capa de tensión solo al superar una diferencia audible.
func pressure(amount: float) -> void:
	var volume = lerpf(-24.0, -9.0, clampf(amount, 0.0, 1.0))
	if absf(resonance.volume_db - volume) > 0.25:
		resonance.volume_db = volume

## Detiene los efectos situados y centrados durante una transición.
