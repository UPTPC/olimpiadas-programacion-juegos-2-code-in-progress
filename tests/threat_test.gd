extends SceneTree

const Hotel = preload("res://scripts/hotel.gd")
const Threat = preload("res://scripts/threat.gd")
const Rules = preload("res://scripts/rules.gd")

var failures = 0

func _initialize() -> void:
	call_deferred("_run")

func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _run() -> void:
	var hotel = Hotel.new()
	root.add_child(hotel)
	var run = Rules.create_run("normal", 71)
	run.variant = 0
	hotel.build(run)
	var creature = Threat.new()
	root.add_child(creature)
	creature.reset(hotel, hotel.spawn, false)
	_expect(creature.position.distance_to(hotel.spawn) > 4.0 and hotel.walkable(creature.position, 0.26), "La Descosida aparece lejos y en una celda transitable.")
	_expect(not creature.hear(Vector3(999, 0, 999), "walk"), "Un ruido fuera de alcance no se registra.")

	creature.position = Vector3(0.5, 0.0, 1.0)
	var previous = creature.position
	_expect(creature.hear(Vector3(0.5, 0, -0.5), "walk"), "Un paso cercano se registra.")
	creature.tick(0.4, hotel.spawn, true)
	_expect(creature.position == previous and creature.mode == "frozen", "La luz inmoviliza a La Descosida.")
	_expect(creature.hear(Vector3(0.5, 0, -1.45), "walk"), "Se registra el segundo paso del rastro.")
	creature.tick(0.4, hotel.spawn, false)
	_expect(creature.mode == "inspect", "Al apagar la luz investiga el ruido que recuerda.")
	_expect(creature.hear(Vector3(0.5, 0, -2.4), "run"), "Se registra el tercer paso del rastro.")
	creature.grace = 0.0
	creature.tick(0.04, hotel.spawn, false)
	_expect(creature.tactic == "intercept", "Tres pasos consecutivos permiten anticipar la trayectoria.")
	var stayed_inside = true
	var searched = false
	for index in range(110):
		creature.tick(0.07, hotel.spawn, false)
		stayed_inside = stayed_inside and hotel.walkable(creature.position, 0.26)
		searched = searched or creature.mode == "search"
	_expect(stayed_inside, "La criatura permanece dentro de la geometría transitable.")
	_expect(searched, "Cuando se pierde el rastro, la criatura registra el área cercana.")
	_test_hearing_and_memory(creature, hotel)

	creature.position = hotel.spawn + Vector3.FORWARD * 0.2
	_expect(creature.tick(0.02, hotel.spawn, false), "La criatura puede capturar al jugador a corta distancia.")
	var camera = Camera3D.new()
	camera.position = hotel.spawn + Vector3.UP * 1.56
	root.add_child(camera)
	_test_capture(creature, camera, hotel.spawn)
	_test_director(creature, hotel)
	if failures == 0:
		print("IA y captura de La Descosida verificadas.")
	quit(failures)

func _test_hearing_and_memory(creature: Node3D, hotel: Node3D) -> void:
	creature.reset(hotel, hotel.spawn, false)
	creature.grace = 0.0
	var pair: Array[Vector3] = []
	for origin: Vector3 in hotel.anchors:
		for noise: Vector3 in hotel.anchors:
			var distance = origin.distance_squared_to(noise)
			if distance > 3.0 and distance < 19.0 and not hotel.clear_path(origin, noise):
				pair = [origin, noise]
				break
		if not pair.is_empty():
			break
	_expect(pair.size() == 2, "El ala de prueba ofrece una ruta con ruido amortiguado.")
	if pair.size() < 2:
		return
	creature.position = pair[0]
	_expect(creature.hear(pair[1], "breath"), "Un sonido amortiguado a corta distancia se oye.")
	creature.tick(0.085, hotel.spawn, false)
	_expect(creature.tactic == "listen" and creature.position == pair[0], "La criatura se detiene a localizar un ruido amortiguado.")
	creature.tick(0.27, hotel.spawn, false)
	_expect(creature.tactic != "listen", "Tras escuchar, reanuda la investigación.")
	creature.position = pair[1]
	creature.tick(0.085, hotel.spawn, false)
	_expect(creature.mode == "search" and creature._checked.size() == 1, "Al llegar, recuerda el sector que acaba de revisar.")

