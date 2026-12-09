extends Node3D
## Coordina la partida, los controles, los estados de pantalla y el orden de actualización.

const Rules = preload("res://scripts/rules.gd")
const Hotel = preload("res://scripts/hotel.gd")
const Threat = preload("res://scripts/threat.gd")
const Hands = preload("res://scripts/hands.gd")
const Sound = preload("res://scripts/sound.gd")
const Interface = preload("res://scripts/ui.gd")
const Film = preload("res://scripts/capture_motion.gd")
const FilmEffects = preload("res://scripts/film_effects.gd")
const MemoryEcho = preload("res://scripts/memory_echo.gd")
const YarnHazard = preload("res://scripts/yarn_hazard.gd")
const PREFS = "user://deversoria_tristia.cfg"
const EYE = 1.58
const BATTERY_BOOST = 42.0

var hotel: Node3D
var threat: Node3D
var sound: Node
var ui: CanvasLayer
var camera: Camera3D
var hands: Node3D
var lamp: SpotLight3D
var capture_light: OmniLight3D
var fill_light: OmniLight3D
var film_effects: CanvasLayer
var film = Film.new()
var memory: Node3D
var yarn: Node3D
var screen = "menu"
var settings_from = "menu"
var run: Dictionary = {}
var journal: Dictionary = {}
var prefs: Dictionary = {
	"vol": 82, "sensitivity": 52, "captions": true, "reduced": false, "touch": false,
	"contrast": false, "hints": true, "pointer_free": false, "diagnostics": false,
	"quality": 0,
}
var location = Vector3.ZERO
var yaw = 0.0
var pitch = 0.0
var flashlight = false
var battery = 100.0
var reserve = 0
var elapsed = 0.0
var stress = 0.0
var step_meter = 0.0
var monster_step_at = 0.0
var drip_at = 0.0
var whisper_at = 0.0
var breath_at = 0.0
var blackout_at = 0.0
var warned = false
var grace_until = 0.0
var phase_fade = 0.0
var captures = 0
var reroutes = 0
var active_trial: Variant = null
var trial_feedback = ""
var hold_trial = false
var last_beat = -1
var trial_clock = 0.0
var message = ""
var message_until = 0.0
var sound_caption = ""
var caption_until = 0.0
var target: Dictionary = {}
var interaction_points: Array[Dictionary] = []
var hud_delay = 0.0
var touch_directions: Dictionary = {}
var capture_elapsed = 0.0
var capture_duration = Film.FULL_DURATION
var capture_stage = -1
var capture_yaw = 0.0
var capture_origin_yaw = 0.0
var bob_time = 0.0
var bob = 0.0
var echo_time = 0.0
var echo_hud_time = 0.0
var echo_origin = Transform3D.IDENTITY
var echo_view_position = Vector3.ZERO
var echo_view_rotation = Vector3.ZERO
var echo_pending_rebuild = false
var echo_return = "playing"
var echo_result = ""

## Instancia la escena de juego y presenta al estudio antes del menú.
func _ready() -> void:
	_load_settings()
	var world = WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color.BLACK
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color.BLACK
	world.environment.ambient_light_energy = 0.0
	add_child(world)
	hotel = Hotel.new()
	add_child(hotel)
	threat = Threat.new()
	add_child(threat)
	threat.hide()
	camera = Camera3D.new()
	camera.fov = 70.0
	camera.near = 0.04
	camera.far = 44.0
	add_child(camera)
	camera.make_current()
	lamp = SpotLight3D.new()
	lamp.light_color = Color("#f3e4c6")
	lamp.light_energy = 4.75
	lamp.spot_range = 20.5
	lamp.spot_angle = 37.0
	lamp.spot_angle_attenuation = 1.3
	lamp.spot_attenuation = 1.58
	lamp.shadow_enabled = true
	lamp.shadow_bias = 0.075
	camera.add_child(lamp)
	lamp.position = Vector3(0.035, -0.025, -0.09)
	lamp.hide()
	capture_light = _capture_light(Color("#f0c6a1"), Vector3(-0.52, 0.46, -0.58), 2.5)
	fill_light = _capture_light(Color("#c45156"), Vector3(0.46, -0.35, -1.24), 1.2)
	hands = Hands.new()
	camera.add_child(hands)
	sound = Sound.new()
	add_child(sound)
	film_effects = FilmEffects.new()
	add_child(film_effects)
	memory = MemoryEcho.new()
	add_child(memory)
	yarn = YarnHazard.new()
	add_child(yarn)
	ui = Interface.new()
	add_child(ui)
	ui.setup(self)
	_apply_display()
	_set_screen("intro")
	ui.play_studio_intro(_finish_intro)

## Abre el menú solo si la presentación todavía posee la pantalla.
func _finish_intro() -> void:
	if screen == "intro":
		show_menu()

## Crea una luz ligada a la cámara para iluminar el rostro y las manos durante la captura.
func _capture_light(color: Color, offset: Vector3, energy: float) -> OmniLight3D:
	var light = OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = 5.4
	light.omni_attenuation = 1.35
	camera.add_child(light)
	light.position = offset
	light.hide()
	return light

## Restaura las preferencias guardadas sin depender de una partida.
func _load_settings() -> void:
	var config = ConfigFile.new()
	if config.load(PREFS) == OK:
		for key in prefs:
			prefs[key] = config.get_value("ajustes", key, prefs[key])
	_apply_volume()

## Guarda una preferencia y aplica sus efectos inmediatamente.
func set_option(key: String, value: Variant) -> void:
	prefs[key] = value
	var config = ConfigFile.new()
	for option in prefs:
		config.set_value("ajustes", option, prefs[option])
	config.save(PREFS)
	_apply_volume()
	_apply_display()

## Convierte el volumen porcentual a decibelios del bus maestro.
func _apply_volume() -> void:
	var bus = AudioServer.get_bus_index("Master")
	var level = float(prefs.vol) / 100.0
	AudioServer.set_bus_mute(bus, level <= 0.001)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(level, 0.001)))

