@tool
extends Node3D

# Controla la percepción, la navegación y las poses de La Descosida. La escena
# recibe eventos del ataque para resolver proyectil y controles por separado.
const SOUNDS = {
	"walk": [5.05, 1.0, 3.4, "inspect"], "run": [12.5, 2.0, 5.4, "chase"],
	"door": [12.5, 2.6, 6.7, "chase"], "breath": [6.6, 0.89, 3.1, "inspect"],
	"touch": [4.0, 0.67, 2.5, "inspect"], "clatter": [7.0, 1.85, 4.9, "chase"]
}
const SPEED = {"patrol": 0.87, "inspect": 1.15, "search": 1.03, "chase": 1.48, "pursuit": 2.17, "retreat": 2.42}
const ARRIVAL = 0.38
const SEARCH_MEMORY = 8.0
const GRAB = 0.18
const LEFT_TEAR = 0.43
const RIGHT_TEAR = 0.53
const BITE = 0.74
const CAPTURE_DURATION = 4.50
const THROW_MIN = 5.5
const THROW_MAX = 14.5
const ILLUSION_LIFETIME = 1.84

# Una pareja de texturas basta para el enemigo, sus señuelos y la vista previa.
static var _shared_weave: Array[ImageTexture] = []

var mode = "patrol"
var tactic = ""
var moving = false
var grace = 0.0
var clock = 0.0
var _hotel: Node3D
var _anchors: Array[Vector3] = []
var _hard = false
var _progress = 0
var _relief = 0
var _sound = {}
var _steps = {}
var _sweep = {}
var _checked: Dictionary = {}
var _patrol_recent: Array[Vector3] = []
var _patrol_goal: Variant = null
var _watched_at = -INF
var _distracted = false
var _route: Array[Vector3] = []
var _planned_goal: Variant = null
var _replan_at = 0.0
var _route_visible = false
var _route_origin = Vector3.ZERO
var _route_goal: Variant = null
var _random = RandomNumberGenerator.new()

# Última posición que pudo percibir y temporizadores de acecho y distracción.
var _seen_point = Vector3.ZERO
var _seen_heading = Vector3.ZERO
var _seen_until = -INF
var _perceive_at = 0.0
var _sees_player = false
var _flank: Variant = null
var _flank_at = 0.0
var _front_watch = 0.0
var _throw_at = -INF
var _windup_start = 0.0
var _windup_end = -INF
var _windup_ball: Node3D
var _cover_until = -INF
var _cover: Variant = null
var _illusion_at = -INF
var _illusion_started = -INF
var _illusion: Node3D
var _illusion_head: Node3D
var _illusion_ink: StandardMaterial3D
var _illusion_mask: StandardMaterial3D
var _events: Array[Dictionary] = []

# Articulaciones y materiales procedurales, compartidos con la vista del editor.
var _body: Node3D
var _head: Node3D
var _jaw: Node3D
var _mouth: MeshInstance3D
var _bite: Node3D
var _eye: Node3D
var _gut: Node3D
var _loose_hem: Node3D
var _arms: Array = []
var _legs: Array = []
var _spare_arm: Node3D
var _spare_elbow: Node3D
var _spare_palm: Node3D
var _mouth_threads: MultiMesh
var _sphere: SphereMesh
var _segment: CylinderMesh
var _fiber: CylinderMesh
var _cloth_map: ImageTexture
var _cloth_normal: ImageTexture
var _swatches: Dictionary = {}
var _stride = 0.0
var _intent = 0.0
var _step_weight = 0.0
var _listen_weight = 0.0
var _pose_elapsed = 0.0
var _jaw_sample = -1.0
var _capture: Node3D
var _sleeves: Array = []
var _rip: MultiMeshInstance3D
var _scraps: MultiMeshInstance3D
var _drops: MultiMeshInstance3D
var _tethers: MultiMeshInstance3D
var _capture_origin = Vector3.ZERO

func _ready() -> void:
	_random.randomize()
	if not is_instance_valid(_body):
		_build_creature()

# Actualiza el mapa navegable al cruzar una puerta o recuperarse de un ataque.
# Respeta un breve margen de seguridad antes de volver a habilitar la captura.
func reset(hotel: Node3D, player_pos: Vector3, hard: bool, progress: int = 0, captures: int = 0, initial: bool = true) -> void:
	_hotel = hotel
	_hard = hard
	_progress = clampi(progress, 0, 3)
	_relief = 0 if hard else clampi(captures - 1, 0, 3)
	clock = 0.0
	grace = 7.5 if initial else 1.5
	_sound.clear()
	_steps.clear()
	_sweep.clear()
	_checked.clear()
	_patrol_recent.clear()
	_route.clear()
	_anchors.clear()
	_patrol_goal = null
	_planned_goal = null
	_replan_at = 0.0
	_route_goal = null
	_watched_at = -INF
	_distracted = false
	_clear_director()
	mode = "patrol"
	tactic = ""
	moving = false
	var start = _flat(player_pos)
	var nearest = _flat(position)
	var farthest = start
	var hidden: Array[Vector3] = []
	var find_new = initial or not _hotel.walkable(nearest, 0.26) or nearest.distance_to(start) < 1.5
	for point: Vector3 in _hotel.anchors:
		if not _hotel.walkable(point, 0.27):
			continue
		_anchors.append(point)
		if not find_new:
			continue
		var distance = point.distance_to(start)
		if distance > farthest.distance_to(start):
			farthest = point
		if distance > 4.2 and not _hotel.clear_path(start, point):
			hidden.append(point)
	if find_new:
		position = hidden[_random.randi_range(0, hidden.size() - 1)] if not hidden.is_empty() else farthest
	visible = true
	_reset_pose()

# Los lotes de eventos se consumen una sola vez. Un cambio de ala no conserva
# advertencias, señuelos ni proyectiles pendientes de la anterior.
func take_events() -> Array[Dictionary]:
	var pending = _events
	_events = []
	return pending

func _clear_director() -> void:
	_seen_until = -INF
	_seen_heading = Vector3.ZERO
	_perceive_at = 0.0
	_sees_player = false
	_flank = null
	_flank_at = 0.0
	_front_watch = 0.0
	_throw_at = grace + (2.0 if _hard else 3.0)
	_windup_end = -INF
	if is_instance_valid(_windup_ball):
		_windup_ball.hide()
	_cover_until = -INF
	_cover = null
	_illusion_at = grace + (0.85 if _hard else 1.6)
	_events.clear()
	_hide_illusion()

# La persecución se sostiene con visión a ras del suelo y una memoria corta.
# Tras una esquina sigue el último punto percibido y luego registra la zona.
func _observe_player(player: Vector3, bright: bool) -> void:
	if clock < _perceive_at:
		return
	_perceive_at = clock + 0.14
	var sight = 15.0 if bright else 10.5
	_sees_player = position.distance_squared_to(player) <= sight * sight and _hotel.clear_path(position, player)
	if _sees_player:
		var movement = player - _seen_point
		if clock <= _seen_until and movement.length_squared() > 0.06:
			_seen_heading = movement.normalized()
		elif clock > _seen_until:
			_seen_heading = Vector3.ZERO
		_seen_point = player
		_seen_until = clock + (5.2 if _hard else 4.1)

# Si está delante, elige un punto del cono trasero. Solo persigue al cuerpo
# directamente cuando ya tiene la espalda a tiro o no hay hueco para rodear.
func _pursuit_goal(forward: Vector3) -> Variant:
	if clock > _seen_until:
		return null
	var relative = position - _seen_point
	var behind = relative.dot(forward) < -0.62
	if not _sees_player or behind or relative.length_squared() < 0.90:
		return _seen_point if relative.length_squared() > 0.018 else null
	if clock < _flank_at:
		return _flank if _flank != null else _seen_point
	_flank_at = clock + 0.38
	_flank = null
	var best = INF
	for anchor in _anchors:
		var offset = anchor - _seen_point
		var depth = offset.dot(forward)
		if depth > -0.85 or depth < -4.4 or offset.length_squared() > 21.0:
			continue
		var travel = position.distance_to(anchor)
		var score = travel + absf(depth + 1.9) * 0.62 + absf(offset.cross(forward).y) * 0.26
		if score < best and _hotel.clear_path(_seen_point, anchor, 0.24):
			best = score
			_flank = anchor
	return _flank if _flank != null else _seen_point

# Al llegar al último punto visto, cambia de persecución a búsqueda local.
# Los ruidos más recientes conservan prioridad sobre esa pista visual.
func _finish_visual_track() -> void:
	if _sees_player or _seen_until == -INF:
		return
	if clock <= _seen_until and position.distance_squared_to(_seen_point) > ARRIVAL * ARRIVAL:
		return
	_seen_until = -INF
	if not _sound.is_empty():
		return
	_sweep = {"center": _seen_point, "direction": _seen_heading,
		"expires": clock + 3.2, "goal": null, "visited": [_seen_point], "retry": clock + 0.28}
	_mark_checked(_seen_point)

# La lectura de cámara la calcula el controlador. El cono de la linterna
# continúa siendo una segunda forma de detener el avance de la criatura.
func _turn_towards(point: Vector3, delta: float, pace: float) -> void:
	var heading = _flat(point - position)
	if heading.length_squared() > 0.002:
		rotation.y = lerp_angle(rotation.y, atan2(heading.x, heading.z), clampf(delta * pace, 0.0, 1.0))

func _choose_cover(player: Vector3, forward: Vector3) -> Variant:
	var choice: Variant = null
	var best = INF
	for anchor in _anchors:
		var travel = position.distance_squared_to(anchor)
		var relative = anchor - player
		if travel < 1.0 or travel > 52.0 or relative.length_squared() < 16.0:
			continue
		var score = sqrt(travel) - clampf(relative.dot(forward), -3.0, 2.0) * 0.17
		if score < best and not _hotel.clear_path(player, anchor):
			best = score
			choice = anchor
	# Si todo el pasillo queda expuesto, elige un ancla tras la lanzadora.
	if choice == null:
		for anchor in _anchors:
			var relative = anchor - position
			var slip = relative.dot((position - player).normalized())
			if slip > 1.7 and slip < 5.5 and absf(relative.cross(forward).y) < 2.3:
				var score = absf(slip - 2.8) + absf(relative.cross(forward).y) * 0.44
				if score < best:
					best = score
					choice = anchor
	return choice

