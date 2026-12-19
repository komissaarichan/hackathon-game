extends Area2D
## Предмет, лежащий на карте. Подойди и нажми E, чтобы подобрать.
## В инспекторе укажи item (файл из data/items/) и количество.

@export var item: ItemData
@export var count: int = 1

var _player_near := false

@onready var _sprite: Sprite2D = $Sprite
@onready var _placeholder: ColorRect = $Placeholder
@onready var _prompt: Label = $Prompt


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_prompt.visible = false
	_update_visual()


func _update_visual() -> void:
	if item == null:
		return
	# Если художник уже нарисовал иконку — показываем её, иначе цветной квадрат.
	if item.icon:
		_sprite.texture = item.icon
		_sprite.visible = true
		_placeholder.visible = false
	else:
		_sprite.visible = false
		_placeholder.visible = true
		_placeholder.color = item.placeholder_color
	var suffix := " ×%d" % count if count > 1 else ""
	_prompt.text = "[E] %s%s" % [item.display_name, suffix]


func _unhandled_input(event: InputEvent) -> void:
	if _player_near and item and event.is_action_pressed("interact"):
		Inventory.add_item(item, count)
		get_viewport().set_input_as_handled()
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_near = true
		_prompt.visible = true


func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_near = false
		_prompt.visible = false
