extends Node3D
## Representa con figuras de tela los recuerdos, las rutas del archivo y ambos desenlaces.

const WEAVE = preload("res://assets/textures/velvet.png")
const ECHOES = [
	{
		"title": "La reparación",
		"cues": ["echo_press", "snap"],
		"captions": ["Bajo la prensa hay una muñeca de tela.", "La prensa cose una ficha con tres puntadas.", "La segunda ficha tiene exactamente la misma firma."],
	},
	{
		"title": "El testimonio",
		"cues": ["echo_reel", "whisper"],
		"captions": ["Dos carretes cuelgan del mismo hilo.", "El primer carrete pulsa un ritmo entrecortado.", "La segunda pista emite el mismo pulso. Ambas voces eran tuyas."],
	},
	{
		"title": "La última salida",
		"cues": ["echo_thread", "door"],
		"captions": ["Dos figuras esperan delante del umbral.", "Una sola etiqueta une a los dos huéspedes.", "Al abrirse la salida, el hilo arrastra una figura. La otra sigue dentro."],
	},
	{
		"title": "El nombre que conservaste",
		"cues": ["echo_thread", "door"],
		"captions": ["La encargada te acerca la única etiqueta.", "Te coses el nombre en la manga.", "Tu otra ficha queda detrás de la puerta."],
	},
	{
		"title": "El nombre que cediste",
		"cues": ["echo_thread", "door"],
		"captions": ["La encargada te acerca la única etiqueta.", "Le devuelves la etiqueta a la otra figura.", "La figura sale con tu nombre. La encargada vuelve a acercarse a ti."],
	},
	{
		"title": "Los testimonios",
		"cues": ["echo_reel", "echo_press"],
		"captions": ["El personal coloca dos declaraciones bajo la prensa.", "Cada declaración pasa por un carrete distinto.", "Los hilos dibujan el mismo patrón. Las pistas siguen el orden de las llaves."],
	},
	{
		"title": "El circuito auxiliar",
		"cues": ["stitch", "cell_fit"],
		"captions": ["El conserje deja un circuito a oscuras.", "Un hilo enlaza el rodillo con la lámpara de salida.", "El circuito recupera la carga oculta en la tela."],
	},
]

const IVORY = Color("#b79c7d")
const OXBLOOD = Color("#8d2a36")
const UMBER = Color("#392b32")
const WAX = Color("#db9773")
const GREEN = Color("#749b8c")
const CORE_COUNT = 3
const BEAT_DURATION = [1.8, 2.15, 2.65]

var chapter = 0
var beat = 0
var seconds = 0.0
var disabled_motion = false
var focus: Vector3
var _active: Node3D
var _motion: Dictionary
var _fabric: Dictionary = {}
var _rings: Array[MeshInstance3D] = []
var _reels: Array[Node3D] = []

## Monta un escenario de tela con luz propia en un punto del hotel.
func open(index: int, point: Vector3, viewer: Vector3, reduced: bool) -> void:
	close()
	chapter = index
	beat = 0
	seconds = 0.0
	disabled_motion = reduced
	position = point
	var front = viewer - point
	rotation.y = atan2(front.x, front.z)
	focus = point + Vector3.UP * 1.0
	_active = Node3D.new()
	add_child(_active)
	var glow = OmniLight3D.new()
	glow.light_color = Color("#bbdfc9")
	glow.light_energy = 2.9
	glow.omni_range = 2.9
	glow.omni_attenuation = 1.72
	_active.add_child(glow)
	glow.position = Vector3(-0.24, 1.66, 0.75)
	var rim = OmniLight3D.new()
	rim.light_color = Color("#db7d77")
	rim.light_energy = 1.85
	rim.omni_range = 2.8
	_active.add_child(rim)
	rim.position = Vector3(0.48, 0.76, -0.36)
	_box(_active, Vector3(0, 0.54, 0), Vector3(1.16, 0.105, 0.64), UMBER)
	for side in [-1.0, 1.0]:
		_box(_active, Vector3(side * 0.49, 0.26, -0.14), Vector3(0.11, 0.55, 0.18), UMBER)
	for stitch in range(14):
		var seam = _box(_active, Vector3(-0.51 + stitch * 0.078, 0.593, 0.27), Vector3(0.036, 0.011, 0.016), WAX)
		seam.rotation.y = 0.64 if stitch % 2 == 0 else -0.64
	match chapter:
		0: _reconstruction()
		1: _recording()
		2, 3, 4: _departure()
		5, 6: _archive()
	update_pose(0.0)

