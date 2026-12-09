extends SceneTree

# Comprueba la presentación y las acciones de interfaz sin abrir el navegador.
const INTERFACE = preload("res://scripts/ui.gd")

class GameStub extends Node:
	var inputs: Array[String] = []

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

	var trial = {"id": "knots", "title": "Prueba de puntadas", "hint": "Observa el patrón.", "progress": 0.0, "total": 1.0}
	ui.trial_buttons(trial)
	ui.render_trial(trial, "", {"phase": "show", "label": "Puntada 1", "detail": "Mira", "knot": "3"})
	_expect(ui.trial_mark.text == "3" and ui._trial_recall.disabled, "La pulsación visible no se mezcla con la repetición")
	ui.render_trial(trial, "", {"phase": "enter", "label": "Repite la secuencia", "detail": "", "knot": ""})
	_expect(not ui.trial_mark.visible and not ui._trial_recall.disabled, "La puntada se retira y se permite repetir")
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
