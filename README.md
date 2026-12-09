# Deversoria-Tristia

Un juego de **Tech-Flow** en desarrollo.

Terror en primera persona en un hotel textil a oscuras. Descifra las secuencias cosidas del registro, reconoce las placas de las puertas y recupera tres llaves antes de que La Descosida te encuentre. Los cruces y apagones reconfiguran el mapa. La salida admite dos desenlaces y el archivo esconde una investigación opcional.

## Abrir en Godot

1. Extrae el ZIP en una carpeta.
2. En el gestor de proyectos de Godot 4, elige **Importar** y selecciona `project.godot`.
3. Abre el proyecto y pulsa **F5**. La primera apertura importa las texturas y el audio.

El proyecto se ejecuta con el renderizador **Compatibility**. La campaña se comprobó con Godot 4.7.2.

La presentación de **Tech-Flow** usa el emblema y la gráfica originales del estudio. **Extras** abre los datos del estudio y el enlace a su web. [Guía del código](GUIA_CODIGO.md)

## Previsualizar en el editor

La escena `main.tscn` muestra automáticamente una maqueta del hotel en la vista 3D. Selecciona el nodo **VistaPrevia** para cambiar de ala o variante en el Inspector. En **Vista** puedes elegir la maqueta abierta, el pasillo en primera persona o la captura de La Descosida.

**Enfocar la vista en 3D** orienta el editor a la cámara de previsualización. También puedes seleccionar **CamaraDePrevisualizacion** y activar **Vista previa** en el visor 3D. En el modo de captura, arrastra **Instante de captura** para inspeccionar un fotograma o pulsa **Reproducir la captura**. **F5** abre el menú del juego y ejecuta la simulación completa.

La campaña, la generación del hotel, la IA, la cinemática, las pantallas y el sonido sintetizado se implementan en GDScript. La copia incluye los recursos nativos necesarios para jugar y abrir la maqueta sin conexión.

## Controles

| Tecla | Acción |
| --- | --- |
| WASD o flechas | Caminar |
| Ratón, Q/R o Z/X | Mirar |
| Mayús | Correr |
| F | Encender o apagar la linterna |
| B | Instalar una batería de repuesto |
| E | Interactuar, tirar o agarrar |
| 1, 2, 3 | Repetir el patrón del tapiz o desenredar el estambre |
| C | Soltar el ritual |
| J | Abrir el álbum de pistas y recuerdos |
| T | Marcar el suelo con hilo o recoger el nudo cercano |
| Esc | Pausar o saltar una escena |

La luz empieza apagada. Busca los repuestos cosidos en las alcobas y recógelos con **E**. Cada repuesto añade hasta 42 puntos de carga, y la linterna lo instala automáticamente si se agota mientras está encendida. Correr, forzar un ritual o respirar con pánico puede delatarte. En dificultad Normal, una captura conserva las llaves, los repuestos y el progreso del ritual. En Difícil inicia una partida nueva.

Puedes dejar tres nudos de hilo en los cruces. Recoge uno para usarlo de nuevo. Los nudos se desprenden cuando el laberinto cambia de planta. En el registro, selecciona una placa para fijar su símbolo en el HUD. Esa ficha guarda tu hipótesis y la puerta se comprueba al cruzarla.

Los carretes del hotel, los hallazgos del archivo y las decisiones finales activan recuerdos animados. El álbum permite volver a ver los recuerdos encontrados. El de cada llave se reproduce al obtenerla si todavía no se ha visto.

El tapiz ilumina el patrón y **E** permite repetir la demostración. El rodillo marca los golpes reales y los falsos con formas distintas. En la costura, el dibujo de tensión indica cuándo agarrar y cuándo soltar. La Descosida persigue cuando queda fuera de cámara o en la oscuridad. Si su ovillo te alcanza, usa la secuencia de **1–3** que muestra el HUD.

Los ajustes de accesibilidad incluyen subtítulos direccionales, contraste alto, movimiento reducido, puntero libre y controles táctiles.

## Pruebas y exportación

Ejecuta las comprobaciones con el binario de Godot desde la carpeta del proyecto.

```powershell
godot --headless --path . --import
godot --headless --path . --script res://tests/campaign_test.gd
godot --headless --path . --script res://tests/project_test.gd
godot --headless --path . --script res://tests/world_test.gd
godot --headless --path . --script res://tests/threat_test.gd
godot --headless --path . --script res://tests/film_test.gd
godot --headless --path . --script res://tests/exploration_test.gd
godot --headless --path . --script res://tests/stalking_gameplay_test.gd
godot --headless --path . --script res://tests/ui_techflow_test.gd
```

Para generar un ejecutable, instala las plantillas correspondientes a tu versión de Godot desde **Editor → Gestionar plantillas de exportación**. En **Proyecto → Exportar**, selecciona **Windows Desktop** y elige **Exportar proyecto**. El preset integra los recursos en el ejecutable de 64 bits. [Exportación para Windows](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_windows.html)
