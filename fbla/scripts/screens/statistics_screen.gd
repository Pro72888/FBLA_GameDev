extends Control

signal navigate_requested(screen_name: String)

const UI = preload("res://scripts/ui/ui_kit.gd")

func _ready() -> void:
	var body := UI.screen_body(self)
	UI.add_heading(body, "Season statistics", "Cumulative player production across completed league games.")
	var leaders := StatisticsService.player_totals(GameSession.game_history)
	if leaders.is_empty():
		var empty_panel := UI.make_panel()
		var empty_body := UI.panel_body(empty_panel, 22)
		empty_body.add_child(UI.make_label("No games recorded", 18, UI.TEXT, true))
		empty_body.add_child(UI.make_label("Simulate a game to start building the season leaderboard.", 13, UI.MUTED))
		var game_button := UI.make_button("Go to game center", true)
		game_button.pressed.connect(func(): navigate_requested.emit("Game Center"))
		empty_body.add_child(game_button)
		body.add_child(empty_panel)
		return

	var panel := UI.make_panel()
	body.add_child(panel)
	var content := UI.panel_body(panel, 18)
	var header := _row()
	for column in [["PLAYER", 3.0], ["GP", 1.0], ["PTS", 1.0], ["REB", 1.0], ["AST", 1.0]]:
		var label := UI.make_label(column[0], 11, UI.MUTED, true)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.size_flags_stretch_ratio = column[1]
		header.add_child(label)
	content.add_child(header)
	var divider := HSeparator.new()
	divider.modulate = Color("#34454a")
	content.add_child(divider)
	for totals in leaders:
		var row := _row()
		var values := [totals.player_name, str(totals.games), str(totals.points), str(totals.rebounds), str(totals.assists)]
		for index in values.size():
			var label := UI.make_label(values[index], 13, UI.ACCENT if index == 2 else UI.TEXT if index == 0 else UI.MUTED, index == 2)
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			label.size_flags_stretch_ratio = 3.0 if index == 0 else 1.0
			row.add_child(label)
		content.add_child(row)

func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 34
	row.add_theme_constant_override("separation", 8)
	return row