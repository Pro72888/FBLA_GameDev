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
	st_scroll.custom_minimum_size = Vector2(0, 210)
	st_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	st_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	st_panel.add_child(st_scroll)
	var st_body := UI.panel_body(st_scroll, 16)
	st_body.add_child(UI.make_label("REGULAR SEASON STANDINGS  ·  TOP 4 QUALIFY FOR STATE PLAYOFFS", 11, UI.ACCENT, true))

	# Table Header
	var hdr := HBoxContainer.new()
	st_body.add_child(hdr)
	for col in [["#", 34], ["TEAM", 240], ["W-L", 70], ["PCT", 65], ["DIFF", 70], ["OVR", 60], ["CHEM", 65], ["STYLE", 150]]:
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
	bot_row.add_child(sched_panel)
	var sched_body := UI.panel_body(sched_panel, 16)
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
	bot_row.add_child(po_panel)
	var po_body := UI.panel_body(po_panel, 16)
	po_body.add_child(UI.make_label("STATE CHAMPIONSHIP BRACKET", 11, UI.ACCENT, true))
	if GameSession.playoff_bracket.is_empty():
		po_body.add_child(UI.make_label("Playoffs begin after Week 10. Finish in the Top 4 to qualify!", 12, UI.MUTED))
	else:
		for key in ["semi1", "semi2", "final"]:
			if GameSession.playoff_bracket.has(key):
				var m: Dictionary = GameSession.playoff_bracket[key]
				var ht := GameSession.get_team(String(m.home_id))
				var at := GameSession.get_team(String(m.away_id))
				var hname := ht.abbreviation if ht != null else "TBD"
				var aname := at.abbreviation if at != null else "TBD"
				po_body.add_child(UI.make_label("%s: %s vs %s (%d-%d)" % [key.to_upper(), hname, aname, int(m.home_score), int(m.away_score)], 12, UI.TEXT))
