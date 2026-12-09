@tool
extends Node3D
## Construye el hotel procedural, su navegación, la utilería y los detalles textiles de cada planta.

const HEIGHT = 3.15
const PLAN_PATH = "res://assets/plans.json"
const HotelSignals = preload("res://scripts/hotel_signals.gd")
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
var _path_queue: Array[Vector2i] = []
var _path_parents: Dictionary[Vector2i, Vector2i] = {}
var _path_cursor := 0
var _carpet_sections: Array[Rect2] = []
var _wet_cells: Dictionary = {}
var _obstacle = Rect2()
var _body: Node3D
var _folder: Node3D
var _battery_models: Dictionary = {}
var _echo_model: Node3D
var _palette: Dictionary = {}
var _texture_variants: Dictionary = {}
var _sign_materials: Dictionary = {}
var _sign_mesh = QuadMesh.new()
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
	_path_queue.clear()
	_path_parents.clear()
	_path_cursor = 0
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
		_runner(rects[index], index, index >= plan.rooms.size(), wing)
	for index in mini(records.size(), plan.exits.size()):
		_draw_door(plan.exits[index], records[index])
	var walls = _boundary_runs()
	for wall in walls:
		_draw_wall(wall, wing)
	for index in plan.lamps.size():
		_lamp(plan.lamps[index], index)
	_console(plan.desk, has_note, trial_id, lobby)
	_place_archive(run, variant, wing, lobby)
	_place_landmarks(extensions, wing, variant)
	_wing_banner(walls, wing)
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
	var source := _nearest_open_cell(from)
	var target := _nearest_open_cell(to)
	if not _floor.has(source) or not _floor.has(target):
		return result
	_search_route(source, target)
	if not _path_parents.has(target):
		return result
	var next := target
	while next != source:
		result.append(cell_center(next))
		next = _path_parents[next]
	result.reverse()
	var target_center = cell_center(target)
	if result.is_empty() or not clear_path(from, result[0], 0.24):
		result.push_front(cell_center(source))
	if clear_path(target_center, to, 0.24) and target_center.distance_squared_to(to) > 0.01:
		result.append(Vector3(to.x, 0.0, to.z))
	return result


## Reanuda la BFS anterior si se vuelve a planear desde la misma celda.
## Procesa los vecinos en el orden original para conservar los desempates.
func _search_route(source: Vector2i, target: Vector2i) -> void:
	if _path_queue.is_empty() or _path_queue[0] != source:
		_path_queue.assign([source])
		_path_parents.clear()
		_path_parents[source] = source
		_path_cursor = 0
	while _path_cursor < _path_queue.size() and not _path_parents.has(target):
		var cell: Vector2i = _path_queue[_path_cursor]
		_path_cursor += 1
		for neighbor in _route_neighbors(cell):
			if not _path_parents.has(neighbor):
				_path_parents[neighbor] = cell
				_path_queue.append(neighbor)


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
func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if not _reduced_motion:
		_breath += delta
	if _blackout:
		_blackout_age += delta
	if not _detail_active:
		return
	var cloth_step := floori(_breath * 30.0)
	if cloth_step != _cloth_frame:
		_cloth_frame = cloth_step
		_update_textiles()
	var frame = floori(_breath * 13.0)
	if frame != _atmosphere_frame:
		_atmosphere_frame = frame
		_update_swarm()


## Mueve tela, costuras y gotas usando el reloj ambiental.
func _update_textiles() -> void:
	for item in _wet_surfaces:
		var surface: Node3D = item.node
		var amplitude = sin(_breath * 1.1 + float(item.offset)) * 0.045
		surface.scale = Vector3(1.0 - amplitude * 0.35, 1.0 + amplitude, 1.0 + amplitude)
		item.drip.position.y = -0.31 - fposmod(_breath * 0.49 + float(item.offset), 0.97)
	for item in _ruptures:
		var pulse = pow(0.5 + 0.5 * sin(_breath * item.rate + item.phase), 3.0)
		item.node.scale = Vector3(0.96 + pulse * 0.07, 1.0, 0.92 + pulse * 0.22)
		var drop = fposmod(_breath * 0.46 + item.phase, 1.22)
		item.drip.position.y = -0.53 - drop
		item.drip.scale.y = 0.025 + drop * 0.039
	for item in _hanging:
		var gait = _breath * 0.41 + item.phase
		item.node.rotation.z = sin(gait) * 0.045
		item.node.rotation.x = cos(gait * 0.72) * 0.035


## Actualiza en lote las posiciones de insectos.
func _update_swarm() -> void:
	if not is_instance_valid(_swarm):
		return
	_swarm.visible = not _blackout or (not _reduced_motion and _blackout_age < 0.72)
	if not _swarm.visible:
		return
	for index in _insects.size():
		var insect = _insects[index]
		var scurry = _blackout_age * 1.5 if _blackout else 0.0
		var creep = 0.045 * (1.0 + sin(_breath * 1.4 + insect.phase)) + scurry
		var drift = insect.drift * (0.58 + scurry * 2.3)
		var at: Vector3 = insect.origin + insect.normal * creep + insect.side * drift
		var angle = insect.phase + sin(_breath * 2.0 + insect.phase) * 0.56
		var frame = Basis(Vector3.UP, angle).scaled(Vector3(insect.size, 1, insect.size * 1.22))
		_swarm.multimesh.set_instance_transform(index, Transform3D(frame, at))


## Consulta la cuadrícula y la huella del mobiliario.
func _open(point: Vector3) -> bool:
	var flat = Vector2(point.x, point.z)
	return _floor.has(Vector2i(floori(point.x), floori(point.z))) and not _obstacle.has_point(flat)


## Elige una celda conectada cercana a una posición continua.
func _nearest_open_cell(point: Vector3) -> Vector2i:
	var center = Vector2i(floori(point.x), floori(point.z))
	if walkable(cell_center(center), 0.24) and clear_path(point, cell_center(center)):
		return center
	var best = Vector2i(10000, 10000)
	var distance = INF
	for candidate in cells:
		var middle = cell_center(candidate)
		var candidate_distance = middle.distance_squared_to(Vector3(point.x, 0.0, point.z))
		if candidate_distance < distance and walkable(middle, 0.24):
			distance = candidate_distance
			best = candidate
	return best


## Agrupa segmentos de borde contiguos en paredes largas.
func _boundary_runs() -> Array[Dictionary]:
	var chains: Dictionary = {}
	for cell in cells:
		for direction in NEIGHBORS:
			if _floor.has(cell + direction):
				continue
			var lateral = direction.y != 0
			var offset = cell.x if lateral else cell.y
			var fixed = cell.y + maxi(0, direction.y) if lateral else cell.x + maxi(0, direction.x)
			var chain = Vector3i(int(lateral), fixed, -(direction.x + direction.y))
			if not chains.has(chain):
				chains[chain] = []
			chains[chain].append(offset)
	var result: Array[Dictionary] = []
	for chain: Vector3i in chains:
		var starts: Array = chains[chain]
		starts.sort()
		var first = int(starts[0])
		var end = first
		starts.append(10000)
		for offset in starts:
			if offset == end:
				end += 1
				continue
			var middle = (first + end) * 0.5
			result.append({
				"at": Vector3(middle, 0.0, chain.y) if chain.x else Vector3(chain.y, 0.0, middle),
				"normal": Vector3(0.0, 0.0, chain.z) if chain.x else Vector3(chain.z, 0.0, 0.0),
				"width": float(end - first),
			})
			first = offset
			end = offset + 1
	return result


## Aplica materiales, molduras y daños a un tramo de pared.
func _draw_wall(wall: Dictionary, wing: int) -> void:
	var strip = _face(_body, wall.at, wall.normal)
	var width = float(wall.width)
	_hanging_wall(strip, width + 0.012, wing)
	_quad(strip, "lining", Vector3(0, 0.49, 0.022), Vector2(width, 0.98), Vector2(width / 1.38, 1.0))
	_box(strip, "binding", Vector3(0, 0.075, 0.027), Vector3(width, 0.15, 0.06))
	_box(strip, "piping", Vector3(0, 0.98, 0.035), Vector3(width, 0.075, 0.076))
	_box(strip, "binding", Vector3(0, HEIGHT - 0.09, 0.035), Vector3(width, 0.18, 0.08))
	_stitches(strip, Vector3(-width * 0.5, 0.98, 0.079), Vector3(width * 0.5, 0.98, 0.079), 0.17)
	_stitches(strip, Vector3(-width * 0.5, HEIGHT - 0.155, 0.079), Vector3(width * 0.5, HEIGHT - 0.155, 0.079), 0.24)
	var offset = -width * 0.5 + 1.25
	while offset < width * 0.5 - 0.66:
		var position = strip.position + strip.basis.x * offset
		var near_door = doors.any(func(door: Dictionary) -> bool: return position.distance_to(door.position) < 1.55)
		if not near_door:
			_painting(strip, offset, _rng.randf() > 0.53)
			if width > 4.0 and offset + 1.3 < width * 0.5 and _rng.randf() < 0.55 and _wet_surfaces.size() < 2 + wing:
				_wall_growth(strip, offset + 1.05)
		offset += 4.15
	_distress_wall(strip, width, wing)


