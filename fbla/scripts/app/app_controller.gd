extends Control

const UI = preload("res://scripts/ui/ui_kit.gd")
const Art = preload("res://scripts/components/court_art.gd")

const LOADING_SCENE := "res://scenes/screens/loading_screen.tscn"
const MENU_SCENE := "res://scenes/screens/main_menu_screen.tscn"
const MATCH_SCENE := "res://scenes/screens/match_screen.tscn"
const TEAM_SCENE := "res://scenes/screens/team_screen.tscn"

const TRAINING_SCENE := "res://scenes/screens/training_screen.tscn"
const RECRUITING_SCENE := "res://scenes/screens/recruiting_screen.tscn"
const TRYOUTS_SCENE := "res://scenes/screens/tryouts_screen.tscn"
const BRACKETS_SCENE := "res://scenes/screens/brackets_screen.tscn"

const SHELL_SCENES := {
	"Dashboard": "res://scenes/screens/dashboard_screen.tscn",
	"Players": "res://scenes/screens/players_screen.tscn",
	"Team": "res://scenes/screens/team_screen.tscn",
	"Training": "res://scenes/screens/training_screen.tscn",
	"Recruiting": "res://scenes/screens/recruiting_screen.tscn",
	"Brackets": "res://scenes/screens/brackets_screen.tscn",
	"Statistics": "res://scenes/screens/statistics_screen.tscn",
	"Game Center": "res://scenes/screens/game_setup_screen.tscn",
	"Box Score": "res://scenes/screens/box_score_screen.tscn",
}

var stage_host: Control
var current_view: Control = null

# Front Office shell refs (created on demand when visiting Front Office)
var shell_root: Control = null
var screen_host: MarginContainer
var page_title: Label
var team_record: Label
var navigation_buttons: Dictionary = {}
var active_screen := ""
var in_shell := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = UI.INK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	stage_host = Control.new()
	stage_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(stage_host)

	GameSession.game_completed.connect(_on_game_completed)
	_show_loading()

func _swap_view(new_view: Control, fade_in: bool = true) -> void:
	var old_view := current_view
	current_view = new_view
	in_shell = (new_view == shell_root)
	new_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage_host.add_child(new_view)

	if fade_in:
		new_view.modulate.a = 0.0
		var orig_y := new_view.position.y
		new_view.position.y = orig_y + 14.0
		var tw := create_tween().set_parallel(true)
		tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(new_view, "modulate:a", 1.0, 0.30)
		tw.tween_property(new_view, "position:y", orig_y, 0.30)
		if old_view != null and is_instance_valid(old_view):
			tw.tween_property(old_view, "modulate:a", 0.0, 0.22)
			tw.chain().tween_callback(func() -> void:
				if is_instance_valid(old_view):
					old_view.queue_free()
			)
	elif old_view != null and is_instance_valid(old_view):
		old_view.queue_free()

func _show_loading() -> void:
	var packed := load(LOADING_SCENE) as PackedScene
	if packed == null:
		_show_main_menu()
		return
	var view := packed.instantiate() as Control
	view.loading_finished.connect(_show_main_menu)
	_swap_view(view, false)

func _show_main_menu() -> void:
	var packed := load(MENU_SCENE) as PackedScene
	if packed == null:
		return
	var view := packed.instantiate() as Control
	view.action_requested.connect(_on_menu_action)
	_swap_view(view, true)

func _on_menu_action(action: String) -> void:
	match action:
		"Start Career":
			GameSession.start_new_career(true, GameSession.selected_start_level)
			_show_tryouts()
		"Continue Career":
			GameSession.load_career()
			if GameSession.tryouts_completed:
				_open_front_office("Dashboard")
			else:
				_show_tryouts()
		"Tryouts":
			_show_tryouts()
		"Brackets":
			_show_standalone(BRACKETS_SCENE)
		"Dashboard":
			_open_front_office("Dashboard")
		"Match":
			_show_match()
		"Team Management":
			_show_team_management()
		"Training Center":
			_show_standalone(TRAINING_SCENE)
		"Recruiting":
			_show_standalone(RECRUITING_SCENE)
		"Front Office":
			_open_front_office("Dashboard")
		"Main Menu":
			_show_main_menu()
		"Box Score":
			_open_front_office("Box Score")
		_:
			if SHELL_SCENES.has(action):
				_open_front_office(action)

func _show_tryouts() -> void:
	var packed := load(TRYOUTS_SCENE) as PackedScene
	if packed == null:
		_open_front_office("Dashboard")
		return
	var view := packed.instantiate() as Control
	view.navigate_requested.connect(_on_menu_action)
	_swap_view(view, true)

func _show_standalone(scene_path: String) -> void:
	var packed := load(scene_path) as PackedScene
	if packed == null:
		return
	var view := packed.instantiate() as Control
	view.set("standalone_mode", true)
	view.navigate_requested.connect(_on_menu_action)
	_swap_view(view, true)

func _show_match() -> void:
	var packed := load(MATCH_SCENE) as PackedScene
	if packed == null:
		return
	var view := packed.instantiate() as Control
	view.navigate_requested.connect(_on_menu_action)
	_swap_view(view, true)

func _show_team_management() -> void:
	var packed := load(TEAM_SCENE) as PackedScene
	if packed == null:
		return
	var view := packed.instantiate() as Control
	view.set("standalone_mode", true)
	view.navigate_requested.connect(_on_menu_action)
	_swap_view(view, true)

