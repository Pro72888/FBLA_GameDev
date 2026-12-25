extends Control

const UI = preload("res://scripts/ui/ui_kit.gd")

func _ready() -> void:
	var body := UI.screen_body(self)
	UI.add_heading(body, "Game center", "Choose an opponent and play the next game on the schedule.")

	var setup_panel := UI.make_panel(Color("#20232C"), UI.BORDER, 10)
	setup_panel.custom_minimum_size = Vector2(0, 300)
	body.add_child(setup_panel)
	var content := UI.panel_body(setup_panel, 24)
	content.add_child(UI.make_label("NEXT MATCHUP", 11, UI.ACCENT, true))
	content.add_child(UI.make_label("%s  vs." % GameSession.user_team.name, 22, UI.TEXT, true))
	var opponent_picker := OptionButton.new()
	opponent_picker.custom_minimum_size = Vector2(0, 44)
	content.add_child(opponent_picker)
	for team in GameSession.teams:
		if team.id != GameSession.user_team.id:
			var index := opponent_picker.item_count
			opponent_picker.add_item(team.name)
			opponent_picker.set_item_metadata(index, team.id)
	content.add_child(UI.make_label("Single-game simulation  /  Box score and season record update immediately.", 13, UI.MUTED))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(spacer)
	var play_button := UI.make_button("Simulate game", true)
	play_button.pressed.connect(func():
		if opponent_picker.item_count > 0:
			GameSession.play_game(str(opponent_picker.get_item_metadata(opponent_picker.selected)))
	)
	content.add_child(play_button)

	var rules := UI.make_label("Simulation uses team strength and player offensive ratings to generate a final score and individual box-score lines. The same seed can be supplied to the simulator for reproducible test results.", 13, UI.MUTED)
	rules.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(rules)