## Superpone el tejido que se abomba sobre la estructura.
func _hanging_wall(strip: Node3D, width: float, wing: int) -> void:
	if not _wall_shapes.has(width):
		_wall_shapes[width] = _woven_wall_mesh(width)
	var cloth = "wallpaper-wing-%d" % wing
	var model = _mesh(strip, cloth, _wall_shapes[width], Vector3(0, HEIGHT * 0.5, 0))
	model.material_override = _repeated(cloth, Vector2(width / 3.3, 1))
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Construye o reutiliza la malla ondulada de un tramo.
func _woven_wall_mesh(width: float) -> ArrayMesh:
	var columns := ceili(width * 7.0)
	var rows := 14
	var points = PackedVector3Array()
	var normals = PackedVector3Array()
	var tangents = PackedFloat32Array()
	var coords = PackedVector2Array()
	var triangles = PackedInt32Array()
	tangents.resize((rows + 1) * (columns + 1) * 4)
	triangles.resize(rows * columns * 6)
	for row in range(rows + 1):
		var v = float(row) / rows
		var y = v * HEIGHT - HEIGHT * 0.5
		for column in range(columns + 1):
			var u = float(column) / columns
			var x = (u - 0.5) * width
			var edge = clampf((width * 0.5 - absf(x)) * 9.0, 0.0, 1.0)
			var furl = x * 3.4 + y * 0.78
			var small_furl = x * 6.2 - y * 1.6
			var sag = x * 1.34 + sin(y * 1.3) * 1.12
			var fold = (sin(furl) * 0.025 + cos(small_furl) * 0.008 + cos(sag) * 0.019) * edge
			var dx = (cos(furl) * 0.085 - sin(small_furl) * 0.0496 - sin(sag) * 0.0255) * edge
			var dy = (cos(furl) * 0.0195 + sin(small_furl) * 0.0128 - sin(sag) * cos(y * 1.3) * 0.0277) * edge
			points.append(Vector3(x, y, fold))
			normals.append(Vector3(-dx, -dy, 1).normalized())
			var tangent = Vector3(1.0, 0.0, dx).normalized()
			var vertex := row * (columns + 1) + column
			var offset := vertex * 4
			tangents[offset] = tangent.x
			tangents[offset + 1] = tangent.y
			tangents[offset + 2] = tangent.z
			tangents[offset + 3] = -1.0
			coords.append(Vector2(u, 1.0 - v))
			if row < rows and column < columns:
				var below := vertex + columns + 1
				var face := (row * columns + column) * 6
				triangles[face] = vertex
				triangles[face + 1] = below
				triangles[face + 2] = vertex + 1
				triangles[face + 3] = vertex + 1
				triangles[face + 4] = below
				triangles[face + 5] = below + 1
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_TEX_UV] = coords
	arrays[Mesh.ARRAY_INDEX] = triangles
	var cloth = ArrayMesh.new()
	cloth.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return cloth


## Coloca un marco cosido con su número y su normal de paso.
func _draw_door(spec: Array, record: Dictionary) -> void:
	var normal = Vector3(spec[2], 0, spec[3])
	var at = Vector3(spec[0], 0, spec[1])
	var door = _face(_body, at + normal * 0.015, normal)
	var is_exit = record.id == "exit"
	var width = 1.94 if is_exit else 1.23
	var height = 2.58 if is_exit else 2.36
	_box(door, "ink", Vector3(0, height * 0.5, 0.045), Vector3(width + 0.27, height + 0.11, 0.11))
	_box(door, "velvet", Vector3(0, height * 0.5, 0.107), Vector3(width, height, 0.058))
	_box(door, "binding", Vector3(0, height + 0.045, 0.12), Vector3(width + 0.32, 0.15, 0.14))
	for side in [-1.0, 1.0]:
		var seam_x = side * (width * 0.5 + 0.053)
		_box(door, "binding", Vector3(seam_x, height * 0.5, 0.123), Vector3(0.125, height, 0.13))
		_box(door, "piping", Vector3(seam_x + 0.024 * side, height * 0.5, 0.188), Vector3(0.024, height, 0.028))
		_stitches(door, Vector3(seam_x, 0.11, 0.197), Vector3(seam_x, height, 0.197), 0.115)
	for panel_y in [height * 0.27, height * 0.70]:
		_box(door, "binding", Vector3(0, panel_y, 0.146), Vector3(width - 0.31, 0.78, 0.048))
		_quad(door, "lining", Vector3(0, panel_y, 0.177), Vector2(width - 0.41, 0.68), Vector2.ONE)
		_stitches(door, Vector3(-width * 0.5 + 0.22, panel_y - 0.28, 0.19), Vector3(width * 0.5 - 0.22, panel_y - 0.28, 0.19), 0.10)
	var plate_y = 2.79 if is_exit else 1.68
	_box(door, "ink", Vector3(0, plate_y, 0.199), Vector3(0.85 if is_exit else 0.64, 0.27, 0.044))
	var door_color = HotelSignals.door_color(record.id)
	_sewn_sign(door, HotelSignals.door_texture(record.id), door_color, Vector3(-0.25 if is_exit else -0.18, plate_y, 0.227), Vector2.ONE * 0.26)
	_label(door, str(record.number), Vector3(0.10 if is_exit else 0.075, plate_y, 0.227), door_color.lightened(0.25))
	var handle_x = 0.21 if is_exit else width * 0.34
	_box(door, "rust", Vector3(handle_x, 1.0, 0.166), Vector3(0.068, 0.20, 0.044))
	_ring(door, "thread", Vector3(handle_x, 1.0, 0.218), 0.05, 0.011)
	if is_exit:
		_box(door, "ink", Vector3(0, 2.12, 0.2), Vector3(1.12, 0.44, 0.08))
		_quad(door, "transom", Vector3(0, 2.12, 0.247), Vector2(0.99, 0.33), Vector2.ONE)
		for bar in [-0.245, 0.0, 0.245]:
			_box(door, "rust", Vector3(bar, 2.12, 0.253), Vector3(0.024, 0.36, 0.037))
	_weep_at_threshold(door, width, is_exit)
	doors.append({
		"id": record.id, "number": record.number,
		"position": at + normal * 0.61, "normal": normal,
	})


## Pone una alfombra orientada por el pasillo y sus referencias de navegación.
func _runner(rect: Array, index: int, service: bool, wing: int) -> void:
	var width = float(rect[1] - rect[0])
	var length = float(rect[3] - rect[2])
	var sideways = width > length
	var run_width = 1.06 if service else 1.7 if index == 0 else 1.4
	var run_length := maxf(width, length) - 0.36
	var at = Vector3((rect[0] + rect[1]) * 0.5, 0.007 + index * 0.001, (rect[2] + rect[3]) * 0.5)
	var rug = _plane(_body, "carpet-wing-%d" % wing, at, Vector2(run_width, run_length), Vector2(1.0, run_length / 2.55))
	var rug_size := Vector2(run_length, run_width) if sideways else Vector2(run_width, run_length)
	_carpet_sections.append(Rect2(Vector2(at.x, at.z) - rug_size * 0.5, rug_size))
	if sideways:
		rug.rotation.y = PI * 0.5
	for side in [-1.0, 1.0]:
		var seam_z = side * run_length * 0.5
		_stitches(rug, Vector3(-run_width * 0.44, 0.004, seam_z), Vector3(run_width * 0.44, 0.004, seam_z), 0.115)
	if service:
		var route_threads: Array[Array] = []
		for row in range(floori(run_length / 1.15)):
			var marker_z := -run_length * 0.5 + 0.57 + row * 1.15
			for side in [-1.0, 1.0]:
				var left := Vector3(side * 0.34, 0.013, marker_z - 0.09)
				var right := Vector3(side * 0.22, 0.013, marker_z + 0.09)
				route_threads.append([left, right, 0.02])
		_batch_strands(rug, "guide_thread", route_threads)


