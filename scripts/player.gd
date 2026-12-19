extends CharacterBody2D
## Гякан. Платформер с видом сбоку: бег, прыжок, рывок, удар клинком.
## Внешний вид пока собран из прямоугольников; когда художник пришлёт спрайт,
## его можно положить в поле sprite_texture — прямоугольник скроется сам.

signal attacked

const SPEED := 230.0
const ACCEL := 1800.0
const FRICTION := 2200.0
const GRAVITY := 1300.0
const MAX_FALL := 900.0
const JUMP_VELOCITY := -480.0
## «Время койота»: можно прыгнуть чуть позже, чем сошёл с края.
const COYOTE_TIME := 0.1
## Буфер прыжка: нажатие чуть раньше приземления всё равно засчитается.
const JUMP_BUFFER := 0.12
const DASH_SPEED := 560.0
const DASH_TIME := 0.16
const DASH_COOLDOWN := 0.55
const ATTACK_COOLDOWN := 0.32
const ATTACK_SIZE := Vector2(60, 44)
const INVULN_TIME := 0.8
const KNOCKBACK := Vector2(280, -240)
const BODY_SIZE := Vector2(26, 50)

## Слой столкновений врагов (слой 3 = значение 4).
const ENEMY_MASK := 4

@export var sprite_texture: Texture2D

var can_move := true
var facing := 1

var _coyote := 0.0
var _jump_buffer := 0.0
var _dash_time := 0.0
var _dash_cd := 0.0
var _air_dash_used := false
var _attack_cd := 0.0
var _swing_time := 0.0
var _invuln := 0.0

var _visual: Node2D
var _body_rect: ColorRect
var _eye: ColorRect
var _swing: ColorRect
var _sprite: Sprite2D
var camera: Camera2D


func _ready() -> void:
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 6.0

	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = BODY_SIZE
	shape.shape = rect
	shape.position = Vector2(0, -BODY_SIZE.y / 2)
	add_child(shape)

	_visual = Node2D.new()
	add_child(_visual)

	_body_rect = ColorRect.new()
	_body_rect.size = BODY_SIZE
	_body_rect.position = Vector2(-BODY_SIZE.x / 2, -BODY_SIZE.y)
	_body_rect.color = Color("#cdbb9e")
	_body_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_visual.add_child(_body_rect)

	var hair := ColorRect.new()
	hair.size = Vector2(BODY_SIZE.x, 12)
	hair.position = Vector2(-BODY_SIZE.x / 2, -BODY_SIZE.y)
	hair.color = Color("#1b1716")
	hair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_visual.add_child(hair)

	var belt := ColorRect.new()
	belt.size = Vector2(BODY_SIZE.x, 4)
	belt.position = Vector2(-BODY_SIZE.x / 2, -24)
	belt.color = Color("#7a2f24")
	belt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_visual.add_child(belt)

	_eye = ColorRect.new()
	_eye.size = Vector2(5, 4)
	_eye.color = Color("#1b1716")
	_eye.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_visual.add_child(_eye)

	_sprite = Sprite2D.new()
	_sprite.centered = true
	_sprite.visible = false
	_visual.add_child(_sprite)
	if sprite_texture:
		set_sprite(sprite_texture)

	_swing = ColorRect.new()
	_swing.size = ATTACK_SIZE
	_swing.color = Color(0.95, 0.92, 0.85, 0.55)
	_swing.visible = false
	_swing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_swing)

	camera = Camera2D.new()
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 7.0
	camera.offset = Vector2(0, -70)
	add_child(camera)
	camera.make_current()


## Подставить картинку героя вместо прямоугольников.
func set_sprite(texture: Texture2D) -> void:
	_sprite.texture = texture
	var h := float(texture.get_height())
	var scale_factor := (BODY_SIZE.y + 14.0) / h
	_sprite.scale = Vector2(scale_factor, scale_factor)
	_sprite.position = Vector2(0, -h * scale_factor / 2.0)
	_sprite.visible = true
	for child in _visual.get_children():
		if child is ColorRect:
			child.visible = false


func set_camera_limits(left: int, top: int, right: int, bottom: int) -> void:
	camera.limit_left = left
	camera.limit_top = top
	camera.limit_right = right
	camera.limit_bottom = bottom


