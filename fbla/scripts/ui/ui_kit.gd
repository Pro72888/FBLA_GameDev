extends RefCounted
class_name UIkit

# COURT KINGZ — Official Palette
const INK := Color("#101114")          # Background: Almost-black
const PANEL := Color("#1B1D23")        # Secondary background: Dark charcoal
const PANEL_GLASS := Color(0.106, 0.114, 0.137, 0.86)
const PANEL_ALT := Color("#23262E")
const BORDER := Color("#2E323D")
const TEXT := Color("#FFFFFF")         # Secondary accent: White
const MUTED := Color("#A0A0A0")        # Muted text: Gray
const ACCENT := Color("#FF6B00")       # Primary accent: Electric orange
const ACCENT_BRIGHT := Color("#FF8A33")
const ACCENT_DARK := Color("#3D1E08")
const ACCENT_GLOW := Color(1.0, 0.42, 0.0, 0.45)
const CORAL := Color("#FF4D4D")
const SUCCESS := Color("#2ECC71")
const GOLD := Color("#FFB020")

static var _font_regular: SystemFont
static var _font_bold: SystemFont
static var _font_display: SystemFont

static func font_regular() -> Font:
	if _font_regular == null:
		_font_regular = SystemFont.new()
		_font_regular.font_names = PackedStringArray(["Inter", "SF Pro Text", "Helvetica Neue", "Segoe UI", "Arial"])
		_font_regular.font_weight = 500
	return _font_regular

static func font_bold() -> Font:
	if _font_bold == null:
		_font_bold = SystemFont.new()
		_font_bold.font_names = PackedStringArray(["SF Pro Display", "Montserrat", "Helvetica Neue", "Arial Black", "Arial"])
		_font_bold.font_weight = 700
	return _font_bold

static func font_display() -> Font:
	if _font_display == null:
		_font_display = SystemFont.new()
		_font_display.font_names = PackedStringArray(["Impact", "Arial Black", "SF Pro Display", "Helvetica Neue", "Arial"])
		_font_display.font_weight = 900
	return _font_display

static func make_label(text: String, size: int = 16, color: Color = TEXT, bold: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_override("font", font_bold() if bold else font_regular())
	return label

static func make_display_label(text: String, size: int = 36, color: Color = TEXT) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_override("font", font_display())
	return label

static func make_button(text: String, accent: bool = false, height: int = 44) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, height)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_font_override("font", font_bold())

	var normal_bg := ACCENT if accent else PANEL_ALT
	var hover_bg := ACCENT_BRIGHT if accent else Color("#282B36")
	var press_bg := Color("#CC5500") if accent else Color("#181A20")
	var border_normal := ACCENT_BRIGHT if accent else BORDER
	var border_hover := Color("#FFC299") if accent else ACCENT
	var fg := TEXT

	button.add_theme_color_override("font_color", fg)
	button.add_theme_color_override("font_hover_color", TEXT)
	button.add_theme_color_override("font_pressed_color", TEXT)
	button.add_theme_stylebox_override("normal", _button_style(normal_bg, border_normal, 0, accent))
	button.add_theme_stylebox_override("hover", _button_style(hover_bg, border_hover, 2, true))
	button.add_theme_stylebox_override("pressed", _button_style(press_bg, ACCENT, 2, true))
	button.add_theme_stylebox_override("focus", _button_style(normal_bg, border_normal, 0, accent))
	button.add_theme_stylebox_override("disabled", _button_style(Color("#1A1C22"), BORDER, 0, false))
	bind_button_motion(button, 1.035 if accent else 1.025)
	return button

