extends CanvasLayer

# Esta capa monta la portada, los menús y el HUD sobre la cámara 3D.
const INK = Color("#f1e5da")
const MUTED = Color("#bca9a8")
const THREAD = Color("#d3a89a")
const RUST = Color("#a63e50")
const BLOOD = Color("#f08b8d")
const EDGE = Color("#56333b")
const WALL = preload("res://assets/textures/wallpaper.png")
const VELVET = preload("res://assets/textures/velvet.png")
const MENU_FRAME = "res://assets/textures/main_menu.webp"
const BINANCE_ID = "1216546976"
const TECH_FLOW_URL = "https://techflowofficial.vercel.app"
const StudioBrand = preload("res://scripts/studio_brand.gd")
const TitleTransition = preload("res://scripts/title_transition.gd")
const RitualVisual = preload("res://scripts/ritual_visual.gd")
const HotelSignals = preload("res://scripts/hotel_signals.gd")
const TECH_FLOW_EMBLEM = "res://assets/tech-flow/emblema.png"
const STUDIO_INK = Color("#8beaf6")

# Desplaza levemente el render del hotel. La opción de movimiento reducido anula el desplazamiento.
const TITLE_SCENE = """
shader_type canvas_item;
uniform sampler2D room : source_color, repeat_disable, filter_linear;
uniform float motion = 1.0;
uniform float aspect = 1.7778;

float noise(vec2 point) {
	return fract(sin(dot(point, vec2(37.1, 97.3))) * 46753.5453);
}

void fragment() {
	vec2 uv = UV;
	vec2 art_uv = uv;
	float scale = min(1.0, aspect / 1.7778);
	art_uv.x = 0.72 + (uv.x - 0.72) * scale;
	art_uv = vec2(0.70, 0.47) + (art_uv - vec2(0.70, 0.47)) * 0.966;
	art_uv += vec2(sin(TIME * 0.28) * 0.005, sin(TIME * 0.18) * 0.004) * motion;
	vec3 ink = vec3(0.018, 0.012, 0.021);
	vec3 sampled = texture(room, art_uv).rgb;
	float weight = smoothstep(0.16, 0.68, uv.x);
	float rim = 1.0 - smoothstep(0.33, 0.77, length((uv - vec2(0.68, 0.46)) * vec2(0.83, 1.1)));
	float breathing = 0.90 + 0.10 * sin(TIME * 0.41) * motion;
	vec3 color = mix(ink, sampled * vec3(0.84, 0.56, 0.64) * rim * breathing, weight);
	color = mix(color, ink, 1.0 - smoothstep(0.005, 0.094, min(uv.y, 1.0 - uv.y)));
	float weave = sin(uv.y * 1423.0) * sin(uv.x * 2082.0) * 0.009;
	float dust = step(0.997, noise(floor((uv + vec2(0.0, TIME * 0.003 * motion)) * vec2(201.0, 152.0))));
	color += vec3(0.20, 0.086, 0.076) * dust * rim * 0.19;
	COLOR = vec4(color + weave * (0.40 + weight * 0.6), 1.0);
}
"""

# Mezcla la textura base con un halo suave para separar el modal del escenario.
const BACKDROP = """
shader_type canvas_item;
uniform sampler2D fabric : source_color, repeat_enable, filter_linear_mipmap;
uniform vec3 hue : source_color = vec3(0.30, 0.034, 0.073);
uniform float motion = 1.0;

float grain(vec2 point) {
	return fract(sin(dot(point, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV;
	vec2 radial = (uv - vec2(0.69, 0.43)) * vec2(1.2, 0.89);
	float glow = exp(-8.9 * dot(radial, radial));
	float breath = 1.0 + sin(TIME * 0.48) * 0.074 * motion;
	vec3 weave = texture(fabric, vec2(uv.x * 1.7, uv.y)).rgb;
	vec3 color = vec3(0.013, 0.008, 0.012) + weave * (0.021 + 0.077 * glow);
	color += hue * glow * 0.29 * breath;
	float broken = step(0.971, grain(floor(uv * vec2(310.0, 203.0))));
	color += hue * broken * 0.062;
	COLOR = vec4(color, 1.0);
}
"""

# Somete la periferia a un viñeteado que crece con el pánico y la captura.
const ATMOSPHERE = """
shader_type canvas_item;
uniform float panic = 0.0;
uniform float hurt = 0.0;
uniform float motion = 1.0;

float hash(vec2 point) {
	return fract(sin(dot(point, vec2(71.7, 247.7))) * 47811.7);
}

void fragment() {
	vec2 p = (UV - vec2(0.5, 0.50)) * vec2(1.03, 0.94);
	float radius = length(p);
	float pulse = sin(TIME * (2.34 + panic * 2.0)) * 0.14 * motion;
	float edge = smoothstep(0.20, 0.70, radius);
	float fringe = smoothstep(0.36, 0.68, radius);
	float closure = smoothstep(0.54, 0.98, hurt);
	float cine = max(0.0, closure * 0.050 - min(UV.y, 1.0 - UV.y));
	float fibers = hash(floor(FRAGCOORD.xy * vec2(0.32, 0.54))) * fringe * 0.048;
	float opacity = edge * (0.25 + panic * (0.31 + pulse) + hurt * 0.38) + fibers + cine * 13.0;
	float bruise = max(panic * 0.54, hurt * 0.72);
	vec3 color = vec3(0.083, 0.002, 0.018) * bruise * fringe;
	COLOR = vec4(color, clamp(opacity, 0.0, 0.96));
}
"""

# Las costuras se dibujan en el contorno del panel y se regeneran al cambiar su tamaño.
class Stitches extends Control:
	var color = Color("#a35f63")
	var margin = 8.0
	var cut = false

	# Las puntadas solo deben rehacerse al cambiar el perímetro del panel.
	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			queue_redraw()

	func _draw() -> void:
		var bounds = size - Vector2(margin, margin)
		for x in range(int(margin) + 8, int(bounds.x) - 4, 14):
			var tilt = 1.0 if floori(float(x) / 14.0) % 2 == 0 else -1.0
			if cut and x % 5 == 1:
				continue
			draw_line(Vector2(x - 2, margin - 1.7 * tilt), Vector2(x + 3, margin + 1.7 * tilt), color, 1.1, true)
			draw_line(Vector2(x - 2, bounds.y + 1.6 * tilt), Vector2(x + 3, bounds.y - 1.6 * tilt), color.darkened(0.15), 1.1, true)
		for y in range(int(margin) + 9, int(bounds.y) - 5, 15):
			draw_line(Vector2(margin - 1.6, y + 2), Vector2(margin + 1.6, y - 2), color.darkened(0.12), 1.0, true)
			draw_line(Vector2(bounds.x + 1.6, y + 2), Vector2(bounds.x - 1.6, y - 2), color.darkened(0.20), 1.0, true)
		for offset in [Vector2(margin, margin), bounds]:
			draw_circle(offset, 2.4, color.lightened(0.17), true, -1, true)


# Dibujo ligero de la retícula. Solo cambia cuando la mira alcanza un objetivo.
class Reticle extends Control:
	var engaged = false
	var high_contrast = false

	func _draw() -> void:
		var center = size * 0.5
		var tint = Color("#fff5ee") if high_contrast else Color("#f3c6ac") if engaged else Color("#d9aaa375")
		draw_circle(center, 3.2 if engaged else 2.2, Color("#080509b9"), true, -1, true)
		draw_circle(center, 1.7 if engaged else 1.1, tint, true, -1, true)
		if engaged:
			for direction in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				var corner = center + direction * 7.0
				draw_polyline(PackedVector2Array([corner - Vector2(direction.x * 3.5, 0), corner, corner - Vector2(0, direction.y * 3.5)]), tint, 1.3, true)


