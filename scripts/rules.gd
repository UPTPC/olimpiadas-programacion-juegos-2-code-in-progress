extends RefCounted

# Datos de la campaña. Cada partida copia sus patrones y conserva el avance de la prueba.
const VARIANT_COUNT = 6
const EXIT = {"id": "exit", "number": "SALIDA"}
const LEVELS = [
	{"xp": 0, "title": "Visitante", "battery": 0},
	{"xp": 45, "title": "Explorador", "battery": 10},
	{"xp": 100, "title": "Rastreador", "battery": 15},
	{"xp": 155, "title": "Superviviente", "battery": 20},
]
const ARCHIVE = [
	{
		"id": "registro-de-turno",
		"title": "Libro de entrega de patrones",
		"body": "A las 03:17 el personal contó dos patrones con la misma firma. La encargada guardó los testimonios y un plano del circuito auxiliar antes de que cambiara el número de la puerta.",
	},
	{
		"id": "parte-del-apagon",
		"title": "Parte de lavandería",
		"body": "El turno recogió dos prendas de la misma talla con un solo nombre. Alguien anotó que el rodillo seguía golpeando después de quedarse sin corriente.",
		"investigate": "Dos testigos recordaban haber firmado el mismo recibo. Los números de las placas siguen el orden de los patrones incluso cuando las puertas cambian de sitio.",
		"restore": "El plano lleva la firma del conserje. Dejó la batería portátil en el circuito del rodillo. Alguien la envolvió en una prenda con las iniciales del segundo huésped.",
	},
	{
		"id": "orden-de-evacuacion",
		"title": "Inventario de la sala de zurcido",
		"body": "La última orden enumera tres prendas, una silla y un abrigo. Junto al abrigo hay dos firmas. Una de ellas se repite al pie de tu recibo.",
		"investigate": "La jefa de turno inscribió una sola salida. En la grabación, dos voces le dan las gracias usando el mismo nombre. La segunda voz suena desde dentro de la silla.",
		"restore": "El circuito auxiliar alimentaba el letrero de salida y una lámpara de la sala de zurcido. El plano reserva una conexión para la persona que siga sentada después del cierre.",
	},
]
const BRANCHES = {
	"investigate": "Los partes explican cómo el personal separó las llaves. El registro muestra una pista adicional para cada secuencia que te queda.",
	"restore": "El plano te permitió recuperar la batería auxiliar del hotel. Añades 30 puntos a la reserva de la linterna.",
}
const STORY = [
	{
		"id": "recibo-de-patron",
		"title": "Recibo de reconstrucción",
		"body": "«Autorizo la reposición de partes ausentes si llego incompleto al vestíbulo». La firma tiene tu letra y el mismo surco que deja tu uña al sujetar el papel. En el reverso, alguien ha calcado las iniciales de tu muñeca, incluida la última puntada torcida.",
	},
	{
		"id": "grabacion-contradictoria",
		"title": "Grabación de recepción",
		"body": "La encargada lee el número del recibo y se dirige a otro huésped. Él responde con tu voz. Le cuenta que escondía los dientes de leche en la funda de una almohada porque temía que alguien los contara. En esa cinta el recuerdo es suyo.",
	},
	{
		"id": "dos-registros",
		"title": "Dos fichas para un abrigo",
		"body": "Las fichas tienen fotos, huellas y reparaciones a nombre de dos huéspedes. Ambos señalan el mismo abrigo como pertenencia suya. Bajo el cristal del vestíbulo ponen una etiqueta en blanco. El reglamento admite una sola etiqueta de salida.",
	},
]
const ENDINGS = {
	"retain": {
		"title": "El nombre que conservaste",
		"button": "Coser mi etiqueta",
		"desc": "Cruzas con tu nombre. La persona del otro registro queda dentro.",
		"text": "La puntada aprieta y la puerta cede. En el puño del abrigo encuentras tus iniciales con la misma puntada torcida. Tras el cristal, la persona del otro registro se palpa la muñeca. La encargada la llama por tu nombre.",
	},
	"cede": {
		"title": "El nombre que cediste",
		"button": "Ceder la etiqueta",
		"desc": "El otro huésped sale con el nombre que compartís. Tu registro permanece en el hotel.",
		"text": "La persona del abrigo cruza y se aleja con tu forma de caminar. Al doblar la esquina, saca del bolsillo una funda de almohada plegada y la aprieta contra el pecho. Dentro, la encargada te devuelve la ficha y pregunta por primera vez cómo quieres que te llame.",
	},
}
const KNOTS = [
	["1", "3", "2"], ["2", "1", "3"], ["3", "2", "1"],
	["1", "2", "3"], ["2", "3", "1"], ["3", "1", "2"],
]
const TRIALS = [
	{
		"id": "knots",
		"title": "El bolsillo del tapiz",
		"intro": "El tapiz recuerda las puntadas con las que te devolvieron la muñeca. Observa el relieve y repítelo.",
		"hint": "Mira qué nudos sobresalen y repite el patrón con 1, 2 y 3. Pulsa E para volver a verlo.",
	},
	{
		"id": "roller",
		"title": "El rodillo de lavandería",
		"intro": "La sábana se aferra al eje y deja un charco espeso. Hay una llave cosida a la etiqueta de tu talla.",
		"hint": "Tira cuando golpee el motor. El rebote hueco imita su ritmo y deja la sábana bloqueada.",
	},
	{
		"id": "seam",
		"title": "La silla de zurcido",
		"intro": "El respaldo está tibio por dentro. Entre las capas de relleno distingues una llave y algo que respira.",
		"hint": "Abre mientras el respaldo afloja. Suelta cuando se hinche para guardar el último remate.",
	},
]
const KNOT_START = 0.33
const KNOT_SLOT = 0.68
const KNOT_FLASH = 0.43
const BEAT_CYCLE = 5.42
# Los ritmos dejan una separación suficiente entre los golpes reales y los rebotes.
const ROLLER_RHYTHMS = [
	[[0.34, true], [1.18, false], [1.92, true], [2.74, true], [3.52, false], [4.31, true]],
	[[0.37, true], [1.09, true], [1.89, false], [2.70, true], [3.53, false], [4.36, true]],
	[[0.35, true], [1.21, false], [1.98, true], [2.89, false], [3.66, true], [4.51, true]],
]
const SEAM_CYCLE = 3.0
const SEAM_CHECKPOINT = 1.10


