extends SceneTree

const Rules = preload("res://scripts/rules.gd")
const GameFixture = preload("res://tests/game_fixture.gd")

var failures = 0


func _initialize() -> void:
	_run_tests.call_deferred()


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		failures += 1
		push_error(message)
	return condition


func _interact_at(game: Node, point: Vector3, kind: String) -> void:
	game.location = Vector3(point.x, 0.0, point.z)
	game._update_view()
	game._find_target()
	if _expect(game.target.get("kind", "") == kind, "El objetivo %s se detecta al acercarse" % kind):
		game.touch_use(true)
		game.touch_use(false)


func _cross_correct(game: Node) -> void:
	var previous_variant = game.run.variant
	var answer = game.run.puzzles[game.run.keys.size()].answer
	var door = game.hotel.doors.filter(func(record): return record.id == answer)[0]
	var approach = door.position + door.normal * 0.61
	_expect(not game.hotel.path(game.hotel.spawn, approach).is_empty(), "La puerta de la secuencia es accesible")
	_interact_at(game, approach, "door")
	_expect(game.run.phase == "key" and game.run.variant != previous_variant, "Usar la puerta correcta carga y reconfigura el ala del ritual")
	_expect(game.run.trial != null, "El hotel prepara la estación física del ritual al cargar el ala")
	_interact_at(game, game.hotel.key, "trial")
	# Soltar con C y mirar de nuevo a la estación no debe vaciar el índice de objetivos.
	game.leave_trial()
	_expect(game.interaction_points.all(func(record): return record.get("point") is Vector3), "Cerrar un ritual conserva los puntos del mapa")
	_interact_at(game, game.hotel.key, "trial")
	_expect(game.active_trial != null, "Se puede volver a enfocar y abrir cada ritual sin regenerar el ala")


# Las escenas narrativas avanzan por tiempo. La prueba usa el mismo método que el juego.
func _finish_story(game: Node, next: String) -> void:
	if not _expect(game.screen == "echo", "El juego muestra una escena narrativa en 3D"):
		return
	for tick in 6:
		if game.screen != "echo":
			break
		game._update_echo(3.0)
	_expect(game.screen == next, "La historia continúa automáticamente hacia %s" % next)


func _run_tests() -> void:
	# El servidor de vídeo sin pantalla inicia en 64×64. Las pruebas de entrada
	# necesitan una ventana equivalente a la que abre el juego en escritorio.
	root.size = Vector2i(1280, 720)
	var scene: PackedScene = load("res://main.tscn")
	if not _expect(scene != null, "La escena principal se puede cargar"):
		quit(1)
		return
	var game = scene.instantiate()
	root.add_child(game)
	current_scene = game
	game.set_process(false)
	game.set_physics_process(false)
	await process_frame
	_expect(ProjectSettings.get_setting("application/config/name") == "Deversoria-Tristia", "El proyecto usa el nombre definitivo")
	_expect(game._setting_value("quality", "corrupto", 0) == 0, "Un valor inválido de configuración conserva el tipo esperado")
	_expect(game._setting_value("sensitivity", 150.0, 52) == 100, "La sensibilidad se limita al rango del control")
	var room: AudioStreamWAV = game.sound.ambient.stream
	_expect(room.loop_end == roundi(room.get_length() * room.mix_rate), "El ambiente conserva el bucle completo con audio importado")
	GameFixture.record_audio(game)

	game.start_run("normal", 314)
	if not _expect(game.run.phase == "puzzle" and game.hotel.doors.size() == 3, "Una nueva partida carga el ala inicial con tres puertas"):
		await _finish_tests(game)
		return
	_expect(game.hotel.walkable(game.hotel.spawn), "El ala permite caminar desde la aparición")
	_expect(game.ui.shade.visible, "La exploración empieza en oscuridad total")
	_interact_at(game, game.hotel.note, "note")
	_expect(game.journal.is_empty(), "La oscuridad impide leer la nota")
	game.toggle_lamp()
	await physics_frame
	await process_frame
	_expect(not game.ui.shade.visible, "La linterna abre el campo visual")
	await _check_touch_look(game)
	_check_thread(game)
	_interact_at(game, game.hotel.note, "note")
	_expect(game.screen == "journal" and game.journal.has(0), "La nota se guarda en el diario")
	_check_door_pin(game)
	game.toggle_pause()
	_interact_at(game, game.hotel.archive, "archive")
	_expect(game.screen == "echo" and game.memory.chapter == 7 and not game.hotel.archive_is_visible(), "El hallazgo se convierte en una escena y retira el objeto")
	_finish_story(game, "journal")
	game.replay_record(0)
	_finish_story(game, "journal")
	game.choose_archive("investigate")
	_finish_story(game, "journal")
	game.toggle_pause()

	_cross_correct(game)
	var first_trial = game.active_trial
	if not _expect(first_trial != null and first_trial.id == "knots", "La primera prueba es el bolsillo del tapiz"):
		await _finish_tests(game)
		return
	for step in 50:
		game._update_trial(0.1)
	for knot in first_trial.solution:
		game.trial_action(knot)
	_expect(game.run.keys.size() == 1, "La interfaz del ritual entrega la primera llave")
	_finish_story(game, "playing")
	_expect(game.run.echoes_seen.has(0), "La primera llave deja constancia de su escena animada")

	game.start_capture()
	_expect(game.screen == "capture", "La captura activa la escena de La Descosida")
	game._update_capture(game.capture_duration * 0.5)
	_expect(game.capture_stage == 2, "La primera manga se desgarra antes de la segunda")
	game.finish_capture()
	_expect(game.run.repairs == 1 and game.run.keys.size() == 1, "La escena de captura en Normal regenera el hotel y conserva la llave")

	_cross_correct(game)
	_expect(game.active_trial != null and game.active_trial.id == "roller", "El segundo ritual es el rodillo")
	var last_strike = -1
	for tick in 220:
		if game.active_trial == null:
			break
		game._update_trial(0.05)
		if game.active_trial == null:
			break
		var tell = Rules.trial_signal(game.active_trial, game.trial_clock)
		if tell.phase == "pull" and tell.token != last_strike:
			last_strike = tell.token
			game.touch_use(true)
			game.touch_use(false)
	_expect(game.run.keys.size() == 2, "Tirar en los pulsos auténticos del rodillo entrega la segunda llave")
	_finish_story(game, "playing")

	_cross_correct(game)
	_expect(game.active_trial != null and game.active_trial.id == "seam", "El tercer ritual es la silla de zurcido")
	for step in 150:
		if game.active_trial == null:
			break
		var tell = Rules.trial_signal(game.active_trial, game.trial_clock + 0.1)
		game.touch_use(tell.active)
		game._update_trial(0.1)
	_expect(game.run.keys.size() == 3 and game.run.phase == "exit", "Abrir y soltar la costura según el pulso entrega la tercera llave")
	_finish_story(game, "playing")
	_expect(game.hotel.doors.size() == 1 and game.hotel.doors[0].id == "exit", "El vestíbulo contiene la salida")
	var exit_door = game.hotel.doors[0]
	_interact_at(game, exit_door.position + exit_door.normal * 0.61, "door")
	_expect(game.screen == "ending", "La puerta de salida abre la elección final")
	game.choose_ending("retain")
	_finish_story(game, "won")
	_expect(game.screen == "won" and game.run.ending == "retain", "El final elegido se muestra en pantalla")
	game.show_menu()
	_expect(game.screen == "menu" and game.run.is_empty(), "El final permite volver al menú principal")

	game.start_run("hard", 314)
	game.start_capture()
	game.finish_capture()
	_expect(game.run.repairs == 0 and game.run.phase == "puzzle" and game.run.keys.is_empty(), "La escena de captura en Difícil reinicia la partida")
	await _finish_tests(game)


