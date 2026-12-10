extends RefCounted
## Cierra las partidas de prueba después de que el mezclador libere sus tomas.

static func close(game: Node) -> void:
	var tree := game.get_tree()
	game.sound.room(false)
	game.sound.stop_effects()
	# Un fotograma sin render suele ser más breve que la actualización del audio.
	var settle := maxf(0.12, AudioServer.get_time_to_next_mix() + 0.03)
	await tree.create_timer(settle).timeout
	game.queue_free()
	await tree.process_frame