# Indicadores de linterna, repuestos y llaves dibujados sobre un solo control.
class Equipment extends Control:
	var typeface: Font
	var charge = 0
	var lit = false
	var spares = 0
	var reserve = 0
	var enabled = false
	var touch = false
	var high_contrast = false
	var keys: Array = []

	# Compara el estado visible antes de pedir un redibujado del equipo.
	func update_items(data: Dictionary, touch_input: bool) -> void:
		var next_charge = clampi(ceili(float(data.get("charge", 0.0))), 0, 100)
		var next_keys: Array = data.get("keys", [])
		var next_lit: bool = data.get("lit", false)
		var next_spares: int = data.get("spares", 0)
		var next_reserve: int = data.get("reserve", 0)
		var next_enabled: bool = data.get("recharge_available", false)
		if charge == next_charge and keys == next_keys and lit == next_lit and spares == next_spares and reserve == next_reserve and enabled == next_enabled and touch == touch_input:
			return
		charge = next_charge
		keys = next_keys.duplicate()
		lit = next_lit
		spares = next_spares
		reserve = next_reserve
		enabled = next_enabled
		touch = touch_input
		accessibility_name = "Linterna %s al %d%% · %d pilas · %d llaves" % ["encendida" if lit else "apagada", charge, spares, keys.size()]
		queue_redraw()

	func _draw() -> void:
		var edge = Color("#e4cfae") if high_contrast else Color("#78535a")
		var white = Color("#fff3e3")
		var secondary = Color("#b99b9d")
		var fill = Color("#ff9a9b") if charge <= 20 else Color("#e8c397")
		draw_rect(Rect2(Vector2.ZERO, size), Color("#120d15f3"))
		draw_rect(Rect2(Vector2(0.5, 0.5), size - Vector2.ONE), edge, false)
		# Una puntada por segmento deja una silueta legible incluso en escala de grises.
		_icon("lamp", Vector2(10, 8), fill if lit else secondary, 19.0)
		if not lit:
			draw_line(Vector2(11, 25), Vector2(28, 8), edge, 1.0, true)
		var number = "%d%%" % charge
		var reading_right = size.x - (32.0 if not touch else 10.0)
		var number_width = typeface.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var bar_width = (reading_right - number_width - 35.0 - 14.0) / 5.0
		for cell in range(5):
			var at = Vector2(34.0 + cell * (bar_width + 2.5), 14)
			var part = clampf(float(charge) * 0.05 - cell, 0.0, 1.0)
			draw_rect(Rect2(at, Vector2(bar_width, 7)), edge.darkened(0.45), false)
			if part > 0.0:
				draw_rect(Rect2(at, Vector2(bar_width * part, 7)), fill if lit or high_contrast else fill.darkened(0.18))
		draw_string(typeface, Vector2(reading_right - number_width, 22), number, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, white)
		if not touch:
			_cap(Vector2(size.x - 24, 9), "F", 14, white)
		draw_line(Vector2(9, 33), Vector2(size.x - 9, 33), edge.darkened(0.40))
		_icon("battery", Vector2(9, 40), secondary, 16.0)
		var refills = "×%d" % spares
		if reserve > 0:
			refills += "+%d" % reserve
		draw_string(typeface, Vector2(29, 52), refills, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, white)
		if enabled and not touch and size.x >= 170.0:
			_cap(Vector2(75, 40), "B", 14, fill)
		for index in range(3):
			var active = index < keys.size()
			var point = Vector2(size.x - 65 + index * 18, 40)
			_icon("key", point, fill if active else secondary.darkened(0.53), 15.0)
			if active:
				draw_line(point + Vector2(3, 17), point + Vector2(12, 17), fill, 1.0, true)

	func _icon(kind: String, point: Vector2, tint: Color, extent: float) -> void:
		draw_texture_rect(HotelSignals.object_texture(kind), Rect2(point, Vector2.ONE * extent), false, tint)

	# Pinta la tecla junto al indicador correspondiente sin crear un nodo adicional.
	func _cap(point: Vector2, key: String, width: float, tint: Color) -> void:
		draw_rect(Rect2(point, Vector2(width, 15)), Color("#33242e"))
		draw_rect(Rect2(point, Vector2(width, 15)), tint.darkened(0.25), false)
		draw_string(typeface, point + Vector2(3, 11), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, tint)


# Referencias a las capas y controles persistentes durante la partida.
var game: Node
var canvas: Control
var shade: ColorRect
var veil: ColorRect
var vignette: ColorRect
var hud: Control
var overlay: Control
var card: VBoxContainer
var top_board: PanelContainer
var objective: Label
var objective_icon: TextureRect
var pin_board: PanelContainer
var pin_icon: TextureRect
var pin_number: Label
var diagnostics: Label
var caption: Label
var status: Label
var bottom_copy: Control
var crosshair: Reticle
var trial_box: PanelContainer
var trial_title: Label
var trial_feedback: Label
var trial_actions: HBoxContainer
var trial_pulse: Label
var trial_mark: Label
var _trial_visual: RitualVisual
var _trial_keyboard: HBoxContainer
var _trial_inputs: Array[Button] = []
var touch_controls: Control
var capture_box: PanelContainer
var capture_caption: Label
var capture_skip: Button
var screen = "menu"
var contrast = false
var reduced_motion = false
var serif: SystemFont
var mono: SystemFont
var sans: SystemFont
# Los materiales y las cachés evitan reconstruir una pantalla por cada cambio del reloj.
var _vignette_style: ShaderMaterial
var _menu_style: ShaderMaterial
var _first_button: Button
var _last_trial_id = ""
var equipment: Equipment
var action_panel: PanelContainer
var action_flow: HBoxContainer
var action_anchor: CenterContainer
var action_meter: ProgressBar
var touch_pad: GridContainer
var touch_main_action: Button
var touch_lamp: Button
var touch_battery: Button
var touch_journal: Button
var touch_pause: Button
var touch_thread: Button
var touch_dock: GridContainer
var shortcut_strip: HBoxContainer
var thread_shortcut: HBoxContainer
var thread_count: Label
var _target_kind = ""
var _target_id = ""
var _hud_tactile = false
var _shown_objective = ""
var _shown_pin = ""
var _action_context: Array = []
var _title_content: VBoxContainer
var _title_header: Label
var _title_scene: ShaderMaterial
var _controls_open = false
# La portada conserva un único ciclo de intro y un único panel de estambre.
var _studio_tween: Tween
var _studio_callback: Callable
var _studio_playing = false
var _studio_wave: TitleTransition
var _studio_wave_tween: Tween
var _tangle_panel: PanelContainer
var _tangle_flow: HBoxContainer
var _tangle_touch: HBoxContainer
var _tangle_clock: Label
var _tangle_meter: ProgressBar
var _tangle_slots: Array[Label] = []
var _tangle_sequence: Array = []
var _tangle_step = -1
var _trial_recall: Button
var _trial_signal_color = Color.TRANSPARENT


# Monta una sola vez las capas permanentes y registra el redimensionado de la portada.
func setup(controller: Node) -> void:
	game = controller
	layer = 10
	serif = _font(["Georgia", "Baskerville", "DejaVu Serif", "Times New Roman"])
	mono = _font(["Cascadia Mono", "Consolas", "Liberation Mono"])
	sans = _font(["Segoe UI", "Noto Sans", "DejaVu Sans"])
	canvas = Control.new()
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.theme = _make_theme()
	add_child(canvas)
	_full(canvas)

	shade = _rect(canvas, Color.BLACK)
	vignette = _rect(canvas, Color.WHITE)
	_vignette_style = _shader(ATMOSPHERE)
	vignette.material = _vignette_style
	veil = _rect(canvas, Color.BLACK)
	veil.hide()

	hud = _surface(canvas)
	_build_hud()
	_build_tangle()
	overlay = _surface(canvas)
	_build_capture()
	_build_touch()
	canvas.resized.connect(_layout_title)
	canvas.resized.connect(_layout_tangle)
	canvas.resized.connect(_layout_hud)
	_layout_hud()


