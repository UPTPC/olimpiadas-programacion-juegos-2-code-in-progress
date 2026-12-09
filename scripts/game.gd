extends Node3D
## Coordina la partida, los controles, los estados de pantalla y el orden de actualización.

const Rules = preload("res://scripts/rules.gd")
const Hotel = preload("res://scripts/hotel.gd")
const Threat = preload("res://scripts/threat.gd")
const Hands = preload("res://scripts/hands.gd")
const Sound = preload("res://scripts/sound.gd")
const Interface = preload("res://scripts/ui.gd")
const Film = preload("res://scripts/capture_motion.gd")
const FilmEffects = preload("res://scripts/film_effects.gd")
const MemoryEcho = preload("res://scripts/memory_echo.gd")
const YarnHazard = preload("res://scripts/yarn_hazard.gd")
const PREFS = "user://deversoria_tristia.cfg"
const EYE = 1.58
const BATTERY_BOOST = 42.0

var hotel: Node3D
var threat: Node3D
var sound: Node
var ui: CanvasLayer
var camera: Camera3D
var hands: Node3D
var lamp: SpotLight3D
var capture_light: OmniLight3D
var fill_light: OmniLight3D
var film_effects: CanvasLayer
var film = Film.new()
var memory: Node3D
var yarn: Node3D
var screen = "menu"
var settings_from = "menu"
var run: Dictionary = {}
var journal: Dictionary = {}
var prefs: Dictionary = {
	"vol": 82, "sensitivity": 52, "captions": true, "reduced": false, "touch": false,
	"contrast": false, "hints": true, "pointer_free": false, "diagnostics": false,
	"quality": 0,
}
var location = Vector3.ZERO
var yaw = 0.0
var pitch = 0.0
var flashlight = false
var battery = 100.0
var reserve = 0
var elapsed = 0.0
var stress = 0.0
var step_meter = 0.0
var monster_step_at = 0.0
var drip_at = 0.0
var whisper_at = 0.0
var breath_at = 0.0
var blackout_at = 0.0
var warned = false
var grace_until = 0.0
var phase_fade = 0.0
var captures = 0
var reroutes = 0
var active_trial: Variant = null
var trial_feedback = ""
var hold_trial = false
var last_beat = -1
var trial_clock = 0.0
var message = ""
var message_until = 0.0
var sound_caption = ""
var caption_until = 0.0
var target: Dictionary = {}
var interaction_points: Array[Dictionary] = []
var hud_delay = 0.0
var touch_directions: Dictionary = {}
var capture_elapsed = 0.0
var capture_duration = Film.FULL_DURATION
var capture_stage = -1
var capture_yaw = 0.0
var capture_origin_yaw = 0.0
var bob_time = 0.0
var bob = 0.0
var echo_time = 0.0
var echo_hud_time = 0.0
var echo_origin = Transform3D.IDENTITY
var echo_view_position = Vector3.ZERO
var echo_view_rotation = Vector3.ZERO
var echo_pending_rebuild = false
var echo_return = "playing"
var echo_result = ""

## Instancia la escena de juego y presenta al estudio antes del menú.
func _ready() -> void:
	_load_settings()
	var world = WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color.BLACK
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color.BLACK
	world.environment.ambient_light_energy = 0.0
	add_child(world)
	hotel = Hotel.new()
	add_child(hotel)
	threat = Threat.new()
	add_child(threat)
	threat.hide()
	camera = Camera3D.new()
	camera.fov = 70.0
	camera.near = 0.04
	camera.far = 44.0
	add_child(camera)
	camera.make_current()
	lamp = SpotLight3D.new()
	lamp.light_color = Color("#f3e4c6")
	lamp.light_energy = 4.75
	lamp.spot_range = 20.5
	lamp.spot_angle = 37.0
	lamp.spot_angle_attenuation = 1.3
	lamp.spot_attenuation = 1.58
	lamp.shadow_enabled = true
	lamp.shadow_bias = 0.075
	camera.add_child(lamp)
	lamp.position = Vector3(0.035, -0.025, -0.09)
	lamp.hide()
	capture_light = _capture_light(Color("#f0c6a1"), Vector3(-0.52, 0.46, -0.58), 2.5)
	fill_light = _capture_light(Color("#c45156"), Vector3(0.46, -0.35, -1.24), 1.2)
	hands = Hands.new()
	camera.add_child(hands)
	sound = Sound.new()
	add_child(sound)
	film_effects = FilmEffects.new()
	add_child(film_effects)
	memory = MemoryEcho.new()
	add_child(memory)
	yarn = YarnHazard.new()
	add_child(yarn)
	ui = Interface.new()
	add_child(ui)
	ui.setup(self)
	_apply_display()
	_set_screen("intro")
	ui.play_studio_intro(_finish_intro)

