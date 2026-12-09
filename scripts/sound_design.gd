extends RefCounted
## Sintetiza muestras originales en memoria, sin archivos externos de motor.

const RATE = 22050
const LAYERS = {
	"strain": [0.70, 72.0, 183.0, 0.14, 0.40],
	"grip": [0.66, 59.0, 124.0, 0.02, 0.30],
	"snap": [0.86, 64.0, 317.0, 0.03, 0.25],
	"gnaw": [1.04, 47.0, 106.0, 0.09, 0.25],
	"stitch": [1.15, 53.0, 201.0, 0.14, 0.18],
	"cell_fit": [0.53, 44.0, 89.0, 0.12, 0.17],
	"echo_press": [0.90, 48.0, 104.0, 0.13, 0.30],
	"echo_reel": [1.55, 76.0, 251.0, 0.21, 0.16],
	"echo_thread": [1.25, 53.0, 158.0, 0.24, 0.14],
}

## Sintetiza peso y roce con ruido filtrado, sin resonancia tonal de metal.
static func footfall(weight: String, surface: String, take: int) -> AudioStreamWAV:
	const STEP_RATE = 16000
	var drag = weight == "stalk"
	var landing = weight == "run"
	var length = 0.57 if drag else 0.29 if landing else 0.34
	var wet = surface == "wet"
	var pile = surface == "carpet"
	var rng = RandomNumberGenerator.new()
	rng.seed = hash([weight, surface, take])
	var frames = roundi(STEP_RATE * length)
	var samples = PackedByteArray()
	samples.resize(frames * 2)
	var rumble = 0.0
	var brush = 0.0
	var nap = 0.0
	var damped = 0.0
	for n in frames:
		var t = float(n) / STEP_RATE
		var noise = rng.randf_range(-1.0, 1.0)
		rumble = lerpf(rumble, noise, 0.047 if landing else 0.030)
		brush = lerpf(brush, noise, 0.25 if wet else 0.18)
		nap = lerpf(nap, brush, 0.19)
		damped = lerpf(damped, rumble, 0.024)
		var contact = _grain(t, 0.008, 0.062 if landing else 0.092)
		var roll = _grain(t, 0.082 if drag else 0.054, 0.125 if drag else 0.11)
		var lift = _grain(t - (0.15 if drag else 0.045), 0.061, 0.118)
		var surface_body = 1.36 if pile else 1.02
		var fibers = (brush - rumble) * (0.52 if pile else 0.69)
		var squish = (nap - damped) * (_grain(t, 0.042, 0.115) * 0.48 + _grain(t - 0.088, 0.023, 0.069) * 0.22) if wet else 0.0
		var scuff = (nap * 0.33 + fibers) * (lift * 0.65 + roll * (0.93 if drag else 0.42))
		var weight_gain = 3.25 if landing else 2.42 if drag else 1.9
		var body = (rumble * 0.76 + damped * 0.35) * contact * weight_gain * surface_body
		var taper = 1.0 - smoothstep(length * 0.76, length, t)
		_write(samples, n * 2, (body * 0.86 + squish * 1.27 + scuff) * taper)
	var clip = _stream(samples, frames, false, false)
	clip.mix_rate = STEP_RATE
	return clip

## Modela el ataque y la caída de cada contacto con la tela.
static func _grain(time: float, rise: float, decay: float) -> float:
	if time <= 0:
		return 0.0
	return smoothstep(0.0, rise, time) * exp(-time / decay)

## Genera el bucle estéreo de presión y aire con costura suave entre ciclos.
static func echo_loop() -> AudioStreamWAV:
	const LENGTH = 8.0
	var samples = PackedByteArray()
	var count = roundi(RATE * LENGTH)
	samples.resize(count * 4)
	var random = RandomNumberGenerator.new()
	random.seed = 916481
	var low = 0.0
	var medium = 0.0
	for frame in count:
		var t = float(frame) / RATE
		var f = t / LENGTH
		var edge = smoothstep(0.0, 0.05, f) * (1.0 - smoothstep(0.94, 1.0, f))
		var noise = random.randf_range(-1.0, 1.0)
		low = lerpf(low, noise, 0.031)
		medium = lerpf(medium, noise, 0.16)
		var pressure = (0.075 * _wave(43, t) + 0.044 * _wave(47, t)) * (0.60 + 0.35 * _wave(0.25, t))
		var room_air = (low * 0.39 + medium * 0.14) * edge
		var drag = (medium - low) * pow(maxf(0.0, _wave(0.375, t - 0.7)), 7) * 0.20 * edge
		var swing = _wave(0.125, t) * 0.25
		_write(samples, frame * 4, pressure + room_air * (1.0 - swing) + drag)
		_write(samples, frame * 4 + 2, pressure + room_air * (1.0 + swing) - drag)
	return _stream(samples, count, true, true)

## Genera un efecto corto a partir de una receta y semilla repetible.
static func detail(kind: String) -> AudioStreamWAV:
	var recipe: Array = LAYERS[kind]
	var count = roundi(RATE * recipe[0])
	var samples = PackedByteArray()
	samples.resize(count * 2)
	var random = RandomNumberGenerator.new()
	random.seed = kind.hash()
	var filtered = 0.0
	for frame in count:
		var t = float(frame) / RATE
		var q = t / recipe[0]
		var noise = random.randf_range(-1.0, 1.0)
		filtered = lerpf(filtered, noise, 0.16)
		var amp = smoothstep(0, recipe[3], q) * (1.0 - smoothstep(0.31, 1.0, q))
		var fabric = (noise - filtered) * (0.19 + 0.17 * _wave(33.0 + 37.0 * q, t))
		var tension = _wave(recipe[2] * (1.0 - 0.44 * q), t) * filtered * 0.38
		var thud = _wave(recipe[1] * (1.0 - 0.30 * q), t) * recipe[4]
		var pulse = 0.63 + 0.30 * _wave(6.3 + q * 7.0, t)
		_write(samples, frame * 2, amp * pulse * (filtered * 0.55 + thud + fabric + tension))
	return _stream(samples, count, false, false)

## Evalúa una onda para construir una capa de sonido.
static func _wave(hz: float, time: float) -> float:
	return sin(TAU * hz * time)

## Limita y codifica una muestra PCM de dieciséis bits.
static func _write(samples: PackedByteArray, offset: int, value: float) -> void:
	samples.encode_s16(offset, roundi(clampf(value, -1.0, 1.0) * 32000.0))

## Empaqueta muestras en un recurso WAV nativo de Godot.
static func _stream(samples: PackedByteArray, frames: int, stereo: bool, loop: bool) -> AudioStreamWAV:
	var sound = AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = RATE
	sound.stereo = stereo
	sound.data = samples
	if loop:
		sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
		sound.loop_end = frames
	return sound
