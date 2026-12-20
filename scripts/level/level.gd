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
const WORLD_LEFT := -600.0
const WORLD_RIGHT := 5800.0  # дальше на панораме глухая стена избушки
## Глубина ям: на дне шипы. Коснулся — урон, и Гякан возвращается к краю ямы.
const SPIKES_Y := 690.0
const SPIKE_DAMAGE := 20
const SPIKE_SANITY := 8.0
const START_POS := Vector2(-40, GROUND_Y)

## Нарисованный уровень (панорама художниц, IMG_2831.psd): двор с балаганом и могилой →
## тёмный лес → избушка Карги. Картинка уменьшена в PAINT_SCALE раз и разрезана на куски.
const LEVEL_DIR := "res://assets/level/"
const PAINT_SCALE := 0.43
const PAINT_ORIGIN := Vector2(-600, -62)   # где в мире левый верхний угол панорамы
const PAINT_CHUNKS := 4

# --- Карта уровня ---------------------------------------------------------------
# Земля: [начало x, конец x, верх y]. Между отрезками — ямы с кольями.
const GROUND := [
	[-600, 1580, 600],     # двор и опушка
	[1720, 2710, 600],     # лес
	[2880, 5960, 600],     # глубь леса и избушка
]
# Парящие платформы: [начало x, конец x, верх y].
const PLATFORMS := []
# Враги: [x, y земли, выпадающий предмет или null].
# Каждый обходит участок ±170 px от своей точки и разворачивается у обрывов.
const ENEMIES := [
	[1350, 600, null],      # у края первой ямы
	[1950, 600, null],
	[2550, 600, "otvar"],   # перед большой ямой
	[3350, 600, null],
	[3900, 600, "kumys"],
	[4600, 600, null],
]
# Припасы: [x, y, "kumys" | "otvar"].
const PICKUPS := [
	[300, 600, "kumys"],
	[2150, 600, "otvar"],
	[3150, 600, "kumys"],
	[3650, 600, "otvar"],
]
# Тёмные зоны: [начало x, конец x, потеря рассудка в секунду, затемнение].
const DARK_ZONES := [
	[650, 5100, 0.9, 0.05],    # весь лес понемногу давит на разум
	[1500, 1900, 5.0, 0.2],
	[3500, 4000, 6.0, 0.25],
	[5100, 5960, 1.5, 0.08],   # поляна у избушки
]
# Сэргэ — контрольные точки.
const CHECKPOINTS := [900, 3000, 4300]

# Избушка снаружи (дверь) и внутри (отдельная комната справа от мира).
const HUT_DOOR_X := 5570.0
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
## Через сколько секунд на столе появляется новая бутылка во время боя.
const BOTTLE_RESPAWN := 15.0

## Картинки от художника: положите файл с таким именем — и он появится в игре сам.
const ART_PLAYER := "res://assets/sprites/gyakan.png"
const ART_PLAYER_SHEET := "res://assets/sprites/gyakan_sheet.png"
const ART_CREATURE := "res://assets/sprites/creature_sheet.png"
const ART_HUT_BG := "res://assets/ui/hut_interior.png"
const ART_HOUSE := "res://assets/sprites/house.png"
const ART_KARGA_HUT := "res://assets/sprites/karga_hut.png"
const TILE_STAKES := preload("res://assets/tiles/stakes.png")
const BUILD_PX := 4.5  # постройки крупнее: дверь примерно в рост героя
const STAKE_PX := 3.0
const HUT_BG_FLOOR := 0.80  # доля высоты картинки, где стоит герой
const ART_STARUHA := "res://assets/sprites/staruha.png"
# Пиксельные версии Карги (если их нет — берутся обычные рисунки).
const ART_KARGA := "res://assets/sprites/karga_sheet.png"
const ART_KARGA_SCARY := "res://assets/sprites/karga_scary_sheet.png"
## Дальний фон — обложка игры от художника, медленно сдвигается (параллакс).
const ART_BACKGROUND := "res://assets/ui/background.png"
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
	[-105, 585, "#ffc070"],              # свеча у могилы
	[5777, 410, "#ffb050", "window"],    # окна избушки
]

var player: PlayerScript
var _painted := false
var _forest_text_shown := false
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
var _bottle: Area2D
var _symbol: Sprite2D
var _fader: ColorRect
var _bg_layer: CanvasLayer
var _bg: TextureRect
var _haze: TextureRect
var _far_trunks: Node2D
var _fireflies: CPUParticles2D
var _petals: CPUParticles2D
var _embers: CPUParticles2D
var _pending_particles: Array[CPUParticles2D] = []


