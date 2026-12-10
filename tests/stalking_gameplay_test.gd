extends SceneTree
## Verifica las uniones entre la presentación, la partida y la trampa de estambre.

const MAIN = preload("res://main.tscn")
const GameFixture = preload("res://tests/game_fixture.gd")
var failures = 0

func _initialize() -> void:
	call_deferred("_run")

func _expect(value: bool, message: String) -> void:
	if not value:
		failures += 1
		push_error(message)

func _run() -> void:
	var game = MAIN.instantiate()
	root.add_child(game)
	var audio := GameFixture.record_audio(game)
	game.set_process(false)
	game.set_physics_process(false)
	_expect(game.screen == "intro", "Tech-Flow se reproduce antes de mostrar el menú")
	game.toggle_pause()
	_expect(game.screen == "menu", "Saltar la presentación muestra el menú")
	game.start_run("normal", 813)
	_expect(audio.room_enabled, "Una nueva partida activa el ambiente")
	var point = game.location
	# El jugador recibe un ovillo a la altura del pecho dentro de un tramo transitable.
	var chest = point + Vector3.UP * 1.11
	var near = chest + Vector3(0.0, 0.0, -1.6)
	game.yarn.launch(near, chest)
	for tick in 35:
		game._update_yarn(1.0 / 60.0)
		if game.yarn.active:
			break
	_expect(game.yarn.active and game.yarn.sequence.size() == 5, "El impacto crea una secuencia en Normal")
	game._update_yarn(0.58)
	if game.yarn.active:
		var order = game.yarn.sequence.duplicate()
		var wrong = "2" if order[0] == "1" else "1"
		var before = game.yarn.time_left
		game.disentangle_input(wrong)
		_expect(game.yarn.step == 0 and game.yarn.time_left < before, "Una tecla incorrecta consume tiempo")
		game._update_yarn(0.20)
		for key in order:
			game.disentangle_input(key)
		_expect(not game.yarn.active, "La secuencia indicada libera al jugador")
		_expect(audio.cues.has("knot") and audio.cues.has("seam"), "El enredo emite señales distintas al resolver un nudo y al soltarse")

	# Una trayectoria que sale de planta se bloquea aunque el ovillo siga por encima del suelo.
	game.yarn.launch(near, chest + Vector3(8, 0, 0))
	var crossed = false
	for tick in 80:
		if game.yarn.update(1.0 / 60.0, point, game.hotel, false) == "blocked":
			crossed = true
			break
	_expect(crossed and not game.yarn.active, "El lanzamiento se detiene en los límites de la planta")
	await GameFixture.close(game)
	if failures == 0:
		print("Presentación Tech-Flow e impacto, bloqueo y liberación del estambre verificados")
	quit(1 if failures != 0 else 0)