func _physics_process(delta: float) -> void:
	_dash_cd -= delta
	_attack_cd -= delta
	_invuln -= delta
	_swing_time -= delta

	if GameState.is_dead or not can_move:
		velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
		velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL)
		move_and_slide()
		_update_visual()
		return

	# Рывок: короткий быстрый бросок вперёд, во время него герой неуязвим.
	if _dash_time > 0.0:
		_dash_time -= delta
		velocity = Vector2(facing * DASH_SPEED, 0.0)
		move_and_slide()
		_update_visual()
		return

	var dir := Input.get_axis("move_left", "move_right")
	if dir != 0.0:
		facing = 1 if dir > 0.0 else -1
	var accel := ACCEL if dir != 0.0 else FRICTION
	velocity.x = move_toward(velocity.x, dir * SPEED, accel * delta)

	if is_on_floor():
		_coyote = COYOTE_TIME
		_air_dash_used = false
	else:
		_coyote -= delta
	velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL)

	if Input.is_action_just_pressed("jump"):
		_jump_buffer = JUMP_BUFFER
	else:
		_jump_buffer -= delta
	if _jump_buffer > 0.0 and _coyote > 0.0:
		velocity.y = JUMP_VELOCITY
		_jump_buffer = 0.0
		_coyote = 0.0
	# Отпустил прыжок раньше — прыжок ниже.
	if Input.is_action_just_released("jump") and velocity.y < 0.0:
		velocity.y *= 0.5

	if Input.is_action_just_pressed("dash") and _dash_cd <= 0.0 and not _air_dash_used:
		_dash_time = DASH_TIME
		_dash_cd = DASH_COOLDOWN
		if not is_on_floor():
			_air_dash_used = true

	if Input.is_action_just_pressed("attack") and _attack_cd <= 0.0:
		_attack()
	if Input.is_action_just_pressed("use_heal"):
		Inventory.use_by_id(&"kumys")
	if Input.is_action_just_pressed("use_sanity"):
		Inventory.use_by_id(&"otvar")

	move_and_slide()
	_update_visual()


func _attack() -> void:
	_attack_cd = ATTACK_COOLDOWN
	_swing_time = 0.1
	var params := PhysicsShapeQueryParameters2D.new()
	var shape := RectangleShape2D.new()
	shape.size = ATTACK_SIZE
	params.shape = shape
	params.transform = Transform2D(0.0, global_position + Vector2(facing * (ATTACK_SIZE.x / 2.0 + 8.0), -28.0))
	params.collision_mask = ENEMY_MASK
	var hits := get_world_2d().direct_space_state.intersect_shape(params, 8)
	var damage := GameState.get_attack()
	var already := {}
	for hit in hits:
		var target: Object = hit.collider
		if already.has(target):
			continue
		already[target] = true
		if target.has_method("take_hit"):
			target.call("take_hit", damage, facing)
	attacked.emit()


## Получить урон. from_x — откуда пришёл удар (для отбрасывания).
func take_damage(amount: int, sanity_amount: float, from_x: float) -> void:
	if _invuln > 0.0 or _dash_time > 0.0 or GameState.is_dead:
		return
	_invuln = INVULN_TIME
	var dir := signf(global_position.x - from_x)
	if dir == 0.0:
		dir = -facing
	velocity = Vector2(dir * KNOCKBACK.x, KNOCKBACK.y)
	GameState.damage(amount, sanity_amount)


func is_invulnerable() -> bool:
	return _invuln > 0.0 or _dash_time > 0.0


func reset_state() -> void:
	velocity = Vector2.ZERO
	_dash_time = 0.0
	_invuln = 1.0


func _update_visual() -> void:
	_eye.position = Vector2(4 if facing > 0 else -9, -BODY_SIZE.y + 15)
	_sprite.flip_h = facing < 0
	_swing.visible = _swing_time > 0.0
	_swing.position = Vector2(8 if facing > 0 else -8 - ATTACK_SIZE.x, -28 - ATTACK_SIZE.y / 2.0)
	# Мигание во время неуязвимости, полупрозрачность во время рывка.
	if _dash_time > 0.0:
		_visual.modulate = Color(1, 1, 1, 0.45)
	elif _invuln > 0.0:
		_visual.modulate = Color(1, 0.6, 0.6, 0.35 if int(_invuln * 14.0) % 2 == 0 else 1.0)
	else:
		_visual.modulate = Color.WHITE
