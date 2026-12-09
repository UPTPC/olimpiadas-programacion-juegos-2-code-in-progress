extends CanvasLayer
## Renderiza el efecto de tensión y captura como una pasada de pantalla.

var _screen: ColorRect
var _material: ShaderMaterial

## Monta una pasada visual debajo de la interfaz para dejar legibles los controles.
func _ready() -> void:
	layer = -2
	_screen = ColorRect.new()
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_screen)
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shader = Shader.new()
	shader.code = """
shader_type canvas_item;
uniform sampler2D scene_color : hint_screen_texture, repeat_disable, filter_linear;
uniform float panic = 0.0;
uniform float horror = 0.0;
uniform float beating = 0.0;
void fragment() {
	vec2 pos = SCREEN_UV;
	vec2 v = pos - 0.5;
	float edge = smoothstep(0.18, 0.72, length(v));
	float wobble = sin(v.y * 17.0 + TIME * 3.0) * cos(v.y * 9.0 - TIME * 2.0);
	float amount = (panic * 0.35 + horror * 0.65) * edge;
	vec2 shift = v * amount * 0.010 + vec2(wobble * beating * amount * 0.002, 0.0);
	vec3 base = texture(scene_color, pos).rgb;
	vec3 smear = vec3(texture(scene_color, pos + shift).r, base.g, texture(scene_color, pos - shift).b);
	float y = dot(smear, vec3(0.2126, 0.7152, 0.0722));
	vec3 washed = mix(smear, y * vec3(1.13, 0.85, 0.80), horror * edge * 0.58);
	float grain = fract(sin(dot(FRAGCOORD.xy, vec2(18.298, 33.371))) * 33572.54) - 0.5;
	float dimming = 1.0 - edge * (0.20 + panic * 0.31 + horror * 0.27);
	vec3 color = washed * dimming * (1.0 + grain * (0.11 + amount * 0.35));
	COLOR = vec4(color, 1.0);
}
"""
	_material = ShaderMaterial.new()
	_material.shader = shader
	_screen.material = _material
	_screen.hide()

## Activa la pasada únicamente cuando se usa y pasa sus intensidades al shader.
func update_film(active: bool, panic: float = 0.0, horror: float = 0.0, reduced: bool = false) -> void:
	_screen.visible = active
	if not active:
		return
	_material.set_shader_parameter("panic", panic)
	_material.set_shader_parameter("horror", horror)
	_material.set_shader_parameter("beating", 0.0 if reduced else 1.0)
