extends CanvasLayer
## Интерфейс по макету художниц (ui/Хакатон «интерфейс 2»):
## внизу слева — три ячейки припасов (1, 2, 3), сосуд рассудка и полоса здоровья,
## вверху по центру — полоса здоровья Карги. Если картинок нет — простые полосы.

const DIR := "res://assets/ui/hud/"
const BASE := Vector2(1152, 648)   # макет рассчитан на этот размер экрана

var _hp_bar: TextureProgressBar
var _orb: TextureProgressBar
var _orb_pulse := 0.0
var _slot_counts: Array[Label] = []
var _slot_icons: Array[TextureRect] = []
var _toast: Label
var _toast_timer: Timer
var _boss_box: Control
var _boss_bar: TextureProgressBar
var _boss_name: Label
var _shown_hp := 100.0


func _ready() -> void:
	layer = 5
	add_to_group("hud")
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# --- Низ слева: ячейки 1-2-3.
	var slot_tex := _tex("slot")
	var icons := [_tex("icon_kumys"), _tex("icon_otvar"), null]
	for i in 3:
		var x := 19.0 + i * 57.0
		var slot := TextureRect.new()
		slot.texture = slot_tex
		_place_bottom(slot, Vector2(x, 518), Vector2(59, 52))
		root.add_child(slot)
		var num := _label(str(i + 1), 15)
		num.add_theme_color_override("font_color", Color(0.62, 0.58, 0.52))
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_place_bottom(num, Vector2(x, 496), Vector2(59, 20))
		root.add_child(num)
		var icon := TextureRect.new()
		icon.texture = icons[i]
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_place_bottom(icon, Vector2(x + 13, 526), Vector2(34, 34))
		root.add_child(icon)
		_slot_icons.append(icon)
		var count := _label("", 14)
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_place_bottom(count, Vector2(x + 4, 548), Vector2(48, 18))
		root.add_child(count)
		_slot_counts.append(count)

	# --- Сосуд рассудка: жидкость убывает сверху вниз.
	_orb = TextureProgressBar.new()
	_orb.texture_under = _tex("orb_empty")
	_orb.texture_progress = _tex("orb_full")
	_orb.fill_mode = TextureProgressBar.FILL_BOTTOM_TO_TOP
	_orb.max_value = 100.0
	_place_bottom(_orb, Vector2(15, 572), Vector2(87, 64))
	root.add_child(_orb)

	# --- Полоса здоровья.
	_hp_bar = _bar("hp_bar", Color("#b3362b"))
	_place_bottom(_hp_bar, Vector2(109, 590), Vector2(367, 29))
	root.add_child(_hp_bar)

	# --- Сообщения.
	_toast = _label("", 20)
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_toast.offset_left = -400
	_toast.offset_right = 400
	_toast.offset_top = -150
	_toast.offset_bottom = -110
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.visible = false
	root.add_child(_toast)
	_toast_timer = Timer.new()
	_toast_timer.one_shot = true
	_toast_timer.timeout.connect(_hide_toast)
	add_child(_toast_timer)

	# --- Вверху по центру: Карга.
	_boss_box = Control.new()
	_boss_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_boss_box.offset_left = -279
	_boss_box.offset_right = 279
	_boss_box.offset_top = 22
	_boss_box.offset_bottom = 90
	_boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_box.visible = false
	root.add_child(_boss_box)
	_boss_bar = _bar("boss_bar", Color("#6e2a3d"))
	_boss_bar.position = Vector2(0, 0)
	_boss_bar.size = Vector2(558, 36)
	_boss_box.add_child(_boss_bar)
	_boss_name = _label("Карга, хозяйка избушки", 16)
	_boss_name.add_theme_color_override("font_color", Color(0.86, 0.78, 0.72))
	_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_name.position = Vector2(0, 34)
	_boss_name.size = Vector2(558, 22)
	_boss_box.add_child(_boss_name)

	GameState.hp_changed.connect(_on_hp_changed)
	GameState.sanity_changed.connect(_on_sanity_changed)
	Inventory.item_added.connect(_on_item_added)
	Inventory.changed.connect(_refresh_items)
	Inventory.message.connect(show_message)
	_shown_hp = GameState.hp
	_on_hp_changed(GameState.hp, GameState.max_hp)
	_on_sanity_changed(GameState.sanity, GameState.max_sanity)
	_refresh_items()


