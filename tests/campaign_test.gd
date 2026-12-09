extends SceneTree

const Rules = preload("res://scripts/rules.gd")

var failures = 0


func _initialize() -> void:
	_run_tests.call_deferred()


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func _cross_correct(run: Dictionary) -> void:
	var previous_variant = run.variant
	var answer = run.puzzles[run.keys.size()].answer
	_expect(Rules.cross_door(run, answer) == "correct", "La serie abre su puerta")
	_expect(run.variant != previous_variant, "La puerta correcta reconfigura el hotel")
	_expect(Rules.cross_door(run, run.doors[0].id) == "blocked", "La prueba bloquea la siguiente puerta")
	_expect(Rules.take_key(run) == null, "Una llave exige terminar la prueba")


func _complete_trial(run: Dictionary) -> void:
	var trial = Rules.get_trial(run)
	match trial.id:
		"knots":
			var first_signal = Rules.trial_signal(trial, Rules.KNOT_START + 0.05)
			_expect(first_signal.phase == "show" and first_signal.knot == trial.solution[0], "El propio tapiz muestra el primer nudo")
			_expect(not Rules.attempt_trial(trial, trial.solution[0], {"elapsed": 0.4}).success, "La memoria exige observar antes de responder")
			var answer_time = Rules.KNOT_START + Rules.KNOT_SLOT * trial.solution.size() + 0.1
			var wrong = "1" if trial.solution[0] != "1" else "2"
			var reaction = Rules.attempt_trial(trial, wrong, {"elapsed": answer_time})
			_expect(reaction.stress == 0.16 and reaction.noise == 6.0, "El nudo incorrecto aumenta el pánico y hace ruido")
			_expect(trial.solution.size() >= 5, "La firma visible dura más que el patrón anterior de tres nudos")
			for knot in trial.solution:
				_expect(Rules.attempt_trial(trial, knot, {"elapsed": answer_time}).success, "El nudo correcto avanza después de observar el relieve")
		"roller":
			_expect(not Rules.attempt_trial(trial, "pull", {"elapsed": 0.1}).success, "Un tirón fuera de compás falla")
			var decoys = 0
			var last = -1
			for step in 220:
				var time = step * 0.05
				var indication = Rules.trial_signal(trial, time)
				if indication.token != -1 and indication.token != last:
					last = indication.token
					if indication.phase == "decoy":
						decoys += 1
						_expect(not Rules.attempt_trial(trial, "pull", {"elapsed": time}).success, "El golpe falso tiene sonido propio y no abre la sábana")
					elif indication.active:
						_expect(Rules.attempt_trial(trial, "pull", {"elapsed": time}).success, "Un tirón durante el golpe real avanza")
						_expect(not Rules.attempt_trial(trial, "pull", {"elapsed": time}).success, "No se puede repetir un tirón en el mismo golpe")
				if trial.complete:
					break
			_expect(decoys > 0, "El rodillo mezcla golpes auténticos y rebotes")
		"seam":
			var previous = trial.progress
			_expect(not Rules.attempt_trial(trial, "release").success and trial.progress == previous, "Soltar la costura conserva el progreso")
			trial.progress = 1.28
			var surge = Rules.attempt_trial(trial, "hold", {"dt": 0.1, "elapsed": 2.8})
			var after_surge = trial.progress
			_expect(not surge.success and surge.noise > 0 and is_equal_approx(after_surge, 1.1), "El cierre penaliza solo el tramo sin rematar")
			_expect(Rules.attempt_trial(trial, "hold", {"dt": 0.1, "elapsed": 2.9}).noise == 0, "Sostener la presión no repite la alarma en el mismo pulso")
			for index in range(160):
				var time = index * 0.1
				var pulse = Rules.trial_signal(trial, time)
				if pulse.active:
					Rules.attempt_trial(trial, "hold", {"dt": 0.1, "stress": 1.0, "elapsed": time})
				if trial.complete:
					break
	_expect(trial.complete, "La prueba puede completarse")
	_expect(Rules.take_key(run) != null, "La prueba entrega su llave")


