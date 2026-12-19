extends Node2D
## Демоуровень «Путь Гякана»: могила дедушки → мрачный лес (Чаща) → избушка старухи.
## Сюжет демо (Арина): Гякан прощается с дедушкой, идёт через лес, заходит в избушку,
## старуха оказывается чудовищем (Каргой), бой, питьё, знак Нижнего мира,
## Гякан выходит — тёмный экран и «Это было лишь начало...».
## Уровень собирается из кода по координатам ниже, поэтому его легко менять:
## сдвинуть яму, добавить врага или припас — одна строка.
## Когда художник пришлёт тайлы и фоны, прямоугольники можно заменить картинками.

const Story = preload("res://scripts/data/story.gd")
const PlayerScript = preload("res://scripts/player.gd")
const CreatureScript = preload("res://scripts/enemies/creature.gd")
const KargaScript = preload("res://scripts/enemies/karga.gd")
const PickupScript = preload("res://scripts/pickup.gd")
const DarkZoneScript = preload("res://scripts/world/dark_zone.gd")
const CheckpointScript = preload("res://scripts/world/checkpoint.gd")
const InteractableScript = preload("res://scripts/world/interactable.gd")
const HudScript = preload("res://scripts/ui/hud.gd")
const OverlayScript = preload("res://scripts/ui/sanity_overlay.gd")
const InventoryUIScript = preload("res://scripts/ui/inventory_ui.gd")
const DialogueScript = preload("res://scripts/ui/dialogue_box.gd")
const ScreensScript = preload("res://scripts/ui/screens.gd")

const KUMYS := preload("res://data/items/kumys.tres")
const OTVAR := preload("res://data/items/otvar.tres")

const GROUND_Y := 600.0
const WORLD_LEFT := -400.0
const WORLD_RIGHT := 5400.0
## Глубина ям: на дне шипы. Коснулся — урон, и Гякан возвращается к краю ямы.
const SPIKES_Y := 690.0
const SPIKE_DAMAGE := 20
const SPIKE_SANITY := 8.0
const START_POS := Vector2(400, GROUND_Y)

# --- Карта уровня ---------------------------------------------------------------
# Земля: [начало x, конец x, верх y]. Между отрезками — пропасти.
const GROUND := [
	[-400, 1950, 600],     # двор и опушка
	[2070, 2300, 600],
	[2300, 2550, 540],     # уступ
	[2780, 3400, 600],
	[3520, 5400, 600],     # глубь леса и хижина
]
# Парящие платформы: [начало x, конец x, верх y].
const PLATFORMS := [
	[2610, 2720, 560],
	[2980, 3120, 520],
]
# Враги: [x, y земли, выпадающий предмет или null].
# Каждый обходит участок ±170 px от своей точки и разворачивается у обрывов.
const ENEMIES := [
	[1790, 600, null],      # ходит у края первой пропасти
	[2190, 600, null],      # между пропастью и уступом
	[3260, 600, "otvar"],   # у обрыва перед третьей пропастью
	[3880, 600, null],
	[4160, 600, "kumys"],
]
# Припасы: [x, y, "kumys" | "otvar"].
const PICKUPS := [
	[760, 600, "kumys"],
	[2440, 540, "otvar"],
	[3050, 520, "kumys"],
	[3700, 600, "otvar"],
]
# Тёмные зоны: [начало x, конец x, потеря рассудка в секунду, затемнение].
const DARK_ZONES := [
	[1400, 4300, 0.9, 0.12],   # весь лес понемногу давит на разум
	[2070, 2550, 5.0, 0.35],
	[3520, 4000, 6.0, 0.42],
	[4500, 5400, 1.5, 0.15],   # поляна у избушки
]
# Сэргэ — контрольные точки.
const CHECKPOINTS := [1320, 3600, 4420]

# Избушка снаружи (дверь) и внутри (отдельная комната справа от мира).
const HUT_DOOR_X := 5175.0
const ROOM_LEFT := 6200.0
const ROOM_RIGHT := 7400.0
const ROOM_SPAWN := Vector2(6340, GROUND_Y)
const ROOM_DOOR_X := 6265.0
const STARUHA_X := 7020.0
const TABLE_X := 6760.0
const SYMBOL_POS := Vector2(6560, 400)
const ROOM_OTVAR_X := 6450.0
## Сколько рассудка в секунду тает во время боя со старухой.
const FIGHT_SANITY_DRAIN := 0.8

