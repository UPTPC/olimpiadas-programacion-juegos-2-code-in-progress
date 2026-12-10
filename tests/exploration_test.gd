extends SceneTree

const Game = preload("res://main.tscn")
const Rules = preload("res://scripts/rules.gd")
const Sound = preload("res://scripts/sound_design.gd")
const GameFixture = preload("res://tests/game_fixture.gd")

var failures = 0

func _initialize() -> void:
	call_deferred("_test")

func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)

func _test() -> void:
	var game = Game.instantiate()
	root.add_child(game)
	GameFixture.record_audio(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.start_run("normal", 813)
	var pickup = game.hotel.battery_spots[0]
	game.location = pickup.position
	game._update_view()
	game.touch_use(true)
	_expect(game.run.spare_batteries == 1 and game.run.batteries_taken.has(pickup.id), "E recoge un repuesto sin consumirlo")
	Rules.trigger_blackout(game.run)
	game.rebuild("blackout")
	_expect(game.hotel.battery_spots.is_empty(), "El repuesto recogido no reaparece tras un apagón")
	game.start_capture()
	game.finish_capture()
	_expect(game.run.spare_batteries == 1 and game.hotel.battery_spots.is_empty(), "Normal conserva inventario y recogidas")
	game.flashlight = true
	game.battery = 0.1
	game._update_lamp(1.0)
	_expect(game.flashlight and game.battery >= 41 and game.run.spare_batteries == 0, "La linterna usa el repuesto al agotarse")
	game.run.spare_batteries = 1
	game.battery = 46
	game.use_battery()
	_expect(is_equal_approx(game.battery, 88.0) and game.run.spare_batteries == 0, "La recarga manual suma carga y consume un repuesto")

	for chapter in 3:
		game.location = game.hotel.echo_position
		game._update_view()
		game.touch_use(true)
		_expect(game.screen == "echo" and game.memory.chapter == chapter, "E abre el recuerdo tridimensional del ala")
		if game.screen != "echo":
			break
		if chapter == 0:
			game.close_echo(false)
			_expect(game.screen == "playing" and game.run.echoes_seen.is_empty(), "Salir de un recuerdo incompleto no lo registra")
			game.touch_use(true)
		if chapter == 1:
			game.advance_echo()
		else:
			for tick in 6:
				if game.screen != "echo":
					break
				game._update_echo(3.0)
		_expect(game.screen == "playing" and game.run.echoes_seen.has(chapter), "Completar la escena guarda el recuerdo")
		var active_puzzle = game.run.puzzles[chapter]
		Rules.cross_door(game.run, active_puzzle.answer)
		var trial = Rules.get_trial(game.run)
		trial.complete = true
		trial.progress = trial.total
		Rules.take_key(game.run)
		game.rebuild("door")

	game.start_run("hard", 913)
	game.run.spare_batteries = 2
	game.run.batteries_taken["wing-0"] = true
	game.run.echoes_seen[0] = true
	game.start_capture()
	game.finish_capture()
	_expect(game.run.spare_batteries == 0 and game.run.batteries_taken.is_empty() and game.run.echoes_seen.is_empty(), "Una captura en Difícil reinicia inventario y recuerdos")
	for material in ["bare", "carpet", "wet"]:
		var sample = Sound.footfall("step", material, 0)
		_expect(sample.mix_rate == 16000 and sample.data.size() > 0, "El piso de %s usa un paso propio" % material)
	await GameFixture.close(game)
	if failures == 0:
		print("Exploración, baterías y tres recuerdos jugables verificados")
	quit(1 if failures != 0 else 0)
