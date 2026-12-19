extends CanvasLayer
## Интерфейс поверх игры: здоровье, подсказка и всплывающие сообщения.
## Строится из кода, чтобы его было легко менять без редактирования сцены.

var _hp_label: Label
var _hint_label: Label
var _toast: Label
var _toast_timer: Timer


func _ready() -> void:
	layer = 5

	_hp_label = Label.new()
	_hp_label.position = Vector2(16, 12)
	_hp_label.add_theme_font_size_override("font_size", 22)
	_hp_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_hp_label.add_theme_constant_override("outline_size", 6)
	add_child(_hp_label)

	_hint_label = Label.new()
	_hint_label.position = Vector2(16, 44)
	_hint_label.text = "[I] Инвентарь"
	_hint_label.modulate = Color(1, 1, 1, 0.7)
	add_child(_hint_label)

	_toast = Label.new()
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_toast.offset_left = -300
	_toast.offset_right = 300
	_toast.offset_top = -80
	_toast.offset_bottom = -40
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_font_size_override("font_size", 20)
	_toast.add_theme_color_override("font_outline_color", Color.BLACK)
	_toast.add_theme_constant_override("outline_size", 6)
	_toast.visible = false
	add_child(_toast)

	_toast_timer = Timer.new()
	_toast_timer.one_shot = true
	_toast_timer.timeout.connect(func(): _toast.visible = false)
	add_child(_toast_timer)

	GameState.hp_changed.connect(_on_hp_changed)
	Inventory.item_added.connect(_on_item_added)
	Inventory.message.connect(show_message)
	_on_hp_changed(GameState.hp, GameState.max_hp)


func show_message(text: String, seconds: float = 2.0) -> void:
	_toast.text = text
	_toast.visible = true
	_toast_timer.start(seconds)


func _on_hp_changed(hp: int, max_hp: int) -> void:
	_hp_label.text = "Здоровье: %d / %d" % [hp, max_hp]


func _on_item_added(item: ItemData, count: int) -> void:
	var suffix := " ×%d" % count if count > 1 else ""
	show_message("Получено: %s%s" % [item.display_name, suffix])
