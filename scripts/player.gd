extends CharacterBody2D
## Герой (сын боотура). Движение по карте сверху (top-down).

## Скорость движения в пикселях в секунду.
@export var speed: float = 160.0

## Если false — герой не двигается (например, во время диалога или боя).
var can_move: bool = true


func _ready() -> void:
	# По этой группе предметы и враги узнают, что рядом именно герой.
	add_to_group("player")


func _physics_process(_delta: float) -> void:
	if not can_move:
		velocity = Vector2.ZERO
		return

	# Вектор направления из четырёх действий (WASD / стрелки).
	# get_vector сам нормализует диагональ, чтобы по диагонали не было быстрее.
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = direction * speed
	move_and_slide()