## Traslada calidad, contraste y movimiento reducido al visor y al hotel.
func _apply_display() -> void:
	var viewport = get_viewport()
	viewport.scaling_3d_scale = 0.72 if prefs.quality == 1 else 1.0
	viewport.msaa_3d = [Viewport.MSAA_2X, Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][clampi(prefs.quality, 0, 3)]
	ui.set_high_contrast(prefs.contrast)
	ui.set_reduced_motion(prefs.reduced)
	hotel.set_reduced_motion(prefs.reduced)

## Combina la detección del dispositivo con la preferencia de controles táctiles.
func touch_enabled() -> bool:
	return prefs.touch or DisplayServer.is_touchscreen_available()

## Centraliza visibilidad, puntero, sonido y efectos al entrar a un estado.
func _set_screen(next: String) -> void:
	screen = next
	touch_directions.clear()
	hold_trial = false
	var playing = next == "playing"
	var capturing = next == "capture"
	var lock_pointer = playing and not touch_enabled() and not prefs.pointer_free
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if lock_pointer else Input.MOUSE_MODE_VISIBLE
	lamp.visible = playing and flashlight
	if not playing:
		hands.hide_pose()
	hotel.set_detail_active((playing and flashlight) or capturing or next == "echo")
	capture_light.visible = capturing
	fill_light.visible = capturing
	camera.fov = 70.0
	film_effects.update_film(false)
	ui.sync(screen, flashlight, stress)
	sound.room(not next in ["intro", "menu", "won"] and not (next == "settings" and settings_from == "menu"), not run.is_empty() and run.blackout)
	if not playing:
		ui.fade(0.0)

## Libera las escenas temporales y vuelve a la pantalla de título.
func show_menu() -> void:
	run.clear()
	memory.close()
	yarn.reset()
	active_trial = null
	flashlight = false
	threat.end_capture()
	threat.hide()
	sound.stop_effects()
	_set_screen("menu")
	ui.show_title()

## Crea una partida con sus datos de campaña, carga y reloj iniciales.
func start_run(difficulty: String, seed_hint: int = -1) -> void:
	run = Rules.create_run(difficulty, seed_hint)
	journal.clear()
	elapsed = 0.0
	stress = 0.0
	battery = 100.0
	reserve = 0
	captures = 0
	reroutes = 0
	flashlight = false
	breath_at = 0.0
	message = ""
	sound_caption = ""
	rebuild("start")
	_set_screen("playing")
	_say("Busca la nota junto al mostrador. Los repuestos se guardan para más tarde.", 5.0)
	_update_hud()

## Cambia la planta y restablece la ubicación solo cuando la geometría lo exige.
func rebuild(reason: String) -> void:
	var previous = location
	var previous_threat = threat.position
	var old_yaw = yaw
	leave_trial()
	yarn.reset()
	if run.phase == "key":
		Rules.get_trial(run)
	hotel.build(run)
	hotel.set_reduced_motion(prefs.reduced)
	location = hotel.spawn
	yaw = hotel.yaw
	pitch = 0.0
	if reason == "blackout" and hotel.walkable(previous, 0.26):
		location = previous
		yaw = old_yaw
	bob = 0.0
	step_meter = 0.0
	var fresh = reason in ["start", "capture"]
	threat.reset(hotel, location, run.difficulty == "hard", run.keys.size(), captures, fresh)
	if not fresh and hotel.walkable(previous_threat, 0.34) and previous_threat.distance_to(location) > 2.8:
		threat.position = previous_threat
	threat.show()
	grace_until = elapsed + (7.5 if fresh else 1.5)
	monster_step_at = elapsed + 0.55
	whisper_at = elapsed + randf_range(12, 24)
	drip_at = elapsed + randf_range(3, 6)
	phase_fade = 0.20 if reason != "start" else 0.0
	blackout_at = elapsed + (randf_range(10.0, 15.0) if run.blackout else randf_range(23.0, 37.0))
	warned = false
	_refresh_interactions()
	hud_delay = 0.0
	target.clear()
	_update_view()

## Distribuye teclado, ratón y arrastre táctil según la pantalla activa.
func _input(event: InputEvent) -> void:
	if screen == "playing":
		if event is InputEventMouseMotion:
			var dragging = prefs.pointer_free and not touch_enabled() and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
			if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or dragging:
				_look(event.relative)
		if event is InputEventScreenDrag and touch_enabled() and event.position.x > get_viewport().get_visible_rect().size.x * 0.29:
			_look(event.relative * 1.7)
	if event is InputEventKey:
		var key = event.physical_keycode if event.physical_keycode != 0 else event.keycode
		if screen == "playing" and key == KEY_E and not event.pressed:
			hold_trial = false
		if not event.pressed or event.echo:
			return
		if key == KEY_ESCAPE:
			toggle_pause()
			get_viewport().set_input_as_handled()
		elif screen == "intro" and key in [KEY_ENTER, KEY_SPACE]:
			ui.finish_studio_intro()
			get_viewport().set_input_as_handled()
		elif screen == "capture" and key in [KEY_ENTER, KEY_SPACE]:
			finish_capture()
			get_viewport().set_input_as_handled()
		elif screen == "echo" and key == KEY_E:
			advance_echo()
			get_viewport().set_input_as_handled()
		elif screen == "playing":
			match key:
				KEY_F: toggle_lamp()
				KEY_B: use_battery()
				KEY_J: open_journal()
				KEY_E: touch_use(true)
				KEY_C: leave_trial()
				KEY_1, KEY_KP_1: _number_input("1")
				KEY_2, KEY_KP_2: _number_input("2")
				KEY_3, KEY_KP_3: _number_input("3")
				_: return
			get_viewport().set_input_as_handled()
		elif screen == "journal" and key == KEY_J:
			toggle_pause()
			get_viewport().set_input_as_handled()

## Convierte movimiento del puntero a orientación y limita la inclinación.
func _look(motion: Vector2) -> void:
	var speed = 0.0011 + float(prefs.sensitivity) * 0.000033
	yaw = wrapf(yaw - motion.x * speed, -PI, PI)
	pitch = clampf(pitch - motion.y * speed, -1.24, 1.24)

## Mantiene la lista de direcciones táctiles que siguen pulsadas.
func touch_move(direction: Vector2, pressed: bool) -> void:
	if pressed:
		touch_directions[direction] = true
	else:
		touch_directions.erase(direction)

