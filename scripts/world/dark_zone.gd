extends Area2D
## Тёмная зона: пока герой внутри, его рассудок тает.
## drain_per_second — сколько рассудка теряется в секунду.

@export var size := Vector2(400, 400)
@export var drain_per_second := 5.0
## Насколько затемнять область (0 — невидимая зона, 1 — чёрная).
@export var darkness := 0.45

var _player_inside := false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false

	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	shape.position = Vector2(size.x / 2.0, -size.y / 2.0)
	add_child(shape)

	if darkness > 0.0:
		var shade := ColorRect.new()
		shade.size = size
		shade.position = Vector2(0, -size.y)
		shade.color = Color(0.02, 0.0, 0.04, darkness)
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shade.z_index = 4
		add_child(shade)

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_inside = true


func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_inside = false


func _physics_process(delta: float) -> void:
	if _player_inside and not GameState.is_dead:
		GameState.sanity -= drain_per_second * delta
