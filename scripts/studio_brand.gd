extends Control
## Presentación del estudio basada en su gráfica original y en las ondas del sitio web.

const BANNER_PATH = "res://assets/tech-flow/banner.jpg"
const INK = Color("#030816")
const CYAN = Color("#00f2fe")

# La cuadrícula conserva módulos de 48 píxeles como la web. Las ondas avanzan con el tiempo de la intro.
const FIELD = """
shader_type canvas_item;
uniform float reveal = 0.0;
uniform float breath = 1.0;
uniform vec2 field_size = vec2(1280.0, 720.0);

void fragment() {
	vec2 uv = UV;
	float t = reveal * 2.8 * breath;
	vec2 grid = abs(fract(uv * field_size / 48.0 - 0.5) - 0.5);
	float lattice = (1.0 - smoothstep(0.0, 0.025, min(grid.x, grid.y)));
	float center = exp(-dot((uv - vec2(0.48, 0.43)) * vec2(2.1, 2.8), (uv - vec2(0.48, 0.43)) * vec2(2.1, 2.8)));
	float boundary = pow(max(0.0, sin(uv.x * 3.1416)), 0.45);
	float mask = smoothstep(0.0, 0.34, reveal);
	vec3 color = vec3(0.012, 0.031, 0.086);
	color += vec3(0.0, 0.078, 0.20) * center * (0.28 + 0.36 * mask);
	color += vec3(0.01, 0.27, 0.39) * lattice * center * 0.072;
	for (int index = 0; index < 4; index++) {
		float strand = float(index);
		float crest = 0.804 + 0.051 * sin(uv.x * 8.8 - t + strand * 0.19) + 0.033 * sin(uv.x * 17.6 + t * 1.20 + strand * 0.52) + 0.013 * strand;
		float distance = abs(uv.y - crest);
		float glow = exp(-distance * 68.0) * 0.11 + exp(-distance * 620.0) * 0.29;
		float current = 0.56 + 0.38 * sin(uv.x * 9.0 - t * 2.4 + strand * 0.6);
		vec3 tint = mix(vec3(0.0, 0.20, 0.92), vec3(0.0, 0.79, 0.94), strand / 3.0);
		color += tint * glow * current * boundary * mask;
	}
	COLOR = vec4(color, 1.0);
}
"""

# El archivo conserva intactos el logotipo y la frase de marca. Solo se animan luz y máscara.
const BANNER_SHADER = """
shader_type canvas_item;
uniform float reveal = 0.0;
uniform float sweep = 1.0;

void fragment() {
	vec2 uv = UV;
	vec4 art = texture(TEXTURE, uv);
	vec2 border = min(uv, 1.0 - uv);
	float vignette = smoothstep(0.0, 0.12, border.x) * smoothstep(0.0, 0.17, border.y);
	float crest = uv.x + sin(uv.y * 5.0 - 0.4) * 0.082;
	float head = mix(-0.18, 1.25, reveal);
	float drawn = 1.0 - smoothstep(head - 0.035, head + 0.29, crest);
	float band = exp(-abs(crest - head + 0.025) * 42.0) * sweep;
	vec3 color = art.rgb * (0.87 + 0.13 * drawn) + vec3(0.035, 0.25, 0.40) * band * art.rgb.b;
	COLOR = vec4(color, vignette * drawn);
}
"""

var _field: ShaderMaterial
var _image: ShaderMaterial
var _banner: TextureRect

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ground = ColorRect.new()
	ground.color = INK
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ground)
	ground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_field = _material(FIELD)
	ground.material = _field
	_banner = TextureRect.new()
	_banner.name = "BannerOriginal"
	_banner.accessibility_name = "Tech-Flow"
	_banner.texture = load(BANNER_PATH)
	_banner.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_banner.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_banner)
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_image = _material(BANNER_SHADER)
	_banner.material = _image
	resized.connect(_layout)
	_layout()

## Mantiene la relación original y reserva la parte inferior para saltar la presentación.
func _layout() -> void:
	var width = minf(size.x * 0.88, minf(1140.0, size.y * 1.72))
	var height = width * (409.0 / 1024.0)
	_banner.offset_left = -width / 2.0
	_banner.offset_right = width / 2.0
	_banner.offset_top = -height / 2.0 - 24.0
	_banner.offset_bottom = height / 2.0 - 24.0
	_field.set_shader_parameter("field_size", size)

func show_reduced(enabled: bool) -> void:
	_field.set_shader_parameter("breath", 0.0 if enabled else 1.0)
	_image.set_shader_parameter("sweep", 0.0 if enabled else 1.0)

func set_reveal(progress: float) -> void:
	_field.set_shader_parameter("reveal", progress)
	_image.set_shader_parameter("reveal", progress)

func _material(code: String) -> ShaderMaterial:
	var shader = Shader.new()
	shader.code = code
	var material = ShaderMaterial.new()
	material.shader = shader
	return material