## Ejecuta la misma interacción para E y el botón táctil.
func touch_use(pressed: bool) -> void:
	if screen == "echo" and pressed:
		advance_echo()
		return
	if screen != "playing":
		return
	if not pressed:
		hold_trial = false
		return
	if yarn.active:
		return
	if active_trial != null and active_trial.id == "knots":
		recall_trial()
		return
	if active_trial != null and active_trial.id == "seam":
		hold_trial = true
		return
	if active_trial != null and active_trial.id == "roller":
		trial_action("pull")
	elif active_trial == null:
		_find_target()
		if not target.is_empty():
			perform_interaction(target)

## Activa la linterna y verifica si queda carga de emergencia o un repuesto.
func toggle_lamp() -> void:
	if screen != "playing":
		return
	if not flashlight and battery < 4.0 and reserve <= 0:
		if not _consume_battery():
			_say("Espera a que la linterna recupere carga de emergencia.")
			return
	flashlight = not flashlight
	lamp.visible = flashlight
	hotel.set_detail_active(flashlight)
	sound.play("click")
	_update_hud()

## Consume un repuesto solo cuando puede aportar carga y actualiza el HUD.
func _consume_battery() -> bool:
	if run.spare_batteries <= 0 or battery >= 99.0:
		return false
	run.spare_batteries -= 1
	battery = minf(100.0, battery + BATTERY_BOOST)
	sound.play("cell_fit")
	_say("Batería instalada. Repuestos: %d." % run.spare_batteries)
	return true

## Resuelve la recarga solicitada por el jugador.
func use_battery() -> void:
	if screen != "playing":
		return
	if not _consume_battery():
		_say("No tienes repuestos." if run.spare_batteries == 0 else "La linterna está prácticamente llena.")
	_update_hud()

## Usa Escape para cerrar la pantalla activa sin perder el contexto.
func toggle_pause() -> void:
	match screen:
		"intro": ui.finish_studio_intro()
		"menu": ui.close_controls()
		"playing": open_pause()
		"pause", "journal", "ending": _set_screen("playing")
		"settings":
			if settings_from == "pause": open_pause()
			else: show_menu()
		"capture": finish_capture()
		"echo": advance_echo()
		"won": show_menu()

## Agrupa reanudar, ajustes y salida al menú de título.
func open_pause() -> void:
	_set_screen("pause")
	var card = ui.new_card("Pausa", "Deversoria-Tristia")
	ui.menu_button(card, "Continuar", _set_screen.bind("playing"))
	ui.menu_button(card, "Ajustes", open_settings.bind("pause"))
	ui.menu_button(card, "Volver al menú", show_menu)
	ui.paragraph(card, "WASD o flechas · Q/R mirar a los lados · Z/X mirar arriba y abajo")
	ui.paragraph(card, "F luz · B batería · E tocar o mantener · 1–3 nudos · C soltar · J registro")

## Crea los controles que cambian preferencias de sonido, imagen y acceso.
func open_settings(from: String) -> void:
	settings_from = from
	_set_screen("settings")
	var card = ui.new_card("Ajustes")
	var contents = ui.scroll(card)
	ui.slider(contents, "Volumen", prefs.vol, 0, 100, func(value): set_option("vol", value))
	ui.slider(contents, "Sensibilidad", prefs.sensitivity, 1, 100, func(value): set_option("sensitivity", value))
	ui.select(contents, "Calidad gráfica", ["Automática", "Baja", "Media", "Alta"], prefs.quality, func(value): set_option("quality", value))
	for option in [
		["captions", "Subtítulos de sonido direccionales"], ["hints", "Ayuda contextual"],
		["contrast", "Contraste alto de la interfaz"], ["reduced", "Reducir movimiento y destellos"],
		["pointer_free", "Puntero libre · arrastra para mirar"], ["touch", "Mostrar controles táctiles"],
		["diagnostics", "Diagnóstico de rendimiento"],
	]:
		var key = option[0]
		ui.toggle(contents, option[1], prefs[key], func(value): set_option(key, value))
	ui.menu_button(card, "Volver", toggle_pause)

## Actualiza las escenas narrativas o de captura a la frecuencia de render.
func _process(delta: float) -> void:
	if screen == "capture":
		_update_capture(delta)
	elif screen == "echo":
		_update_echo(delta)

## Ordena movimiento, percepción, rituales e IA una vez por paso de simulación.
func _physics_process(delta: float) -> void:
	if screen != "playing":
		return
	elapsed += delta
	_update_blackout()
	_update_movement(delta)
	_update_lamp(delta)
	_update_view()
	var lit = _watches_threat()
	_update_dread(delta, lit)
	_update_trial(delta)
	if screen != "playing":
		return
	_update_yarn(delta)
	hands.update_pose(delta, active_trial != null, hold_trial, flashlight, stress, elapsed, prefs.reduced, run.repairs)
	hud_delay -= delta
	if hud_delay <= 0.0:
		hud_delay = 1.0 / 30.0
		_find_target()
		_update_hud()
	if phase_fade > 0.0:
		phase_fade = maxf(0.0, phase_fade - delta)
		ui.fade(phase_fade / 0.20 if not prefs.reduced else 0.0)
	var can_capture = threat.tick(delta, location, lit, run.blackout, flashlight, {
		"camera_forward": _facing(), "camera_visible": lit, "entangled": yarn.active, "reduced_motion": prefs.reduced})
	for event in threat.take_events():
		match event.kind:
			"windup":
				sound.play("strain", event.at)
				_caption("Se tensa un ovillo frente a ti.")
			"yarn":
				yarn.launch(event.from, event.target)
				sound.play("pull", event.from)
			"illusion":
				sound.play("whisper", event.at, -8.0)
	if can_capture and elapsed >= grace_until:
		start_capture()

## Resuelve el impacto y las teclas del enredo sin detener el acecho.
func _update_yarn(delta: float) -> void:
	match yarn.update(delta, location, hotel, run.difficulty == "hard"):
		"hit":
			leave_trial()
			stress = minf(1.0, stress + 0.17)
			sound.play("stitch")
			_say("El estambre te atrapó. Suelta los nudos en orden.")
			_update_hud()
		"expired":
			stress = minf(1.0, stress + 0.23)
			threat.hear(location, "clatter", 1.25)
			sound.play("rip")
			_say("Rompiste el hilo a la fuerza. El ruido delató tu posición.")