# Punto de entrada para una partida. Una semilla fija hace reproducibles los mapas y las pruebas.
static func create_run(difficulty: String = "normal", seed_hint: int = -1) -> Dictionary:
	var random = RandomNumberGenerator.new()
	if seed_hint == -1:
		random.randomize()
	else:
		random.seed = seed_hint
	return _new_run(difficulty, random)


# Construye el estado inicial y conserva el generador para mantener el orden de puertas durante la partida.
static func _new_run(difficulty: String, random: RandomNumberGenerator) -> Dictionary:
	var run = {
		"keys": [],
		"difficulty": difficulty,
		"blackout": false,
		"variant": random.randi_range(0, VARIANT_COUNT - 1),
		"doors": [],
		"clue": null,
		"key": null,
		"trial": null,
		"ending": null,
		"repairs": 0,
		"phase": "puzzle",
		"revision": 0,
		"puzzles": _create_puzzles(random),
		"xp": 0,
		"rewardBattery": 0,
		"spare_batteries": 0,
		"batteries_taken": {},
		"echoes_seen": {},
		"archive": {"entries": [], "branch": null, "completed": false, "ending": null},
		"random": random,
	}
	_update_room(run, false)
	return run


# Separa el identificador de interacción del número visible en la placa.
static func _number_door(number: int) -> Dictionary:
	return {"id": "room-%d" % number, "number": str(number)}


# Agrupa la solución, las placas falsas, la pista y el grabado que usará el siguiente acertijo.
static func _puzzle(answer: int, alternatives: Array, engraving: int, title: String,
		body: String, hint: String) -> Dictionary:
	var answer_door = _number_door(answer)
	var doors = [answer_door]
	for alternative in alternatives:
		doors.push_back(_number_door(alternative))
	return {
		"answer": answer_door.id,
		"doors": doors,
		"engraving": str(engraving),
		"clue": {"title": title, "body": body},
		"hint": hint,
	}


