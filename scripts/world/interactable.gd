extends Area2D
## Объект, с которым можно поговорить или осмотреть (могила деда, знаки).
## Подойди и нажми E — откроется диалог со строками из lines.

signal interacted

@export var prompt_text := "[E] Осмотреть"
@export var lines: Array[String] = []
@export var size := Vector2(80, 100)
@export var once := false

var _player_near := false
var _used := false
var _prompt: Label


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false

	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	shape.position = Vector2(0, -size.y / 2.0)
	add_child(shape)

	_prompt = Label.new()
	_prompt.text = prompt_text
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.size = Vector2(200, 24)
	_prompt.position = Vector2(-100, -size.y - 30)
	_prompt.add_theme_color_override("font_outline_color", Color.BLACK)
	_prompt.add_theme_constant_override("outline_size", 5)
	_prompt.z_index = 20
	_prompt.visible = false
	add_child(_prompt)

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_near = true
		_update_prompt()


func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_near = false
		_update_prompt()


func _update_prompt() -> void:
	_prompt.visible = _player_near and not (once and _used)


func _unhandled_input(event: InputEvent) -> void:
	if not _player_near or (once and _used) or GameState.is_dead:
		return
	if event.is_action_pressed("interact") and interact():
		get_viewport().set_input_as_handled()


## Взаимодействие (E). Возвращает true, если что-то произошло.
func interact() -> bool:
	var box = get_tree().get_first_node_in_group("dialogue")
	if box and box.is_open():
		return false
	if not lines.is_empty():
		if box == null:
			return false
		box.show_lines(lines)
	_used = true
	_update_prompt()
	interacted.emit()
	return true
