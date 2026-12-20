extends CanvasLayer
## Окно инвентаря. Открывается и закрывается клавишей I (или Esc).
## Пока окно открыто, игра стоит на паузе.

const FRAME := "res://assets/ui/frame/"
const TITLE_FONT := preload("res://assets/fonts/ruslan.ttf")
const SLOTS := 12
## Иконки, пока у предметов нет своих картинок.
const ICONS := {
	&"kumys": "res://assets/ui/hud/icon_kumys.png",
	&"otvar": "res://assets/ui/hud/icon_otvar.png",
}

var _panel: PanelContainer
var _grid: GridContainer
var _buttons: Array[Button] = []
var _selected := 0
var _big_icon: TextureRect
var _name_label: Label
var _type_label: Label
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
	Sfx.play("ui_click", 0.0)
	_refresh()
	_select(0)


func close() -> void:
	_panel.visible = false
	get_tree().paused = false


# --- Построение окна ---------------------------------------------------------

func _build() -> void:
	_panel = PanelContainer.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_panel.offset_left = -380
	_panel.offset_right = 380
	_panel.offset_top = -230
	_panel.offset_bottom = 230
	var style := StyleBoxTexture.new()
	style.texture = load(FRAME + "panel.png")
	style.set_texture_margin_all(34)
	style.set_content_margin_all(32)
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	_panel.add_child(root)

	var title := Label.new()
	title.text = "Котомка"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", TITLE_FONT)
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color(0.93, 0.76, 0.45))
	root.add_child(title)
	root.add_child(_divider())

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 22)
	root.add_child(body)

	# Слева — ячейки.
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	body.add_child(_grid)
	var slot_style := _tex_style("slot.png", 10)
	var sel_style := _tex_style("slot_sel.png", 10)
	for i in SLOTS:
		var b := Button.new()
		b.custom_minimum_size = Vector2(64, 64)
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
		b.add_theme_stylebox_override("normal", slot_style)
		b.add_theme_stylebox_override("hover", sel_style)
		b.add_theme_stylebox_override("pressed", sel_style)
		b.add_theme_stylebox_override("focus", sel_style)
		b.add_theme_constant_override("icon_max_width", 40)
		b.add_theme_font_size_override("font_size", 14)
		b.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
		b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var idx := i
		b.focus_entered.connect(func(): _show_details(idx))
		b.pressed.connect(func(): _on_slot_pressed(idx))
		_grid.add_child(b)
		_buttons.append(b)

	# Справа — описание выбранного предмета.
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	body.add_child(right)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	right.add_child(head)
	_big_icon = TextureRect.new()
	_big_icon.custom_minimum_size = Vector2(56, 56)
	_big_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_big_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_big_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	head.add_child(_big_icon)
	var names := VBoxContainer.new()
	head.add_child(names)
	_name_label = Label.new()
	_name_label.add_theme_font_override("font", TITLE_FONT)
	_name_label.add_theme_font_size_override("font_size", 22)
	_name_label.add_theme_color_override("font_color", Color(0.93, 0.76, 0.45))
	names.add_child(_name_label)
	_type_label = Label.new()
	_type_label.add_theme_color_override("font_color", Color(0.65, 0.6, 0.52))
	_type_label.add_theme_font_size_override("font_size", 15)
	names.add_child(_type_label)

	_desc_label = Label.new()
	_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_desc_label.add_theme_font_size_override("font_size", 17)
	_desc_label.add_theme_color_override("font_color", Color(0.9, 0.86, 0.78))
	right.add_child(_desc_label)

	_use_button = Button.new()
	_use_button.text = "Использовать"
	_use_button.custom_minimum_size = Vector2(220, 40)
	_use_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var tab_style := _tex_style("tab.png", 16)
	_use_button.add_theme_stylebox_override("normal", tab_style)
	_use_button.add_theme_stylebox_override("hover", tab_style)
	_use_button.add_theme_stylebox_override("pressed", tab_style)
	_use_button.add_theme_stylebox_override("focus", tab_style)
	_use_button.add_theme_color_override("font_color", Color(0.93, 0.85, 0.7))
	_use_button.add_theme_color_override("font_hover_color", Color(1, 0.9, 0.6))
	_use_button.pressed.connect(func(): _use(_selected))
	right.add_child(_use_button)

	_status_label = Label.new()
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_color_override("font_color", Color(0.9, 0.8, 0.5))
	right.add_child(_status_label)

	root.add_child(_divider())
	_stats_label = Label.new()
	_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stats_label.add_theme_font_size_override("font_size", 16)
	_stats_label.add_theme_color_override("font_color", Color(0.85, 0.8, 0.72))
	root.add_child(_stats_label)

	var hint := Label.new()
	hint.text = "I / Esc — закрыть     Enter или повторный клик — использовать     1 / 2 — быстро выпить"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 14)
	hint.modulate = Color(1, 1, 1, 0.5)
	root.add_child(hint)