## Da prioridad a desatar el ovillo antes de entregar una cifra al ritual.
func _number_input(key: String) -> void:
	if yarn.active:
		disentangle_input(key)
	else:
		trial_action(key)

## Comunica a la amenaza el ruido producido al equivocarse con los nudos.
func disentangle_input(key: String) -> void:
	if screen != "playing" or not yarn.active:
		return
	match yarn.press(key):
		"correct": sound.play("knot", null, -6.0)
		"wrong":
			sound.play("stitch", null, -3.0)
			threat.hear(location, "clatter", 0.82)
		"escaped":
			sound.play("seam")
			_say("El último hilo cayó al suelo.")
	_update_hud()

## Lee la posición física de una tecla independientemente del idioma del teclado.
func _key(code: int) -> float:
	return 1.0 if Input.is_physical_key_pressed(code) else 0.0

## Obtiene el vector horizontal que apunta delante del jugador.
func _facing() -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))

## Aplica colisión y velocidad por eje. Las pisadas se emiten según distancia recorrida.
func _update_movement(delta: float) -> void:
	var turning = _key(KEY_R) - _key(KEY_Q)
	var tilting = _key(KEY_X) - _key(KEY_Z)
	yaw = wrapf(yaw - turning * delta * 1.78, -PI, PI)
	pitch = clampf(pitch - tilting * delta * 1.22, -1.24, 1.24)
	var axes = Vector2(
		maxf(_key(KEY_D), _key(KEY_RIGHT)) - maxf(_key(KEY_A), _key(KEY_LEFT)),
		maxf(_key(KEY_S), _key(KEY_DOWN)) - maxf(_key(KEY_W), _key(KEY_UP))
	)
	for direction in touch_directions:
		axes += direction
	var running = _key(KEY_SHIFT) > 0 and axes.y < -0.1 and active_trial == null and not yarn.active
	var movement = axes.limit_length()
	var speed = (3.45 if running else 2.0) * (1.0 - stress * 0.24)
	if active_trial != null:
		speed *= 0.39
	elif yarn.active:
		speed *= 0.32
	var direction = (_facing() * -movement.y + Vector3(cos(yaw), 0, -sin(yaw)) * movement.x) * speed * delta
	var original = location
	var candidate = location + Vector3(direction.x, 0, 0)
	if hotel.walkable(candidate, 0.26):
		location = candidate
	candidate = location + Vector3(0, 0, direction.z)
	if hotel.walkable(candidate, 0.26):
		location = candidate
	var traveled = location.distance_to(original)
	if traveled > 0.001:
		step_meter += traveled
		bob_time += traveled * (8.4 if running else 7.0)
		if step_meter > (0.93 if running else 0.76):
			step_meter = 0.0
			sound.footstep("run" if running else "step", hotel.surface_at(location))
			threat.hear(location, "run" if running else "walk")
	var bob_target = sin(bob_time) * (0.032 if running else 0.018) if traveled > 0.001 and not prefs.reduced else 0.0
	bob = lerpf(bob, bob_target, minf(1, delta * 12.0))
	stress = clampf(stress + (0.043 if running and traveled > 0.001 else -0.028) * delta, 0.0, 1.0)

## Aplica la orientación interpolada y la inestabilidad de la linterna.
func _update_view() -> void:
	camera.position = location + Vector3(0, EYE + bob, 0)
	camera.rotation = Vector3(pitch, yaw, 0)
	var shake = stress * stress * 0.022 if not prefs.reduced else 0.0
	lamp.rotation = Vector3(sin(elapsed * 17.0) * shake, cos(elapsed * 11.0) * shake * 0.72, 0)

## Descarga, recarga y repone la batería. Gradúa la potencia del haz.
func _update_lamp(delta: float) -> void:
	if flashlight:
		if battery < 38.0 and reserve > 0:
			battery = minf(100.0, battery + reserve)
			reserve = 0
		battery = maxf(0.0, battery - delta * 0.62)
		if battery <= 0.0 and not _consume_battery():
			flashlight = false
			hotel.set_detail_active(false)
			sound.play("click")
			_say("La linterna se agotó. Recuperará un poco de carga en la oscuridad.")
	elif battery < 24.0:
		battery = minf(24.0, battery + delta * 2.6)
	lamp.visible = flashlight
	var weakness = clampf(battery / 18.0, 0.0, 1.0)
	lamp.light_energy = lerpf(2.3, 4.75, weakness)
	lamp.light_color = Color("#d4cfb1").lerp(Color("#f3e4c6"), weakness)

## Exige encuadre, luz y un camino libre antes de inmovilizar a la criatura.
func _watches_threat() -> bool:
	if not flashlight:
		return false
	var point = threat.position + Vector3(0, 1.36, 0)
	var direction = point - camera.position
	return direction.length_squared() < 18.0 * 18.0 and camera.is_position_in_frustum(point) and (-lamp.global_transform.basis.z).dot(direction.normalized()) > cos(deg_to_rad(34.0)) and hotel.clear_path(location, threat.position)

## Alterna los apagones, reconstruye rutas y deja una advertencia sonora.
func _update_blackout() -> void:
	if elapsed >= blackout_at:
		if run.blackout:
			Rules.end_blackout(run)
			hotel.set_blackout(false)
			sound.room(true, false)
			blackout_at = elapsed + randf_range(23.0, 37.0)
			warned = false
		else:
			Rules.trigger_blackout(run)
			rebuild("blackout")
			sound.room(true, true)
			sound.play("door")
			_caption("Se corta el zumbido. Las puertas cambian de sitio.")
		return
	if not run.blackout and not warned and blackout_at - elapsed < 2.4:
		warned = true
		sound.play("rumble")
		_caption("Cruje el cableado dentro de las paredes.")