## Картинки от художника: положите файл с таким именем — и он появится в игре сам.
const ART_PLAYER := "res://assets/sprites/gyakan.png"
const ART_PLAYER_SHEET := "res://assets/sprites/gyakan_sheet.png"
const ART_CREATURE := "res://assets/sprites/creature.png"
const ART_STARUHA := "res://assets/sprites/staruha.png"
# Пиксельные версии Карги (если их нет — берутся обычные рисунки).
const ART_KARGA := "res://assets/sprites/karga_pixel.png"
const ART_KARGA_SCARY := "res://assets/sprites/karga_scary_pixel.png"
## Дальний фон — обложка игры от художника, медленно сдвигается (параллакс).
const ART_BACKGROUND := "res://assets/ui/title.png"
const BG_PARALLAX := 0.08

## Пиксельные тайлы окружения (в духе Dead Cells), увеличиваются ×2 без сглаживания.
const TILE_STONE := preload("res://assets/tiles/stone.png")
const TILE_EARTH := preload("res://assets/tiles/earth.png")
const TILE_PLANKS := preload("res://assets/tiles/planks.png")
const TILE_GRASS := preload("res://assets/tiles/grass_top.png")
const TILE_MOSS := preload("res://assets/tiles/moss_top.png")
const GLOW := preload("res://assets/tiles/glow.png")
const PIXEL := 2.0
## Факелы и фонари: [x, y, цвет]. Тёплый свет в холодном лесу.
const LIGHTS := [
	[150, 455, "#ffb45a"],     # окно дома
	[471, 520, "#ffc070"],     # свеча у могилы
	[1300, 500, "#ffb45a"],
	[1880, 500, "#ff9a4a"],
	[2480, 440, "#ff9a4a"],
	[3150, 500, "#ff9a4a"],
	[3640, 500, "#ffb45a"],
	[4420, 500, "#ffb45a"],
	[5120, 470, "#ffcf7a"],    # окно избушки снаружи
]

var player: PlayerScript
var boss: KargaScript
var hud: HudScript
var dialogue: DialogueScript
var screens: ScreensScript
var _falling := false
var _in_hut := false
var _fight_started := false
var _fight_active := false
var _ending_ready := false
var _staruha: Node2D
var _drink: Node2D
var _symbol: Polygon2D
var _fader: ColorRect
var _bg_layer: CanvasLayer
var _bg: TextureRect


func _ready() -> void:
	_build_backgrounds()
	_build_terrain()
	_build_props()
	_build_zones()
	_build_items_and_enemies()
	_build_hut_interior()
	_build_ui()
	_spawn_player()


# --- Построение мира -------------------------------------------------------------

func _rect(parent: Node, pos: Vector2, size: Vector2, color: Color, z := 0) -> ColorRect:
	var r := ColorRect.new()
	r.position = pos
	r.size = size
	r.color = color
	r.z_index = z
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r


func _tiled(parent: Node, pos: Vector2, size: Vector2, tex: Texture2D, z := 0, tint := Color.WHITE) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.stretch_mode = TextureRect.STRETCH_TILE
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.position = pos
	t.scale = Vector2(PIXEL, PIXEL)
	t.size = size / PIXEL
	t.z_index = z
	t.modulate = tint
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t


func _solid(x0: float, x1: float, top: float, thickness: float, color: Color, top_color: Color,
		fill_tex: Texture2D = null, top_tex: Texture2D = null) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(x1 - x0, thickness)
	shape.shape = rect
	shape.position = Vector2((x0 + x1) / 2.0, top + thickness / 2.0)
	body.add_child(shape)
	add_child(body)
	if fill_tex:
		_tiled(body, Vector2(x0, top), Vector2(x1 - x0, thickness), fill_tex)
		# Тень у кромки, чтобы земля не выглядела плоской.
		_rect(body, Vector2(x0, top), Vector2(x1 - x0, 4), Color(0, 0, 0, 0.35), 1)
	else:
		_rect(body, Vector2(x0, top), Vector2(x1 - x0, thickness), color)
		_rect(body, Vector2(x0, top), Vector2(x1 - x0, 6), top_color)
	if top_tex:
		_tiled(body, Vector2(x0, top - 14), Vector2(x1 - x0, 24), top_tex, 1)


