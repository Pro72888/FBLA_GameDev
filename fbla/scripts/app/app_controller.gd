extends Control

const UI = preload("res://scripts/ui/ui_kit.gd")
const SCREEN_SCENES := {
	"Dashboard": "res://scenes/screens/dashboard_screen.tscn",
	"Players": "res://scenes/screens/players_screen.tscn",
	"Team": "res://scenes/screens/team_screen.tscn",
	"Statistics": "res://scenes/screens/statistics_screen.tscn",
	"Game Center": "res://scenes/screens/game_setup_screen.tscn",
	"Box Score": "res://scenes/screens/box_score_screen.tscn",
}

var screen_host: MarginContainer
var page_title: Label
var team_record: Label
var navigation_buttons: Dictionary = {}
var active_screen := ""

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_shell()
	GameSession.game_completed.connect(_on_game_completed)
	_show_screen("Dashboard")

func _build_shell() -> void:
	var background := ColorRect.new()
	background.color = UI.INK
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var shell := HBoxContainer.new()
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shell.add_theme_constant_override("separation", 0)
	add_child(shell)

	var sidebar := UI.make_panel(Color("#142128"))
	sidebar.custom_minimum_size.x = 238
	shell.add_child(sidebar)
	var sidebar_margin := MarginContainer.new()
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		sidebar_margin.add_theme_constant_override("margin_%s" % ["left", "top", "right", "bottom"][side], 18)
	sidebar.add_child(sidebar_margin)
	var sidebar_content := VBoxContainer.new()
	sidebar_content.add_theme_constant_override("separation", 10)
	sidebar_margin.add_child(sidebar_content)
	sidebar_content.add_child(UI.make_label("COURTSIDE", 21, UI.ACCENT, true))
	sidebar_content.add_child(UI.make_label("FRONT OFFICE", 11, UI.MUTED))
	var divider := HSeparator.new()
	divider.modulate = Color("#34454a")
	sidebar_content.add_child(divider)
	sidebar_content.add_child(UI.make_label("WORKSPACE", 11, UI.MUTED))
	for screen_name in SCREEN_SCENES:
		var button := UI.make_button(screen_name)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.pressed.connect(_show_screen.bind(screen_name))
		navigation_buttons[screen_name] = button
		sidebar_content.add_child(button)
	sidebar_content.add_spacer(false)
	sidebar_content.add_child(UI.make_label("LEAGUE  /  SEASON 01", 11, UI.MUTED))

	var main := VBoxContainer.new()
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 0)
	shell.add_child(main)
	var header := UI.make_panel(Color("#17242b"))
	header.custom_minimum_size.y = 74
	main.add_child(header)
	var header_margin := MarginContainer.new()
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		header_margin.add_theme_constant_override("margin_%s" % ["left", "top", "right", "bottom"][side], 24 if side == SIDE_LEFT or side == SIDE_RIGHT else 12)
	header.add_child(header_margin)
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 14)
	header_margin.add_child(header_row)
	page_title = UI.make_label("DASHBOARD", 16, UI.TEXT, true)
	header_row.add_child(page_title)
	header_row.add_spacer(false)
	team_record = UI.make_label("POR  0-0", 13, UI.ACCENT, true)
	header_row.add_child(team_record)

	screen_host = MarginContainer.new()
	screen_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	screen_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_child(screen_host)

func _show_screen(screen_name: String) -> void:
	if not SCREEN_SCENES.has(screen_name):
		return
	active_screen = screen_name
	page_title.text = screen_name.to_upper()
	for child in screen_host.get_children():
		child.queue_free()
	var packed_scene := load(SCREEN_SCENES[screen_name]) as PackedScene
	if packed_scene == null:
		return
	var screen := packed_scene.instantiate()
	screen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	screen.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if screen.has_signal("navigate_requested"):
		screen.navigate_requested.connect(_show_screen)
	screen_host.add_child(screen)
	_refresh_navigation()
	_update_record()

func _refresh_navigation() -> void:
	for screen_name in navigation_buttons:
		var button: Button = navigation_buttons[screen_name]
		var selected: bool = screen_name == active_screen
		var background: Color = UI.ACCENT_DARK if selected else UI.PANEL_ALT
		button.add_theme_color_override("font_color", UI.ACCENT if selected else UI.TEXT)
		button.add_theme_stylebox_override("normal", UI._button_style(background))
		button.add_theme_stylebox_override("hover", UI._button_style(background.lightened(0.1)))
		button.add_theme_stylebox_override("pressed", UI._button_style(background.darkened(0.08)))

func _update_record() -> void:
	if GameSession.user_team != null:
		team_record.text = "%s  %d-%d" % [GameSession.user_team.abbreviation, GameSession.user_team.wins, GameSession.user_team.losses]

func _on_game_completed(_result: Dictionary) -> void:
	_show_screen("Box Score")