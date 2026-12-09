extends Control

const Rules = preload("res://scripts/rules.gd")

const CLOTH = Color("#271a23")
const INK = Color("#f5e9dd")
const STITCH = Color("#78515d")
const READY = Color("#efd29a")
const DANGER = Color("#efa0a8")
const WAIT = Color("#c0a0aa")

var typeface: Font
var _kind = ""
var _phase = ""
var _step = -1
var _key = 0
var _done = 0.0
var _total = 1.0
var _phase_progress = 0.0
var _gripping = false
var _contrast = false
var _reduced = false


## Comparte el reloj del ritual y actualiza el dibujo solo cuando cambia un dato visible.
func update_signal(trial: Dictionary, signal_data: Dictionary, phase: String, contrast: bool, reduced: bool) -> void:
	var done = float(trial.progress)
	var total = float(trial.total)
	var pulse = snappedf(float(signal_data.get("phase_progress", 0.0)), 0.01)
	var key = int(str(signal_data.get("knot", "")))
	var step = int(signal_data.get("token", -1)) if trial.id == "knots" and phase == "show" else -1
	var gripping = bool(signal_data.get("gripping", false))
	if _kind == trial.id and _phase == phase and _step == step and _key == key and _done == done and _total == total \
			and _phase_progress == pulse and _gripping == gripping and _contrast == contrast and _reduced == reduced:
		return
	_kind = trial.id
	_phase = phase
	_step = step
	_key = key
	_done = done
	_total = total
	_phase_progress = pulse
	_gripping = gripping
	_contrast = contrast
	_reduced = reduced
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(typeface):
		return
	var edge = Color("#e5d9ce") if _contrast else STITCH
	var ink = Color.WHITE if _contrast else INK
	var accent = Color.WHITE if _contrast else cue_color(_phase, _key)
	var rect = Rect2(Vector2.ONE * 0.5, size - Vector2.ONE)
	draw_rect(rect, Color("#120d14") if _contrast else CLOTH)
	draw_rect(rect, edge, false)
	# Puntadas cortas en el borde del retal.
	for x in range(6, int(size.x) - 5, 9):
		draw_line(Vector2(x, 4), Vector2(x + 3, 4), edge.darkened(0.12))
		draw_line(Vector2(x, size.y - 4), Vector2(x + 3, size.y - 4), edge.darkened(0.12))
	match _kind:
		"knots": _draw_knots(ink, accent, edge)
		"roller": _draw_roller(ink, accent, edge)
		"seam": _draw_seam(ink, accent, edge)


static func cue_color(phase: String, key: int = 0) -> Color:
	if phase in ["decoy", "warning", "pulse"]:
		return DANGER
	if phase in ["pull", "enter", "calm", "used"] or key > 0:
		return READY
	return WAIT


## Ilumina uno de los tres nudos y cose un marcador por cada paso reconocido.
func _draw_knots(ink: Color, accent: Color, edge: Color) -> void:
	var center = size.x * 0.5
	var slot_width = minf(60.0, (size.x - 32.0) / 4.0)
	for number in range(1, 4):
		var active = _phase == "show" and _key == number
		var x = center + (number - 2) * (slot_width + 8.0)
		var box = Rect2(x - slot_width * 0.5, 11.0, slot_width, 31.0)
		var fill = Color("#332530") if active and _contrast else Color("#523a38") if active else Color("#160e17")
		draw_rect(box, fill)
		draw_rect(box, accent if active else edge, false, 2.0 if active else 1.0)
		var knot = Vector2(x - 8.0, 26.0)
		_draw_knot(knot, number, accent if active else edge.lightened(0.28))
		draw_string(typeface, Vector2(x + 3.0, 31.5), str(number), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, ink)
	_draw_progress_pins(maxi(1, int(_total)), int(_done), _step if _phase == "show" else int(_done), edge, accent)


func _draw_knot(at: Vector2, number: int, color: Color) -> void:
	match number:
		1: _diamond(at, 5.0, color, false)
		2: draw_arc(at, 4.7, 0, TAU, 16, color, 1.4, true)
		3:
			var triangle = PackedVector2Array([at + Vector2(0, -5), at + Vector2(5, 4), at + Vector2(-5, 4), at + Vector2(0, -5)])
			draw_polyline(triangle, color, 1.4, true)


