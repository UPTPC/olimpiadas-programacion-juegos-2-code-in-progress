@tool
extends RefCounted
## Define y evalúa el encuadre de la captura mediante pistas de interpolación cúbica.

const Creature = preload("res://scripts/threat.gd")
const FULL_DURATION = Creature.CAPTURE_DURATION
const REDUCED_DURATION = 2.65
const CUES = [
	[0.10, "strain", "Algo tira de tus mangas."],
	[Creature.GRAB, "grip", "Los dedos de La Descosida se cierran sobre tus muñecas."],
	[Creature.LEFT_TEAR, "rip", "La primera costura se abre puntada a puntada."],
	[Creature.RIGHT_TEAR, "snap", "Levanta la otra manga. El hilo rojo sigue unido a ti."],
	[Creature.BITE, "bite", "La Descosida muerde el relleno. De su boca sale tu voz."],
	[0.88, "gnaw", ""],
]

# Values follow the grab, the opposite pulls, the first bite and the collapse.
const STAGING = [
	[0.00, Vector3(0.00, 1.58, 0.00), Vector3(0.22, 0.00, 0.00), Vector2(1.45, 0.64), 0.00],
	[0.12, Vector3(-0.03, 1.55, 0.04), Vector3(0.37, 0.03, -0.01), Vector2(2.20, 0.82), 0.00],
	[0.20, Vector3(0.01, 1.53, 0.10), Vector3(0.27, -0.055, 0.035), Vector2(2.85, 0.89), 0.00],
	[0.30, Vector3(-0.03, 1.54, 0.19), Vector3(0.13, 0.085, 0.025), Vector2(2.30, 1.20), 0.00],
	[0.38, Vector3(-0.05, 1.48, 0.22), Vector3(0.09, 0.17, 0.08), Vector2(2.46, 1.31), 0.00],
	[0.444, Vector3(0.069, 1.51, 0.30), Vector3(0.10, 0.12, -0.074), Vector2(1.62, 1.57), 0.015],
	[0.506, Vector3(0.05, 1.46, 0.22), Vector3(0.17, -0.16, -0.032), Vector2(2.20, 1.27), 0.00],
	[0.555, Vector3(-0.065, 1.41, 0.29), Vector3(0.17, -0.096, 0.095), Vector2(1.72, 1.59), 0.02],
	[0.65, Vector3(0.02, 1.44, 0.22), Vector3(0.31, 0.085, 0.03), Vector2(2.30, 1.25), 0.00],
	[0.737, Vector3(0.00, 1.46, 0.10), Vector3(0.38, 0.035, -0.015), Vector2(2.80, 1.54), 0.00],
	[0.80, Vector3(-0.04, 1.31, 0.21), Vector3(0.23, 0.05, -0.07), Vector2(1.25, 1.68), 0.10],
	[0.89, Vector3(-0.06, 1.21, 0.18), Vector3(0.19, 0.09, -0.16), Vector2(0.89, 1.05), 0.44],
	[1.00, Vector3(-0.08, 1.07, 0.20), Vector3(0.08, 0.12, -0.24), Vector2(0.14, 0.25), 1.00],
]

var _tracks: Animation

## Construye las pistas cúbicas de cámara, luces y fundido.
func _init() -> void:
	_tracks = Animation.new()
	_tracks.length = FULL_DURATION
	var keys = ["offset", "tilt", "light", "dark"]
	for column in keys.size():
		var track = _tracks.add_track(Animation.TYPE_VALUE)
		_tracks.track_set_path(track, NodePath(".:" + keys[column]))
		_tracks.track_set_interpolation_type(track, Animation.INTERPOLATION_CUBIC)
		for frame in STAGING:
			_tracks.track_insert_key(track, frame[0] * FULL_DURATION, frame[column + 1])

## Muestrea la cinemática en un avance normalizado y aplica movimiento reducido.
func frame(progress: float, reduced: bool = false) -> Dictionary:
	var time = clampf(progress, 0.0, 1.0) * FULL_DURATION
	var offset: Vector3 = _tracks.value_track_interpolate(0, time)
	var tilt: Vector3 = _tracks.value_track_interpolate(1, time)
	var light: Vector2 = _tracks.value_track_interpolate(2, time)
	var dark = clampf(float(_tracks.value_track_interpolate(3, time)), 0.0, 1.0)
	if reduced:
		offset = Vector3(0.0, lerpf(1.54, 1.37, smoothstep(0.66, 1.0, progress)), 0.13)
		tilt = Vector3(lerpf(0.31, 0.21, smoothstep(0.65, 1.0, progress)), 0.0, 0.0)
		light = Vector2(2.18, 1.13).lerp(Vector2(0.32, 0.29), smoothstep(0.79, 1.0, progress))
		dark = smoothstep(0.81, 0.99, progress)
	return {"offset": offset, "tilt": tilt, "light": light, "dark": dark}

## Limita la traslación de cámara mediante la geometría del pasillo.
func apply_view(camera: Camera3D, hotel: Node3D, origin: Vector3, yaw: float, shot: Dictionary) -> void:
	var mount = Basis(Vector3.UP, yaw)
	var shift = mount * Vector3(shot.offset.x, 0.0, shot.offset.z)
	if not hotel.walkable(origin + shift, 0.10):
		var clear = 0.0
		var blocked = 1.0
		for index in range(5):
			var reach = (clear + blocked) * 0.5
			if hotel.walkable(origin + shift * reach, 0.10):
				clear = reach
			else:
				blocked = reach
		shift *= clear
	camera.position = origin + shift + Vector3.UP * shot.offset.y
	var tilt: Vector3 = shot.tilt
	camera.rotation = Vector3(tilt.x, tilt.y + yaw, tilt.z)