func _zone_colors(x: float) -> Array:
	# [небо, земля, трава] для двора, леса и логова.
	if x < 1400.0:
		return [Color("#7d6f63"), Color("#3b3128"), Color("#5b6a42")]
	elif x < 4300.0:
		return [Color("#1f2c36"), Color("#231d1a"), Color("#33402f")]
	return [Color("#1c1720"), Color("#1d1719"), Color("#2c2a2e")]


func _build_backgrounds() -> void:
	# Дальний фон: нарисованная обложка на отдельном слое позади мира.
	_bg_layer = CanvasLayer.new()
	_bg_layer.layer = -10
	add_child(_bg_layer)
	_bg = TextureRect.new()
	_bg.texture = load(ART_BACKGROUND)
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg_layer.add_child(_bg)

	# Туман и пылинки в лесу.
	for fx_x in [1600.0, 2400.0, 3200.0, 4000.0, 4800.0]:
		_add_fog(Vector2(fx_x, GROUND_Y - 160))

	# Силуэты деревьев: дальний и ближний ряды.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var x := WORLD_LEFT
	while x < WORLD_RIGHT:
		var in_forest := x > 1350.0 and x < 4400.0
		var step := rng.randf_range(55.0, 95.0) if in_forest else rng.randf_range(160.0, 260.0)
		var h := rng.randf_range(280.0, 520.0)
		var w := rng.randf_range(14.0, 30.0)
		var far: Color = (_zone_colors(x)[0] as Color).darkened(0.35)
		_rect(self, Vector2(x, GROUND_Y - h), Vector2(w, h), far, -15)
		# Крона — тёмное пятно.
		_rect(self, Vector2(x - w * 1.5, GROUND_Y - h - 40), Vector2(w * 4.0, 90), far.darkened(0.1), -15)
		if in_forest and rng.randf() < 0.45:
			var near: Color = (_zone_colors(x)[0] as Color).darkened(0.6)
			var h2 := rng.randf_range(350.0, 650.0)
			_rect(self, Vector2(x + 30, GROUND_Y - h2), Vector2(w + 10, h2), near, -12)
		x += step


func _add_fog(pos: Vector2) -> void:
	var p := CPUParticles2D.new()
	p.position = pos
	p.amount = 18
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(420, 160)
	p.direction = Vector2(1, -0.2)
	p.spread = 30.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 6.0
	p.initial_velocity_max = 18.0
	p.scale_amount_min = 2.0
	p.scale_amount_max = 4.5
	p.color = Color(0.8, 0.85, 0.8, 0.35)
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.add_point(0.5, Color(1, 1, 1, 1))
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0))
	p.color_ramp = fade
	p.z_index = 3
	add_child(p)


func _process(_delta: float) -> void:
	_update_background()


## Фон сдвигается медленнее мира и темнеет к глубине леса.
func _update_background() -> void:
	if _bg == null or player == null:
		return
	var view := get_viewport().get_visible_rect().size
	var cam_x := player.camera.get_screen_center_position().x
	var travel := (WORLD_RIGHT - WORLD_LEFT) * BG_PARALLAX
	_bg.size = Vector2(view.x + travel, view.y)
	_bg.position = Vector2(-clampf(cam_x - WORLD_LEFT, 0.0, WORLD_RIGHT - WORLD_LEFT) * BG_PARALLAX, 0)
	# Двор светлее, лес темнее и зеленее, у избушки почти ночь.
	var t := clampf((cam_x - 900.0) / 1400.0, 0.0, 1.0)
	var t2 := clampf((cam_x - 4000.0) / 900.0, 0.0, 1.0)
	var tint := Color(0.95, 0.88, 0.8).lerp(Color(0.32, 0.45, 0.58), t).lerp(Color(0.26, 0.22, 0.34), t2)
	_bg.modulate = tint
	_bg_layer.visible = not _in_hut


