extends CharacterBody2D
## Порождение Нижнего мира — рядовой враг.
## Обходит свой участок взад-вперёд (patrol_distance в обе стороны от точки появления),
## разворачивается у обрывов и стен. Заметив героя — бежит к нему, но не стоит
## у края пропасти: если герой за обрывом или ушёл далеко, возвращается к обходу.
## Касание ранит тело и разум.

signal died

const PickupScript = preload("res://scripts/pickup.gd")

@export var max_hp := 36
@export var patrol_speed := 60.0
@export var chase_speed := 125.0
@export var sight_range := 280.0
## Насколько далеко от точки появления враг уходит в каждую сторону.
@export var patrol_distance := 170.0
## Короткая остановка при развороте, чтобы обход выглядел живым.
@export var turn_pause := 0.35
@export var contact_damage := 10
@export var contact_sanity := 6.0
@export var body_color := Color("#2b2433")
@export var drop_item: ItemData
@export var sprite_texture: Texture2D

const GRAVITY := 1300.0
## Примерно половина роста героя (герой ~155 px).
const SIZE := Vector2(72, 60)

var hp := 0
var dir := -1
var _sprite: Sprite2D
var _chasing := false
var _anim_t := 0.0
var _blink_in := randf_range(1.5, 4.0)
var _blink_left := 0.0
const SHEET_FRAME_W := 48
var _flash := 0.0
var _stun := 0.0
var _dead := false
var _home_x := 0.0
var _pause := 0.0
var _ignore_player := 0.0
var _visual: Node2D
var _hurtbox: Area2D


func _ready() -> void:
	hp = max_hp
	_home_x = global_position.x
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
		var sprite := Sprite2D.new()
		sprite.texture = sprite_texture
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		# Лист из 3 кадров (рисунки ежа-существа): шаг, шаг с открытой пастью, профиль.
		# Лист: 0-1 шаг, 2 профиль, 3-4 те же шаги с закрытым глазом (моргание).
		if sprite_texture.get_width() >= sprite_texture.get_height() * 2:
			sprite.hframes = int(round(sprite_texture.get_width() / float(SHEET_FRAME_W)))
		var s := (SIZE.y + 24.0) / float(sprite_texture.get_height())
		sprite.scale = Vector2(s, s)
		sprite.position = Vector2(0, -(SIZE.y + 24.0) / 2.0)
		_visual.add_child(sprite)
		_sprite = sprite
	else:
		var body := ColorRect.new()
		body.size = SIZE
		body.position = Vector2(-SIZE.x / 2.0, -SIZE.y)
		body.color = body_color
		body.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_visual.add_child(body)
		# Колючки на спине.
		for i in 6:
			var spike := ColorRect.new()
			spike.size = Vector2(9, 18)
			spike.position = Vector2(-SIZE.x / 2.0 + 6 + i * 11, -SIZE.y - 14 + (i % 2) * 5)
			spike.color = body_color.darkened(0.3)
			spike.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_visual.add_child(spike)
		var eye := ColorRect.new()
		eye.name = "Eye"
		eye.size = Vector2(12, 12)
		eye.position = Vector2(-SIZE.x / 2.0 + 8, -SIZE.y + 14)
		eye.color = Color("#d9412b")
		eye.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_visual.add_child(eye)

	# Зона касания — ранит героя.
	_hurtbox = Area2D.new()
	_hurtbox.collision_layer = 0
	_hurtbox.collision_mask = 2
	var hshape := CollisionShape2D.new()
	var hrect := RectangleShape2D.new()
	hrect.size = SIZE + Vector2(6, 4)
	hshape.shape = hrect
	hshape.position = Vector2(0, -SIZE.y / 2.0)
	_hurtbox.add_child(hshape)
	add_child(_hurtbox)


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_flash -= delta
	_stun -= delta
	velocity.y = minf(velocity.y + GRAVITY * delta, 900.0)

	_ignore_player -= delta
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if _stun > 0.0:
		velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
	elif player and not GameState.is_dead and _ignore_player <= 0.0 \
			and _can_see(player) and _within_leash(player.global_position.x):
		_pause = 0.0
		if not _chasing:
			_chasing = true
			Sfx.play("creature_growl", 0.15)
		dir = 1 if player.global_position.x > global_position.x else -1
		if _edge_ahead() or is_on_wall():
			# Герой за обрывом — не ждём у края, а разворачиваемся и продолжаем обход.
			_ignore_player = 1.5
			dir = -dir
			velocity.x = dir * patrol_speed
		else:
			velocity.x = dir * chase_speed
	else:
		_chasing = false
		_patrol(delta)

	move_and_slide()

	for body in _hurtbox.get_overlapping_bodies():
		if body.is_in_group("player") and body.has_method("take_damage"):
			body.call("take_damage", contact_damage, contact_sanity, global_position.x)

	_visual.scale.x = -1.0 if dir > 0 else 1.0
	_animate(delta)
	_visual.modulate = Color(2, 2, 2) if _flash > 0.0 else Color.WHITE


