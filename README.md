# Nombre del Proyecto
Deversoria Tristia

# Nombre del Equipo
Code In Progress

# Integrantes
- Eliel Serven (@Tech-Flow-404) (Capitán) [Capitán / Líder Técnico]

# Descripción del Proyecto
Cada puerta que cruzas vuelve a coser el hotel. Con una linterna que se agota, busca tres llaves y revive los recuerdos de los huéspedes desaparecidos. Camina despacio. En la oscuridad, La Descosida ya conoce el sonido de tus pasos.

# Despliegue
- **Repositorio oficial:** https://github.com/UPTPC/olimpiadas-programacion-juegos-2-code-in-progress
- **Olimpiada:** Olimpiadas de Programación de Juegos 2027
- **Rama de despliegue en tiempo real:** `produccion`
- **URL de despliegue en vivo:** *(Colocar aquí el enlace del despliegue cuando esté disponible)*

# Tecnologia Utilizada
- Godot 4.7.2 con el renderizador Compatibility (OpenGL)
- GDScript para la campaña, la interfaz y las herramientas del editor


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

La [guía de evidencias de la rúbrica](docs/RUBRICA.md) reúne las decisiones de desarrollo, las pruebas y la medición de navegación.

El flujo [Verificación del juego](https://github.com/UPTPC/olimpiadas-programacion-juegos-2-code-in-progress/actions/workflows/verificacion.yml) importa el proyecto con Godot 4.7.2 para Windows, ejecuta las ocho suites, comprueba la navegación y publica sus registros. Para ejecutar las suites en PowerShell 7, pasa la ruta del ejecutable local.

```powershell
./tools/verificar.ps1 -Godot "C:\ruta\Godot.exe"
```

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

---

## Reglas Oficiales de Participación y Evaluación

### 1. Licencia de Software Libre
Todo el código fuente, documentación y entregables de este repositorio deben publicarse y mantenerse bajo la **Licencia Pública General de GNU v3.0 (GNU GPL v3.0)**.

### 2. Propiedad Intelectual de Terceros
Se sugiere y advierte estrictamente **no utilizar audios, músicas, imágenes, tipografías ni videos que violen derechos de propiedad intelectual de terceros**. El uso de recursos sin licencia o con derechos de autor restringidos puede ser **causal directa de descalificación** de la competencia. Utiliza únicamente recursos propios, libres de regalías o con licencias compatibles verificables.

### 3. Criterios de Evaluación del Desarrollo
Durante la competencia se evaluará de forma continua:
- **Historial y calidad de los commits** (mensajes claros, progresión real del trabajo y participación de los integrantes).
- **Organización de las ramas** y flujo de integración.
- **Limpieza, orden y documentación** del código en producción.

### 4. Estructura y Uso Obligatorio de Ramas
- **`main` (Rama de Evaluación):** **Siempre se evalúa únicamente lo entregado en la rama `main`.** Asegúrate de fusionar (`merge`) aquí la versión estable y funcional antes del cierre de la competencia.
- **`avance` (Opcional):** Pueden utilizar de forma opcional una rama llamada `avance` para integrar y probar adelantos del equipo antes de pasarlos a `main`.
- **`produccion` (Despliegues en tiempo real):** Para realizar despliegues en tiempo real (Vercel, GitHub Pages u otro entorno), deben utilizar una rama llamada `produccion`.

---

## Guía Rápida de Trabajo con Git (HTTPS)

1. **Aceptar la invitación:** Antes de hacer `push`, acepta la invitación al repositorio en https://github.com/UPTPC/olimpiadas-programacion-juegos-2-code-in-progress/invitations.
2. **Clonar el repositorio:**
   ```bash
   git clone https://github.com/UPTPC/olimpiadas-programacion-juegos-2-code-in-progress.git
   cd olimpiadas-programacion-juegos-2-code-in-progress
   ```
   *(Al hacer `push` por HTTPS, utiliza tu usuario de GitHub y tu Personal Access Token o el gestor de credenciales de tu editor).*
3. **Crear ramas de trabajo / `avance` / `produccion`:**
   ```bash
   git checkout -b avance
   git push -u origin avance
   ```
4. **Guardar avances y actualizar cambios del equipo:**
   ```bash
   git pull origin main
   git add .
   git commit -m "Descripción clara del avance"
   git push
   ```
5. **Entregar en `main`:**
   ```bash
   git checkout main
   git pull origin main
   git merge avance
   git push origin main
   ```
