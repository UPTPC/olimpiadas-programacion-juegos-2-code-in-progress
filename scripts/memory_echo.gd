extends Node3D
## Representa con figuras de tela los recuerdos, las rutas del archivo y ambos desenlaces.

const WEAVE = preload("res://assets/textures/velvet.png")
const ECHOES = [
	{
		"title": "La reparación",
		"cues": ["echo_press", "snap"],
		"captions": ["Tu muñeca.", "[Golpe de prensa]", "Dos fichas. Una firma."],
	},
	{
		"title": "El testimonio",
		"cues": ["echo_reel", "whisper"],
		"captions": ["[Giro de carretes]", "[Tu voz en la primera cinta]", "[Tu voz en la segunda cinta]"],
	},
	{
		"title": "La última salida",
		"cues": ["echo_thread", "door"],
		"captions": ["Dos huéspedes.", "Una etiqueta.", "[La puerta se abre]"],
	},
	{
		"title": "El nombre que conservaste",
		"cues": ["echo_thread", "door"],
		"captions": ["Tu nombre.", "[Tres puntadas]", "Él sigue dentro."],
	},
	{
		"title": "El nombre que cediste",
		"cues": ["echo_thread", "door"],
		"captions": ["Tu nombre.", "[El hilo cambia de mano]", "Sale con tu nombre."],
	},
	{
		"title": "Los testimonios",
		"cues": ["echo_reel", "echo_press"],
		"captions": ["Dos declaraciones.", "[Golpe de prensa]", "El mismo patrón."],
	},
	{
		"title": "El circuito auxiliar",
		"cues": ["stitch", "cell_fit"],
		"captions": ["[Silencio eléctrico]", "[El hilo cierra el circuito]", "[Vuelve la carga]"],
	},
	{
		"title": "Libro de entrega",
		"cues": ["echo_press", "rip"],
		"captions": ["03:17", "[La prensa estampa el recibo]", "Firmaste dos veces."],
	},
	{
		"title": "Parte de lavandería",
		"cues": ["click", "motor"],
		"captions": ["[Zumbido del rodillo]", "[Se corta la corriente]", "[El rodillo sigue girando]"],
	},
	{
		"title": "Orden de evacuación",
		"cues": ["stitch", "door"],
		"captions": ["[Cruje el perchero]", "Dos firmas.", "Una salida."],
	},
]

const IVORY = Color("#b79c7d")
const OXBLOOD = Color("#8d2a36")
const UMBER = Color("#392b32")
const WAX = Color("#db9773")
const GREEN = Color("#749b8c")
const CORE_COUNT = 3
const ARCHIVE_START = 7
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
		0, 7: _reconstruction()
		1: _recording()
		2, 3, 4: _departure()
		5, 6: _archive()
		8: _laundry_record()
		9: _evacuation_record()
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
		0, 7:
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
		8:
			_motion.current.light_energy = 1.4 if beat == 0 else 0.0
			if not disabled_motion:
				_motion.drum.rotation.x += delta * (2.1 if beat == 0 else 0.94 if beat == 1 else 3.0)
			_motion.sheet.position.z = 0.13 + (0.22 if beat == 0 else lerpf(0.22, -0.04, grain) if beat == 1 else lerpf(-0.04, -0.13, grain))
			_motion.signature.visible = beat == 2
		9:
			_motion.tag_a.visible = beat >= 1
			_motion.tag_b.visible = beat >= 1
			_motion.tag_a.position.x = lerpf(-0.11, -0.31, grain) if beat == 1 else -0.31
			_motion.tag_b.position.x = lerpf(0.11, 0.31, grain) if beat == 1 else lerpf(0.31, 0.09, grain)
			_motion.tag_b.rotation.z = 0.15 if beat == 1 else lerpf(0.15, -0.1, grain)
			_motion.barrier.position.y = lerpf(0.0, 0.56, grain) if beat == 2 else 0.0

## Representa la reparación con una mano, una prensa y dos fichas.
func _reconstruction() -> void:
	_box(_active, Vector3(0, 0.82, -0.28), Vector3(0.92, 0.42, 0.095), UMBER)
	_box(_active, Vector3(0, 1.27, -0.09), Vector3(0.77, 0.11, 0.30), UMBER)
	for side in [-1.0, 1.0]:
		_box(_active, Vector3(side * 0.35, 0.96, -0.04), Vector3(0.078, 0.69, 0.10), IVORY)
	var press = _piece(_active, Vector3.ZERO)
	_box(press, Vector3(0.03, 1.08, 0.08), Vector3(0.25, 0.12, 0.22), OXBLOOD)
	_box(press, Vector3(0.03, 1.22, 0.09), Vector3(0.06, 0.22, 0.06), WAX)
	_motion.press = press
	var wrist = _piece(_active, Vector3(-0.12, 0.65, 0.061))
	wrist.rotation.y = -0.18
	_wool(wrist, Vector3(-0.12, 0.0, 0.0), Vector3(0.23, 0.074, 0.094), IVORY)
	_wool(wrist, Vector3(0.074, 0.01, 0.026), Vector3(0.105, 0.061, 0.086), IVORY)
	for finger in range(4):
		_wool(wrist, Vector3(0.17 + 0.011 * (finger % 2), 0.005, -0.025 + finger * 0.038), Vector3(0.065, 0.027, 0.016), IVORY)
	_wool(wrist, Vector3(0.068, 0.02, 0.12), Vector3(0.06, 0.035, 0.024), IVORY)
	for stitch in range(4):
		var seam = _box(wrist, Vector3(-0.16 + stitch * 0.037, 0.074, 0.04), Vector3(0.024, 0.011, 0.022), OXBLOOD)
		seam.rotation.y = 0.61 if stitch % 2 else -0.61
	var mark = _piece(_active, Vector3(0.03, 0.65, 0.12))
	_tag(mark, OXBLOOD)
	mark.rotation.x = -1.32
	_motion.mark = mark
	_motion.duplicate = _piece(_active, Vector3.ZERO)
	_tag(_motion.duplicate, OXBLOOD)

