extends CharacterBody2D
## Гякан. Платформер с видом сбоку: бег, прыжок, рывок, удар клинком.
## Спрайт — пиксельный лист кадров assets/sprites/gyakan_sheet.png, собранный
## из рисунка художника (суставы: бёдра, колени, локоть): стойка, бег (12 кадров),
## прыжок, падение, удар.
## Поверх кадров — немного «сочности» кодом: растяжение при рывке, присед при приземлении.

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
const ATTACK_SIZE := Vector2(96, 90)
const INVULN_TIME := 0.8
const KNOCKBACK := Vector2(280, -240)
const BODY_SIZE := Vector2(34, 118)
## Высота рисунка героя на экране (в пикселях).
const SPRITE_HEIGHT := 104.0

## Слой столкновений врагов (слой 3 = значение 4).
const ENEMY_MASK := 4

@export var sprite_texture: Texture2D
## Лист кадров анимации (если есть — используется вместо одиночной картинки).
@export var sprite_sheet: Texture2D

## Кадры в листе gyakan_sheet.png: [номера кадров, кадров в секунду].
const SHEET_FRAMES := 21
const SHEET_SCALE := 3.0
const ANIMS := {
	"idle": [[0, 1], 2.5],
	"run": [[2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13], 16.0],
	"jump": [[14], 1.0],
	"fall": [[15], 1.0],
	"attack": [[16, 17, 18, 19, 20], 20.0],
}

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
var _anim_time := 0.0
var _was_on_floor := true
var _land_squash := 0.0
var _ghost_timer := 0.0
var _sprite_shift := 0.0
var _slash: Polygon2D
var _anim := "idle"
var _anim_clock := 0.0
var _attack_anim := 0.0
var _use_sheet := false

var _visual: Node2D
var _body_rect: ColorRect
var _eye: ColorRect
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
	if sprite_sheet:
		set_sheet(sprite_sheet)
	elif sprite_texture:
		set_sprite(sprite_texture)

	# Дуга удара клинком (полумесяц).
	_slash = Polygon2D.new()
	var arc := PackedVector2Array()
	for i in 13:
		var a := lerpf(-1.2, 1.2, i / 12.0)
		arc.append(Vector2(cos(a), sin(a)) * 62.0)
	for i in 13:
		var a := lerpf(1.2, -1.2, i / 12.0)
		arc.append(Vector2(cos(a) * 40.0 + 6.0, sin(a) * 46.0))
	_slash.polygon = arc
	_slash.color = Color(0.95, 0.93, 0.88, 0.0)
	_slash.z_index = 5
	add_child(_slash)

	camera = Camera2D.new()
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 7.0
	# Камера чуть выше героя. Именно position, а не offset: offset сдвигает кадр уже после
	# ограничений, и земля с кольями уходила за нижний край экрана.
	camera.position = Vector2(0, -60)
	add_child(camera)
	camera.make_current()


## Подставить картинку героя вместо прямоугольников.
func set_sprite(texture: Texture2D) -> void:
	_sprite.texture = texture
	var h := float(texture.get_height())
	var scale_factor := SPRITE_HEIGHT / h
	_sprite.scale = Vector2(scale_factor, scale_factor)
	_sprite.position = Vector2(0, -h * scale_factor / 2.0 + 2.0)
	# Тело на рисунке смещено вправо от центра (сзади торчит клинок) — выравниваем.
	_sprite_shift = texture.get_width() * scale_factor * 0.12
	_sprite.visible = true
	for child in _visual.get_children():
		if child is ColorRect:
			child.visible = false


## Подставить лист кадров (пиксель-арт, без сглаживания).
func set_sheet(texture: Texture2D) -> void:
	_use_sheet = true
	_sprite.texture = texture
	_sprite.hframes = SHEET_FRAMES
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.scale = Vector2(SHEET_SCALE, SHEET_SCALE)
	var frame_h := float(texture.get_height())
	_sprite.position = Vector2(0, -frame_h * SHEET_SCALE / 2.0 + 4.0)
	_sprite_shift = 0.0
	_sprite.visible = true
	for child in _visual.get_children():
		if child is ColorRect:
			child.visible = false


func _play(anim_name: String, delta: float) -> void:
	if anim_name != _anim:
		_anim = anim_name
		_anim_clock = 0.0
	else:
		_anim_clock += delta
	var data: Array = ANIMS[_anim]
	var frames: Array = data[0]
	var i := int(_anim_clock * float(data[1]))
	# Удар не зацикливается: замах → удар → проводка → возврат.
	i = mini(i, frames.size() - 1) if _anim == "attack" else i % frames.size()
	var new_frame: int = frames[i]
	if new_frame != _sprite.frame and _anim == "run" and (new_frame == 2 or new_frame == 8) and is_on_floor():
		# Шаг: стопа касается земли.
		Sfx.play("step", 0.15)
		Fx.dust(global_position + Vector2(-facing * 10.0, 0), 3)
	_sprite.frame = new_frame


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
	_anim_time += delta
	_attack_anim -= delta
	if _use_sheet:
		_choose_anim(delta)
	_land_squash = maxf(_land_squash - delta * 4.0, 0.0)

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
		_ghost_timer -= delta
		if _ghost_timer <= 0.0:
			_ghost_timer = 0.035
			_spawn_ghost()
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
		Sfx.play("jump")
		_jump_buffer = 0.0
		_coyote = 0.0
	# Отпустил прыжок раньше — прыжок ниже.
	if Input.is_action_just_released("jump") and velocity.y < 0.0:
		velocity.y *= 0.5

	if Input.is_action_just_pressed("dash") and _dash_cd <= 0.0 and not _air_dash_used:
		_dash_time = DASH_TIME
		_dash_cd = DASH_COOLDOWN
		Sfx.play("dash")
		_ghost_timer = 0.0
		if not is_on_floor():
			_air_dash_used = true
		else:
			Fx.dust(global_position, 8)

	if Input.is_action_just_pressed("attack") and _attack_cd <= 0.0:
		_attack()
	if Input.is_action_just_pressed("use_heal"):
		Inventory.use_by_id(&"kumys")
	if Input.is_action_just_pressed("use_sanity"):
		Inventory.use_by_id(&"otvar")

	move_and_slide()
	# Приземление: присед и пыль.
	if is_on_floor() and not _was_on_floor:
		_land_squash = 1.0
		Fx.dust(global_position, 10)
		Sfx.play("land")
	_was_on_floor = is_on_floor()
	_update_visual()