# Presenta una sola vez el sello del estudio. La animación y el salto comparten la misma salida.
func play_studio_intro(callback: Callable) -> void:
	_remove_studio_wave()
	_clear_overlay()
	_controls_open = false
	overlay.show()
	_studio_callback = callback
	_studio_playing = true
	var background = _rect(overlay, Color("#030816"))
	var stage = _surface(background)
	var brand = StudioBrand.new()
	stage.add_child(brand)
	_full(brand)
	brand.show_reduced(reduced_motion)
	brand.set_reveal(1.0 if reduced_motion else 0.0)
	var skip_center = CenterContainer.new()
	stage.add_child(skip_center)
	skip_center.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	skip_center.offset_left = -116
	skip_center.offset_right = 116
	skip_center.offset_top = -74
	skip_center.offset_bottom = -23
	skip_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var skip = _button(skip_center, "Omitir · Esc", func(): finish_studio_intro())
	skip.add_theme_stylebox_override("normal", _style(Color("#060d1f"), Color("#245b86"), Vector2(16, 7)))
	skip.add_theme_stylebox_override("hover", _style(Color("#0b1428"), Color("#00f2fe"), Vector2(16, 7)))
	skip.add_theme_stylebox_override("focus", _style(Color(0, 0, 0, 0), Color("#2c9ce7"), Vector2(16, 7)))
	_focus_first(skip)
	# La animación se mantiene dentro de la pantalla. La opción de movimiento reducido fija la marca.
	_studio_tween = create_tween()
	if reduced_motion:
		_studio_tween.tween_interval(1.9)
	else:
		_studio_tween.tween_method(brand.set_reveal, 0.0, 1.0, 2.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_studio_tween.tween_interval(0.48)
	_studio_tween.tween_callback(_start_studio_wave)


# Mantiene la ola fuera del árbol del menú para que reconstruirlo no corte la animación.
func _start_studio_wave() -> void:
	if not _studio_playing:
		return
	_studio_tween = null
	_studio_wave = TitleTransition.new()
	canvas.add_child(_studio_wave)
	_studio_wave.configure(reduced_motion)
	_studio_wave_tween = create_tween()
	var cover_time = 0.14 if reduced_motion else 0.74
	var reveal_time = 0.16 if reduced_motion else 0.72
	_studio_wave_tween.tween_method(_studio_wave.set_cover, 0.0, 1.0, cover_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_studio_wave_tween.tween_callback(_swap_studio_screen)
	if not reduced_motion:
		_studio_wave_tween.tween_interval(0.07)
	_studio_wave_tween.tween_method(_studio_wave.set_reveal, 0.0, 1.0, reveal_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_studio_wave_tween.tween_callback(_finish_studio_wave)


# Cambia de pantalla en el fotograma de cobertura completa y consume el callback una sola vez.
func _swap_studio_screen() -> void:
	var callback = _studio_callback
	_clear_overlay()
	if callback.is_valid():
		callback.call()
	if is_instance_valid(_studio_wave):
		_studio_wave.focus_mode = Control.FOCUS_ALL
		_studio_wave.grab_focus.call_deferred()


# Elimina la capa temporal tras descubrir el menú y devuelve el foco a la primera opción.
func _finish_studio_wave() -> void:
	_studio_wave_tween = null
	_remove_studio_wave()
	if is_instance_valid(_first_button) and _first_button.is_visible_in_tree():
		_first_button.grab_focus()


func _remove_studio_wave() -> void:
	if _studio_wave_tween != null and _studio_wave_tween.is_valid():
		_studio_wave_tween.kill()
	_studio_wave_tween = null
	if is_instance_valid(_studio_wave):
		_studio_wave.hide()
		_studio_wave.queue_free()
	_studio_wave = null


# Omitir la presentación cambia de pantalla de inmediato y cancela cualquier ola pendiente.
func finish_studio_intro() -> bool:
	if not _studio_playing:
		return false
	_remove_studio_wave()
	_swap_studio_screen()
	return true


# Crea una fuente del sistema con alternativas para otras plataformas.
func _font(names: Array) -> SystemFont:
	var font = SystemFont.new()
	font.font_names = PackedStringArray(names)
	return font


# Compila el código visual y devuelve un material independiente para sus parámetros.
func _shader(source: String) -> ShaderMaterial:
	var shader = Shader.new()
	shader.code = source
	var material = ShaderMaterial.new()
	material.shader = shader
	return material


# Crea un contenedor sin captura de ratón que ocupa el rectángulo de su padre.
func _surface(parent: Node) -> Control:
	var control = Control.new()
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(control)
	_full(control)
	return control


# Ancla el control a los cuatro bordes del padre.
func _full(control: Control) -> void:
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


# Crea un plano de color que nunca intercepta los clics.
func _rect(parent: Node, color: Color) -> ColorRect:
	var rect = ColorRect.new()
	rect.color = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
	_full(rect)
	return rect


# Reúne las medidas, los bordes y los márgenes internos de un panel.
func _style(color: Color, border: Color = Color.TRANSPARENT, padding: Vector2 = Vector2(12, 8), left_width: int = 1) -> StyleBoxFlat:
	var box = StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = border
	box.set_border_width_all(1)
	box.border_width_left = left_width
	box.content_margin_left = padding.x
	box.content_margin_right = padding.x
	box.content_margin_top = padding.y
	box.content_margin_bottom = padding.y
	return box


# Aplica tipografía, foco y contraste comunes sin duplicar estilos por menú.
func _make_theme() -> Theme:
	var theme = Theme.new()
	theme.default_font = sans
	theme.default_font_size = 17
	theme.set_color("font_color", "Label", INK)
	for type in ["Button", "CheckButton", "OptionButton"]:
		theme.set_color("font_color", type, INK)
		theme.set_color("font_hover_color", type, Color("#fff3e9"))
		theme.set_color("font_pressed_color", type, Color("#ffe4dc"))
		theme.set_stylebox("normal", type, _style(Color("#21141c"), EDGE))
		theme.set_stylebox("hover", type, _style(Color("#382028"), Color("#a66d76")))
		theme.set_stylebox("pressed", type, _style(Color("#4e202d"), BLOOD))
		theme.set_stylebox("focus", type, _style(Color.TRANSPARENT, THREAD))
	theme.set_stylebox("slider", "HSlider", _style(Color("#2c1923"), EDGE, Vector2(0, 4)))
	theme.set_stylebox("grabber_area", "HSlider", _style(Color("#964552"), Color("#b66a72"), Vector2(0, 4)))
	theme.set_stylebox("grabber_area_highlight", "HSlider", _style(Color("#bf7076"), BLOOD, Vector2(0, 4)))
	theme.set_stylebox("scroll", "VScrollBar", _style(Color("#24141d"), EDGE, Vector2(3, 0)))
	theme.set_stylebox("grabber", "VScrollBar", _style(Color("#8a4c56"), EDGE, Vector2(3, 0)))
	theme.set_stylebox("grabber_highlight", "VScrollBar", _style(Color("#bc7378"), THREAD, Vector2(3, 0)))
	theme.set_stylebox("grabber_pressed", "VScrollBar", _style(Color("#bc7378"), BLOOD, Vector2(3, 0)))
	theme.set_stylebox("background", "ProgressBar", _style(Color("#150a10"), EDGE, Vector2(0, 0)))
	theme.set_stylebox("fill", "ProgressBar", _style(Color("#a54a5a"), BLOOD, Vector2(0, 0)))
	theme.set_stylebox("panel", "PopupMenu", _style(Color("#1b1118"), Color("#8a4c56")))
	theme.set_stylebox("hover", "PopupMenu", _style(Color("#442731"), Color("#c28887")))
	theme.set_color("font_color", "PopupMenu", INK)
	return theme


# Crea un texto decorativo que se ajusta al ancho del contenedor.
func _label(parent: Node, value: String = "", size: int = 16, color: Color = INK, font: Font = null) -> Label:
	var label = Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color("#0b060bd9"))
	label.add_theme_constant_override("shadow_offset_y", 1)
	if font != null:
		label.add_theme_font_override("font", font)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


# Usa la misma silueta que las placas del hotel y limita su área dentro de la fila.
func _symbol(parent: Node, texture: Texture2D, tint: Color, extent: float) -> TextureRect:
	var icon = TextureRect.new()
	icon.texture = texture
	icon.self_modulate = tint
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2.ONE * extent
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(icon)
	return icon


# Conecta la acción del botón y deja que el motor gestione el foco.
func _button(parent: Node, title: String, action: Callable, primary: bool = false) -> Button:
	var button = Button.new()
	button.text = title
	button.custom_minimum_size.y = 44
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if primary:
		button.add_theme_stylebox_override("normal", _style(Color("#481d2a"), Color("#9a515c"), Vector2(15, 9), 3))
		button.add_theme_stylebox_override("hover", _style(Color("#612636"), Color("#df9697"), Vector2(15, 9), 3))
		button.add_theme_stylebox_override("pressed", _style(Color("#6c293c"), BLOOD, Vector2(15, 9), 3))
	parent.add_child(button)
	button.pressed.connect(action)
	return button


# Reserva espacio interior alrededor de los controles hijos.
func _pad(parent: Node, x: int, y: int) -> MarginContainer:
	var margin = MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, x)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, y)
	parent.add_child(margin)
	return margin


# Ordena los elementos de arriba abajo con un espacio constante.
func _stack(parent: Node, separation: int = 10) -> VBoxContainer:
	var box = VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", separation)
	parent.add_child(box)
	return box


# Ordena los elementos de izquierda a derecha para compartir el espacio disponible.
func _row(parent: Node, separation: int = 10) -> HBoxContainer:
	var box = HBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", separation)
	parent.add_child(box)
	return box


# Superpone puntadas nativas sin que el dibujo intercepte el ratón.
func _stitches(parent: Node, color: Color, margin: float = 8.0) -> void:
	var stitch = Stitches.new()
	stitch.color = color
	stitch.margin = margin
	stitch.cut = margin >= 12.0
	stitch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(stitch)
	_full(stitch)


# Pinta el fondo de un panel y delega su tamaño al contenido.
func _frame(parent: Node, color: Color, border: Color = EDGE, pad: Vector2 = Vector2(13, 9)) -> PanelContainer:
	var panel = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _style(color, border, pad))
	parent.add_child(panel)
	return panel


# Separa visualmente dos grupos de información.
func _rule(parent: Node, color: Color = EDGE) -> void:
	var line = HSeparator.new()
	var style = StyleBoxLine.new()
	style.color = color
	line.add_theme_stylebox_override("separator", style)
	parent.add_child(line)


