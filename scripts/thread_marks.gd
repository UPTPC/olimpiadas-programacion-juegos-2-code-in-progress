extends Node3D
## Guarda pequeñas costuras en el suelo del recorrido actual. No cambia la colisión.

const LIMIT = 3
const PICKUP_RADIUS = 0.78
const WEAVE = preload("res://assets/textures/thread.png")

var _knots: Array[MeshInstance3D] = []
var _mesh: ArrayMesh
var _material: StandardMaterial3D

## Devuelve el nudo al alcance, aunque la cámara esté mirando en otra dirección.
func knot_near(at: Vector3) -> int:
	var nearest = -1
	var best = PICKUP_RADIUS * PICKUP_RADIUS
	for index in _knots.size():
		var distance = _knots[index].position.distance_squared_to(at)
		if distance < best:
			best = distance
			nearest = index
	return nearest

func count() -> int:
	return _knots.size()

## Cose una señal o recoge la más cercana para volver a usar el hilo.
func toggle(at: Vector3, direction: Vector3) -> String:
	var nearby = knot_near(at)
	if nearby >= 0:
		_remove(nearby)
		return "removed"
	if count() >= LIMIT:
		return "full"
	if _mesh == null:
		_make_resources()
	var mark = MeshInstance3D.new()
	mark.mesh = _mesh
	mark.material_override = _material
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mark.visibility_range_end = 6.0
	add_child(mark)
	mark.position = Vector3(at.x, at.y + 0.041, at.z)
	mark.rotation.y = atan2(-direction.x, -direction.z)
	_knots.push_back(mark)
	return "placed"

## El movimiento de la planta desprende todo el hilo que quedó sobre el suelo.
func clear() -> void:
	while not _knots.is_empty():
		_remove(_knots.size() - 1)

func _remove(index: int) -> void:
	var mark = _knots.pop_at(index)
	remove_child(mark)
	mark.queue_free()

## Reutiliza una malla de puntadas y su material para todos los nudos activos.
func _make_resources() -> void:
	var surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var loop = PackedVector2Array()
	for index in range(25):
		var phase = TAU * float(index) / 24.0
		loop.append(Vector2(sin(phase) * 0.18, sin(phase * 2.0) * 0.102))
	var strands: Array[PackedVector2Array] = [
		loop,
		PackedVector2Array([Vector2.ZERO, Vector2(0.045, 0.095), Vector2(0.09, 0.15), Vector2(0.12, 0.24)]),
		PackedVector2Array([Vector2.ZERO, Vector2(-0.022, 0.10), Vector2(-0.09, 0.15), Vector2(-0.17, 0.17)]),
	]
	for strand in strands:
		for index in range(1, strand.size()):
			var before = strand[index - 1]
			var after = strand[index]
			var normal = (after - before).orthogonal().normalized() * 0.016
			for corner in [before - normal, before + normal, after + normal, before - normal, after + normal, after - normal]:
				surface.set_normal(Vector3.UP)
				surface.set_uv(corner * 4.0 + Vector2(0.5, 0.5))
				surface.add_vertex(Vector3(corner.x, 0.0, corner.y))
	_mesh = surface.commit()
	_material = StandardMaterial3D.new()
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.albedo_color = Color("#c69563")
	_material.albedo_texture = WEAVE
	_material.roughness = 0.96
	_material.emission_enabled = true
	_material.emission = Color("#b57e49")
	_material.emission_energy_multiplier = 0.22