## Combina distancia, estrés, ruidos y visibilidad para graduar la tensión.
func _update_dread(delta: float, watching: bool) -> void:
	var gap = location.distance_to(threat.position)
	if elapsed >= monster_step_at:
		monster_step_at = elapsed + (0.59 if threat.mode == "chase" else randf_range(0.82, 1.35))
		if not watching and threat.moving and gap < 24.0:
			var clear = hotel.clear_path(location, threat.position)
			sound.footstep("stalk", hotel.surface_at(threat.position), threat.position + Vector3.UP * 0.25, 0.0 if clear else -7.0)
			if gap < 7.0 and threat.mode == "chase":
				sound.play("stitch", threat.position + Vector3.UP * 0.82, -6.0)
			if gap < 15.0 and threat.mode not in ["frozen", "listen", "listening"]:
				var toward = (threat.position - location).normalized()
				var side = toward.dot(camera.global_transform.basis.x)
				var ahead = toward.dot(_facing())
				var origin = "detrás" if ahead < -0.58 else "delante" if ahead > 0.56 else "a tu derecha" if side > 0 else "a tu izquierda"
				_caption("Pasos %s%s." % [origin, " · muy cerca" if gap < 3.4 else ""], 1.9)
	if gap < 5.1:
		stress = minf(1.0, stress + delta * (5.1 - gap) * (0.014 if watching else 0.031))
	var presence = maxf(0.0, (8.0 - gap) / 8.0)
	sound.pressure(stress * 0.53 + presence * (0.37 if watching else 0.65) + (0.19 if run.blackout else 0.0))
	var film_visible = flashlight and prefs.quality != 1 and (stress > 0.27 or presence > 0.25)
	film_effects.update_film(film_visible, stress, presence * 0.28, prefs.reduced)
	if stress >= 0.65 and elapsed >= breath_at:
		breath_at = elapsed + 2.45
		sound.play("breath")
		threat.hear(location, "breath", (3.8 + stress * 4.4) / 6.6)
		_caption("Tu respiración se oye en el pasillo.", 1.35)
	if elapsed >= drip_at:
		drip_at = elapsed + randf_range(3.2, 7.5)
		var drops = hotel.anchors
		if not drops.is_empty():
			sound.play("drip", drops[randi() % drops.size()] + Vector3.UP * 0.12)
	if elapsed >= whisper_at:
		whisper_at = elapsed + randf_range(12.0, 26.0)
		if not flashlight or stress > 0.25:
			sound.play("whisper")
			_caption("Una voz repite un número sin terminarlo.", 2.3)

## Reconstruye los puntos interactivos al cambiar la planta o consumir un objeto.
func _refresh_interactions() -> void:
	interaction_points.clear()
	for door in hotel.doors:
		var point = door.position + door.normal * 0.61
		point.y = 0
		var title = "Examinar la salida" if door.id == "exit" else "Cruzar la puerta " + str(door.number)
		interaction_points.append({"kind": "door", "id": door.id, "point": point, "label": title})
	if run.phase == "key":
		interaction_points.append({"kind": "trial", "point": hotel.desk, "label": Rules.get_trial(run).title})
	elif run.clue != null:
		interaction_points.append({"kind": "note", "point": hotel.desk, "label": "Leer la nota"})
	var has_record = Rules.get_archive_record(run) != null
	hotel.set_archive_visible(has_record)
	if has_record:
		interaction_points.append({"kind": "archive", "point": hotel.archive, "label": "Leer la carpeta"})
	for pickup in hotel.battery_spots.duplicate():
		if run.batteries_taken.has(pickup.id):
			hotel.hide_battery(pickup.id)
		else:
			interaction_points.append({"kind": "battery", "id": pickup.id, "point": pickup.position, "label": "Recoger batería"})
	var chapter = run.keys.size()
	var has_echo = chapter < MemoryEcho.CORE_COUNT and hotel.echo_position.is_finite() and not run.echoes_seen.has(chapter)
	hotel.set_echo_visible(has_echo)
	if has_echo:
		interaction_points.append({"kind": "echo", "id": chapter, "point": hotel.echo_position, "label": "Revivir el recuerdo"})

## Puntúa distancia y alineación antes de costear una consulta de colisión.
func _find_target() -> void:
	target = {}
	if active_trial != null or yarn.active:
		return
	var best = 0.0
	var facing = _facing()
	for candidate in interaction_points:
		var offset = candidate.point - location
		var distance_squared = offset.length_squared()
		if distance_squared > 2.05 * 2.05:
			continue
		var dist = sqrt(distance_squared)
		var alignment = 0.88 if dist < 0.34 else offset.dot(facing) / dist
		var score = alignment - dist * 0.16
		if alignment > 0.54 and score > best and hotel.clear_path(location, candidate.point):
			best = score
			target = candidate

## Describe la acción con las pistas que el jugador puede distinguir en luz u oscuridad.
func _target_label() -> String:
	if target.is_empty():
		return ""
	if not flashlight:
		match target.kind:
			"door": return "Palpar una puerta"
			"note": return "Palpar el papel"
			"archive": return "Palpar una carpeta"
	return target.label

## Resuelve el objetivo seleccionado y reconfigura la planta al cruzar una puerta.
func perform_interaction(candidate: Dictionary) -> void:
	if screen != "playing":
		return
	var kind = candidate.get("kind", "")
	if kind in ["note", "archive"] and not flashlight:
		_say("Enciende la linterna para poder leer.")
		return
	match kind:
		"note":
			if run.clue != null and run.phase == "puzzle":
				journal[run.keys.size()] = run.clue
				open_journal()
		"archive":
			if Rules.read_archive_record(run) != null:
				_refresh_interactions()
				_collect_reserve()
				sound.play("key")
				open_journal()
		"trial":
			open_trial()
		"battery":
			_collect_battery(candidate.id)
		"echo":
			_open_echo(candidate.id, candidate.point)
		"door":
			if candidate.id == "exit" and run.phase == "exit":
				open_ending()
				return
			var result = Rules.cross_door(run, candidate.id)
			if result == "blocked":
				_say("Recupera la llave de esta ala antes de cruzar.")
				return
			if result not in ["wrong", "correct"]:
				return
			sound.play("door")
			rebuild("door")
			threat.hear(location, "door")
			if result == "wrong":
				reroutes += 1
				stress = minf(1.0, stress + 0.07)
				_say("El hotel cambió la ruta. La secuencia sigue siendo la misma.")
			else:
				_say("La secuencia era correcta. Busca dónde está cosida la llave.")

