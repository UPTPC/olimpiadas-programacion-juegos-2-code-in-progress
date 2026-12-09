extends Node3D
## Controla la mano y las mangas en primera persona desde una escena ligada a la cámara.

const WEAVE = "res://assets/textures/swatch.png"
const ORIGIN = Vector3(0.38, -0.52, -0.20)
const REPAIRS = ["#a76755", "#ae7281", "#899271"]

var _sleeve: MeshInstance3D
var _hand: Node3D
var _lamp: Node3D
var _thread: StandardMaterial3D
var _reach = 0.0

## Monta la manga, la mano y la linterna con mallas ligeras.
func _ready() -> void:
	var fabric = load(WEAVE)
	var sleeve = _cloth("#493e48", fabric, 0.14)
	var skin = _cloth("#cba083", fabric, 0.15)
	var grip = _cloth("#5b3b34", fabric, 0.10)
	_thread = _cloth("#a45b50", null, 0.13)
	var trim = _cloth("#695c45", fabric, 0.11)
	trim.metallic = 0.45
	trim.roughness = 0.47
	var lens = _cloth("#cab28b", null, 0.17)
	_sleeve = _tube(self, sleeve, Vector3.ZERO, 0.057, 0.092, 1.0)
	_hand = Node3D.new()
	add_child(_hand)
	var ball = SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 14
	ball.rings = 9
	_piece(_hand, ball, skin, Vector3.ZERO).scale = Vector3(0.059, 0.095, 0.033)
	var thumb = _piece(_hand, ball, skin, Vector3(-0.05, 0.011, 0.027))
	thumb.scale = Vector3(0.024, 0.053, 0.023)
	thumb.rotation.z = 0.44
	for index in range(5):
		var stitch = _piece(_hand, ball, _thread, Vector3(-0.035 + index * 0.018, -0.052, 0.028))
		stitch.scale = Vector3(0.003, 0.013, 0.004)
		stitch.rotation.z = 0.64
	_lamp = Node3D.new()
	add_child(_lamp)
	_tube(_lamp, grip, Vector3.ZERO, 0.045, 0.049, 0.20).rotation.x = PI * 0.5
	_tube(_lamp, trim, Vector3(0, 0, 0.103), 0.046, 0.046, 0.027).rotation.x = PI * 0.5
	_tube(_lamp, trim, Vector3(0, 0, -0.115), 0.045, 0.068, 0.065).rotation.x = PI * 0.5
	_tube(_lamp, grip, Vector3(0, 0, -0.150), 0.066, 0.066, 0.018).rotation.x = PI * 0.5
	_tube(_lamp, lens, Vector3(0, 0, -0.160), 0.054, 0.054, 0.005).rotation.x = PI * 0.5
	var button = BoxMesh.new()
	button.size = Vector3(0.031, 0.013, 0.045)
	_piece(_lamp, button, trim, Vector3(0, 0.044, -0.014))
	hide_pose()

## Define un material textil legible a corta distancia.
func _cloth(tint: String, fabric: Texture2D, emission: float) -> StandardMaterial3D:
	var surface = StandardMaterial3D.new()
	surface.albedo_color = Color(tint)
	surface.albedo_texture = fabric
	surface.roughness = 0.93
	surface.emission_enabled = true
	surface.emission = surface.albedo_color
	surface.emission_energy_multiplier = emission
	return surface

## Añade una malla controlada por la cámara sin sombras artificiales.
func _piece(parent: Node3D, shape: Mesh, surface: Material, at: Vector3) -> MeshInstance3D:
	var piece = MeshInstance3D.new()
	piece.mesh = shape
	piece.material_override = surface
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(piece)
	piece.position = at
	return piece

## Construye una pieza tubular del brazo o de la linterna.
func _tube(parent: Node3D, surface: Material, at: Vector3, top: float, bottom: float, length: float) -> MeshInstance3D:
	var shape = CylinderMesh.new()
	shape.top_radius = top
	shape.bottom_radius = bottom
	shape.height = length
	shape.radial_segments = 14
	return _piece(parent, shape, surface, at)

## Oculta el modelo en las pantallas que no muestran al jugador.
func hide_pose() -> void:
	_reach = 0.0
	hide()

## Interpola postura, agarre y respuesta al movimiento.
func update_pose(delta: float, active: bool, holding: bool, lamp_on: bool, stress: float, time: float,
		reduced: bool = false, repairs: int = 0) -> void:
	var target = 1.0 if holding else (0.57 if active else (0.29 if lamp_on else 0.0))
	_reach = target if reduced else lerpf(_reach, target, minf(1.0, delta * 10.0))
	visible = _reach > 0.025 and (lamp_on or active)
	if not visible:
		return
	var tremor = 0.0 if reduced else sin(time * 13.0) * (0.007 + stress * 0.016) * _reach
	var wrist = Vector3(0.23 - _reach * 0.07 + tremor, -0.47 + _reach * 0.19, -0.61 - _reach * 0.22)
	var span = wrist - ORIGIN
	_sleeve.position = ORIGIN + span * 0.5
	_sleeve.quaternion = Quaternion(Vector3.UP, span.normalized())
	_sleeve.scale.y = span.length()
	_hand.position = wrist
	_hand.rotation = Vector3(-0.65 - _reach * 0.37, 0.2, -0.29)
	_lamp.visible = lamp_on and not active
	_lamp.position = wrist + Vector3(0.02, 0.051, 0.0)
	_lamp.rotation = Vector3(0.11 + 2.0 * tremor, 0.26, -0.18)
	var stitch = Color(REPAIRS[(repairs - 1) % REPAIRS.size()]) if repairs > 0 else Color("#a45b50")
	if _thread.albedo_color != stitch:
		_thread.albedo_color = stitch
		_thread.emission = stitch
