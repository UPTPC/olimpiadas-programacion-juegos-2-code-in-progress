extends SceneTree

const Rules = preload("res://scripts/rules.gd")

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

	game.start_run("normal", 314)
	if not _expect(game.run.phase == "puzzle" and game.hotel.doors.size() == 3, "Una nueva partida carga el ala inicial con tres puertas"):
		quit(1)
		return
	_expect(game.hotel.walkable(game.hotel.spawn), "El ala permite caminar desde la aparición")
	_expect(game.ui.shade.visible, "La exploración empieza en oscuridad total")
	_interact_at(game, game.hotel.note, "note")
	_expect(game.journal.is_empty(), "La oscuridad impide leer la nota")
	game.toggle_lamp()
	await physics_frame
	await process_frame
	_expect(not game.ui.shade.visible, "La linterna abre el campo visual")
	_interact_at(game, game.hotel.note, "note")
	_expect(game.screen == "journal" and game.journal.has(0), "La nota se guarda en el diario")
	game.toggle_pause()
	_interact_at(game, game.hotel.archive, "archive")
	_expect(game.screen == "journal" and not game.hotel.archive_is_visible(), "Leer el archivo guarda el documento y retira el objeto")
	game.choose_archive("investigate")
	_finish_story(game, "journal")
	game.toggle_pause()

	_cross_correct(game)
	var first_trial = game.active_trial
	if not _expect(first_trial != null and first_trial.id == "knots", "La primera prueba es el bolsillo del tapiz"):
		quit(1)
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
	await process_frame
	if failures == 0:
		print("Proyecto de Deversoria-Tristia verificado")
	quit(0 if failures == 0 else 1)