## Cuelga una insignia grande dentro de la vista inicial sin obstruir el paso.
func _wing_banner(walls: Array[Dictionary], wing: int) -> void:
	var facing = Vector3(-sin(yaw), 0.0, -cos(yaw))
	var site = {}
	var best = -INF
	for wall: Dictionary in walls:
		if wall.width < 1.8:
			continue
		var axis: Vector3 = wall.normal.cross(Vector3.UP)
		var margin = float(wall.width) * 0.5 - 0.71
		var shift = clampf((spawn + facing * 3.0 - wall.at).dot(axis), -margin, margin)
		var at: Vector3 = wall.at + axis * shift
		var inside: Vector3 = at + wall.normal * 0.19
		var offset = inside - spawn
		if offset.length_squared() <= 2.0 or doors.any(func(door: Dictionary) -> bool: return inside.distance_squared_to(door.position) < 2.56):
			continue
		var alignment = facing.dot(offset.normalized())
		var score = alignment * 6.0 - absf(offset.length() - 3.5)
		if score > best and clear_path(spawn, inside):
			site = {"at": at, "normal": wall.normal}
			best = score
	if site.is_empty():
		return
	var support = _face(_body, site.at + Vector3.UP * 2.28 + site.normal * 0.125, site.normal)
	support.name = "EstandarteDelAla"
	_box(support, "binding", Vector3.ZERO, Vector3(1.24, 0.055, 0.074))
	var cloth = Node3D.new()
	support.add_child(cloth)
	var base = "cloth-wing-%d" % wing
	_box(cloth, base, Vector3(0, -0.54, 0), Vector3(1.06, 1.04, 0.029))
	_box(cloth, base, Vector3(0, -1.043, 0), Vector3(0.54, 0.19, 0.027)).rotation.z = PI * 0.25
	for side in [-1.0, 1.0]:
		var x = side * 0.484
		_stitches(cloth, Vector3(x, -0.065, 0.021), Vector3(x, -1.026, 0.021), 0.097)
		_box(cloth, base, Vector3(side * 0.33, -1.00, -0.013), Vector3(0.12, 0.28, 0.024)).rotation.z = side * 0.12
	_stitches(cloth, Vector3(-0.477, -0.096, 0.022), Vector3(0.477, -0.096, 0.022), 0.091)
	_sewn_sign(cloth, HotelSignals.wing_texture(wing), HotelSignals.wing_color(wing), Vector3(0, -0.56, 0.026), Vector2.ONE * 0.79, 0.12)
	_hanging.append({"node": cloth, "phase": 1.6 + wing * 0.37})


## Añade un cuadro textil y variaciones de deterioro.
func _painting(parent: Node3D, x: float, portrait: bool) -> void:
	var frame = _face(parent, Vector3(x, 1.81, 0.066), Vector3.BACK)
	frame.rotation.z = _rng.randf_range(-0.13, 0.13)
	var size = Vector2(0.55, 0.70) if portrait else Vector2(0.74, 0.48)
	_box(frame, "binding", Vector3.ZERO, Vector3(size.x + 0.09, size.y + 0.09, 0.058))
	_quad(frame, "portrait" if portrait else "painting", Vector3(0, 0, 0.032), size, Vector2.ONE)
	_stitches(frame, Vector3(-size.x * 0.45, -size.y * 0.52, 0.039), Vector3(size.x * 0.47, -size.y * 0.52, 0.039), 0.096)
	if portrait:
		var tear = _quad(frame, "spilled_wall", Vector3(0.017, -0.12, 0.039), Vector2(0.32, 0.39), Vector2.ONE)
		tear.rotation.z = _detail_random.randf_range(-0.3, 0.3)
		var cuts: Array[Array] = []
		for index in 5:
			var edge = Vector3(-0.16 + index * 0.079, 0.12, 0.043)
			cuts.append([edge, edge + Vector3(0.027, -0.088, 0.003), 0.012])
		_batch_strands(frame, "ink", cuts)


## Modela bultos y remiendos que sobresalen de la pared.
func _wall_growth(parent: Node3D, x: float) -> void:
	var growth = _face(parent, Vector3(x, 1.44, 0.044), Vector3.BACK)
	var m = _sphere(growth, "membrane", Vector3.ZERO, Vector3(0.36, 0.44, 0.077))
	m.rotation.z = 0.21
	_sphere(growth, "seam", Vector3(0.014, 0.0, 0.067), Vector3(0.055, 0.325, 0.019))
	for index in 8:
		var y = float(index) * 0.088 - 0.33
		var side = -1.0 if index % 2 == 0 else 1.0
		var point = Vector3(cos(y * 14.0) * 0.04 + side * 0.09, y, 0.056)
		_sphere(growth, "vein", point, Vector3(0.095, 0.033, 0.025)).rotation.z = side * 0.67
		if index < 5:
			_sphere(growth, "wet", Vector3(side * index * 0.047, -0.44 - index * 0.11, 0.013), Vector3(0.024, 0.072, 0.014))
	var drip = _sphere(growth, "wet", Vector3(0.052, -0.28, 0.08), Vector3(0.013, 0.041, 0.014))
	_wet_surfaces.append({"node": growth, "offset": x + float(_wet_surfaces.size()), "drip": drip})


## Selecciona costuras rotas y otros daños según el ala.
func _distress_wall(strip: Node3D, width: float, wing: int) -> void:
	if width < 2.7:
		return
	# These layers remain inside wall trim so they do not create invisible obstacles.
	var count = mini(3, ceili(width / 5.8))
	var span = width / count
	for index in count:
		var x = (index + 0.5) * span - width * 0.5 + _detail_random.randf_range(-0.45, 0.45)
		var point = strip.position + strip.basis.x * x
		if doors.any(func(door: Dictionary) -> bool: return point.distance_to(door.position) < 1.55):
			continue
		var height = _detail_random.randf_range(1.65, 2.25)
		var breadth = _detail_random.randf_range(0.95, 1.6)
		var stain = _quad(strip, "spilled_wall", Vector3(x, height - 0.28, 0.093), Vector2(breadth, height), Vector2.ONE)
		stain.rotation.z = _detail_random.randf_range(-0.18, 0.18)
		if _ruptures.size() < 6 + wing:
			_open_seam(strip, Vector3(x, height, 0.112), breadth * 0.58, _detail_random.randf_range(0.83, 1.36))
		if _hanging.size() < 2 + wing and width >= 4.2 and index % 2 == 0:
			_hang_bundle(strip, Vector3(x + minf(0.56, span * 0.28), HEIGHT - 0.16, 0.28))


## Compone la abertura, los bordes y los hilos tensos.
func _open_seam(parent: Node3D, at: Vector3, width: float, length: float) -> void:
	var wound = Node3D.new()
	wound.position = at
	wound.rotation.z = _detail_random.randf_range(-0.28, 0.28)
	parent.add_child(wound)
	var left = PackedVector3Array()
	var right = PackedVector3Array()
	var left_lip = PackedVector3Array()
	var right_lip = PackedVector3Array()
	var strips: Array[Array] = []
	var fibers: Array[Array] = []
	var cord: Array[Array] = []
	for index in 15:
		var t = float(index) / 14.0
		var y = (t - 0.5) * length
		var opening = 0.012 + pow(maxf(0.0, sin(PI * t)), 1.18) * width * _detail_random.randf_range(0.24, 0.48)
		var center = sin(t * TAU * 1.12) * width * 0.115
		var lip = opening * _detail_random.randf_range(0.26, 0.57)
		left.append(Vector3(center - opening, y, 0.002))
		right.append(Vector3(center + opening * 0.71, y, 0.002))
		left_lip.append(Vector3(center - opening - lip, y, -0.031 + sin(index * 1.63) * 0.032))
		right_lip.append(Vector3(center + opening * 0.71 + lip, y, -0.020 + cos(index * 2.1) * 0.041))
		if index in [2, 4, 6, 9, 11]:
			var a = left_lip[index] - Vector3(0.028, 0, -0.023)
			var b = right_lip[index] + Vector3(0.025, 0.045 * sin(index + 0.4), 0.021)
			var middle = (a + b) * 0.5 + Vector3(0, -0.085 if index % 2 == 0 else 0.048, 0.043)
			cord.append([a, middle, 0.008 + sin(index) * 0.002])
			cord.append([middle, b, 0.008 + sin(index) * 0.002])
		if index in [0, 14]:
			continue
		for side in [-1.0, 1.0]:
			var edge = left_lip[index] if side < 0.0 else right_lip[index]
			var offset = Vector3(side * _detail_random.randf_range(0.012, 0.11), _detail_random.randf_range(-0.19, 0.105), _detail_random.randf_range(0.011, 0.11))
			fibers.append([edge, edge + offset, _detail_random.randf_range(0.003, 0.010)])
			if index % 2 == 0:
				var from = left[index] if side < 0.0 else right[index]
				var end = from.lerp(-side * Vector3.RIGHT * 0.012, 0.25) + Vector3(0, -0.052, 0.046)
				strips.append([from, end, 0.015 + opening * 0.05])
	_strip(wound, "inside_seam", left, right)
	_strip(wound, "frayed_hem", left_lip, left)
	_strip(wound, "frayed_hem", right, right_lip)
	_batch_strands(wound, "fresh_thread", strips)
	_batch_strands(wound, "frayed_hem", fibers)
	_batch_strands(wound, "dirty_twine", cord)
	var drip = _sphere(wound, "wet", Vector3(0.014, -length * 0.48, 0.009), Vector3(0.014, 0.043, 0.016))
	drip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ruptures.append({"node": wound, "phase": _detail_random.randf_range(0.0, TAU), "rate": _detail_random.randf_range(1.0, 1.8), "drip": drip})


