extends CharacterBody2D
## Порождение Нижнего мира — рядовой враг.
## Ходит взад-вперёд, замечает героя и бежит к нему. Касание ранит тело и разум.

signal died

const PickupScript = preload("res://scripts/pickup.gd")

@export var max_hp := 36
@export var patrol_speed := 60.0
@export var chase_speed := 125.0
@export var sight_range := 280.0
@export var contact_damage := 10
@export var contact_sanity := 6.0
@export var body_color := Color("#2b2433")
@export var drop_item: ItemData
@export var sprite_texture: Texture2D

const GRAVITY := 1300.0
const SIZE := Vector2(36, 30)

var hp := 0
var dir := -1
var _flash := 0.0
var _stun := 0.0
var _dead := false
var _visual: Node2D
var _hurtbox: Area2D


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
		var sprite := Sprite2D.new()
		sprite.texture = sprite_texture
		var s := (SIZE.y + 16.0) / float(sprite_texture.get_height())
		sprite.scale = Vector2(s, s)
		sprite.position = Vector2(0, -(SIZE.y + 16.0) / 2.0)
		_visual.add_child(sprite)
	else:
		var body := ColorRect.new()
		body.size = SIZE
		body.position = Vector2(-SIZE.x / 2.0, -SIZE.y)
		body.color = body_color
		body.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_visual.add_child(body)
		# Колючки на спине.
		for i in 4:
			var spike := ColorRect.new()
			spike.size = Vector2(6, 10)
			spike.position = Vector2(-14 + i * 8, -SIZE.y - 8)
			spike.color = body_color.darkened(0.3)
			spike.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_visual.add_child(spike)
		var eye := ColorRect.new()
		eye.name = "Eye"
		eye.size = Vector2(7, 7)
		eye.position = Vector2(-14, -22)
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

	var player := get_tree().get_first_node_in_group("player") as Node2D
	if _stun > 0.0:
		velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
	elif player and not GameState.is_dead and _can_see(player):
		dir = 1 if player.global_position.x > global_position.x else -1
		velocity.x = dir * chase_speed
		if _edge_ahead():
			velocity.x = 0.0
	else:
		if _edge_ahead() or is_on_wall():
			dir = -dir
		velocity.x = dir * patrol_speed

	move_and_slide()

	for body in _hurtbox.get_overlapping_bodies():
		if body.is_in_group("player") and body.has_method("take_damage"):
			body.call("take_damage", contact_damage, contact_sanity, global_position.x)

	_visual.scale.x = -1.0 if dir > 0 else 1.0
	_visual.modulate = Color(2, 2, 2) if _flash > 0.0 else Color.WHITE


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
