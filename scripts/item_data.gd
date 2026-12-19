class_name ItemData
extends Resource
## Описание одного предмета. Каждый предмет — отдельный файл .tres в data/items/.
## Художник потом просто подставит картинку в поле icon.

enum Type { CONSUMABLE, WEAPON, ARMOR, KEY }

@export var id: StringName = &""
@export var display_name: String = "Предмет"
@export_multiline var description: String = ""
@export var icon: Texture2D
@export var type: Type = Type.CONSUMABLE
## Можно ли складывать одинаковые предметы в одну ячейку (кумыс ×3).
@export var stackable: bool = true
## Сколько здоровья восстанавливает (для расходников).
@export var heal_amount: int = 0
## Сколько рассудка восстанавливает (для расходников).
@export var sanity_amount: float = 0.0
## Бонус к атаке (для оружия).
@export var attack_bonus: int = 0
## Бонус к защите (для брони).
@export var defense_bonus: int = 0
## Цвет-заглушка, пока нет иконки от художника.
@export var placeholder_color: Color = Color.WHITE


func type_name() -> String:
	match type:
		Type.CONSUMABLE: return "Расходник"
		Type.WEAPON: return "Оружие"
		Type.ARMOR: return "Доспех"
		Type.KEY: return "Ключевой предмет"
	return ""
