extends Control

signal navigate_requested(screen_name: String)

const UI = preload("res://scripts/ui/ui_kit.gd")

func _ready() -> void:
	var body := UI.screen_body(self)
	UI.add_heading(body, "Season at a glance", "A clear read on your club's position and what needs attention.")

	var metrics := HBoxContainer.new()
	metrics.add_theme_constant_override("separation", 14)
	body.add_child(metrics)
	metrics.add_child(_metric("RECORD", "%d-%d" % [GameSession.user_team.wins, GameSession.user_team.losses], "League play", UI.ACCENT))
	metrics.add_child(_metric("TEAM RATING", "%.0f" % GameSession.user_team.average_rating(), "Roster average", UI.TEXT))
	metrics.add_child(_metric("GAMES PLAYED", str(GameSession.games_played), "Regular season", UI.CORAL))

	var feature_row := HBoxContainer.new()
	feature_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	feature_row.add_theme_constant_override("separation", 14)
	body.add_child(feature_row)

	var next_panel := UI.make_panel(Color("#20232C"), UI.ACCENT, 10, true)
	next_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	feature_row.add_child(next_panel)
	var next_body := UI.panel_body(next_panel, 22)
	next_body.add_child(UI.make_label("NEXT UP", 11, UI.ACCENT, true))
	next_body.add_child(UI.make_label("Harbor City Waves", 23, UI.TEXT, true))
	next_body.add_child(UI.make_label("Home  /  Tonight  /  Game %02d" % (GameSession.games_played + 1), 13, UI.MUTED))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	next_body.add_child(spacer)
	var game_button := UI.make_button("Prepare for game", true)
	game_button.pressed.connect(func(): navigate_requested.emit("Game Center"))
	next_body.add_child(game_button)

	var leaders_panel := UI.make_panel()
	leaders_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	feature_row.add_child(leaders_panel)
	var leaders_body := UI.panel_body(leaders_panel, 22)
	leaders_body.add_child(UI.make_label("ROSTER SNAPSHOT", 11, UI.MUTED, true))
	var sorted_players := GameSession.user_team.roster.duplicate()
	sorted_players.sort_custom(func(a: Player, b: Player): return a.overall > b.overall)
	for index in mini(4, sorted_players.size()):
		var player: Player = sorted_players[index]
		var line := HBoxContainer.new()
		var player_label := UI.make_label("%s  ·  %s" % [player.full_name, player.position], 14, UI.TEXT)
		player_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(player_label)
		line.add_child(UI.make_label(str(player.overall), 14, UI.ACCENT, true))
		leaders_body.add_child(line)

	var footer := UI.make_label("The season is yours to shape. Keep an eye on rotations, performance, and the standings as games are played.", 13, UI.MUTED)
	footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(footer)

func _metric(title: String, value: String, detail: String, value_color: Color) -> PanelContainer:
	var panel := UI.make_panel()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var body := UI.panel_body(panel, 18)
	body.add_child(UI.make_label(title, 11, UI.MUTED, true))
	body.add_child(UI.make_label(value, 30, value_color, true))
	body.add_child(UI.make_label(detail, 12, UI.MUTED))
	return panel
