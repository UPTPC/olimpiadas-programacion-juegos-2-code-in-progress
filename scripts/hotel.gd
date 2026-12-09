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