static func bind_button_motion(button: Button, hover_scale: float = 1.04) -> void:
	button.resized.connect(func() -> void:
		button.pivot_offset = button.size * 0.5
	)
	button.mouse_entered.connect(func() -> void:
		button.pivot_offset = button.size * 0.5
		var tw := button.create_tween()
		tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(button, "scale", Vector2.ONE * hover_scale, 0.14)
	)
	button.mouse_exited.connect(func() -> void:
		button.pivot_offset = button.size * 0.5
		var tw := button.create_tween()
		tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(button, "scale", Vector2.ONE, 0.14)
	)
	button.button_down.connect(func() -> void:
		button.pivot_offset = button.size * 0.5
		var tw := button.create_tween()
		tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(button, "scale", Vector2.ONE * 0.96, 0.06)
	)
	button.button_up.connect(func() -> void:
		button.pivot_offset = button.size * 0.5
		var target := Vector2.ONE * hover_scale if button.is_hovered() else Vector2.ONE
		var tw := button.create_tween()
		tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(button, "scale", target, 0.14)
	)

static func make_panel(background: Color = PANEL, border_color: Color = BORDER, radius: int = 10, glow: bool = false) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border_color
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(0)
	if glow:
		style.shadow_color = ACCENT_GLOW
		style.shadow_size = 14
		style.shadow_offset = Vector2.ZERO
	else:
		style.shadow_color = Color(0, 0, 0, 0.35)
		style.shadow_size = 8
		style.shadow_offset = Vector2(0, 4)
	panel.add_theme_stylebox_override("panel", style)
	return panel

static func make_glass_panel(border_color: Color = BORDER, radius: int = 12, glow: bool = false) -> PanelContainer:
	return make_panel(PANEL_GLASS, border_color, radius, glow)

static func make_pill(text: String, bg: Color = ACCENT_DARK, fg: Color = ACCENT, font_size: int = 11) -> PanelContainer:
	var pill := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = fg.darkened(0.35)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	pill.add_theme_stylebox_override("panel", style)
	var label := make_label(text, font_size, fg, true)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pill.add_child(label)
	return pill

static func make_stat_bar(value: float, max_value: float = 99.0, fill_color: Color = ACCENT, height: int = 7) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = max_value
	bar.value = value
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, height)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bg_style := StyleBoxFlat.new()
	bg_style.bg_color = Color("#262933")
	bg_style.set_corner_radius_all(4)
	var fill_style := StyleBoxFlat.new()
	fill_style.bg_color = fill_color
	fill_style.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("background", bg_style)
	bar.add_theme_stylebox_override("fill", fill_style)
	return bar

static func rating_color(value: int) -> Color:
	if value >= 88:
		return ACCENT
	if value >= 80:
		return Color("#FFA94D")
	if value >= 72:
		return TEXT
	return MUTED

static func panel_body(panel: PanelContainer, padding: int = 18) -> VBoxContainer:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", padding)
	margin.add_theme_constant_override("margin_top", padding)
	margin.add_theme_constant_override("margin_right", padding)
	margin.add_theme_constant_override("margin_bottom", padding)
	panel.add_child(margin)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	margin.add_child(body)
	return body

static func screen_body(root: Control) -> VBoxContainer:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_bottom", 22)
	root.add_child(margin)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 16)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(body)
	return body

static func add_heading(parent: VBoxContainer, title: String, subtitle: String) -> void:
	parent.add_child(make_display_label(title.to_upper(), 28, TEXT))
	parent.add_child(make_label(subtitle, 13, MUTED))

static func _button_style(background: Color, border_color: Color = BORDER, border_width: int = 1, glow: bool = false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border_color
	style.set_border_width_all(maxi(1, border_width))
	style.set_corner_radius_all(8)
	style.set_content_margin(SIDE_LEFT, 16.0)
	style.set_content_margin(SIDE_RIGHT, 16.0)
	style.set_content_margin(SIDE_TOP, 9.0)
	style.set_content_margin(SIDE_BOTTOM, 9.0)
	if glow:
		style.shadow_color = ACCENT_GLOW
		style.shadow_size = 12
		style.shadow_offset = Vector2.ZERO
	return style

static func animate_enter(node: Control, offset_y: float = 18.0, duration: float = 0.28) -> void:
	node.modulate.a = 0.0
	var target_pos := node.position
	node.position.y = target_pos.y + offset_y
	var tw := node.create_tween().set_parallel(true)
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "modulate:a", 1.0, duration)
	tw.tween_property(node, "position:y", target_pos.y, duration)
