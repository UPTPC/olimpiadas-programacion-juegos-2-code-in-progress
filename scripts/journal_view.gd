extends RefCounted
## Compone el álbum del hotel con secuencias dibujadas, recuerdos reproducibles y fichas de decisión.

const Signals = preload("res://scripts/hotel_signals.gd")
const INK = Color("#f7e9d7")
const THREAD_COLOR = Color("#d2ac8f")
const EDGE = Color("#764b55")
const PAPER = Color("#271822")

## El patrón conserva su explicación como nombre accesible y dibuja cuatro fichas conectadas.
class ClueStrip extends Control:
	var numbers: Array
	var jumps: Array
	var pin = ""

	func _draw() -> void:
		if numbers.size() != 4 or jumps.size() != 3:
			return
		var span = size.x / 4.0
		var font = get_theme_default_font()
		var token_size = clampf(span - 25.0, 39.0, 86.0)
		var line_y = 39.0
		for index in range(3):
			var a = Vector2(span * (index + 0.5) + token_size * 0.5 + 2.0, line_y)
			var b = Vector2(span * (index + 1.5) - token_size * 0.5 - 2.0, line_y)
			draw_dashed_line(a, b, Color("#d6a791"), 1.5, 3.0, true, true)
			var direction = Vector2(-4.0, 3.0)
			draw_line(b, b + direction, Color("#d6a791"), 1.5, true)
			draw_line(b, b + Vector2(direction.x, -direction.y), Color("#d6a791"), 1.5, true)
			_center(Vector2((a.x + b.x) * 0.5, 13), str(jumps[index]), font, 13, Color("#edbea2"))
		for index in range(4):
			var value = pin if index == 3 and not pin.is_empty() else str(numbers[index])
			var x = span * (index + 0.5)
			var rect = Rect2(Vector2(x - token_size * 0.5, line_y - 14.0), Vector2(token_size, 28))
			var accent = Color("#de9182") if index == 3 else Color("#99727a")
			draw_rect(rect, Color("#472936") if index == 3 else Color("#2b1c27"))
			draw_rect(rect, accent, false, 1.0)
			if value.is_empty():
				draw_dashed_line(Vector2(x - 9, line_y + 4), Vector2(x + 9, line_y + 4), accent, 1.0, 3.0)
			else:
				_center(Vector2(x, line_y), value, font, 19, Color("#fff0df"))

	func _center(at: Vector2, token: String, font: Font, font_size: int, tint: Color) -> void:
		var x = at.x - font.get_string_size(token, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x * 0.5
		var y = at.y + (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
		draw_string(font, Vector2(x, y), token, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, tint)

## Muestra la secuencia encontrada y permite colocar una ficha como hipótesis.
static func show_clue(parent: VBoxContainer, clue: Dictionary, doors: Array, selected: String, jump_hint: int, on_pin: Callable) -> void:
	var panel = _patch(parent)
	var header = _row(panel)
	_icon(header, Signals.object_texture("note"), Signals.object_color("note"))
	_label(header, str(clue.get("title", "Secuencia")), 18)
	var strip = ClueStrip.new()
	strip.name = "SecuenciaCosida"
	strip.custom_minimum_size.y = 61
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.numbers = clue.get("strip", [])
	strip.jumps = clue.get("jumps", [])
	strip.pin = _number(selected)
	strip.accessibility_name = str(clue.get("body", "Secuencia de puertas"))
	panel.add_child(strip)
	if jump_hint > 0:
		_label(panel, "Pista  ·  +%d en total" % jump_hint, 14, THREAD_COLOR)
	if doors.is_empty():
		return
	_label(panel, "Marcar una puerta", 13, THREAD_COLOR)
	var choices = _row(panel)
	var group = ButtonGroup.new()
	group.allow_unpress = true
	for door: Dictionary in doors:
		var id: String = door.id
		var number = str(door.number)
		var choice = _button(choices, number, Signals.door_texture(id), BoundaryStyle.CHIP)
		choice.name = "Puerta%s" % number
		choice.accessibility_name = "Marcar puerta " + number
		var tint = Signals.door_color(id)
		for state in ["normal", "pressed", "hover", "hover_pressed", "focus"]:
			choice.add_theme_color_override("icon_%s_color" % state, tint)
		choice.toggle_mode = true
		choice.button_group = group
		choice.set_pressed_no_signal(id == selected)
		choice.pressed.connect(_select_door.bind(choice, id, strip, on_pin))

static func _number(door: String) -> String:
	return door.trim_prefix("room-")

static func _select_door(choice: Button, id: String, strip: ClueStrip, on_pin: Callable) -> void:
	var selection = id if choice.button_pressed else ""
	strip.pin = _number(selection)
	strip.queue_redraw()
	on_pin.call(selection)

## Muestra los carretes como mosaicos. Los nombres funcionan como subtítulo de cada icono.
static func show_echoes(parent: VBoxContainer, echoes: Dictionary, titles: Array, on_replay: Callable) -> void:
	var panel = _patch(parent)
	var header = _row(panel)
	_icon(header, Signals.object_texture("echo"), Signals.object_color("echo"))
	_label(header, "Recuerdos", 18)
	var grid = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	panel.add_child(grid)
	for chapter in mini(3, titles.size()):
		var available = echoes.has(chapter)
		var tile = _button(grid, titles[chapter].title if available else "%02d" % (chapter + 1), Signals.object_texture("echo"), BoundaryStyle.TILE)
		tile.accessibility_name = "Revivir " + titles[chapter].title if available else "Recuerdo %d por encontrar" % (chapter + 1)
		tile.disabled = not available
		if available:
			tile.pressed.connect(on_replay.bind(chapter))

## Cambia el archivo por tres sellos y conserva las dos rutas de investigación.
static func show_archive(parent: VBoxContainer, archive: Dictionary, on_choice: Callable, on_replay: Callable, on_record: Callable) -> void:
	if archive.entries.is_empty():
		return
	var panel = _patch(parent)
	var header = _row(panel)
	_icon(header, Signals.object_texture("archive"), Signals.object_color("archive"))
	_label(header, "Archivo   %d/3" % archive.entries.size(), 18)
	var seals = _row(panel)
	for index in 3:
		var slot = archive.entries.filter(func(entry): return entry.slot == index)
		var mark = _button(seals, "%02d" % (index + 1), Signals.object_texture("note"), BoundaryStyle.CHIP)
		mark.disabled = slot.is_empty()
		mark.accessibility_name = "Hallazgo %d" % (index + 1) if slot.is_empty() else str(slot[0].title)
		if not mark.disabled:
			mark.pressed.connect(on_record.bind(index))
	if archive.branch == null:
		choice(panel, "Testimonios", "echo", on_choice.bind("investigate"), "Desbloquea una pista al reunir dos hallazgos.")
		choice(panel, "Circuito auxiliar", "battery", on_choice.bind("restore"), "Recupera carga al reunir dos hallazgos.")
	else:
		var investigating: bool = archive.branch == "investigate"
		var title = "Testimonios" if investigating else "Circuito auxiliar"
		var consequence = "Pistas desbloqueadas" if investigating else "Reserva +30"
		if archive.completed:
			_label(panel, consequence, 14, THREAD_COLOR)
		choice(panel, title, "echo", on_replay, "Volver a ver")

## Crea una ficha de decisión con una acción de lectura corta y su descripción accesible.
static func choice(parent: Container, title: String, glyph: String, action: Callable, description: String = "") -> Button:
	var button = _button(parent, title, Signals.object_texture(glyph), BoundaryStyle.ACTION)
	button.accessibility_name = title
	button.accessibility_description = description
	button.tooltip_text = description
	button.pressed.connect(action)
	return button

enum BoundaryStyle { CHIP, TILE, ACTION }

static func _button(parent: Container, title: String, icon: Texture2D, kind: BoundaryStyle) -> Button:
	var button = Button.new()
	button.text = title
	button.icon = icon
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 20 if kind == BoundaryStyle.TILE else 17)
	button.add_theme_font_size_override("font_size", 13 if kind == BoundaryStyle.TILE else 16)
	button.custom_minimum_size.y = 63 if kind == BoundaryStyle.TILE else 42
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if kind == BoundaryStyle.TILE:
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	elif kind == BoundaryStyle.ACTION:
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	else:
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	for style_name in ["normal", "disabled", "hover", "pressed", "hover_pressed", "focus"]:
		var frame = StyleBoxFlat.new()
		frame.bg_color = {
			"hover": Color("#452b37"), "pressed": Color("#633445"), "hover_pressed": Color("#663849"),
			"disabled": Color("#211923"), "focus": Color.TRANSPARENT,
		}.get(style_name, Color("#321e2a"))
		frame.border_color = THREAD_COLOR if style_name == "focus" else EDGE
		frame.set_border_width_all(1)
		frame.set_content_margin_all(5)
		button.add_theme_stylebox_override(style_name, frame)
	parent.add_child(button)
	return button

static func _patch(parent: VBoxContainer) -> VBoxContainer:
	var card = PanelContainer.new()
	var border = StyleBoxFlat.new()
	border.bg_color = PAPER
	border.border_color = EDGE
	border.set_border_width_all(1)
	border.border_width_left = 3
	border.set_content_margin_all(8)
	card.add_theme_stylebox_override("panel", border)
	parent.add_child(card)
	var content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 6)
	card.add_child(content)
	return content

static func _row(parent: Container) -> HBoxContainer:
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	return row

static func _icon(parent: Control, texture: Texture2D, tint: Color) -> TextureRect:
	var icon = TextureRect.new()
	icon.texture = texture
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(21, 21)
	icon.self_modulate = tint
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(icon)
	return icon

static func _label(parent: Control, text: String, label_size: int, tint: Color = INK) -> Label:
	var label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", label_size)
	label.add_theme_color_override("font_color", tint)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label