# La bola se anuncia con un gesto inmóvil. Sale de la mano hacia un punto
# concreto, y la IA busca cobertura en vez de repetir el ataque enseguida.
func _try_yarn(delta: float, player: Vector3, forward: Vector3, watched: bool, entangled: bool) -> bool:
	var offset = position - player
	var distance = offset.length()
	var good_angle = distance > THROW_MIN and distance < THROW_MAX and offset.dot(forward) > distance * 0.78
	if _windup_end > -INF:
		if not watched or not good_angle or entangled:
			_windup_end = -INF
			_throw_at = clock + 2.7
			_windup_ball.hide()
			return false
		mode = "frozen"
		tactic = "windup"
		_turn_towards(player, delta, 9.0)
		var phase = clampf((clock - _windup_start) / (_windup_end - _windup_start), 0.0, 1.0)
		_yarn_pose(phase)
		if clock >= _windup_end:
			_events.append({"kind": "yarn", "from": _windup_ball.global_position, "target": player + Vector3.UP * 1.26})
			_windup_ball.hide()
			_windup_end = -INF
			_throw_at = clock + (9.5 if _hard else 13.0)
			_cover_until = clock + 3.1
			_cover = _choose_cover(player, forward)
		return true
	if entangled or clock < _throw_at or _front_watch < 0.32 or not good_angle:
		return false
	if not _hotel.clear_path(position, player):
		return false
	_windup_start = clock
	_windup_end = clock + (0.70 if _hard else 0.86)
	mode = "frozen"
	tactic = "windup"
	_show_windup_ball()
	_events.append({"kind": "windup", "at": position + Vector3.UP * 1.4})
	return true

# La propia mano enseña la bola antes de lanzarla. Se reutiliza en el
# siguiente aviso en vez de crear y destruir el modelo en cada ataque.
func _show_windup_ball() -> void:
	if not is_instance_valid(_windup_ball):
		_windup_ball = _joint(_arms[1].grip, Vector3(0.0, -0.035, 0.067), "Bola de estambre preparada")
		var fiber = _surface("#a75453")
		_oval(_windup_ball, _surface("#6c263c"), Vector3.ZERO, Vector3(0.121, 0.110, 0.125))
		var loop = TorusMesh.new()
		loop.inner_radius = 0.108
		loop.outer_radius = 0.125
		loop.rings = 8
		loop.ring_segments = 6
		for pose in [Vector3(0.18, 0.7, 0.41), Vector3(-0.69, 0.11, -0.62), Vector3(0.98, 0.17, 0.51)]:
			_mesh(_windup_ball, loop, fiber, Vector3.ZERO, Vector3.ONE).rotation = pose
	_windup_ball.show()

func _yarn_pose(phase: float) -> void:
	var gather = smoothstep(0.0, 0.64, phase)
	var release = smoothstep(0.74, 1.0, phase)
	_head.rotation = Vector3(-0.03 + gather * 0.13, -0.11, 0.13 - release * 0.32)
	_body.rotation = Vector3(-0.13 * gather + 0.4 * release, 0.22 * gather - 0.34 * release, -0.12)
	_reach(_arms[1], 1.0, Vector3(0.47 - release * 0.29, 1.39 + gather * 0.37, 0.23 + release * 0.69))
	_hand_pose(_arms[1], gather * (1.0 - release), release * 0.65, 1.0)

# El señuelo conserva la silueta y textura de la criatura con unas pocas
# mallas. No tiene colisión, no captura y las paredes lo pueden ocultar.
func _build_illusion() -> void:
	_illusion = _joint(self, Vector3.ZERO, "Silueta residual")
	_illusion.top_level = true
	_illusion_ink = _surface("#4c3e39").duplicate()
	_illusion_mask = _surface("#91806c").duplicate()
	for material in [_illusion_ink, _illusion_mask]:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.emission_enabled = false
	_oval(_illusion, _illusion_ink, Vector3(0.0, 1.46, 0.0), Vector3(0.26, 0.42, 0.15)).rotation.z = -0.14
	_span(_illusion, _illusion_ink, Vector3(-0.13, 1.15, 0.0), Vector3(-0.17, 0.15, 0.06), 0.18)
	_span(_illusion, _illusion_ink, Vector3(0.12, 1.11, 0.0), Vector3(0.19, 0.09, -0.04), 0.175)
	_span(_illusion, _illusion_ink, Vector3(-0.18, 1.69, -0.01), Vector3(-0.44, 0.62, 0.027), 0.15)
	_span(_illusion, _illusion_ink, Vector3(0.21, 1.66, 0.0), Vector3(0.31, 0.72, 0.11), 0.14)
	_span(_illusion, _illusion_ink, Vector3(-0.12, 1.39, 0.06), Vector3(-0.28, 0.22, 0.22), 0.083)
	_illusion_head = _joint(_illusion, Vector3(-0.06, 2.06, 0.04))
	_oval(_illusion_head, _illusion_mask, Vector3.ZERO, Vector3(0.153, 0.219, 0.113))
	_span(_illusion_head, _illusion_ink, Vector3(-0.071, 0.037, 0.09), Vector3(0.059, 0.051, 0.099), 0.038)
	_span(_illusion_head, _illusion_ink, Vector3(0.055, 0.153, 0.045), Vector3(0.11, -0.139, 0.061), 0.074)
	_illusion.hide()

func _hide_illusion() -> void:
	_illusion_started = -INF
	if is_instance_valid(_illusion):
		_illusion.hide()

func _update_illusion(player: Vector3, forward: Vector3, visible_to_camera: bool, distance_sq: float, reduced_motion: bool) -> void:
	if _illusion_started > -INF:
		var age = (clock - _illusion_started) / ILLUSION_LIFETIME
		if age >= 1.0 or _illusion.position.distance_squared_to(player) < 16.0:
			_hide_illusion()
			return
		# La caída de opacidad es gradual. Con movimiento reducido permanece quieta.
		var density = (0.93 if reduced_motion else lerpf(0.62, 0.93, smoothstep(0.0, 0.19, age))) * (1.0 - smoothstep(0.69, 1.0, age))
		_illusion_ink.albedo_color = Color(Color("#4c3e39"), density)
		_illusion_mask.albedo_color = Color(Color("#91806c"), density)
		if not reduced_motion:
			_illusion_head.rotation.z = -0.15 + sin(age * 5.0) * 0.16
		return
	if clock < _illusion_at or not visible_to_camera or distance_sq < 60.0 or distance_sq > 270.0:
		return
	var real_direction = (position - player).normalized()
	var choice: Variant = null
	var best = INF
	for anchor in _anchors:
		var offset = anchor - player
		var distance = offset.length()
		if distance < 6.7 or distance > 14.6 or anchor.distance_squared_to(position) < 7.84:
			continue
		var bearing = offset / distance
		var separation = absf(bearing.cross(real_direction).y)
		if bearing.dot(forward) < 0.84 or separation < 0.12:
			continue
		var score = absf(distance - 10.0) + absf(separation - 0.28) * 3.4
		if score < best and _hotel.clear_path(player, anchor):
			best = score
			choice = anchor
	if choice == null:
		_illusion_at = clock + 2.1
		return
	if not is_instance_valid(_illusion):
		_build_illusion()
	_illusion.position = choice
	_illusion.rotation.y = atan2(player.x - choice.x, player.z - choice.z)
	_illusion_head.rotation.z = -0.15
	_illusion_started = clock
	_illusion_at = clock + (10.3 if _hard else 14.1)
	_illusion.show()
	_events.append({"kind": "illusion", "at": choice + Vector3.UP * 1.35})
func _flat(point: Vector3) -> Vector3:
	return Vector3(point.x, 0.0, point.z)

# Descarta ruidos fuera de alcance antes de comprobar paredes. Una señal
# reciente y fuerte atrasa la sustitución por un ruido incidental.
func hear(origin: Vector3, kind: String, strength: float = 1.0) -> bool:
	if not is_instance_valid(_hotel):
		return false
	var point = _flat(origin)
	var response: Array = SOUNDS.get(kind, SOUNDS.walk)
	var reach: float = response[0] * strength * (1.0 + (0.09 if _hard else 0.0) + _progress * 0.022 - _relief * 0.02)
	var distance_squared = position.distance_squared_to(point)
	if reach <= 0.0 or distance_squared > reach * reach:
		return false
	var muffled = not _hotel.clear_path(position, point)
	if muffled:
		reach *= 0.86 if kind in ["door", "clatter"] else 0.74
	if distance_squared > reach * reach:
		return false
	var is_step = kind in ["walk", "run"]
	if is_step:
		_follow_steps(point)
	elif kind == "door":
		_steps.clear()
	var track = _steps.duplicate() if is_step else {}
	var weight: float = (response[1] + track.get("evidence", 0) * 0.10) * (1.0 - 0.24 * sqrt(distance_squared) / reach)
	if not _sound.is_empty() and clock < _sound.expires and _sound.weight - (clock - _sound.time) * 0.42 > weight + 0.25:
		return true
	var listen_until = clock
	var already_tracking = not _sound.is_empty() and _sound.point.distance_squared_to(point) < 2.56
	if not already_tracking and muffled and response[3] == "inspect" and distance_squared > 2.25:
		listen_until += 0.20 if _hard else 0.30
	_sound = {"point": point, "time": clock, "expires": clock + response[2] + (0.8 if _hard else 0.0) + _progress * 0.16,
		"state": response[3], "weight": weight, "track": track, "listen_until": listen_until}
	_sweep.clear()
	_patrol_goal = null
	return true

# Estima sentido y ritmo únicamente a partir de pasos consecutivos.
func _follow_steps(point: Vector3) -> void:
	var track = {"point": point, "time": clock, "direction": Vector3.ZERO, "evidence": 0, "pace": 0.0}
	if not _steps.is_empty():
		var gap: float = clock - _steps.time
		var difference: Vector3 = point - _steps.point
		var distance = difference.length()
		if gap >= 0.17 and gap <= 1.1 and distance >= 0.36 and distance / gap <= 5.1:
			var direction = difference / distance
			track.direction = direction
			track.evidence = mini(4, _steps.evidence + 1) if direction.dot(_steps.direction) >= 0.62 else 1
			track.pace = distance / gap
	_steps = track