# Mantiene el objetivo y el equipo en las esquinas para dejar libre el centro.
func _build_hud() -> void:
	top_board = _frame(hud, Color("#140d16eb"), Color("#714b55"), Vector2(8, 7))
	var top_line = _row(top_board, 6)
	objective_icon = _symbol(top_line, HotelSignals.object_texture("note"), HotelSignals.object_color("note"), 20.0)
	objective = _label(top_line, "", 14, INK)
	objective.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	objective.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	objective.autowrap_mode = TextServer.AUTOWRAP_OFF
	objective.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top_board.hide()
	pin_board = _frame(hud, Color("#181019ed"), Color("#785764"), Vector2(7, 4))
	var pin_line = _row(pin_board, 5)
	pin_icon = _symbol(pin_line, HotelSignals.object_texture("door"), THREAD, 17.0)
	pin_number = _label(pin_line, "", 13, INK, mono)
	pin_number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pin_number.autowrap_mode = TextServer.AUTOWRAP_OFF
	pin_board.hide()
	diagnostics = _label(hud, "", 12, INK, mono)
	diagnostics.hide()

	equipment = Equipment.new()
	equipment.typeface = mono
	equipment.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(equipment)
	equipment.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	equipment.hide()

	action_anchor = CenterContainer.new()
	action_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(action_anchor)
	_position_actions("")
	action_panel = _frame(action_anchor, Color("#180e18ed"), Color("#995866"), Vector2(10, 7))
	var actions = _stack(action_panel, 5)
	action_flow = _row(actions, 12)
	action_meter = ProgressBar.new()
	action_meter.show_percentage = false
	action_meter.max_value = 1.0
	action_meter.step = 0.005
	action_meter.custom_minimum_size.y = 4
	action_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	actions.add_child(action_meter)
	action_meter.hide()
	action_anchor.hide()

	var shortcut_area = _surface(hud)
	shortcut_area.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	shortcut_area.offset_left = -175
	shortcut_area.offset_right = -17
	shortcut_area.offset_top = -44
	shortcut_area.offset_bottom = -13
	shortcut_strip = _row(shortcut_area, 12)
	_full(shortcut_strip)
	shortcut_strip.alignment = BoxContainer.ALIGNMENT_END
	thread_shortcut = _row(shortcut_strip, 4)
	_symbol(thread_shortcut, HotelSignals.object_texture("thread"), HotelSignals.object_color("thread"), 17.0)
	_keycap(thread_shortcut, "T")
	thread_count = _label(thread_shortcut, "", 13, INK, mono)
	thread_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	thread_count.autowrap_mode = TextServer.AUTOWRAP_OFF
	var album = _row(shortcut_strip, 5)
	_symbol(album, HotelSignals.object_texture("journal"), THREAD, 17.0)
	_keycap(album, "J")
	shortcut_strip.hide()

	bottom_copy = _surface(hud)
	bottom_copy.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	var lines = _stack(bottom_copy, 3)
	_full(lines)
	lines.alignment = BoxContainer.ALIGNMENT_END
	status = _label(lines, "", 16, INK)
	caption = _label(lines, "", 14, BLOOD, mono)
	for label in [caption, status]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_constant_override("outline_size", 4)
		label.add_theme_color_override("font_outline_color", Color("#080509"))

	crosshair = Reticle.new()
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(crosshair)
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	crosshair.offset_left = -16
	crosshair.offset_top = -16
	crosshair.offset_right = 16
	crosshair.offset_bottom = 16
	_build_trial()


func _layout_hud() -> void:
	var width = canvas.size.x
	var compact = width < 540.0
	var margin = 10.0 if compact else 18.0
	top_board.offset_left = margin
	top_board.offset_top = margin
	var goal_width = minf(322.0, width - margin * 2.0) if screen == "echo" else maxf(103.0, minf(width - 179.0, 155.0))
	top_board.offset_right = margin + goal_width
	pin_board.position = Vector2(margin, margin + 41.0)
	diagnostics.position = Vector2(margin + 2.0, margin + 75.0)
	equipment.offset_left = -margin - (150.0 if compact else 186.0)
	equipment.offset_right = -margin
	equipment.offset_top = margin
	equipment.offset_bottom = margin + 62.0
	equipment.queue_redraw()
	var half = minf(335.0, width * 0.5 - 12.0)
	var tactile = game.touch_enabled() and screen == "playing"
	_hud_tactile = tactile
	bottom_copy.offset_left = -half
	bottom_copy.offset_right = half
	bottom_copy.offset_top = -235.0 if tactile else -116.0
	bottom_copy.offset_bottom = -133.0 if tactile else -35.0 if compact and screen == "playing" else -20.0
	var capture_half = minf(width * 0.5 - 12.0, 300.0)
	capture_box.offset_left = -capture_half
	capture_box.offset_right = capture_half
	capture_caption.add_theme_font_size_override("font_size", 15 if compact else 20)


# Recoloca las ayudas al pie durante un ritual o recuerdo para despejar el objeto de interés.
func _position_actions(mode: String) -> void:
	var contextual_bottom = mode in ["knots", "roller", "seam", "echo"]
	action_anchor.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM if contextual_bottom else Control.PRESET_CENTER)
	action_anchor.offset_left = -126
	action_anchor.offset_right = 126
	action_anchor.offset_top = -126 if mode == "echo" else -128 if contextual_bottom else 17
	action_anchor.offset_bottom = -84 if mode == "echo" else -78 if contextual_bottom else 63


# Muestra la secuencia de estambre con casillas fijas. El teclado y los botones táctiles comparten entrada.
func _build_tangle() -> void:
	var center = CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	center.offset_left = -278
	center.offset_right = 278
	center.offset_top = -75
	center.offset_bottom = 75
	_tangle_panel = _frame(center, Color("#120f18f2"), Color("#995c73"), Vector2(14, 12))
	_layout_tangle()
	var body = _stack(_tangle_panel, 8)
	var heading = _row(body, 10)
	_symbol(heading, HotelSignals.object_texture("thread"), BLOOD, 20.0)
	var label = _label(heading, "Desenreda", 23, INK, serif)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_tangle_clock = _label(heading, "", 16, THREAD, mono)
	_tangle_clock.autowrap_mode = TextServer.AUTOWRAP_OFF
	_tangle_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_tangle_clock.custom_minimum_size.x = 62.0
	_tangle_clock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tangle_flow = _row(body, 6)
	_tangle_flow.alignment = BoxContainer.ALIGNMENT_CENTER
	_tangle_meter = ProgressBar.new()
	_tangle_meter.show_percentage = false
	_tangle_meter.max_value = 1.0
	_tangle_meter.step = 0.01
	_tangle_meter.custom_minimum_size.y = 5
	_tangle_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(_tangle_meter)
	_tangle_touch = _row(body, 7)
	for key in ["1", "2", "3"]:
		var button = _button(_tangle_touch, key, func(): game.disentangle_input(key), true)
		button.custom_minimum_size = Vector2(46, 39)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.focus_mode = Control.FOCUS_NONE
	_tangle_panel.hide()

# Mantiene espacio para los mandos y evita que se corte el título en ventanas estrechas.
func _layout_tangle() -> void:
	if is_instance_valid(_tangle_panel):
		_tangle_panel.custom_minimum_size.x = clampf(canvas.size.x - 30.0, 290.0, 390.0)


# Solo vuelve a construir las teclas si cambia el patrón. El reloj se actualiza por separado.
func _render_tangle(context: Dictionary, touch: bool) -> void:
	_tangle_panel.show()
	_tangle_touch.visible = touch
	var sequence: Array = Array(context.get("sequence", []))
	var step = clampi(int(context.get("step", 0)), 0, sequence.size())
	if sequence != _tangle_sequence:
		_tangle_sequence = sequence.duplicate()
		_tangle_step = -1
		for child in _tangle_flow.get_children():
			_tangle_flow.remove_child(child)
			child.queue_free()
		_tangle_slots.clear()
		for command in sequence:
			_tangle_slots.append(_keycap(_tangle_flow, str(command), THREAD))
	if step != _tangle_step:
		_tangle_step = step
		for index in _tangle_slots.size():
			var slot = _tangle_slots[index]
			slot.text = "✓" if index < step else "› %s" % sequence[index] if index == step else str(sequence[index])
			var color = Color.WHITE if contrast else STUDIO_INK if index < step else Color("#ffc096") if index == step else MUTED
			slot.add_theme_color_override("font_color", color)
	var seconds = maxf(0.0, float(context.get("remaining", context.get("seconds", 0.0))))
	var length = maxf(0.10, float(context.get("duration", 1.0)))
	var clock_text = "%.1f s" % seconds
	if _tangle_clock.text != clock_text:
		_tangle_clock.text = clock_text
	_tangle_meter.value = clampf(seconds / length, 0.0, 1.0)


# Dibuja la representación de una tecla sin convertirla en un botón.
func _keycap(parent: Node, key: String, accent: Color = THREAD) -> Label:
	var panel = _frame(parent, Color("#362732"), accent.darkened(0.50), Vector2(7, 3))
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var label = _label(panel, key, 13, Color.WHITE if contrast else accent.lightened(0.17), mono)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size.x = 12.0
	return label


# Une una tecla y el verbo de su acción para que se lean como una sola ayuda.
func _binding(parent: Node, key: String, label: String, emphasized: bool = false) -> void:
	var row = _row(parent, 7)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	if not key.is_empty():
		_keycap(row, key, Color("#efb991") if emphasized else THREAD)
	var name = _label(row, label, 17 if emphasized else 13, Color.WHITE if contrast else INK if emphasized else MUTED)
	name.autowrap_mode = TextServer.AUTOWRAP_OFF
	name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