## Representa la coincidencia de los testimonios con carretes y pulsos de hilo.
func _recording() -> void:
	_box(_active, Vector3(0, 0.91, -0.19), Vector3(0.90, 0.65, 0.10), UMBER)
	for side in [-1.0, 1.0]:
		var reel = _piece(_active, Vector3(side * 0.27, 1.02, -0.07))
		_reels.append(reel)
		_wool(reel, Vector3.ZERO, Vector3(0.225, 0.225, 0.048), OXBLOOD)
		for angle in range(6):
			var offset = angle * TAU / 6.0
			_wool(reel, Vector3(cos(offset), sin(offset), 0.042) * 0.13, Vector3(0.042, 0.035, 0.026), UMBER)
		_wool(reel, Vector3(0, 0, 0.055), Vector3(0.06, 0.06, 0.023), IVORY)
	_motion.bridge = _box(_active, Vector3(0, 0.86, 0.06), Vector3(0.57, 0.016, 0.024), WAX)
	for index in range(4):
		var material = StandardMaterial3D.new()
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.no_depth_test = false
		var torus = TorusMesh.new()
		torus.inner_radius = 0.45
		torus.outer_radius = 0.49
		torus.rings = 24
		torus.ring_segments = 8
		var ring = _mesh(_active, torus, material, Vector3(0, 1.02, 0.16 + index * 0.034))
		ring.rotation.x = PI * 0.5
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_rings.append(ring)

## Representa la identidad disputada en un umbral con dos figuras y una etiqueta.
func _departure() -> void:
	for side in [-1.0, 1.0]:
		_box(_active, Vector3(side * 0.23, 1.04, -0.24), Vector3(0.055, 0.89, 0.095), IVORY)
	_box(_active, Vector3(0, 1.48, -0.24), Vector3(0.50, 0.077, 0.12), IVORY)
	_motion.door = _piece(_active, Vector3.ZERO)
	_box(_motion.door, Vector3(0, 1.01, -0.255), Vector3(0.37, 0.80, 0.059), OXBLOOD)
	_motion.witness = _hooded(Vector3(-0.32, 0.56, 0.14), UMBER)
	_motion.guest = _hooded(Vector3(0.19, 0.56, 0.12), IVORY)
	_motion.thread = _box(_active, Vector3(-0.065, 0.98, 0.19), Vector3(0.51, 0.019, 0.026), OXBLOOD)
	_motion.token = _piece(_active, Vector3(-0.065, 1.17, 0.18))
	_tag(_motion.token, OXBLOOD)

## El archivo reconstruye un testimonio o enciende físicamente el circuito auxiliar.
func _archive() -> void:
	_box(_active, Vector3(0, 0.94, -0.16), Vector3(0.97, 0.57, 0.13), UMBER)
	for side in [-1.0, 1.0]:
		var record = _piece(_active, Vector3(side * 0.32, 0.93, -0.052))
		_tag(record, OXBLOOD if side < 0.0 else GREEN)
	_box(_active, Vector3(0, 0.82, 0.12), Vector3(0.82, 0.033, 0.037), WAX)
	_motion.shuttle = _wool(_active, Vector3(-0.33, 0.8, 0.15), Vector3(0.075, 0.052, 0.052), OXBLOOD)
	_motion.reveal = _piece(_active, Vector3(0, 1.11, 0.06))
	if chapter == 5:
		_tag(_motion.reveal, IVORY)
	else:
		_wool(_motion.reveal, Vector3.ZERO, Vector3(0.16, 0.09, 0.055), GREEN)
	var light = OmniLight3D.new()
	_active.add_child(light)
	light.position = Vector3(0.0, 1.11, 0.22)
	light.light_color = Color("#edb880") if chapter == 5 else Color("#9fd4bd")
	light.omni_range = 1.5
	_motion.reading = light