# Proyecta el rastro hacia un ancla transitable, sin atravesar el tabique.
func _intercept() -> Variant:
	var track: Dictionary = _sound.track
	if track.get("evidence", 0) < 2:
		return null
	var point: Vector3 = _sound.point
	var direction: Vector3 = track.direction
	var lead = minf(3.15 if _hard else 2.9, 0.55 + track.pace * 0.63)
	var distance = position.distance_to(point)
	var choice: Variant = null
	var best = INF
	for candidate in _anchors:
		var displacement = candidate - point
		var forward = displacement.dot(direction)
		var sideways = absf(displacement.cross(direction).y)
		var travel = position.distance_to(candidate)
		if forward < 0.75 or displacement.length_squared() > 16.0 or sideways > 1.08 or travel > distance + 2.2:
			continue
		var score = absf(forward - lead) + sideways * 1.22 + travel * 0.18
		if score < best and _hotel.clear_path(point, candidate, 0.26):
			choice = candidate
			best = score
	return choice

# Prefiere sectores próximos que la criatura aún no haya registrado.
func _sweep_waypoint() -> Variant:
	var center: Vector3 = _sweep.center
	var direction: Vector3 = _sweep.direction
	var radius = 3.2 + _progress * 0.22
	var choice: Variant = null
	var best = INF
	for candidate in _anchors:
		var from_center = candidate.distance_to(center)
		var from_creature = candidate.distance_to(position)
		if from_center > radius or from_creature < ARRIVAL + 0.2 or _sweep.visited.has(candidate):
			continue
		var recent = _checked.get(_region(candidate), 0.0) > clock
		var score = from_creature * 0.60 + from_center * 0.24 - (candidate - center).dot(direction) * 0.78
		if recent:
			score += 5.1
		if score < best:
			best = score
			choice = candidate
	return choice

func _region(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / 1.35), floori(point.z / 1.35))

func _mark_checked(point: Vector3) -> void:
	_checked[_region(point)] = clock + SEARCH_MEMORY

# Elige entre acercarse a un ruido, registrar su entorno y reanudar patrulla.
func _select_goal(light_on: bool) -> Variant:
	if not _sound.is_empty():
		var distance = position.distance_to(_sound.point)
		if clock < _sound.expires and distance > ARRIVAL:
			mode = _sound.state
			var since_gaze = clock - _watched_at
			var close = distance > 1.5 and distance < 6.0
			if clock < _sound.get("listen_until", 0.0) or (_distracted and close and since_gaze < (0.22 if _hard else 0.34)):
				tactic = "listen"
				return null
			if since_gaze > 1.65:
				_distracted = false
			if close and mode == "inspect" and (not light_on or _distracted):
				tactic = "stalk"
				return _sound.point
			if clock - _sound.time < 1.25:
				if not _sound.has("prediction"):
					_sound.prediction = _intercept()
				if _sound.prediction != null and position.distance_to(_sound.prediction) > ARRIVAL:
					tactic = "intercept"
					return _sound.prediction
			return _sound.point
		var began = minf(clock, _sound.expires)
		var directional: bool = _sound.track.get("evidence", 0) >= 2
		var center: Vector3 = _sound.point
		if distance <= ARRIVAL:
			_mark_checked(center)
		_sweep = {"center": center, "direction": _sound.track.get("direction", Vector3.ZERO) if directional else _flat(center - position).normalized(),
			"expires": began + (4.45 if _hard else 3.5) + (0.65 if directional else 0.0),
			"goal": null, "visited": [center] if distance <= ARRIVAL else [], "retry": began + 0.32}
		_sound.clear()
	if not _sweep.is_empty() and clock < _sweep.expires:
		mode = "search"
		if _sweep.goal != null and position.distance_to(_sweep.goal) < ARRIVAL:
			_sweep.visited.append(_sweep.goal)
			_mark_checked(_sweep.goal)
			_sweep.goal = null
			_sweep.retry = clock + 0.32
		if _sweep.goal == null and clock >= _sweep.retry:
			_sweep.goal = _sweep_waypoint()
			_sweep.retry = clock + 0.45
		tactic = "listen" if _sweep.goal == null else "sweep"
		return _sweep.goal
	_sweep.clear()
	mode = "patrol"
	if _patrol_goal == null or position.distance_to(_patrol_goal) < ARRIVAL:
		if _patrol_goal != null:
			_patrol_recent.append(_patrol_goal)
			if _patrol_recent.size() > 4:
				_patrol_recent.pop_front()
		var best = -INF
		_patrol_goal = null
		for candidate in _anchors:
			var distance = position.distance_squared_to(candidate)
			if distance >= 1.0 and distance <= 81.0:
				var score = _random.randf() * 4.0 + distance * 0.025
				if _checked.get(_region(candidate), 0.0) > clock:
					score -= 3.0
				if _patrol_recent.has(candidate):
					score -= 6.0
				if score > best:
					_patrol_goal = candidate
					best = score
	return _patrol_goal

# Sin contexto se conserva la simulación aislada de oído y las pruebas del
# componente. La partida añade cámara, detección de espalda y ataques.
func tick(delta: float, player_pos: Vector3, illuminated: bool, blackout: bool = false, light_on: bool = true, context: Dictionary = {}) -> bool:
	if not is_instance_valid(_hotel):
		return false
	clock += delta
	moving = false
	tactic = ""
	var director = not context.is_empty()
	var flat_player = _flat(player_pos)
	var forward: Vector3 = _flat(context.get("camera_forward", Vector3.FORWARD)).normalized()
	if forward.is_zero_approx():
		forward = Vector3.FORWARD
	var visible_to_camera: bool = context.get("camera_visible", false)
	if director:
		var range_sq = position.distance_squared_to(flat_player)
		# En varias salas las mismas trazas de suelo resuelven visión y navegación.
		_observe_player(flat_player, light_on and not blackout)
		_finish_visual_track()
		_front_watch = _front_watch + delta if visible_to_camera else 0.0
		_update_illusion(flat_player, forward, visible_to_camera and light_on, range_sq, context.get("reduced_motion", false))
		if clock >= grace and _try_yarn(delta, flat_player, forward, visible_to_camera, context.get("entangled", false)):
			return false
	if illuminated or visible_to_camera:
		_watched_at = clock
		_distracted = true
		if clock < _cover_until:
			# Conserva la retirada pendiente mientras la mirada la inmoviliza.
			_cover_until += delta
		mode = "frozen"
		return false
	var goal: Variant = null
	if director and clock < _cover_until:
		mode = "retreat"
		tactic = "cover"
		goal = _cover
	elif director and clock <= _seen_until:
		goal = _pursuit_goal(forward)
		mode = "pursuit"
		tactic = "flank" if _flank != null and goal == _flank else "stalk"
	else:
		goal = _select_goal(light_on)
	var speed: float = SPEED[mode] + _progress * 0.045 + (0.10 if _hard else 0.0) + (0.17 if blackout else 0.0) - _relief * 0.025
	if tactic == "stalk" and mode != "pursuit":
		speed *= 0.76
	if goal != null and clock >= grace:
		_move_toward(goal, delta * speed)
	elif tactic == "listen":
		var target: Vector3 = _sound.point if not _sound.is_empty() else _sweep.center
		var heading = _flat(target - position)
		if heading.length_squared() > 0.053:
			rotation.y = lerp_angle(rotation.y, atan2(heading.x, heading.z), minf(1.0, delta * 3.4))
	var distance = position.distance_to(flat_player)
	_pose_elapsed += delta
	if distance <= 16.0 or _pose_elapsed >= 0.052:
		_walk_pose(_pose_elapsed, distance, blackout or not light_on)
		_pose_elapsed = 0.0
	var capture_distance = 0.59 if director and ((position - flat_player).dot(forward) < 0.0 or not light_on) else 0.49
	return mode != "retreat" and clock >= grace and distance < capture_distance and _hotel.clear_path(position, flat_player)

# Reutiliza la comprobación de paso directo y la ruta hasta que se desplacen
# lo suficiente el objetivo o la criatura. El paso final valida colisión.
func _move_toward(goal: Vector3, step: float) -> void:
	var target = goal
	if _route_goal == null or _route_origin.distance_squared_to(position) > 0.0576 or goal.distance_squared_to(_route_goal) > 0.04:
		_route_visible = _hotel.clear_path(position, goal, 0.26)
		_route_origin = position
		_route_goal = goal
	if not _route_visible:
		var changed = _planned_goal == null or goal.distance_to(_planned_goal) > 0.65
		if clock >= _replan_at or (changed and clock >= _replan_at - 0.35):
			_route.assign(_hotel.path(position, goal))
			_planned_goal = goal
			_replan_at = clock + 0.58
		if not _route.is_empty() and position.distance_to(_route[0]) < 0.14:
			_route.pop_front()
		if _route.is_empty():
			return
		target = _route[0]
	var heading = _flat(target - position)
	var next = position.move_toward(position + heading, step)
	if next.distance_squared_to(position) < 0.000004 or not _hotel.walkable(next, 0.26):
		_route_goal = null
		_replan_at = minf(_replan_at, clock + 0.12)
		if mode == "patrol" and _route.is_empty():
			_patrol_goal = null
		return
	position = next
	rotation.y = lerp_angle(rotation.y, atan2(heading.x, heading.z), minf(1.0, step * 11.0))
	moving = true

