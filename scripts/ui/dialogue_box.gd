extends CanvasLayer
## Окно диалога внизу экрана. Пока оно открыто, герой стоит на месте.
## Листать: E, Пробел, Enter или клик мышью.

signal finished

const PORTRAIT := preload("res://assets/sprites/gyakan_portrait.png")
const CHARS_PER_SECOND := 45.0

var _panel: PanelContainer
var _portrait: TextureRect
var _name: Label
var _text: Label
var _hint: Label
var _lines: Array[String] = []
var _index := 0
var _shown := 0.0


func _ready() -> void:
	add_to_group("dialogue")
	layer = 8
	process_mode = Node.PROCESS_MODE_ALWAYS

	_panel = PanelContainer.new()
	# Вверху экрана, под полосками здоровья: персонажи крупные и не должны прятаться за окном.
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_panel.offset_left = -440
	_panel.offset_right = 520
	_panel.offset_top = 96
	_panel.offset_bottom = 250
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.06, 0.06, 0.92)
	style.border_color = Color(0.55, 0.45, 0.32)
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(14)
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	_panel.add_child(row)

	_portrait = TextureRect.new()
	_portrait.texture = PORTRAIT
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.custom_minimum_size = Vector2(70, 130)
	row.add_child(_portrait)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)

	_name = Label.new()
	_name.add_theme_font_size_override("font_size", 20)
	_name.add_theme_color_override("font_color", Color(0.91, 0.72, 0.35))
	col.add_child(_name)

	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.add_theme_font_size_override("font_size", 19)
	col.add_child(_text)

	_hint = Label.new()
	_hint.text = "E / Пробел — дальше"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.modulate = Color(1, 1, 1, 0.5)
	col.add_child(_hint)

	_panel.visible = false


func is_open() -> bool:
	return _panel.visible


func show_lines(lines: Array[String]) -> void:
	if lines.is_empty():
		return
	_lines = lines
	_index = 0
	_panel.visible = true
	_set_player_control(false)
	_show_current()


func _show_current() -> void:
	Sfx.play("ui_text", 0.1)
	var line := _lines[_index]
	var speaker := ""
	var sep := line.find(": ")
	if sep != -1 and sep < 20:
		speaker = line.substr(0, sep)
		line = line.substr(sep + 2)
	_name.text = speaker
	_name.visible = speaker != ""
	_portrait.visible = speaker == "Гякан"
	_text.text = line
	_text.visible_characters = 0
	_shown = 0.0


func _process(delta: float) -> void:
	if not _panel.visible:
		return
	_shown += delta * CHARS_PER_SECOND
	_text.visible_characters = int(_shown)


func _unhandled_input(event: InputEvent) -> void:
	if not _panel.visible:
		return
	var mb := event as InputEventMouseButton
	var click := mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	var advance := click or event.is_action_pressed("interact") or event.is_action_pressed("jump") \
		or event.is_action_pressed("ui_accept")
	if not advance:
		return
	get_viewport().set_input_as_handled()
	var total := _text.get_total_character_count()
	if _text.visible_characters < total:
		# Первое нажатие — показать строку целиком.
		_shown = total
		_text.visible_characters = total
		return
	_index += 1
	if _index >= _lines.size():
		_close()
	else:
		_show_current()


func _close() -> void:
	_panel.visible = false
	_set_player_control(true)
	finished.emit()


func _set_player_control(enabled: bool) -> void:
	var player = get_tree().get_first_node_in_group("player")
	if player:
		player.can_move = enabled
