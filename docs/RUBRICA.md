# Evidencias para la evaluación

Deversoria Tristia es un juego de terror en primera persona desarrollado en Godot por Code In Progress. Esta guía muestra cómo reproducir las comprobaciones de los cinco criterios.

| Criterio | Evidencia |
| --- | --- |
| Uso estratégico de IA | La dirección del juego y la retroalimentación las aportó el equipo. Codex asistió en la implementación, la búsqueda de fallos y la revisión. Las decisiones se contrastaron ejecutando la campaña, las pruebas de regresión y la interfaz real de Godot. |
| Eficiencia algorítmica y lógica | El hotel busca rutas mínimas con BFS. Reutiliza los nodos visitados mientras el origen permanezca en la misma celda y reconstruye la ruta en tiempo lineal respecto a su longitud. El audio reutiliza reproductores y sintetiza cada variante de pisada solo cuando se usa. |
| Buenas prácticas y Clean Code | La campaña, la navegación, el audio, la IA del enemigo y la interfaz viven en módulos distintos. La navegación usa colecciones tipadas y centraliza el reinicio de su caché. El mezclador comparte los niveles y límites de atenuación. |
| Colaboración y participación | El README oficial identifica a Eliel Serven (@Tech-Flow-404) como integrante. El historial incluye 100 cambios incrementales del proyecto, la fusión con el repositorio oficial y los cambios de esta revisión. La participación de cada integrante se acredita mediante sus aportes reales en GitHub. |
| Cumplimiento funcional | Las pruebas recorren las tres llaves, las 12 configuraciones del hotel, las baterías, los recuerdos, el acecho, la captura y ambos desenlaces. Las instrucciones del README permiten repetir la experiencia en el editor. |

## Comprobaciones

1. Importa `project.godot` en Godot 4.7.2 y ejecuta el juego con **F5**.
2. Enciende la linterna (**F**), examina la secuencia del mostrador (**E**) y abre el registro (**J**). Usa los símbolos de las puertas para orientarte.
3. Obtén las tres llaves, abre la salida del vestíbulo y elige un desenlace. Prueba también dejar y recuperar un nudo (**T**).
4. Ejecuta las ocho suites del [README](../README.md) o consulta el flujo [Verificación del juego](../.github/workflows/verificacion.yml). Las suites prueban automáticamente la campaña y los fallos que ya se reprodujeron durante el desarrollo.

## Dos decisiones revisadas con IA

- Una captura de la prueba del equipo mostró que la selección conservaba una referencia al mismo diccionario del mapa. Al vaciar la selección se dañaba el punto de interacción. El controlador ahora conserva una copia y la prueba reabre cada ritual sobre la misma planta.
- La incorporación de señales visuales respondió a la solicitud del equipo de reducir la lectura. Los símbolos de puerta son compartidos por el hotel, el registro y el HUD. La prueba comprueba que al marcar una hipótesis se conserva el estado de la campaña.

## Medición de navegación

El script [`medir-navegacion.gd`](../tools/medir-navegacion.gd) verifica **3.024 rutas exactas** en 12 configuraciones, incluyendo desempates y destinos fuera de la cuadrícula. Después cronometra 25 destinos por configuración desde un origen fijo y suma las medianas de cinco mediciones. Cada medición alterna el orden de las versiones.

Ejecuta desde la raíz de un clon con el historial disponible. El commit `529975e` contiene el código anterior a la optimización.

```powershell
$anterior = Join-Path ([IO.Path]::GetTempPath()) ("deversoria-hotel-" + [guid]::NewGuid() + ".gd")
git show 529975e:scripts/hotel.gd | Set-Content -LiteralPath $anterior -Encoding utf8
godot --headless --path . --script res://tools/medir-navegacion.gd -- "$anterior" 50
Remove-Item -LiteralPath $anterior
```

El argumento final controla las repeticiones de los 25 destinos por configuración. Con 50 se ejecutan **15.000 consultas por corrida**. La medición inicial registró **8.834,39 ms antes y 6.361,10 ms después**, una reducción del **28,0 %**. Al repetirla en Godot 4.7.2 se obtuvieron **6.235,65 ms y 4.197,10 ms**, una reducción del **32,7 %**. Los tiempos dependen del equipo y la reutilización en partida depende de cuánto tiempo comparten celda las consultas.

`tests/world_test.gd` comprueba que una consulta repetida mantiene su ruta sin nuevas expansiones y que una planta nueva invalida la caché.

## Origen de recursos

- Los **18 WAV** se sintetizan a partir de osciladores y ruido con semilla. Ejecuta `node tools/generar-audio.mjs` para comparar cada WAV con su resultado generado. Los pasos y efectos adicionales se sintetizan en `scripts/sound_design.gd`.
- El retrato textil tiene un generador con semilla en `tools/generar-retrato.gd`. La panorámica de portada procede del escenario del juego. Los pictogramas de la interfaz y del laberinto se dibujan en `scripts/hotel_signals.gd`.
- Las imágenes de Tech-Flow fueron entregadas por el equipo para la presentación y Extras. La tipografía utiliza las fuentes disponibles en el sistema.
- El repositorio conserva el archivo [LICENSE](../LICENSE) de la olimpiada.