# Crea color y relieve a partir de dos fibras cruzadas y un moteado estable.
func _build_weave() -> void:
	if not _shared_weave.is_empty():
		_cloth_map = _shared_weave[0]
		_cloth_normal = _shared_weave[1]
		return
	const SIZE = 96
	var albedo = Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var normals = Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var relief = PackedFloat32Array()
	relief.resize(SIZE * SIZE)
	var noise = RandomNumberGenerator.new()
	noise.seed = 1979
	for y in range(SIZE):
		for x in range(SIZE):
			var warp = pow(sin(PI * (x % 8) / 8.0), 1.4)
			var weft = pow(sin(PI * (y % 8) / 8.0), 1.4)
			var thread = warp * (0.72 + weft * 0.27) if ((x >> 3) + (y >> 3)) % 2 else weft * (0.72 + warp * 0.27)
			var grain = noise.randf_range(-0.06, 0.06)
			relief[y * SIZE + x] = thread + grain
			var stain = pow(maxf(0.0, sin(x * 0.134 + y * 0.079) * cos(y * 0.173 - x * 0.067)), 2.0)
			var value = (143.0 + thread * 87.0 + grain * 138.0 - stain * 33.0) / 255.0
			albedo.set_pixel(x, y, Color(value, value, value))
	for y in range(SIZE):
		for x in range(SIZE):
			var dx = relief[y * SIZE + posmod(x - 1, SIZE)] - relief[y * SIZE + (x + 1) % SIZE]
			var dy = relief[((y + 1) % SIZE) * SIZE + x] - relief[posmod(y - 1, SIZE) * SIZE + x]
			var normal = Vector3(dx * 0.86, dy * 0.86, 1.0).normalized() * 0.5 + Vector3.ONE * 0.5
			normals.set_pixel(x, y, Color(normal.x, normal.y, normal.z))
	albedo.generate_mipmaps()
	normals.generate_mipmaps(true)
	_cloth_map = ImageTexture.create_from_image(albedo)
	_cloth_normal = ImageTexture.create_from_image(normals)
	_shared_weave.assign([_cloth_map, _cloth_normal])

# Reutiliza los materiales por tinte y rugosidad para no recrearlos al animar.
func _surface(color: String, roughness: float = 0.93) -> StandardMaterial3D:
	var key = color + str(roughness)
	if _swatches.has(key):
		return _swatches[key]
	var material = StandardMaterial3D.new()
	material.albedo_color = Color(color)
	material.albedo_texture = _cloth_map
	material.normal_enabled = true
	material.normal_texture = _cloth_normal
	material.normal_scale = 0.46
	material.roughness = roughness
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_swatches[key] = material
	return material

func _joint(parent: Node3D, point: Vector3, label: String = "") -> Node3D:
	var node = Node3D.new()
	if not label.is_empty():
		node.name = label
	parent.add_child(node)
	node.position = point
	return node

func _mesh(parent: Node3D, geom: Mesh, surface: Material, point: Vector3, size: Vector3, shadow: bool = false) -> MeshInstance3D:
	var node = MeshInstance3D.new()
	node.mesh = geom
	node.material_override = surface
	if not shadow:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	node.position = point
	node.scale = size
	return node

func _oval(parent: Node3D, surface: Material, point: Vector3, size: Vector3, shadow: bool = false) -> MeshInstance3D:
	return _mesh(parent, _sphere, surface, point, size, shadow)

func _span_transform(first: Vector3, last: Vector3, width: float, depth: float) -> Transform3D:
	var direction = first - last
	if direction.length_squared() < 0.00000001:
		return Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), first)
	var basis = Basis(Quaternion(Vector3.UP, direction.normalized())).scaled_local(Vector3(width, direction.length(), depth))
	return Transform3D(basis, first.lerp(last, 0.5))

func _span(parent: Node3D, surface: Material, first: Vector3, last: Vector3, width: float, depth: float = -1.0) -> MeshInstance3D:
	var node = _mesh(parent, _segment, surface, Vector3.ZERO, Vector3.ONE)
	node.transform = _span_transform(first, last, width, depth if depth > 0.0 else width)
	return node

# Agrupa puntadas y fibras finas con la misma malla en una sola instancia.
func _strands(parent: Node3D, surface: Material, pairs: Array, width: float) -> MultiMeshInstance3D:
	var batch = MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = _fiber
	batch.instance_count = pairs.size()
	for index in range(pairs.size()):
		batch.set_instance_transform(index, _span_transform(pairs[index][0], pairs[index][1], width, width))
	var node = MultiMeshInstance3D.new()
	node.material_override = surface
	node.multimesh = batch
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

func _frays(parent: Node3D, origin: Vector3, side: float, size: float, surface: Material) -> void:
	var links: Array = []
	for index in range(14):
		var angle = index * 2.39996
		var start = origin + Vector3(cos(angle) * size * 0.35, sin(angle) * size, sin(angle * 0.44) * size * 0.5)
		var middle = start + Vector3(side * 0.38, -0.32, cos(angle) * 0.34) * size
		var end = start + Vector3(side * (0.8 + (index % 4) * 0.15), -0.59, sin(angle) * 0.58) * size
		links.append([start, middle])
		links.append([middle, end])
	_strands(parent, surface, links, 0.0065)

func _scar(parent: Node3D, origin: Vector3, length: float, count: int, incline: float, wide: float, surface: Material) -> void:
	var stitches: Array = []
	for index in range(count):
		var y = length * index / float(count)
		var point = origin + Vector3(y * incline, y, 0.012 * sin(PI * index / count))
		stitches.append([point + Vector3(-wide, -0.009, 0), point + Vector3(wide, 0.008, 0.004)])
	_strands(parent, surface, stitches, maxf(0.004, wide * 0.30))

func _rag(parent: Node3D, surface: Material, offset: Vector3, length: float, width: float, sign_x: float) -> MeshInstance3D:
	var cloth = SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	cloth.set_smooth_group(-1)
	var previous: Array[Vector3] = []
	for row in range(8):
		var t = row / 7.0
		var sag = Vector3(sign_x * (sin(t * 2.7) * width + t * width * 0.7), -t * length, sin(t * 5.2) * width * 0.35)
		var fray = width * pow(1.0 - t, 0.55)
		var crease = sin(t * 16.0) * width * 0.20
		var section = [sag + Vector3(-fray, 0, crease), sag + Vector3(0, 0, width * (0.28 + sin(t * 7.1) * 0.22)), sag + Vector3(fray * 0.78, crease, -crease)]
		if not previous.is_empty():
			for column in range(2):
				var corners = [previous[column], section[column], previous[column + 1], previous[column + 1], section[column], section[column + 1]]
				for index in range(corners.size()):
					var u = (column + (1 if index in [2, 3, 5] else 0)) / 2.0
					var v = t if index in [1, 4, 5] else (row - 1) / 7.0
					cloth.set_uv(Vector2(u, v))
					cloth.add_vertex(corners[index])
		previous.assign(section)
	cloth.generate_normals()
	cloth.generate_tangents()
	return _mesh(parent, cloth.commit(), surface, offset, Vector3.ONE)

