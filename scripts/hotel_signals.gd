@tool
extends RefCounted
## Biblioteca de pictogramas compartida por el hotel, el HUD y sus registros.
## Genera texturas blancas de trazo nítido. Cada consumidor aplica su propio tinte.

const SIZE = 80
const WING_COLORS = [Color("#dbac74"), Color("#d899ad"), Color("#97b9ac"), Color("#bdd29c")]
const DOOR_COLORS = [Color("#d4a77f"), Color("#db9eae"), Color("#b9cdaa"), Color("#9fbbd4"), Color("#e1c389"), Color("#c3abc8")]
const WINGS = [
	[[[13, 62], [13, 40], [21, 24], [40, 15], [59, 24], [67, 40], [67, 62], [13, 62]], [[28, 61], [28, 41], [40, 29], [52, 41], [52, 61]]],
	[[[13, 15], [66, 64]], [[66, 15], [13, 64]], [[12, 27], [25, 15]], [[54, 16], [66, 27]], [[53, 64], [67, 52]], [[13, 52], [26, 64]]],
	[[[12, 27], [24, 21], [35, 27], [46, 34], [57, 32], [68, 24]], [[12, 43], [24, 37], [35, 43], [46, 50], [57, 48], [68, 40]], [[12, 59], [24, 53], [35, 59], [46, 66], [57, 64], [68, 56]]],
	[[[14, 62], [28, 25], [40, 15], [53, 25], [67, 62]], [[23, 56], [40, 40], [57, 56]], [[40, 40], [40, 67]]],
]
const DOORS = [
	[[[37, 14], [52, 21], [59, 38], [51, 54], [36, 60], [20, 51], [14, 36], [21, 21], [37, 14]]],
	[[[16, 55], [36, 15], [57, 55], [16, 55]]],
	[[[17, 17], [55, 17], [55, 55], [17, 55], [17, 17]]],
	[[[36, 12], [60, 35], [36, 60], [13, 35], [36, 12]]],
	[[[17, 18], [54, 54]], [[54, 18], [17, 54]]],
	[[[14, 36], [58, 36]], [[36, 14], [36, 58]]],
	[[[15, 16], [15, 45], [23, 55], [36, 59], [49, 55], [57, 45], [57, 16]]],
	[[[16, 52], [36, 18], [56, 52]], [[24, 46], [48, 46]]],
	[[[15, 35], [22, 22], [36, 18], [51, 24], [57, 37], [51, 49], [38, 55], [22, 49], [15, 35]], [[31, 36], [41, 36]]],
	[[[17, 29], [36, 13], [55, 29], [49, 53], [24, 53], [17, 29]]],
]
const SYMBOLS = {
	"battery": [[[9, 24], [64, 24], [64, 56], [9, 56], [9, 24]], [[66, 34], [73, 34], [73, 46], [66, 46]], [[37, 31], [28, 41], [42, 41], [35, 50]]],
	"echo": [[[15, 36], [18, 25], [29, 21], [39, 26], [43, 36], [39, 47], [29, 51], [18, 47], [15, 36]], [[48, 36], [51, 26], [61, 22], [70, 27], [73, 36], [70, 46], [61, 50], [51, 45], [48, 36]], [[17, 63], [29, 52], [42, 61], [57, 51], [70, 62]]],
	"note": [[[19, 14], [51, 14], [64, 27], [64, 66], [19, 66], [19, 14]], [[51, 14], [51, 28], [64, 28]], [[28, 39], [53, 39]], [[28, 51], [53, 51]]],
	"trial": [[[12, 56], [16, 48], [25, 47], [49, 23], [53, 16], [62, 13], [67, 19], [62, 28], [54, 30], [31, 54], [30, 64], [22, 69], [13, 65], [12, 56]], [[25, 18], [32, 25]], [[47, 48], [60, 61]], [[14, 34], [22, 40]]],
	"archive": [[[13, 64], [13, 25], [40, 25], [46, 31], [66, 31], [66, 64], [13, 64]], [[14, 19], [14, 13], [38, 13], [44, 19], [64, 19]], [[24, 43], [55, 43]], [[24, 53], [45, 53]]],
	"exit": [[[16, 16], [50, 16], [50, 27]], [[50, 53], [50, 65], [16, 65], [16, 16]], [[29, 40], [68, 40]], [[55, 28], [68, 40], [55, 52]]],
	"thread": [[[60, 22], [47, 14], [33, 18], [28, 31], [31, 44], [43, 49], [55, 43], [57, 33], [49, 27], [39, 31], [38, 39], [47, 44], [63, 41], [68, 48], [65, 58], [56, 65], [28, 63], [18, 59], [12, 62]]],
	"key": [[[16, 31], [20, 21], [31, 17], [42, 22], [45, 33], [41, 43], [30, 47], [19, 42], [16, 31]], [[41, 42], [64, 65], [71, 58]], [[55, 56], [62, 49]]],
	"lamp": [[[14, 29], [27, 29], [37, 21], [57, 21], [57, 59], [37, 59], [27, 51], [14, 51], [14, 29]], [[61, 30], [71, 23]], [[63, 40], [75, 40]], [[61, 51], [71, 57]]],
	"blackout": [[[15, 12], [66, 67]], [[63, 31], [72, 24]], [[65, 41], [74, 41]], [[46, 22], [56, 22], [56, 42]], [[13, 29], [13, 52], [26, 52], [37, 61], [52, 61]]],
	"journal": [[[12, 19], [33, 19], [40, 24], [47, 19], [68, 19], [68, 61], [48, 61], [40, 65], [32, 61], [12, 61], [12, 19]], [[40, 25], [40, 64]], [[19, 33], [33, 33]], [[19, 43], [33, 43]], [[47, 33], [61, 33]]],
	"interact": [[[39, 13], [65, 39], [39, 66], [13, 39], [39, 13]], [[39, 32], [39, 47]], [[31, 39], [47, 39]]],
	"pause": [[[28, 20], [28, 60]], [[51, 20], [51, 60]]],
	"settings": [[[14, 24], [66, 24]], [[14, 40], [66, 40]], [[14, 56], [66, 56]], [[31, 16], [31, 32]], [[51, 32], [51, 48]], [[24, 48], [24, 64]]],
	"controls": [[[23, 26], [56, 26], [63, 32], [71, 53], [65, 60], [58, 58], [49, 49], [31, 49], [22, 58], [15, 60], [9, 53], [17, 32], [23, 26]], [[22, 37], [34, 37]], [[28, 31], [28, 43]], [[53, 35], [55, 35]], [[61, 42], [63, 42]]],
	"resume": [[[23, 15], [65, 40], [23, 65], [23, 15]]],
	"extras": [[[40, 12], [49, 31], [68, 40], [49, 49], [40, 68], [31, 49], [12, 40], [31, 31], [40, 12]]],
	"shield": [[[40, 13], [62, 21], [62, 40], [55, 55], [40, 67], [25, 55], [18, 40], [18, 21], [40, 13]], [[29, 39], [38, 47], [51, 32]]],
	"danger": [[[40, 12], [69, 64], [11, 64], [40, 12]], [[40, 33], [40, 45]], [[40, 54], [40, 55]]],
}
const OBJECT_COLORS = {
	"battery": Color("#d9b675"), "echo": Color("#b9b0cf"), "note": Color("#e0c69e"),
	"trial": Color("#dca0ac"), "archive": Color("#b8b7cb"), "exit": Color("#bdd29c"),
	"thread": Color("#ded3a2"), "key": Color("#e0bb8c"), "lamp": Color("#e0c69e"),
	"blackout": Color("#d1a1a7"), "journal": Color("#dec1a9"), "danger": Color("#e1939a"),
}

