extends SceneTree

const Hotel = preload("res://scripts/hotel.gd")
const HotelSignals = preload("res://scripts/hotel_signals.gd")
const DOORS = [
	{"id": "room-101", "number": "101"},
	{"id": "room-102", "number": "102"},
	{"id": "room-103", "number": "103"},
]
const EXIT = [{"id": "exit", "number": "SALIDA"}]

var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_check_world")


func _expect(condition: bool, context: String) -> void:
	if not condition:
		failures.append(context)


func _check_world() -> void:
	var hotel = Hotel.new()
	root.add_child(hotel)
	var same_units = HotelSignals.door_texture("room-111")
	_expect(same_units != HotelSignals.door_texture("room-121"), "Las puntadas distinguen puertas con las mismas unidades")
	_expect(same_units == HotelSignals.door_texture("room-111"), "La placa reutiliza el pictograma compartido")
	_expect(HotelSignals.door_texture("exit") == HotelSignals.object_texture("exit"), "La placa de salida y su interacción comparten el pictograma")
	for variant in 6:
		for lobby in [false, true]:
			var options = EXIT if lobby else DOORS
			hotel.build({"variant": variant, "doors": options, "keys": [], "trial": null})
			var label = "variante %d, vestíbulo %s" % [variant, lobby]
			_expect(hotel.get_node_or_null("Ala/EstandarteDelAla") != null, "Estandarte de orientación: " + label)
			_expect(hotel.walkable(hotel.spawn, 0.29), "Aparición: " + label)
			_expect(hotel.walkable(hotel.desk, 0.29), "Mesa: " + label)
			_expect(hotel._path_cursor == 0 and hotel._path_queue.is_empty(), "La planta nueva reinicia la búsqueda: " + label)
			_check_path_reuse(hotel, label)
			_expect(not hotel.path(hotel.spawn, hotel.desk).is_empty(), "Ruta a la mesa: " + label)
			_expect(hotel.doors.size() == options.size(), "Cantidad de puertas: " + label)
			for door in hotel.doors:
				_expect(hotel.walkable(door.position, 0.29), "Umbral transitable: %s  %s" % [label, door.id])
				_expect(not hotel.path(hotel.spawn, door.position).is_empty(), "Ruta a la puerta: %s  %s" % [label, door.id])
			_expect(hotel.rects.size() >= 6, "Atajos de servicio: " + label)
			_expect(hotel.battery_spots.size() == 1, "Batería presente: " + label)
			if hotel.battery_spots.size() == 1:
				var battery: Dictionary = hotel.battery_spots[0]
				_expect(battery.id == "wing-0", "ID de batería estable entre variantes: " + label)
				_expect(hotel.walkable(battery.position, 0.29), "Acceso a la batería: " + label)
				_expect(not hotel.path(hotel.spawn, battery.position).is_empty(), "Ruta a la batería: " + label)
				hotel.hide_battery(battery.id)
				_expect(hotel.battery_spots.is_empty(), "Batería retirada: " + label)
			_expect(hotel.echo_position.is_finite(), "Estación de eco presente: " + label)
			if hotel.echo_position.is_finite():
				_expect(hotel.walkable(hotel.echo_position, 0.29), "Acceso al eco: " + label)
				_expect(not hotel.path(hotel.spawn, hotel.echo_position).is_empty(), "Ruta al eco: " + label)
			if not lobby:
				_expect(hotel.archive_is_visible(), "Archivo visible: " + label)
				_expect(hotel.walkable(hotel.archive, 0.29), "Acceso al archivo: " + label)
				_expect(not hotel.path(hotel.spawn, hotel.archive).is_empty(), "Ruta al archivo: " + label)
				hotel.set_archive_visible(false)
				_expect(not hotel.archive_is_visible(), "Archivo retirado: " + label)
			await process_frame
	for id in ["knots", "roller", "seam"]:
		hotel.build({"variant": 2, "doors": DOORS, "keys": [], "trial": {"id": id, "progress": 0.0, "total": 3.0}})
		hotel.update_trial_visual(0.33)
		hotel.update_trial_visual(1.0)
		_expect(hotel.walkable(hotel.desk, 0.29), "Acceso a la estación: " + id)
		await process_frame
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("12 configuraciones, caché de rutas, 3 pruebas, accesos a baterías y estaciones de eco verificados.")
	quit(0 if failures.is_empty() else 1)


func _check_path_reuse(hotel: Hotel, label: String) -> void:
	for cell in hotel.cells:
		var target := hotel.cell_center(cell)
		if not hotel.walkable(target) or hotel.clear_path(hotel.spawn, target, 0.24):
			continue
		var route := hotel.path(hotel.spawn, target)
		if route.is_empty():
			continue
		var expanded: int = hotel._path_cursor
		var expected := route.duplicate()
		route.clear()
		_expect(expanded > 0 and hotel.path(hotel.spawn, target) == expected, "Replanificar devuelve la misma ruta independiente: " + label)
		_expect(hotel._path_cursor == expanded, "Replanificar desde la misma celda evita expandir nodos: " + label)
		return
	_expect(false, "Ruta sin paso directo para probar la caché: " + label)