# Compone el cuerpo con brazos, máscara, mandíbula y un tercer brazo de arrastre.
func _build_creature() -> void:
	_build_weave()
	_sphere = SphereMesh.new()
	_sphere.radius = 1.0
	_sphere.height = 2.0
	_sphere.radial_segments = 18
	_sphere.rings = 10
	_segment = CylinderMesh.new()
	_segment.top_radius = 0.38
	_segment.bottom_radius = 0.5
	_segment.height = 1.0
	_segment.radial_segments = 9
	_fiber = CylinderMesh.new()
	_fiber.top_radius = 0.28
	_fiber.bottom_radius = 0.57
	_fiber.height = 1.0
	_fiber.radial_segments = 4
	var uniform = _surface("#383732")
	var fray = _surface("#5d1c29")
	var wraps = _surface("#75664e")
	var skin = _surface("#695653")
	var mask = _surface("#aa9985")
	var hollow = _surface("#0d080d")
	var seam = _surface("#36272d")
	var enamel = _surface("#af9671")
	var scar = _surface("#63162a", 0.44)
	var wet = _surface("#42101b", 0.25)
	var thread = _surface("#955457")
	var backing = _surface("#570e21", 0.73)
	backing.cull_mode = BaseMaterial3D.CULL_DISABLED
	var felt = _surface("#77413b")
	felt.cull_mode = BaseMaterial3D.CULL_DISABLED
	_body = _joint(self, Vector3.ZERO, "Cuerpo")
	_oval(_body, uniform, Vector3(0.0, 1.52, -0.025), Vector3(0.24, 0.39, 0.15), true).rotation.z = -0.08
	_oval(_body, uniform, Vector3(0.03, 1.22, -0.035), Vector3(0.20, 0.17, 0.15))
	for side in [-1.0, 1.0]:
		_span(_body, fray, Vector3(side * 0.17, 1.82, 0.078), Vector3(side * 0.05, 1.61, 0.122), 0.062, 0.026)
		_span(_body, seam, Vector3(side * 0.05, 1.61, 0.127), Vector3(side * 0.03, 1.25, 0.091), 0.028)
		_span(_body, uniform, Vector3(side * 0.13, 1.36, -0.08), Vector3(side * 0.15, 1.06 + side * 0.07, -0.11), 0.19, 0.095)
		_frays(_body, Vector3(side * 0.13, 1.08 + side * 0.05, -0.068), side, 0.10, thread)
		_scar(_body, Vector3(side * 0.05, 1.27, 0.117), 0.41, 11, side * 0.25, 0.022, wraps)
		_arms.append(_make_arm(side, uniform, fray, wraps, skin, thread))
		_legs.append(_make_leg(side, uniform, wraps, hollow))
	_gut = _joint(_body, Vector3(-0.094, 1.46, 0.112))
	_oval(_gut, wet, Vector3.ZERO, Vector3(0.115, 0.24, 0.053)).rotation.z = -0.33
	_oval(_gut, hollow, Vector3(-0.013, 0.016, 0.038), Vector3(0.087, 0.194, 0.044)).rotation.z = -0.29
	for index in range(5):
		var band = _oval(_gut, backing if index % 2 else scar, Vector3(0.011 - index * 0.017, 0.15 - index * 0.062, 0.076), Vector3(0.067 + index * 0.003, 0.013, 0.024))
		band.rotation.z = -0.13 - index * 0.08
	_scar(_gut, Vector3(-0.045, -0.17, 0.071), 0.31, 10, 0.39, 0.061, thread)
	_scar(_gut, Vector3(0.038, -0.13, 0.067), 0.27, 8, 0.28, 0.029, wraps)
	_frays(_gut, Vector3(-0.085, 0.18, 0.08), -1.0, 0.14, thread)
	_loose_hem = _joint(_body, Vector3(-0.10, 1.39, 0.175))
	_rag(_loose_hem, backing, Vector3(-0.04, 0.0, 0), 0.49, 0.055, -1.0).rotation.z = -0.39
	_rag(_loose_hem, felt, Vector3(0.07, -0.028, 0.002), 0.34, 0.048, 1.0).rotation.z = 0.39
	_frays(_loose_hem, Vector3(-0.10, -0.39, 0.0), -1.0, 0.09, wraps)
	var tag = BoxMesh.new()
	tag.size = Vector3(0.094, 0.049, 0.008)
	var badge = _mesh(_body, tag, wraps, Vector3(0.129, 1.655, 0.115), Vector3.ONE)
	badge.rotation.z = -0.18
	_scar(badge, Vector3(0, -0.013, 0.006), 0.025, 2, 0.0, 0.03, seam)
	_span(_body, skin, Vector3(-0.015, 1.8, -0.01), Vector3(0.02, 2.06, 0.04), 0.145, 0.13)
	_span(_body, wraps, Vector3(-0.01, 1.85, 0.003), Vector3(0.012, 1.95, 0.024), 0.158, 0.138)
	_head = _joint(_body, Vector3(0.019, 2.15, 0.035), "Máscara")
	_oval(_head, uniform, Vector3(0.0, 0.055, -0.031), Vector3(0.149, 0.232, 0.133), true).rotation.z = -0.09
	_oval(_head, mask, Vector3(-0.019, 0.057, 0.065), Vector3(0.132, 0.177, 0.081)).rotation.z = -0.11
	_oval(_head, fray, Vector3(0.091, 0.133, 0.055), Vector3(0.080, 0.149, 0.091)).rotation.z = 0.30
	_oval(_head, wraps, Vector3(-0.015, 0.176, 0.028), Vector3(0.111, 0.086, 0.103))
	_oval(_head, scar, Vector3(-0.060, 0.061, 0.135), Vector3(0.065, 0.050, 0.030)).rotation.z = -0.56
	_oval(_head, hollow, Vector3(-0.057, 0.065, 0.155), Vector3(0.056, 0.028, 0.018)).rotation.z = -0.43
	_eye = _joint(_head, Vector3(-0.057, 0.065, 0.166))
	_oval(_eye, _surface("#281a1d", 0.19), Vector3.ZERO, Vector3(0.023, 0.021, 0.011))
	_oval(_eye, _surface("#91744f", 0.29), Vector3(0.004, 0.001, 0.009), Vector3(0.006, 0.009, 0.003))
	_oval(_head, wet, Vector3(-0.101, 0.016, 0.15), Vector3(0.032, 0.054, 0.016)).rotation.z = -0.39
	_oval(_head, scar, Vector3(-0.067, -0.026, 0.154), Vector3(0.045, 0.015, 0.018)).rotation.z = 0.54
	_oval(_head, hollow, Vector3(0.048, 0.039, 0.146), Vector3(0.046, 0.012, 0.018)).rotation.z = -0.46
	_oval(_head, scar, Vector3(0.074, -0.019, 0.141), Vector3(0.042, 0.07, 0.021)).rotation.z = -0.36
	_scar(_head, Vector3(0.05, 0.022, 0.157), 0.053, 3, -0.42, 0.024, enamel)
	_scar(_head, Vector3(0.101, -0.06, 0.119), 0.213, 7, 0.07, 0.015, wraps)
	_frays(_head, Vector3(-0.143, 0.079, 0.051), -1.0, 0.088, thread)
	_frays(_head, Vector3(0.134, 0.151, 0.063), 1.0, 0.074, thread)
	_rag(_head, backing, Vector3(0.10, 0.043, 0.152), 0.18, 0.018, 1.0).rotation.z = 0.2
	_rag(_head, felt, Vector3(-0.108, -0.003, 0.155), 0.13, 0.016, -1.0).rotation.z = -0.44
	_build_jaw(uniform, skin, scar, hollow, enamel, wraps, wet)
	_spare_arm = _joint(_body, Vector3(-0.16, 1.41, 0.04), "Brazo de arrastre")
	_oval(_spare_arm, scar, Vector3(0, -0.022, 0), Vector3(0.071, 0.086, 0.056))
	_span(_spare_arm, wet, Vector3.ZERO, Vector3(-0.16, -0.62, 0.16), 0.151, 0.121)
	_spare_elbow = _joint(_spare_arm, Vector3(-0.155, -0.61, 0.155))
	_oval(_spare_elbow, skin, Vector3.ZERO, Vector3(0.06, 0.069, 0.057))
	_span(_spare_elbow, skin, Vector3.ZERO, Vector3(0.08, -0.55, 0.21), 0.112, 0.091)
	_spare_palm = _joint(_spare_elbow, Vector3(0.08, -0.55, 0.21))
	_oval(_spare_palm, skin, Vector3(0, -0.035, 0.032), Vector3(0.067, 0.06, 0.081))
	for index in range(5):
		var x = (index - 2.0) * 0.024
		var reach = 0.13 + (index % 3) * 0.023
		_span(_spare_palm, wet, Vector3(x, -0.04, 0.07), Vector3(x * 1.62, -0.08, reach), 0.019)
		_span(_spare_palm, wraps, Vector3(x * 1.62, -0.08, reach), Vector3(x * 1.82, -0.112, reach + 0.026), 0.013)
	_frays(_spare_palm, Vector3(-0.047, -0.028, 0.03), -1.0, 0.16, wet)
	_reset_pose()

func _build_jaw(uniform: Material, skin: Material, scar: Material, hollow: Material, enamel: Material, wraps: Material, wet: Material) -> void:
	_mouth = _oval(_head, hollow, Vector3(0, -0.101, 0.148), Vector3(0.111, 0.028, 0.047))
	_oval(_head, scar, Vector3(0, -0.063, 0.149), Vector3(0.113, 0.024, 0.042))
	_jaw = _joint(_head, Vector3(0, -0.079, 0.011), "Mandíbula")
	_oval(_jaw, uniform, Vector3(0, -0.080, 0.090), Vector3(0.132, 0.104, 0.087))
	_oval(_jaw, skin, Vector3(0, -0.061, 0.122), Vector3(0.111, 0.056, 0.066))
	_oval(_jaw, scar, Vector3(0, -0.033, 0.139), Vector3(0.099, 0.018, 0.046))
	_oval(_jaw, wet, Vector3(-0.04, -0.025, 0.121), Vector3(0.048, 0.026, 0.063)).rotation.y = -0.35
	_oval(_jaw, scar, Vector3(0.032, -0.061, 0.174), Vector3(0.047, 0.017, 0.014)).rotation.z = -0.26
	var upper: Array = []
	var lower: Array = []
	for index in range(12):
		var x = (index - 5.5) * 0.0176
		var ridge = 0.187 - absf(x) * 0.40
		var sway = (index % 4 - 1.5) * 0.004
		var length = 0.023 + (index * 7 % 5) * 0.01
		var gum = -0.065 - x * 0.18
		upper.append([Vector3(x, gum - length, ridge + 0.009), Vector3(x - sway, gum, ridge)])
		lower.append([Vector3(x * 0.95, -0.017 + length * 0.34, ridge - 0.011), Vector3(x + sway, -0.039, ridge - 0.021)])
	_strands(_head, enamel, upper, 0.021)
	_strands(_jaw, wraps, lower, 0.018)
	_frays(_jaw, Vector3(-0.112, -0.025, 0.089), -1.0, 0.073, wet)
	_frays(_jaw, Vector3(0.113, -0.038, 0.087), 1.0, 0.063, wet)
	var links: Array = []
	for index in range(9):
		links.append([Vector3(index * 0.02, -0.07, 0.158), Vector3(index * 0.02, -0.12, 0.15)])
	_mouth_threads = _strands(_head, wet, links, 0.006).multimesh
	_mouth_threads.custom_aabb = AABB(Vector3(-0.15, -0.29, -0.09), Vector3(0.3, 0.29, 0.34))
	_bite = _joint(_head, Vector3(0, -0.124, 0.171))

func _make_arm(side: float, uniform: Material, fray: Material, wraps: Material, skin: Material, thread: Material) -> Dictionary:
	var shoulder = _joint(_body, Vector3(side * 0.208, 1.9 if side < 0.0 else 1.73, -0.006))
	_oval(shoulder, uniform, Vector3(0, -0.026, 0), Vector3(0.096, 0.114, 0.09))
	_span(shoulder, uniform, Vector3.ZERO, Vector3(0, -0.478, 0), 0.158, 0.142)
	var elbow = _joint(shoulder, Vector3(0, -0.476, 0))
	_oval(elbow, fray, Vector3.ZERO, Vector3(0.059, 0.065, 0.054))
	_span(elbow, uniform, Vector3.ZERO, Vector3(0, -0.422, 0), 0.116, 0.106)
	_span(elbow, wraps, Vector3(0, -0.351, 0), Vector3(0, -0.445, 0), 0.099, 0.092)
	_oval(elbow, skin, Vector3(0, -0.475, 0.007), Vector3(0.046, 0.06, 0.033))
	_oval(elbow, fray, Vector3(side * 0.029, -0.44, 0.027), Vector3(0.029, 0.08, 0.019)).rotation.z = side * 0.2
	_scar(elbow, Vector3(0, -0.30, 0.037), 0.167, 6, 0.08, 0.028, wraps)
	_frays(elbow, Vector3(side * 0.048, -0.37, 0.015), side, 0.058, thread)
	var fingers: Array[Node3D] = []
	for index in range(4):
		var x = (index - 1.5) * 0.020
		var length: float = [0.109, 0.155, 0.145, 0.113][index] * (1.12 if side < 0.0 else 1.0)
		var first = _joint(elbow, Vector3(x, -0.5, 0.013))
		var hinge = Vector3(x * 0.38, -length * 0.62, 0.013)
		_span(first, skin, Vector3.ZERO, hinge, 0.020)
		var last = _joint(first, hinge)
		_span(last, wraps, Vector3.ZERO, Vector3(x * 0.08, -length * 0.54, 0.025), 0.016)
		fingers.append(first)
		fingers.append(last)
	var thumb = _joint(elbow, Vector3(-side * 0.037, -0.45, 0.014))
	_span(thumb, skin, Vector3.ZERO, Vector3(-side * 0.026, -0.067, 0.029), 0.024)
	return {"shoulder": shoulder, "elbow": elbow, "grip": _joint(elbow, Vector3(0, -0.49, 0.056)), "fingers": fingers, "thumb": thumb}