# Genera una progresión de secuencias. El grabado obtenido en cada ala es la base de la siguiente.
static func _create_puzzles(random: RandomNumberGenerator) -> Array:
	var start = random.randi_range(101, 138)
	var increment = random.randi_range(3, 8)
	var second = start + increment
	var third = second + increment
	var first_answer = third + increment
	var first_engraving = random.randi_range(201, 241)
	var first = _puzzle(
		first_answer, [third + 2 * increment, first_answer + 1], first_engraving,
		"Nota de recepción",
		"Los números de este pasillo siguen la misma distancia. Completa la serie y cruza la puerta con ese número.\n\n%d  ·  %d  ·  %d  ·  ___" % [start, second, third],
		"La diferencia entre %d y %d es %d. Súmala una vez al último número." % [second, third, increment],
	)
	var short_step = random.randi_range(2, 5)
	var long_step = random.randi_range(6, 9)
	var second_answer = first_engraving + 2 * short_step + long_step
	var second_engraving = random.randi_range(301, 333)
	var second_puzzle = _puzzle(
		second_answer,
		[second_answer - short_step, second_answer - short_step + long_step],
		second_engraving, "Nota de la camarera",
		"Empieza por el número grabado en la última llave. Avanza tres veces, alternando +%d y +%d. El primer salto es de %d. Busca el número al que llegues.\n\nLLAVE  ·  ___  ·  ___  ·  ___" % [short_step, long_step, short_step],
		"Los tres saltos suman %d. Añade esa cantidad al número de la última llave." % [2 * short_step + long_step],
	)
	var small_step = random.randi_range(2, 5)
	var last_answer = second_engraving + 7 * small_step
	var last = _puzzle(
		last_answer, [last_answer - small_step, last_answer + 4 * small_step],
		random.randi_range(401, 438), "Nota del conserje",
		"Empieza por el número de la última llave. El primer salto es de +%d. Duplica la longitud del salto cada vez. El número del tercer salto está en la puerta correcta.\n\nLLAVE  ·  ___  ·  ___  ·  ___" % small_step,
		"Suma los saltos +%d, +%d y +%d al número de la última llave." % [small_step, 2 * small_step, 4 * small_step],
	)
	return [first, second_puzzle, last]


# Baraja las placas con la semilla de la partida. Si quedan idénticas, rota una posición.
static func _order_doors(doors: Array, previous: Array, random: RandomNumberGenerator) -> Array:
	var ordered = doors.duplicate()
	for index in range(ordered.size() - 1, 0, -1):
		var other = random.randi_range(0, index)
		var saved = ordered[index]
		ordered[index] = ordered[other]
		ordered[other] = saved
	if ordered.size() > 1 and ordered == previous:
		ordered.push_back(ordered.pop_front())
	return ordered


# Al entrar en una prueba, la geometría ya muestra las puertas del ala siguiente.
static func _wing_index(run: Dictionary) -> int:
	return run.keys.size() + int(run.phase == "key")


# Reconstruye los datos visibles de una sala y distingue la llave pendiente de la pista siguiente.
static func _update_room(run: Dictionary, change_layout: bool = true) -> void:
	if change_layout:
		run.variant = (run.variant + run.random.randi_range(1, VARIANT_COUNT - 1)) % VARIANT_COUNT
		run.revision += 1
	var index = _wing_index(run)
	var puzzle = run.puzzles[index] if index < run.puzzles.size() else {}
	run.key = run.puzzles[run.keys.size()].engraving if run.phase == "key" else null
	run.clue = puzzle.get("clue")
	run.doors = _order_doors(puzzle.get("doors", [EXIT]), run.doors, run.random)


# Acumula experiencia y reserva de batería solo al cruzar un umbral de rango.
static func _award(run: Dictionary, amount: int) -> void:
	var previous = run.xp
	run.xp += amount
	for level in LEVELS:
		if previous < level.xp and run.xp >= level.xp:
			run.rewardBattery += level.battery


# Valida la acción de puerta antes de permutar el ala o terminar la campaña.
static func cross_door(run: Dictionary, id: String) -> String:
	if run.phase == "key" or run.phase == "won":
		return "blocked"
	if not run.doors.any(func(door): return door.id == id):
		return "blocked"
	if run.phase == "exit":
		run.phase = "won"
		_award(run, 45)
		return "won"
	if id == run.puzzles[run.keys.size()].answer:
		run.phase = "key"
		_update_room(run)
		return "correct"
	_update_room(run)
	return "wrong"


# Entrega el grabado si el ritual acabó, registra el avance y libera la siguiente puerta.
static func take_key(run: Dictionary) -> Variant:
	if run.phase != "key" or run.trial == null or not run.trial.complete:
		return null
	var engraving = run.key
	run.keys.push_back(engraving)
	_award(run, 30 + (run.keys.size() - 1) * 6)
	run.key = null
	run.trial = null
	run.phase = "exit" if run.keys.size() == run.puzzles.size() else "puzzle"
	return engraving