## Retira los objetos del recuerdo y limpia las referencias de animación.
func close() -> void:
	if is_instance_valid(_active):
		remove_child(_active)
		_active.queue_free()
		_active = null
	_motion.clear()
	_reels.clear()
	_rings.clear()

## Devuelve el subtítulo descriptivo del momento actual.
func caption() -> String:
	return ECHOES[chapter].captions[beat]

## Cada beat se sostiene el tiempo suficiente para que se lea la acción o el subtítulo.
func beat_finished() -> bool:
	return seconds >= BEAT_DURATION[beat]

## Convierte el tiempo de los tres momentos en un avance uniforme.
func timeline_progress() -> float:
	var offset = 0.0
	for index in beat:
		offset += BEAT_DURATION[index]
	return clampf((offset + seconds) / 6.6, 0.0, 1.0)

## Inicia el siguiente momento y devuelve el sonido asociado.
func advance() -> String:
	assert(beat < 2)
	var cue: String = ECHOES[chapter].cues[beat]
	beat += 1
	seconds = 0.0
	update_pose(0.0)
	return cue

## Anima la acción de cada capítulo. Con movimiento reducido, presenta su resultado de inmediato.
func update_pose(delta: float) -> void:
	if not is_instance_valid(_active):
		return
	seconds += delta
	var grain = smoothstep(0.0, 0.75, seconds) if not disabled_motion else 1.0
	match chapter:
		0:
			var press_depth = 0.0
			if beat == 1:
				press_depth = (smoothstep(0.03, 0.32, seconds) - smoothstep(0.43, 0.93, seconds)) if not disabled_motion else 0.0
			_motion.press.position.y = -0.33 * press_depth
			_motion.mark.visible = beat > 1 or (beat == 1 and (seconds > 0.23 or disabled_motion))
			_motion.duplicate.visible = beat == 2
			_motion.duplicate.position = Vector3(0.31, lerpf(0.63, 1.02, grain), lerpf(-0.22, 0.08, grain))
			_motion.duplicate.rotation.x = lerpf(-1.12, 0.04, grain)
		1:
			if beat > 0 and not disabled_motion:
				for reel in _reels.size():
					if reel < beat:
						_reels[reel].rotation.z += delta * (5.7 if beat == 1 else (3.4 if reel == 0 else -3.7))
			for number in _rings.size():
				var ring = _rings[number]
				ring.visible = beat > 0 and (number < 2 or beat == 2)
				var phase = fposmod(seconds * 0.62 + number * 0.23, 1.0) if not disabled_motion else 0.24 + number * 0.14
				ring.scale = Vector3.ONE * (0.16 + phase * 0.95)
				var material: StandardMaterial3D = ring.material_override
				var tint = GREEN if number < 2 else WAX
				tint.a = sin(phase * PI) * 0.78
				material.albedo_color = tint
			_motion.bridge.visible = beat == 2
		2, 3, 4:
			var releases_player = chapter != 4
			_motion.thread.visible = beat >= 1
			_motion.thread.position.y = lerpf(0.91, 1.05, grain) if beat == 1 else 0.98
			_motion.door.position.y = lerpf(0.0, 0.64, grain) if beat == 2 else 0.0
			_motion.guest.position.z = lerpf(0.12, -0.45, grain) if beat == 2 else 0.12
			_motion.token.position.y = lerpf(1.17, 0.93, grain) if beat == 1 else 0.93 if beat == 2 else 1.17
			_motion.token.position.x = lerpf(-0.065, 0.20 if releases_player else -0.32, grain) if beat == 1 else (0.20 if releases_player else -0.32) if beat == 2 else -0.065
			if releases_player:
				_motion.guest.visible = beat < 2 or grain < 0.83
			else:
				_motion.guest.position.z = 0.12
				_motion.witness.position = Vector3(lerpf(-0.32, 0.025, grain), 0.56, lerpf(0.14, -0.46, grain)) if beat == 2 else Vector3(-0.32, 0.56, 0.14)
				_motion.witness.visible = beat < 2 or grain < 0.87
		5, 6:
			_motion.shuttle.position.x = lerpf(-0.33, 0.34, grain) if beat == 1 else 0.34 if beat == 2 else -0.33
			_motion.reveal.visible = beat == 2
			_motion.reading.light_energy = grain * 1.85 if beat == 2 else 0.0

## Representa la reparación con una mano, una prensa y dos fichas.