func _hand_pose(arm: Dictionary, curl: float, spread: float, side: float) -> void:
	for index in range(0, arm.fingers.size(), 2):
		var finger_offset = (index / 2.0 - 1.5) / 1.5
		arm.fingers[index].rotation = Vector3(-curl * (0.88 + finger_offset * side * 0.10), 0.0, finger_offset * spread)
		arm.fingers[index + 1].rotation.x = -curl * 1.20
	arm.thumb.rotation = Vector3(-curl * 0.56, curl * side * 0.7, side * (spread * 0.37 - curl * 0.22))

func _make_leg(side: float, uniform: Material, wraps: Material, hollow: Material) -> Dictionary:
	var hip = _joint(_body, Vector3(side * 0.102, 1.205, -0.031))
	_span(hip, uniform, Vector3.ZERO, Vector3(0, -0.568, 0), 0.182, 0.149)
	var knee = _joint(hip, Vector3(0, -0.567, 0))
	_oval(knee, uniform, Vector3(0, 0, 0.016), Vector3(0.063, 0.079, 0.057))
	_span(knee, uniform, Vector3.ZERO, Vector3(0, -0.532, -0.013), 0.137, 0.123)
	_oval(knee, hollow, Vector3(0, -0.558, 0.046), Vector3(0.073, 0.066, 0.135))
	_scar(knee, Vector3(0, -0.41, 0.039), 0.214, 6, -0.05, 0.03, wraps)
	return {"hip": hip, "knee": knee}

# Abre la mandíbula y tensa las hebras. Ignora diferencias mínimas de pose.
func _open_mouth(amount: float, force: bool = false) -> void:
	_jaw.rotation.x = amount * 1.31
	_jaw.rotation.z = -amount * 0.18
	_mouth.scale.y = 0.033 + amount * 0.113
	_mouth.scale.x = 0.108 + amount * 0.017
	_mouth.scale.z = 0.042 + amount * 0.024
	_mouth.position.y = -0.106 - amount * 0.064
	_mouth.position.z = 0.153 - amount * 0.092
	_bite.position = Vector3(0, -0.120 - amount * 0.046, 0.181)
	if not force and absf(_jaw_sample - amount) < 0.009:
		return
	_jaw_sample = amount
	var jaw_pose = _jaw.transform
	for index in range(_mouth_threads.instance_count):
		var x = (index - 4.0) * 0.025
		var z = 0.158 - absf(x) * 0.28
		var start = Vector3(x, -0.077 - x * 0.18, z)
		var end = jaw_pose * Vector3(x + (-0.012 if index % 2 else 0.015), -0.026, z - 0.006)
		var strand_width = 0.005 + 0.008 * pow(1.0 - amount, 1.7)
		_mouth_threads.set_instance_transform(index, _span_transform(start, end, strand_width, strand_width))

func _reset_pose() -> void:
	_stride = 0.0
	_intent = 0.0
	_step_weight = 0.0
	_listen_weight = 0.0
	_pose_elapsed = 0.0
	_body.position = Vector3.ZERO
	_body.rotation = Vector3.ZERO
	_head.rotation = Vector3(0.07, 0.04, 0.19)
	_eye.position = Vector3(-0.057, 0.065, 0.166)
	_loose_hem.rotation = Vector3.ZERO
	_gut.scale = Vector3.ONE
	_open_mouth(0.17)
	for index in range(2):
		var side = index * 2.0 - 1.0
		_arms[index].shoulder.rotation = Vector3(0, 0, side * 0.21)
		_arms[index].elbow.rotation = Vector3(-0.26, 0, 0)
		_hand_pose(_arms[index], 0.10, 0.08, side)
		_legs[index].hip.rotation = Vector3(0, 0, side * 0.04)
		_legs[index].knee.rotation = Vector3.ZERO
	_spare_arm.rotation = Vector3(-0.035, 0.04, -0.035)
	_spare_elbow.rotation = Vector3(-0.05, 0.02, 0.01)
	_spare_palm.rotation = Vector3(0.10, 0, 0.12)

# Mezcla la marcha, el arrastre y la pose de escucha según la intención.
func _walk_pose(delta: float, distance: float, blackout: bool) -> void:
	var urgent = mode in ["chase", "pursuit", "retreat"] or tactic == "intercept"
	var searching = mode in ["inspect", "search"]
	var near = clampf(1.0 - distance / 7.0, 0.0, 1.0)
	var intent = 0.82 + near * 0.18 if urgent else (0.26 + near * 0.34 if searching else near * 0.28)
	_intent = lerpf(_intent, intent, minf(1.0, delta * 6.0))
	_step_weight = lerpf(_step_weight, 1.0 if moving else 0.0, minf(1.0, delta * 7.0))
	_listen_weight = lerpf(_listen_weight, 1.0 if tactic == "listen" else 0.0, minf(1.0, delta * 7.5))
	_stride += delta * lerpf(1.3, 4.4 + _intent * 2.8 + (0.45 if blackout else 0.0), _step_weight)
	var drag = pow(0.5 + 0.5 * sin(_stride * 0.84), 1.65)
	var drop = pow(maxf(0.0, sin(_stride - 0.8)), 7.0) * _step_weight
	var jerk = pow(sin(_stride * 1.75), 7.0)
	for index in range(2):
		var swing = sin(_stride + index * PI) * _step_weight
		var side = index * 2.0 - 1.0
		var reach = _intent * (0.18 if index else 0.55)
		_arms[index].shoulder.rotation = Vector3(swing * (0.25 if index else 0.14) - reach - (0.03 if index else 0.16),
			side * (0.09 + _intent * 0.16), side * (0.22 + _intent * 0.12 + absf(swing) * 0.08))
		_arms[index].elbow.rotation.x = -0.24 - maxf(0.0, swing) * (0.30 if index else 0.16) - reach * 0.25
		if distance < 12.0:
			_hand_pose(_arms[index], 0.12 + drag * 0.26 + _listen_weight * 0.38, 0.13 + absf(swing) * 0.04, side)
		_legs[index].hip.rotation.x = -swing * (0.32 + _intent * 0.11) if index else (0.12 + _step_weight * 0.26) + swing * 0.085
		_legs[index].knee.rotation.x = maxf(0.0, swing) * (0.43 + _intent * 0.12) if index else 0.12 + drag * _step_weight * 0.10
	_body.position = Vector3(sin(_stride * 0.5) * 0.024 * _step_weight, -0.043 - drop * 0.047, 0)
	_body.rotation = Vector3(0.1 + _intent * 0.11 + drag * 0.04, jerk * 0.055, -0.10 + sin(_stride) * 0.049)
	_head.rotation = Vector3(-_body.rotation.x + 0.032 + jerk * 0.09 - _listen_weight * 0.14, sin(_stride * 0.46) * (0.39 if searching else 0.10),
		-_body.rotation.z + 0.11 + jerk * 0.19 + _listen_weight * 0.28)
	_eye.position.x = -0.057 + sin(_stride * 0.46 - 0.58) * 0.013
	_loose_hem.rotation = Vector3(0.16 + sin(_stride - 0.3) * 0.25 * _step_weight + drag * 0.09, -drag * 0.2, jerk * 0.17)
	_gut.scale.y = 1.0 + 0.11 * drag
	_spare_arm.rotation = Vector3(-0.09 - drag * 0.23 - _intent * 0.12, 0.09 + sin(_stride * 0.68) * 0.36, -0.028)
	_spare_elbow.rotation.x = -0.055 + drag * 0.28
	_spare_palm.rotation.z = 0.15 + cos(_stride * 1.65) * 0.36
	_open_mouth(0.17 + _intent * (0.30 + drop * 0.29) + maxf(0.0, jerk) * 0.07 - _listen_weight * 0.15)

# Pose manual del Inspector. No avanza el reloj de la IA ni emite un ataque.
func preview_pose(seconds: float, captured: bool = false) -> void:
	if not is_instance_valid(_body):
		_build_creature()
	if captured:
		pose_capture(global_position + global_transform.basis.z, seconds, CAPTURE_DURATION)
	else:
		_stride = seconds * 2.1
		_walk_pose(0.0, 2.7, false)

func grip_world(side: float) -> Vector3:
	return _arms[0 if side < 0 else 1].grip.global_position

func mouth_world() -> Vector3:
	return _bite.global_position

# Resuelve hombro y codo con longitudes fijas para sostener el contacto con la manga.
func _reach(arm: Dictionary, side: float, target: Vector3) -> void:
	const UPPER = 0.476
	const LOWER = 0.48
	var toward: Vector3 = target - arm.shoulder.position
	var distance = clampf(toward.length(), 0.18, UPPER + LOWER - 0.009)
	toward = toward.normalized()
	var outward = Vector3(side, -0.66, -0.13)
	var elbow_direction = (outward - toward * outward.dot(toward)).normalized()
	var span = (UPPER * UPPER - LOWER * LOWER + distance * distance) / (2.0 * distance)
	var bend = sqrt(maxf(0.0, UPPER * UPPER - span * span))
	var upper = toward * span + elbow_direction * bend
	var lower = toward * distance - upper
	var shoulder = Quaternion(Vector3.DOWN, upper.normalized())
	arm.shoulder.quaternion = shoulder
	arm.elbow.quaternion = Quaternion(Vector3.DOWN, (shoulder.inverse() * lower).normalized())

