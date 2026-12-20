extends CharacterBody2D
## Карга — босс демоверсии, обезумевшая хозяйка хижины.
## Атаки: удар когтями вблизи (бьёт и по здоровью, и по рассудку)
## и прыжок издалека с ударной волной при приземлении.
## На половине здоровья злеет: быстрее двигается и короче замахивается.
## Когда рассудок Гякана ниже 50%, Карга выглядит страшнее (второй облик).

signal health_changed(hp: int, max_hp: int)
signal died

enum State { IDLE, CHASE, CLAW_WINDUP, CLAW, LEAP_WINDUP, LEAP, RECOVER, DEAD }

@export var max_hp := 240
@export var sprite_texture: Texture2D
## Страшный облик, который видит Гякан при низком рассудке (необязательно).
@export var scary_texture: Texture2D

const GRAVITY := 1300.0
const SIZE := Vector2(84, 175)
## Высота рисунка Карги на экране.
const SPRITE_HEIGHT := 250.0
const CLAW_RANGE := 135.0
const CLAW_SIZE := Vector2(130, 110)
const CLAW_DAMAGE := 14
const CLAW_SANITY := 12.0
const SHOCK_SIZE := Vector2(220, 40)
const SHOCK_DAMAGE := 12
const SHOCK_SANITY := 10.0
const CONTACT_DAMAGE := 6
const CONTACT_SANITY := 3.0
const PLAYER_MASK := 2

var hp := 0
var state := State.IDLE
var facing := -1
var _timer := 0.0
var _leap_cd := 2.0
var _flash := 0.0
var _visual: Node2D
var _claw_fx: ColorRect
var _shock_fx: ColorRect
var _body_rect: ColorRect
var _hair: ColorRect
var _eye: ColorRect
var _claw_rect: ColorRect
var _sprite: Sprite2D
var _scary_shown := false
var _base_scale := Vector2.ONE


func _ready() -> void:
	hp = max_hp
	collision_layer = 4
	collision_mask = 1

	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = SIZE
	shape.shape = rect
	shape.position = Vector2(0, -SIZE.y / 2.0)
	add_child(shape)

	_visual = Node2D.new()
	add_child(_visual)
	if sprite_texture:
		_sprite = Sprite2D.new()
		_visual.add_child(_sprite)
		_set_texture(sprite_texture)
	else:
		_body_rect = _rect(_visual, SIZE, Vector2(-SIZE.x / 2.0, -SIZE.y), Color("#4a3b4f"))
		_hair = _rect(_visual, Vector2(60, 30), Vector2(-30, -SIZE.y - 6), Color("#8d8a86"))  # седые космы
		_eye = _rect(_visual, Vector2(8, 6), Vector2(-20, -SIZE.y + 22), Color("#f2d16b"))  # глаз
		_claw_rect = _rect(_visual, Vector2(18, 8), Vector2(-SIZE.x / 2.0 - 14, -40), Color("#2a2028"))  # когтистая лапа

	_claw_fx = _rect(self, CLAW_SIZE, Vector2.ZERO, Color(0.85, 0.2, 0.25, 0.55))
	_claw_fx.visible = false
	_shock_fx = _rect(self, SHOCK_SIZE, Vector2(-SHOCK_SIZE.x / 2.0, -SHOCK_SIZE.y), Color(0.55, 0.3, 0.7, 0.5))
	_shock_fx.visible = false


## Лист анимации Карги (16 кадров): 0-3 дыхание, 4-9 шаг, 10 замах, 11-12 удар,
## 13 присед перед прыжком, 14 прыжок, 15 оседает. Кадр выше тела на запас сверху.
const SHEET_FRAMES := 16
const SHEET_BODY_PART := 340.0 / 390.0
var _anim_t := 0.0
var _sheet := false


func _set_texture(texture: Texture2D) -> void:
	_sprite.texture = texture
	# Маленькие картинки — пиксель-арт: увеличиваем без сглаживания.
	if texture.get_height() < 128:
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sheet = texture.get_width() > texture.get_height() * 6
	if _sheet:
		_sprite.hframes = SHEET_FRAMES
		var fh := float(texture.get_height())
		var k := SPRITE_HEIGHT / (fh * SHEET_BODY_PART)
		_base_scale = Vector2(k, k)
		_sprite.scale = _base_scale
		_sprite.position = Vector2(0, -fh * k / 2.0 + 6.0)
		return
	_sprite.hframes = 1
	var s := SPRITE_HEIGHT / float(texture.get_height())
	_base_scale = Vector2(s, s)
	_sprite.scale = _base_scale
	_sprite.position = Vector2(0, -SPRITE_HEIGHT / 2.0 + 6.0)


