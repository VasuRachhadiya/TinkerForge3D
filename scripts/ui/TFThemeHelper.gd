class_name TFThemeHelper
extends RefCounted
## Warm Sunlit Artisan Watchmaker Studio UI theme builder with Light/Dark studio modes.


static func make_panel_style(is_dark: bool, border_col: Color = Color(0.76, 0.57, 0.24), radius: int = 18) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.13, 0.16, 0.19, 0.94) if is_dark else Color(0.98, 0.95, 0.89, 0.94)
	sb.border_color = border_col
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	sb.shadow_color = Color(0.08, 0.05, 0.02, 0.25)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 4)
	return sb


static func make_button_style(bg: Color, border: Color = Color(0.96, 0.85, 0.56), radius: int = 14) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


static func style_button(btn: Button, bg: Color, text_col: Color = Color(0.99, 0.97, 0.92), font_sz: int = 24) -> void:
	btn.add_theme_font_size_override("font_size", font_sz)
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", Color(1.0, 0.94, 0.72))
	btn.add_theme_stylebox_override("normal", make_button_style(bg))
	btn.add_theme_stylebox_override("hover", make_button_style(bg.lightened(0.10)))
	btn.add_theme_stylebox_override("pressed", make_button_style(bg.darkened(0.14)))
	btn.add_theme_stylebox_override("disabled", make_button_style(Color(0.45, 0.43, 0.40, 0.7), Color(0.6, 0.58, 0.55)))
	btn.custom_minimum_size = Vector2(0, 62)


static func ink_color(is_dark: bool) -> Color:
	return Color(0.96, 0.92, 0.84) if is_dark else Color(0.22, 0.16, 0.11)


static func sub_ink_color(is_dark: bool) -> Color:
	return Color(0.76, 0.74, 0.68) if is_dark else Color(0.42, 0.34, 0.26)
