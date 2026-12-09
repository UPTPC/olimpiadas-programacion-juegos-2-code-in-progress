extends ColorRect
## Capa temporal del cambio de Tech-Flow al hotel. Dos bordes del mismo líquido cubren y descubren la escena.

const WAVE_SHADER = """
shader_type canvas_item;
render_mode unshaded;

uniform float cover = 0.0;
uniform float reveal = 0.0;
uniform bool reduced_motion = false;

// El contorno combina una cresta amplia, dos pulsos cortos y una ondulación de menor escala.
float crest(float x, float t) {
	return 0.047 * sin(7.0 * x + t)
		+ 0.025 * sin(15.0 * x - t * 1.61)
		+ 0.011 * sin(37.0 * x + t * 1.13)
		+ 0.006 * sin(74.0 * x - 2.9 * t);
}

void fragment() {
	vec2 uv = UV;
	float flow = cover * 2.1 + reveal * 2.8;
	float front = mix(1.15, -0.15, cover) + crest(uv.x, flow);
	float wake = mix(1.15, -0.15, reveal) + crest(uv.x + 0.28, flow + 1.4);
	float in_front = uv.y - front;
	float in_wake = wake - uv.y;
	float filled = smoothstep(-0.005, 0.005, in_front) * smoothstep(-0.005, 0.005, in_wake);
	float seam = min(in_front, in_wake);

	// Las vetas se estiran con el flujo. Solo su borde húmedo recibe el reflejo rojo.
	float shear = uv.x * 6.3 + 0.57 * sin(uv.y * 11.0 + flow);
	float ribbon = sin(uv.y * 27.0 + shear + flow * 1.18) * 0.5 + 0.5;
	float marbling = sin(uv.y * 19.0 + uv.x * 17.0 + sin(shear) * 2.3);
	float vignette = smoothstep(0.08, 0.72, length((uv - vec2(0.5, 0.46)) * vec2(0.87, 1.0)));
	float edge = exp(-max(seam, 0.0) * 68.0);
	float wet = exp(-abs(seam - 0.012) * 250.0);
	vec3 color = mix(vec3(0.075, 0.004, 0.017), vec3(0.31, 0.009, 0.041), ribbon * (0.86 - vignette * 0.31));
	color += vec3(0.051, 0.002, 0.008) * marbling * (1.0 - vignette);
	color += vec3(0.45, 0.028, 0.054) * edge * (0.53 + 0.28 * sin(shear + flow));
	color += vec3(0.22, 0.049, 0.057) * wet * (0.67 + 0.27 * marbling);

	// La opción accesible mantiene el color sin desplazar el borde ni mostrar reflejos móviles.
	if (reduced_motion) {
		color = vec3(0.13, 0.009, 0.026);
		filled = cover * (1.0 - reveal);
	}
	COLOR = vec4(color, filled);
}
"""

var _liquid: ShaderMaterial

## La onda usa UV normalizadas y un solo plano aunque la ventana cambie de tamaño.
func _ready() -> void:
	name = "OlaDeTransicion"
	z_index = 100
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shader = Shader.new()
	shader.code = WAVE_SHADER
	_liquid = ShaderMaterial.new()
	_liquid.shader = shader
	material = _liquid

func configure(reduced: bool) -> void:
	_liquid.set_shader_parameter("reduced_motion", reduced)

func set_cover(value: float) -> void:
	_liquid.set_shader_parameter("cover", clampf(value, 0.0, 1.0))

func set_reveal(value: float) -> void:
	_liquid.set_shader_parameter("reveal", clampf(value, 0.0, 1.0))

## Al cubrir el menú, absorbe las teclas hasta que termina el borde de salida.
func _gui_input(_event: InputEvent) -> void:
	accept_event()