func _ready() -> void:
	Sfx.music("music_forest", -13.0)
	Sfx.ambience("amb_forest", -10.0)
	_painted = ResourceLoader.exists(LEVEL_DIR + "bg_0.png")
	if _painted:
		_build_painted()
	else:
		_build_backgrounds()
	_build_terrain()
	_build_props()
	_build_zones()
	_build_items_and_enemies()
	_build_hut_interior()
	_build_atmosphere()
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
		# Тёмная земля на переднем плане, как в Dead Cells: свет — в глубине, тьма — у ног.
		var ground_tint := Color(0.85, 0.8, 0.78) if x0 < 1400.0 else Color(0.5, 0.48, 0.58)
		_tiled(body, Vector2(x0, top), Vector2(x1 - x0, thickness), fill_tex, 0, ground_tint)
		# Тень у кромки, чтобы земля не выглядела плоской.
		_rect(body, Vector2(x0, top), Vector2(x1 - x0, 4), Color(0, 0, 0, 0.35), 1)
		# Чем глубже, тем темнее — как в Dead Cells.
		if thickness > 60.0:
			_depth_shade(body, x0, x1, top, thickness)

	else:
		_rect(body, Vector2(x0, top), Vector2(x1 - x0, thickness), color)
		_rect(body, Vector2(x0, top), Vector2(x1 - x0, 6), top_color)
	if top_tex:
		_tiled(body, Vector2(x0, top - 14), Vector2(x1 - x0, 24), top_tex, 1)


## Чем глубже, тем темнее — как в Dead Cells.
func _depth_shade(body: Node, x0: float, x1: float, top: float, thickness: float) -> void:
	var shade := TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0.0))
	g.set_color(1, Color(0.02, 0.01, 0.02, 0.85))
	var gtex := GradientTexture2D.new()
	gtex.gradient = g
	gtex.fill_to = Vector2(0, 1)
	gtex.width = 4
	gtex.height = 64
	shade.texture = gtex
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.position = Vector2(x0, top + 20)
	shade.size = Vector2(x1 - x0, minf(thickness - 20.0, 220.0))
	shade.z_index = 1
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(shade)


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
		if x > 1250.0:
			_rect(self, Vector2(x, GROUND_Y - h - 300), Vector2(w, h + 300), far, -15)
		if in_forest and rng.randf() < 0.45:
			var near: Color = (_zone_colors(x)[0] as Color).darkened(0.6)
			var h2 := rng.randf_range(350.0, 650.0)
			_rect(self, Vector2(x + 30, GROUND_Y - h2 - 300), Vector2(w + 10, h2 + 300), near, -12)
		x += step


## Панорама художниц: фон с землёй позади героя и деревья-кусты переднего плана перед ним.
func _build_painted() -> void:
	var x := PAINT_ORIGIN.x
	for i in PAINT_CHUNKS:
		var bg_tex: Texture2D = load(LEVEL_DIR + "bg_%d.png" % i)
		var bg := Sprite2D.new()
		bg.texture = bg_tex
		bg.centered = false
		bg.position = Vector2(x, PAINT_ORIGIN.y)
		bg.z_index = -30
		add_child(bg)
		var fg_path := LEVEL_DIR + "fg_%d.png" % i
		if ResourceLoader.exists(fg_path):
			var fg := Sprite2D.new()
			fg.texture = load(fg_path)
			fg.centered = false
			fg.position = bg.position
			fg.z_index = 15
			fg.modulate = Color(1, 1, 1, 0.94)
			add_child(fg)
		x += bg_tex.get_width()
	# Туман в лесу поверх картинки.
	for fx_x in [1200.0, 2200.0, 3200.0, 4200.0, 5100.0]:
		_add_fog(Vector2(fx_x, GROUND_Y - 160))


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
	if player == null:
		return
	var cam_x := player.camera.get_screen_center_position().x
	if _bg:
		_update_far_bg(cam_x)
	# Частицы: светлячки и листья — в лесу, угольки — в избушке.
	var in_forest := cam_x > 650.0 and cam_x < 5600.0 and not _in_hut
	if _fireflies:
		_fireflies.emitting = in_forest
		_petals.emitting = in_forest
		_embers.emitting = _in_hut