func _build_terrain() -> void:
	for g in GROUND:
		var colors := _zone_colors(float(g[0]) + 1.0)
		var yard: bool = float(g[0]) < 1400.0
		_solid(g[0], g[1], g[2], 500.0, colors[1], colors[2],
			TILE_EARTH if yard else TILE_STONE, TILE_GRASS if yard else TILE_MOSS)
	for p in PLATFORMS:
		_solid(p[0], p[1], p[2], 18.0, Color("#3a2e26"), Color("#55604a"), TILE_STONE, TILE_MOSS)
	# Ямы с шипами — в каждом разрыве между участками земли.
	for i in range(1, GROUND.size()):
		var gap_from: float = GROUND[i - 1][1]
		var gap_to: float = GROUND[i][0]
		if gap_to > gap_from:
			_build_spikes(gap_from, gap_to)
	# Стены по краям мира.
	_solid(WORLD_LEFT - 60, WORLD_LEFT, -800, 1500, Color.BLACK, Color.BLACK)
	_solid(WORLD_RIGHT, WORLD_RIGHT + 60, -800, 1500, Color.BLACK, Color.BLACK)
	_build_lights()
	_build_hanging()


## Тёплые огни: столб с фонарём, пламя и мягкое свечение.
func _build_lights() -> void:
	for l in LIGHTS:
		var pos := Vector2(l[0], l[1])
		var color := Color(l[2])
		var outdoor_post: bool = pos.y >= 500.0 and pos.x > 1000.0
		if outdoor_post:
			_rect(self, Vector2(pos.x - 3, pos.y), Vector2(6, GROUND_Y - pos.y), Color("#2a211c"), -4)
			_rect(self, Vector2(pos.x - 7, pos.y - 12), Vector2(14, 14), Color("#3b2f27"), -4)
		var flame := _rect(self, Vector2(pos.x - 3, pos.y - 10), Vector2(6, 8), color.lightened(0.3), -3)
		_add_glow(pos + Vector2(0, -6), color, 2.6, flame)


func _add_glow(pos: Vector2, color: Color, size_scale: float, flicker_target: CanvasItem = null) -> Sprite2D:
	var glow := Sprite2D.new()
	glow.texture = GLOW
	glow.position = pos
	glow.scale = Vector2(size_scale, size_scale)
	glow.modulate = Color(color, 0.55)
	glow.z_index = 4
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = mat
	add_child(glow)
	var tween := create_tween().set_loops()
	var t := randf_range(0.25, 0.45)
	tween.tween_property(glow, "modulate:a", 0.38, t)
	tween.tween_property(glow, "modulate:a", 0.58, t * 1.3)
	if flicker_target:
		var t2 := create_tween().set_loops()
		t2.tween_property(flicker_target, "modulate:a", 0.6, t * 0.8)
		t2.tween_property(flicker_target, "modulate:a", 1.0, t)
	return glow


## Цепи и лианы на переднем плане леса (тёмные, поверх героя).
func _build_hanging() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var x := 1500.0
	while x < 4300.0:
		var length := rng.randf_range(260.0, 520.0)
		if rng.randf() < 0.5:
			# Цепь из звеньев.
			var y := -300.0
			var k := 0
			while y < -300.0 + length:
				var vertical := k % 2 == 0
				_rect(self, Vector2(x - (2 if vertical else 4), y), Vector2(4 if vertical else 8, 10), Color("#0e1216"), 8)
				y += 9.0
				k += 1
		else:
			# Лиана с листьями.
			_rect(self, Vector2(x, -300), Vector2(3, length), Color("#0f1a14"), 8)
			var y2 := -300.0 + 40.0
			while y2 < -300.0 + length:
				_rect(self, Vector2(x + (3 if int(y2) % 2 == 0 else -7), y2), Vector2(7, 4), Color("#142319"), 8)
				y2 += rng.randf_range(18.0, 34.0)
		x += rng.randf_range(260.0, 520.0)


func _build_spikes(x0: float, x1: float) -> void:
	_rect(self, Vector2(x0, SPIKES_Y + 10), Vector2(x1 - x0, 300), Color("#0e0b0c"), -3)
	var spikes := Polygon2D.new()
	var pts := PackedVector2Array()
	var x := x0
	pts.append(Vector2(x0, SPIKES_Y + 12))
	while x < x1:
		var w := minf(18.0, x1 - x)
		pts.append(Vector2(x + w / 2.0, SPIKES_Y - 24))
		pts.append(Vector2(x + w, SPIKES_Y + 12))
		x += w
	spikes.polygon = pts
	spikes.color = Color("#8c8580")
	spikes.z_index = -2
	add_child(spikes)