func _finish_tests(game: Node) -> void:
	await GameFixture.close(game)
	if failures == 0:
		print("Proyecto de Deversoria-Tristia verificado")
	quit(0 if failures == 0 else 1)


# Prueba la acción real de marcar y recoger en casillas transitables y un cambio de planta.
func _check_thread(game: Node) -> void:
	game.location = game.hotel.spawn
	var mark = InputEventKey.new()
	mark.physical_keycode = KEY_T
	mark.pressed = true
	game._input(mark)
	_expect(game.trail_marks.count() == 1, "T deja una costura sobre el suelo actual")
	game._input(mark)
	_expect(game.trail_marks.count() == 0, "T recoge la costura cercana")
	game._input(mark)
	var sites: Array[Vector3] = [game.location]
	for cell in game.hotel.cells:
		var at: Vector3 = game.hotel.cell_center(cell)
		if game.hotel.walkable(at) and sites.all(func(site): return site.distance_to(at) > 1.0):
			sites.append(at)
			game.location = at
			game._input(mark)
			if sites.size() == 4:
				break
	_expect(game.trail_marks.count() == 3, "El carrete admite tres señalizaciones")
	Rules.trigger_blackout(game.run)
	game.rebuild("blackout")
	_expect(game.trail_marks.count() == 0, "El cambio de planta retira los hilos que quedaron en el suelo")
	Rules.end_blackout(game.run)
	game.hotel.set_blackout(false)


# El botón del álbum registra una hipótesis y no resuelve la lógica de campaña.
func _check_door_pin(game: Node) -> void:
	var candidate: Dictionary = game.run.doors[0]
	var button: Button = game.ui.find_child("Puerta%s" % candidate.number, true, false)
	if not _expect(button != null and button.icon != null, "Cada candidato tiene la marca que se ve en su placa"):
		return
	var revision: int = game.run.revision
	button.button_pressed = true
	button.pressed.emit()
	_expect(game.pinned_doors.get(0) == candidate.id and game.run.revision == revision, "Marcar una hipótesis no cruza la puerta")
	button.button_pressed = false
	button.pressed.emit()
	_expect(game.pinned_doors.is_empty(), "La ficha se puede desmarcar")

# Simula el inicio de un arrastre en el botón y otro en el pasillo, con índices distintos.
func _check_touch_look(game: Node) -> void:
	var previous: bool = game.prefs.touch
	game.prefs.touch = true
	game._set_screen("playing")
	await process_frame
	var initial: float = game.yaw
	var press = InputEventScreenTouch.new()
	press.index = 1
	press.pressed = true
	press.position = game.ui.touch_lamp.get_global_rect().get_center()
	game._unhandled_input(press)
	var drag = InputEventScreenDrag.new()
	drag.index = 1
	drag.relative = Vector2(6, 8)
	drag.position = press.position + drag.relative
	game._input(drag)
	_expect(is_equal_approx(game.yaw, initial), "Arrastrar sobre un botón táctil no gira la cámara")

	press.index = 2
	press.position = root.get_visible_rect().size * Vector2(0.55, 0.4)
	game._unhandled_input(press)
	drag.index = 2
	drag.position = press.position + drag.relative
	game._input(drag)
	_expect(not is_equal_approx(game.yaw, initial), "El dedo que empieza en el escenario puede mirar")
	press.pressed = false
	game._input(press)
	_expect(game.look_finger == -1, "Soltar el dedo libera el control de cámara")
	game.yaw = initial
	game.pitch = 0.0
	game.prefs.touch = previous
	game._set_screen("playing")
	game._update_view()