func _update_far_bg(cam_x: float) -> void:
	var view := get_viewport().get_visible_rect().size
	var travel := (WORLD_RIGHT - WORLD_LEFT) * BG_PARALLAX
	_bg.size = Vector2(view.x + travel, view.y)
	_bg.position = Vector2(-clampf(cam_x - WORLD_LEFT, 0.0, WORLD_RIGHT - WORLD_LEFT) * BG_PARALLAX, 0)
	# Двор светлее, лес темнее и зеленее, у избушки почти ночь.
	var t := clampf((cam_x - 900.0) / 1400.0, 0.0, 1.0)
	var t2 := clampf((cam_x - 4000.0) / 900.0, 0.0, 1.0)
	var tint := Color(0.95, 0.88, 0.8).lerp(Color(0.32, 0.45, 0.58), t).lerp(Color(0.26, 0.22, 0.34), t2)
	_bg.modulate = tint
	_bg_layer.visible = not _in_hut
	if _far_trunks:
		_far_trunks.modulate.a = t * (1.0 - t2 * 0.6)
	if _haze:
		_haze.modulate = Color(0.95, 0.75, 0.6, 0.35).lerp(Color(0.45, 0.85, 0.9, 0.55), t).lerp(Color(0.55, 0.35, 0.6, 0.5), t2)


func _build_terrain() -> void:
	for g in GROUND:
		var colors := _zone_colors(float(g[0]) + 1.0)
		var yard: bool = float(g[0]) < 1400.0
		if _painted:
			# Земля нарисована на панораме — здесь только невидимая опора.
			_solid(g[0], g[1], g[2], 500.0, Color(0, 0, 0, 0), Color(0, 0, 0, 0))
		else:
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
	if not _painted:
		_build_hanging()


## Тёплые огни: столб с фонарём, пламя и мягкое свечение.
func _build_lights() -> void:
	for l in LIGHTS:
		var pos := Vector2(l[0], l[1])
		var color := Color(l[2])
		if l.size() > 3:
			# Окно: только мягкое свечение, без огонька поверх рисунка.
			_add_glow(pos + Vector2(0, -6), color, 2.2)
			continue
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


const PIT_OPENING := Vector2(33, 425)   # края провала на рисунке ямы (px)

func _build_spikes(x0: float, x1: float) -> void:
	var pit_tex := _art(LEVEL_DIR + "pit.png")
	if _painted and pit_tex:
		# Нарисованный провал с кольями: растягиваем так, чтобы края совпали с краями ямы.
		var pit := Sprite2D.new()
		pit.texture = pit_tex
		pit.centered = false
		var sx := (x1 - x0 + 50.0) / (PIT_OPENING.y - PIT_OPENING.x)
		var mid := (PIT_OPENING.x + PIT_OPENING.y) / 2.0
		pit.scale = Vector2(sx, 0.55)
		pit.position = Vector2((x0 + x1) / 2.0 - mid * sx, GROUND_Y - 6.0)
		pit.z_index = -3
		add_child(pit)
		# Красноватый отсвет на кольях и бледная кромка — чтобы яма читалась в тёмном лесу.
		_add_glow(Vector2((x0 + x1) / 2.0, GROUND_Y + 95.0), Color("#b0403a"), 2.2)
		_rect(self, Vector2(x0 - 22.0, GROUND_Y - 3.0), Vector2(x1 - x0 + 44.0, 3.0), Color(0.75, 0.7, 0.65, 0.35), -2)
		return
	# Стенки и глубина ямы: земля темнеет книзу, фон сквозь яму не просвечивает.
	var pit := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color("#2a1f1a"))
	grad.set_color(1, Color("#070506"))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 64
	pit.texture = gt
	pit.position = Vector2(x0, GROUND_Y + 6)
	pit.size = Vector2(x1 - x0, SPIKES_Y + 10 - GROUND_Y - 6)
	pit.stretch_mode = TextureRect.STRETCH_SCALE
	pit.z_index = -3
	pit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pit)
	_rect(self, Vector2(x0, SPIKES_Y + 10), Vector2(x1 - x0, 300), Color("#0e0b0c"), -3)
	# Заострённые колья с кровью на остриях.
	var stakes := TextureRect.new()
	stakes.texture = TILE_STAKES
	stakes.stretch_mode = TextureRect.STRETCH_TILE
	stakes.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stakes.scale = Vector2(STAKE_PX, STAKE_PX)
	stakes.size = Vector2((x1 - x0) / STAKE_PX, TILE_STAKES.get_height())
	stakes.position = Vector2(x0, SPIKES_Y + 22 - TILE_STAKES.get_height() * STAKE_PX)
	stakes.z_index = -2
	stakes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stakes)
	# Отсвет снизу, чтобы колья читались в темноте ямы.
	_add_glow(Vector2((x0 + x1) / 2.0, SPIKES_Y), Color("#a8403a"), 1.6)


func _building(path: String, foot: Vector2, px := BUILD_PX) -> void:
	var tex := _art(path)
	if tex == null:
		return
	var sprite := Sprite2D.new()
	sprite.texture = tex
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2(px, px)
	sprite.position = foot - Vector2(0, (tex.get_height() - 1) * px)
	sprite.modulate = Color(0.84, 0.8, 0.78)  # в тон туману
	sprite.z_index = -8
	add_child(sprite)