## Marca el repuesto por ala para impedir que reaparezca al regenerar la planta.
func _collect_battery(id: String) -> void:
	if run.batteries_taken.has(id) or not hotel.battery_spots.any(func(pickup): return pickup.id == id):
		return
	run.batteries_taken[id] = true
	run.spare_batteries += 1
	_refresh_interactions()
	target = {}
	sound.play("pull", null, -6.0)
	_say("Batería guardada. Repuestos: %d." % run.spare_batteries)
	_update_hud()

## Los ecos opcionales se encuentran en el ala actual. Los finales y premios llaman al mismo reproductor.
func _open_echo(chapter: int, point: Vector3) -> void:
	if chapter != run.keys.size() or chapter >= MemoryEcho.CORE_COUNT or run.echoes_seen.has(chapter):
		return
	_play_echo(chapter, point)

## Escoge un punto cercano y transitable para montar una escena narrativa.
func _stage_near_player() -> Vector3:
	for direction in [_facing(), Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var point = location + direction * 1.48
		if hotel.walkable(point, 0.27) and hotel.clear_path(location, point):
			return point
	return location

## Monta las figuras en el hotel y calcula la cámara, con destino de retorno explícito.
func _play_echo(chapter: int, point: Vector3, return_to: String = "playing") -> void:
	echo_return = return_to
	echo_origin = camera.transform
	echo_time = 0.0
	echo_hud_time = 0.0
	var outward = location - point
	outward.y = 0.0
	if outward.length_squared() < 0.06:
		outward = -_facing()
	outward = outward.normalized()
	var viewpoint = point + outward * 1.52
	echo_view_position = (viewpoint if hotel.walkable(viewpoint, 0.22) and hotel.clear_path(viewpoint, point) else location) + Vector3.UP * EYE
	memory.open(chapter, point, echo_view_position, prefs.reduced)
	var direction = memory.focus - echo_view_position
	echo_view_rotation = Vector3(atan2(direction.y, Vector2(direction.x, direction.z).length()), atan2(-direction.x, -direction.z), 0.0)
	hotel.set_echo_visible(false)
	threat.hide()
	_set_screen("echo")
	sound.pressure(0.12)
	sound.play("echo_thread", memory.focus, -12.0)
	_update_echo(0.0)

## Avanza el montaje sin teclas. Actualiza la cámara constantemente y el texto a menor frecuencia.
func _update_echo(delta: float) -> void:
	echo_time += delta
	memory.update_pose(delta)
	if memory.beat_finished():
		if memory.beat == 2:
			close_echo(true)
			return
		sound.play(memory.advance(), memory.focus, 1.5)
		echo_hud_time = 0.0
	var settling = smoothstep(0.0, 0.53, echo_time) if not prefs.reduced else 1.0
	var before = echo_origin.basis.get_euler()
	camera.position = echo_origin.origin.lerp(echo_view_position, settling)
	camera.rotation = Vector3(lerp_angle(before.x, echo_view_rotation.x, settling), lerp_angle(before.y, echo_view_rotation.y, settling), 0.0)
	ui.fade((1.0 - settling) * 0.56)
	# La pose y la cámara siguen a la tasa de render. El texto cambia mucho menos a menudo.
	echo_hud_time -= delta
	if echo_hud_time > 0.0:
		return
	echo_hud_time = 0.05
	var captions = memory.caption() if prefs.captions else ""
	ui.render_hud("", MemoryEcho.ECHOES[memory.chapter].title, "", "", captions)
	ui.render_controls({
		"mode": "echo",
		"parts": [
			{"key": "Esc", "action": "Saltar escena", "hold": false},
		],
		"progress": memory.timeline_progress(),
	})

## Salta la proyección y conserva el progreso que habría obtenido al verla completa.
func advance_echo() -> void:
	if screen == "echo":
		close_echo(true)

## Libera la proyección y devuelve el control al pasillo, al registro o a resultados.
func close_echo(completed: bool) -> void:
	if screen != "echo":
		return
	if completed and memory.chapter < MemoryEcho.CORE_COUNT:
		run.echoes_seen[memory.chapter] = true
	memory.close()
	if echo_return == "won":
		_show_ending_result(echo_result)
		return
	if echo_pending_rebuild:
		echo_pending_rebuild = false
		_rebuild_after_key()
	threat.show()
	_refresh_interactions()
	_set_screen("playing")
	_update_view()
	ui.fade(0.0)
	if echo_return == "journal":
		open_journal()
		return
	if completed:
		_say("Guardaste el recuerdo en el registro.")
	_find_target()
	_update_hud()

## Abre el ritual que corresponde a la llave y reinicia sus avisos temporales.
func open_trial() -> void:
	active_trial = Rules.get_trial(run)
	if active_trial == null:
		return
	trial_feedback = active_trial.intro
	last_beat = -1
	trial_clock = 0.0
	Rules.reset_trial_timing(active_trial)
	ui.trial_buttons(active_trial)
	sound.play("wet", hotel.desk)
	threat.hear(location, "touch")
	target.clear()

## Devuelve el control de movimiento y retira la ayuda contextual del ritual.
func leave_trial() -> void:
	active_trial = null
	hold_trial = false
	trial_feedback = ""
	if hotel != null:
		hotel.set_trial_signal({})
	if ui != null:
		ui.trial_buttons(null)

## Repite las señales del tapiz sin borrar los nudos ya resueltos.
func recall_trial() -> void:
	if screen == "playing" and active_trial != null and active_trial.id == "knots":
		trial_clock = 0.0
		last_beat = -1
		_update_hud()

## Emite sonidos cuando cambia una señal y alimenta la costura mientras se sostiene E.
func _update_trial(delta: float) -> void:
	if active_trial == null:
		return
	if location.distance_to(hotel.desk) > 2.65:
		leave_trial()
		return
	trial_clock += delta
	var indication = Rules.trial_signal(active_trial, trial_clock)
	hotel.set_trial_signal(indication)
	if indication.token != last_beat:
		last_beat = indication.token
		if indication.cue != null:
			sound.play(indication.cue, hotel.desk)
	if active_trial.id == "seam" and hold_trial:
		trial_action("hold", delta)

## Evalúa el comando, actualiza la estación y enlaza la llave con la escena automática.
func trial_action(action: String, delta: float = 0.0) -> void:
	if active_trial == null or screen != "playing" or yarn.active:
		return
	var event = Rules.attempt_trial(active_trial, action, {"elapsed": trial_clock, "dt": delta, "stress": stress})
	stress = minf(1.0, stress + event.stress)
	if event.noise > 0:
		threat.hear(location, "touch" if event.success else "clatter", clampf(event.noise / (2.4 if event.success else 7.0), 0.2, 1.3))
	if event.cue != null:
		sound.play(event.cue, hotel.desk)
	if not event.message.is_empty():
		trial_feedback = event.message
	hotel.update_trial_visual(active_trial.progress / active_trial.total)
	if event.complete:
		var chapter = run.keys.size()
		var key = Rules.take_key(run)
		if key == null:
			return
		leave_trial()
		_collect_reserve()
		sound.play("key")
		_say("%s   Llave %s · Registro actualizado." % [event.message, key], 5.4)
		if not run.echoes_seen.has(chapter):
			echo_pending_rebuild = true
			_play_echo(chapter, _stage_near_player())
		else:
			_rebuild_after_key()

## Actualiza la planta tras obtener una llave y da un margen antes de otra captura.
func _rebuild_after_key() -> void:
	hotel.build(run)
	if not hotel.walkable(location, 0.26):
		location = hotel.desk
	threat.reset(hotel, location, run.difficulty == "hard", run.keys.size(), captures, false)
	grace_until = maxf(grace_until, elapsed + 1.5)
	_refresh_interactions()

## Transfiere la recompensa de campaña a la reserva de la linterna.
func _collect_reserve() -> void:
	reserve += Rules.claim_rewards(run)

## Reúne pistas útiles, archivos y las escenas disponibles para volver a ver.
func open_journal() -> void:
	if screen not in ["playing", "journal"]:
		return
	_set_screen("journal")
	var card = ui.new_card("Registro", "Llaves grabadas · " + " / ".join(run.keys) if not run.keys.is_empty() else "Aún no tienes llaves.")
	var contents = ui.scroll(card)
	var numbers = journal.keys()
	numbers.sort()
	numbers.reverse()
	if numbers.is_empty():
		ui.paragraph(contents, "Lee las notas que deja el hotel para guardar las pistas.")
	for number in numbers:
		var entry = journal[number]
		ui.article(contents, entry.title, entry.body)
	if not run.echoes_seen.is_empty():
		for chapter in run.echoes_seen:
			ui.menu_button(contents, "Volver a ver · " + MemoryEcho.ECHOES[chapter].title, replay_echo.bind(chapter))
	for entry in run.archive.entries:
		ui.article(contents, entry.title, entry.body)
	if not run.archive.entries.is_empty() and run.archive.branch == null:
		ui.menu_button(contents, "Investigar los testimonios", choose_archive.bind("investigate"))
		ui.menu_button(contents, "Restaurar el circuito auxiliar", choose_archive.bind("restore"))
	if run.archive.completed:
		ui.article(contents, "Archivo de los ausentes", run.archive.ending)
	var hint = Rules.get_archive_hint(run)
	if hint != null:
		ui.article(contents, "Pista del archivo", hint)
	ui.menu_button(card, "Cerrar registro", _set_screen.bind("playing"))

## Guarda la decisión del archivo y reproduce la escena de esa ruta.
func choose_archive(branch: String) -> void:
	if Rules.choose_archive_branch(run, branch):
		_collect_reserve()
		_play_echo(5 if branch == "investigate" else 6, _stage_near_player(), "journal")

## Muestra un recuerdo ya encontrado y restaura el registro al acabar.
func replay_echo(chapter: int) -> void:
	if screen == "journal" and run.echoes_seen.has(chapter):
		_play_echo(chapter, _stage_near_player(), "journal")

## Ofrece las dos decisiones de identidad antes de registrar el final de campaña.
func open_ending() -> void:
	_set_screen("ending")
	var card = ui.new_card("Una sola etiqueta", "Hay dos fichas con tu nombre bajo el cristal del vestíbulo.")
	for choice in ["retain", "cede"]:
		var ending = Rules.ENDINGS[choice]
		ui.choice(card, ending.button, ending.desc, choose_ending.bind(choice), choice == "retain")
	ui.menu_button(card, "Volver al pasillo", _set_screen.bind("playing"))

## Registra la elección y la dramatiza con las figuras y la etiqueta.
func choose_ending(choice: String) -> void:
	if not Rules.choose_ending(run, choice):
		return
	_collect_reserve()
	threat.hide()
	echo_result = choice
	_play_echo(3 if choice == "retain" else 4, _stage_near_player(), "won")

## Muestra las estadísticas después de la escena del desenlace.
func _show_ending_result(choice: String) -> void:
	_set_screen("won")
	sound.play("key")
	var ending = Rules.ENDINGS[choice]
	var card = ui.new_card(ending.title, "Deversoria-Tristia")
	var timer = "%02d:%02d" % [floori(elapsed / 60.0), int(elapsed) % 60]
	ui.paragraph(card, "%s · %s XP · %s capturas · %s desvíos" % [timer, run.xp, captures, reroutes])
	ui.menu_button(card, "Volver al menú", show_menu)

## Busca un encuadre transitable y prepara el agarre desde la orientación del jugador.
func start_capture() -> void:
	if screen != "playing":
		return
	leave_trial()
	yarn.reset()
	capture_elapsed = 0.0
	capture_duration = Film.REDUCED_DURATION if prefs.reduced else Film.FULL_DURATION
	capture_stage = -1
	capture_origin_yaw = yaw
	var direction = threat.position - location
	capture_yaw = yaw if direction.length_squared() < 0.05 else atan2(-direction.x, -direction.z)
	for turn in [0.0, 0.46, -0.46, 0.92, -0.92, PI * 0.5, -PI * 0.5, PI]:
		var bearing = capture_yaw + turn
		var stage_point = location + Vector3(-sin(bearing), 0, -cos(bearing)) * 1.48
		if hotel.walkable(stage_point, 0.20) and hotel.clear_path(location, stage_point):
			threat.position = stage_point
			capture_yaw = bearing
			break
	sound.stop_effects()
	threat.begin_capture(camera, run.repairs)
	ui.capture_caption.text = "La Descosida te alcanzó."
	_set_screen("capture")
	_update_capture(0.0)

## Sincroniza cámara, actuación, iluminación, sonido y fundido de la captura.
func _update_capture(delta: float) -> void:
	capture_elapsed += delta
	var progress = clampf(capture_elapsed / capture_duration, 0.0, 1.0)
	while capture_stage + 1 < Film.CUES.size() and progress >= Film.CUES[capture_stage + 1][0]:
		capture_stage += 1
		var cue: Array = Film.CUES[capture_stage]
		sound.play(cue[1])
		if prefs.captions and not cue[2].is_empty():
			ui.capture_caption.text = cue[2]
	var shot = film.frame(progress, prefs.reduced)
	var view_yaw = capture_yaw if prefs.reduced else lerp_angle(capture_origin_yaw, capture_yaw, smoothstep(0.0, 0.13, progress))
	film.apply_view(camera, hotel, location, view_yaw, shot)
	camera.fov = 70.0 if prefs.reduced else lerpf(70.0, 65.0, smoothstep(0.12, 0.58, progress))
	capture_light.light_energy = shot.light.x
	fill_light.light_energy = shot.light.y
	threat.pose_capture(location, capture_elapsed, capture_duration)
	film_effects.update_film(true, 0.48, 0.68 + 0.32 * progress, prefs.reduced)
	ui.set_capture_progress(progress)
	ui.fade(shot.dark)
	if progress >= 1.0:
		finish_capture()

## Restablece la partida según la dificultad y reconstruye el hotel.
func finish_capture() -> void:
	if screen != "capture":
		return
	captures += 1
	sound.stop_effects()
	threat.end_capture()
	var hard = run.difficulty == "hard"
	run = Rules.recover_run(run)
	if hard:
		journal.clear()
		elapsed = 0.0
		reserve = 0
		battery = 100.0
		reroutes = 0
	stress = 0.0 if hard else 0.30
	flashlight = false
	breath_at = 0.0
	sound_caption = ""
	rebuild("capture")
	_set_screen("playing")
	_say("El hotel te atrapó. Empieza una partida nueva." if hard else "Despiertas en otra ala. Conservas las llaves. Algo cambió en tu muñeca.", 5.0)

## Encola un aviso breve que caduca con el reloj de la partida.
func _say(text: String, seconds: float = 3.6) -> void:
	message = text
	message_until = elapsed + seconds

## Encola un subtítulo sonoro respetando la opción de accesibilidad.
func _caption(text: String, seconds: float = 2.1) -> void:
	sound_caption = text
	caption_until = elapsed + seconds

## Entrega al HUD la carga, objetivos, señales y avisos del estado actual.
func _update_hud() -> void:
	var rank = Rules.get_progress(run)
	var top = "%s   /   LUZ %s %d%%   /   LLAVES %d/3" % [rank.title, "ENCENDIDA" if flashlight else "APAGADA", int(ceil(battery)), run.keys.size()]
	if reserve > 0:
		top += "   /   RESERVA +%d" % reserve
	if stress >= 0.42:
		top += "   /   PÁNICO %d%%" % int(round(stress * 100.0))
	if run.blackout:
		top += "   /   APAGÓN"
	var goal = "Lee la nota y encuentra la puerta de la secuencia."
	if run.phase == "key":
		goal = "Recupera la llave cosida en esta ala."
	elif run.phase == "exit":
		goal = "Encuentra la salida del vestíbulo."
	elif journal.has(run.keys.size()):
		goal = "Busca la puerta de la secuencia · J abre el registro."
	var actions: Array[Dictionary] = []
	var mode = ""
	var hold_progress = -1.0
	var indication = Rules.trial_signal(active_trial, trial_clock)
	if yarn.active:
		ui.sync(screen, flashlight, stress)
		ui.render_hud(top, "Libera los nudos antes de que vuelva La Descosida", "", "", "")
		ui.render_controls({
			"mode": "entangled", "sequence": yarn.sequence, "step": yarn.step,
			"seconds": yarn.time_left, "duration": yarn.duration,
			"charge": battery, "lit": flashlight, "spares": run.spare_batteries,
			"keys": run.keys, "reserve": reserve, "recharge_available": run.spare_batteries > 0 and battery < 99.0,
		})
		ui.render_trial(null, "", {})
		return
	if active_trial != null:
		mode = active_trial.id
		match mode:
			"knots":
				actions.append({"key": "1–3", "action": "Repetir la secuencia", "hold": false})
				actions.append({"key": "E", "action": "Volver a ver", "hold": false})
			"roller":
				actions.append({"key": "E", "action": "Tirar ahora" if indication.active else "Esperar el golpe real", "hold": false})
			"seam":
				actions.append({"key": "E", "action": "Abrir la costura" if indication.active else "Suelta hasta que afloje", "hold": indication.active})
				hold_progress = active_trial.progress / active_trial.total
		actions.append({"key": "C", "action": "Soltar", "hold": false})
	elif not target.is_empty():
		actions.append({"key": "E", "action": _target_label(), "hold": false})
	if prefs.diagnostics:
		top += "   /   %d FPS · %d OBJ" % [Engine.get_frames_per_second(), get_viewport().get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_OBJECTS_IN_FRAME)]
	ui.sync(screen, flashlight, stress)
	ui.render_hud(top, goal if prefs.hints else "", "", message if elapsed < message_until else "", sound_caption if prefs.captions and elapsed < caption_until else "")
	ui.render_controls({
		"mode": mode, "parts": actions, "progress": hold_progress,
		"charge": battery, "lit": flashlight, "spares": run.spare_batteries,
		"keys": run.keys, "reserve": reserve, "recharge_available": run.spare_batteries > 0 and battery < 99.0,
	})
	ui.render_trial(active_trial, trial_feedback, indication)
