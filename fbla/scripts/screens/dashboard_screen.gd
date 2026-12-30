extends Control

signal navigate_requested(screen_name: String)

const UI = preload("res://scripts/ui/ui_kit.gd")

var save_status_lbl: Label

func _ready() -> void:
	var body := UI.screen_body(self)
	var team := GameSession.user_team
	var rank := SeasonManager.user_standing_rank(GameSession.teams, team)

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 12)
	body.add_child(top_bar)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_child(UI.make_label("SEASON %02d  ·  WEEK %02d  ·  %d STATE TITLE(S)" % [GameSession.season_number, GameSession.current_week, GameSession.championships_won], 11, UI.ACCENT, true))
	title_col.add_child(UI.make_display_label("%s — CAREER HUB" % team.name.to_upper(), 24, UI.TEXT))
	top_bar.add_child(title_col)

	save_status_lbl = UI.make_label("", 11, UI.SUCCESS, true)
	top_bar.add_child(save_status_lbl)

	var save_btn := UI.make_button("SAVE CAREER", false, 38)
	save_btn.custom_minimum_size = Vector2(130, 38)
	save_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	save_btn.pressed.connect(func() -> void:
		var res := GameSession.save_career()
		if bool(res.ok):
			AudioManager.play("notify")
			save_status_lbl.text = "SAVED!"
		else:
			save_status_lbl.text = "SAVE FAILED"
	)
	top_bar.add_child(save_btn)

	# Key metrics row
	var metrics := HBoxContainer.new()
	metrics.add_theme_constant_override("separation", 12)
	body.add_child(metrics)
	metrics.add_child(_metric("RECORD", "%d-%d" % [team.wins, team.losses], "Rank #%d of %d" % [rank, GameSession.teams.size()], UI.ACCENT))
	metrics.add_child(_metric("TEAM OVR", "%.0f" % team.starting_five_rating(), "Roster Avg %.0f" % team.average_rating(), UI.TEXT))
	metrics.add_child(_metric("CHEMISTRY", "%.0f%%" % team.chemistry, team.chemistry_label(), UI.SUCCESS if team.chemistry >= 75.0 else UI.GOLD))
	metrics.add_child(_metric("MORALE", "%.0f" % team.average_morale(), "Fatigue %.0f%%" % team.average_fatigue(), UI.TEXT))
	var avail_cnt := 0
	for p in team.roster:
		if p.is_available():
			avail_cnt += 1
	metrics.add_child(_metric("AVAILABLE", "%d/%d" % [avail_cnt, team.roster.size()], "%d injured" % (team.roster.size() - avail_cnt), UI.CORAL if avail_cnt < team.roster.size() else UI.SUCCESS))

	var feature_row := HBoxContainer.new()
	feature_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	feature_row.add_theme_constant_override("separation", 14)
	body.add_child(feature_row)

	# Next Matchup Card
	var next_panel := UI.make_panel(Color("#20232C"), UI.ACCENT, 10, true)
	next_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	feature_row.add_child(next_panel)
	var next_body := UI.panel_body(next_panel, 20)

	var nxt := GameSession.get_next_matchup()
	var opp := GameSession.get_selected_opponent()
	var is_home_game := true if nxt.is_empty() else (String(nxt.home_id) == team.id)
	var week_tag := "NEXT MATCHUP" if nxt.is_empty() else ("WEEK %s" % str(nxt.week))
	next_body.add_child(UI.make_label("NEXT UP  ·  %s" % week_tag, 11, UI.ACCENT, true))
	if opp != null:
		next_body.add_child(UI.make_display_label(opp.name.to_upper(), 22, UI.TEXT))
		next_body.add_child(UI.make_label("%s  ·  %d-%d  ·  OVR %.0f  ·  Style: %s" % [
			"HOME" if is_home_game else "AWAY", opp.wins, opp.losses, opp.starting_five_rating(), opp.playing_style
		], 12, UI.MUTED))
	next_body.add_spacer(false)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	next_body.add_child(btn_row)
	var play_btn := UI.make_button("▶  PLAY MATCH", true, 42)
	play_btn.pressed.connect(func() -> void:
		AudioManager.play("click")
		navigate_requested.emit("Match")
	)
	btn_row.add_child(play_btn)
	var setup_btn := UI.make_button("GAME CENTER", false, 42)
	setup_btn.pressed.connect(func() -> void:
		AudioManager.play("click")
		navigate_requested.emit("Game Center")
	)
	btn_row.add_child(setup_btn)

	# Notifications & Quick Actions
	var notif_panel := UI.make_panel(UI.PANEL, UI.BORDER, 10)
	notif_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	feature_row.add_child(notif_panel)
	var notif_body := UI.panel_body(notif_panel, 20)
	notif_body.add_child(UI.make_label("COACH FEED & NOTIFICATIONS", 11, UI.ACCENT, true))
	for msg in GameSession.notifications:
		var lbl := UI.make_label("• " + msg, 12, UI.TEXT)
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		notif_body.add_child(lbl)
	notif_body.add_spacer(false)

	var quick := HBoxContainer.new()
	quick.add_theme_constant_override("separation", 8)
	notif_body.add_child(quick)
	for target: String in ["Team", "Training", "Brackets", "Statistics"]:
		var qb := UI.make_button(target.to_upper(), false, 34)
		qb.pressed.connect(func() -> void:
			AudioManager.play("click")
			navigate_requested.emit(target)
		)
		quick.add_child(qb)

func _metric(title: String, value: String, detail: String, value_color: Color) -> PanelContainer:
	var panel := UI.make_panel()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var body := UI.panel_body(panel, 16)
	body.add_child(UI.make_label(title, 10, UI.MUTED, true))
	body.add_child(UI.make_display_label(value, 26, value_color))
	body.add_child(UI.make_label(detail, 11, UI.MUTED))
	return panel
