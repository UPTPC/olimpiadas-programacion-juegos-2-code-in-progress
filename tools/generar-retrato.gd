extends SceneTree
## Dibuja el retrato cosido del hotel a partir de pigmentos, trama y puntadas.
## Ejecutar desde la raíz: godot --headless --path . --script res://tools/generar-retrato.gd

const SIZE := Vector2i(320, 256)
const TARGET := "res://assets/textures/portrait.png"
const BACKGROUND := Color("#403442")
const COAT := Color("#302e39")
const LINEN := Color("#b29169")
const DARK_STITCH := Color("#35252b")
const SEAM := Color("#c29c74")


func _initialize() -> void:
	var portrait := Image.create_empty(SIZE.x, SIZE.y, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 89071
	for y in SIZE.y:
		for x in SIZE.x:
			var at := Vector2(x, y)
			var vignette := 1.0 - 0.44 * clampf(at.distance_to(Vector2(161, 117)) / 200.0, 0.0, 1.0)
			var jacket := _oval(at, Vector2(164, 248), Vector2(93, 92))
			var fabric := BACKGROUND.lerp(COAT, jacket)
			var neck := _oval(at, Vector2(162, 144), Vector2(18, 29))
			var head := _oval(at, Vector2(157, 100), Vector2(40, 61))
			fabric = fabric.lerp(LINEN.darkened(0.18), neck)
			fabric = fabric.lerp(LINEN, head)
			portrait.set_pixel(x, y, _weave(fabric * vignette, x, y, rng))

	# El rostro se deshace hacia un lado. Los pequeños remates conservan el contorno.
	for row in range(9):
		for stitch in range(4 + row % 3):
			var start := Vector2(129 + stitch * 7 + row * 2, 75 + row * 6)
			start += Vector2(rng.randf_range(-3, 3), rng.randf_range(-3, 3))
			var thread := Vector2(rng.randf_range(-1.5, 2.8), rng.randf_range(4.0, 9.0))
			_sew(portrait, start, start + thread, DARK_STITCH, rng.randf_range(0.75, 1.55))

	for index in range(24):
		var progress := float(index) / 23.0
		var base := Vector2(80.0 + 156.0 * progress, 171.0 + 52.0 * pow(absf(2.0 * progress - 1.0), 1.72))
		var lean := Vector2(6.0, lerpf(-4.0, 6.0, progress))
		_sew(portrait, base, base + lean, SEAM, 0.7)

	var result := portrait.save_png(TARGET)
	if result != OK:
		push_error("No se pudo guardar el retrato: %s" % error_string(result))
	quit(int(result != OK))


func _oval(at: Vector2, center: Vector2, radius: Vector2) -> float:
	return 1.0 - smoothstep(0.97, 1.015, ((at - center) / radius).length())


func _weave(base: Color, x: int, y: int, rng: RandomNumberGenerator) -> Color:
	var warp := 0.106 if x % 5 == 0 else -0.031 if x % 5 == 1 else 0.0
	var weft := 0.10 if y % 6 == 0 else -0.025 if y % 6 == 1 else 0.0
	var fiber := warp + weft + rng.randf_range(-0.037, 0.037)
	return Color(base.r + fiber, base.g + fiber, base.b + fiber)


func _sew(image: Image, from: Vector2, to: Vector2, color: Color, width: float) -> void:
	var margin := 3
	for y in range(floori(minf(from.y, to.y)) - margin, ceili(maxf(from.y, to.y)) + margin + 1):
		for x in range(floori(minf(from.x, to.x)) - margin, ceili(maxf(from.x, to.x)) + margin + 1):
			var at := Vector2(x, y)
			var distance := at.distance_to(Geometry2D.get_closest_point_to_segment(at, from, to))
			var blend := 1.0 - smoothstep(width * 0.42, width + 0.65, distance)
			image.set_pixel(x, y, image.get_pixel(x, y).lerp(color, blend * 0.87))