func _open_front_office(initial_screen: String = "Dashboard") -> void:
	shell_root = _build_shell()
	_swap_view(shell_root, true)
	_show_screen(initial_screen)

func _build_shell() -> Control:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var background := ColorRect.new()
	background.color = UI.INK
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(background)

	var shell := HBoxContainer.new()
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shell.add_theme_constant_override("separation", 0)
	root.add_child(shell)

	var sidebar := UI.make_panel(Color("#15171D"), UI.BORDER, 0)
	sidebar.custom_minimum_size.x = 246
	shell.add_child(sidebar)
	var sidebar_margin := MarginContainer.new()
	for side_name in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		sidebar_margin.add_theme_constant_override(side_name, 18)
	sidebar.add_child(sidebar_margin)

	var sidebar_content := VBoxContainer.new()
	sidebar_content.add_theme_constant_override("separation", 7)
	sidebar_margin.add_child(sidebar_content)

	# Brand header with crown
	var brand_row := HBoxContainer.new()
	brand_row.add_theme_constant_override("separation", 8)
	sidebar_content.add_child(brand_row)
	var crown := Control.new()
	crown.custom_minimum_size = Vector2(30, 22)
	crown.draw.connect(func() -> void:
		Art.draw_crown_emblem(crown, crown.size * 0.5, 26.0, UI.ACCENT, 1.0)
	)
	brand_row.add_child(crown)
	brand_row.add_child(UI.make_display_label("COURT KINGZ", 20, UI.ACCENT))
	sidebar_content.add_child(UI.make_label("%s  ·  SEASON %02d" % [GameSession.high_school_level.to_upper(), GameSession.season_number], 10, UI.MUTED, true))

	var divider := HSeparator.new()
	divider.modulate = UI.BORDER
	sidebar_content.add_child(divider)

	navigation_buttons.clear()
	for screen_name in SHELL_SCENES:
		var button := UI.make_button(screen_name, false, 36)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.pressed.connect(_show_screen.bind(screen_name))
		navigation_buttons[screen_name] = button
		sidebar_content.add_child(button)

	var play_live_btn := UI.make_button("▶  PLAY LIVE MATCH", true, 44)
	play_live_btn.pressed.connect(_show_match)
	sidebar_content.add_child(play_live_btn)

	sidebar_content.add_spacer(false)

	var back_menu_btn := UI.make_button("←  MAIN MENU", false, 38)
	back_menu_btn.pressed.connect(_show_main_menu)
	sidebar_content.add_child(back_menu_btn)

	var main := VBoxContainer.new()
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 0)
	shell.add_child(main)

	var header := UI.make_panel(UI.PANEL, UI.BORDER, 0)
	header.custom_minimum_size.y = 70
	main.add_child(header)
	var header_margin := MarginContainer.new()
	header_margin.add_theme_constant_override("margin_left", 24)
	header_margin.add_theme_constant_override("margin_right", 24)
	header_margin.add_theme_constant_override("margin_top", 12)
	header_margin.add_theme_constant_override("margin_bottom", 12)
	header.add_child(header_margin)
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 14)
	header_margin.add_child(header_row)
	page_title = UI.make_display_label("DASHBOARD", 20, UI.TEXT)
	header_row.add_child(page_title)
	header_row.add_spacer(false)
	team_record = UI.make_label("POR  0-0", 13, UI.ACCENT, true)
	header_row.add_child(team_record)

	screen_host = MarginContainer.new()
	screen_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	screen_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_child(screen_host)
	return root

func _show_screen(screen_name: String) -> void:
	if not SHELL_SCENES.has(screen_name):
		return
	active_screen = screen_name
	page_title.text = screen_name.to_upper()
	for child in screen_host.get_children():
		child.queue_free()
	var packed_scene := load(SHELL_SCENES[screen_name]) as PackedScene
	if packed_scene == null:
		return
	var screen := packed_scene.instantiate() as Control
	screen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	screen.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if screen.has_signal("navigate_requested"):
		screen.navigate_requested.connect(func(target: String) -> void:
			if target == "Main Menu":
				_show_main_menu()
			elif target == "Match":
				_show_match()
			else:
				_show_screen(target)
		)
	screen_host.add_child(screen)
	UI.animate_enter(screen, 10.0, 0.22)
	_refresh_navigation()
	_update_record()

func _refresh_navigation() -> void:
	for screen_name in navigation_buttons:
		var button: Button = navigation_buttons[screen_name]
		var selected: bool = screen_name == active_screen
		var background: Color = UI.ACCENT_DARK if selected else UI.PANEL_ALT
		var border: Color = UI.ACCENT if selected else UI.BORDER
		button.add_theme_color_override("font_color", UI.ACCENT if selected else UI.TEXT)
		button.add_theme_stylebox_override("normal", UI._button_style(background, border, 1, selected))
		button.add_theme_stylebox_override("hover", UI._button_style(background.lightened(0.1), UI.ACCENT, 1, true))
		button.add_theme_stylebox_override("pressed", UI._button_style(background.darkened(0.08), UI.ACCENT, 1, true))

func _update_record() -> void:
	if GameSession.user_team != null and is_instance_valid(team_record):
		team_record.text = "%s  %d-%d" % [GameSession.user_team.abbreviation, GameSession.user_team.wins, GameSession.user_team.losses]

func _on_game_completed(_result: Dictionary) -> void:
	# Only auto-jump to Box Score when simulating from inside the Front Office shell;
	# live matches show their own Final Buzzer overlay with a Box Score button.
	if in_shell:
		_show_screen("Box Score")
