@tool
extends Node3D
## Construye el hotel procedural, su navegación, la utilería y los detalles textiles de cada planta.

const HEIGHT = 3.15
const PLAN_PATH = "res://assets/plans.json"
const NEIGHBORS = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
const WEAVE = "res://assets/textures/"
const COLLISION_RING = [
	Vector3(1, 0, 0), Vector3(0.707107, 0, 0.707107), Vector3(0, 0, 1), Vector3(-0.707107, 0, 0.707107),
	Vector3(-1, 0, 0), Vector3(-0.707107, 0, -0.707107), Vector3(0, 0, -1), Vector3(0.707107, 0, -0.707107)
]
# Service passages join the existing wings without covering a numbered threshold.
const SERVICE_PASSAGES = [
	[[-6, -4, -4, 1], [-6, -2, -1, 1], [4, 6, -9, -5], [2, 6, -7, -5]],
	[[-6, -4, -4, 2], [-4, -2, 0, 2], [-4, -2, -12, -10], [4, 6, 0, 4], [2, 6, 2, 4]],
	[[-6, -4, -2, 3], [-6, -3, 1, 3], [5, 7, -5, 0], [3, 7, -5, -3]],
	[[-3, -1, -5, -3], [5, 7, -7, -3], [2, 7, -5, -3]],
	[[-6, -4, -4, 2], [-5, -2, 0, 2], [2, 4, -1, 1]],
	[[-1, 1, -5, -3], [-8, -5, -8, -6], [-8, -6, -10, -8], [-8, -5, -12, -10], [5, 8, -8, -6]],
]
const LOBBY_PASSAGES = [[5, 9, -9, -7], [7, 9, -7, 0], [2, 9, -2, 0], [-8, -5, -8, -6]]

var spawn = Vector3.ZERO
var yaw = 0.0
var doors: Array[Dictionary] = []
var desk = Vector3.ZERO
var note = Vector3.ZERO
var key = Vector3.ZERO
var archive = Vector3.ZERO
var rects: Array = []
var cells: Array[Vector2i] = []
var anchors: Array[Vector3] = []
var battery_spots: Array[Dictionary] = []
var echo_position = Vector3.INF

var _plans: Dictionary
var _floor: Dictionary = {}
var _path_links: Dictionary = {}
var _carpet_sections: Array[Rect2] = []
var _wet_cells: Dictionary = {}
var _obstacle = Rect2()
var _body: Node3D
var _folder: Node3D
var _battery_models: Dictionary = {}
var _echo_model: Node3D
var _palette: Dictionary = {}
var _texture_variants: Dictionary = {}
var _box_shapes: Dictionary = {}
var _wall_shapes: Dictionary = {}
var _sphere_shape = SphereMesh.new()
var _thread_mesh = BoxMesh.new()
var _rng = RandomNumberGenerator.new()
var _trial_callback: Callable
var _trial_signal_callback: Callable
var _trial_phase = ""
var _trial_knot = ""
var _wet_surfaces: Array[Dictionary] = []
var _ruptures: Array[Dictionary] = []
var _hanging: Array[Dictionary] = []
var _weave_normal: ImageTexture
var _detail_random = RandomNumberGenerator.new()
var _strand_mesh = BoxMesh.new()
var _insects: Array[Dictionary] = []
var _swarm: MultiMeshInstance3D
var _breath = 0.0
var _blackout = false
var _blackout_age = 0.0
var _reduced_motion = false
var _atmosphere_frame = -1
var _cloth_frame = -1
var _detail_active = true


