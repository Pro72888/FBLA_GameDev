extends Control

signal navigate_requested(screen_name: String)

const UI = preload("res://scripts/ui/ui_kit.gd")

func _ready() -> void:
	var body := UI.screen_body(self)
	var result: Dictionary = GameSession.last_game_result
	if result.is_empty():
		UI.add_heading(body, "Box score", "Game results appear here after the next simulation.")
		var start_button := UI.make_button("Go to game center", true)
		start_button.pressed.connect(func(): navigate_requested.emit("Game Center"))
		body.add_child(start_button)
		return

	UI.add_heading(body, "Final box score", "%s  /  Game %02d" % [GameSession.user_team.name, GameSession.games_played])
	var score_panel := UI.make_panel(Color("#20232C"), UI.ACCENT, 10)
	body.add_child(score_panel)
	var score_row := HBoxContainer.new()
	score_row.add_theme_constant_override("separation", 20)
	score_row.add_theme_constant_override("margin_left", 22)
	score_row.add_theme_constant_override("margin_right", 22)
	score_row.add_theme_constant_override("margin_top", 18)
	score_row.add_theme_constant_override("margin_bottom", 18)
	score_panel.add_child(score_row)
	score_row.add_child(_score_team(result.home_team_name, int(result.home_score)))
	score_row.add_child(UI.make_label("FINAL", 11, UI.MUTED, true))
	score_row.add_child(_score_team(result.away_team_name, int(result.away_score)))

	var tables_scroll := ScrollContainer.new()
	tables_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tables_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tables_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	tables_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	body.add_child(tables_scroll)
	var tables_col := VBoxContainer.new()
	tables_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tables_col.add_theme_constant_override("separation", 12)
	tables_scroll.add_child(tables_col)

	var home_table := _box_score_table(result.home_team_name, result.home_box_score)
	tables_col.add_child(home_table)
	var away_table := _box_score_table(result.away_team_name, result.away_box_score)
	tables_col.add_child(away_table)
	var dashboard_button := UI.make_button("Return to dashboard")
	dashboard_button.pressed.connect(func(): navigate_requested.emit("Dashboard"))
	body.add_child(dashboard_button)

func _score_team(team_name: String, points: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(UI.make_label(team_name, 14, UI.TEXT, true))
	column.add_child(UI.make_label(str(points), 32, UI.ACCENT, true))
	return column

func _box_score_table(team_name: String, lines: Array) -> PanelContainer:
	var panel := UI.make_panel()
	var content := UI.panel_body(panel, 16)
	content.add_child(UI.make_label(team_name, 14, UI.TEXT, true))
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	for title: String in ["PLAYER", "PTS", "REB", "AST", "STL", "BLK"]:
		var label := UI.make_label(title, 10, UI.MUTED, true)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.size_flags_stretch_ratio = 3.0 if title == "PLAYER" else 1.0
		header.add_child(label)
	content.add_child(header)
	for line in lines:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var values := [line.player_name, str(line.points), str(line.rebounds), str(line.assists), str(line.steals), str(line.blocks)]
		for index in values.size():
			var label := UI.make_label(values[index], 12, UI.TEXT if index == 0 else UI.MUTED)
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			label.size_flags_stretch_ratio = 3.0 if index == 0 else 1.0
			row.add_child(label)
		content.add_child(row)
	return panel