func _add_smoke(pos: Vector2) -> void:
	var p := CPUParticles2D.new()
	p.position = pos
	p.amount = 14
	p.lifetime = 4.0
	p.direction = Vector2(0.3, -1)
	p.spread = 12.0
	p.gravity = Vector2(6, -4)
	p.initial_velocity_min = 14.0
	p.initial_velocity_max = 22.0
	p.scale_amount_min = 5.0
	p.scale_amount_max = 9.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.75, 0.72, 0.68, 0.35))
	ramp.set_color(1, Color(0.6, 0.58, 0.56, 0.0))
	p.color_ramp = ramp
	p.z_index = -9
	add_child(p)


## Край ямы, к которому вернётся герой после шипов.
func _pit_edge(fall_x: float) -> Vector2:
	var best := Vector2(START_POS)
	for g in GROUND:
		if float(g[1]) <= fall_x + 1.0 and float(g[1]) > best.x:
			best = Vector2(float(g[1]) - 50.0, float(g[2]))
	return best


func _build_props() -> void:
	# Дом Гякана — якутский балаган: наклонные стены в глине, дёрновая крыша, ледяное окно.
	if not _painted:
		_building(ART_HOUSE, Vector2(-360, GROUND_Y), 3.0)  # тот же пиксель, что у героя
		_add_smoke(Vector2(84, GROUND_Y - 456))
	_add_interactable(Vector2(-437, GROUND_Y), "[E] Осмотреть дом", Story.HOUSE, Vector2(160, 120))

	# Могила дедушки и покосившийся забор (на панораме они уже нарисованы).
	if not _painted:
		_rect(self, Vector2(466, GROUND_Y - 70), Vector2(10, 70), Color("#2a2220"), -6)
		_rect(self, Vector2(448, GROUND_Y - 52), Vector2(46, 9), Color("#2a2220"), -6)
		_rect(self, Vector2(452, GROUND_Y - 14), Vector2(38, 14), Color("#4a3f36"), -6)
		for i in 6:
			_rect(self, Vector2(520 + i * 36, GROUND_Y - 48), Vector2(6, 48), Color("#5a4c40"), -7)
		_rect(self, Vector2(520, GROUND_Y - 38), Vector2(200, 6), Color("#5a4c40"), -7)
	_add_interactable(Vector2(-151, GROUND_Y), "[E] Могила дедушки", Story.GRAVE_AGAIN, Vector2(90, 100))

	# Подсказки управления.

	# Избушка Карги: покосившийся сруб, гнилая крыша, череп на колу у входа.
	if not _painted:
		_building(ART_KARGA_HUT, Vector2(HUT_DOOR_X - 293, GROUND_Y))
	# Дверь избушки.
	var door := _add_interactable(Vector2(HUT_DOOR_X, GROUND_Y), "[E] Войти в избушку", [], Vector2(70, 110))
	door.interacted.connect(enter_hut)


func _add_hint(pos: Vector2, text: String, width := 300) -> void:
	var label := Label.new()
	label.text = text
	label.position = pos
	# Переносы строк заданы прямо в тексте (Story.HINT_*).
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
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


# --- Атмосфера (по мотивам Dead Cells) -------------------------------------------

func _vase(base: Vector2, k: float) -> void:
	var v := Polygon2D.new()
	v.polygon = PackedVector2Array([Vector2(-8, 0), Vector2(-14, -16), Vector2(-12, -30), Vector2(-6, -36),
		Vector2(-7, -44), Vector2(7, -44), Vector2(6, -36), Vector2(12, -30), Vector2(14, -16), Vector2(8, 0)])
	v.position = base
	v.scale = Vector2(k, k)
	v.color = Color("#4b2f3a")
	v.z_index = -6
	add_child(v)


func _cage(base: Vector2) -> void:
	var c := Color("#2b2522")
	_rect(self, Vector2(base.x - 30, base.y - 6), Vector2(60, 6), c, -6)
	_rect(self, Vector2(base.x - 30, base.y - 86), Vector2(60, 6), c, -6)
	for i in 6:
		_rect(self, Vector2(base.x - 30 + i * 11, base.y - 84), Vector2(3, 80), c, -6)
	var dome := Polygon2D.new()
	dome.polygon = PackedVector2Array([Vector2(-30, -86), Vector2(-20, -102), Vector2(0, -110), Vector2(20, -102), Vector2(30, -86)])
	dome.position = base
	dome.color = c
	dome.z_index = -6
	add_child(dome)