# La tarjeta conserva el estado visible y el dibujo usa las señales del ritual.
func _build_trial() -> void:
	trial_box = _frame(hud, Color("#180f18f7"), Color("#a36c76"), Vector2(12, 9))
	trial_box.name = "Ritual"
	trial_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	trial_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var contents = _stack(trial_box, 5)
	var heading = _row(contents, 6)
	trial_title = _label(heading, "", 22, INK, serif)
	trial_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	trial_title.autowrap_mode = TextServer.AUTOWRAP_OFF
	trial_feedback = _label(heading, "", 13, MUTED)
	trial_feedback.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	trial_feedback.autowrap_mode = TextServer.AUTOWRAP_OFF
	var signal_row = _row(contents, 6)
	signal_row.alignment = BoxContainer.ALIGNMENT_CENTER
	trial_mark = _label(signal_row, "", 16, THREAD, mono)
	trial_mark.custom_minimum_size.x = 20
	trial_mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	trial_mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	trial_pulse = _label(signal_row, "", 15, THREAD, sans)
	trial_pulse.autowrap_mode = TextServer.AUTOWRAP_OFF
	trial_pulse.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_trial_visual = RitualVisual.new()
	_trial_visual.typeface = mono
	_trial_visual.custom_minimum_size.y = 66.0
	_trial_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	contents.add_child(_trial_visual)
	_trial_keyboard = _row(contents, 12)
	_trial_keyboard.alignment = BoxContainer.ALIGNMENT_CENTER
	trial_actions = _row(contents, 4)
	canvas.resized.connect(_layout_trial)
	trial_box.minimum_size_changed.connect(_layout_trial)
	_layout_trial()
	trial_box.hide()


## Acerca la tarjeta al pie en ventanas compactas y deja libre el centro del escenario.
func _layout_trial() -> void:
	var half_width = minf(195.0, maxf(80.0, canvas.size.x * 0.5 - 9.0))
	var footer = 60.0 if canvas.size.y >= 510.0 else 24.0
	trial_box.offset_left = -half_width
	trial_box.offset_right = half_width
	trial_box.offset_bottom = -footer
	trial_box.offset_top = -footer - trial_box.get_combined_minimum_size().y


# Enlaza movimiento y acciones táctiles con las funciones que ya usa la partida.
func _build_touch() -> void:
	touch_controls = _surface(canvas)
	touch_controls.modulate.a = 0.92
	touch_pad = GridContainer.new()
	touch_pad.columns = 3
	touch_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	touch_controls.add_child(touch_pad)
	touch_pad.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	touch_pad.offset_left = 10
	touch_pad.offset_top = -106
	for direction in [Vector2.ZERO, Vector2.UP, Vector2.ZERO, Vector2.LEFT, Vector2.DOWN, Vector2.RIGHT]:
		if direction == Vector2.ZERO:
			touch_pad.add_child(Control.new())
			continue
		var mark = {Vector2.UP:"▲", Vector2.LEFT:"◀", Vector2.DOWN:"▼", Vector2.RIGHT:"▶"}[direction]
		var button = _button(touch_pad, mark, func(): pass)
		button.custom_minimum_size = Vector2(44, 44)
		button.focus_mode = Control.FOCUS_NONE
		button.button_down.connect(func(): game.touch_move(direction, true))
		button.button_up.connect(func(): game.touch_move(direction, false))
	var actions = _stack(touch_controls, 5)
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	actions.offset_left = -150
	actions.offset_right = -10
	actions.offset_top = -153
	actions.offset_bottom = -10
	touch_main_action = _button(actions, "Interactuar", func(): pass, true)
	touch_main_action.add_theme_font_size_override("font_size", 14)
	touch_main_action.add_theme_constant_override("icon_max_width", 17)
	touch_main_action.expand_icon = true
	touch_main_action.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	touch_main_action.button_down.connect(func(): game.touch_use(true))
	touch_main_action.button_up.connect(func(): game.touch_use(false))
	touch_main_action.focus_mode = Control.FOCUS_NONE
	touch_dock = GridContainer.new()
	touch_dock.columns = 3
	touch_dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	actions.add_child(touch_dock)
	touch_lamp = _touch_tool("lamp", "Linterna", game.toggle_lamp)
	touch_battery = _touch_tool("battery", "Poner pila", game.use_battery)
	touch_thread = _touch_tool("thread", "Marcar con hilo", _toggle_touch_thread)
	touch_journal = _touch_tool("journal", "Registro", game.open_journal)
	touch_pause = _touch_tool("pause", "Pausa", game.toggle_pause)


func _touch_tool(kind: String, title: String, action: Callable) -> Button:
	var button = _button(touch_dock, "", action)
	button.icon = HotelSignals.object_texture(kind)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 20)
	button.tooltip_text = title
	button.accessibility_name = title
	button.custom_minimum_size = Vector2(44, 44)
	button.focus_mode = Control.FOCUS_NONE
	return button


func _toggle_touch_thread() -> void:
	if game.has_method("toggle_trail_knot"):
		game.toggle_trail_knot()


# Monta el subtítulo y el salto de escena sin poner un modal sobre la criatura.
func _build_capture() -> void:
	capture_box = _frame(canvas, Color("#140b12ca"), Color("#934e59"), Vector2(12, 8))
	capture_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	capture_box.offset_top = -91
	capture_box.offset_bottom = -23
	var content = _row(capture_box, 13)
	capture_caption = _label(content, "", 20, INK, serif)
	capture_caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	capture_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	capture_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	capture_skip = _button(content, "Saltar", game.finish_capture)
	capture_skip.tooltip_text = "Saltar escena · Esc"
	capture_skip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	capture_box.hide()


# Pasa al efecto de pantalla la intensidad de la captura.
func set_capture_progress(progress: float) -> void:
	_vignette_style.set_shader_parameter("hurt", clampf(progress, 0.0, 1.0))


# Detiene los desplazamientos decorativos y los pulsos de las capas visuales.
func set_reduced_motion(enabled: bool) -> void:
	reduced_motion = enabled
	var motion = 0.0 if enabled else 1.0
	_vignette_style.set_shader_parameter("motion", motion)
	if _menu_style != null:
		_menu_style.set_shader_parameter("motion", motion)
	if _title_scene != null:
		_title_scene.set_shader_parameter("motion", motion)


# Sincroniza capas con el estado de la partida y conserva la oscuridad total cuando no hay luz.
func sync(screen_name: String, world_lit: bool, panic: float) -> void:
	var previous = screen
	screen = screen_name
	var in_world = screen in ["playing", "echo"]
	shade.visible = screen == "playing" and not world_lit
	hud.visible = in_world
	capture_box.visible = screen == "capture"
	touch_controls.visible = in_world and game.touch_enabled()
	overlay.visible = not in_world and screen != "capture"
	vignette.visible = (in_world or screen == "capture") and not shade.visible
	crosshair.visible = screen == "playing"
	if screen != "playing":
		_tangle_panel.hide()
	_vignette_style.set_shader_parameter("panic", panic)
	if screen != previous:
		set_capture_progress(0.0 if screen != "capture" else 0.18)
		var echo = screen == "echo"
		caption.add_theme_font_override("font", serif if echo else mono)
		caption.add_theme_font_size_override("font_size", 22 if echo else 15)
		caption.add_theme_color_override("font_color", Color.WHITE if contrast or echo else BLOOD)
		objective.add_theme_font_override("font", serif if echo else sans)
		objective.add_theme_font_size_override("font_size", 19 if echo else 14)
		top_board.hide()
		pin_board.hide()
		diagnostics.hide()
		_layout_hud()


# Controla el fundido al negro sin recrear su nodo.
func fade(opacity: float) -> void:
	veil.visible = opacity > 0.002
	veil.color.a = opacity


# Refuerza los contornos y los textos que se muestran sobre el escenario.
func set_high_contrast(enabled: bool) -> void:
	contrast = enabled
	for label in [objective, caption, status, trial_feedback]:
		var base = BLOOD if label == caption and screen != "echo" else INK
		label.add_theme_color_override("font_color", Color.WHITE if enabled else base)
		label.add_theme_constant_override("outline_size", 6 if enabled else 4 if label in [caption, status] else 0)
		label.add_theme_color_override("font_outline_color", Color.BLACK)
	top_board.add_theme_stylebox_override("panel", _style(Color("#140d16eb"), INK if enabled else Color("#714b55"), Vector2(8, 7)))
	equipment.high_contrast = enabled
	equipment.queue_redraw()
	_action_context.clear()
	_shown_objective = ""
	_shown_pin = ""
	_tangle_step = -1
	crosshair.high_contrast = enabled
	crosshair.queue_redraw()


# Mantiene los subtítulos y avisos transitorios independientemente de las señales gráficas.
func render_hud(_top: String, goal: String, _target: String, message: String, hint: String) -> void:
	if screen == "echo":
		_show_objective("echo", goal)
	status.text = message
	status.visible = not message.is_empty()
	caption.text = hint
	caption.visible = not hint.is_empty()


