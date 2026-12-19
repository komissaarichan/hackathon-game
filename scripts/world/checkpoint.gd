extends Area2D
## Контрольная точка — сэргэ (якутская коновязь). Здесь герой возродится после гибели.

signal activated

var _active := false
var _top: ColorRect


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

	var post := ColorRect.new()
	post.size = Vector2(10, 90)
	post.position = Vector2(-5, -90)
	post.color = Color("#5b4636")
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(post)
	for i in 3:
		var ring := ColorRect.new()
		ring.size = Vector2(16, 4)
		ring.position = Vector2(-8, -80 + i * 12)
		ring.color = Color("#3d2f25")
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(ring)
	_top = ColorRect.new()
	_top.size = Vector2(14, 10)
	_top.position = Vector2(-7, -100)
	_top.color = Color("#5b4636")
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_top)

	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and not _active:
		_active = true
		_top.color = Color("#e8b85a")
		GameState.set_checkpoint(global_position)
		Sfx.play("checkpoint", 0.0)
		Inventory.message.emit("Сэргэ: здесь ты вернёшься, если падёшь.")
		activated.emit()