func _build_atmosphere() -> void:
	# 1. Свечение (bloom): яркие огни мягко «растекаются».
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_strength = 1.05
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 0.72
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	# 2. Дымка над дальним фоном: глубина и цвет зоны.
	var haze_layer := CanvasLayer.new()
	haze_layer.layer = -5
	add_child(haze_layer)
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.0))
	grad.set_color(1, Color(1, 1, 1, 1.0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	_haze = TextureRect.new()
	_haze.texture = tex
	_haze.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_haze.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_haze.mouse_filter = Control.MOUSE_FILTER_IGNORE
	haze_layer.add_child(_haze)

	# 3. Светлые стволы в туманной глубине леса (медленный параллакс).
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	if not _painted:
		_build_far_trunks(rng)

	# 4. Лучи света сквозь кроны.
	_build_rays(rng)

	# 5. Тёмные заросли на переднем плане (на панораме они уже нарисованы).
	if not _painted:
		for g in GROUND:
			var gx: float = float(g[0]) + rng.randf_range(40.0, 200.0)
			while gx < float(g[1]) - 60.0:
				if gx > 1300.0:
					_add_bush(Vector2(gx, float(g[2]) + 6.0), rng)
				gx += rng.randf_range(260.0, 520.0)

	# 6. Частицы: светлячки, падающие красные листья, угольки в избушке.
	_fireflies = _ambient_particles(Color(0.6, 1.0, 0.85), 26, Vector2(0, -6), 1.0, 2.5)
	_petals = _ambient_particles(Color(0.75, 0.15, 0.2), 18, Vector2(0, 40), 3.0, 4.0)
	_petals.angular_velocity_min = -180.0
	_petals.angular_velocity_max = 180.0
	_petals.direction = Vector2(0.4, 1.0)
	_embers = _ambient_particles(Color(1.0, 0.6, 0.25), 30, Vector2(0, -30), 1.5, 3.0)
	_embers.emitting = false


func _build_far_trunks(rng: RandomNumberGenerator) -> void:
	var far := Parallax2D.new()
	far.scroll_scale = Vector2(0.45, 1.0)
	far.z_index = -16
	add_child(far)
	_far_trunks = far
	var x := 1400.0 * 0.45
	while x < 4600.0 * 0.45:
		var w := rng.randf_range(18.0, 46.0)
		var trunk_color := Color(0.62, 0.82, 0.86, rng.randf_range(0.18, 0.32))
		_rect(far, Vector2(x, -500), Vector2(w, 1100), trunk_color)
		x += rng.randf_range(45.0, 110.0)


func _build_rays(rng: RandomNumberGenerator) -> void:
	for rx in [1150.0, 2050.0, 3150.0, 3850.0, 4650.0]:
		var ray := Polygon2D.new()
		ray.polygon = PackedVector2Array([Vector2(0, -350), Vector2(70, -350), Vector2(260, GROUND_Y), Vector2(110, GROUND_Y)])
		ray.position = Vector2(rx, 0)
		ray.color = Color(0.7, 0.95, 1.0, 0.07)
		ray.z_index = -10
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		ray.material = mat
		add_child(ray)
		var pulse := create_tween().set_loops()
		pulse.tween_property(ray, "color:a", 0.13, rng.randf_range(2.0, 3.5))
		pulse.tween_property(ray, "color:a", 0.05, rng.randf_range(2.0, 3.5))


func _add_bush(base: Vector2, rng: RandomNumberGenerator) -> void:
	var bush := Polygon2D.new()
	var pts := PackedVector2Array()
	var width := rng.randf_range(50.0, 110.0)
	pts.append(Vector2(-width / 2.0, 0))
	var n := 9
	for i in n:
		var px := lerpf(-width / 2.0, width / 2.0, (i + 0.5) / n)
		var py := -rng.randf_range(12.0, 34.0) * (1.0 - absf(px) / width)
		pts.append(Vector2(px, py))
	pts.append(Vector2(width / 2.0, 0))
	bush.polygon = pts
	bush.position = base
	bush.color = Color("#0b0d12")
	bush.z_index = 9
	add_child(bush)


## Частицы вокруг героя (в мировых координатах): летят, мерцают, гаснут.
func _ambient_particles(color: Color, amount: int, gravity: Vector2, scale_min: float, scale_max: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount = amount
	p.lifetime = 5.0
	p.preprocess = 3.0
	p.local_coords = false
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(640, 300)
	p.position = Vector2(0, -160)
	p.direction = Vector2(0, -1)
	p.spread = 180.0
	p.gravity = gravity
	p.initial_velocity_min = 4.0
	p.initial_velocity_max = 22.0
	p.scale_amount_min = scale_min
	p.scale_amount_max = scale_max
	p.color = color
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.add_point(0.3, Color(1, 1, 1, 1))
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0))
	p.color_ramp = fade
	p.z_index = 6
	p.emitting = false
	# Частицы следуют за героем: эмиттер — его дочерний узел.
	_pending_particles.append(p)
	return p


func _build_hut_interior() -> void:
	# Темнота вокруг комнаты, стены из брёвен, потолочная балка.
	_rect(self, Vector2(ROOM_LEFT - 400, -700), Vector2(ROOM_RIGHT - ROOM_LEFT + 800, 1800), Color("#0b080a"), -20)
	# Нарисованный интерьер избушки (арт художниц): дверной проём слева, очаг справа.
	var hut_bg := _art(ART_HUT_BG)
	if hut_bg:
		var bg := Sprite2D.new()
		bg.texture = hut_bg
		bg.centered = false
		var k := (ROOM_RIGHT - ROOM_LEFT) / float(hut_bg.get_width())
		bg.scale = Vector2(k, k)
		# Линия, по которой ходит герой, — середина нарисованного пола.
		bg.position = Vector2(ROOM_LEFT, GROUND_Y - HUT_BG_FLOOR * hut_bg.get_height() * k)
		bg.z_index = -12
		add_child(bg)
		_solid(ROOM_LEFT, ROOM_RIGHT, GROUND_Y, 500.0, Color(0, 0, 0, 0), Color(0, 0, 0, 0))
		# Живой огонь поверх нарисованного очага.
		_add_glow(Vector2(7300, GROUND_Y - 235), Color("#ff8a3a"), 7.0)
		_add_glow(Vector2(7300, GROUND_Y - 120), Color("#ff6a2a"), 3.5)
	else:
		_tiled(self, Vector2(ROOM_LEFT, 60), Vector2(ROOM_RIGHT - ROOM_LEFT, GROUND_Y - 60), TILE_PLANKS, -12, Color(0.55, 0.5, 0.5))
		_rect(self, Vector2(ROOM_LEFT, 40), Vector2(ROOM_RIGHT - ROOM_LEFT, 26), Color("#241b16"), -10)
		_solid(ROOM_LEFT, ROOM_RIGHT, GROUND_Y, 500.0, Color("#2a201a"), Color("#4a3a2c"), TILE_PLANKS)
		_rect(self, Vector2(7180, GROUND_Y - 90), Vector2(150, 90), Color("#4b4641"), -9)
		var fire := _rect(self, Vector2(7215, GROUND_Y - 50), Vector2(80, 40), Color("#d9772b"), -8)
		var flicker := create_tween().set_loops()
		flicker.tween_property(fire, "modulate:a", 0.55, 0.4)
		flicker.tween_property(fire, "modulate:a", 1.0, 0.5)
		_add_glow(Vector2(7255, GROUND_Y - 40), Color("#ff8a3a"), 6.0)
		_rect(self, Vector2(ROOM_DOOR_X - 25, GROUND_Y - 110), Vector2(50, 110), Color("#120d0b"), -9)
	_solid(ROOM_LEFT - 60, ROOM_LEFT, -800, 1500, Color("#0b080a"), Color("#0b080a"))
	_solid(ROOM_RIGHT, ROOM_RIGHT + 60, -800, 1500, Color("#0b080a"), Color("#0b080a"))

	# Стол с чороном и огарком — на него встанет бутылка отвара.
	_prop("table", Vector2(TABLE_X, GROUND_Y), 0.75, -7)

	# Знак Нижнего мира на стене — проявится в конце.
	# Знак абааһы: круг, глаз-ромб и загнутые когти. Проступает светящимся, когда Карга побеждена.
	_symbol = Sprite2D.new()
	_symbol.texture = _art("res://assets/props/lower_sign.png")
	_symbol.position = SYMBOL_POS
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_symbol.material = add_mat
	# Настенные факелы по бокам от знака — живое пламя.
	for sx in [SYMBOL_POS.x - 150.0, SYMBOL_POS.x + 150.0]:
		_torch(Vector2(sx, 452))
	# Утварь: туесок из бересты, горшок, сушёные травы, конский череп на полке.
	_prop("tuesok", Vector2(6500, GROUND_Y), 0.9, -6)
	_prop("pot", Vector2(6556, GROUND_Y), 0.85, -6)
	_prop("pot", Vector2(6880, GROUND_Y), 1.1, -6)
	_prop("skull", Vector2(6965, 330), 0.9, -8)
	for hx in [6700.0, 6830.0, 7060.0]:
		_prop("herbs", Vector2(hx, 250), 1.0, -8, false)
	_symbol.modulate = Color(1, 1, 1, 0.0)
	_symbol.z_index = -9
	add_child(_symbol)

	# Дверь изнутри: попытка уйти запускает разговор и бой; после — финал.
	var exit_door := _add_interactable(Vector2(ROOM_DOOR_X, GROUND_Y), "[E] Выйти", [], Vector2(70, 110))
	exit_door.interacted.connect(_on_room_door)
	var exit_area := Area2D.new()
	exit_area.collision_layer = 0
	exit_area.collision_mask = 2
	var es := CollisionShape2D.new()
	var er := RectangleShape2D.new()
	er.size = Vector2(60, 140)
	es.shape = er
	es.position = Vector2(ROOM_DOOR_X, GROUND_Y - 70)
	exit_area.add_child(es)
	add_child(exit_area)
	exit_area.body_entered.connect(_on_exit_area)

	# Отвар у входа — пригодится в бою.
	var pickup := PickupScript.new()
	pickup.item = OTVAR
	pickup.position = Vector2(ROOM_OTVAR_X, GROUND_Y)
	add_child(pickup)

	# Старуха (пока — человек).
	_staruha = Node2D.new()
	_staruha.position = Vector2(STARUHA_X, GROUND_Y)
	_staruha.z_index = -1
	add_child(_staruha)
	var tex := _art(ART_STARUHA)
	if tex:
		var sprite := Sprite2D.new()
		sprite.texture = tex
		var scale_k := 165.0 / float(tex.get_height())   # сгорбленная, ниже Гякана
		sprite.scale = Vector2(scale_k, scale_k)
		sprite.position = Vector2(0, -165.0 / 2.0)
		_staruha.add_child(sprite)
		# Еле заметно покачивается, опираясь на клюку.
		var sway := create_tween().set_loops()
		sway.tween_property(sprite, "rotation", 0.025, 1.6).set_trans(Tween.TRANS_SINE)
		sway.tween_property(sprite, "rotation", -0.01, 1.6).set_trans(Tween.TRANS_SINE)
	else:
		_rect(_staruha, Vector2(-17, -58), Vector2(34, 58), Color("#5b4a3e"))      # платье
		_rect(_staruha, Vector2(-22, -76), Vector2(40, 26), Color("#6e3b34"))      # платок
		_rect(_staruha, Vector2(-20, -70), Vector2(18, 16), Color("#c9b39a"))      # лицо
		_rect(_staruha, Vector2(-28, -50), Vector2(4, 50), Color("#4a3528"))       # клюка


## Предмет обстановки: нижний край (или верх, если hang) встаёт в точку pos.
func _prop(file: String, pos: Vector2, k: float, z: int, standing := true) -> Sprite2D:
	var tex := _art("res://assets/props/%s.png" % file)
	if tex == null:
		return null
	var sp := Sprite2D.new()
	sp.texture = tex
	sp.scale = Vector2(k, k)
	sp.position = pos - Vector2(0, tex.get_height() * k / 2.0) if standing else pos + Vector2(0, tex.get_height() * k / 2.0)
	sp.z_index = z
	sp.modulate = Color(0.85, 0.8, 0.78)
	add_child(sp)
	return sp


## Факел: рукоять на стене и живое пламя частицами с мерцающим светом.
func _torch(pos: Vector2) -> void:
	_prop("torch", pos, 0.8, -8)
	var head := pos + Vector2(0, -80)
	var fire := CPUParticles2D.new()
	fire.position = head
	fire.amount = 46
	fire.lifetime = 0.7
	fire.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	fire.emission_sphere_radius = 5.0
	fire.direction = Vector2(0, -1)
	fire.spread = 14.0
	fire.gravity = Vector2(0, -90)
	fire.initial_velocity_min = 20.0
	fire.initial_velocity_max = 45.0
	fire.scale_amount_min = 6.0
	fire.scale_amount_max = 12.0
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0.1))
	fire.scale_amount_curve = curve
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.95, 0.7, 1.0))
	ramp.add_point(0.35, Color(1.0, 0.6, 0.2, 0.9))
	ramp.set_color(1, Color(0.6, 0.15, 0.1, 0.0))
	fire.color_ramp = ramp
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	fire.material = mat
	fire.z_index = -7
	add_child(fire)
	_add_glow(head, Color("#ff9a48"), 4.6)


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
	player.set_camera_limits(int(WORLD_LEFT), int(PAINT_ORIGIN.y) if _painted else -400, int(WORLD_RIGHT), int(SPIKES_Y + 130) if _painted else int(SPIKES_Y + 70))
	for p in _pending_particles:
		player.add_child(p)
	if GameState.has_checkpoint:
		player.global_position = GameState.checkpoint
	else:
		player.global_position = START_POS
		GameState.set_checkpoint(START_POS)
		# Начало главы I: Гякан у могилы дедушки.
		player.facing = 1
		# Игра открывается сразу разговором; интерфейс появится, когда он закончится.
		hud.visible = false
		player.can_move = false
		await get_tree().process_frame
		dialogue.show_lines(Story.GRAVE)