## Un tambor estampado permite ver el giro incluso después de que muere su piloto.
func _laundry_record() -> void:
	_box(_active, Vector3(0, 0.9, -0.20), Vector3(1.01, 0.63, 0.25), UMBER)
	var drum = _piece(_active, Vector3(0, 0.96, -0.02))
	var roller = CylinderMesh.new()
	roller.top_radius = 0.145
	roller.bottom_radius = 0.145
	roller.height = 0.71
	roller.radial_segments = 18
	_mesh(drum, roller, _material(OXBLOOD), Vector3.ZERO).rotation.z = PI * 0.5
	for offset in range(4):
		var angle = offset * TAU / 4.0
		var groove = _box(drum, Vector3(0.0, cos(angle) * 0.148, sin(angle) * 0.148), Vector3(0.69, 0.009, 0.016), WAX)
		groove.rotation.x = angle
	_motion.drum = drum
	_motion.sheet = _box(_active, Vector3(0, 0.72, 0.16), Vector3(0.49, 0.038, 0.56), IVORY)
	_motion.sheet.rotation.x = -0.35
	_motion.signature = _piece(_motion.sheet, Vector3(0.15, 0.029, 0.17))
	_motion.signature.rotation.x = -PI * 0.5
	_tag(_motion.signature, OXBLOOD)
	_motion.current = OmniLight3D.new()
	_active.add_child(_motion.current)
	_motion.current.position = Vector3(0.38, 1.13, 0.10)
	_motion.current.light_color = Color("#acf4bf")
	_motion.current.omni_range = 1.3

## Las dos firmas salen de un abrigo. El vano solo libera una ficha.
func _evacuation_record() -> void:
	_box(_active, Vector3(0, 1.08, -0.23), Vector3(1.04, 0.76, 0.09), UMBER)
	_box(_active, Vector3(0, 1.38, -0.07), Vector3(0.85, 0.028, 0.046), WAX)
	for side in [-1.0, 1.0]:
		_box(_active, Vector3(side * 0.19, 1.05, -0.10), Vector3(0.059, 0.62, 0.06), IVORY)
	var coat = _wool(_active, Vector3(0, 1.01, 0.03), Vector3(0.28, 0.31, 0.071), OXBLOOD)
	coat.rotation.z = 0.07
	_motion.barrier = _piece(_active, Vector3.ZERO)
	_box(_motion.barrier, Vector3(0, 1.03, -0.065), Vector3(0.30, 0.55, 0.052), OXBLOOD)
	_motion.tag_a = _piece(_active, Vector3(-0.2, 0.95, 0.17))
	_motion.tag_b = _piece(_active, Vector3(0.2, 0.95, 0.17))
	_tag(_motion.tag_a, OXBLOOD)
	_tag(_motion.tag_b, OXBLOOD)

## Construye una figura encapuchada de tela.
func _hooded(at: Vector3, color: Color) -> Node3D:
	var figure = _piece(_active, at)
	_wool(figure, Vector3(0, 0.26, 0), Vector3(0.14, 0.23, 0.10), color)
	_wool(figure, Vector3(0.015, 0.50, -0.011), Vector3(0.095, 0.115, 0.083), color)
	for side in [-1.0, 1.0]:
		var limb = _wool(figure, Vector3(side * 0.11, 0.24, 0.021), Vector3(0.044, 0.17, 0.042), color)
		limb.rotation.z = side * 0.27
	return figure

## Modela una ficha cosida con la firma que comparten los huéspedes.
func _tag(parent: Node3D, color: Color) -> void:
	_box(parent, Vector3.ZERO, Vector3(0.185, 0.119, 0.023), color)
	for point in range(3):
		var stitch = _box(parent, Vector3(-0.043 + point * 0.041, 0, 0.016), Vector3(0.013, 0.06, 0.008), WAX)
		stitch.rotation.z = -0.5

## Crea un pivote para mover un objeto o conjunto de mallas.
func _piece(parent: Node3D, at: Vector3) -> Node3D:
	var piece = Node3D.new()
	parent.add_child(piece)
	piece.position = at
	return piece

## Monta un volumen rectangular de utilería.
func _box(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh = BoxMesh.new()
	mesh.size = size
	return _mesh(parent, mesh, _material(color), at)

## Monta una malla curvada para figuras y accesorios.
func _wool(parent: Node3D, at: Vector3, radius: Vector3, color: Color) -> MeshInstance3D:
	var sphere = SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 16
	sphere.rings = 8
	var model = _mesh(parent, sphere, _material(color), at)
	model.scale = radius
	return model

## Instancia una malla narrativa con material y posición.
func _mesh(parent: Node3D, mesh: Mesh, material: Material, at: Vector3) -> MeshInstance3D:
	var object = MeshInstance3D.new()
	object.mesh = mesh
	object.material_override = material
	parent.add_child(object)
	object.position = at
	return object

## Reutiliza materiales textiles por color entre escenas.
func _material(color: Color) -> StandardMaterial3D:
	if not _fabric.has(color):
		var textile = StandardMaterial3D.new()
		textile.albedo_color = color
		textile.albedo_texture = WEAVE
		textile.uv1_scale = Vector3(2.4, 2.4, 1.0)
		textile.roughness = 0.98
		_fabric[color] = textile
	return _fabric[color]