## Añade una pieza suspendida que responde al pulso ambiental.
func _hang_bundle(parent: Node3D, hook: Vector3) -> void:
	var bundle = Node3D.new()
	bundle.position = hook
	parent.add_child(bundle)
	var length = _detail_random.randf_range(0.54, 0.74)
	var coil = _sphere(bundle, "frayed_hem", Vector3(0.03, -length * 0.69, 0.08), Vector3(0.143, length * 0.53, 0.132))
	coil.rotation.z = 0.23
	var bruise = _sphere(bundle, "inside_seam", Vector3(0.089, -length * 0.75, 0.151), Vector3(0.114, length * 0.39, 0.092))
	bruise.rotation.z = 0.31
	var strings: Array[Array] = [[Vector3(-0.11, 0.0, 0.011), Vector3(0.033, -length * 0.19, 0.08), 0.021]]
	for index in 12:
		var angle = index * 1.17
		var y = -length * (0.3 + index * 0.063)
		var edge = Vector3(cos(angle) * 0.068 + 0.044, y, sin(angle) * 0.05 + 0.192)
		strings.append([edge, edge + Vector3(0.046 * cos(angle * 1.4), -0.05, _detail_random.randf_range(-0.03, 0.07)), 0.010])
	_batch_strands(bundle, "dirty_twine", strings)
	_hanging.append({"node": bundle, "phase": _detail_random.randf_range(0.0, TAU)})


## Marca el umbral con hebras y tejido desgarrado.
func _weep_at_threshold(door: Node3D, width: float, is_exit: bool) -> void:
	for side in [-1.0, 1.0]:
		var spread = 0.37 if is_exit else 0.28
		var drip = _quad(door, "spilled_wall", Vector3(width * 0.52 * side, 0.48, 0.212), Vector2(spread, 0.94), Vector2.ONE)
		drip.rotation.z = side * 0.07
	var tear = _quad(door, "spilled_wall", Vector3(-width * 0.17, 0.48, 0.200), Vector2(width * 0.57, 0.86), Vector2.ONE)
	tear.rotation.z = 0.47
	var rips: Array[Array] = []
	for index in range(7):
		var y = 0.21 + index * 0.09
		var x = -width * 0.23 + sin(index * 1.2) * 0.025 + index * 0.020
		var start = Vector3(x, y, 0.19)
		var bent = start + Vector3(0.032, -0.068, 0.027)
		rips.append([start, bent, 0.008])
		rips.append([bent, bent + Vector3(0.048, -0.032, 0.006), 0.005])
	_batch_strands(door, "fresh_thread", rips)


## Genera paños caídos donde cabe la decoración.
func _sagging_ceiling() -> void:
	var forward = Vector3(-sin(yaw), 0, -cos(yaw))
	var at = spawn + forward * 4.3
	if not walkable(at, 0.76):
		return
	var smear = _plane(_body, "spilled_floor", at + Vector3.UP * (HEIGHT - 0.013), Vector2(2.4, 1.23), Vector2.ONE)
	smear.rotation.x = PI
	at.y = HEIGHT - 0.038
	var valance = _face(_body, at, -forward)
	var upper = PackedVector3Array()
	var lower = PackedVector3Array()
	var hems: Array[Array] = []
	var ribbons: Array[Array] = []
	for index in 21:
		var t = float(index) / 20.0
		var x = t * 1.87 - 0.935
		var sag = sin(t * PI) * 0.16
		upper.append(Vector3(x, 0.035, 0.024 + sin(x * 5.4) * 0.037))
		lower.append(Vector3(x, -0.13 - sag - _detail_random.randf() * 0.13, sin(x * 10.7) * 0.046))
		if index == 0:
			continue
		hems.append([lower[index - 1], lower[index], 0.026])
		if index % 3 == 0:
			var end = lower[index] + Vector3(_detail_random.randf_range(-0.11, 0.14), _detail_random.randf_range(-0.26, -0.075), 0.032)
			ribbons.append([lower[index], end, _detail_random.randf_range(0.006, 0.023)])
	_strip(valance, "inside_seam", upper, lower)
	_batch_strands(valance, "frayed_hem", hems)
	_batch_strands(valance, "fresh_thread", ribbons)


## Cose dos bordes de puntos en una superficie de malla.
func _strip(parent: Node3D, material: String, left: PackedVector3Array, right: PackedVector3Array) -> void:
	var cloth = SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	var divisions = float(left.size() - 1)
	for index in left.size() - 1:
		var from = float(index) / divisions
		var to = float(index + 1) / divisions
		var points = [left[index], left[index + 1], right[index], right[index], left[index + 1], right[index + 1]]
		var uv = [Vector2(0, from), Vector2(0, to), Vector2(1, from), Vector2(1, from), Vector2(0, to), Vector2(1, to)]
		for corner in 6:
			cloth.set_uv(uv[corner])
			cloth.add_vertex(points[corner])
	cloth.generate_normals()
	cloth.generate_tangents()
	var surface = _mesh(parent, material, cloth.commit(), Vector3.ZERO)
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Dibuja hilos repetidos con una instancia múltiple.
func _batch_strands(parent: Node3D, material: String, threads: Array[Array]) -> void:
	if threads.is_empty():
		return
	var batch = MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = _strand_mesh
	batch.instance_count = threads.size()
	for index in threads.size():
		var thread = threads[index]
		var from: Vector3 = thread[0]
		var to: Vector3 = thread[1]
		var shift = to - from
		var axis = Basis(Quaternion(Vector3.RIGHT, shift.normalized()))
		axis = axis.scaled_local(Vector3(shift.length() + thread[2] * 0.5, thread[2], thread[2] * 0.88))
		batch.set_instance_transform(index, Transform3D(axis, (to + from) * 0.5))
	var piece = MultiMeshInstance3D.new()
	piece.multimesh = batch
	piece.material_override = _palette[material]
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(piece)


## Monta una lámpara decorativa sin iluminar la planta por sí misma.
func _lamp(at: Array, index: int) -> void:
	var fixture = Node3D.new()
	fixture.position = Vector3(at[0], 2.8, at[1])
	_body.add_child(fixture)
	fixture.rotation.y = 0 if index % 2 == 0 else PI / 2.0
	_box(fixture, "rust", Vector3(0, 0.19, 0), Vector3(0.77, 0.23, 0.45))
	_box(fixture, "velvet", Vector3(0, 0.08, 0), Vector3(0.64, 0.12, 0.34))
	for side in [-1.0, 1.0]:
		_box(fixture, "piping", Vector3(0, 0.012, side * 0.18), Vector3(0.69, 0.061, 0.039))
		_box(fixture, "rust", Vector3(side * 0.285, -0.048, 0), Vector3(0.043, 0.067, 0.38))
	_box(fixture, "transom", Vector3(0, -0.008, 0), Vector3(0.56, 0.037, 0.25))
	var wires: Array[Array] = []
	for side in [-1.0, 1.0]:
		var start = Vector3(side * 0.24, -0.071, -0.15)
		var bend = start + Vector3(side * 0.11, -0.18, 0.041)
		var end = bend + Vector3(-side * 0.04, -0.14 - 0.07 * (index % 2), 0.10)
		wires.append([start, bend, 0.016])
		wires.append([bend, end, 0.011])
	_batch_strands(fixture, "vein", wires)


