extends SceneTree

const Film = preload("res://scripts/capture_motion.gd")
const SoundDesign = preload("res://scripts/sound_design.gd")

var failures = 0

func _initialize() -> void:
	call_deferred("_test")

func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)

func _test() -> void:
	var sequence = Film.new()
	var previous = sequence.frame(0.0)
	for index in range(1, 301):
		var ratio = float(index) / 300.0
		var shot = sequence.frame(ratio)
		_expect(shot.offset.is_finite() and shot.tilt.is_finite(), "Cámara válida en toda la secuencia")
		_expect(shot.offset.distance_to(previous.offset) < 0.06, "La cámara interpola sin saltos de posición")
		_expect(shot.tilt.distance_to(previous.tilt) < 0.06, "La cámara interpola sin saltos de rotación")
		_expect(shot.dark >= 0.0 and shot.dark <= 1.0, "Fundido dentro del rango válido")
		previous = shot
	_expect(is_equal_approx(previous.dark, 1.0), "La secuencia termina en negro")
	_expect(sequence.frame(0.48, true).tilt.z == 0.0, "La captura reducida elimina el balanceo")
	for cue in Film.CUES:
		if SoundDesign.LAYERS.has(cue[1]):
			var stream = SoundDesign.detail(cue[1])
			_expect(_audible(stream), "El sonido sintetizado %s contiene muestras" % cue[1])
	var room = SoundDesign.echo_loop()
	_expect(room.stereo and room.loop_mode == AudioStreamWAV.LOOP_FORWARD, "El ambiente estéreo se repite")
	_expect(_audible(room), "La pista ambiental contiene muestras")
	if failures == 0:
		print("Cinemática y diseño sonoro de Deversoria-Tristia verificados")
	quit(1 if failures > 0 else 0)

func _audible(stream: AudioStreamWAV) -> bool:
	var samples = stream.data
	for byte in range(0, samples.size() - 2, 94):
		if absi(samples.decode_s16(byte)) > 12:
			return true
	return false