func _patrol(delta: float) -> void:
	if _pause > 0.0:
		_pause -= delta
		velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
		return
	var x := global_position.x
	var too_far := (dir > 0 and x > _home_x + patrol_distance) or (dir < 0 and x < _home_x - patrol_distance)
	if too_far or _edge_ahead() or is_on_wall():
		dir = -dir
		_pause = turn_pause
		velocity.x = 0.0
		return
	velocity.x = dir * patrol_speed


func _within_leash(player_x: float) -> bool:
	return absf(player_x - _home_x) < patrol_distance + 140.0


func _can_see(player: Node2D) -> bool:
	var d := player.global_position - global_position
	return absf(d.x) < sight_range and absf(d.y) < 90.0


## Есть ли впереди обрыв — чтобы враг не падал в пропасть.
func _edge_ahead() -> bool:
	if not is_on_floor():
		return false
	var from := global_position + Vector2(dir * (SIZE.x / 2.0 + 4.0), -4.0)
	var query := PhysicsRayQueryParameters2D.create(from, from + Vector2(0, 24), 1)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func take_hit(damage: int, from_dir: int) -> void:
	if _dead:
		return
	hp -= damage
	_flash = 0.12
	_stun = 0.25
	velocity = Vector2(from_dir * 260.0, -160.0)
	if hp <= 0:
		_die()


func _die() -> void:
	_dead = true
	Sfx.play("creature_die", 0.1)
	Fx.sparks(global_position + Vector2(0, -15), Color(0.4, 0.2, 0.5), 20)
	GameState.killed += 1
	died.emit()
	if drop_item:
		var pickup := PickupScript.new()
		pickup.item = drop_item
		pickup.global_position = global_position
		get_parent().call_deferred("add_child", pickup)
	var tween := create_tween()
	tween.tween_property(self, "modulate", Color(1, 1, 1, 0), 0.35)
	tween.tween_callback(queue_free)
	collision_layer = 0


## Лист (16 кадров): 0-5 шаг, 6-11 шаг с закрытым глазом, 12 стоит, 13-14 бросок, 15 отпрянул.
func _animate(delta: float) -> void:
	if _sprite == null or _sprite.hframes < 3:
		return
	var base_y := -(SIZE.y + 24.0) / 2.0
	var full := _sprite.hframes >= 16
	var speed := absf(velocity.x)
	_blink_in -= delta
	if _blink_in <= 0.0:
		_blink_left = 0.14
		_blink_in = randf_range(2.0, 4.5)
	_blink_left -= delta
	var blink := _blink_left > 0.0
	if not full:
		# Старый лист из 5 кадров.
		if speed < 5.0:
			_sprite.frame = 2
			return
		_anim_t += delta * (9.0 if speed > patrol_speed + 5.0 else 5.0)
		_sprite.frame = int(_anim_t) % 2 + (3 if blink and _sprite.hframes >= 5 else 0)
		return
	_sprite.position.y = base_y
	if _flash > 0.0:
		_sprite.frame = 15
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if _chasing and player and global_position.distance_to(player.global_position) < 110.0:
		# Вплотную к герою — щёлкает пастью.
		_anim_t += delta * 8.0
		_sprite.frame = 13 + int(_anim_t) % 2
		return
	if speed < 5.0:
		_anim_t += delta * 2.0
		_sprite.frame = 12
		# Дышит: едва заметно.
		_sprite.position.y = base_y - absf(sin(_anim_t)) * 1.5
		return
	_anim_t += delta * (14.0 if speed > patrol_speed + 5.0 else 8.0)
	_sprite.frame = int(_anim_t) % 6 + (6 if blink else 0)
