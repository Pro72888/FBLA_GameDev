extends Control

signal navigate_requested(screen_name: String)

const UI = preload("res://scripts/ui/ui_kit.gd")

func _ready() -> void:
	var body := UI.screen_body(self)
	UI.add_heading(body, "League Standings & Playoffs", "Track every rival school, point differential, and the State Championship bracket.")

	var standings := SeasonManager.get_standings(GameSession.teams)

	var st_panel := UI.make_panel(UI.PANEL, UI.BORDER, 12)
	body.add_child(st_panel)
	var st_scroll := ScrollContainer.new()
	st_scroll.custom_minimum_size = Vector2(0, 235)
	st_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	st_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	st_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	st_panel.add_child(st_scroll)
	var st_margin := MarginContainer.new()
	st_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for s in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		st_margin.add_theme_constant_override(s, 16)
	st_scroll.add_child(st_margin)
	var st_body := VBoxContainer.new()
	st_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	st_body.add_theme_constant_override("separation", 8)
	st_margin.add_child(st_body)
	st_body.add_child(UI.make_label("REGULAR SEASON STANDINGS  ·  16-TEAM LEAGUE (SEEDED FOR BRACKET)", 11, UI.ACCENT, true))

	# Table Header
	var hdr := HBoxContainer.new()
	st_body.add_child(hdr)
	for col: Array in [["#", 34], ["TEAM", 240], ["W-L", 70], ["PCT", 65], ["DIFF", 70], ["OVR", 60], ["CHEM", 65], ["STYLE", 150]]:
		var l := UI.make_label(String(col[0]), 11, UI.MUTED, true)
		l.custom_minimum_size = Vector2(int(col[1]), 0)
		hdr.add_child(l)

	for i in range(standings.size()):
		var t: Team = standings[i]
		var is_user := (t == GameSession.user_team)
		var row := HBoxContainer.new()
		st_body.add_child(row)
		var diff := t.points_for - t.points_against
		var vals := [
			["#%d" % (i + 1), 34, UI.ACCENT if i < 4 else UI.MUTED],
			[t.name + (" (YOU)" if is_user else ""), 240, UI.ACCENT if is_user else UI.TEXT],
			["%d-%d" % [t.wins, t.losses], 70, UI.TEXT],
			["%.3f" % t.win_pct(), 65, UI.MUTED],
			[("%+d" % diff), 70, UI.SUCCESS if diff >= 0 else UI.CORAL],
			["%.0f" % t.starting_five_rating(), 60, UI.TEXT],
			["%.0f%%" % t.chemistry, 65, UI.MUTED],
			[t.playing_style, 150, UI.MUTED],
		]
		for v in vals:
			var l := UI.make_label(String(v[0]), 12, v[2], is_user)
			l.custom_minimum_size = Vector2(int(v[1]), 0)
			row.add_child(l)

	# Playoff Bracket / Upcoming Schedule Preview
	var bot_row := HBoxContainer.new()
	bot_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bot_row.add_theme_constant_override("separation", 14)
	body.add_child(bot_row)

	var sched_panel := UI.make_panel(UI.PANEL, UI.BORDER, 12)
	sched_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sched_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bot_row.add_child(sched_panel)
	var sched_scroll := ScrollContainer.new()
	sched_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sched_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	sched_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	sched_panel.add_child(sched_scroll)
	var sched_m := MarginContainer.new()
	sched_m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for s in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		sched_m.add_theme_constant_override(s, 16)
	sched_scroll.add_child(sched_m)
	var sched_body := VBoxContainer.new()
	sched_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sched_body.add_theme_constant_override("separation", 6)
	sched_m.add_child(sched_body)
	sched_body.add_child(UI.make_label("YOUR SCHEDULE", 11, UI.ACCENT, true))
	for g in GameSession.schedule:
		if g.home_id == GameSession.user_team.id or g.away_id == GameSession.user_team.id:
			var ht := GameSession.get_team(String(g.home_id))
			var at := GameSession.get_team(String(g.away_id))
			if ht == null or at == null:
				continue
			var txt := "WK %02d  ·  %s vs %s" % [int(g.week), ht.abbreviation, at.abbreviation]
			if bool(g.played):
				txt += "   (%d - %d)" % [int(g.home_score), int(g.away_score)]
			sched_body.add_child(UI.make_label(txt, 11, UI.TEXT if not bool(g.played) else UI.MUTED))

	var po_panel := UI.make_panel(UI.PANEL, UI.ACCENT if GameSession.in_playoffs else UI.BORDER, 12)
	po_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	po_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bot_row.add_child(po_panel)
	var po_scroll := ScrollContainer.new()
	po_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	po_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	po_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	po_panel.add_child(po_scroll)
	var po_m := MarginContainer.new()
	po_m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for s in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		po_m.add_theme_constant_override(s, 16)
	po_scroll.add_child(po_m)
	var po_body := VBoxContainer.new()
	po_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	po_body.add_theme_constant_override("separation", 8)
	po_m.add_child(po_body)
	po_body.add_child(UI.make_label("16-TEAM CHAMPIONSHIP BRACKET", 11, UI.ACCENT, true))
	if GameSession.playoff_bracket.is_empty():
		po_body.add_child(UI.make_label("Playoffs begin after Week 8. Open the Brackets page anytime to view projected matchups for all 16 teams!", 12, UI.MUTED))
	else:
		var rnd := String(GameSession.playoff_bracket.get("round", "ROUND OF 16"))
		var rkey := SeasonManager.round_key(rnd)
		po_body.add_child(UI.make_label("CURRENT ROUND: %s" % rnd, 12, UI.ACCENT, true))
		if not rkey.is_empty() and GameSession.playoff_bracket.has(rkey):
			for m_var in (GameSession.playoff_bracket[rkey] as Array):
				var m: Dictionary = m_var
				var ht := GameSession.get_team(String(m.get("home_id", "")))
				var at := GameSession.get_team(String(m.get("away_id", "")))
				var hname: String = ht.abbreviation if ht != null else "TBD"
				var aname: String = at.abbreviation if at != null else "TBD"
				po_body.add_child(UI.make_label("%s vs %s (%d-%d)" % [hname, aname, int(m.get("home_score", 0)), int(m.get("away_score", 0))], 12, UI.TEXT))
	var open_br_btn := UI.make_button("OPEN FULL 16-TEAM BRACKET", true, 36)
	open_br_btn.pressed.connect(func() -> void: navigate_requested.emit("Brackets"))
	po_body.add_child(open_br_btn)