# --- Ход игры --------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if player == null or GameState.is_dead or _falling:
		return
	if _fight_active:
		GameState.sanity -= FIGHT_SANITY_DRAIN * delta
	if not _forest_text_shown and not _in_hut and player.global_position.x > 760.0:
		_forest_text_shown = true
		_fading_text("Тьма леса забирает рассудок…")
	if player.global_position.y > SPIKES_Y:
		_fall_into_pit()


## Тихая надпись вверху экрана: проявляется, держится и тает.
func _fading_text(text: String) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 6
	add_child(layer)
	var label := Label.new()
	label.text = text
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	label.offset_left = -400
	label.offset_right = 400
	label.offset_top = 70
	label.offset_bottom = 120
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 28)
	label.add_theme_color_override("font_color", Color(0.78, 0.74, 0.7))
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("outline_size", 8)
	label.modulate.a = 0.0
	layer.add_child(label)
	var tw := create_tween()
	tw.tween_property(label, "modulate:a", 1.0, 1.8)
	tw.tween_interval(3.2)
	tw.tween_property(label, "modulate:a", 0.0, 2.2)
	tw.tween_callback(layer.queue_free)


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
	Sfx.play("door", 0.05)
	await _fade(true)
	Sfx.ambience("amb_hut", -9.0)
	Sfx.music("music_forest", -18.0)
	player.global_position = ROOM_SPAWN
	player.reset_state()
	player.facing = 1
	player.set_camera_limits(int(ROOM_LEFT), 40, int(ROOM_RIGHT), int(GROUND_Y + 120))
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
	elif not _fight_started:
		# Гякан хочет уйти — старуха не отпускает. После её слов начинается бой.
		dialogue.show_lines(Story.STARUHA_LEAVE)
		dialogue.finished.connect(start_boss_fight, CONNECT_ONE_SHOT)


