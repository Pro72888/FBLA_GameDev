extends Button
class_name SidebarButton

signal section_selected(section_id: String)

var section_id := ""
var _selected := false


func setup(id: String, label_text: String) -> void:
	section_id = id
	text = label_text
	if is_node_ready():
		_apply()


func set_selected(selected: bool) -> void:
	_selected = selected
	if is_node_ready():
		_apply()


func _ready() -> void:
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	focus_mode = FOCUS_NONE
	pressed.connect(func() -> void: section_selected.emit(section_id))
	_apply()


func _apply() -> void:
	var background := DashboardTheme.BLUE_DEEP if _selected else DashboardTheme.SIDEBAR
	var accent := DashboardTheme.BLUE if _selected else background
	var foreground := DashboardTheme.BLUE if _selected else DashboardTheme.TEXT
	add_theme_color_override("font_color", foreground)
	add_theme_color_override("font_hover_color", DashboardTheme.TEXT)
	add_theme_color_override("font_pressed_color", DashboardTheme.TEXT)
	add_theme_color_override("font_focus_color", foreground)
	add_theme_font_override("font", DashboardTheme.emphasis() if _selected else DashboardTheme.regular())
	add_theme_stylebox_override("normal", DashboardTheme.button_style(background, accent))
	add_theme_stylebox_override("hover", DashboardTheme.button_style(background.lightened(0.08), accent))
	add_theme_stylebox_override("pressed", DashboardTheme.button_style(background.darkened(0.06), accent))
	add_theme_stylebox_override("focus", DashboardTheme.button_style(background, accent))
	add_theme_stylebox_override("disabled", DashboardTheme.button_style(background, accent))