func _process(delta: float) -> void:
	# Низкий рассудок: жидкость мутнеет и пульсирует.
	if GameState.is_low_sanity():
		_orb_pulse += delta * 4.0
		var k := 0.5 + 0.5 * sin(_orb_pulse)
		_orb.tint_progress = Color(0.85, 0.55, 0.95).lerp(Color(1.0, 0.45, 0.55), k)
	else:
		_orb.tint_progress = Color.WHITE
	# Здоровье убывает плавно.
	_hp_bar.value = move_toward(_hp_bar.value, _shown_hp, delta * 80.0)


func _tex(file: String) -> Texture2D:
	var path := DIR + file + ".png"
	return load(path) if ResourceLoader.exists(path) else null


## Полоса из картинки художниц: тёмная подложка и та же текстура как заливка.
func _bar(file: String, fallback: Color) -> TextureProgressBar:
	var bar := TextureProgressBar.new()
	var t := _tex(file)
	if t:
		bar.texture_under = t
		bar.tint_under = Color(0.22, 0.16, 0.16, 0.85)
		bar.texture_progress = t
	else:
		var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
		img.fill(fallback)
		bar.texture_progress = ImageTexture.create_from_image(img)
		bar.nine_patch_stretch = true
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return bar


## Позиция по макету, привязанная к нижнему левому углу экрана.
func _place_bottom(c: Control, pos: Vector2, size: Vector2) -> void:
	c.anchor_left = 0.0
	c.anchor_right = 0.0
	c.anchor_top = 1.0
	c.anchor_bottom = 1.0
	c.offset_left = pos.x
	c.offset_right = pos.x + size.x
	c.offset_top = pos.y - BASE.y
	c.offset_bottom = pos.y - BASE.y + size.y
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _label(text: String, font_size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func show_message(text: String, seconds: float = 2.2) -> void:
	_toast.text = text
	_toast.visible = true
	_toast_timer.start(seconds)


func _hide_toast() -> void:
	_toast.visible = false


func show_boss(boss) -> void:
	_boss_box.visible = true
	_boss_box.modulate.a = 0.0
	create_tween().tween_property(_boss_box, "modulate:a", 1.0, 0.6)
	boss.health_changed.connect(_on_boss_health)
	boss.died.connect(_hide_boss)


func _hide_boss() -> void:
	var tw := create_tween()
	tw.tween_property(_boss_box, "modulate:a", 0.0, 0.8)
	tw.tween_callback(func(): _boss_box.visible = false)


func _on_boss_health(hp: int, max_hp: int) -> void:
	_boss_bar.max_value = max_hp
	_boss_bar.value = hp


func _on_hp_changed(hp: int, max_hp: int) -> void:
	_hp_bar.max_value = max_hp
	_shown_hp = hp
	if hp > _hp_bar.value:
		_hp_bar.value = hp


func _on_sanity_changed(sanity: float, max_sanity: float) -> void:
	_orb.max_value = max_sanity
	_orb.value = sanity


func _refresh_items() -> void:
	var counts := [Inventory.count_of(&"kumys"), Inventory.count_of(&"otvar"), 0]
	for i in 3:
		_slot_counts[i].text = "×%d" % counts[i] if counts[i] > 0 else ""
		_slot_icons[i].modulate = Color.WHITE if counts[i] > 0 else Color(1, 1, 1, 0.25)


func _on_item_added(item: ItemData, count: int) -> void:
	var suffix := " ×%d" % count if count > 1 else ""
	show_message("Получено: %s%s" % [item.display_name, suffix])