func _run_campaign(ending: String, branch: String) -> void:
	var run = Rules.create_run("normal", 314)
	var same_seed = Rules.create_run("normal", 314)
	_expect(run.variant == same_seed.variant and run.doors == same_seed.doors, "La semilla reproduce el orden inicial")
	_expect(Rules.read_archive_record(run) != null, "El primer documento se puede leer")
	_expect(Rules.read_archive_record(run) == null, "El mismo documento no se cobra dos veces")
	_expect(Rules.choose_archive_branch(run, branch), "El archivo permite elegir una línea")
	var previous_variant = run.variant
	var previous_doors = run.doors
	var incorrect = run.doors.filter(func(door): return door.id != run.puzzles[0].answer)[0]
	_expect(Rules.cross_door(run, incorrect.id) == "wrong", "La serie rechaza una respuesta incorrecta")
	_expect(run.variant != previous_variant and run.doors != previous_doors, "La puerta incorrecta reordena el hotel")
	previous_variant = run.variant
	Rules.trigger_blackout(run)
	_expect(run.variant != previous_variant and run.blackout, "El apagón activo reconfigura el hotel")
	previous_variant = run.variant
	Rules.trigger_blackout(run)
	_expect(run.variant == previous_variant, "Un apagón activo no se aplica dos veces")
	Rules.end_blackout(run)
	_expect(not run.blackout, "El apagón termina")
	_cross_correct(run)
	_expect(Rules.read_archive_record(run) != null and run.archive.completed, "Dos documentos completan la línea elegida")
	if branch == "investigate":
		_expect(Rules.get_archive_hint(run) != null, "La investigación da una pista")
	else:
		_expect(Rules.claim_rewards(run) == 40 and Rules.claim_rewards(run) == 0, "La reserva restaurada se puede reclamar una vez")
	_complete_trial(run)
	for index in range(2):
		_cross_correct(run)
		_complete_trial(run)
	_expect(run.phase == "exit" and run.keys.size() == 3, "Tres llaves abren el vestíbulo de salida")
	_expect(Rules.get_story_entries(run).size() == 3, "Cada llave desbloquea un fragmento narrativo")
	_expect(Rules.choose_ending(run, ending), "La salida acepta el final elegido")
	_expect(run.phase == "won" and run.ending == ending, "El final queda registrado")
	_expect(Rules.get_progress(run).title == "Superviviente", "Escapar con el archivo completa el rango máximo")


func _run_tests() -> void:
	_run_campaign("retain", "investigate")
	_run_campaign("cede", "restore")
	var normal = Rules.create_run("normal", 13)
	_cross_correct(normal)
	var trial = Rules.get_trial(normal)
	var saved_motif: Array = trial.solution.duplicate()
	Rules.attempt_trial(trial, trial.solution[0])
	normal = Rules.recover_run(normal)
	_expect(normal.repairs == 1 and normal.phase == "key" and normal.trial.progress == 1, "La captura normal conserva la prueba")
	_expect(normal.trial.solution == saved_motif, "Volver a una prueba conserva el patrón mostrado")
	_expect(Rules.get_story_entries(normal)[0].id == "parte-de-reparacion", "La reparación se anota en el diario")
	var hard = Rules.create_run("hard", 13)
	_cross_correct(hard)
	_expect(Rules.get_trial(hard).solution.size() == 6, "Difícil añade una puntada al patrón")
	_complete_trial(hard)
	var previous_variant = hard.variant
	hard = Rules.recover_run(hard)
	_expect(hard.keys.is_empty() and hard.xp == 0 and hard.variant != previous_variant, "La captura difícil reinicia la partida y cambia el hotel")
	if failures == 0:
		print("Campaña de Deversoria-Tristia verificada")
	quit(0 if failures == 0 else 1)