## Второй облик: чем ниже рассудок героя, тем страшнее он видит Каргу.
func _update_scary() -> void:
	var scary := GameState.is_low_sanity()
	if scary == _scary_shown:
		return
	_scary_shown = scary
	if _sprite:
		if scary_texture:
			_set_texture(scary_texture if scary else sprite_texture)
		else:
			_sprite.self_modulate = Color(1.0, 0.55, 0.6) if scary else Color.WHITE
		# Страшный облик ещё и крупнее.
		var grow := create_tween()
		grow.tween_property(_sprite, "scale", _base_scale * (1.1 if scary else 1.0), 0.4)
		return
	if scary:
		_body_rect.color = Color("#24121f")
		_hair.size = Vector2(84, 46)
		_hair.position = Vector2(-42, -SIZE.y - 22)
		_hair.color = Color("#3d3a40")
		_eye.size = Vector2(16, 12)
		_eye.position = Vector2(-24, -SIZE.y + 18)
		_eye.color = Color("#ff2b2b")
		_claw_rect.size = Vector2(34, 10)
		_claw_rect.position = Vector2(-SIZE.x / 2.0 - 30, -42)
		_claw_rect.color = Color("#0d070b")
	else:
		_body_rect.color = Color("#4a3b4f")
		_hair.size = Vector2(60, 30)
		_hair.position = Vector2(-30, -SIZE.y - 6)
		_hair.color = Color("#8d8a86")
		_eye.size = Vector2(8, 6)
		_eye.position = Vector2(-20, -SIZE.y + 22)
		_eye.color = Color("#f2d16b")
		_claw_rect.size = Vector2(18, 8)
		_claw_rect.position = Vector2(-SIZE.x / 2.0 - 14, -40)
		_claw_rect.color = Color("#2a2028")