# Crea los brazos del jugador y sus restos sobre el espacio de la cámara.
func begin_capture(camera: Camera3D, repair_count: int = 0) -> void:
	end_capture()
	_hide_illusion()
	if is_instance_valid(_windup_ball):
		_windup_ball.hide()
	if not is_instance_valid(_body):
		_build_creature()
	_reset_pose()
	_capture_origin = global_position
	visible = true
	_capture = _joint(camera, Vector3.ZERO, "Brazos de la captura")
	var sleeve = _surface("#4e252d")
	var hand = _surface("#9c7766")
	var edge = _surface("#6f4044")
	var stuffing = _surface("#c8947a")
	var soaked = _surface("#731631", 0.42)
	var seep = _surface("#411121", 0.26)
	var raw = _surface("#8a273b", 0.64)
	raw.cull_mode = BaseMaterial3D.CULL_DISABLED
	for side in [-1.0, 1.0]:
		var cuff = _surface("#9c785b")
		if side > 0.0 and repair_count > 0:
			var repair_colors = ["#926b51", "#88576b", "#797e5c"]
			cuff = _surface(repair_colors[(repair_count - 1) % repair_colors.size()])
		var arm = _joint(_capture, Vector3.ZERO)
		var fabric = _joint(arm, Vector3.ZERO)
		_mesh(fabric, _segment, sleeve, Vector3.ZERO, Vector3.ONE)
		var seams: Array = []
		for index in range(12):
			var y = (index - 5.5) * 0.077
			var x = -0.01 + sin(index * 0.50) * 0.066
			seams.append([Vector3(x - 0.089, y - 0.018, 0.440), Vector3(x + 0.082, y + 0.027, 0.443)])
		_strands(fabric, edge, seams, 0.035)
		_oval(fabric, soaked, Vector3(-0.18 * side, -0.28, 0.38), Vector3(0.18, 0.14, 0.06)).rotation.z = 0.25 * side
		_oval(fabric, seep, Vector3(0.086, -0.42, 0.42), Vector3(0.23, 0.06, 0.04))
		var wrist = _joint(arm, Vector3.ZERO)
		_mesh(wrist, _segment, cuff, Vector3(0, -0.012, 0), Vector3(0.187, 0.079, 0.158)).rotation.z = side * 0.04
		_oval(wrist, hand, Vector3(0, 0.067, 0.005), Vector3(0.057, 0.083, 0.037))
		_oval(wrist, edge, Vector3(side * 0.054, 0.079, 0.016), Vector3(0.024, 0.047, 0.023)).rotation.z = -side * 0.58
		var fingers: Array[Node3D] = []
		for index in range(4):
			var x = (index - 1.5) * 0.025
			var length: float = [0.038, 0.048, 0.044, 0.033][index]
			var finger = _joint(wrist, Vector3(x, 0.113, 0.012))
			_oval(finger, hand, Vector3(0, 0.025, 0), Vector3(0.015, length, 0.015))
			_oval(finger, edge, Vector3(0, 0.055, 0.007), Vector3(0.012, 0.017, 0.010))
			fingers.append(finger)
		var stitches: Array = []
		for index in range(14):
			var angle = index * TAU / 14.0
			var offset = Vector3(cos(angle) * 0.088, -0.012, sin(angle) * 0.072)
			stitches.append([offset - Vector3(0.003, 0.022, 0), offset + Vector3(0.003, 0.019, 0)])
		_strands(wrist, stuffing, stitches, 0.011)
		var torn = _joint(arm, Vector3.ZERO)
		_build_torn_end(torn, side, soaked, seep, stuffing, raw)
		var stump = _joint(_capture, Vector3.ZERO)
		_mesh(stump, _segment, sleeve, Vector3(0, -0.13, 0), Vector3(0.24, 0.28, 0.195))
		_build_torn_end(stump, side, soaked, seep, stuffing, raw)
		stump.hide()
		torn.hide()
		_sleeves.append({"arm": arm, "fabric": fabric, "wrist": wrist, "torn": torn, "stump": stump, "fingers": fingers})

	var lint_colors = [Color("#b95954"), Color("#ab7e62"), Color("#a12543"), Color("#5e142f"), Color("#ca9b78")]
	_rip = _debris_batch(_fiber, 78, lint_colors, 0.89)
	var scrap_mesh = QuadMesh.new()
	scrap_mesh.size = Vector2.ONE
	_scraps = _debris_batch(scrap_mesh, 30, [Color("#85203b"), Color("#5b152b"), Color("#9c4d4a"), Color("#7c564a")], 0.77)
	_drops = _debris_batch(_sphere, 36, [Color("#64122c"), Color("#a01f3d"), Color("#43101f")], 0.25)
	_tethers = _debris_batch(_fiber, 18, lint_colors, 0.46)

func _build_torn_end(parent: Node3D, side: float, dyed: Material, dark: Material, stuffing: Material, raw: Material) -> void:
	_oval(parent, dyed, Vector3(0, 0.009, 0), Vector3(0.100, 0.034, 0.085))
	_oval(parent, dark, Vector3(0.003, 0.021, 0.003), Vector3(0.075, 0.022, 0.067))
	for index in range(10):
		var angle = index * TAU / 10.0
		var point = Vector3(0.065 * cos(angle), 0.0, 0.057 * sin(angle))
		var wad = _oval(parent, stuffing if index % 3 == 1 else dyed, point + Vector3(0, 0.014, 0), Vector3(0.021, 0.034 + index % 3 * 0.012, 0.019))
		wad.rotation = Vector3(0.31 * sin(angle), 0.0, 0.48 * cos(angle))
		if index % 2 == 0:
			var flap = _rag(parent, raw, point, 0.091 + index * 0.007, 0.015, side)
			flap.rotation = Vector3(sin(angle) * -0.72, angle * 0.3, side * (0.84 + cos(angle) * 0.34))
	_frays(parent, Vector3(0, 0.014, 0), side, 0.125, dyed)
	_frays(parent, Vector3(-side * 0.028, 0.018, 0.014), -side, 0.104, stuffing)

# Un lote por tipo de resto evita instanciar un nodo por hebras, retales y gotas.
func _debris_batch(shape: Mesh, count: int, swatches: Array, roughness: float) -> MultiMeshInstance3D:
	var batch = MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = shape
	batch.instance_count = count
	for index in range(count):
		batch.set_instance_color(index, swatches[index % swatches.size()])
	var surface = StandardMaterial3D.new()
	surface.vertex_color_use_as_albedo = true
	surface.roughness = roughness
	surface.cull_mode = BaseMaterial3D.CULL_DISABLED
	var node = MultiMeshInstance3D.new()
	node.multimesh = batch
	node.material_override = surface
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-2.5, -2.5, -2.5), Vector3(5.0, 5.0, 5.0))
	_capture.add_child(node)
	node.hide()
	return node

# La recuperación quita del visor los brazos y todos los lotes temporales.
func end_capture() -> void:
	if is_instance_valid(_capture):
		_capture.hide()
		_capture.queue_free()
	_capture = null
	_rip = null
	_scraps = null
	_drops = null
	_tethers = null
	_sleeves.clear()

# Evalúa la secuencia por tiempo absoluto para repetir la misma pose al
# desplazar el cursor en el editor o al usar movimiento reducido.
func pose_capture(target: Vector3, seconds: float, duration: float = CAPTURE_DURATION) -> void:
	if not is_instance_valid(_body):
		return
	var heading = _flat(target - global_position)
	if not heading.is_zero_approx():
		rotation.y = atan2(heading.x, heading.z)
	var p = clampf(seconds / maxf(0.1, duration), 0.0, 1.0)
	var regard = smoothstep(0.012, 0.13, p)
	var gather = smoothstep(0.025, GRAB - 0.03, p)
	var grab = smoothstep(GRAB - 0.082, GRAB + 0.043, p)
	var pull = smoothstep(0.235, LEFT_TEAR - 0.008, p)
	var brace = _pulse(p, 0.345, 0.105)
	var tear_left = _pulse(p, LEFT_TEAR + 0.024, 0.071)
	var tear_right = _pulse(p, RIGHT_TEAR + 0.027, 0.082)
	var feed = smoothstep(0.588, BITE - 0.008, p)
	var bite_down = smoothstep(BITE - 0.020, BITE + 0.028, p)
	var release = smoothstep(0.93, 1.0, p)
	var full_motion = duration >= 3.0
	var tension = smoothstep(0.23, 0.42, p) * (1.0 - smoothstep(0.47, 0.57, p))
	var tremor = sin(seconds * 38.0) * tension * 0.016 if full_motion else 0.0
	var chew = _pulse(p, 0.82, 0.055) * 0.44 + _pulse(p, 0.91, 0.064) * 0.54
	var opening = smoothstep(0.49, 0.693, p) * (1.0 - bite_down) * 0.93 + chew * (1.0 - release)
	var twitch = tear_left * 0.10 - tear_right * 0.15
	var lunge = _pulse(p, BITE + 0.011, 0.081)
	if is_instance_valid(_capture) and not heading.is_zero_approx():
		var travel = 0.12 * grab - 0.12 * pull - 0.052 * brace + 0.085 * feed + 0.16 * lunge
		global_position = _capture_origin + _flat(target - _capture_origin).normalized() * travel
	_body.position = Vector3(-0.043 * pull + 0.11 * tear_left - 0.096 * tear_right, -0.068 * gather - 0.076 * brace - 0.159 * feed - 0.080 * lunge, tremor)
	_body.rotation = Vector3(0.065 + 0.10 * grab - 0.13 * brace + 0.23 * feed + 0.14 * lunge, -0.12 * pull + 0.23 * tear_left - 0.27 * tear_right + 0.13 * feed, -0.069 * regard + twitch)
	_head.rotation = Vector3(0.08 - 0.17 * regard + 0.14 * brace - 0.05 * feed + 0.23 * lunge, 0.22 * regard - 0.26 * grab - 0.16 * tear_left + 0.16 * tear_right - 0.21 * feed, 0.19 - 0.39 * regard - twitch - 0.08 * feed)
	_eye.position = Vector3(-0.057 - 0.013 * regard + 0.024 * grab - 0.021 * feed, 0.065 + 0.007 * regard - 0.011 * feed, 0.166)
	_loose_hem.rotation = Vector3(0.1 + 0.53 * _pulse(p, 0.58, 0.30), 0.4 * twitch, 0.58 * twitch + sin(seconds * 5.7) * 0.12)
	_gut.scale = Vector3(1.0 + 0.14 * gather + 0.09 * chew, 1.0 - 0.11 * feed, 1.0 + 0.24 * feed + 0.13 * brace)
	_open_mouth(clampf(0.13 + opening + 0.074 * tension - 0.10 * lunge, 0.022, 1.0), true)
	# El brazo izquierdo de la criatura queda frente a la manga derecha de la cámara.
	var lift = _body.to_local(mouth_world()) + Vector3(-0.018, -0.078 - 0.055 * bite_down, 0.067)
	var right_cuff = Vector3(-0.217 - 0.14 * pull - 0.23 * tear_right, 0.91 + 0.57 * grab + 0.05 * brace - 0.13 * tear_right, 0.1 + 0.79 * grab - 0.26 * tear_right)
	_reach(_arms[0], -1.0, right_cuff.lerp(lift, feed))
	var left_cuff = Vector3(0.25 + 0.19 * pull + 0.24 * tear_left, 0.85 + 0.57 * grab - 0.11 * brace - 0.21 * tear_left, 0.10 + 0.74 * grab - 0.24 * tear_left)
	var discard = smoothstep(LEFT_TEAR + 0.04, 0.70, p)
	_reach(_arms[1], 1.0, left_cuff.lerp(Vector3(0.39, 0.88, 0.56), discard))
	_hand_pose(_arms[0], 0.13 + grab * 0.77 - feed * 0.22 - release * 0.26, 0.24 * gather * (1.0 - grab), -1.0)
	_hand_pose(_arms[1], 0.10 + grab * 0.82 - discard * 0.86, 0.24 * gather + 0.22 * discard, 1.0)
	_legs[0].hip.rotation = Vector3(-0.26 * grab + 0.10 * brace, -0.12 * pull, -0.14 * tear_right)
	_legs[0].knee.rotation.x = 0.30 * grab + 0.17 * feed
	_legs[1].hip.rotation = Vector3(0.22 * grab - 0.20 * feed, 0.12 * tear_left, 0.19 * tear_left)
	_legs[1].knee.rotation.x = 0.13 * feed
	_spare_arm.rotation = Vector3(-0.045 - 0.61 * grab - 0.17 * brace + 0.23 * feed, 0.12 * regard + 0.30 * pull - 0.31 * tear_left, -0.17 * grab)
	_spare_elbow.rotation.x = -0.15 * grab - 0.32 * pull + 0.56 * tear_left + 0.43 * feed
	_spare_palm.rotation = Vector3(0.09 + 0.45 * tear_left, 0.34 * grab, 0.12 + 0.38 * twitch)
	if is_instance_valid(_capture):
		_draw_capture_arms(p, tremor)

