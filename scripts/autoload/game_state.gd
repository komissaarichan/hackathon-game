extends Node
## Глобальное состояние игры (автозагрузка GameState).
## Здоровье, рассудок, контрольная точка, смерть, переходы между сценами.

signal hp_changed(hp: int, max_hp: int)
signal sanity_changed(sanity: float, max_sanity: float)
signal equipment_changed
signal player_died(reason: String)

const MAX_HP := 100
const MAX_SANITY := 100.0
## Ниже этого порога рассудок «низкий»: тьма по краям экрана, но урон клинка выше.
const LOW_SANITY := 50.0
const LOW_SANITY_DAMAGE_MULT := 1.5
## Сколько рассудка возвращается при возрождении у сэргэ.
const RESPAWN_SANITY := 70.0

const SCENE_MENU := "res://scenes/main_menu.tscn"
const SCENE_PROLOGUE := "res://scenes/prologue.tscn"
const SCENE_LEVEL := "res://scenes/level.tscn"

var max_hp: int = MAX_HP
var hp: int = MAX_HP:
	set(value):
		hp = clampi(value, 0, max_hp)
		hp_changed.emit(hp, max_hp)
		if hp == 0:
			_die("Гякан пал в бою.")

var max_sanity: float = MAX_SANITY
var sanity: float = MAX_SANITY:
	set(value):
		sanity = clampf(value, 0.0, max_sanity)
		sanity_changed.emit(sanity, max_sanity)
		if sanity <= 0.0:
			_die("Рассудок покинул Гякана.")

var base_attack: int = 12
var base_defense: int = 0
var weapon: ItemData = null
var armor: ItemData = null

## Счётчики для будущего выбора «месть или любовь».
var spared: int = 0
var killed: int = 0

var checkpoint: Vector2 = Vector2.ZERO
var has_checkpoint: bool = false
var is_dead: bool = false
var boss_defeated: bool = false
## Сюжетные отметки, переживающие возрождение (например, «уже говорил со старухой»).
var flags: Dictionary = {}
var play_time: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()


func _process(delta: float) -> void:
	if not get_tree().paused and not is_dead:
		play_time += delta


# --- Характеристики ------------------------------------------------------------

func is_low_sanity() -> bool:
	return sanity < LOW_SANITY


func get_attack() -> int:
	var dmg := base_attack + (weapon.attack_bonus if weapon else 0)
	if is_low_sanity():
		dmg = int(round(dmg * LOW_SANITY_DAMAGE_MULT))
	return dmg


func get_defense() -> int:
	return base_defense + (armor.defense_bonus if armor else 0)


func heal(amount: int) -> void:
	hp += amount


func restore_sanity(amount: float) -> void:
	sanity += amount


## Урон по герою. Здоровье уменьшается с учётом защиты, рассудок — без.
func damage(amount: int, sanity_amount: float = 0.0) -> void:
	if is_dead:
		return
	if sanity_amount > 0.0:
		sanity -= sanity_amount
	if is_dead:
		return
	if amount > 0:
		hp -= maxi(1, amount - get_defense())


func equip(item: ItemData) -> void:
	match item.type:
		ItemData.Type.WEAPON:
			weapon = item
		ItemData.Type.ARMOR:
			armor = item
	equipment_changed.emit()


func is_equipped(item: ItemData) -> bool:
	return item == weapon or item == armor


func set_checkpoint(pos: Vector2) -> void:
	checkpoint = pos
	has_checkpoint = true


func _die(reason: String) -> void:
	if is_dead:
		return
	is_dead = true
	player_died.emit(reason)


# --- Партия и сцены --------------------------------------------------------------

func new_game() -> void:
	is_dead = false
	boss_defeated = false
	flags.clear()
	has_checkpoint = false
	checkpoint = Vector2.ZERO
	weapon = null
	armor = null
	spared = 0
	killed = 0
	play_time = 0.0
	max_hp = MAX_HP
	max_sanity = MAX_SANITY
	hp = max_hp
	sanity = max_sanity
	Inventory.clear()


func respawn() -> void:
	is_dead = false
	hp = max_hp
	sanity = maxf(sanity, RESPAWN_SANITY)


func go_to(scene_path: String) -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(scene_path)


# --- Управление ------------------------------------------------------------------
# Клавиши задаются из кода по физическим кнопкам, поэтому WASD работает
# и на русской раскладке.

func _setup_input() -> void:
	_bind(&"move_left", [KEY_A, KEY_LEFT])
	_bind(&"move_right", [KEY_D, KEY_RIGHT])
	_bind(&"move_up", [KEY_W, KEY_UP])
	_bind(&"move_down", [KEY_S, KEY_DOWN])
	_bind(&"jump", [KEY_SPACE, KEY_W, KEY_UP])
	_bind(&"dash", [KEY_SHIFT, KEY_K])
	_bind(&"attack", [KEY_J], [MOUSE_BUTTON_LEFT])
	_bind(&"interact", [KEY_E])
	_bind(&"inventory", [KEY_I, KEY_TAB])
	_bind(&"use_heal", [KEY_1, KEY_Q])
	_bind(&"use_sanity", [KEY_2, KEY_R])
	_bind(&"pause", [KEY_ESCAPE])


func _bind(action: StringName, keys: Array, mouse_buttons: Array = []) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	InputMap.action_erase_events(action)
	for key in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = key
		InputMap.action_add_event(action, ev)
	for button in mouse_buttons:
		var mb := InputEventMouseButton.new()
		mb.button_index = button
		InputMap.action_add_event(action, mb)