## «Призрак» во время рывка — полупрозрачный след героя.
func _spawn_ghost() -> void:
	if not _sprite.visible:
		return
	var ghost := Sprite2D.new()
	ghost.texture = _sprite.texture
	ghost.hframes = _sprite.hframes
	ghost.frame = _sprite.frame
	ghost.texture_filter = _sprite.texture_filter
	ghost.scale = _sprite.scale * _visual.scale
	ghost.flip_h = _sprite.flip_h
	ghost.global_position = _sprite.global_position
	ghost.modulate = Color(0.75, 0.8, 1.0, 0.45)
	ghost.z_index = -1
	get_parent().add_child(ghost)
	var tween := ghost.create_tween()
	tween.tween_property(ghost, "modulate:a", 0.0, 0.25)
	tween.tween_callback(ghost.queue_free)


func _attack() -> void:
	_attack_cd = ATTACK_COOLDOWN
	_swing_time = 0.1
	_attack_anim = 0.25
	_anim = ""  # каждый удар начинается с замаха
	var params := PhysicsShapeQueryParameters2D.new()
	var shape := RectangleShape2D.new()
	shape.size = ATTACK_SIZE
	params.shape = shape
	params.transform = Transform2D(0.0, global_position + Vector2(facing * (ATTACK_SIZE.x / 2.0 + 8.0), -BODY_SIZE.y * 0.5))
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
			var target_pos: Vector2 = (target as Node2D).global_position + Vector2(0, -24)
			Fx.sparks(target_pos)
	Sfx.play("slash", 0.1)
	if not already.is_empty():
		Sfx.play("hit", 0.12)
		Fx.hitstop(0.045)
		Fx.shake(4.0, 0.12)
	_play_slash()
	attacked.emit()


func _choose_anim(delta: float) -> void:
	if _attack_anim > 0.0:
		_play("attack", delta)
	elif _dash_time > 0.0:
		_play("run", delta * 2.0)
	elif not is_on_floor():
		_play("jump" if velocity.y < 0.0 else "fall", delta)
	elif absf(velocity.x) > 20.0:
		_play("run", delta)
	else:
		_play("idle", delta)


func _play_slash() -> void:
	_slash.position = Vector2(facing * 34.0, -BODY_SIZE.y * 0.5)
	_slash.scale = Vector2(facing * 1.5, 1.5)
	_slash.rotation = -0.5 * facing
	_slash.color.a = 0.35  # основная дуга нарисована в кадрах
	var tween := create_tween().set_parallel()
	tween.tween_property(_slash, "rotation", 0.45 * facing, 0.12)
	tween.tween_property(_slash, "color:a", 0.0, 0.16)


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
	Sfx.play("hurt", 0.06)
	Fx.shake(7.0, 0.25)
	Fx.flash_red()


func is_invulnerable() -> bool:
	return _invuln > 0.0 or _dash_time > 0.0


func reset_state() -> void:
	velocity = Vector2.ZERO
	_dash_time = 0.0
	_invuln = 1.0


func _update_visual() -> void:
	_eye.position = Vector2(4 if facing > 0 else -9, -BODY_SIZE.y + 15)
	_sprite.flip_h = facing < 0
	_sprite.position.x = -_sprite_shift * facing

	# Процедурная «анимация» без кадров.
	var bob := 0.0
	var tilt := 0.0
	var sx := 1.0
	var sy := 1.0
	if _dash_time > 0.0:
		sx = 1.22
		sy = 0.86
		tilt = 0.08 * facing
	elif not is_on_floor():
		tilt = clampf(velocity.y / 1400.0, -0.2, 0.25) * facing * (0.4 if _use_sheet else 1.0)
		sy = 1.06 if velocity.y < 0.0 else 0.98
		sx = 1.0 / sy
	elif absf(velocity.x) > 20.0:
		if not _use_sheet:
			var phase := _anim_time * 15.0
			bob = -absf(sin(phase)) * 5.0
			tilt = 0.06 * facing + sin(phase) * 0.02
			sy = 1.0 + absf(sin(phase)) * 0.03
	elif not _use_sheet:
		sy = 1.0 + sin(_anim_time * 3.0) * 0.015
	sy -= _land_squash * 0.14
	sx += _land_squash * 0.12
	_visual.position = Vector2(0, bob)
	_visual.rotation = tilt
	_visual.scale = Vector2(sx, sy)

	# Мигание во время неуязвимости, полупрозрачность во время рывка.
	if _dash_time > 0.0:
		_visual.modulate = Color(1, 1, 1, 0.7)
	elif _invuln > 0.0:
		_visual.modulate = Color(1, 0.6, 0.6, 0.35 if int(_invuln * 14.0) % 2 == 0 else 1.0)
	else:
		_visual.modulate = Color.WHITE