## Coloca la mesa de la pista o el soporte del ritual actual.
func _console(at: Array, has_note: bool, trial_id: String, lobby: bool) -> void:
	var x = float(at[0]) - 0.34
	var z = float(at[1])
	note = Vector3(x - 0.68, 0.0, z + 0.22)
	key = Vector3(x - 0.68, 0.0, z - 0.31)
	desk = note if trial_id.is_empty() else key
	var table_z = z + 0.43 if trial_id == "seam" else z
	var length = 0.64 if trial_id == "seam" else 1.56
	_obstacle = Rect2(Vector2(x - 0.33, z - 0.78), Vector2(0.66, 1.56))
	_box(_body, "binding", Vector3(x, 0.91, table_z), Vector3(0.66, 0.095, length))
	_box(_body, "velvet", Vector3(x, 0.77, table_z), Vector3(0.56, 0.18, length - 0.10))
	_box(_body, "swatch", Vector3(x - 0.03, 0.964, table_z + 0.04), Vector3(0.53, 0.019, minf(length - 0.12, 0.72)))
	for x_side in [-0.23, 0.23]:
		for z_side in [-1.0, 1.0]:
			_box(_body, "velvet", Vector3(x + x_side, 0.39, table_z + z_side * (length * 0.5 - 0.12)), Vector3(0.072, 0.76, 0.072))
	if has_note:
		for offset in [-0.022, 0.0]:
			var paper = _box(_body, "note", Vector3(x - 0.12 + offset, 0.984 + offset * 0.13, z + 0.22), Vector3(0.25, 0.018, 0.31))
			paper.rotation.y = 0.28 + offset * 2.3
		var mark = _sewn_sign(_body, HotelSignals.object_texture("note"), Color("#664650"), Vector3(x - 0.12, 1.001, z + 0.22), Vector2.ONE * 0.18, 0.03)
		mark.rotation = Vector3(-PI * 0.5, 0.28, 0.0)
	if lobby:
		_box(_body, "ink", Vector3(x - 0.06, 0.994, z), Vector3(0.37, 0.045, 0.36))
		_box(_body, "note", Vector3(x - 0.085, 1.025, z), Vector3(0.285, 0.022, 0.30))
	if not trial_id.is_empty():
		_trial(x, z, trial_id)


## Construye la estación interactiva que corresponde al identificador de prueba.
func _trial(x: float, z: float, id: String) -> void:
	var station = _face(_body, Vector3(x + 0.07, 0.0, z - 0.30), Vector3.LEFT)
	var token = _face(station, Vector3(0, 1.32, 0.24), Vector3.BACK)
	_ring(token, "thread", Vector3(0, 0.08, 0), 0.042, 0.01)
	_box(token, "thread", Vector3(0.004, 0, 0), Vector3(0.025, 0.106, 0.019))
	_box(token, "thread", Vector3(0.027, -0.045, 0), Vector3(0.049, 0.02, 0.019))
	token.visible = false
	match id:
		"knots":
			_box(station, "velvet", Vector3(0, 1.37, 0.032), Vector3(0.91, 0.75, 0.095))
			var hollow = _sphere(station, "seam", Vector3(0, 1.345, 0.102), Vector3(0.37, 0.11, 0.06))
			_sphere(station, "membrane", Vector3(0, 1.435, 0.141), Vector3(0.37, 0.05, 0.057))
			_sphere(station, "membrane", Vector3(0, 1.254, 0.141), Vector3(0.37, 0.05, 0.067))
			var knots: Array[MeshInstance3D] = []
			for index in 3:
				var side = (index - 1) * 0.26
				var knot = _ring(station, "thread", Vector3(side, 1.36, 0.205), 0.038, 0.009)
				knot.rotation.z = 0.45 + index * 0.64
				knots.append(knot)
				_box(station, "vein", Vector3(side, 1.21, 0.125), Vector3(0.014, 0.19, 0.016)).rotation.z = side * 0.37
				_label(station, str(index + 1), Vector3(side, 1.51, 0.183), Color("#c7a782"))
			_stitches(station, Vector3(-0.44, 1.73, 0.096), Vector3(0.44, 1.73, 0.096), 0.081)
			# La firma puede volver a un nudo ya usado. Los tres permanecen hasta que cede el tapiz.
			_trial_callback = func(progress: float) -> void:
				for knot in knots:
					knot.visible = progress < 0.999
				hollow.scale.y = 0.11 + 0.04 * progress
				token.visible = progress >= 0.999
			_trial_signal_callback = func(phase: String, selected: String) -> void:
				for index in knots.size():
					var knot = knots[index]
					var raised = phase == "show" and selected == str(index + 1)
					knot.position.z = 0.281 if raised else 0.205
					knot.scale = Vector3.ONE * (1.52 if raised else 1.0)
					knot.material_override = _palette.note if raised else _palette.thread
		"roller":
			for side in [-1.0, 1.0]:
				_box(station, "rust", Vector3(side * 0.39, 1.16, 0.056), Vector3(0.12, 0.48, 0.31))
			var rollers: Array[MeshInstance3D] = []
			for height in [1.13, 1.32]:
				var roller = CylinderMesh.new()
				roller.height = 0.73
				roller.top_radius = 0.092
				roller.bottom_radius = 0.092
				roller.radial_segments = 14
				var cylinder = _mesh(station, "rust", roller, Vector3(0, height, 0.105))
				cylinder.rotation.z = PI * 0.5
				rollers.append(cylinder)
				_sphere(cylinder, "membrane", Vector3(0.068, 0.0, 0.067), Vector3(0.025, 0.025, 0.025))
			var fabric = _quad(station, "stainedLinen", Vector3(0, 1.02, 0.224), Vector2(0.58, 0.49), Vector2.ONE)
			var strike_mark = _box(station, "guide_thread", Vector3(0, 1.51, 0.174), Vector3(0.135, 0.043, 0.043))
			strike_mark.visible = false
			token.position.y = 0.92
			_trial_callback = func(progress: float) -> void:
				fabric.position.y = 1.02 - progress * 0.22
				rollers[0].rotation.x = progress * TAU * 1.75
				rollers[1].rotation.x = -progress * TAU * 1.75
				token.visible = progress >= 0.999
			# El golpe real levanta el rodillo superior. El rebote rojo solo lo desplaza un poco.
			_trial_signal_callback = func(phase: String, _selected: String) -> void:
				strike_mark.visible = phase in ["pull", "decoy"]
				strike_mark.material_override = _palette.guide_thread if phase == "pull" else _palette.vein
				rollers[1].position.y = 1.364 if phase == "pull" else 1.327 if phase == "decoy" else 1.32
		"seam":
			for side in [-1.0, 1.0]:
				_box(station, "rust", Vector3(side * 0.31, 0.45, -0.19), Vector3(0.07, 0.80, 0.10))
				_box(station, "binding", Vector3(side * 0.31, 0.45, 0.33), Vector3(0.078, 0.8, 0.10))
				_sphere(station, "velvet", Vector3(side * 0.34, 0.87, 0.12), Vector3(0.09, 0.095, 0.3))
			_box(station, "binding", Vector3(0, 0.61, 0.11), Vector3(0.69, 0.2, 0.6))
			_sphere(station, "stainedLinen", Vector3(0, 0.73, 0.092), Vector3(0.34, 0.10, 0.32))
			_sphere(station, "velvet", Vector3(0, 1.23, -0.175), Vector3(0.378, 0.62, 0.147))
			var hollow = _sphere(station, "seam", Vector3(0, 1.23, -0.013), Vector3(0.125, 0.39, 0.052))
			var left = _sphere(station, "membrane", Vector3(-0.071, 1.24, 0.027), Vector3(0.055, 0.40, 0.05))
			var right = _sphere(station, "membrane", Vector3(0.071, 1.24, 0.027), Vector3(0.055, 0.40, 0.05))
			for index in 9:
				var fiber = _sphere(station, "thread", Vector3(sin(index * 2.17) * 0.056, 0.94 + index * 0.066, 0.057), Vector3(0.022, 0.038, 0.017))
				fiber.rotation.z = sin(index * 1.67)
			token.position.y = 1.23
			var seam_pose = {"progress": 0.0, "pressure": 0.0}
			var apply_pose = func() -> void:
				var progress: float = seam_pose.progress
				var pressure: float = seam_pose.pressure
				hollow.scale.x = 0.125 + progress * 0.065 - pressure * 0.052
				left.position.x = -0.071 - progress * 0.091 + pressure * 0.036
				right.position.x = 0.071 + progress * 0.091 - pressure * 0.036
				left.scale.z = 0.05 + pressure * 0.05
				right.scale.z = left.scale.z
				token.visible = progress >= 0.999
			_trial_callback = func(progress: float) -> void:
				seam_pose.progress = progress
				apply_pose.call()
			# La tela anuncia el cierre al hincharse e invade después la abertura.
			_trial_signal_callback = func(phase: String, _selected: String) -> void:
				seam_pose.pressure = 0.53 if phase == "warning" else 1.0 if phase == "pulse" else 0.0
				apply_pose.call()