## Край ямы, к которому вернётся герой после шипов.
func _pit_edge(fall_x: float) -> Vector2:
	var best := Vector2(START_POS)
	for g in GROUND:
		if float(g[1]) <= fall_x + 1.0 and float(g[1]) > best.x:
			best = Vector2(float(g[1]) - 50.0, float(g[2]))
	return best


func _build_props() -> void:
	# Дом Гякана.
	_rect(self, Vector2(60, GROUND_Y - 170), Vector2(240, 170), Color("#8b8275"), -8)
	_rect(self, Vector2(200, GROUND_Y - 105), Vector2(46, 105), Color("#3a2c22"), -8)  # дверь
	_rect(self, Vector2(95, GROUND_Y - 130), Vector2(50, 40), Color("#2a2420"), -8)    # окно
	var roof := Polygon2D.new()
	roof.polygon = PackedVector2Array([Vector2(40, GROUND_Y - 170), Vector2(320, GROUND_Y - 170), Vector2(180, GROUND_Y - 260)])
	roof.color = Color("#3e3229")
	roof.z_index = -8
	add_child(roof)
	_add_interactable(Vector2(180, GROUND_Y), "[E] Осмотреть дом", Story.HOUSE, Vector2(160, 120))

	# Могила дедушки и покосившийся забор.
	_rect(self, Vector2(466, GROUND_Y - 70), Vector2(10, 70), Color("#2a2220"), -6)
	_rect(self, Vector2(448, GROUND_Y - 52), Vector2(46, 9), Color("#2a2220"), -6)
	_rect(self, Vector2(452, GROUND_Y - 14), Vector2(38, 14), Color("#4a3f36"), -6)
	for i in 6:
		_rect(self, Vector2(520 + i * 36, GROUND_Y - 48), Vector2(6, 48), Color("#5a4c40"), -7)
	_rect(self, Vector2(520, GROUND_Y - 38), Vector2(200, 6), Color("#5a4c40"), -7)
	_add_interactable(Vector2(471, GROUND_Y), "[E] Могила дедушки", Story.GRAVE_AGAIN, Vector2(90, 100))

	# Подсказки управления.
	_add_hint(Vector2(560, GROUND_Y - 160), Story.HINT_MOVE)
	_add_hint(Vector2(700, GROUND_Y - 230), Story.HINT_ITEMS)
	_add_hint(Vector2(940, GROUND_Y - 160), Story.HINT_DASH)
	_add_hint(Vector2(1120, GROUND_Y - 230), Story.HINT_ATTACK)
	_add_hint(Vector2(1380, GROUND_Y - 190), Story.HINT_SANITY, 360)

	# Хижина Карги: полуразрушенная, на заднем плане арены.
	_rect(self, Vector2(5050, GROUND_Y - 190), Vector2(280, 190), Color("#2f2830"), -8)
	_rect(self, Vector2(5150, GROUND_Y - 110), Vector2(50, 110), Color("#0d0a0e"), -8)
	var hut_roof := Polygon2D.new()
	hut_roof.polygon = PackedVector2Array([Vector2(5030, GROUND_Y - 190), Vector2(5350, GROUND_Y - 190), Vector2(5240, GROUND_Y - 280), Vector2(5120, GROUND_Y - 250)])
	hut_roof.color = Color("#1f1a21")
	hut_roof.z_index = -8
	add_child(hut_roof)
	# Дверь избушки.
	var door := _add_interactable(Vector2(HUT_DOOR_X, GROUND_Y), "[E] Войти в избушку", [], Vector2(70, 110))
	door.interacted.connect(enter_hut)


func _add_hint(pos: Vector2, text: String, width := 300) -> void:
	var label := Label.new()
	label.text = text
	label.position = pos
	label.size = Vector2(width, 60)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", Color(0.93, 0.88, 0.78))
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("outline_size", 5)
	label.z_index = 2
	add_child(label)


func _add_interactable(pos: Vector2, prompt: String, lines: Array[String], size: Vector2) -> InteractableScript:
	var obj := InteractableScript.new()
	obj.prompt_text = prompt
	obj.lines = lines
	obj.size = size
	obj.position = pos
	add_child(obj)
	return obj


func _art(path: String) -> Texture2D:
	return load(path) if ResourceLoader.exists(path) else null


