extends Control
## Главное меню: обложка игры и кнопки.

const UiStyle = preload("res://scripts/ui/ui_style.gd")

const TITLE_ART := preload("res://assets/ui/title.png")

var _controls_panel: PanelContainer


func _ready() -> void:
	get_tree().paused = false
	Sfx.music("music_forest", -15.0)
	Sfx.ambience("amb_forest", -14.0)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var bg := TextureRect.new()
	bg.texture = TITLE_ART
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(bg)

	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0, 0, 0, 0.25)
	add_child(shade)

	var buttons := VBoxContainer.new()
	buttons.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	buttons.offset_left = -160
	buttons.offset_right = 160
	buttons.offset_top = -230
	buttons.offset_bottom = -40
	buttons.add_theme_constant_override("separation", 12)
	add_child(buttons)

	var start := _button(buttons, "Новая игра", _on_new_game)
	_button(buttons, "Управление", _toggle_controls)
	_button(buttons, "Выход", func(): get_tree().quit())
	start.call_deferred("grab_focus")

	_controls_panel = PanelContainer.new()
	_controls_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_controls_panel.offset_left = -300
	_controls_panel.offset_right = 300
	_controls_panel.offset_top = -170
	_controls_panel.offset_bottom = 120
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.06, 0.06, 0.95)
	style.border_color = Color(0.55, 0.45, 0.32)
	style.set_border_width_all(2)
	style.set_content_margin_all(18)
	_controls_panel.add_theme_stylebox_override("panel", style)
	var text := Label.new()
	text.text = "Управление\n\nA / D — идти\nПробел (W) — прыжок\nShift — рывок\nJ или ЛКМ — удар клинком\n1 — выпить кумыс (здоровье)\n2 — выпить отвар (рассудок)\nE — осмотреть / говорить\nI — инвентарь\nEsc — пауза"
	text.add_theme_font_size_override("font_size", 18)
	_controls_panel.add_child(text)
	_controls_panel.visible = false
	_controls_panel.gui_input.connect(_on_controls_input)
	add_child(_controls_panel)


func _on_controls_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed:
		_controls_panel.visible = false


func _button(parent: Container, label: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = label
	b.custom_minimum_size = Vector2(320, 46)
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(func():
		Sfx.play("ui_click", 0.0))
	UiStyle.button(b)
	b.pressed.connect(callback)
	parent.add_child(b)
	return b


func _toggle_controls() -> void:
	_controls_panel.visible = not _controls_panel.visible


func _unhandled_input(event: InputEvent) -> void:
	if _controls_panel.visible and event.is_action_pressed("ui_cancel"):
		_controls_panel.visible = false


func _on_new_game() -> void:
	GameState.new_game()
	GameState.go_to(GameState.SCENE_PROLOGUE)
