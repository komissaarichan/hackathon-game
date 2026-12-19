extends Node
## Эффекты «сочности» боя (автозагрузка Fx): тряска камеры, стоп-кадр при ударе,
## искры, красная вспышка при ранении, пыль при приземлении.

var _shake_strength := 0.0
var _shake_time := 0.0
var _camera: Camera2D
var _base_offset := Vector2.ZERO
var _flash_layer: CanvasLayer
var _flash: ColorRect
var _hitstop_active := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_flash_layer = CanvasLayer.new()
	_flash_layer.layer = 4
	add_child(_flash_layer)
	_flash = ColorRect.new()
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.color = Color(0.7, 0.0, 0.05, 0.0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_layer.add_child(_flash)


func _process(delta: float) -> void:
	if _shake_time <= 0.0:
		return
	_shake_time -= delta
	if not is_instance_valid(_camera):
		_shake_time = 0.0
		return
	if _shake_time <= 0.0:
		_camera.offset = _base_offset
	else:
		var s := _shake_strength * (_shake_time / 0.3)
		_camera.offset = _base_offset + Vector2(randf_range(-s, s), randf_range(-s, s))


## Тряска камеры.
func shake(strength: float, duration := 0.25) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	if _shake_time <= 0.0 or cam != _camera:
		_camera = cam
		_base_offset = cam.offset
	_shake_strength = maxf(strength, _shake_strength if _shake_time > 0.0 else 0.0)
	_shake_time = maxf(duration, _shake_time)


## Стоп-кадр: на мгновение замедляет игру, чтобы удар ощущался весомым.
func hitstop(duration := 0.05) -> void:
	if _hitstop_active:
		return
	_hitstop_active = true
	Engine.time_scale = 0.05
	await get_tree().create_timer(duration, true, false, true).timeout
	Engine.time_scale = 1.0
	_hitstop_active = false


## Красная вспышка по краям экрана, когда героя ранят.
func flash_red(strength := 0.35) -> void:
	_flash.color.a = strength
	var tween := create_tween()
	tween.tween_property(_flash, "color:a", 0.0, 0.35)


## Искры от удара.
func sparks(world_pos: Vector2, color := Color(1.0, 0.85, 0.6), amount := 14) -> void:
	var p := _particles(world_pos, color, amount)
	p.direction = Vector2(0, -1)
	p.spread = 180.0
	p.initial_velocity_min = 120.0
	p.initial_velocity_max = 260.0
	p.gravity = Vector2(0, 600)
	p.lifetime = 0.35
	p.scale_amount_min = 2.0
	p.scale_amount_max = 4.0
	p.emitting = true


## Пыль при приземлении и рывке.
func dust(world_pos: Vector2, amount := 10) -> void:
	var p := _particles(world_pos, Color(0.75, 0.7, 0.62, 0.7), amount)
	p.direction = Vector2(0, -1)
	p.spread = 70.0
	p.initial_velocity_min = 30.0
	p.initial_velocity_max = 90.0
	p.gravity = Vector2(0, 120)
	p.lifetime = 0.45
	p.scale_amount_min = 3.0
	p.scale_amount_max = 6.0
	p.emitting = true


func _particles(world_pos: Vector2, color: Color, amount: int) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = amount
	p.color = color
	p.global_position = world_pos
	p.z_index = 6
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = fade
	var scene := get_tree().current_scene
	(scene if scene else self).add_child(p)
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)
	return p
