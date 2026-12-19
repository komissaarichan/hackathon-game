extends Area2D
## Припас на земле (кумыс, отвар). Подбирается сам, когда герой касается его.
## Собирается из кода, поэтому сцена не нужна: level.gd создаёт его через new().

@export var item: ItemData
@export var count: int = 1
## Выпить сразу при подборе (бутылка на столе в бою со старухой).
@export var auto_use := false

var _visual: Node2D
var _time := 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 18.0
	shape.shape = circle
	shape.position = Vector2(0, -14)
	add_child(shape)

	_visual = Node2D.new()
	_visual.position = Vector2(0, -14)
	add_child(_visual)

	if item and item.icon:
		var sprite := Sprite2D.new()
		sprite.texture = item.icon
		var s := 26.0 / maxf(item.icon.get_width(), item.icon.get_height())
		sprite.scale = Vector2(s, s)
		_visual.add_child(sprite)
	else:
		# Светящийся «огонёк» — по концепт-документу расходники должны быть заметны.
		var glow := ColorRect.new()
		glow.size = Vector2(26, 26)
		glow.position = Vector2(-13, -13)
		glow.color = Color(item.placeholder_color if item else Color.WHITE, 0.25)
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_visual.add_child(glow)
		var flask := ColorRect.new()
		flask.size = Vector2(12, 16)
		flask.position = Vector2(-6, -8)
		flask.color = item.placeholder_color if item else Color.WHITE
		flask.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_visual.add_child(flask)

	# Мягкое свечение, чтобы припасы было видно в темноте леса.
	var glow := Sprite2D.new()
	glow.texture = preload("res://assets/tiles/glow.png")
	glow.scale = Vector2(1.3, 1.3)
	glow.modulate = Color(item.placeholder_color if item else Color.WHITE, 0.6)
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = mat
	_visual.add_child(glow)

	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_time += delta
	_visual.position.y = -14.0 + sin(_time * 3.0) * 4.0


func _on_body_entered(body: Node2D) -> void:
	if item and body.is_in_group("player") and not GameState.is_dead:
		Inventory.add_item(item, count)
		Sfx.play("pickup", 0.03)
		if auto_use:
			Inventory.use_by_id(item.id)
		queue_free()
