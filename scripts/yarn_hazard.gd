extends Node3D
## Proyectil y enredo jugables. La IA decide el lanzamiento y este nodo resuelve el impacto.

const WEAVE = preload("res://assets/textures/velvet.png")
const SPEED = 14.0
const IMPACT_RADIUS = 0.42
const LIMIT = 1.8
const COOLDOWN = 0.48

var sequence: Array[String] = []
var step = 0
var time_left = 0.0
var duration = 0.0
var active = false
var _turn_lock = 0.0
var _ball: Node3D
var _velocity = Vector3.ZERO
var _flight = 0.0
var _random = RandomNumberGenerator.new()

func _ready() -> void:
	_random.randomize()
	_ball = Node3D.new()
	_ball.name = "BolaDeEstambre"
	add_child(_ball)
	var wool = StandardMaterial3D.new()
	wool.albedo_texture = WEAVE
	wool.albedo_color = Color("#a0424d")
	wool.roughness = 0.98
	var sphere = SphereMesh.new()
	sphere.radius = 0.112
	sphere.height = 0.224
	sphere.radial_segments = 14
	sphere.rings = 8
	_visual(sphere, wool)
	var strand = TorusMesh.new()
	strand.inner_radius = 0.108
	strand.outer_radius = 0.123
	strand.rings = 14
	strand.ring_segments = 7
	var twine = wool.duplicate()
	twine.albedo_color = Color("#daa294")
	for band in range(4):
		_visual(strand, twine).rotation = Vector3(band * 0.64, band * 0.74, band * 0.95)
	_ball.hide()

## La mira se fija al soltar el ovillo. El jugador puede apartarse o cubrirse con una pared.
func launch(origin: Vector3, target: Vector3) -> void:
	if _ball.visible or active:
		return
	_ball.position = origin
	_ball.show()
	_flight = 0.0
	var difference = target - origin
	var travel = maxf(difference.length() / SPEED, 0.13)
	_velocity = difference / travel + Vector3.UP * 3.4 * travel

func update(delta: float, player: Vector3, hotel: Node3D, hard: bool) -> String:
	if active:
		_turn_lock = maxf(0.0, _turn_lock - delta)
		time_left = maxf(0.0, time_left - delta)
		if time_left <= 0.0:
			_clear_entanglement()
			return "expired"
	if not _ball.visible:
		return ""
	_flight += delta
	var next = _ball.position + _velocity * delta
	var current_floor = Vector3(_ball.position.x, 0.0, _ball.position.z)
	var next_floor = Vector3(next.x, 0.0, next.z)
	if _flight >= LIMIT or next.y < 0.1 or not hotel.clear_path(current_floor, next_floor):
		_ball.hide()
		return "blocked"
	# Comprobación del tramo completo, incluso si un fotograma es más lento.
	var player_chest = player + Vector3.UP * 1.11
	if Geometry3D.get_closest_point_to_segment(player_chest, _ball.position, next).distance_squared_to(player_chest) < IMPACT_RADIUS * IMPACT_RADIUS:
		_ball.hide()
		_begin(hard)
		return "hit"
	_ball.position = next
	_ball.rotate_x(delta * 11.0)
	_ball.rotate_z(delta * 13.0)
	_velocity.y -= delta * 6.8
	return ""

func _begin(hard: bool) -> void:
	sequence.clear()
	var count = 6 if hard else 5
	while sequence.size() < count:
		var key = str(_random.randi_range(1, 3))
		if sequence.is_empty() or key != sequence.back():
			sequence.append(key)
	step = 0
	duration = 6.7 if hard else 8.0
	time_left = duration
	active = true
	_turn_lock = COOLDOWN

## Pulsar una cifra correcta avanza un paso. Un error desenrolla el último nudo y consume algo de tiempo.
func press(key: String) -> String:
	if not active or _turn_lock > 0.0:
		return ""
	if sequence[step] != key:
		step = maxi(0, step - 1)
		time_left = maxf(0.0, time_left - 0.65)
		_turn_lock = 0.13
		return "wrong"
	step += 1
	if step >= sequence.size():
		_clear_entanglement()
		return "escaped"
	return "correct"

func reset() -> void:
	_ball.hide()
	_clear_entanglement()

func _clear_entanglement() -> void:
	active = false
	sequence.clear()
	step = 0
	time_left = 0.0

func _visual(mesh: Mesh, material: Material) -> MeshInstance3D:
	var instance = MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ball.add_child(instance)
	return instance