## Elige un punto del archivo accesible y separado de los objetivos principales.
func _place_archive(run: Dictionary, variant: int, wing: int, lobby: bool) -> void:
	var candidates: Array[Vector3] = []
	anchors.append(spawn)
	for door in doors:
		anchors.append(door.position)
	for cell in cells:
		if (absi(cell.x) + absi(cell.y)) % 2 != 0:
			continue
		var point = cell_center(cell)
		if not walkable(point, 0.32):
			continue
		anchors.append(point)
		var distance = point.distance_to(spawn)
		if absf(point.x - spawn.x) <= 1.0 or distance < 4.0 or distance > 10.0 or point.distance_to(note) <= 3.0:
			continue
		if doors.any(func(door: Dictionary) -> bool: return point.distance_to(door.position) < 1.9):
			continue
		candidates.append(point)
	if candidates.is_empty():
		candidates = anchors
	archive = candidates[posmod(variant * 3 + wing + 4, candidates.size())]
	_folder = _face(_body, archive, Vector3.BACK)
	_folder.rotation.y = variant * 0.71
	_box(_folder, "swatch", Vector3(0, 0.034, 0), Vector3(0.32, 0.049, 0.43))
	_box(_folder, "note", Vector3(-0.018, 0.061, -0.022), Vector3(0.25, 0.014, 0.31))
	var archive_symbol = _sewn_sign(_folder, HotelSignals.object_texture("archive"), Color("#615362"), Vector3(-0.018, 0.071, -0.022), Vector2.ONE * 0.18, 0.03)
	archive_symbol.rotation.x = -PI * 0.5
	var entries: Array = run.get("archive", {}).get("entries", [])
	var ids = ["registro-de-turno", "parte-del-apagon", "orden-de-evacuacion"]
	var archive_wing = wing + int(run.get("phase", "") == "key")
	_folder.visible = not lobby and archive_wing < ids.size()
	if _folder.visible:
		_folder.visible = not entries.any(func(entry) -> bool: return entry is Dictionary and entry.get("id") == ids[archive_wing])


## Materializa el repuesto y la estación ECO en los ramales.
func _place_landmarks(extensions: Array, wing: int, variant: int) -> void:
	var forbidden: Array[Vector3] = [note, archive]
	for door in doors:
		forbidden.append(door.position)
	var battery_site = _wall_site(extensions, forbidden, 7.8 + wing * 0.6)
	if not battery_site.is_empty():
		var id := "wing-%d" % wing
		var spot: Vector3 = battery_site.point
		var box := _face(_body, spot - battery_site.facing * 0.36, battery_site.facing)
		box.name = "BateriaDeTela"
		_box(box, "ink", Vector3(0, 0.68, 0), Vector3(0.78, 0.66, 0.16))
		_box(box, "guide_thread", Vector3(0, 0.66, 0.086), Vector3(0.68, 0.25, 0.07))
		_box(box, "swatch", Vector3(0, 0.50, 0.119), Vector3(0.65, 0.073, 0.23))
		var battery_case := _face(box, Vector3(0.09, 0.65, 0.185), Vector3.BACK)
		battery_case.rotation.z = -0.18
		_box(battery_case, "stainedLinen", Vector3.ZERO, Vector3(0.27, 0.12, 0.14))
		_box(battery_case, "thread", Vector3(0.14, 0, 0), Vector3(0.035, 0.067, 0.074))
		_box(battery_case, "guide_thread", Vector3(-0.09, 0, 0.072), Vector3(0.030, 0.095, 0.014))
		_box(battery_case, "ink", Vector3(-0.044, 0, 0.074), Vector3(0.037, 0.014, 0.017))
		_box(battery_case, "ink", Vector3(0.053, 0, 0.074), Vector3(0.047, 0.014, 0.017))
		_box(battery_case, "ink", Vector3(0.053, 0, 0.075), Vector3(0.015, 0.048, 0.017))
		_stitches(box, Vector3(-0.31, 0.54, 0.142), Vector3(0.31, 0.54, 0.142), 0.09)
		_sewn_sign(battery_case, HotelSignals.object_texture("battery"), HotelSignals.object_color("battery"),
			Vector3(-0.125, 0.246, -0.09), Vector2.ONE * 0.29)
		_battery_models[id] = battery_case
		battery_spots.append({"id": id, "position": spot})
		forbidden.append(spot)
	var echo_site = _wall_site(extensions, forbidden, 10.9 + variant * 0.29)
	if not echo_site.is_empty():
		echo_position = echo_site.point
		_echo_model = _face(_body, echo_position - echo_site.facing * 0.38, echo_site.facing)
		_echo_model.name = "EstacionDeEco"
		_box(_echo_model, "ink", Vector3(0, 1.09, 0), Vector3(0.85, 0.86, 0.16))
		_box(_echo_model, "stainedLinen", Vector3(0, 1.09, 0.086), Vector3(0.68, 0.69, 0.047))
		_box(_echo_model, "binding", Vector3(0, 0.69, 0.15), Vector3(0.83, 0.073, 0.31))
		_stitches(_echo_model, Vector3(-0.33, 0.78, 0.118), Vector3(0.33, 0.78, 0.118), 0.076)
		for side in [-1.0, 1.0]:
			var spool := Vector3(side * 0.15, 1.10, 0.12)
			var ring := _ring(_echo_model, "guide_thread", spool, 0.079, 0.020)
			ring.rotation.x = PI * 0.5
			_sphere(_echo_model, "piping", spool + Vector3.FORWARD * -0.031, Vector3(0.028, 0.028, 0.028))
		var lead: Array[Array] = [
			[Vector3(-0.16, 1.02, 0.15), Vector3(0.03, 0.91, 0.15), 0.018],
			[Vector3(0.03, 0.91, 0.15), Vector3(0.16, 1.03, 0.15), 0.018],
			[Vector3(0.16, 1.03, 0.15), Vector3(0.29, 0.83, 0.17), 0.016],
		]
		_batch_strands(_echo_model, "fresh_thread", lead)
		_box(_echo_model, "ink", Vector3(0, 1.37, 0.115), Vector3(0.36, 0.19, 0.022))
		_sewn_sign(_echo_model, HotelSignals.object_texture("echo"), HotelSignals.object_color("echo"),
			Vector3(0, 1.37, 0.127), Vector2.ONE * 0.285)


## Busca un punto de pared alcanzable con espacio para la interacción.
func _wall_site(extensions: Array, forbidden: Array[Vector3], desired_range: float) -> Dictionary:
	var best := {}
	var best_score := -INF
	for cell in cells:
		var point := cell_center(cell)
		var distance := point.distance_to(spawn)
		if distance < 3.0 or not walkable(point, 0.31):
			continue
		if forbidden.any(func(other: Vector3) -> bool: return point.distance_squared_to(other) < 4.0):
			continue
		var preferred := false
		for patch in extensions:
			if point.x > patch[0] and point.x < patch[1] and point.z > patch[2] and point.z < patch[3]:
				preferred = true
				break
		var score := (4.9 if preferred else 0.0) - absf(distance - desired_range)
		if score <= best_score:
			continue
		for direction in NEIGHBORS:
			if not _floor.has(cell + direction):
				best = {"point": point, "facing": Vector3(-direction.x, 0.0, -direction.y)}
				best_score = score
				break
	return best


