extends CanvasLayer
## Экраны поверх уровня: пауза (Esc), поражение и финал демоверсии.

const UiStyle = preload("res://scripts/ui/ui_style.gd")

const Story = preload("res://scripts/data/story.gd")

signal respawn_requested

var _dim: ColorRect
var _box: VBoxContainer
var _title: Label
var _text: Label
var _buttons: VBoxContainer
var _mode := ""


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS

	_dim = ColorRect.new()
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.color = Color(0.02, 0.01, 0.02, 0.8)
	add_child(_dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.add_child(center)

	_box = VBoxContainer.new()
	_box.custom_minimum_size = Vector2(560, 0)
	_box.add_theme_constant_override("separation", 18)
	center.add_child(_box)

	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 40)
	_title.add_theme_font_override("font", preload("res://assets/fonts/ruslan.ttf"))
	_box.add_child(_title)

	_text = Label.new()
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_font_size_override("font_size", 19)
	_box.add_child(_text)

	_buttons = VBoxContainer.new()
	_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_buttons.add_theme_constant_override("separation", 10)
	_box.add_child(_buttons)

	_dim.visible = false
	GameState.player_died.connect(_on_player_died)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("pause"):
		return
	if _mode == "pause":
		get_viewport().set_input_as_handled()
		_close()
	elif _mode == "" and not get_tree().paused and not GameState.is_dead:
		get_viewport().set_input_as_handled()
		show_pause()


func show_pause() -> void:
	_open("pause", "Пауза", "")
	_add_button("Продолжить", _close)
	_add_button("Начать с последнего сэргэ", _on_respawn)
	_add_button("В главное меню", _to_menu)


## Финал: экран медленно темнеет, появляется надпись «Это было лишь начало...».
## Тёмный, а не белый фон — вокруг Гякана мрак, его беды только начинаются.
func show_ending() -> void:
	_open("ending", Story.ENDING_TEXT, "")
	_dim.color = Color(0, 0, 0, 0)
	_title.modulate.a = 0.0
	_title.add_theme_font_size_override("font_size", 44)
	_title.add_theme_font_override("font", preload("res://assets/fonts/ruslan.ttf"))
	var tween := create_tween()
	tween.tween_property(_dim, "color:a", 1.0, 2.5)
	tween.tween_property(_title, "modulate:a", 1.0, 2.0)
	tween.tween_interval(2.5)
	tween.tween_callback(_show_ending_stats)


func _show_ending_stats() -> void:
	var minutes := int(GameState.play_time) / 60
	var seconds := int(GameState.play_time) % 60
	_text.text = "Конец демоверсии\n\nВремя: %d:%02d     Повержено врагов: %d" % [minutes, seconds, GameState.killed]
	_text.modulate = Color(1, 1, 1, 0.6)
	_text.visible = true
	_add_button("В главное меню", _to_menu)


func _on_player_died(reason: String) -> void:
	# Небольшая задержка, чтобы игрок увидел, что произошло.
	await get_tree().create_timer(0.8, true, false, true).timeout
	_open("death", "Конец пути", reason)
	_add_button("Возродиться у сэргэ", _on_respawn)
	_add_button("В главное меню", _to_menu)


func _open(mode: String, title: String, text: String) -> void:
	_mode = mode
	_dim.color = Color(0.02, 0.01, 0.02, 0.8)
	_title.modulate.a = 1.0
	_title.add_theme_font_size_override("font_size", 40)
	_title.add_theme_font_override("font", preload("res://assets/fonts/ruslan.ttf"))
	_text.modulate = Color.WHITE
	_title.text = title
	_text.text = text
	_text.visible = text != ""
	for child in _buttons.get_children():
		child.queue_free()
	_dim.visible = true
	get_tree().paused = true


func _add_button(text: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(320, 44)
	button.add_theme_font_size_override("font_size", 20)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UiStyle.button(button)
	button.pressed.connect(callback)
	_buttons.add_child(button)
	if _buttons.get_child_count() == 1:
		button.call_deferred("grab_focus")


func _close() -> void:
	_mode = ""
	_dim.visible = false
	get_tree().paused = false


func _on_respawn() -> void:
	_close()
	respawn_requested.emit()


func _to_menu() -> void:
	_mode = ""
	GameState.go_to(GameState.SCENE_MENU)