# Traduce la fase del recorrido a una señal breve. Los valores de progreso viven en Equipo.
func render_visual_hud(context: Dictionary) -> void:
	_target_kind = context.get("target_kind", "")
	_target_id = str(context.get("target_id", ""))
	var cues: bool = context.get("hints", true)
	var blackout: bool = context.get("blackout", false)
	var kind = "note"
	var prompt = "Busca la nota"
	match context.get("phase", ""):
		"key":
			kind = "key"
			prompt = "Busca la llave"
		"exit":
			kind = "exit"
			prompt = "Busca la salida"
		_:
			if context.get("has_clue", false):
				kind = "door"
				prompt = "Elige la puerta"
	if blackout:
		kind = "blackout"
		prompt = "Apagón"
	_show_objective(kind, prompt if cues or blackout else "")
	var pinned: String = context.get("pinned_door", "")
	pin_board.visible = not pinned.is_empty()
	if pin_board.visible and _shown_pin != pinned:
		_shown_pin = pinned
		pin_icon.texture = HotelSignals.door_texture(pinned)
		pin_icon.self_modulate = Color.WHITE if contrast else HotelSignals.door_color(pinned)
		pin_number.text = pinned.trim_prefix("room-")
		pin_board.accessibility_name = "Puerta marcada: " + pin_number.text
	diagnostics.text = context.get("diagnostics", "")
	diagnostics.visible = not diagnostics.text.is_empty()
	thread_count.text = "%d/3" % clampi(int(context.get("thread_count", 0)), 0, 3)
	thread_shortcut.visible = context.get("thread_enabled", false)
	if is_instance_valid(touch_thread):
		var thread_action: String = context.get("thread_action", "Marcar")
		touch_thread.visible = thread_shortcut.visible
		touch_thread.tooltip_text = thread_action + " · " + thread_count.text
		touch_thread.accessibility_name = touch_thread.tooltip_text


func _show_objective(kind: String, prompt: String) -> void:
	top_board.visible = not prompt.is_empty()
	if not top_board.visible or (_shown_objective == kind and objective.text == prompt):
		return
	_shown_objective = kind
	objective.text = prompt
	objective_icon.texture = HotelSignals.object_texture(kind)
	objective_icon.self_modulate = Color.WHITE if contrast else HotelSignals.object_color(kind)
	objective.add_theme_color_override("font_color", Color.WHITE if contrast else BLOOD if kind == "blackout" else INK)


# Representa las acciones permitidas y oculta los botones que no corresponden al modo actual.
func render_controls(context: Dictionary) -> void:
	var touch: bool = context.get("touch", game.touch_enabled())
	var mode: String = context.get("mode", "echo" if screen == "echo" else "")
	var echo = mode == "echo" or screen == "echo"
	var ritual = mode in ["knots", "roller", "seam"]
	var tangled = mode == "entangled"
	if _hud_tactile != (touch and not echo):
		_layout_hud()
	if tangled:
		_render_tangle(context, touch)
	else:
		_tangle_panel.hide()
	equipment.visible = not echo
	if not echo:
		equipment.update_items(context, touch)
	var items: Array = context.get("parts", [])
	var main_action: String = context.get("action", "")
	var main_key: String = context.get("key", "")
	if items.is_empty() and not main_action.is_empty():
		items = [{"key": main_key, "action": main_action, "hold": context.get("hold", false)}]
		var secondary: String = context.get("secondary_action", "")
		if not secondary.is_empty():
			items.append({"key": context.get("secondary_key", ""), "action": secondary})
	var mark = [_target_kind, _target_id] if not ritual and not echo else []
	if _action_context.size() != 4 or mode != _action_context[0] or touch != _action_context[1] or items != _action_context[2] or mark != _action_context[3]:
		_action_context = [mode, touch, items.duplicate(true), mark]
		_position_actions(mode)
		for child in action_flow.get_children():
			action_flow.remove_child(child)
			child.queue_free()
		if not touch:
			for index in items.size():
				var item: Dictionary = items[index]
				var verb: String = item.get("action", "")
				var hold: bool = item.get("hold", false)
				var badge: String = item.get("key", "")
				if index == 0 and not mark.is_empty() and not _target_kind.is_empty():
					_symbol(action_flow, _interaction_texture(), _interaction_color(), 19.0)
				_binding(action_flow, "Mantén " + badge if hold else badge, verb, index == 0)
		var next_engaged = not items.is_empty() and not ritual and not echo
		if crosshair.engaged != next_engaged:
			crosshair.engaged = next_engaged
			crosshair.queue_redraw()
	var progress: float = context.get("progress", -1.0)
	action_meter.visible = progress >= 0.0
	if action_meter.visible:
		action_meter.value = clampf(progress, 0.0, 1.0)
	action_anchor.visible = not touch and not tangled and not items.is_empty()
	shortcut_strip.visible = not touch and not echo and not ritual and not tangled
	touch_pad.visible = not echo and not ritual and not tangled
	touch_dock.visible = touch_pad.visible
	touch_main_action.visible = not ritual and not tangled and not items.is_empty()
	var touch_action = str(items[0].get("action", "")) if not items.is_empty() else ""
	touch_main_action.text = "Saltar" if echo else touch_action if not touch_action.is_empty() and touch_action.length() <= 20 else "Interactuar"
	touch_main_action.icon = null if echo or _target_kind.is_empty() else _interaction_texture()
	touch_battery.disabled = not context.get("recharge_available", false)
	trial_box.visible = ritual and trial_box.visible
	trial_actions.visible = touch and ritual


# Las puertas numeradas repiten el glifo cosido que se ve en el escenario.
func _interaction_texture() -> Texture2D:
	if _target_kind == "door" and not _target_id.is_empty():
		return HotelSignals.door_texture(_target_id)
	return HotelSignals.object_texture(_target_kind)


func _interaction_color() -> Color:
	if contrast:
		return Color.WHITE
	if _target_kind == "door" and not _target_id.is_empty():
		return HotelSignals.door_color(_target_id)
	return HotelSignals.object_color(_target_kind)


# Cada fase combina una palabra, una forma y un color. El color no decide por sí solo.
func render_trial(trial: Variant, feedback: String, beat: Dictionary) -> void:
	trial_box.visible = trial != null
	if trial == null:
		return
	var phase: String = beat.get("phase", "wait")
	var mark = str(beat.get("knot", ""))
	var verb = "Espera"
	match trial.id:
		"knots":
			trial_title.text = "Tapiz"
			verb = "Memoriza" if phase == "show" else "Repite el patrón"
		"roller":
			trial_title.text = "Rodillo"
			if phase == "pull" and trial.get("lastPulse", -2) == beat.get("token", -1):
				phase = "used"
			verb = {"pull": "Tira", "decoy": "Rebote · espera", "used": "Espera otro golpe"}.get(phase, "Espera el golpe")
		"seam":
			trial_title.text = "Costura"
			var grip = "Abriendo" if beat.get("gripping", false) else "Mantén el agarre"
			verb = {"calm": grip, "warning": "Suelta", "pulse": "Espera"}.get(phase, "Espera")
	trial_feedback.text = feedback if feedback.length() <= 24 else ""
	trial_pulse.text = verb
	trial_mark.text = mark
	trial_mark.visible = not mark.is_empty()
	var color = Color.WHITE if contrast else RitualVisual.cue_color(phase, int(mark))
	if color != _trial_signal_color:
		_trial_signal_color = color
		trial_mark.add_theme_color_override("font_color", color)
		trial_pulse.add_theme_color_override("font_color", color)
	if _trial_visual.accessibility_name != verb:
		_trial_visual.accessibility_name = verb
	_trial_visual.update_signal(trial, beat, phase, contrast, reduced_motion)
	if is_instance_valid(_trial_recall):
		_trial_recall.disabled = phase == "show"
		for button in _trial_inputs:
			button.disabled = phase == "show"
	_trial_keyboard.visible = not game.touch_enabled()
	trial_actions.visible = not _trial_keyboard.visible


# Reconstruye las acciones al cambiar de ritual y comparte las entradas con el teclado.
func trial_buttons(trial: Variant) -> void:
	var next_id = str(trial.id) if trial != null else ""
	if next_id == _last_trial_id:
		return
	_last_trial_id = next_id
	_trial_recall = null
	_trial_inputs.clear()
	for row in [trial_actions, _trial_keyboard]:
		for control in row.get_children():
			row.remove_child(control)
			control.queue_free()
	if trial == null:
		return
	if trial.id == "knots":
		for key in ["1", "2", "3"]:
			_trial_inputs.append(_trial_touch_button(key, game.trial_action.bind(key), true))
		_trial_recall = _trial_touch_button("Repetir", game.recall_trial)
		_binding(_trial_keyboard, "E", "Ver patrón")
	elif trial.id == "roller":
		_trial_touch_button("Tirar", game.trial_action.bind("pull"), true)
		_binding(_trial_keyboard, "E", "Tirar")
	else:
		var button = _trial_touch_button("Agarre", func(): pass, true)
		button.button_down.connect(game.touch_use.bind(true))
		button.button_up.connect(game.touch_use.bind(false))
		_binding(_trial_keyboard, "E", "Agarre")
	_trial_touch_button("Salir", game.leave_trial)
	_binding(_trial_keyboard, "C", "Salir")


