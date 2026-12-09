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
