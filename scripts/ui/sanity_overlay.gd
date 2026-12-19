extends CanvasLayer
## Эффекты низкого рассудка: тьма сгущается по краям экрана, пульсирует,
## а на экране появляется шёпот. Ниже 50% эффект нарастает к нулю.

const Story = preload("res://scripts/data/story.gd")
## Показывать ли фразы-«шёпот» на экране при низком рассудке.
const SHOW_WHISPERS := false

const SHADER_CODE := """
shader_type canvas_item;
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	vec2 uv = UV - vec2(0.5);
	uv.x *= 1.6;
	float d = length(uv);
	float pulse = sin(TIME * (2.0 + intensity * 4.0)) * 0.03 * intensity;
	float inner = mix(0.95, 0.35, intensity) + pulse;
	float v = smoothstep(inner, inner + 0.45, d);
	vec3 tint = mix(vec3(0.0), vec3(0.12, 0.0, 0.08), intensity);
	COLOR = vec4(tint, v * (0.35 + intensity * 0.6));
}
"""

var _rect: ColorRect
var _material: ShaderMaterial
var _whisper_timer := 3.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	layer = 3
	_rng.randomize()
	_rect = ColorRect.new()
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = SHADER_CODE
	_material = ShaderMaterial.new()
	_material.shader = shader
	_rect.material = _material
	add_child(_rect)


func _process(delta: float) -> void:
	var s := GameState.sanity
	# 0 при рассудке ≥ 70%, лёгкая тень 50–70%, затем сильнее до 1 при нуле.
	var intensity := 0.0
	if s < 70.0:
		intensity = clampf((70.0 - s) / 70.0, 0.0, 1.0)
	_material.set_shader_parameter("intensity", intensity)

	# Надписи-«шёпот» отключены по просьбе команды; осталась только тьма по краям.
	if SHOW_WHISPERS and GameState.is_low_sanity() and not GameState.is_dead and not get_tree().paused:
		_whisper_timer -= delta
		if _whisper_timer <= 0.0:
			_spawn_whisper()
			_whisper_timer = _rng.randf_range(2.0, 5.0) * (0.5 + s / 100.0)


func _spawn_whisper() -> void:
	var label := Label.new()
	label.text = Story.WHISPERS[_rng.randi() % Story.WHISPERS.size()]
	label.add_theme_font_size_override("font_size", _rng.randi_range(16, 26))
	label.add_theme_color_override("font_color", Color(0.75, 0.6, 0.85))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var view := get_viewport().get_visible_rect().size
	label.position = Vector2(_rng.randf_range(40.0, view.x - 260.0), _rng.randf_range(80.0, view.y - 120.0))
	label.modulate = Color(1, 1, 1, 0)
	add_child(label)
	var tween := create_tween()
	tween.tween_property(label, "modulate:a", 0.8, 0.6)
	tween.tween_interval(1.0)
	tween.tween_property(label, "modulate:a", 0.0, 0.8)
	tween.tween_callback(label.queue_free)