func _trial_touch_button(label: String, action: Callable, primary: bool = false) -> Button:
	var button = _button(trial_actions, label, action, primary)
	button.add_theme_font_size_override("font_size", 14)
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if primary:
		button.add_theme_stylebox_override("normal", _style(Color("#462632"), Color("#a46b72"), Vector2(6, 6), 2))
		button.add_theme_stylebox_override("hover", _style(Color("#592d3b"), THREAD, Vector2(6, 6), 2))
		button.add_theme_stylebox_override("pressed", _style(Color("#713748"), BLOOD, Vector2(6, 6), 2))
	return button


# Aplica un color al fondo textil según el menú abierto.
func _background(main: bool) -> void:
	var backdrop = _rect(overlay, Color.WHITE)
	_menu_style = _shader(BACKDROP)
	_menu_style.set_shader_parameter("fabric", WALL if main or screen == "pause" else VELVET)
	_menu_style.set_shader_parameter("motion", 0.0 if reduced_motion else 1.0)
	var tone = Color("#721d33")
	match screen:
		"journal": tone = Color("#4c3327")
		"settings": tone = Color("#38293a")
		"ending": tone = Color("#8c2135")
		"won": tone = Color("#5e342e")
	_menu_style.set_shader_parameter("hue", Vector3(tone.r, tone.g, tone.b))
	backdrop.material = _menu_style


# Vuelve a crear la portada y enlaza ambas dificultades, ajustes, controles y extras.
func show_title() -> void:
	_clear_overlay()
	_controls_open = false
	var still = load(MENU_FRAME) as Texture2D
	if still != null:
		var art = _rect(overlay, Color.WHITE)
		_title_scene = _shader(TITLE_SCENE)
		_title_scene.set_shader_parameter("room", still)
		_title_scene.set_shader_parameter("motion", 0.0 if reduced_motion else 1.0)
		art.material = _title_scene
	else:
		_background(true)

	var margin = _surface(overlay)
	_title_content = _stack(margin, 6)
	_title_content.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	_title_content.alignment = BoxContainer.ALIGNMENT_CENTER

	var heading = _stack(_title_content, 2)
	_title_header = _label(heading, "Deversoria-Tristia", 66, INK, serif)
	_title_header.add_theme_constant_override("outline_size", 3)
	_title_header.add_theme_color_override("font_outline_color", Color("#10090f"))
	var subtitle = _label(heading, "El registro de los ausentes", 19, THREAD, serif)
	subtitle.add_theme_color_override("font_shadow_color", Color.BLACK)
	_gap(_title_content, 5)
	_rule(_title_content, Color("#915462"))
	_gap(_title_content, 2)
	_title_choice("Entrar al hotel", "Conserva tu progreso", game.start_run.bind("normal"), true)
	_title_choice("Modo difícil", "Reinicio al caer", game.start_run.bind("hard"))
	_gap(_title_content, 2)
	var secondary = _row(_title_content, 6)
	_title_action(secondary, "Controles", "controls", _show_controls)
	_title_action(secondary, "Ajustes", "settings", game.open_settings.bind("menu"))
	_title_action(secondary, "Extras", "extras", _show_extras)
	_layout_title()


# Añade un espacio vertical sin afectar el foco.
func _gap(parent: Node, height: float) -> void:
	var spacer = Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.custom_minimum_size.y = height
	parent.add_child(spacer)


# Crea una opción de partida de dos líneas y conserva la navegación de teclado.
func _title_choice(title: String, description: String, action: Callable, primary: bool = false) -> void:
	var choice_row = _row(_title_content, 10)
	var button = _button(choice_row, title, action)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y = 54 if primary else 52
	button.tooltip_text = description
	for tint in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(tint, Color.TRANSPARENT)
	button.add_theme_stylebox_override("normal", _style(Color("#572a39ef") if primary else Color("#261a25e3"), Color("#bc7a78") if primary else Color("#684751"), Vector2(0, 0), 3))
	button.add_theme_stylebox_override("hover", _style(Color("#633040"), Color("#f39e98"), Vector2.ZERO, 3))
	button.add_theme_stylebox_override("pressed", _style(Color("#754052"), Color("#ffbdb4"), Vector2.ZERO, 4))
	var inset = _surface(button)
	inset.offset_left = 11
	inset.offset_right = -12
	var contents = _row(inset, 10)
	_full(contents)
	_symbol(contents, HotelSignals.object_texture("door" if primary else "danger"), Color("#f0bba9") if primary else THREAD, 20.0)
	var details = _stack(contents, 0)
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	details.alignment = BoxContainer.ALIGNMENT_CENTER
	var name = _label(details, title, 18, INK)
	name.autowrap_mode = TextServer.AUTOWRAP_OFF
	var detail = _label(details, description, 12, Color("#e4cdca"))
	detail.autowrap_mode = TextServer.AUTOWRAP_OFF
	_symbol(contents, HotelSignals.object_texture("resume"), THREAD, 15.0)
	_focus_first(button)


# Construye los accesos secundarios de la portada con el mismo ancho.
func _title_action(parent: Node, title: String, icon: String, action: Callable) -> void:
	var button = _button(parent, title, action)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y = 39
	button.add_theme_font_size_override("font_size", 14)
	button.icon = HotelSignals.object_texture(icon)
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 14)
	button.add_theme_stylebox_override("normal", _style(Color("#1d1520e8"), Color("#694e58"), Vector2(7, 5)))


# Ajusta el texto y el encuadre según el tamaño de la ventana.
func _layout_title() -> void:
	if not is_instance_valid(_title_content) or not _title_content.is_inside_tree():
		return
	var width = maxf(300.0, canvas.size.x)
	var height = maxf(240.0, canvas.size.y)
	var left = clampf(width * 0.063, 17.0, 100.0)
	var column = minf(548.0, width - left * 2.0)
	_title_content.offset_left = left
	_title_content.offset_right = left + column
	_title_content.offset_top = -minf(276.0, height * 0.46)
	_title_content.offset_bottom = minf(276.0, height * 0.46)
	_title_header.add_theme_font_size_override("font_size", clampi(roundi(column / 8.8), 30, 48 if height < 450.0 else 67))
	if _title_scene != null:
		_title_scene.set_shader_parameter("aspect", width / height)


# Abre la referencia de teclado dentro del menú principal.
func _show_controls() -> void:
	var page = new_card("Controles")
	_controls_open = true
	var hints = scroll(page)
	for control in [
		["WASD / ↑↓←→", "Caminar", "controls"],
		["Ratón / Q R Z X", "Mirar", "interact"],
		["Mayús", "Correr", "resume"],
		["F", "Linterna", "lamp"],
		["B", "Poner pila", "battery"],
		["E", "Interactuar", "interact"],
		["1 · 2 · 3", "Puntadas", "trial"],
		["C", "Salir del ritual", "exit"],
		["T", "Marcar con hilo", "thread"],
		["J", "Álbum", "journal"],
		["Esc", "Pausa / saltar", "pause"],
	]:
		var strip = _frame(hints, Color("#21161e"), EDGE, Vector2(7, 4))
		var row = _row(strip, 6)
		_symbol(row, HotelSignals.object_texture(control[2]), HotelSignals.object_color(control[2]), 17.0)
		var line = _label(row, control[1], 14, INK)
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_keycap(row, control[0])
	menu_button(page, "Volver al menú", show_title)

