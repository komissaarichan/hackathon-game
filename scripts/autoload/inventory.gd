extends Node
## Инвентарь героя (автозагрузка Inventory).
## Каждая ячейка — словарь { "item": ItemData, "count": int }.

signal changed
signal item_added(item: ItemData, count: int)
signal message(text: String)

var slots: Array[Dictionary] = []


func add_item(item: ItemData, count: int = 1) -> void:
	if item.stackable:
		var index := find_slot(item.id)
		if index != -1:
			slots[index].count += count
		else:
			slots.append({"item": item, "count": count})
	else:
		# Нескладываемые предметы (оружие, доспех) — каждый в своей ячейке.
		for i in count:
			slots.append({"item": item, "count": 1})
	changed.emit()
	item_added.emit(item, count)


func remove_at(index: int, count: int = 1) -> void:
	if index < 0 or index >= slots.size():
		return
	slots[index].count -= count
	if slots[index].count <= 0:
		slots.remove_at(index)
	changed.emit()


func find_slot(item_id: StringName) -> int:
	for i in slots.size():
		if slots[i].item.id == item_id:
			return i
	return -1


func has_item(item_id: StringName) -> bool:
	return find_slot(item_id) != -1


func count_of(item_id: StringName) -> int:
	var index := find_slot(item_id)
	return slots[index].count if index != -1 else 0


## Использовать предмет из ячейки. Возвращает текст результата для интерфейса.
func use_at(index: int) -> String:
	if index < 0 or index >= slots.size():
		return ""
	var item: ItemData = slots[index].item
	var text := ""
	match item.type:
		ItemData.Type.CONSUMABLE:
			if GameState.hp >= GameState.max_hp:
				text = "Здоровье и так полное."
			else:
				GameState.heal(item.heal_amount)
				remove_at(index)
				text = "%s: +%d к здоровью." % [item.display_name, item.heal_amount]
		ItemData.Type.WEAPON, ItemData.Type.ARMOR:
			GameState.equip(item)
			changed.emit()
			text = "Экипировано: %s." % item.display_name
		_:
			text = "Это нельзя использовать. Но выбрасывать тоже не стоит."
	message.emit(text)
	return text
