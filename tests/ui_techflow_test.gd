extends SceneTree

# Comprueba la presentación y las acciones de interfaz sin abrir el navegador.
const INTERFACE = preload("res://scripts/ui.gd")

class GameStub extends Node:
	var inputs: Array[String] = []
	var marks = 0

	func toggle_lamp() -> void: pass
	func use_battery() -> void: pass
	func open_journal() -> void: pass
	func toggle_pause() -> void: pass
	func finish_capture() -> void: pass
	func start_run(_key: String) -> void: pass
	func touch_move(_direction: Vector2, _pressed: bool) -> void: pass
	func touch_use(_pressed: bool) -> void: pass
	func open_settings(_from: String) -> void: pass
	func trial_action(_key: String) -> void: pass
	func recall_trial() -> void: pass
	func leave_trial() -> void: pass
	func toggle_trail_knot() -> void: marks += 1

	func touch_enabled() -> bool:
		return true

	func disentangle_input(key: String) -> void:
		inputs.append(key)

var _failures = 0
var _completed = 0

# El lienzo se construye después de que la raíz esté disponible.
func _initialize() -> void:
	call_deferred("_test")

func _test() -> void:
	var game = GameStub.new()
	root.add_child(game)
	var ui = INTERFACE.new()
	game.add_child(ui)
	ui.setup(game)
	ui.sync("intro", false, 0.0)
	ui.play_studio_intro(_advance)
	var brand = ui.overlay.find_child("BannerOriginal", true, false)
	_expect(brand is TextureRect and brand.texture != null and brand.accessibility_name == "Tech-Flow", "La presentación usa el banner original del estudio")
	_expect(ui.finish_studio_intro(), "La presentación se puede omitir")
	_expect(not ui.finish_studio_intro() and _completed == 1, "La salida solo invoca una vez al juego")

	ui.sync("menu", false, 0.0)
	ui.show_title()
	_expect(_has_text(ui.overlay, "Extras"), "Extras aparece en la portada")
	ui._show_extras()
	_expect(_has_text(ui.overlay, "1216546976"), "Extras muestra el identificador indicado")
	_expect(_has_text(ui.overlay, "techflowofficial.vercel.app ↗"), "Extras muestra la dirección del estudio")
	await process_frame
	await process_frame
	var identifier = ui.overlay.find_child("IdentificadorBinance", true, false)
	_expect(identifier is Label and identifier.get_line_count() == 1 and identifier.size.x >= identifier.get_combined_minimum_size().x, "Extras conserva el identificador completo en una línea")
	_expect(ui.close_controls(), "Se puede volver desde Extras a la portada")

	ui.sync("playing", true, 0.0)
	var sequence = {"mode": "entangled", "sequence": ["2", "1", "3"], "step": 0, "seconds": 4.1, "duration": 5.0, "touch": true}
	ui.render_controls(sequence)
	_expect(ui._tangle_panel.is_visible_in_tree() and ui._tangle_slots[0].text == "› 2", "El estambre señala la primera acción")
	_expect(ui._tangle_touch.visible and ui._tangle_clock.text == "4.1 s", "El estambre muestra controles táctiles y el plazo")
	ui._tangle_touch.get_child(1).pressed.emit()
	_expect(game.inputs == ["2"], "El botón táctil entrega la tecla correcta")
	sequence.step = 1
	ui.render_controls(sequence)
	_expect(ui._tangle_slots[0].text == "✓" and ui._tangle_slots[1].text == "› 1", "El siguiente nudo reemplaza al resuelto")
	ui.render_controls({"mode": ""})
	_expect(not ui._tangle_panel.visible, "La tarjeta cierra cuando se libera el movimiento")

	var trial = {"id": "knots", "progress": 0.0, "total": 5.0}
	ui.trial_buttons(trial)
	ui.render_trial(trial, "", {"phase": "show", "token": 2, "knot": "3"})
	_expect(ui.trial_mark.text == "3" and ui._trial_recall.disabled, "La pulsación visible no se mezcla con la repetición")
	_expect(ui._trial_visual._step == 2 and ui._trial_inputs[0].disabled, "Se muestra la puntada actual y se reserva la entrada táctil hasta el final del patrón")
	ui.render_trial(trial, "", {"phase": "enter"})
	_expect(not ui.trial_mark.visible and not ui._trial_recall.disabled, "La puntada se retira y se permite repetir")
	_expect(not ui._trial_inputs[0].disabled, "Los nudos se pueden tocar después de ver el patrón")
	trial = {"id": "roller", "progress": 0.0, "total": 4.0}
	ui.trial_buttons(trial)
	ui.render_trial(trial, "", {"phase": "decoy", "token": 0})
	_expect(ui._trial_visual._phase == "decoy" and ui.trial_pulse.text == "Rebote · espera", "El rebote del rodillo tiene una señal diferenciada")
	ui.render_trial(trial, "", {"phase": "pull", "token": 1, "phase_progress": 0.33})
	_expect(ui.trial_pulse.text == "Tira" and is_equal_approx(ui._trial_visual._phase_progress, 0.33), "El anillo del golpe real usa el tiempo restante de la jugada")
	trial.lastPulse = 1
	trial.progress = 1.0
	ui.render_trial(trial, "Tirón firme", {"phase": "pull", "token": 1})
	_expect(ui._trial_visual._phase == "used" and ui._trial_visual._done == 1.0, "Un golpe aprovechado deja de pedir un tirón")
	trial = {"id": "seam", "progress": 1.14, "total": 3.36}
	ui.trial_buttons(trial)
	ui.render_trial(trial, "Remate firme", {"phase": "calm", "gripping": true})
	_expect(ui._trial_visual._gripping and ui.trial_pulse.text == "Abriendo", "La costura muestra el agarre y su remate acumulado")
	ui.render_trial(trial, "", {"phase": "warning", "phase_progress": 0.6})
	_expect(not ui._trial_visual._gripping and ui.trial_pulse.text == "Suelta", "La costura indica que hay que soltar antes del cierre")
	ui.trial_buttons(null)
	ui.render_trial(null, "", {})

	ui.sync("playing", false, 0.0)
	ui.render_visual_hud({"phase": "puzzle", "has_clue": true, "target_kind": "door", "target_id": "room-131",
		"pinned_door": "room-131", "thread_enabled": true, "thread_count": 2})
	ui.render_controls({"action": "Puerta 131", "key": "E", "charge": 64.0, "spares": 1, "keys": ["215"]})
	await process_frame
	await process_frame
	_expect(ui.shade.visible and ui.objective.get_visible_line_count() == 1 and ui.objective.text == "Elige la puerta", "El objetivo permanece legible a oscuras")
	_expect(ui.pin_number.text == "131" and ui.touch_main_action.icon == ui.pin_icon.texture, "La puerta marcada y la acción muestran el mismo glifo")
	_expect(ui.equipment.charge == 64 and ui.equipment.spares == 1 and ui.equipment.keys.size() == 1, "El equipo muestra la carga, las pilas y las llaves")
	_expect(ui.touch_thread.is_visible_in_tree() and ui.thread_count.text == "2/3", "Los controles táctiles muestran la acción de hilo")
	ui.touch_thread.pressed.emit()
	_expect(game.marks == 1, "El botón táctil ejecuta la acción de hilo")

	ui.set_reduced_motion(true)
	ui.sync("intro", false, 0.0)
	ui.play_studio_intro(_advance)
	await create_timer(2.5).timeout
	_expect(_completed == 2 and not ui.finish_studio_intro(), "La intro reducida termina de forma automática y sin repetir su salida")
	if _failures == 0:
		print("Presentación Tech-Flow, Extras y controles de estambre verificados")
	quit(0 if _failures == 0 else 1)

func _advance() -> void:
	_completed += 1

func _expect(ok: bool, explanation: String) -> void:
	if not ok:
		_failures += 1
		push_error(explanation)

func _has_text(node: Node, wanted: String) -> bool:
	if (node is Label or node is Button) and node.text == wanted:
		return true
	for child in node.get_children():
		if _has_text(child, wanted):
			return true
	return false