func _divider() -> TextureRect:
	var d := TextureRect.new()
	d.texture = load(FRAME + "divider.png")
	d.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	d.custom_minimum_size = Vector2(0, 24)
	return d


func _tex_style(file: String, margin: int) -> StyleBoxTexture:
	var st := StyleBoxTexture.new()
	st.texture = load(FRAME + file)
	st.set_texture_margin_all(margin)
	st.set_content_margin_all(6)
	return st


func _icon_for(item: ItemData) -> Texture2D:
	if item.icon:
		return item.icon
	var key := StringName(item.id)
	if ICONS.has(key):
		return load(ICONS[key])
	return null


# --- Обновление содержимого ----------------------------------------------------

func _refresh() -> void:
	if _buttons.is_empty():
		return
	for i in SLOTS:
		var b := _buttons[i]
		if i < Inventory.slots.size():
			var slot = Inventory.slots[i]
			var item: ItemData = slot.item
			b.icon = _icon_for(item)
			b.text = "" if b.icon else item.display_name.left(3)
			if slot.count > 1:
				b.text = "%s×%d" % [b.text, slot.count]
			b.disabled = false
			b.modulate = Color(1, 1, 0.8) if GameState.is_equipped(item) else Color.WHITE
		else:
			b.icon = null
			b.text = ""
			b.disabled = false
	_select(clampi(_selected, 0, maxi(0, Inventory.slots.size() - 1)))
	_refresh_stats()


func _select(index: int) -> void:
	_selected = index
	if _panel.visible and index < _buttons.size():
		_buttons[index].grab_focus()
	_show_details(index)


func _on_slot_pressed(index: int) -> void:
	if index == _selected and index < Inventory.slots.size():
		_use(index)
	else:
		_select(index)


func _refresh_stats() -> void:
	if not is_instance_valid(_stats_label):
		return
	_stats_label.text = "Здоровье %d/%d     Рассудок %d%%     Урон клинка %d" % [
		GameState.hp, GameState.max_hp, int(GameState.sanity), GameState.get_attack()]


func _show_details(index: int) -> void:
	_selected = index
	if index < 0 or index >= Inventory.slots.size():
		_big_icon.texture = null
		_name_label.text = "Пусто" if Inventory.slots.is_empty() else ""
		_type_label.text = ""
		_desc_label.text = "Подбирай припасы по пути: кумыс лечит раны, травяной отвар возвращает рассудок." if Inventory.slots.is_empty() else ""
		_use_button.visible = false
		return
	var item: ItemData = Inventory.slots[index].item
	_big_icon.texture = _icon_for(item)
	_name_label.text = item.display_name
	_type_label.text = item.type_name()
	var details := item.description
	if item.heal_amount > 0:
		details += "\n\nЗдоровье +%d" % item.heal_amount
	if item.sanity_amount > 0.0:
		details += "\n\nРассудок +%d" % int(item.sanity_amount)
	if item.attack_bonus > 0:
		details += "\n\nАтака +%d" % item.attack_bonus
	if item.defense_bonus > 0:
		details += "\n\nЗащита +%d" % item.defense_bonus
	_desc_label.text = details
	_use_button.visible = item.type != ItemData.Type.KEY
	match item.type:
		ItemData.Type.CONSUMABLE: _use_button.text = "Выпить"
		ItemData.Type.WEAPON, ItemData.Type.ARMOR: _use_button.text = "Надеть"
		_: _use_button.text = "—"


func _use(index: int) -> void:
	if index < 0 or index >= Inventory.slots.size():
		return
	_status_label.text = Inventory.use_at(index)
