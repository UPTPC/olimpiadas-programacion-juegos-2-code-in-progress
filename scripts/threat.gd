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