func _test_capture(creature: Node3D, camera: Camera3D, origin: Vector3) -> void:
	creature.position = origin + Vector3.FORWARD * 1.48
	creature.begin_capture(camera, 2)
	for reduced_duration in [Threat.CAPTURE_DURATION, 2.65]:
		creature.pose_capture(origin, 0.0, reduced_duration)
		var last = creature.mouth_world()
		var continuous = true
		for frame in range(1, 271):
			creature.pose_capture(origin, reduced_duration * frame / 270.0, reduced_duration)
			var mouth = creature.mouth_world()
			continuous = continuous and mouth.is_finite() and creature.grip_world(1).is_finite() and last.distance_to(mouth) < 0.17
			last = mouth
		_expect(continuous, "La mandíbula y los agarres tienen poses continuas en ambos modos de movimiento.")
	var time = Threat.CAPTURE_DURATION
	creature.pose_capture(origin, time * 0.34, time)
	_expect(creature._tethers.visible, "Las fibras tensas se ven durante la resistencia, antes de romperse.")
	creature.pose_capture(origin, time * 0.49, time)
	_expect(creature._sleeves[0].torn.visible and not creature._sleeves[1].torn.visible, "El primer desgarro se anticipa al segundo.")
	creature.pose_capture(origin, time * 0.66, time)
	var reference = creature._sleeves[1].arm.transform
	var fiber = creature._rip.multimesh.get_instance_transform(7)
	creature.pose_capture(origin, time * 0.13, time)
	creature.pose_capture(origin, time * 0.66, time)
	_expect(reference.is_equal_approx(creature._sleeves[1].arm.transform) and fiber.is_equal_approx(creature._rip.multimesh.get_instance_transform(7)), "Al mover el cursor de la vista previa se reproducen la misma pose y partículas.")
	creature.end_capture()
	_expect(creature._sleeves.is_empty() and creature._rip == null, "Los efectos y mangas se liberan al terminar la captura.")

# Comprueba el acecho de la partida, donde se conoce la dirección de cámara.
func _test_director(creature: Node3D, hotel: Node3D) -> void:
	var player = Vector3(0.0, 0.0, -1.0)
	var context = {"camera_forward": Vector3.FORWARD, "camera_visible": false, "reduced_motion": true}
	creature.reset(hotel, player, false)
	creature.grace = 0.0
	creature.position = Vector3(0.0, 0.0, 2.4)
	var initial: Vector3 = creature.position
	creature.tick(0.12, player, false, false, false, context)
	_expect(creature.mode == "pursuit" and creature.position.distance_to(player) < initial.distance_to(player), "Un jugador silencioso puede ser acechado por la espalda en la oscuridad.")
	context.camera_visible = true
	initial = creature.position
	creature.tick(0.12, player, false, false, false, context)
	_expect(creature.mode == "frozen" and creature.position.is_equal_approx(initial), "Ver la criatura con la cámara impide su desplazamiento aunque esté fuera del haz.")
	context.camera_visible = false
	creature.position = player + Vector3.BACK * 0.36
	_expect(creature.tick(0.02, player, false, true, false, context), "Si mira adelante puede ser capturado desde atrás durante un apagón.")

	# Usa un pasillo recto real para verificar aviso, origen y retirada.
	player = Vector3(-0.60, 0.0, 4.54)
	creature.reset(hotel, player, false)
	creature.position = Vector3(-0.48, 0.0, -6.71)
	creature.clock = creature.grace + 3.1
	context.camera_visible = true
	var warnings = 0
	var throws = 0
	var illusions = 0
	initial = creature.position
	for frame in range(20):
		creature.tick(0.10, player, true, false, true, context)
		for event: Dictionary in creature.take_events():
			match event.kind:
				"windup":
					warnings += 1
				"yarn":
					throws += 1
					_expect(event.from.is_finite() and event.target.is_equal_approx(player + Vector3.UP * 1.26), "La bola sale de la mano y se dirige al pecho en un punto fijo.")
				"illusion":
					illusions += 1
					_expect(event.at.distance_to(player) > 6.0 and event.at.distance_to(initial) > 2.7, "La silueta aparece lejos del jugador y separada de La Descosida.")
	_expect(warnings == 1 and throws == 1, "El ataque anuncia y lanza exactamente una vez con visión frontal a distancia.")
	_expect(illusions == 1, "El pasillo permite un señuelo distante no peligroso.")
	_expect(creature.position.is_equal_approx(initial), "Ni el señuelo ni el ataque desplazan a La Descosida delante de la cámara.")
	context.camera_visible = false
	creature.tick(0.11, player, false, false, true, context)
	_expect(creature.mode == "retreat" and creature.moving, "Cuando se aparta la cámara, la criatura se retira por el mapa.")
	creature.reset(hotel, player, false)
	_expect(creature.take_events().is_empty() and not creature._illusion.visible, "Un cambio de ala despeja ataques y siluetas del tramo anterior.")