## Dibuja formas diferentes para un golpe, un rebote y un tirón ya aprovechado.
func _draw_roller(ink: Color, accent: Color, edge: Color) -> void:
	var target = Vector2(size.x * 0.5, 27.0)
	var thumb = minf(size.x * 0.22, 77.0)
	draw_line(target - Vector2(thumb, 0), target + Vector2(thumb, 0), edge, 1.5, true)
	draw_circle(target, 14.0, Color("#160e17"), true, -1.0, true)
	if _phase == "pull":
		draw_circle(target, 12.0, accent, true, -1.0, true)
		draw_line(target - Vector2(0, 5), target + Vector2(0, 5), Color("#2b1c24"), 2.0, true)
		draw_arc(target, 17.3, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - _phase_progress), 36, accent, 1.8, true)
		for side in [-1.0, 1.0]:
			draw_line(target + Vector2(side * 25.0, -7), target + Vector2(side * 25.0, 7), accent, 2.0, true)
	elif _phase == "decoy":
		_diamond(target, 13.0, accent, false)
		draw_line(target - Vector2(4, 4), target + Vector2(4, 4), accent, 1.8, true)
		draw_line(target - Vector2(-4, 4), target + Vector2(-4, 4), accent, 1.8, true)
	elif _phase == "used":
		draw_arc(target, 12.0, 0, TAU, 24, accent, 1.8, true)
		_tick(target, ink)
	else:
		draw_arc(target, 11.0, 0, TAU, 24, edge, 1.4, true)
		draw_line(target - Vector2(4, 0), target + Vector2(4, 0), edge, 1.3, true)
	_draw_progress_pins(maxi(1, int(_total)), int(_done), int(_done), edge, accent)


## La abertura se tensa durante la advertencia. Los remates fijan los tramos recuperados.
func _draw_seam(ink: Color, accent: Color, edge: Color) -> void:
	var center = Vector2(size.x * 0.5, 28.0)
	var width = minf(size.x * 0.33, 104.0)
	var pulse = _phase_progress if not _reduced else 0.45
	var opening = 10.0 if _phase == "calm" else lerpf(9.5, 3.6, pulse) if _phase == "warning" else 2.0
	if _phase == "calm" and _gripping:
		opening += 3.0 + 4.0 * clampf(_done / _total, 0.0, 1.0)
	var upper = PackedVector2Array()
	var lower = PackedVector2Array()
	for index in range(13):
		var unit = float(index) / 12.0
		var x = lerpf(-width, width, unit)
		var gap = sin(unit * PI) * opening
		var bend = sin(index * 2.65) * 1.7
		upper.append(center + Vector2(x, -gap + bend))
		lower.append(center + Vector2(x, gap + bend))
	var cut = upper.duplicate()
	for index in range(lower.size() - 2, 0, -1):
		cut.append(lower[index])
	draw_colored_polygon(cut, Color("#0d080d"))
	draw_polyline(upper, accent, 1.8, true)
	draw_polyline(lower, accent, 1.8, true)
	for index in [2, 5, 8, 11]:
		var point = upper[index]
		draw_line(point - Vector2(4, 4), point, edge.lightened(0.33), 1.3, true)
		point = lower[index]
		draw_line(point, point + Vector2(4, 4), edge.lightened(0.33), 1.3, true)
	if _gripping and _phase == "calm":
		for side in [-1.0, 1.0]:
			var at = center + Vector2(side * (width + 8.0), 0)
			draw_polyline(PackedVector2Array([at + Vector2(-side * 4.5, -4), at, at + Vector2(-side * 4.5, 4)]), ink, 1.5, true)
	var meter = Rect2(center.x - width, size.y - 15.0, width * 2.0, 4.0)
	draw_rect(meter, edge.darkened(0.4))
	if _done > 0:
		draw_rect(Rect2(meter.position, Vector2(meter.size.x * clampf(_done / _total, 0.0, 1.0), 4.0)), accent)
	for index in range(1, ceili(_total / Rules.SEAM_CHECKPOINT)):
		var checkpoint = Rules.SEAM_CHECKPOINT * index
		var point = meter.position + Vector2(meter.size.x * checkpoint / _total, 2.0)
		_diamond(point, 3.8, ink if _done >= checkpoint else edge.lightened(0.35), _done >= checkpoint)


func _draw_progress_pins(count: int, done: int, next: int, edge: Color, accent: Color) -> void:
	var y = size.y - 13.0
	var start = size.x * 0.5 - (count - 1) * 9.0
	draw_line(Vector2(start, y), Vector2(start + (count - 1) * 18.0, y), edge, 1.0, true)
	for index in count:
		var point = Vector2(start + index * 18.0, y)
		var filled = index < done
		_diamond(point, 4.2 if filled or index == next else 3.1, accent if filled or index == next else edge, filled or index == next and _key > 0)


func _diamond(at: Vector2, radius: float, color: Color, filled: bool) -> void:
	var points = PackedVector2Array([at + Vector2(0, -radius), at + Vector2(radius, 0),
		at + Vector2(0, radius), at + Vector2(-radius, 0)])
	if filled:
		draw_colored_polygon(points, color)
	else:
		points.append(points[0])
		draw_polyline(points, color, 1.35, true)


func _tick(at: Vector2, color: Color) -> void:
	draw_polyline(PackedVector2Array([at + Vector2(-5, 0), at + Vector2(-1, 4), at + Vector2(5, -3)]), color, 1.8, true)