# Prepara para el HUD el rango alcanzado y la experiencia del siguiente.
static func get_progress(run: Dictionary) -> Dictionary:
	var rank = 0
	for index in range(LEVELS.size()):
		if run.xp >= LEVELS[index].xp:
			rank = index
	return {
		"xp": run.xp,
		"level": rank + 1,
		"title": LEVELS[rank].title,
		"nextXp": LEVELS[rank + 1].xp if rank + 1 < LEVELS.size() else null,
	}


# Transfiere la reserva pendiente al inventario una sola vez.
static func claim_rewards(run: Dictionary) -> int:
	var battery = run.rewardBattery
	run.rewardBattery = 0
	return battery


# Devuelve el documento disponible del ala y su lectura según la rama elegida.
static func get_archive_record(run: Dictionary) -> Variant:
	var index = _wing_index(run)
	if index >= ARCHIVE.size():
		return null
	var record = ARCHIVE[index]
	if run.archive.entries.any(func(entry): return entry.id == record.id):
		return null
	return {
		"id": record.id,
		"title": record.title,
		"body": record.get(run.archive.branch, record.body),
	}


# Cierra el arco del archivo al reunir los documentos y elegir una investigación.
static func _complete_archive(run: Dictionary) -> void:
	var archive = run.archive
	if archive.completed or archive.branch == null or archive.entries.size() < 2:
		return
	archive.completed = true
	archive.ending = BRANCHES[archive.branch]
	_award(run, 26)
	if archive.branch == "restore":
		run.rewardBattery += 30


# Archiva el hallazgo y aplica su recompensa sin duplicar lecturas.
static func read_archive_record(run: Dictionary) -> Variant:
	var record = get_archive_record(run)
	if record == null:
		return null
	run.archive.entries.push_back(record)
	_award(run, 20)
	_complete_archive(run)
	return record


# Fija una decisión única entre testimonios e instalación auxiliar.
static func choose_archive_branch(run: Dictionary, branch: String) -> bool:
	if not BRANCHES.has(branch) or run.archive.branch != null or run.archive.entries.is_empty():
		return false
	run.archive.branch = branch
	_complete_archive(run)
	return true


# La rama de testimonios desbloquea una pista extra para el patrón actual.
static func get_archive_hint(run: Dictionary) -> Variant:
	var index = _wing_index(run)
	if not run.archive.completed or run.archive.branch != "investigate" or index >= run.puzzles.size():
		return null
	return run.puzzles[index].hint


# El primer aviso de apagón cambia el recorrido. Avisos repetidos no lo vuelven a mutar.
static func trigger_blackout(run: Dictionary) -> void:
	if run.phase == "won" or run.blackout:
		return
	run.blackout = true
	_update_room(run)


# Recupera la luz ambiental sin modificar otra vez la planta.
static func end_blackout(run: Dictionary) -> void:
	run.blackout = false


# Normal conserva el inventario y la prueba. Difícil crea otra partida con una planta distinta.
static func recover_run(run: Dictionary) -> Dictionary:
	if run.difficulty in ["hard", "difícil"]:
		var replacement = _new_run(run.difficulty, run.random)
		replacement.revision = run.revision + 1
		if replacement.variant == run.variant:
			replacement.variant = (replacement.variant + 1) % VARIANT_COUNT
		return replacement
	run.blackout = false
	run.repairs += 1
	if run.phase != "key":
		run.phase = "exit" if run.keys.size() == run.puzzles.size() else "puzzle"
	_update_room(run)
	return run


# Resume en el diario los sucesos que el jugador pudo ver durante la campaña.
static func get_story_entries(run: Dictionary) -> Array:
	var entries = STORY.slice(0, run.keys.size(), 1, true)
	if run.repairs > 0:
		entries.push_back({
			"id": "parte-de-reparacion",
			"title": "Parte de reparación",
			"body": "Reparación %d. En la ficha consta el color del hilo de tu mano de reemplazo. La fecha es de ayer. En el bolsillo de la manga queda una etiqueta con el nombre del otro huésped." % run.repairs,
		})
	return entries


# Registra una elección válida cuando se han reunido las llaves del vestíbulo.
static func choose_ending(run: Dictionary, choice: String) -> bool:
	if not ENDINGS.has(choice) or run.phase != "exit" or run.keys.size() != TRIALS.size():
		return false
	if cross_door(run, "exit") != "won":
		return false
	run.ending = choice
	return true


# Crea el ritual a partir del grabado y la dificultad. Si ya existe, reutiliza su avance.