## Regenera la planta y conserva los recursos compartidos entre alas.
func build(run: Dictionary, cutaway: bool = false) -> void:
	if _plans.is_empty():
		_plans = JSON.parse_string(FileAccess.get_file_as_string(PLAN_PATH))
		_make_palette()
	if is_instance_valid(_body):
		remove_child(_body)
		_body.queue_free()
	_body = Node3D.new()
	_body.name = "Ala"
	add_child(_body)
	_trial_callback = Callable()
	_trial_signal_callback = Callable()
	_trial_phase = ""
	_trial_knot = ""
	_wet_surfaces.clear()
	_ruptures.clear()
	_hanging.clear()
	_insects.clear()
	_floor.clear()
	_path_links.clear()
	_carpet_sections.clear()
	_wet_cells.clear()
	cells.clear()
	anchors.clear()
	doors.clear()
	battery_spots.clear()
	_battery_models.clear()
	_echo_model = null
	echo_position = Vector3.INF

	var records: Array = run.get("doors", [])
	var lobby = records.size() == 1 and records[0].get("id") == "exit"
	var variant = posmod(int(run.get("variant", 0)), _plans.base.size())
	var plan: Dictionary = _plans.lobby[variant] if lobby else _plans.base[variant]
	var keys: Array = run.get("keys", [])
	var wing = mini(3, keys.size())
	var trial = run.get("trial")
	var trial_id = str(trial.get("id", "")) if trial is Dictionary else str(trial) if trial is String else ""
	var has_note = not lobby and trial_id.is_empty()
	_rng.seed = 713 + variant * 49 + wing * 89
	_detail_random.seed = 240731 + variant * 149 + wing * 1739
	var extensions: Array = LOBBY_PASSAGES if lobby and variant == 0 else SERVICE_PASSAGES[variant]
	rects = plan.rooms + extensions
	spawn = Vector3(float(plan.spawn[0]), 0.0, float(plan.spawn[1]))
	yaw = float(plan.spawn[2]) if plan.spawn.size() > 2 else 0.0
	var bounds = Rect2(Vector2(INF, INF), Vector2.ZERO)
	for rect in rects:
		var first = Vector2(rect[0], rect[2])
		var last = Vector2(rect[1], rect[3])
		if is_inf(bounds.position.x):
			bounds = Rect2(first, last - first)
		else:
			bounds = bounds.merge(Rect2(first, last - first))
		for x in range(int(rect[0]), int(rect[1])):
			for z in range(int(rect[2]), int(rect[3])):
				var cell = Vector2i(x, z)
				if not _floor.has(cell):
					_floor[cell] = true
					cells.append(cell)

	bounds = bounds.grow(0.8)
	var center = Vector3(bounds.get_center().x, 0, bounds.get_center().y)
	_plane(_body, "tile", center - Vector3.UP * 0.012, bounds.size, bounds.size * 0.45)
	if not cutaway:
		var ceiling = _plane(_body, "ceiling", center + Vector3.UP * HEIGHT, bounds.size, bounds.size * 0.66)
		ceiling.rotation.x = PI
	for index in rects.size():
		_runner(rects[index], index, index >= plan.rooms.size())
	for index in mini(records.size(), plan.exits.size()):
		_draw_door(plan.exits[index], records[index])
	for wall in _boundary_runs():
		_draw_wall(wall, wing)
	for index in plan.lamps.size():
		_lamp(plan.lamps[index], index)
	_console(plan.desk, has_note, trial_id, lobby)
	_place_archive(run, variant, wing, lobby)
	_place_landmarks(extensions, wing, variant)
	_traces(wing)
	_stained_trail(wing)
	if not cutaway:
		_sagging_ceiling()
	_blackout = bool(run.get("blackout", false))
	_blackout_age = 1.0 if _blackout else 0.0
	_breath = 0.0
	_atmosphere_frame = -1
	_cloth_frame = -1
	_build_swarm(bounds)
	_update_textiles()
	_update_swarm()
	if trial is Dictionary:
		update_trial_visual(float(trial.get("progress", 0.0)) / maxf(1.0, float(trial.get("total", 1.0))))


## Comprueba el centro y el perímetro de un cuerpo contra la cuadrícula y el mostrador.
func walkable(point: Vector3, radius: float = 0.25) -> bool:
	if not _open(point):
		return false
	if radius <= 0.0:
		return true
	for at in COLLISION_RING:
		if not _open(point + at * radius):
			return false
	return true


## Muestrea el tramo para verificar que no atraviese paredes.
func clear_path(from: Vector3, to: Vector3, radius: float = 0.0) -> bool:
	var steps = maxi(1, ceili(Vector2(from.x - to.x, from.z - to.z).length() * 9.0))
	for step in range(steps + 1):
		if not walkable(from.lerp(to, float(step) / float(steps)), radius):
			return false
	return true


