extends Node
## Автотест демоуровня: запускается без окна и проверяет основные механики.
## godot --headless --path . res://tests/smoke_test.tscn

var level: Node
var results: Array[String] = []
var failed := 0


func _ready() -> void:
	GameState.new_game()
	level = load("res://scenes/level.tscn").instantiate()
	add_child(level)
	await _wait(1.0)
	await _run()
	print("\n===== SMOKE TEST =====")
	for r in results:
		print(r)
	print("FAILED: %d" % failed)
	get_tree().quit(1 if failed > 0 else 0)


func _check(name: String, ok: bool, extra := "") -> void:
	results.append(("[OK]   " if ok else "[FAIL] ") + name + ("  " + extra if extra != "" else ""))
	if not ok:
		failed += 1


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _hold(action: StringName, seconds: float) -> void:
	Input.action_press(action)
	await _wait(seconds)
	Input.action_release(action)


func _run() -> void:
	var player = level.player
	_check("player spawned", player != null)

	# Патруль: враги ходят сами, пока героя нет рядом, и не уходят за край.
	var enemies: Array = []
	for child in level.get_children():
		if "patrol_distance" in child:
			enemies.append(child)
	var start_x: Array = []
	for e in enemies:
		start_x.append(e.global_position.x)
	var min_x: Array = start_x.duplicate()
	var max_x: Array = start_x.duplicate()
	for t in 30:
		await _wait(0.2)
		for i in enemies.size():
			min_x[i] = minf(min_x[i], enemies[i].global_position.x)
			max_x[i] = maxf(max_x[i], enemies[i].global_position.x)
	var moving := 0
	var fell := 0
	for i in enemies.size():
		if max_x[i] - min_x[i] > 100.0:
			moving += 1
		if enemies[i].global_position.y > 620.0:
			fell += 1
	_check("enemies patrol on their own", moving == enemies.size(), "%d/%d moving" % [moving, enemies.size()])
	_check("enemies stay on ground", fell == 0, "fell=%d" % fell)
	_check("intro dialogue opened", level.dialogue.is_open())
	level.dialogue._close()
	await _wait(0.2)
	_check("player can move after dialogue", player.can_move)

	var x0: float = player.global_position.x
	await _hold(&"move_right", 0.8)
	_check("walks right", player.global_position.x > x0 + 80.0, "dx=%.0f" % (player.global_position.x - x0))
	_check("standing on floor", player.is_on_floor())

	# Анимация: при беге меняются кадры, на месте — стойка.
	var seen := {}
	Input.action_press(&"move_left")
	for i in 8:
		await _wait(0.06)
		seen[player._sprite.frame] = true
	Input.action_release(&"move_left")
	_check("run animation cycles frames", player._use_sheet and seen.size() >= 6, "frames=%s" % str(seen.keys()))
	_check("sprite mirrors when running left", player._sprite.flip_h)
	await _wait(0.4)
	_check("idle animation when standing", player._anim == "idle", player._anim)

	Input.action_press(&"jump")
	await _wait(0.1)
	Input.action_release(&"jump")
	_check("jumps", player.global_position.y < 590.0, "y=%.0f" % player.global_position.y)
	await _wait(1.0)

	# Яма с шипами: урон и возврат к краю ямы.
	GameState.hp = GameState.max_hp
	player.global_position = Vector2(2010, 640)
	await _wait(0.6)
	_check("spike pit hurts", GameState.hp < GameState.max_hp, "hp=%d" % GameState.hp)
	_check("returned to pit edge", absf(player.global_position.x - 1900.0) < 30.0 and player.global_position.y < 610.0,
		"pos=%s" % str(player.global_position))
	GameState.hp = GameState.max_hp
	player.global_position = Vector2(900, 598)
	await _wait(1.0)

	# Дэш.
	player.facing = 1
	var xd: float = player.global_position.x
	Input.action_press(&"dash")
	await _wait(0.05)
	Input.action_release(&"dash")
	await _wait(0.2)
	_check("dashes", player.global_position.x > xd + 60.0, "dx=%.0f" % (player.global_position.x - xd))

	# Бой с порождением.
	var killed_before := GameState.killed
	var target = enemies[0]
	for i in 6:
		if not is_instance_valid(target) or target.hp <= 0:
			break
		player.global_position = Vector2(target.global_position.x - 40.0, 598)
		player.facing = 1
		await _wait(0.05)
		player._attack_cd = 0.0
		player._attack()
		await _wait(0.35)
	_check("kills creature", GameState.killed > killed_before, "killed=%d" % GameState.killed)

	# Тёмная зона.
	GameState.hp = GameState.max_hp
	player.global_position = Vector2(3800, 598)
	var s0 := GameState.sanity
	await _wait(1.5)
	_check("dark zone drains sanity", GameState.sanity < s0 - 4.0, "%.1f -> %.1f" % [s0, GameState.sanity])

	# Припас.
	var otvar_before := Inventory.count_of(&"otvar")
	player.global_position = Vector2(3700, 598)
	await _wait(0.4)
	_check("picks up otvar", Inventory.count_of(&"otvar") > otvar_before)
	var s1 := GameState.sanity
	Inventory.use_by_id(&"otvar")
	_check("otvar restores sanity", GameState.sanity > s1, "%.1f -> %.1f" % [s1, GameState.sanity])

	# Низкий рассудок усиливает удар.
	var normal := GameState.get_attack()
	GameState.sanity = 40.0
	_check("low sanity boosts damage", GameState.get_attack() > normal, "%d -> %d" % [normal, GameState.get_attack()])
	GameState.sanity = 90.0

	# Избушка: вход, разговор со старухой, попытка уйти, превращение, бой.
	GameState.hp = GameState.max_hp
	GameState.sanity = 90.0
	player.global_position = Vector2(5100, 598)
	await _wait(0.3)
	level.enter_hut()
	await _wait(1.6)
	_check("enters hut", player.global_position.x > 6200.0, "x=%.0f" % player.global_position.x)
	_check("old woman greets", level.dialogue.is_open())
	level.dialogue._close()
	level._on_room_door()
	_check("leaving starts her second dialogue", level.dialogue.is_open())
	level.dialogue._close()
	await _wait(0.3)
	_check("transforms, boss fight starts", level.boss != null and int(level.boss.state) != 0)
	player.global_position = Vector2(6880, 598)
	await _wait(4.0)
	_check("boss deals damage / sanity drains", GameState.hp < GameState.max_hp or GameState.sanity < 86.0,
		"hp=%d sanity=%.0f" % [GameState.hp, GameState.sanity])
	if GameState.is_dead:
		_check("player survived boss test window", false)
		return
	GameState.sanity = 40.0
	await _wait(0.1)
	_check("scary look at low sanity", level.boss._scary_shown)
	GameState.sanity = 80.0
	await _wait(0.1)
	_check("normal look at high sanity", not level.boss._scary_shown)
	# Бутылка на столе: подобрал — сразу выпил.
	_check("bottle on the table during fight", level._bottle != null and is_instance_valid(level._bottle))
	GameState.sanity = 30.0
	player.global_position = Vector2(level.TABLE_X, 598)
	await _wait(0.3)
	_check("bottle drunk at once restores sanity", GameState.sanity > 55.0 and Inventory.count_of(&"otvar") == 0,
		"sanity=%.0f otvar=%d" % [GameState.sanity, Inventory.count_of(&"otvar")])
	GameState.hp = GameState.max_hp
	level.boss.take_hit(10000, 1)
	_check("boss defeated flag", GameState.boss_defeated)
	await _wait(2.0)
	_check("exit unlocked after fight", level._ending_ready)

	# Финал: дошёл до выхода — замер, экран темнеет, «Это было лишь начало...».
	player.global_position = Vector2(level.ROOM_DOOR_X + 200, 598)
	await _wait(0.2)
	player.global_position = Vector2(level.ROOM_DOOR_X, 598)
	await _wait(0.3)
	_check("player freezes at exit", not player.can_move)
	await _wait(5.5)
	_check("dark ending screen", level.screens._mode == "ending" and level.screens._dim.color.a > 0.95)

	# Смерть.
	level.screens._close()
	GameState.is_dead = false
	GameState.damage(1000, 0.0)
	_check("death state", GameState.is_dead)
	await _wait(1.2)
	_check("death screen", level.screens._mode == "death")
	get_tree().paused = false
