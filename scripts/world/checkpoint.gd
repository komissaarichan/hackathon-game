extends Area2D
## Контрольная точка — сэргэ (якутская коновязь). Здесь герой возродится после гибели.

signal activated

var _active := false
var _salama: Sprite2D
const POST_SCALE := 0.55


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false

	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(60, 120)
	shape.shape = rect
	shape.position = Vector2(0, -60)
	add_child(shape)

	# Резной столб: вариант навершия (кубок, лира, рога) зависит от места.
	var variant := int(absf(global_position.x) / 37.0) % 3
	var tex: Texture2D = load("res://assets/props/serge_%d.png" % variant)
	var post := Sprite2D.new()
	post.texture = tex
	post.scale = Vector2(POST_SCALE, POST_SCALE)
	post.position = Vector2(0, -tex.get_height() * POST_SCALE / 2.0)
	post.z_index = -4
	post.modulate = Color(0.62, 0.62, 0.64)  # в тон туману
	add_child(post)
	# Салама — ленты, которые повязывают на сэргэ. Появляются, когда игра сохранена.
	_salama = Sprite2D.new()
	_salama.texture = load("res://assets/props/salama.png")
	_salama.scale = Vector2(0.95, 0.95)
	_salama.position = Vector2(0, -tex.get_height() * POST_SCALE + 160.0 * POST_SCALE + 26.0)
	_salama.z_index = -3
	_salama.modulate.a = 0.0
	add_child(_salama)

	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and not _active:
		_active = true
		create_tween().tween_property(_salama, "modulate:a", 1.0, 0.6)
		GameState.set_checkpoint(global_position)
		Sfx.play("checkpoint", 0.0)
		Inventory.message.emit("Игра сохранена")
		activated.emit()