## Distribuye rastros visuales por el recorrido.
func _traces(wing: int) -> void:
	var pools = 0
	for cell in cells:
		var point = cell_center(cell)
		if not walkable(point, 0.4):
			continue
		if pools < 8 + wing and _rng.randf() < 0.11:
			var size = Vector2(_rng.randf_range(0.80, 1.34), _rng.randf_range(0.43, 1.01))
			var patch = _plane(_body, "puddle", point + Vector3.UP * (0.024 + pools * 0.0007), size, Vector2.ONE)
			patch.rotation.y = _rng.randf() * TAU
			_wet_cells[cell] = true
			pools += 1
		elif _rng.randf() < 0.055:
			var drift = point + Vector3(_rng.randf_range(-0.2, 0.2), 0.026, _rng.randf_range(-0.2, 0.2))
			var cloth = _box(_body, "swatch", drift, Vector3(0.18, 0.018, 0.12))
			cloth.rotation.y = _rng.randf() * TAU


## Une manchas y remiendos de suelo para orientar al jugador.
func _stained_trail(wing: int) -> void:
	var forward = Vector3(-sin(yaw), 0, -cos(yaw))
	var side = forward.cross(Vector3.UP)
	var fibers: Array[Array] = []
	var cloth = _detail_random.randf_range(-0.16, 0.34)
	for index in 5 + wing:
		var at = spawn + forward * (2.0 + index * 0.71) + side * (sin(index * 0.66 + 1.1) * 0.43 + cloth)
		if not walkable(at, 0.38):
			continue
		at.y = 0.039 + index * 0.0005
		var coverage = Vector2(0.72 + _detail_random.randf() * 0.75, 0.89 + _detail_random.randf() * (0.55 + wing * 0.2))
		var smear = _plane(_body, "spilled_floor", at, coverage, Vector2.ONE)
		smear.rotation.y = yaw + _detail_random.randf_range(-0.53, 0.53)
		for strand in 5:
			var from = at + side * _detail_random.randf_range(-0.32, 0.32) + forward * _detail_random.randf_range(-0.4, 0.4)
			var end = from + forward * _detail_random.randf_range(0.08, 0.23) + side * _detail_random.randf_range(-0.15, 0.16)
			end.y = at.y + 0.012
			fibers.append([from, end, _detail_random.randf_range(0.004, 0.013)])
	_batch_strands(_body, "fresh_thread", fibers)


## Prepara un lote de mallas de insectos para reducir llamadas de dibujo.
func _build_swarm(bounds: Rect2) -> void:
	for door in doors:
		var normal: Vector3 = door.normal
		var side = Vector3(normal.z, 0, -normal.x)
		for index in 7:
			var origin = door.position - normal * 0.38 + side * (index - 3) * 0.09
			_insects.append({
				"origin": origin + Vector3.UP * 0.038, "normal": normal, "side": side,
				"phase": _rng.randf() * 8.0, "size": _rng.randf_range(0.045, 0.080), "drift": _rng.randf_range(-0.405, 0.405),
			})
	_swarm = MultiMeshInstance3D.new()
	var shape = MultiMesh.new()
	var insect_mesh = PlaneMesh.new()
	insect_mesh.size = Vector2.ONE
	shape.transform_format = MultiMesh.TRANSFORM_3D
	shape.mesh = insect_mesh
	shape.instance_count = _insects.size()
	shape.custom_aabb = AABB(Vector3(bounds.position.x, 0, bounds.position.y), Vector3(bounds.size.x, 0.2, bounds.size.y))
	_swarm.multimesh = shape
	_swarm.material_override = _palette.bug
	_swarm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.add_child(_swarm)


## Carga materiales que se reutilizan aunque cambie el plano.
func _make_palette() -> void:
	_palette.clear()
	_texture_variants.clear()
	_thread_mesh.size = Vector3(0.066, 0.012, 0.015)
	_strand_mesh.size = Vector3.ONE
	_sphere_shape.radius = 1.0
	_sphere_shape.height = 2.0
	_sphere_shape.radial_segments = 12
	_sphere_shape.rings = 6
	_weave_normal = _woven_roughness()
	_palette.wallpaper = _material("wallpaper", Color.WHITE, 0.91)
	_palette.velvet = _material("velvet", Color("#edc5c7"), 0.91)
	_palette.lining = _material("lining", Color("#d7a6aa"), 0.85)
	_palette.tile = _material("tile", Color.WHITE, 0.65)
	_palette.carpet = _material("carpet", Color.WHITE, 0.93)
	var wall_tints = [Color("#ebc1a0"), Color("#e3aebe"), Color("#9ac9c1"), Color("#c4d1a5")]
	var carpet_tints = [Color("#e4bf91"), Color("#dba3ba"), Color("#82b9ae"), Color("#c2cf94")]
	var cloth_tints = [Color("#85674e"), Color("#85516c"), Color("#446960"), Color("#596b3f")]
	for wing in 4:
		_palette["wallpaper-wing-%d" % wing] = _material("wallpaper", wall_tints[wing], 0.91)
		_palette["carpet-wing-%d" % wing] = _material("carpet", carpet_tints[wing], 0.93)
		_palette["cloth-wing-%d" % wing] = _material("lining", cloth_tints[wing], 0.90)
	_palette.ceiling = _material("ceiling", Color("#a69eac"), 0.86)
	_palette.binding = _material("binding", Color("#614250"), 0.93)
	_palette.piping = _material("piping", Color("#9d7270"), 0.86)
	_palette.ink = _material("understitch", Color("#352836"), 0.88)
	_palette.note = _material("note", Color("#ffe7b9"), 0.93)
	_palette.thread = _material("thread", Color("#d3aa8a"), 0.81)
	_palette.swatch = _material("swatch", Color("#98a692"), 0.93)
	_palette.painting = _material("painting", Color.WHITE, 0.71)
	_palette.portrait = _material("portrait", Color.WHITE, 0.76)
	_palette.rust = _material("rust", Color("#876251"), 0.64, 0.25)
	_palette.transom = _material("transom", Color("#afa982"), 0.42)
	_palette.membrane = _material("membrane", Color("#a3565c"), 0.38)
	_palette.stainedLinen = _material("stainedLinen", Color("#cbb591"), 0.74)
	_palette.seam = _material("understitch", Color("#38212b"), 0.44)
	_palette.vein = _material("ceiling", Color("#73434a"), 0.43)
	_palette.wet = _material("", Color("#641e36"), 0.19)
	_palette.wet.clearcoat_enabled = true
	_palette.wet.clearcoat = 0.79
	_palette.wet.clearcoat_roughness = 0.13
	_palette.inside_seam = _material("membrane", Color("#58203a"), 0.62)
	_palette.inside_seam.metallic_specular = 0.23
	_palette.frayed_hem = _material("stainedLinen", Color("#db878c"), 0.76)
	_palette.frayed_hem.metallic_specular = 0.29
	_palette.fresh_thread = _material("thread", Color("#e47380"), 0.45)
	_palette.dirty_twine = _material("thread", Color("#cfaa99"), 0.68)
	_palette.guide_thread = _material("stainedLinen", Color("#9eac94"), 0.87)
	_palette.spilled_wall = _stain(true)
	_palette.spilled_floor = _stain(false)
	_palette.puddle = _material("puddle", Color(0.49, 0.44, 0.36, 0.79), 0.20)
	_palette.puddle.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_palette.bug = _material("bug", Color.WHITE, 0.73)
	_palette.bug.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_palette.bug.alpha_scissor_threshold = 0.24


## Construye una superficie con textura, rugosidad y relieve ajustables.
func _material(key_name: String, color: Color, roughness: float, metallic: float = 0.0) -> StandardMaterial3D:
	var mat = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var texture_path = WEAVE + key_name + ".png"
	if not key_name.is_empty() and ResourceLoader.exists(texture_path):
		mat.albedo_texture = load(texture_path)
	elif not key_name.is_empty() and ResourceLoader.exists(WEAVE + "felt.png"):
		mat.albedo_texture = load(WEAVE + "felt.png")
	if key_name in ["wallpaper", "velvet", "lining", "carpet", "ceiling", "stainedLinen", "binding", "membrane"]:
		mat.normal_enabled = true
		mat.normal_texture = _weave_normal
		mat.normal_scale = 0.49 if key_name in ["wallpaper", "lining", "carpet"] else 0.34
	return mat


