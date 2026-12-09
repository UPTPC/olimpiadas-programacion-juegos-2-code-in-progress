@tool
extends Node3D
## Permite comparar las variantes, el pasillo y la captura directamente en el editor.

const HotelScene = preload("res://scripts/hotel.gd")
const Creature = preload("res://scripts/threat.gd")
const Film = preload("res://scripts/capture_motion.gd")

@export_enum("Maqueta del ala", "Pasillo en primera persona", "Captura de La Descosida") var vista = 0:
	set(value):
		vista = value
		_queue_rebuild()

@export_range(0, 5, 1) var variante = 0:
	set(value):
		variante = value
		_queue_rebuild()

@export_enum("Recepción", "Lavandería", "Zurcido", "Vestíbulo") var ala = 0:
	set(value):
		ala = value
		_queue_rebuild()

@export_range(0.0, 1.0, 0.01) var instante_de_captura = 0.59:
	set(value):
		instante_de_captura = value
		if Engine.is_editor_hint() and is_instance_valid(_creature) and is_instance_valid(_warm) and vista == 2:
			_capture_pose()

@export_tool_button("Enfocar la vista en 3D", "Camera3D") var enfocar_vista = _focus_view
@export_tool_button("Reproducir la captura", "Animation") var reproducir_captura = _play_capture

@onready var _camera: Camera3D = $CamaraDePrevisualizacion
var _generated: Node3D
var _hotel: Node3D
var _creature: Node3D
var _warm: OmniLight3D
var _cold: OmniLight3D
var _film = Film.new()
var _origin = Vector3.ZERO
var _yaw = 0.0
var _queue_pending = false
var _playback: Tween

## Construye la maqueta solo en el editor de Godot.
func _ready() -> void:
	if Engine.is_editor_hint():
		_rebuild()

## Agrupa cambios consecutivos del Inspector en una regeneración.
func _queue_rebuild() -> void:
	if Engine.is_editor_hint() and is_node_ready() and not _queue_pending:
		_queue_pending = true
		_rebuild.call_deferred()

## Recrea los objetos de previsualización sin guardarlos en la escena.
func _rebuild() -> void:
	_queue_pending = false
	if not is_inside_tree() or not Engine.is_editor_hint():
		return
	if _playback != null and _playback.is_running():
		_playback.kill()
	if is_instance_valid(_creature):
		_creature.end_capture()
	if is_instance_valid(_generated):
		remove_child(_generated)
		_generated.queue_free()
	_generated = Node3D.new()
	_generated.name = "MaquetaGenerada"
	add_child(_generated)
	_hotel = HotelScene.new()
	_generated.add_child(_hotel)
	_hotel.build(_preview_run(), vista == 0)
	_hotel.set_reduced_motion(true)
	_setup_lighting()
	_origin = _hotel.spawn
	_yaw = _hotel.yaw
	_camera.position = _origin + Vector3.UP * 1.58
	_camera.rotation = Vector3(-0.035, _yaw, 0)
	if vista == 0:
		_camera.look_at_from_position(Vector3(10.5, 13.5, 12.8), Vector3(-0.8, 0.4, -4.0))
		return
	_creature = Creature.new()
	_generated.add_child(_creature)
	var forward = Vector3(-sin(_yaw), 0.0, -cos(_yaw))
	_creature.rotation.y = _yaw
	if vista == 2:
		_creature.position = _origin + forward * 1.48
		_creature.begin_capture(_camera, 0)
		_capture_pose()
	else:
		var point = _origin + forward * 4.1
		_creature.position = point if _hotel.walkable(point, 0.3) else _origin + forward * 1.9
		_creature.preview_pose(0.27)

## Prepara datos de muestra para el ala y la prueba seleccionadas.
func _preview_run() -> Dictionary:
	var doors = [{"id": "room-127", "number": "127"}, {"id": "room-134", "number": "134"}, {"id": "room-141", "number": "141"}]
	var keys = ["216", "319", "437"].slice(0, ala)
	var trial: Variant = null
	if ala == 3:
		doors = [{"id": "exit", "number": "SALIDA"}]
	elif vista != 0 and ala > 0:
		trial = {"id": ["knots", "roller", "seam"][ala], "progress": 0.0, "total": 3.0}
	return {"variant": variante, "doors": doors, "keys": keys, "trial": trial, "blackout": false, "phase": "key" if trial != null else "puzzle"}

## Elige luces diferentes para maqueta, linterna y captura.
func _setup_lighting() -> void:
	var world = WorldEnvironment.new()
	var environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#1c1117") if vista == 0 else Color("#090509")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#b09890")
	environment.ambient_light_energy = 0.46 if vista == 0 else 0.02
	world.environment = environment
	_generated.add_child(world)
	if vista == 0:
		var lamp = DirectionalLight3D.new()
		lamp.light_color = Color("#ead7ba")
		lamp.light_energy = 1.18
		lamp.rotation_degrees = Vector3(-56, -32, 0)
		_generated.add_child(lamp)
		return
	if vista == 1:
		var beam = SpotLight3D.new()
		beam.light_color = Color("#eadbb1")
		beam.light_energy = 4.9
		beam.spot_angle = 37
		beam.spot_range = 20.0
		beam.spot_angle_attenuation = 1.30
		_generated.add_child(beam)
		beam.position = _hotel.spawn + Vector3.UP * 1.6
		beam.rotation = Vector3(-0.035, _hotel.yaw, 0.0)
		beam.shadow_enabled = true
		return
	_warm = _fill(Color("#f0c6a1"), Vector3(-0.52, 0.46, -0.58))
	_cold = _fill(Color("#c45156"), Vector3(0.46, -0.35, -1.24))

## Crea una luz de apoyo para visualizar la postura de captura.
func _fill(color: Color, offset: Vector3) -> OmniLight3D:
	var light = OmniLight3D.new()
	light.set_meta("capture_offset", offset)
	light.light_color = color
	light.omni_range = 4.8
	light.omni_attenuation = 1.4
	_generated.add_child(light)
	return light

## Aplica el instante de cámara, luces y criatura elegido en el Inspector.
func _capture_pose() -> void:
	var beat: float = instante_de_captura
	var shot: Dictionary = _film.frame(beat)
	_film.apply_view(_camera, _hotel, _origin, _yaw, shot)
	_creature.pose_capture(_origin, beat * Film.FULL_DURATION, Film.FULL_DURATION)
	_warm.position = _camera.transform * _warm.get_meta("capture_offset")
	_cold.position = _camera.transform * _cold.get_meta("capture_offset")
	_warm.light_energy = shot.light.x
	_cold.light_energy = shot.light.y

## Alinea la cámara del editor con la cámara de previsualización.
func _focus_view() -> void:
	if not Engine.is_editor_hint() or not is_instance_valid(_camera):
		return
	var editor_viewport = EditorInterface.get_editor_viewport_3d(0)
	if editor_viewport != null and editor_viewport.get_camera_3d() != null:
		editor_viewport.get_camera_3d().global_transform = _camera.global_transform

## Selecciona el modo de captura antes de iniciar la reproducción.
func _play_capture() -> void:
	if not Engine.is_editor_hint():
		return
	if vista != 2:
		vista = 2
		_start_playback.call_deferred()
	else:
		_start_playback()

## Anima el instante de previsualización entre el principio y el fin.
func _start_playback() -> void:
	if _playback != null and _playback.is_running():
		_playback.kill()
	instante_de_captura = 0.0
	_playback = create_tween()
	_playback.tween_property(self, "instante_de_captura", 1.0, Film.FULL_DURATION)
