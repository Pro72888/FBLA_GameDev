extends RefCounted
class_name DashboardTheme

const NAVY := Color("#0c1424")
const SIDEBAR := Color("#10192c")
const TOPBAR := Color("#10192c")
const PANEL := Color("#17233a")
const PANEL_RAISED := Color("#1d2c46")
const LINE := Color("#2c3e5c")
const TEXT := Color("#e7eef8")
const MUTED := Color("#93a4bd")
const BLUE := Color("#4c8dff")
const BLUE_DEEP := Color("#17356f")
const GREEN := Color("#3dcc8e")
const GREEN_BG := Color("#14352c")
const RED := Color("#ff6d7a")
const RED_BG := Color("#3d222b")

static var _regular: SystemFont
static var _emphasis: SystemFont


static func apply(root: Control) -> void:
	var theme := Theme.new()
	theme.default_font = regular()
	theme.set_font_size("font_size", "Label", 14)
	theme.set_color("font_color", "Label", TEXT)
	theme.set_font("font", "Label", regular())
	theme.set_font_size("font_size", "Button", 14)
	theme.set_color("font_color", "Button", TEXT)
	theme.set_color("font_hover_color", "Button", TEXT)
	theme.set_color("font_pressed_color", "Button", TEXT)
	theme.set_color("font_focus_color", "Button", TEXT)
	theme.set_font("font", "Button", regular())
	var button := button_style(PANEL_RAISED, PANEL_RAISED)
	theme.set_stylebox("normal", "Button", button)
	theme.set_stylebox("hover", "Button", button_style(PANEL_RAISED.lightened(0.08), PANEL_RAISED.lightened(0.08)))
	theme.set_stylebox("pressed", "Button", button_style(BLUE_DEEP, BLUE))
	theme.set_stylebox("focus", "Button", button)
	theme.set_stylebox("disabled", "Button", button)
	theme.set_stylebox("panel", "PanelContainer", panel_style(PANEL))
	root.theme = theme


static func regular() -> Font:
	if _regular == null:
		_regular = SystemFont.new()
		_regular.font_names = PackedStringArray(["SF Pro Text", "SF Pro Display", "Helvetica Neue", "Arial"])
		_regular.font_weight = 400
	return _regular


static func emphasis() -> Font:
	if _emphasis == null:
		_emphasis = SystemFont.new()
		_emphasis.font_names = PackedStringArray(["SF Pro Text", "SF Pro Display", "Helvetica Neue", "Arial"])
		_emphasis.font_weight = 600
	return _emphasis


static func style_label(label: Label, size: int, color: Color, strong: bool = false) -> void:
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_override("font", emphasis() if strong else regular())


static func panel_style(background: Color, radius: int = 8, border: Color = LINE) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 0
	style.content_margin_top = 0
	style.content_margin_right = 0
	style.content_margin_bottom = 0
	return style


static func button_style(background: Color, accent: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.set_corner_radius_all(6)
	style.border_width_left = 3
	style.border_color = accent
	style.content_margin_left = 14
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style


static func color_for(tone: String) -> Color:
	match tone:
		"win":
			return GREEN
		"loss":
			return RED
		"blue":
			return BLUE
		_:
			return TEXT


static func style_progress(bar: ProgressBar) -> void:
	var background := StyleBoxFlat.new()
	background.bg_color = LINE
	background.set_corner_radius_all(8)
	var fill := StyleBoxFlat.new()
	fill.bg_color = BLUE
	fill.set_corner_radius_all(8)
	bar.add_theme_stylebox_override("background", background)
	bar.add_theme_stylebox_override("fill", fill)


static func make_result_pill(letter: String) -> PanelContainer:
	var win := letter == "W"
	var pill := PanelContainer.new()
	pill.custom_minimum_size = Vector2(36, 28)
	pill.add_theme_stylebox_override("panel", panel_style(GREEN_BG if win else RED_BG, 6, GREEN_BG if win else RED_BG))
	var label := Label.new()
	label.text = letter
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	style_label(label, 12, GREEN if win else RED, true)
	pill.add_child(label)
	return pill
