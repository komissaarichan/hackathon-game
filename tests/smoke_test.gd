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

	Input.action_press(&"jump")
	await _wait(0.1)
	Input.action_release(&"jump")
	_check("jumps", player.global_position.y < 590.0, "y=%.0f" % player.global_position.y)
	await _wait(1.0)

	# Дэш.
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

	# Босс.
	GameState.hp = GameState.max_hp
	player.global_position = Vector2(4640, 598)
	await _wait(0.5)
	_check("boss activated", int(level.boss.state) != 0)
	await _wait(4.0)
	_check("boss deals damage", GameState.hp < GameState.max_hp or GameState.sanity < 90.0,
		"hp=%d sanity=%.0f" % [GameState.hp, GameState.sanity])
	if GameState.is_dead:
		_check("player survived boss test window", false)
		return
	level.boss.take_hit(10000, 1)
	_check("boss defeated flag", GameState.boss_defeated)
	await _wait(3.0)
	_check("victory screen", level.screens._mode == "victory")

	# Смерть.
	level.screens._close()
	GameState.is_dead = false
	GameState.damage(1000, 0.0)
	_check("death state", GameState.is_dead)
	await _wait(1.2)
	_check("death screen", level.screens._mode == "death")
	get_tree().paused = false
