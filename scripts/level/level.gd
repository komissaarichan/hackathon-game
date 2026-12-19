extends Node2D
## Демоуровень «Путь Гякана»: двор дома → мрачный лес (Чаща) → хижина Карги.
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
const KILL_Y := 780.0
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
	[4500, 5400, 1.5, 0.15],   # логово Карги
]
# Сэргэ — контрольные точки.
const CHECKPOINTS := [1320, 3600, 4420]

const ARENA_TRIGGER_X := 4600.0
const ARENA_GATE_X := 4480.0
const BOSS_X := 5100.0

var player: PlayerScript
var boss: KargaScript
var hud: HudScript
var dialogue: DialogueScript
var screens: ScreensScript
var _boss_started := false
var _falling := false


func _ready() -> void:
	_build_backgrounds()
	_build_terrain()
	_build_props()
	_build_zones()
	_build_items_and_enemies()
	_build_boss()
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


func _solid(x0: float, x1: float, top: float, thickness: float, color: Color, top_color: Color) -> void:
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
	_rect(body, Vector2(x0, top), Vector2(x1 - x0, thickness), color)
	_rect(body, Vector2(x0, top), Vector2(x1 - x0, 6), top_color)


func _zone_colors(x: float) -> Array:
	# [небо, земля, трава] для двора, леса и логова.
	if x < 1400.0:
		return [Color("#7d6f63"), Color("#3b3128"), Color("#5b6a42")]
	elif x < 4300.0:
		return [Color("#27302b"), Color("#231d1a"), Color("#33402f")]
	return [Color("#1c1720"), Color("#1d1719"), Color("#2c2a2e")]


func _build_backgrounds() -> void:
	var bands := [[WORLD_LEFT - 400, 1400], [1400, 4300], [4300, WORLD_RIGHT + 400]]
	for band in bands:
		var colors := _zone_colors(float(band[0]) + 1.0)
		_rect(self, Vector2(band[0], -700), Vector2(band[1] - band[0], 1800), colors[0], -20)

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


func _build_terrain() -> void:
	for g in GROUND:
		var colors := _zone_colors(float(g[0]) + 1.0)
		_solid(g[0], g[1], g[2], 500.0, colors[1], colors[2])
	for p in PLATFORMS:
		_solid(p[0], p[1], p[2], 18.0, Color("#3a2e26"), Color("#55604a"))
	# Стены по краям мира.
	_solid(WORLD_LEFT - 60, WORLD_LEFT, -800, 1500, Color.BLACK, Color.BLACK)
	_solid(WORLD_RIGHT, WORLD_RIGHT + 60, -800, 1500, Color.BLACK, Color.BLACK)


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
	# Слова у входа в логово — сработают один раз автоматически.
	var hut_trigger := Area2D.new()
	hut_trigger.collision_layer = 0
	hut_trigger.collision_mask = 2
	var hs := CollisionShape2D.new()
	var hr := RectangleShape2D.new()
	hr.size = Vector2(40, 200)
	hs.shape = hr
	hs.position = Vector2(4340, GROUND_Y - 100)
	hut_trigger.add_child(hs)
	add_child(hut_trigger)
	hut_trigger.body_entered.connect(_on_hut_trigger.bind(hut_trigger))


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


func _add_interactable(pos: Vector2, prompt: String, lines: Array[String], size: Vector2) -> void:
	var obj := InteractableScript.new()
	obj.prompt_text = prompt
	obj.lines = lines
	obj.size = size
	obj.position = pos
	add_child(obj)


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
		add_child(enemy)


func _build_boss() -> void:
	boss = KargaScript.new()
	boss.position = Vector2(BOSS_X, GROUND_Y)
	add_child(boss)
	boss.died.connect(_on_boss_died)

	var trigger := Area2D.new()
	trigger.collision_layer = 0
	trigger.collision_mask = 2
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(180, 400)
	shape.shape = rect
	shape.position = Vector2(ARENA_TRIGGER_X + 40.0, GROUND_Y - 200)
	trigger.add_child(shape)
	add_child(trigger)
	trigger.body_entered.connect(_on_arena_entered)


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


func _spawn_player() -> void:
	player = PlayerScript.new()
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

func _physics_process(_delta: float) -> void:
	if player == null or GameState.is_dead or _falling:
		return
	if player.global_position.y > KILL_Y:
		_fall_into_pit()


func _fall_into_pit() -> void:
	_falling = true
	GameState.damage(20, 10.0)
	if not GameState.is_dead:
		Inventory.message.emit("Гякан сорвался в пропасть.")
		player.global_position = GameState.checkpoint
		player.reset_state()
	_falling = false


func _on_hut_trigger(body: Node2D, trigger: Area2D) -> void:
	if body.is_in_group("player"):
		trigger.queue_free()
		dialogue.show_lines(Story.HUT)


func _on_arena_entered(body: Node2D) -> void:
	if _boss_started or not body.is_in_group("player"):
		return
	_boss_started = true
	# Ворота арены закрываются за спиной героя.
	call_deferred("_solid", ARENA_GATE_X - 20, ARENA_GATE_X, GROUND_Y - 420, 420.0, Color("#120e13"), Color("#2c2a2e"))
	hud.show_boss(boss)
	boss.activate()
	Inventory.message.emit("Карга почуяла тебя!")


func _on_boss_died() -> void:
	await get_tree().create_timer(2.5).timeout
	screens.show_victory()


func _on_respawn_requested() -> void:
	# Возрождение: уровень загружается заново, герой появляется у последнего сэргэ.
	GameState.respawn()
	GameState.go_to(GameState.SCENE_LEVEL)