## Genera la variación de relieve propia del tejido.
func _woven_roughness() -> ImageTexture:
	const SIZE = 128
	var image = Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for y in SIZE:
		var angle_y = y * TAU / 8.0
		for x in SIZE:
			var angle_x = x * TAU / 8.0
			var nx = cos(angle_x) * (0.19 + cos(angle_y * 0.5) * 0.09) + cos(angle_x * 2.0) * 0.032
			var ny = sin(angle_y) * (0.18 + sin(angle_x * 0.5) * 0.08) + sin(angle_y * 2.0) * 0.033
			var normal = Vector3(nx, ny, 1.0).normalized()
			image.set_pixel(x, y, Color(normal.x * 0.5 + 0.5, normal.y * 0.5 + 0.5, normal.z * 0.5 + 0.5))
	image.generate_mipmaps(true)
	return ImageTexture.create_from_image(image)


## Genera y reutiliza manchas para paredes o suelo.
func _stain(is_wall: bool) -> StandardMaterial3D:
	const SIZE = 128
	const CURD = Color("#6d2335")
	const SOAKED = Color("#451121")
	const SHEEN = Color("#7c3a44")
	var noise = FastNoiseLite.new()
	noise.seed = 1457 if is_wall else 6392
	noise.frequency = 0.085
	noise.fractal_octaves = 3
	var image = Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y in SIZE:
		var vertical = float(y) * 2.0 / (SIZE - 1) - 1.0
		for x in SIZE:
			var horizontal = float(x) * 2.0 / (SIZE - 1) - 1.0
			var clots = noise.get_noise_2d(x, y)
			var edge = Vector2(horizontal, vertical).length()
			var pattern = 1.0 - edge * 0.99 + clots * 0.67
			if is_wall:
				var spread = 0.24 + exp(-pow(vertical * 2.1 + 0.72, 2)) * 0.69
				var seam = horizontal + 0.08 * sin(vertical * 7.0) + 0.044 * cos(vertical * 21.0)
				var drop = sin(x * 0.56) * 0.2 + cos(x * 0.28 + sin(vertical * 2.1)) * 0.27
				pattern = 1.0 - absf(seam) / spread * 0.84 - absf(vertical + 0.18) * 0.35 + clots * 0.53 + drop * maxf(0, vertical) * 0.95
			var frame = 1.0 - smoothstep(0.68, 0.98, maxf(absf(horizontal), absf(vertical)))
			var coverage = smoothstep(0.085, 0.63, pattern) * frame
			var color = SOAKED.lerp(CURD, smoothstep(-0.23, 0.30, clots))
			color = color.lerp(SHEEN, smoothstep(0.30, 0.52, clots))
			color.a = coverage * (0.69 + 0.30 * smoothstep(0.40, 0.88, pattern))
			image.set_pixel(x, y, color)
	image.generate_mipmaps()
	var mat = _material("", Color.WHITE, 0.32 if is_wall else 0.19)
	mat.albedo_texture = ImageTexture.create_from_image(image)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.clearcoat_enabled = true
	mat.clearcoat = 0.62
	mat.clearcoat_roughness = 0.17
	return mat


## Obtiene una variante de material con la escala de textura adecuada.
func _repeated(key_name: String, repeat: Vector2) -> StandardMaterial3D:
	if repeat.is_equal_approx(Vector2.ONE):
		return _palette[key_name]
	var cache_key = "%s:%d,%d" % [key_name, roundi(repeat.x * 50), roundi(repeat.y * 50)]
	if not _texture_variants.has(cache_key):
		var material: StandardMaterial3D = _palette[key_name].duplicate()
		material.uv1_scale = Vector3(repeat.x, repeat.y, 1)
		_texture_variants[cache_key] = material
	return _texture_variants[cache_key]


## Orienta un objeto de utilería según la normal de la pared.
func _face(parent: Node3D, position_at: Vector3, normal: Vector3) -> Node3D:
	var result = Node3D.new()
	result.position = position_at
	result.rotation.y = atan2(normal.x, normal.z)
	parent.add_child(result)
	return result


## Instancia una malla con su material en el nodo padre indicado.
func _mesh(parent: Node3D, color: String, shape: Mesh, at: Vector3) -> MeshInstance3D:
	var node = MeshInstance3D.new()
	node.mesh = shape
	node.material_override = _palette[color]
	node.position = at
	parent.add_child(node)
	return node


## Escala la caja compartida con el tamaño solicitado.
func _box(parent: Node3D, color: String, at: Vector3, size: Vector3) -> MeshInstance3D:
	if not _box_shapes.has(size):
		var shape := BoxMesh.new()
		shape.size = size
		_box_shapes[size] = shape
	var piece := _mesh(parent, color, _box_shapes[size], at)
	if minf(size.x, minf(size.y, size.z)) < 0.026 and maxf(size.x, maxf(size.y, size.z)) < 0.42:
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return piece


## Monta una superficie vertical con su repetición de textura.
func _quad(parent: Node3D, color: String, at: Vector3, size: Vector2, repeat: Vector2) -> MeshInstance3D:
	var mesh = QuadMesh.new()
	mesh.size = size
	var node = _mesh(parent, color, mesh, at)
	node.material_override = _repeated(color, repeat)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


## Monta una superficie horizontal con su repetición de textura.
func _plane(parent: Node3D, color: String, at: Vector3, size: Vector2, repeat: Vector2) -> MeshInstance3D:
	var mesh = PlaneMesh.new()
	mesh.size = size
	var node = _mesh(parent, color, mesh, at)
	node.material_override = _repeated(color, repeat)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


## Reutiliza la malla redonda y escala sus radios.
func _sphere(parent: Node3D, color: String, at: Vector3, radius: Vector3) -> MeshInstance3D:
	var node = _mesh(parent, color, _sphere_shape, at)
	node.scale = radius
	return node


## Dibuja un anillo decorativo de tela.
func _ring(parent: Node3D, color: String, at: Vector3, radius: float, thickness: float) -> MeshInstance3D:
	var shape = TorusMesh.new()
	shape.inner_radius = radius - thickness
	shape.outer_radius = radius + thickness
	shape.rings = 16
	shape.ring_segments = 7
	var ring = _mesh(parent, color, shape, at)
	ring.rotation.x = PI * 0.5
	return ring


## Reutiliza el mismo pictograma del HUD como bordado con una emisión tenue
## que refleja el punto de atención sin lanzar luz sobre el hotel.
func _sewn_sign(parent: Node3D, texture: Texture2D, tint: Color, at: Vector3,
		size: Vector2, glow: float = 0.17) -> MeshInstance3D:
	var material_key = "%d:%s:%.2f" % [texture.get_instance_id(), tint.to_html(), glow]
	if not _sign_materials.has(material_key):
		var cloth = StandardMaterial3D.new()
		cloth.albedo_texture = texture
		cloth.albedo_color = tint.darkened(0.2)
		cloth.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		cloth.alpha_scissor_threshold = 0.38
		cloth.roughness = 0.95
		cloth.metallic_specular = 0.12
		cloth.emission_enabled = true
		cloth.emission = tint
		cloth.emission_energy_multiplier = glow
		_sign_materials[material_key] = cloth
	var sign = MeshInstance3D.new()
	sign.mesh = _sign_mesh
	sign.material_override = _sign_materials[material_key]
	sign.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sign.position = at
	sign.scale = Vector3(size.x, size.y, 1.0)
	parent.add_child(sign)
	return sign


## Añade texto tridimensional a una puerta o indicador.
func _label(parent: Node3D, title: String, at: Vector3, color: Color) -> void:
	var label = Label3D.new()
	label.text = title
	label.font_size = 48
	label.modulate = color
	label.outline_size = 0
	label.pixel_size = 0.0035
	label.shaded = true
	label.position = at
	parent.add_child(label)


## Agrupa puntadas de tamaño y separación constantes.
func _stitches(parent: Node3D, from: Vector3, to: Vector3, spacing: float) -> void:
	var distance = from.distance_to(to)
	var count = floori(distance / spacing)
	if count <= 0:
		return
	var shape = MultiMesh.new()
	shape.transform_format = MultiMesh.TRANSFORM_3D
	shape.mesh = _thread_mesh
	shape.instance_count = count
	var angle = atan2(to.y - from.y, to.x - from.x)
	for index in count:
		var point = from.lerp(to, (float(index) + 0.5) / count)
		var basis = Basis(Vector3.BACK, angle + sin(index * 2.97) * 0.32)
		shape.set_instance_transform(index, Transform3D(basis, point))
	var stitches = MultiMeshInstance3D.new()
	stitches.multimesh = shape
	stitches.material_override = _palette.thread
	stitches.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(stitches)