func _build_zones() -> void:
	for z in DARK_ZONES:
		var zone := DarkZoneScript.new()
		zone.size = Vector2(z[1] - z[0], 1200)
		zone.drain_per_second = z[2]
		zone.darkness = z[3]
		zone.position = Vector2(z[0], GROUND_Y + 200)
		add_child(zone)
	for cx in CHECKPOINTS:
		var cp := CheckpointScript.new()
		cp.position = Vector2(cx, GROUND_Y)
		add_child(cp)


func _item_by_name(item_name) -> ItemData:
	match item_name:
		"kumys": return KUMYS
		"otvar": return OTVAR
	return null


func _build_items_and_enemies() -> void:
	for p in PICKUPS:
		var pickup := PickupScript.new()
		pickup.item = _item_by_name(p[2])
		pickup.position = Vector2(p[0], p[1])
		add_child(pickup)
	for e in ENEMIES:
		var enemy := CreatureScript.new()
		enemy.position = Vector2(e[0], e[1])
		enemy.drop_item = _item_by_name(e[2])
		enemy.sprite_texture = _art(ART_CREATURE)
		add_child(enemy)


func _build_hut_interior() -> void:
	# Темнота вокруг комнаты, стены из брёвен, потолочная балка.
	_rect(self, Vector2(ROOM_LEFT - 400, -700), Vector2(ROOM_RIGHT - ROOM_LEFT + 800, 1800), Color("#0b080a"), -20)
	_tiled(self, Vector2(ROOM_LEFT, 250), Vector2(ROOM_RIGHT - ROOM_LEFT, GROUND_Y - 250), TILE_PLANKS, -12, Color(0.55, 0.5, 0.5))
	_rect(self, Vector2(ROOM_LEFT, 232), Vector2(ROOM_RIGHT - ROOM_LEFT, 22), Color("#241b16"), -10)
	_solid(ROOM_LEFT, ROOM_RIGHT, GROUND_Y, 500.0, Color("#2a201a"), Color("#4a3a2c"), TILE_PLANKS)
	_solid(ROOM_LEFT - 60, ROOM_LEFT, -800, 1500, Color("#1a1310"), Color("#1a1310"))
	_solid(ROOM_RIGHT, ROOM_RIGHT + 60, -800, 1500, Color("#1a1310"), Color("#1a1310"))

	# Окно, очаг, стол.
	_rect(self, Vector2(6620, 330), Vector2(70, 60), Color("#141c2a"), -10)
	_rect(self, Vector2(7180, GROUND_Y - 90), Vector2(150, 90), Color("#4b4641"), -9)
	var fire := _rect(self, Vector2(7215, GROUND_Y - 50), Vector2(80, 40), Color("#d9772b"), -8)
	var flicker := create_tween().set_loops()
	flicker.tween_property(fire, "modulate:a", 0.55, 0.4)
	flicker.tween_property(fire, "modulate:a", 1.0, 0.5)
	_add_glow(Vector2(7255, GROUND_Y - 40), Color("#ff8a3a"), 6.0)
	_add_glow(Vector2(6655, 360), Color("#5a7aa8"), 2.2)  # лунный свет из окна
	_rect(self, Vector2(TABLE_X - 60, GROUND_Y - 62), Vector2(120, 10), Color("#5a4232"), -7)
	_rect(self, Vector2(TABLE_X - 52, GROUND_Y - 52), Vector2(8, 52), Color("#4a3528"), -7)
	_rect(self, Vector2(TABLE_X + 44, GROUND_Y - 52), Vector2(8, 52), Color("#4a3528"), -7)

	# Знак Нижнего мира на стене — проявится в конце.
	_symbol = Polygon2D.new()
	var pts := PackedVector2Array()
	for k in 10:
		var r := 46.0 if k % 2 == 0 else 18.0
		var a := k * TAU / 10.0 - PI / 2.0
		pts.append(Vector2(cos(a), sin(a)) * r)
	_symbol.polygon = pts
	_symbol.position = SYMBOL_POS
	_symbol.color = Color(0.55, 0.15, 0.45, 0.0)
	_symbol.z_index = -9
	add_child(_symbol)

	# Дверь изнутри: попытка уйти запускает разговор и бой; после — финал.
	_rect(self, Vector2(ROOM_DOOR_X - 25, GROUND_Y - 110), Vector2(50, 110), Color("#120d0b"), -9)
	var exit_door := _add_interactable(Vector2(ROOM_DOOR_X, GROUND_Y), "[E] Выйти", [], Vector2(70, 110))
	exit_door.interacted.connect(_on_room_door)

	# Отвар у входа — пригодится в бою.
	var pickup := PickupScript.new()
	pickup.item = OTVAR
	pickup.position = Vector2(ROOM_OTVAR_X, GROUND_Y)
	add_child(pickup)

	# Старуха (пока — человек).
	_staruha = Node2D.new()
	_staruha.position = Vector2(STARUHA_X, GROUND_Y)
	_staruha.z_index = -1
	_staruha.scale = Vector2(1.35, 1.35)
	add_child(_staruha)
	var tex := _art(ART_STARUHA)
	if tex:
		var sprite := Sprite2D.new()
		sprite.texture = tex
		var scale_k := 80.0 / float(tex.get_height())
		sprite.scale = Vector2(scale_k, scale_k)
		sprite.position = Vector2(0, -40)
		sprite.flip_h = true
		_staruha.add_child(sprite)
	else:
		_rect(_staruha, Vector2(34, 58), Vector2(-17, -58), Color("#5b4a3e"))      # платье
		_rect(_staruha, Vector2(40, 26), Vector2(-22, -76), Color("#6e3b34"))      # платок
		_rect(_staruha, Vector2(18, 16), Vector2(-20, -70), Color("#c9b39a"))      # лицо
		_rect(_staruha, Vector2(4, 50), Vector2(-28, -50), Color("#4a3528"))       # клюка


