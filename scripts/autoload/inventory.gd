extends Node
## Инвентарь героя (автозагрузка Inventory).
## Каждая ячейка — словарь { "item": ItemData, "count": int }.

signal changed
signal item_added(item: ItemData, count: int)
signal message(text: String)

var slots: Array[Dictionary] = []


func clear() -> void:
	slots.clear()
	changed.emit()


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


## Быстрое использование по id (клавиши 1 и 2 в бою).
func use_by_id(item_id: StringName) -> void:
	var index := find_slot(item_id)
	if index == -1:
		message.emit("Нет припасов.")
		return
	use_at(index)


## Использовать предмет из ячейки. Возвращает текст результата для интерфейса.
func use_at(index: int) -> String:
	if index < 0 or index >= slots.size():
		return ""
	var item: ItemData = slots[index].item
	var text := ""
	match item.type:
		ItemData.Type.CONSUMABLE:
			var needs_hp := item.heal_amount > 0 and GameState.hp < GameState.max_hp
			var needs_sanity := item.sanity_amount > 0.0 and GameState.sanity < GameState.max_sanity
			if not needs_hp and not needs_sanity:
				text = "Сейчас это не нужно."
			else:
				if item.heal_amount > 0:
					GameState.heal(item.heal_amount)
				if item.sanity_amount > 0.0:
					GameState.restore_sanity(item.sanity_amount)
				remove_at(index)
				Sfx.play("drink")
				var parts: PackedStringArray = []
				if item.heal_amount > 0:
					parts.append("+%d к здоровью" % item.heal_amount)
				if item.sanity_amount > 0.0:
					parts.append("+%d к рассудку" % int(item.sanity_amount))
				text = "%s: %s." % [item.display_name, ", ".join(parts)]
		ItemData.Type.WEAPON, ItemData.Type.ARMOR:
			GameState.equip(item)
			changed.emit()
			text = "Экипировано: %s." % item.display_name
		_:
			text = "Это нельзя использовать."
	message.emit(text)
	return text