static var _textures: Dictionary = {}


## El último dígito define la silueta, y el de las decenas añade puntadas
## binarias. Las puertas de una misma ala están separadas por menos de 100.
static func door_texture(id: String) -> Texture2D:
	if id == "exit":
		return object_texture("exit")
	var number = id.trim_prefix("room-").to_int()
	if number <= 0:
		return object_texture("interact")
	var code = posmod(number, 100)
	var paths: Array = DOORS[code % 10].duplicate()
	var stitches = floori(code / 10.0)
	for index in 4:
		if stitches & (1 << index):
			var y = 17 + index * 13
			paths.append([[66, y], [72, y + 5]])
	return _texture("door-%d" % code, paths)


static func door_color(id: String) -> Color:
	if id == "exit":
		return object_color("exit")
	var number = id.trim_prefix("room-").to_int()
	return DOOR_COLORS[posmod(number + floori(number / 10.0), DOOR_COLORS.size())]


static func wing_texture(index: int) -> Texture2D:
	var wing = clampi(index, 0, WINGS.size() - 1)
	return _texture("wing-%d" % wing, WINGS[wing])


static func wing_color(index: int) -> Color:
	return WING_COLORS[clampi(index, 0, WING_COLORS.size() - 1)]


static func object_texture(kind: String) -> Texture2D:
	var symbol = kind if SYMBOLS.has(kind) else "interact"
	return _texture(symbol, SYMBOLS[symbol])


static func object_color(kind: String) -> Color:
	return OBJECT_COLORS.get(kind, Color("#dec6af"))


## Dibuja segmentos antialias con extremos redondeados en una textura residente.
static func _texture(id: String, paths: Array) -> Texture2D:
	if not _textures.has(id):
		var image = Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
		image.fill(Color(1, 1, 1, 0))
		for path: Array in paths:
			for index in range(path.size() - 1):
				var start = Vector2(path[index][0], path[index][1])
				var end = Vector2(path[index + 1][0], path[index + 1][1])
				_stroke(image, start, end)
		image.generate_mipmaps()
		_textures[id] = ImageTexture.create_from_image(image)
	return _textures[id]


static func _stroke(image: Image, start: Vector2, end: Vector2) -> void:
	var direction = end - start
	var length_squared = direction.length_squared()
	for y in range(maxi(0, floori(minf(start.y, end.y) - 4.0)), mini(SIZE, ceili(maxf(start.y, end.y) + 4.0))):
		for x in range(maxi(0, floori(minf(start.x, end.x) - 4.0)), mini(SIZE, ceili(maxf(start.x, end.x) + 4.0))):
			var point = Vector2(x + 0.5, y + 0.5)
			var t = clampf((point - start).dot(direction) / maxf(0.01, length_squared), 0.0, 1.0)
			var alpha = clampf(3.4 - point.distance_to(start + direction * t), 0.0, 1.0)
			if alpha > image.get_pixel(x, y).a:
				image.set_pixel(x, y, Color(1, 1, 1, alpha))