func _build_ui() -> void:
	hud = HudScript.new()
	add_child(hud)
	add_child(OverlayScript.new())
	add_child(InventoryUIScript.new())
	dialogue = DialogueScript.new()
	add_child(dialogue)
	screens = ScreensScript.new()
	add_child(screens)
	screens.respawn_requested.connect(_on_respawn_requested)
	# Затемнение для переходов (вход в избушку, финальная сцена).
	var fade_layer := CanvasLayer.new()
	fade_layer.layer = 15
	add_child(fade_layer)
	_fader = ColorRect.new()
	_fader.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fader.color = Color(0, 0, 0, 0)
	_fader.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_layer.add_child(_fader)


func _spawn_player() -> void:
	player = PlayerScript.new()
	player.sprite_sheet = _art(ART_PLAYER_SHEET)
	player.sprite_texture = _art(ART_PLAYER)
	add_child(player)
	player.set_camera_limits(int(WORLD_LEFT), -400, int(WORLD_RIGHT), int(GROUND_Y + 120))
	if GameState.has_checkpoint:
		player.global_position = GameState.checkpoint
	else:
		player.global_position = START_POS
		GameState.set_checkpoint(START_POS)
		# Начало главы I: Гякан у могилы дедушки.
		player.facing = 1
		await get_tree().create_timer(0.6).timeout
		dialogue.show_lines(Story.GRAVE)


# --- Ход игры --------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if player == null or GameState.is_dead or _falling:
		return
	if _fight_active:
		GameState.sanity -= FIGHT_SANITY_DRAIN * delta
	if player.global_position.y > SPIKES_Y:
		_fall_into_pit()


func _fall_into_pit() -> void:
	_falling = true
	var fall_x := player.global_position.x
	GameState.damage(SPIKE_DAMAGE, SPIKE_SANITY)
	if not GameState.is_dead:
		Inventory.message.emit("Шипы! Гякан выбирается из ямы.")
		player.global_position = _pit_edge(fall_x)
		player.reset_state()
	_falling = false


func _fade(to_black: bool, time := 0.6) -> void:
	var tween := create_tween()
	tween.tween_property(_fader, "color:a", 1.0 if to_black else 0.0, time)
	await tween.finished


# --- Избушка ---------------------------------------------------------------------

