# Guía del código de Deversoria-Tristia

El proyecto es de **Tech-Flow**. Se puede abrir en Godot 4.7.2 y ejecutar con **F5**. La escena principal crea el hotel mediante GDScript. `VistaPrevia` reconstruye una maqueta en el editor con el mismo generador.

## Recorrido por los scripts

| Script | Qué administra y dónde editar |
| --- | --- |
| `game.gd` | Estados de pantalla y flujo de partida. `_physics_process` actualiza movimiento, luz, pruebas y amenaza. `_input` distribuye teclas entre juego, intro, captura y recuerdos. |
| `hotel.gd` | Planos, colisión y rutas. `build` carga las plantas de `assets/plans.json`. `_trial` crea las tres estaciones, y `set_trial_signal` enlaza su aspecto con la señal del HUD. |
| `hotel_signals.gd` | Dibuja y guarda las texturas de los símbolos que comparten las placas del hotel, el HUD y el álbum. |
| `thread_marks.gd` | Coloca hasta tres costuras sobre el suelo. Reutiliza su malla y permite recuperar una marca por proximidad. |
| `rules.gd` | Campaña, secuencias, archivo y resultados de pruebas. `trial_signal` devuelve la señal perceptible y `attempt_trial` valida la respuesta. |
| `threat.gd` | Modelo, oído, memoria espacial, señuelos, persecución y agarre. `tick` elige la táctica y `take_events` entrega lanzamientos y avisos al controlador. |
| `yarn_hazard.gd` | Vuelo del ovillo, colisión contra paredes, impacto y entrada `1–3`. El lanzamiento tiene dirección fija. Al fallar una tecla, retrocede un paso y consume tiempo. |
| `memory_echo.gd` | Monta y anima los recuerdos, las decisiones del archivo y ambos finales. La lógica de `game.gd` avanza las escenas y sabe a qué pantalla debe volver. |
| `journal_view.gd` | Dibuja las secuencias numéricas con saltos cosidos y crea las fichas de puerta, los carretes y los sellos del archivo. |
| `ritual_visual.gd` | Dibuja las señales temporales de los tres rituales con los datos que entrega `Rules.trial_signal`. |
| `capture_motion.gd` | Pistas de cámara, iluminación y sonido para la captura, con un encuadre alternativo de movimiento reducido. |
| `film_effects.gd` | Pasada visual de tensión. Se activa con condiciones de pantalla y calidad en `game.gd`. |
| `hands.gd` | Linterna, manos y mangas que acompañan el movimiento y los agarres del jugador. |
| `ui.gd` | Presentación, portada, Extras, HUD, pruebas, ajustes, registro y captura. Cada modal se monta dentro de la misma capa y se limpia al pasar al siguiente. |
| `studio_brand.gd` | Revelado de la gráfica original, ondas y cuadrícula. Los archivos originales viven en `assets/tech-flow`. |
| `title_transition.gd` | Capa independiente que cubre la intro con una ola roja, cambia de pantalla bajo la cobertura y deja ver el menú. |
| `sound.gd` | Mezcla y reutiliza reproductores para pasos, ambiente y efectos de posición. |
| `sound_design.gd` | Sintetiza los pasos de tela y los efectos especiales con muestras PCM. |
| `editor_preview.gd` | Genera la vista previa en 3D sin guardar sus nodos temporales en la escena. |

## Cómo pasan los datos entre sistemas

- **Acecho.** El controlador calcula el frente de cámara, el haz y la línea hasta la criatura. La IA puede investigar sonidos, rodear, acechar, preparar el lanzamiento o retirarse. El señuelo es una malla visual y el ovillo se resuelve en un nodo independiente.
- **Llaves.** La prueba guarda su avance en la campaña. El reloj local da la misma señal al HUD, a la geometría y al sonido. La llave desbloquea un recuerdo automático cuando aún no se vio en la estación ECO.
- **Relato.** Las escenas usan los mismos pasillos que el jugador y pausan la simulación durante el encuadre. Los sellos del archivo conservan los hallazgos reproducibles. Los subtítulos se pueden desactivar. **Esc** salta la escena y mantiene el progreso correspondiente.
- **Rendimiento.** Las rutas, las mallas textiles y las pisadas se reutilizan. Los detalles decorativos se actualizan menos a menudo u omiten su actualización cuando no son visibles. La cámara de las secuencias se actualiza a la frecuencia de render y sus textos a una frecuencia menor.

Los comentarios en español documentan filtros de colisión, recorridos, tiempos, animaciones y ciclo de los modales junto a su implementación.
