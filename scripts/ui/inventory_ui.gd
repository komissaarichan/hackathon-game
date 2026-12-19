extends CanvasLayer
## Окно инвентаря. Открывается и закрывается клавишей I (или Esc).
## Пока окно открыто, игра стоит на паузе.

var _panel: PanelContainer
var _list: ItemList
var _name_label: Label
var _desc_label: Label
var _stats_label: Label
var _status_label: Label
var _use_button: Button


func _ready() -> void:
	layer = 10
	# Окно должно работать, даже когда остальная игра на паузе.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_panel.visible = false
	Inventory.changed.connect(_refresh)
	GameState.hp_changed.connect(func(_hp, _max): _refresh_stats())
	GameState.equipment_changed.connect(_refresh_stats)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("inventory"):
		if not _panel.visible and (get_tree().paused or GameState.is_dead):
			return
		toggle()
		get_viewport().set_input_as_handled()
	elif _panel.visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func toggle() -> void:
	if _panel.visible:
		close()
	else:
		open()


func open() -> void:
	_panel.visible = true
	get_tree().paused = true
	_status_label.text = ""
	_refresh()
	if _list.item_count > 0:
		_list.select(0)
		_show_details(0)
	_list.grab_focus()


func close() -> void:
	_panel.visible = false
	get_tree().paused = false


# --- Построение окна ---------------------------------------------------------

func _build() -> void:
	_panel = PanelContainer.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_panel.custom_minimum_size = Vector2(620, 380)
	_panel.offset_left = -310
	_panel.offset_right = 310
	_panel.offset_top = -190
	_panel.offset_bottom = 190
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.11, 0.10, 0.09, 0.95)
	style.border_color = Color(0.70, 0.55, 0.30)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(16)
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	_panel.add_child(root)

	var title := Label.new()
	title.text = "Инвентарь"
	title.add_theme_font_size_override("font_size", 26)
	root.add_child(title)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	root.add_child(body)

	_list = ItemList.new()
	_list.custom_minimum_size = Vector2(230, 0)
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.item_selected.connect(_show_details)
	_list.item_activated.connect(_use)
	body.add_child(_list)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	body.add_child(right)

	_name_label = Label.new()
	_name_label.add_theme_font_size_override("font_size", 20)
	right.add_child(_name_label)

	_desc_label = Label.new()
	_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(_desc_label)

	_use_button = Button.new()
	_use_button.text = "Использовать"
	_use_button.pressed.connect(func():
		var selected := _list.get_selected_items()
		if selected.size() > 0:
			_use(selected[0]))
	right.add_child(_use_button)

	_status_label = Label.new()
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.modulate = Color(0.9, 0.8, 0.5)
	right.add_child(_status_label)

	_stats_label = Label.new()
	root.add_child(_stats_label)

	var hint := Label.new()
	hint.text = "[I] / [Esc] — закрыть    Двойной клик или Enter — использовать    1 / 2 — быстро выпить"
	hint.modulate = Color(1, 1, 1, 0.6)
	root.add_child(hint)


# --- Обновление содержимого ----------------------------------------------------

func _refresh() -> void:
	if not is_instance_valid(_list):
		return
	var previous := _list.get_selected_items()
	_list.clear()
	for slot in Inventory.slots:
		var item: ItemData = slot.item
		var text := item.display_name
		if slot.count > 1:
			text += " ×%d" % slot.count
		if GameState.is_equipped(item):
			text += "  [надето]"
		var index := _list.add_item(text, item.icon)
		if item.icon == null:
			# Цветная метка-заглушка, пока нет иконки от художника.
			_list.set_item_custom_fg_color(index, item.placeholder_color.lightened(0.2))
	if _list.item_count == 0:
		_name_label.text = "Пусто"
		_desc_label.text = "Подойди к предмету на земле и нажми E."
		_use_button.disabled = true
	else:
		var keep: int = previous[0] if previous.size() > 0 else 0
		keep = mini(keep, _list.item_count - 1)
		_list.select(keep)
		_show_details(keep)
	_refresh_stats()


func _refresh_stats() -> void:
	if not is_instance_valid(_stats_label):
		return
	var weapon_name := GameState.weapon.display_name if GameState.weapon else "нет"
	var armor_name := GameState.armor.display_name if GameState.armor else "нет"
	_stats_label.text = "Здоровье: %d/%d    Рассудок: %d%%    Урон: %d    Оружие: %s    Доспех: %s" % [
		GameState.hp, GameState.max_hp, int(GameState.sanity), GameState.get_attack(),
		weapon_name, armor_name]


func _show_details(index: int) -> void:
	if index < 0 or index >= Inventory.slots.size():
		return
	var item: ItemData = Inventory.slots[index].item
	_name_label.text = item.display_name
	var details := "%s\n\n%s" % [item.type_name(), item.description]
	if item.heal_amount > 0:
		details += "\n\nЗдоровье: +%d" % item.heal_amount
	if item.sanity_amount > 0.0:
		details += "\n\nРассудок: +%d" % int(item.sanity_amount)
	if item.attack_bonus > 0:
		details += "\n\nАтака: +%d" % item.attack_bonus
	if item.defense_bonus > 0:
		details += "\n\nЗащита: +%d" % item.defense_bonus
	_desc_label.text = details
	_use_button.disabled = item.type == ItemData.Type.KEY
	match item.type:
		ItemData.Type.CONSUMABLE: _use_button.text = "Использовать"
		ItemData.Type.WEAPON, ItemData.Type.ARMOR: _use_button.text = "Надеть"
		_: _use_button.text = "—"


func _use(index: int) -> void:
	_status_label.text = Inventory.use_at(index)