func _pulse(p: float, center: float, width: float) -> float:
	return smoothstep(center - width, center, p) * (1.0 - smoothstep(center, center + width, p))

# Las mangas se prenden al agarre al inicio y se separan en dos tiempos.
func _draw_capture_arms(p: float, tremor: float) -> void:
	var grab = smoothstep(0.055, GRAB + 0.084, p)
	var feed = smoothstep(0.588, BITE + 0.018, p)
	var chew = smoothstep(BITE - 0.018, BITE + 0.11, p)
	var origins: Array[Vector3] = []
	var mouth = _capture.to_local(mouth_world())
	for index in range(2):
		var sleeve: Dictionary = _sleeves[index]
		var side = index * 2.0 - 1.0
		var tear = LEFT_TEAR if index == 0 else RIGHT_TEAR
		var strain = smoothstep(0.21 + index * 0.045, tear, p)
		var detach = smoothstep(tear, tear + 0.118, p)
		var stumble = _pulse(p, tear + 0.037, 0.087) * side
		var start = Vector3(side * 0.305 + stumble * 0.039, -0.66 + grab * 0.04, -0.34)
		var point = Vector3(side * (0.14 + 0.11 * grab + 0.071 * strain), -0.78 + 0.56 * grab + 0.106 * strain, -0.48 - grab * 0.29)
		var pin = _capture.to_local(grip_world(-side))
		pin = Vector3(clampf(pin.x - side * 0.021, -0.65, 0.65), clampf(pin.y - 0.043, -0.53, 0.31), clampf(pin.z + 0.036, -1.35, -0.53))
		point = point.lerp(pin, smoothstep(GRAB - 0.045, GRAB + 0.091, p))
		point.x += tremor * side * 1.25
		point.y += tremor * 0.66
		var tear_origin = start.lerp(point, 0.34)
		origins.append(tear_origin)
		var stump_move = smoothstep(tear - 0.012, tear + 0.095, p)
		var stump_retreat = smoothstep(0.60, 0.98, p)
		sleeve.stump.position = tear_origin + Vector3(side * (0.018 * stump_move + 0.22 * stump_retreat), -0.10 * stump_move - 0.29 * stump_retreat, 0.043 * stump_move)
		sleeve.stump.quaternion = Quaternion(Vector3.UP, (point - start).normalized())
		sleeve.stump.scale = Vector3.ONE * stump_move
		sleeve.stump.visible = stump_move >= 0.02 and p < 0.98
		var base = start
		var shrink = 1.0
		if index == 0:
			var fall = smoothstep(tear + 0.07, 0.76, p)
			point += Vector3(-0.50 * fall, -0.77 * fall * fall, -0.28 * fall)
			base = base.lerp(point + Vector3(-0.11, -0.25, 0.20), detach)
		else:
			point = point.lerp(mouth, feed)
			point.y += 0.093 * sin(feed * PI)
			shrink -= chew * 0.95
			base = base.lerp(point + Vector3(side * 0.13 * (1.0 - feed), -0.29 * shrink - 0.046, 0.22 * shrink), detach)
		var span = point - base
		var length = maxf(0.04, span.length())
		sleeve.arm.position = base
		sleeve.arm.quaternion = Quaternion(Vector3.UP, span.normalized())
		sleeve.arm.scale = Vector3(shrink, 1.0, shrink)
		sleeve.fabric.scale = Vector3(0.25 - 0.025 * strain * (1.0 - detach), length, 0.207 - 0.018 * strain * (1.0 - detach))
		sleeve.fabric.position.y = length * 0.5
		sleeve.wrist.position.y = length
		sleeve.wrist.rotation.x = 0.30 * strain - 0.14 * detach - 0.47 * feed
		for finger_index in range(sleeve.fingers.size()):
			var finger = sleeve.fingers[finger_index]
			finger.rotation.x = -0.64 * grab * (1.0 - strain) + 0.46 * strain - 0.72 * detach
			finger.rotation.z = (finger_index - 1.5) * (0.10 + 0.16 * strain)
		var torn_bloom = smoothstep(tear, tear + 0.025, p)
		sleeve.torn.scale = Vector3.ONE * torn_bloom
		sleeve.torn.rotation.x = PI
		sleeve.torn.visible = torn_bloom >= 0.02
		sleeve.arm.visible = p < (0.79 if index == 0 else 0.91)
	_draw_link_threads(p, origins)
	_draw_particles(_rip, p, origins, mouth, 0)
	_draw_particles(_scraps, p, origins, mouth, 1)
	_draw_particles(_drops, p, origins, mouth, 2)

# Interpola las hebras que todavía unen el puño con la tela que se rompe.
func _draw_link_threads(p: float, origins: Array[Vector3]) -> void:
	var batch = _tethers.multimesh
	_tethers.visible = p > 0.28 and p < RIGHT_TEAR + 0.13
	if not _tethers.visible:
		return
	for index in range(batch.instance_count):
		var side = index % 2
		var sleeve: Dictionary = _sleeves[side]
		var tear = LEFT_TEAR if side == 0 else RIGHT_TEAR
		var offset = Vector3(cos(index * 2.39), 0.0, sin(index * 2.39)) * 0.053
		var load = smoothstep(0.27 + 0.025 * side, tear - 0.025, p)
		var loose = smoothstep(tear, tear + 0.047, p)
		var thickness = lerpf(0.0055 * load, 0.012 * _pulse(p, tear + 0.035, 0.043 + (index % 4) * 0.011), loose)
		var start = origins[side] + offset + Vector3(0.0, 0.0, 0.081 * (1.0 - loose))
		var wrist = _capture.to_local(sleeve.wrist.global_position)
		var finish: Vector3 = (wrist.lerp(sleeve.arm.position, loose) + offset * 0.72) + Vector3(0.0, 0.0, 0.061 * (1.0 - loose))
		var transform = _span_transform(start, finish, thickness, thickness) if thickness > 0.001 and start.distance_squared_to(finish) > 0.001 else Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), start)
		batch.set_instance_transform(index, transform)

# Coloca cada resto con una trayectoria reproducible, sin añadir cuerpos físicos.
func _draw_particles(particles: MultiMeshInstance3D, p: float, origins: Array[Vector3], mouth: Vector3, kind: int) -> void:
	particles.visible = p >= LEFT_TEAR and p < 0.99
	if not particles.visible:
		return
	var batch = particles.multimesh
	var hidden = Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3.ZERO)
	for index in range(batch.instance_count):
		var side = index % 2
		var near_bite = kind == 2 and index >= batch.instance_count * 0.66
		var trigger = BITE if near_bite else LEFT_TEAR if side == 0 else RIGHT_TEAR
		var age = (p - trigger - (index % 7) * 0.002) / (0.43 if kind == 2 else 0.45)
		var envelope = smoothstep(0.0, 0.055, age) * (1.0 - smoothstep(0.42, 0.96, age))
		if envelope < 0.001:
			batch.set_instance_transform(index, hidden)
			continue
		var angle = index * 2.399963 + kind * 0.87
		var launch = Vector3(cos(angle) * (0.36 + (index % 13) * 0.060) + (side * 2 - 1) * 0.28,
			0.37 + sin(angle * 0.39) * 0.38 + (index % 11) * 0.042, -0.24 + sin(angle) * 0.49)
		var origin = mouth if near_bite else origins[side]
		var time = clampf(age, 0.0, 1.0)
		var location = origin + launch * time - Vector3.UP * time * time * 1.36
		var length = (0.027 + (index % 9) * 0.012) * envelope
		var spin = Vector3(index * 0.42 + 2.0 * time, index * -0.31, index * 0.25 + time * 4.3)
		var size = Vector3(0.01 * envelope, length, 0.01 * envelope)
		if kind == 1:
			size = Vector3(length * 0.41, length * 0.72, envelope * 0.005)
		if kind == 2:
			var drop = (0.004 + (index % 5) * 0.0025) * envelope
			size = Vector3(drop, drop * (1.3 + time * 1.8), drop * 0.82)
		var basis = Basis.from_euler(spin).scaled_local(size)
		batch.set_instance_transform(index, Transform3D(basis, location))
