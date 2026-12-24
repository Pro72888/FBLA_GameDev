extends Control

const UI = preload("res://scripts/ui/ui_kit.gd")

func _ready() -> void:
	var body := UI.screen_body(self)
	var team: Team = GameSession.user_team
	UI.add_heading(body, team.name, "%s  /  Club profile" % team.city)

	var metrics := HBoxContainer.new()
	metrics.add_theme_constant_override("separation", 14)
	body.add_child(metrics)
	metrics.add_child(_metric("SEASON RECORD", "%d-%d" % [team.wins, team.losses], UI.ACCENT))
	metrics.add_child(_metric("ROSTER SIZE", str(team.roster.size()), UI.TEXT))
	metrics.add_child(_metric("AVERAGE RATING", "%.1f" % team.average_rating(), UI.CORAL))

	var profile := UI.make_panel()
	body.add_child(profile)
	var profile_body := UI.panel_body(profile, 22)
	profile_body.add_child(UI.make_label("POSITION GROUPS", 11, UI.MUTED, true))
	for position in ["PG", "SG", "SF", "PF", "C"]:
		var count := 0
		var average := 0.0
		for player in team.roster:
			if player.position == position:
				count += 1
				average += player.overall
		var row := HBoxContainer.new()
		var group_label := UI.make_label(position, 13, UI.TEXT, true)
		group_label.custom_minimum_size.x = 48
		row.add_child(group_label)
		row.add_child(UI.make_label("%d players" % count, 13, UI.MUTED))
		row.add_spacer(false)
		row.add_child(UI.make_label("AVG  %.1f" % (average / maxf(1.0, float(count))), 13, UI.ACCENT))
		profile_body.add_child(row)

	var note := UI.make_label("Club operations are connected to the active career. Future roster moves, contracts, and staff decisions can extend this team profile without changing the game screen.", 13, UI.MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(note)

func _metric(title: String, value: String, color: Color) -> PanelContainer:
	var panel := UI.make_panel()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var content := UI.panel_body(panel, 18)
	content.add_child(UI.make_label(title, 11, UI.MUTED, true))
	content.add_child(UI.make_label(value, 26, color, true))
	return panel