## Старуха сбрасывает человеческий облик — бой с Каргой.
func start_boss_fight() -> void:
	if _fight_started:
		return
	_fight_started = true
	Sfx.play("transform", 0.0)
	Sfx.music("music_boss", -9.0)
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
	_spawn_bottle()
	Inventory.message.emit("Старуха сбрасывает человеческий облик!")


func _on_boss_died() -> void:
	_fight_active = false
	if _bottle and is_instance_valid(_bottle):
		_bottle.queue_free()
	await get_tree().create_timer(1.5).timeout
	# Знак Нижнего мира проступает на стене, путь к выходу свободен.
	var glow := create_tween()
	glow.tween_property(_symbol, "modulate:a", 0.85, 2.0)
	var pulse := create_tween().set_loops()
	pulse.tween_property(_symbol, "scale", Vector2(1.08, 1.08), 1.2).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(_symbol, "scale", Vector2(1.0, 1.0), 1.2).set_trans(Tween.TRANS_SINE)
	var spin := create_tween().set_loops()
	spin.tween_property(_symbol, "rotation", TAU, 40.0).as_relative()
	_ending_ready = true
	Inventory.message.emit("В избушке стало тихо. Пора уходить.")


## Бутылка на столе во время боя: Гякан хватает её и сразу пьёт — рассудок восстанавливается.
## Если её выпили, через BOTTLE_RESPAWN секунд на столе появляется новая.
func _spawn_bottle() -> void:
	if not _fight_active:
		return
	_bottle = PickupScript.new()
	_bottle.item = OTVAR
	_bottle.auto_use = true
	_bottle.position = Vector2(TABLE_X, GROUND_Y - 62)
	add_child(_bottle)
	_bottle.tree_exited.connect(_on_bottle_taken)


func _on_bottle_taken() -> void:
	if not _fight_active or not is_inside_tree():
		return
	await get_tree().create_timer(BOTTLE_RESPAWN).timeout
	_spawn_bottle()


## Дошёл до двери после боя — выходит сам, без кнопки.
func _on_exit_area(body: Node2D) -> void:
	if _ending_ready and body.is_in_group("player") and player.can_move:
		finish_demo()


## Гякан выходит из избушки — экран темнеет, «Это было лишь начало...».
func finish_demo() -> void:
	# Гякан замирает у выхода, экран медленно темнеет.
	player.can_move = false
	player.velocity = Vector2.ZERO
	Sfx.stop_all(3.0)
	Sfx.play("ending", 0.0)
	screens.show_ending()


func _on_respawn_requested() -> void:
	# Возрождение: уровень загружается заново, герой появляется у последнего сэргэ.
	GameState.respawn()
	GameState.go_to(GameState.SCENE_LEVEL)
