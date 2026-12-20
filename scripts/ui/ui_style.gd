extends RefCounted
## Общий вид кнопок: бронзовая «вкладка» с ромбами, как у рамок диалога и котомки.

static func button(b: Button) -> void:
	var tex: Texture2D = load("res://assets/ui/frame/tab.png")
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var st := StyleBoxTexture.new()
		st.texture = tex
		st.set_texture_margin_all(16)
		st.content_margin_left = 24
		st.content_margin_right = 24
		match state:
			"hover", "focus":
				st.modulate_color = Color(1.45, 1.3, 1.1)
			"pressed":
				st.modulate_color = Color(0.85, 0.8, 0.75)
			"disabled":
				st.modulate_color = Color(0.6, 0.6, 0.6, 0.7)
		b.add_theme_stylebox_override(state, st)
	b.add_theme_color_override("font_color", Color(0.8, 0.74, 0.64))
	b.add_theme_color_override("font_hover_color", Color(0.95, 0.85, 0.62))
	b.add_theme_color_override("font_focus_color", Color(0.95, 0.85, 0.62))
	b.add_theme_color_override("font_pressed_color", Color(0.7, 0.62, 0.5))
