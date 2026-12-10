extends SceneTree

const Hotel = preload("res://scripts/hotel.gd")
const DOORS = [
	{"id": "room-101", "number": "101"},
	{"id": "room-102", "number": "102"},
	{"id": "room-103", "number": "103"},
]
const EXIT = [{"id": "exit", "number": "SALIDA"}]
const CASES_PER_LAYOUT := 252
const TARGETS_PER_LAYOUT := 25
const MEASUREMENTS := 5
const DEFAULT_REPETITIONS := 8
const MAX_REPETITIONS := 200


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var arguments := OS.get_cmdline_user_args()
	var repetitions := _read_repetitions(arguments)
	if repetitions == 0:
		printerr("Uso: godot --headless --path . --script res://tools/medir-navegacion.gd -- <hotel-anterior.gd> [repeticiones entre 1 y %d]" % MAX_REPETITIONS)
		quit(2)
		return

	var baseline_source := FileAccess.get_file_as_string(arguments[0])
	if baseline_source.is_empty():
		printerr("No se pudo leer el script de referencia: %s" % arguments[0])
		quit(2)
		return
	var baseline_script := GDScript.new()
	baseline_script.source_code = baseline_source
	if baseline_script.reload() != OK or not baseline_script.can_instantiate():
		printerr("No se pudo cargar el script de referencia.")
		quit(2)
		return
	var baseline := baseline_script.new() as Node3D
	if baseline == null or not baseline.has_method("build") or not baseline.has_method("path"):
		printerr("La referencia debe ser una versión de scripts/hotel.gd.")
		quit(2)
		return

	var current := Hotel.new()
	root.add_child(baseline)
	root.add_child(current)
	var random := RandomNumberGenerator.new()
	random.seed = 2027
	var durations := Vector2i.ZERO
	var compared := 0
	var calls := 0
	for layout in 6:
		for is_lobby in [false, true]:
			var data := {"variant": layout, "doors": EXIT if is_lobby else DOORS, "keys": [], "trial": null}
			baseline.build(data, true)
			current.build(data, true)
			if not _compare_routes(baseline, current, random, layout, is_lobby):
				quit(1)
				return
			compared += CASES_PER_LAYOUT
			var targets := _benchmark_targets(current)
			if targets.size() != TARGETS_PER_LAYOUT:
				printerr("Faltan destinos de prueba en el plano %d, vestíbulo %s." % [layout, is_lobby])
				quit(1)
				return
			var medians := _time_layout(baseline, current, targets, repetitions)
			durations += medians
			calls += repetitions * targets.size()
			print("Plano %d, vestíbulo %s: %.2f / %.2f ms" % [layout, is_lobby, medians.x / 1000.0, medians.y / 1000.0])
			await process_frame

	print("%d rutas idénticas en 12 configuraciones." % compared)
	print("%d consultas por corrida. Suma de medianas de %d mediciones por plano: antes %.2f ms, ahora %.2f ms." % [
		calls, MEASUREMENTS, durations.x / 1000.0, durations.y / 1000.0,
	])
	quit()


func _read_repetitions(arguments: PackedStringArray) -> int:
	if arguments.size() == 1:
		return DEFAULT_REPETITIONS
	if arguments.size() != 2 or not arguments[1].is_valid_int():
		return 0
	var repetitions := arguments[1].to_int()
	return repetitions if repetitions >= 1 and repetitions <= MAX_REPETITIONS else 0


func _compare_routes(baseline: Node3D, current: Node3D, random: RandomNumberGenerator, layout: int, is_lobby: bool) -> bool:
	for index in CASES_PER_LAYOUT:
		var start_cell: Vector2i = current.cells[random.randi_range(0, current.cells.size() - 1)]
		var end_cell: Vector2i = current.cells[random.randi_range(0, current.cells.size() - 1)]
		var origin: Vector3 = current.spawn if index % 9 > 4 else current.cell_center(start_cell)
		var destination: Vector3 = current.cell_center(end_cell)
		if index % 14 == 0:
			destination += Vector3(23.0, 0.0, -27.0)
		elif index % 5 == 0:
			destination -= Vector3(0.5, 0.0, 0.5)
		if current.path(origin, destination) != baseline.path(origin, destination):
			printerr("Ruta distinta en plano %d, vestíbulo %s, de %s a %s." % [layout, is_lobby, origin, destination])
			return false
	return true


func _benchmark_targets(hotel: Node3D) -> Array[Vector3]:
	var targets: Array[Vector3] = []
	for cell in hotel.cells:
		var destination: Vector3 = hotel.cell_center(cell)
		if hotel.walkable(destination, 0.24) and not hotel.clear_path(hotel.spawn, destination, 0.24) and not hotel.path(hotel.spawn, destination).is_empty():
			targets.append(destination)
			if targets.size() == TARGETS_PER_LAYOUT:
				break
	return targets


func _time_layout(baseline: Node3D, current: Node3D, targets: Array[Vector3], repetitions: int) -> Vector2i:
	var before: Array[int] = []
	var after: Array[int] = []
	for measurement in MEASUREMENTS:
		if measurement % 2 == 0:
			before.append(_time_routes(baseline, current.spawn, targets, repetitions))
			after.append(_time_routes(current, current.spawn, targets, repetitions))
		else:
			after.append(_time_routes(current, current.spawn, targets, repetitions))
			before.append(_time_routes(baseline, current.spawn, targets, repetitions))
	before.sort()
	after.sort()
	return Vector2i(before[2], after[2])


func _time_routes(hotel: Node3D, origin: Vector3, targets: Array[Vector3], repetitions: int) -> int:
	var started := Time.get_ticks_usec()
	for repetition in repetitions:
		for destination in targets:
			hotel.path(origin, destination)
	return Time.get_ticks_usec() - started