# Extras muestra el identificador solicitado. El sitio se abre únicamente al pulsar su botón.
func _show_extras() -> void:
	var page = new_card("Extras", "Tech-Flow")
	_controls_open = true
	var pane = ScrollContainer.new()
	pane.name = "ContenidoExtras"
	pane.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pane.follow_focus = true
	page.add_child(pane)
	var contents = _stack(pane, 10)
	contents.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var wallet_card = _frame(contents, Color("#21161e"), Color("#715447"), Vector2(12, 10))
	var row = BoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12)
	wallet_card.add_child(row)
	var emblem = TextureRect.new()
	emblem.texture = load(TECH_FLOW_EMBLEM)
	emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	emblem.custom_minimum_size = Vector2(52, 52)
	emblem.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	emblem.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(emblem)
	var info = _stack(row, 4)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var heading = _label(info, "ID de Binance", 16, THREAD)
	heading.autowrap_mode = TextServer.AUTOWRAP_OFF
	var identifier = _label(info, BINANCE_ID, 28, INK, mono)
	identifier.name = "IdentificadorBinance"
	identifier.autowrap_mode = TextServer.AUTOWRAP_OFF
	var actions = BoxContainer.new()
	actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	actions.add_theme_constant_override("separation", 10)
	contents.add_child(actions)
	var result = _label(contents, "", 15, MUTED)
	result.hide()
	var copy_button = menu_button(actions, "Copiar ID", func():
		DisplayServer.clipboard_set(BINANCE_ID)
		result.text = "ID copiado al portapapeles." if DisplayServer.clipboard_get() == BINANCE_ID else "Puedes copiar el ID indicado arriba."
		result.show()
	)
	copy_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var web_button = menu_button(actions, "techflowofficial.vercel.app ↗", func():
		var opened = OS.shell_open(TECH_FLOW_URL)
		result.text = "Se solicitó abrir el navegador." if opened == OK else "No se pudo abrir el navegador. Usa la dirección del botón."
		result.show()
	)
	web_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_button(page, "Volver al menú", show_title)
	var resize = func():
		var short = canvas.size.y < 440.0
		var narrow = canvas.size.x < 390.0
		row.vertical = narrow and not short
		actions.vertical = canvas.size.x < 560.0 or not short
		emblem.custom_minimum_size = Vector2.ONE * (28.0 if narrow and short else 52.0)
		var number_size = 23 if narrow and short else 28
		if identifier.get_theme_font_size("font_size") != number_size:
			identifier.add_theme_font_size_override("font_size", number_size)
		var limit = maxf(54.0, canvas.size.y - 216.0)
		pane.custom_minimum_size.y = minf(contents.get_combined_minimum_size().y + 4.0, limit)
	# Desplaza el contenido, mientras el botón de regreso permanece visible fuera de la zona de scroll.
	contents.minimum_size_changed.connect(resize)
	canvas.resized.connect(resize)
	page.tree_exiting.connect(func():
		if canvas.resized.is_connected(resize):
			canvas.resized.disconnect(resize)
	, CONNECT_ONE_SHOT)
	resize.call()


# Vuelve a la portada cuando Esc se pulsa en Controles o Extras.
func close_controls() -> bool:
	if not _controls_open:
		return false
	show_title()
	return true


# Libera el menú anterior, cancela cualquier intro pendiente y borra sus referencias.
func _clear_overlay() -> void:
	if _studio_tween != null and _studio_tween.is_valid():
		_studio_tween.kill()
	_studio_tween = null
	_studio_callback = Callable()
	_studio_playing = false
	for node in overlay.get_children():
		overlay.remove_child(node)
		node.queue_free()
	_first_button = null
	_title_scene = null
	_title_content = null
	_title_header = null
	_menu_style = null


# Monta la tarjeta compartida por pausa, registro, ajustes, controles y desenlaces.
func new_card(title: String, subtitle: String = "") -> VBoxContainer:
	_clear_overlay()
	_controls_open = false
	_background(false)

	var center = CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(center)
	_full(center)
	var accent = Color("#944b59") if screen not in ["journal", "settings"] else Color("#78584f") if screen == "journal" else Color("#665062")
	var panel = _frame(center, Color("#160e17"), accent, Vector2(9, 9))
	var inset = _pad(panel, 25, 20)
	card = _stack(inset, 8)
	var header = _label(card, title, 37, INK, serif)
	header.add_theme_constant_override("line_spacing", -3)
	if not subtitle.is_empty():
		var detail = _label(card, subtitle, 15, THREAD, sans)
		detail.add_theme_constant_override("line_spacing", 2)
	var fit_width = func():
		var display_width = maxf(260.0, center.size.x)
		var small = display_width < 460.0 or center.size.y < 430.0
		var margin = 42.0 if display_width > 680.0 else 16.0
		panel.custom_minimum_size.x = minf(698.0, display_width - margin)
		for side in ["left", "right"]:
			inset.add_theme_constant_override("margin_" + side, 12 if small else 25)
		for side in ["top", "bottom"]:
			inset.add_theme_constant_override("margin_" + side, 9 if small else 17)
		header.add_theme_font_size_override("font_size", 29 if small else 37)
	center.resized.connect(fit_width)
	fit_width.call()
	_rule(card, accent.darkened(0.1))
	_stitches(panel, accent.lightened(0.13), 5.0)
	return card


# Añade un bloque de título y cuerpo al registro.
func article(parent: Node, title: String, text: String) -> void:
	var page = _frame(parent, Color("#21161e"), Color("#67463f"), Vector2(14, 11))
	page.add_theme_stylebox_override("panel", _style(Color("#21161e"), Color("#775047"), Vector2(14, 11), 3))
	var contents = _stack(page, 5)
	_label(contents, title, 22, THREAD, serif)
	var body = _label(contents, text, 17, INK)
	body.add_theme_constant_override("line_spacing", 3)


# Limita la altura para mantener visibles los botones de salida.
func scroll(parent: Node) -> VBoxContainer:
	var pane = ScrollContainer.new()
	pane.custom_minimum_size.y = 112.0
	pane.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pane.follow_focus = true
	parent.add_child(pane)
	var contents = _stack(pane, 6)
	contents.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fit_height = func():
		var small = canvas.size.y < 410.0
		var reserve_height = 182.0 if small else 250.0 if screen == "journal" else 211.0
		var limit = clampf(canvas.size.y - reserve_height, 104.0, 465.0)
		pane.custom_minimum_size.y = clampf(contents.get_combined_minimum_size().y + 4.0, 92.0, limit)
	contents.minimum_size_changed.connect(fit_height)
	canvas.resized.connect(fit_height)
	pane.tree_exiting.connect(func(): canvas.resized.disconnect(fit_height))
	fit_height.call()
	return contents


# Enlaza un valor numérico de ajustes con su acción.
func slider(parent: Node, label: String, value: float, minimum: float, maximum: float, action: Callable) -> void:
	var line = _row(_frame(parent, Color("#21161e"), Color("#59404a"), Vector2(12, 7)), 11)
	var title = _label(line, label, 17, INK)
	title.custom_minimum_size.x = 132
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var bar = HSlider.new()
	bar.min_value = minimum
	bar.max_value = maximum
	bar.step = 1
	bar.value = value
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(bar)
	var reading = _label(line, "%d" % roundi(value), 16, THREAD, mono)
	reading.custom_minimum_size.x = 35
	reading.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	reading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.value_changed.connect(func(next): reading.text = "%d" % roundi(next))
	bar.value_changed.connect(action)


# Establece el valor inicial del ajuste antes de conectar su señal.
func toggle(parent: Node, title: String, value: bool, action: Callable) -> void:
	var button = CheckButton.new()
	button.text = title
	button.button_pressed = value
	button.custom_minimum_size.y = 42
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	parent.add_child(button)
	button.toggled.connect(action)


# Construye una selección de opciones y conecta los cambios posteriores.
func select(parent: Node, title: String, items: Array, value: int, action: Callable) -> void:
	var line = _row(_frame(parent, Color("#21161e"), Color("#59404a"), Vector2(12, 7)), 11)
	var label = _label(line, title, 17, INK)
	label.custom_minimum_size.x = 132
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var options = OptionButton.new()
	options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for item in items:
		options.add_item(item)
	options.select(clampi(value, 0, items.size() - 1))
	options.item_selected.connect(action)
	line.add_child(options)


# Añade una elección con una descripción de lo que ocurrirá al seleccionarla.
func choice(parent: Node, title: String, description: String, action: Callable, primary: bool = false) -> Button:
	var item = _frame(parent, Color("#24141e") if primary else Color("#1e141d"), Color("#79464e") if primary else EDGE, Vector2(11, 9))
	var body = _stack(item, 5)
	var button = _button(body, title, action, primary)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_label(body, description, 16, MUTED)
	_focus_first(button)
	return button


# Activa el estilo principal para la primera opción relevante del modal.
func menu_button(parent: Node, title: String, action: Callable) -> Button:
	var primary = _first_button == null and screen in ["menu", "pause", "ending", "won"]
	var button = _button(parent, title, action, primary)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var icon_kind: String = {"Continuar": "resume", "Ajustes": "settings", "Volver al menú": "exit"}.get(title, "")
	if not icon_kind.is_empty():
		button.icon = HotelSignals.object_texture(icon_kind)
		button.add_theme_constant_override("icon_max_width", 18)
		button.expand_icon = true
	_focus_first(button)
	return button


# Solicita el foco cuando el control ya está dentro del árbol de nodos.
func _focus_first(button: Button) -> void:
	if _first_button != null:
		return
	_first_button = button
	_apply_initial_focus.call_deferred(button)


# Valida que el panel siga visible antes de entregar el foco solicitado.
func _apply_initial_focus(button: Button) -> void:
	if is_instance_valid(button) and button == _first_button and button.is_inside_tree() and button.is_visible_in_tree():
		button.grab_focus()


# Adapta el texto al contexto del menú y distingue las referencias de control.
func paragraph(parent: Node, text: String) -> void:
	var controls = text.begins_with("WASD") or text.begins_with("F luz")
	var label = _label(parent, text, 14 if controls else 18 if screen in ["menu", "won"] else 17, THREAD if controls else MUTED, mono if controls else sans)
	label.add_theme_constant_override("line_spacing", 3)
