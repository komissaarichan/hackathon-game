extends CanvasLayer
## Интерфейс поверх игры: здоровье, рассудок, припасы, полоса босса, сообщения.
## Строится из кода, чтобы его было легко менять без редактирования сцены.

var _hp_bar: ProgressBar
var _sanity_bar: ProgressBar
var _hp_text: Label
var _sanity_text: Label
var _items_label: Label
var _toast: Label
var _toast_timer: Timer
var _boss_box: VBoxContainer
var _boss_bar: ProgressBar


func _ready() -> void:
	layer = 5

	var top := VBoxContainer.new()
	top.position = Vector2(20, 16)
	top.add_theme_constant_override("separation", 6)
	add_child(top)

	_hp_bar = _make_bar(Color("#b3362b"))
	_hp_text = _bar_row(top, "Здоровье", _hp_bar)
	_sanity_bar = _make_bar(Color("#7d5fb8"))
	_sanity_text = _bar_row(top, "Рассудок", _sanity_bar)

	_items_label = Label.new()
	_outline(_items_label)
	top.add_child(_items_label)

	_toast = Label.new()
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_toast.offset_left = -400
	_toast.offset_right = 400
	_toast.offset_top = -90
	_toast.offset_bottom = -50
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_font_size_override("font_size", 20)
	_outline(_toast)
	_toast.visible = false
	add_child(_toast)

	_toast_timer = Timer.new()
	_toast_timer.one_shot = true
	_toast_timer.timeout.connect(_hide_toast)
	add_child(_toast_timer)

	# Полоса здоровья босса внизу экрана.
	_boss_box = VBoxContainer.new()
	_boss_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_boss_box.offset_left = -320
	_boss_box.offset_right = 320
	_boss_box.offset_top = -46
	_boss_box.offset_bottom = -14
	_boss_box.visible = false
	add_child(_boss_box)
	var boss_name := Label.new()
	boss_name.text = "Карга, хозяйка хижины"
	boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_outline(boss_name)
	_boss_box.add_child(boss_name)
	_boss_bar = _make_bar(Color("#6e2a3d"))
	_boss_bar.custom_minimum_size = Vector2(640, 12)
	_boss_box.add_child(_boss_bar)

	GameState.hp_changed.connect(_on_hp_changed)
	GameState.sanity_changed.connect(_on_sanity_changed)
	Inventory.item_added.connect(_on_item_added)
	Inventory.changed.connect(_refresh_items)
	Inventory.message.connect(show_message)
	_on_hp_changed(GameState.hp, GameState.max_hp)
	_on_sanity_changed(GameState.sanity, GameState.max_sanity)
	_refresh_items()


func _make_bar(fill: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(240, 14)
	bar.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.55)
	bg.set_corner_radius_all(3)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill
	fg.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	return bar


func _bar_row(parent: Container, title: String, bar: ProgressBar) -> Label:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	var name_label := Label.new()
	name_label.text = title
	name_label.custom_minimum_size = Vector2(90, 0)
	_outline(name_label)
	row.add_child(name_label)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	var value := Label.new()
	_outline(value)
	row.add_child(value)
	return value


func _outline(label: Label) -> void:
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)


func show_message(text: String, seconds: float = 2.2) -> void:
	_toast.text = text
	_toast.visible = true
	_toast_timer.start(seconds)


func _hide_toast() -> void:
	_toast.visible = false


func show_boss(boss) -> void:
	_boss_box.visible = true
	boss.health_changed.connect(_on_boss_health)
	boss.died.connect(_hide_boss)


func _hide_boss() -> void:
	_boss_box.visible = false


func _on_boss_health(hp: int, max_hp: int) -> void:
	_boss_bar.max_value = max_hp
	_boss_bar.value = hp


func _on_hp_changed(hp: int, max_hp: int) -> void:
	_hp_bar.max_value = max_hp
	_hp_bar.value = hp
	_hp_text.text = "%d" % hp


func _on_sanity_changed(sanity: float, max_sanity: float) -> void:
	_sanity_bar.max_value = max_sanity
	_sanity_bar.value = sanity
	_sanity_text.text = "%d%%" % int(round(sanity / max_sanity * 100.0))
	_sanity_text.modulate = Color(0.9, 0.5, 1.0) if GameState.is_low_sanity() else Color.WHITE


func _refresh_items() -> void:
	_items_label.text = "[1] Кумыс ×%d     [2] Отвар ×%d" % [
		Inventory.count_of(&"kumys"), Inventory.count_of(&"otvar")]


func _on_item_added(item: ItemData, count: int) -> void:
	var suffix := " ×%d" % count if count > 1 else ""
	show_message("Получено: %s%s" % [item.display_name, suffix])
