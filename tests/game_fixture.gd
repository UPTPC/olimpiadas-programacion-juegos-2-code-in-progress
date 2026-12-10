extends RefCounted
## Aísla las partidas de prueba del dispositivo de audio.

class AudioProbe extends Node:
	var room_enabled := false
	var cues: Array[String] = []

	func room(active: bool, _blackout: bool = false) -> void:
		room_enabled = active

	func play(kind: String, _at: Variant = null, _gain: float = 0.0) -> void:
		cues.append(kind)

	func footstep(kind: String, _surface: String, at: Variant = null, gain: float = 0.0) -> void:
		play(kind, at, gain)

	func stop_effects() -> void:
		pass

	func anticipate_blackout(_amount: float) -> void:
		pass

	func pressure(_amount: float) -> void:
		pass


static func record_audio(game: Node) -> AudioProbe:
	var probe := AudioProbe.new()
	var playback: Node = game.sound
	game.add_child(probe)
	game.sound = probe
	playback.queue_free()
	return probe


static func close(game: Node) -> void:
	var tree := game.get_tree()
	game.queue_free()
	await tree.process_frame
