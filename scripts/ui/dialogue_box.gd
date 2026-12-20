extends CanvasLayer
## Окно диалога внизу экрана. Пока оно открыто, герой стоит на месте.
## Листать: E, Пробел, Enter или клик мышью.

signal finished

const PORTRAIT := preload("res://assets/sprites/gyakan_portrait.png")
const CHARS_PER_SECOND := 45.0

const FRAME := "res://assets/ui/frame/"
const TITLE_FONT := preload("res://assets/fonts/ruslan.ttf")

var _panel: Control
var _box: PanelContainer
var _portrait: TextureRect
var _portrait_frame: TextureRect
var _tab: TextureRect
var _name: Label
var _text: Label
var _arrow: TextureRect
var _lines: Array[String] = []
var _index := 0
var _shown := 0.0
var _t := 0.0


func _ready() -> void:
	add_to_group("dialogue")
	layer = 8
	process_mode = Node.PROCESS_MODE_ALWAYS

	# Внизу экрана, компактно. Интерфейс на время разговора прячется.
	_panel = Control.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_panel.offset_left = -370
	_panel.offset_right = 370
	_panel.offset_top = -150
	_panel.offset_bottom = -22
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)

	_box = PanelContainer.new()
	_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_box.offset_top = 16
	var style := StyleBoxTexture.new()
	style.texture = load(FRAME + "panel.png")
	style.set_texture_margin_all(34)
	style.content_margin_left = 34
	style.content_margin_right = 40
	style.content_margin_top = 22
	style.content_margin_bottom = 18
	_box.add_theme_stylebox_override("panel", style)
	_panel.add_child(_box)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	_box.add_child(row)

	var pf := Control.new()
	pf.custom_minimum_size = Vector2(84, 105)
	pf.visible = false   # портрет пока отключён
	row.add_child(pf)
	_portrait = TextureRect.new()
	_portrait.texture = PORTRAIT
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_portrait.position = Vector2(6, 6)
	_portrait.size = Vector2(72, 93)
	_portrait.clip_contents = true
	pf.add_child(_portrait)
	_portrait_frame = TextureRect.new()
	_portrait_frame.texture = load(FRAME + "portrait_frame.png")
	_portrait_frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_frame.size = Vector2(84, 105)
	pf.add_child(_portrait_frame)
	_portrait_frame.set_meta("holder", pf)

	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_text.add_theme_font_size_override("font_size", 19)
	_text.add_theme_color_override("font_color", Color(0.8, 0.76, 0.68))
	_text.add_theme_constant_override("line_spacing", 4)
	row.add_child(_text)

	# Имя говорящего — на вкладке над рамкой.
	_tab = TextureRect.new()
	_tab.texture = load(FRAME + "tab.png")
	_tab.position = Vector2(26, 0)
	_tab.size = Vector2(190, 34)
	_tab.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_panel.add_child(_tab)
	_name = Label.new()
	_name.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name.add_theme_font_override("font", TITLE_FONT)
	_name.add_theme_font_size_override("font_size", 17)
	_name.add_theme_color_override("font_color", Color(0.76, 0.6, 0.4))
	_tab.add_child(_name)

	# Ромбик «дальше» в правом нижнем углу.
	_arrow = TextureRect.new()
	_arrow.texture = load(FRAME + "arrow.png")
	_arrow.size = Vector2(16, 16)
	_arrow.position = Vector2(740 - 58, 128 - 36)
	_panel.add_child(_arrow)

	_panel.visible = false


func is_open() -> bool:
	return _panel.visible


func show_lines(lines: Array[String]) -> void:
	if lines.is_empty():
		return
	_lines = lines
	_index = 0
	_panel.visible = true
	_set_hud(false)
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
	_tab.visible = speaker != ""
	(_portrait_frame.get_meta("holder") as Control).visible = false
	_text.text = line
	_text.visible_characters = 0
	_shown = 0.0


func _process(delta: float) -> void:
	if not _panel.visible:
		return
	_shown += delta * CHARS_PER_SECOND
	_text.visible_characters = int(_shown)
	_t += delta
	var done := _text.visible_characters >= _text.get_total_character_count()
	_arrow.visible = done
	_arrow.position.y = 128 - 36 + sin(_t * 5.0) * 3.0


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
	_set_hud(true)
	_set_player_control(true)
	finished.emit()


func _set_player_control(enabled: bool) -> void:
	var player = get_tree().get_first_node_in_group("player")
	if player:
		player.can_move = enabled


func _set_hud(shown: bool) -> void:
	for hud in get_tree().get_nodes_in_group("hud"):
		hud.visible = shown