## Гякан входит в избушку: затемнение, перенос в комнату, разговор со старухой.
func enter_hut() -> void:
	if _in_hut:
		return
	_in_hut = true
	player.can_move = false
	await _fade(true)
	player.global_position = ROOM_SPAWN
	player.reset_state()
	player.facing = 1
	player.set_camera_limits(int(ROOM_LEFT), -400, int(ROOM_RIGHT), int(GROUND_Y + 120))
	player.camera.reset_smoothing()
	await _fade(false)
	player.can_move = true
	if not GameState.flags.get("met_staruha", false):
		GameState.flags["met_staruha"] = true
		dialogue.show_lines(Story.STARUHA_MEET)
	else:
		Inventory.message.emit("Старуха снова у очага. Она ждала тебя.")


func _on_room_door() -> void:
	if _ending_ready:
		finish_demo()
	elif _fight_active:
		Inventory.message.emit("Дверь не поддаётся!")
	elif GameState.boss_defeated:
		Inventory.message.emit("Сначала стоит осмотреться.")
	elif not _fight_started:
		# Гякан хочет уйти — старуха не отпускает. После её слов начинается бой.
		dialogue.show_lines(Story.STARUHA_LEAVE)
		dialogue.finished.connect(start_boss_fight, CONNECT_ONE_SHOT)


## Старуха сбрасывает человеческий облик — бой с Каргой.
func start_boss_fight() -> void:
	if _fight_started:
		return
	_fight_started = true
	_fader.color = Color(0.9, 0.85, 0.95, 0.9)
	create_tween().tween_property(_fader, "color:a", 0.0, 0.5)
	_staruha.visible = false
	boss = KargaScript.new()
	boss.sprite_texture = _art(ART_KARGA)
	boss.scary_texture = _art(ART_KARGA_SCARY)
	boss.position = Vector2(STARUHA_X, GROUND_Y)
	add_child(boss)
	boss.died.connect(_on_boss_died)
	hud.show_boss(boss)
	boss.activate()
	_fight_active = true
	Inventory.message.emit("Старуха сбрасывает человеческий облик!")


func _on_boss_died() -> void:
	_fight_active = false
	await get_tree().create_timer(1.5).timeout
	Inventory.message.emit("В избушке стало тихо.")
	# На столе — неизвестное питьё.
	_drink = _add_interactable(Vector2(TABLE_X, GROUND_Y), "[E] Неизвестное питьё", Story.DRINK, Vector2(120, 100))
	_drink.once = true
	_rect(_drink, Vector2(-9, -78), Vector2(18, 16), Color("#6b4a3a"))
	_drink.interacted.connect(_on_drink_started)


func _on_drink_started() -> void:
	dialogue.finished.connect(_after_drink, CONNECT_ONE_SHOT)


## Питьё восстанавливает здоровье и рассудок, затем Гякан замечает знак.
func _after_drink() -> void:
	for child in _drink.get_children():
		if child is ColorRect:
			child.visible = false
	var tween := create_tween().set_parallel()
	tween.tween_method(func(v: float): GameState.sanity = v, GameState.sanity, GameState.max_sanity, 2.5)
	tween.tween_method(func(v: float): GameState.hp = int(v), float(GameState.hp), float(GameState.max_hp), 2.5)
	await tween.finished
	await show_symbol()


## Камера показывает знак Нижнего мира на стене.
func show_symbol() -> void:
	player.can_move = false
	var glow := create_tween()
	glow.tween_property(_symbol, "color:a", 0.95, 1.5)
	var cam := Camera2D.new()
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 3.0
	cam.global_position = player.camera.get_screen_center_position()
	add_child(cam)
	cam.make_current()
	cam.global_position = SYMBOL_POS + Vector2(0, 80)
	await get_tree().create_timer(1.6).timeout
	var pulse := create_tween().set_loops()
	pulse.tween_property(_symbol, "scale", Vector2(1.12, 1.12), 0.7)
	pulse.tween_property(_symbol, "scale", Vector2(1.0, 1.0), 0.7)
	dialogue.show_lines(Story.SYMBOL)
	await dialogue.finished
	player.camera.make_current()
	cam.queue_free()
	player.can_move = true
	_ending_ready = true
	Inventory.message.emit("Пора уходить.")


## Гякан выходит из избушки — экран темнеет, «Это было лишь начало...».
func finish_demo() -> void:
	player.can_move = false
	screens.show_ending()


func _on_respawn_requested() -> void:
	# Возрождение: уровень загружается заново, герой появляется у последнего сэргэ.
	GameState.respawn()
	GameState.go_to(GameState.SCENE_LEVEL)
