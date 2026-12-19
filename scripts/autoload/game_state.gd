extends Node
## Глобальное состояние героя (автозагрузка GameState).
## Здоровье, характеристики, экипировка и выборы игрока, влияющие на финал.

signal hp_changed(hp: int, max_hp: int)
signal equipment_changed

var max_hp: int = 100
var hp: int = 100:
	set(value):
		hp = clampi(value, 0, max_hp)
		hp_changed.emit(hp, max_hp)

var base_attack: int = 10
var base_defense: int = 2

var weapon: ItemData = null
var armor: ItemData = null

## Сколько врагов пощажено и убито. Влияет на финал: месть или любовь.
var spared: int = 0
var killed: int = 0


func get_attack() -> int:
	return base_attack + (weapon.attack_bonus if weapon else 0)


func get_defense() -> int:
	return base_defense + (armor.defense_bonus if armor else 0)


func heal(amount: int) -> void:
	hp += amount


func equip(item: ItemData) -> void:
	match item.type:
		ItemData.Type.WEAPON:
			weapon = item
		ItemData.Type.ARMOR:
			armor = item
	equipment_changed.emit()


func is_equipped(item: ItemData) -> bool:
	return item == weapon or item == armor