## Busca una ruta entre celdas y devuelve puntos transitables al enemigo.
func path(from: Vector3, to: Vector3) -> Array[Vector3]:
	var result: Array[Vector3] = []
	if clear_path(from, to, 0.24):
		result.append(Vector3(to.x, 0.0, to.z))
		return result
	var source = _nearest_open_cell(from)
	var target = _nearest_open_cell(to)
	if not _floor.has(source) or not _floor.has(target):
		return result
	var queue: Array[Vector2i] = [source]
	var parents = {source: source}
	var cursor = 0
	while cursor < queue.size() and not parents.has(target):
		var cell = queue[cursor]
		cursor += 1
		for neighbor in _route_neighbors(cell):
			if not parents.has(neighbor):
				parents[neighbor] = cell
				queue.append(neighbor)
	if not parents.has(target):
		return result
	var next = target
	while next != source:
		result.push_front(cell_center(next))
		next = parents[next]
	var target_center = cell_center(target)
	if result.is_empty() or not clear_path(from, result[0], 0.24):
		result.push_front(cell_center(source))
	if clear_path(target_center, to, 0.24) and target_center.distance_squared_to(to) > 0.01:
		result.append(Vector3(to.x, 0.0, to.z))
	return result


## Reutiliza las conexiones válidas de una celda durante toda la planta.
func _route_neighbors(cell: Vector2i) -> Array[Vector2i]:
	if not _path_links.has(cell):
		var nearby: Array[Vector2i] = []
		var center := cell_center(cell)
		for direction in NEIGHBORS:
			var neighbor = cell + direction
			if _floor.has(neighbor) and clear_path(center, cell_center(neighbor), 0.24):
				nearby.append(neighbor)
		_path_links[cell] = nearby
	return _path_links[cell]


## Convierte una coordenada de cuadrícula en una posición del mundo.
func cell_center(cell: Vector2i) -> Vector3:
	return Vector3(cell.x + 0.5, 0.0, cell.y + 0.5)


## Controla el indicador para un documento que ya se leyó.
func set_archive_visible(enabled: bool) -> void:
	if is_instance_valid(_folder):
		_folder.visible = enabled


## Deja comprobar si el modelo del documento sigue disponible.
func archive_is_visible() -> bool:
	return is_instance_valid(_folder) and _folder.visible


## Retira el repuesto de su alcoba y conserva el mueble vacío como referencia.
func hide_battery(id: String) -> void:
	if not _battery_models.has(id):
		return
	_battery_models[id].hide()
	_battery_models.erase(id)
	for index in battery_spots.size():
		if battery_spots[index].id == id:
			battery_spots.remove_at(index)
			break


## Oculta el marcador mientras se reproduce la escena o después de verla.
func set_echo_visible(enabled: bool) -> void:
	if is_instance_valid(_echo_model):
		_echo_model.visible = enabled


## Clasifica el suelo para elegir la variante de pisada.
func surface_at(point: Vector3) -> String:
	var flat := Vector2(point.x, point.z)
	if _wet_cells.has(Vector2i(floori(point.x), floori(point.z))):
		return "wet"
	for section in _carpet_sections:
		if section.has_point(flat):
			return "carpet"
	return "bare"


## Refleja el avance numérico en la estación física.
func update_trial_visual(progress: float) -> void:
	if _trial_callback.is_valid():
		_trial_callback.call(clampf(progress, 0.0, 1.0))


## Aplica al objeto físico el mismo aviso que recibe el HUD. El material cambia solo al variar el estado.
func set_trial_signal(indication: Dictionary) -> void:
	var phase: String = indication.get("phase", "")
	var knot: String = indication.get("knot", "")
	if phase == _trial_phase and knot == _trial_knot:
		return
	_trial_phase = phase
	_trial_knot = knot
	if _trial_signal_callback.is_valid():
		_trial_signal_callback.call(phase, knot)


## Limita el movimiento decorativo y los cambios visuales intensos.
func set_reduced_motion(enabled: bool) -> void:
	_reduced_motion = enabled
	_atmosphere_frame = -1


## Suspende el detalle animado cuando no es visible.
func set_detail_active(active: bool) -> void:
	_detail_active = active


## Propaga el apagón a los efectos de las telas.
func set_blackout(enabled: bool) -> void:
	if _blackout != enabled:
		_blackout = enabled
		_blackout_age = 0.0
		_atmosphere_frame = -1


## Programa la animación decorativa sin mover la simulación de la partida.
