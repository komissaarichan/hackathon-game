extends Control
## Пролог: легенда о двух боотурах. Текст появляется по одному экрану.
## Дальше — Пробел / Enter / клик. Esc — пропустить.

const Story = preload("res://scripts/data/story.gd")
const TITLE_ART := preload("res://assets/ui/title.png")

var _label: Label
var _index := -1
var _busy := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var black := ColorRect.new()
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.color = Color.BLACK
	add_child(black)

	# Обложка едва проступает сквозь темноту.
	var art := TextureRect.new()
	art.texture = TITLE_ART
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.modulate = Color(1, 1, 1, 0.12)
	add_child(art)

	_label = Label.new()
	_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_label.offset_left = -420
	_label.offset_right = 420
	_label.offset_top = -120
	_label.offset_bottom = 120
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_font_size_override("font_size", 26)
	_label.add_theme_color_override("font_color", Color(0.88, 0.84, 0.76))
	_label.modulate.a = 0.0
	add_child(_label)

	var hint := Label.new()
	hint.text = "Пробел — дальше     Esc — пропустить"
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	hint.offset_left = -380
	hint.offset_top = -40
	hint.offset_right = -20
	hint.offset_bottom = -12
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.modulate = Color(1, 1, 1, 0.4)
	add_child(hint)

	_next()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		_finish()
	elif event.is_action_pressed("jump") or event.is_action_pressed("ui_accept") \
			or event.is_action_pressed("interact") or _is_click(event):
		_next()


func _next() -> void:
	if _busy:
		return
	_busy = true
	_index += 1
	if _index >= Story.PROLOGUE.size():
		_finish()
		return
	var tween := create_tween()
	if _label.modulate.a > 0.0:
		tween.tween_property(_label, "modulate:a", 0.0, 0.35)
	tween.tween_callback(func(): _label.text = Story.PROLOGUE[_index])
	tween.tween_property(_label, "modulate:a", 1.0, 0.7)
	tween.tween_callback(func(): _busy = false)


func _finish() -> void:
	set_process_unhandled_input(false)
	GameState.go_to(GameState.SCENE_LEVEL)


func _is_click(event: InputEvent) -> bool:
	var mb := event as InputEventMouseButton
	return mb != null and mb.pressed
