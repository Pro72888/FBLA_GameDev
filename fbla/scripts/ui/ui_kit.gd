extends RefCounted
class_name UIkit

const INK := Color("#101a20")
const PANEL := Color("#19272e")
const PANEL_ALT := Color("#21343b")
const TEXT := Color("#edf3ee")
const MUTED := Color("#9bada8")
const ACCENT := Color("#56d6a0")
const ACCENT_DARK := Color("#184b3b")
const CORAL := Color("#ff8b72")

static func make_label(text: String, size: int = 16, color: Color = TEXT, bold: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.TRANSPARENT)
	if bold:
		label.add_theme_constant_override("outline_size", 0)
	return label

static func make_button(text: String, accent: bool = false) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 44)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 14)
	var background := ACCENT_DARK if accent else PANEL_ALT
	var foreground := ACCENT if accent else TEXT
	button.add_theme_color_override("font_color", foreground)
	button.add_theme_color_override("font_hover_color", TEXT)
	button.add_theme_stylebox_override("normal", _button_style(background))
	button.add_theme_stylebox_override("hover", _button_style(background.lightened(0.1)))
	button.add_theme_stylebox_override("pressed", _button_style(background.darkened(0.08)))
	button.add_theme_stylebox_override("focus", _button_style(background))
	return button

static func make_panel(background: Color = PANEL) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.set_corner_radius_all(6)
	style.set_content_margin_all(0)
	panel.add_theme_stylebox_override("panel", style)
	return panel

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
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_bottom", 24)
	root.add_child(margin)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 18)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(body)
	return body

static func add_heading(parent: VBoxContainer, title: String, subtitle: String) -> void:
	parent.add_child(make_label(title, 27, TEXT, true))
	parent.add_child(make_label(subtitle, 14, MUTED))

static func _button_style(background: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.set_corner_radius_all(5)
	style.set_content_margin(SIDE_LEFT, 14.0)
	style.set_content_margin(SIDE_RIGHT, 14.0)
	style.set_content_margin(SIDE_TOP, 8.0)
	style.set_content_margin(SIDE_BOTTOM, 8.0)
	return style