## Abre el menú solo si la presentación todavía posee la pantalla.
func _finish_intro() -> void:
	if screen == "intro":
		show_menu()

## Crea una luz ligada a la cámara para iluminar el rostro y las manos durante la captura.
func _capture_light(color: Color, offset: Vector3, energy: float) -> OmniLight3D:
	var light = OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = 5.4
	light.omni_attenuation = 1.35
	camera.add_child(light)
	light.position = offset
	light.hide()
	return light

## Restaura las preferencias guardadas sin depender de una partida.
func _load_settings() -> void:
	var config = ConfigFile.new()
	if config.load(PREFS) == OK:
		for key in prefs:
			prefs[key] = config.get_value("ajustes", key, prefs[key])
	_apply_volume()

## Guarda una preferencia y aplica sus efectos inmediatamente.
func set_option(key: String, value: Variant) -> void:
	prefs[key] = value
	var config = ConfigFile.new()
	for option in prefs:
		config.set_value("ajustes", option, prefs[option])
	config.save(PREFS)
	_apply_volume()
	_apply_display()

## Convierte el volumen porcentual a decibelios del bus maestro.
func _apply_volume() -> void:
	var bus = AudioServer.get_bus_index("Master")
	var level = float(prefs.vol) / 100.0
	AudioServer.set_bus_mute(bus, level <= 0.001)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(level, 0.001)))

## Traslada calidad, contraste y movimiento reducido al visor y al hotel.
func _apply_display() -> void:
	var viewport = get_viewport()
	viewport.scaling_3d_scale = 0.72 if prefs.quality == 1 else 1.0
	viewport.msaa_3d = [Viewport.MSAA_2X, Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][clampi(prefs.quality, 0, 3)]
	ui.set_high_contrast(prefs.contrast)
	ui.set_reduced_motion(prefs.reduced)
	hotel.set_reduced_motion(prefs.reduced)

## Combina la detección del dispositivo con la preferencia de controles táctiles.
func touch_enabled() -> bool:
	return prefs.touch or DisplayServer.is_touchscreen_available()

## Centraliza visibilidad, puntero, sonido y efectos al entrar a un estado.
func _set_screen(next: String) -> void:
	screen = next
	touch_directions.clear()
	hold_trial = false
	var playing = next == "playing"
	var capturing = next == "capture"
	var lock_pointer = playing and not touch_enabled() and not prefs.pointer_free
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if lock_pointer else Input.MOUSE_MODE_VISIBLE
	lamp.visible = playing and flashlight
	if not playing:
		hands.hide_pose()
	hotel.set_detail_active((playing and flashlight) or capturing or next == "echo")
	capture_light.visible = capturing
	fill_light.visible = capturing
	camera.fov = 70.0
	film_effects.update_film(false)
	ui.sync(screen, flashlight, stress)
	sound.room(not next in ["intro", "menu", "won"] and not (next == "settings" and settings_from == "menu"), not run.is_empty() and run.blackout)
	if not playing:
		ui.fade(0.0)

## Libera las escenas temporales y vuelve a la pantalla de título.
func show_menu() -> void:
	run.clear()
	memory.close()
	yarn.reset()
	active_trial = null
	flashlight = false
	threat.end_capture()
	threat.hide()
	sound.stop_effects()
	_set_screen("menu")
	ui.show_title()

## Crea una partida con sus datos de campaña, carga y reloj iniciales.