func _rect(parent: Node, size: Vector2, pos: Vector2, color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.size = size
	r.position = pos
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r


## Начать бой (вызывается уровнем, когда герой входит на арену).
func activate() -> void:
	if state == State.IDLE:
		state = State.CHASE
		Sfx.play("boss_roar", 0.0)
		health_changed.emit(hp, max_hp)


func is_enraged() -> bool:
	return hp * 2 <= max_hp


func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return
	_flash -= delta
	_leap_cd -= delta
	velocity.y = minf(velocity.y + GRAVITY * delta, 1000.0)

	var player := get_tree().get_first_node_in_group("player") as Node2D
	if state == State.IDLE or player == null or GameState.is_dead:
		velocity.x = move_toward(velocity.x, 0.0, 1200.0 * delta)
		move_and_slide()
		_update_visual()
		return

	var dx := player.global_position.x - global_position.x
	var speed_mult := 1.35 if is_enraged() else 1.0

	match state:
		State.CHASE:
			facing = 1 if dx > 0.0 else -1
			velocity.x = facing * 115.0 * speed_mult
			if absf(dx) < CLAW_RANGE:
				_start(State.CLAW_WINDUP, 0.38 if is_enraged() else 0.55)
			elif absf(dx) > 260.0 and _leap_cd <= 0.0 and is_on_floor():
				_start(State.LEAP_WINDUP, 0.45)
		State.CLAW_WINDUP:
			velocity.x = move_toward(velocity.x, 0.0, 2000.0 * delta)
			_timer -= delta
			if _timer <= 0.0:
				_start(State.CLAW, 0.15)
				Sfx.play("claw", 0.1)
				_claw_hit()
		State.CLAW:
			velocity.x = facing * 60.0
			_timer -= delta
			if _timer <= 0.0:
				_start(State.RECOVER, 0.55 if is_enraged() else 0.8)
		State.LEAP_WINDUP:
			velocity.x = 0.0
			facing = 1 if dx > 0.0 else -1
			_timer -= delta
			if _timer <= 0.0:
				# Прыжок с расчётом приземлиться рядом с героем (полёт ~0.9 с).
				velocity = Vector2(clampf(dx / 0.9, -460.0, 460.0), -585.0)
				_start(State.LEAP, 0.2)
		State.LEAP:
			_timer -= delta
			if _timer <= 0.0 and is_on_floor():
				Sfx.play("shock", 0.05)
				_shock_hit()
				_leap_cd = 3.0 if is_enraged() else 4.5
				_start(State.RECOVER, 0.9)
		State.RECOVER:
			velocity.x = move_toward(velocity.x, 0.0, 1500.0 * delta)
			_timer -= delta
			if _timer <= 0.0:
				_start(State.CHASE, 0.0)

	move_and_slide()

	# Касание тела Карги тоже опасно, но слабее ударов.
	if state != State.RECOVER:
		_hit_box(Vector2(0, -SIZE.y / 2.0), SIZE + Vector2(4, 0), CONTACT_DAMAGE, CONTACT_SANITY)

	_update_visual()


func _start(new_state: State, time: float) -> void:
	state = new_state
	_timer = time


func _claw_hit() -> void:
	Fx.shake(3.0, 0.1)
	var center := Vector2(facing * (SIZE.x / 2.0 + CLAW_SIZE.x / 2.0 - 10.0), -SIZE.y / 2.0)
	_claw_fx.position = center - CLAW_SIZE / 2.0
	_claw_fx.visible = true
	get_tree().create_timer(0.15).timeout.connect(func(): _claw_fx.visible = false)
	_hit_box(center, CLAW_SIZE, CLAW_DAMAGE, CLAW_SANITY)


func _shock_hit() -> void:
	Fx.shake(10.0, 0.3)
	Fx.dust(global_position + Vector2(-50, 0), 12)
	Fx.dust(global_position + Vector2(50, 0), 12)
	_shock_fx.visible = true
	get_tree().create_timer(0.2).timeout.connect(func(): _shock_fx.visible = false)
	_hit_box(Vector2(0, -SHOCK_SIZE.y / 2.0), SHOCK_SIZE, SHOCK_DAMAGE, SHOCK_SANITY)


func _hit_box(local_center: Vector2, size: Vector2, damage: int, sanity: float) -> void:
	var params := PhysicsShapeQueryParameters2D.new()
	var shape := RectangleShape2D.new()
	shape.size = size
	params.shape = shape
	params.transform = Transform2D(0.0, global_position + local_center)
	params.collision_mask = PLAYER_MASK
	for hit in get_world_2d().direct_space_state.intersect_shape(params, 4):
		var target: Object = hit.collider
		if target.has_method("take_damage"):
			target.call("take_damage", damage, sanity, global_position.x)


func take_hit(damage: int, from_dir: int) -> void:
	if state == State.DEAD:
		return
	if state == State.IDLE:
		activate()
	var was_enraged := is_enraged()
	hp = maxi(hp - damage, 0)
	if not was_enraged and is_enraged() and hp > 0:
		Sfx.play("boss_roar", 0.0, 2.0)  # ярость на половине здоровья
	_flash = 0.1
	Fx.sparks(global_position + Vector2(0, -SIZE.y * 0.6), Color(0.85, 0.15, 0.2), 18)
	health_changed.emit(hp, max_hp)
	# Лёгкое отбрасывание, только когда Карга не в прыжке.
	if state != State.LEAP:
		velocity.x = from_dir * 90.0
	if hp == 0:
		_die()


func _die() -> void:
	state = State.DEAD
	Sfx.play("boss_roar", 0.0)
	Sfx.stop_music(2.5)
	Fx.shake(12.0, 0.5)
	Fx.hitstop(0.25)
	collision_layer = 0
	GameState.killed += 1
	GameState.boss_defeated = true
	died.emit()
	var tween := create_tween()
	tween.tween_property(self, "modulate", Color(0.4, 0.1, 0.3, 0.0), 1.2)


func _update_visual() -> void:
	_update_scary()
	_animate()
	_visual.scale.x = -1.0 if facing > 0 else 1.0
	var color := Color.WHITE
	if is_enraged():
		color = Color(1.25, 0.8, 0.8)
	if state == State.CLAW_WINDUP or state == State.LEAP_WINDUP:
		# Замах: Карга мигает — сигнал игроку, что пора уклоняться.
		color = Color(1.8, 0.6, 0.6) if int(_timer * 20.0) % 2 == 0 else color
	if _flash > 0.0:
		color = Color(2.2, 2.2, 2.2)
	_visual.modulate = color


func _animate() -> void:
	if not _sheet or _sprite == null:
		return
	var dt := get_physics_process_delta_time()
	_anim_t += dt
	var f := 0
	match state:
		State.CLAW_WINDUP:
			f = 10
		State.CLAW:
			f = 11 if _timer > 0.07 else 12
		State.LEAP_WINDUP:
			f = 13
		State.LEAP:
			f = 14
		State.RECOVER:
			f = 15 if _timer > 0.35 else int(_anim_t * 5.0) % 4
		State.DEAD:
			f = 15
		_:
			if absf(velocity.x) > 10.0:
				f = 4 + int(_anim_t * (13.0 if is_enraged() else 9.0)) % 6
			else:
				f = int(_anim_t * 4.0) % 4
	_sprite.frame = f
