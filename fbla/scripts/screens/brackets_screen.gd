extends Control

signal navigate_requested(screen_name: String)

const UI = preload("res://scripts/ui/ui_kit.gd")

var standalone_mode: bool = false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = UI.INK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var body := UI.screen_body(self)

	var bracket: Dictionary = GameSession.playoff_bracket
	var is_projected := bracket.is_empty()
	if is_projected:
		bracket = SeasonManager.build_playoff_bracket(GameSession.teams)

	# Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	body.add_child(hdr)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 2)
	var status_txt := "PROJECTED SEEDING  ·  REGULAR SEASON (WEEK %d OF %d)" % [mini(GameSession.current_week, SeasonManager.REGULAR_SEASON_WEEKS), SeasonManager.REGULAR_SEASON_WEEKS]
	if not is_projected:
		status_txt = "OFFICIAL %s CHAMPIONSHIP  ·  %s" % [GameSession.high_school_level.to_upper(), String(bracket.get("round", "ROUND OF 16"))]
	title_col.add_child(UI.make_label(status_txt, 11, UI.ACCENT, true))
	title_col.add_child(UI.make_display_label("16-TEAM TOURNAMENT BRACKET", 26, UI.TEXT))
	title_col.add_child(UI.make_label("Winners advance right. Your team (%s) is highlighted in orange." % GameSession.user_team.abbreviation, 12, UI.MUTED))
	hdr.add_child(title_col)

	var round_state := String(bracket.get("round", "ROUND OF 16"))
	if not is_projected and round_state == "COMPLETE":
		var next_btn := UI.make_button("START SEASON %d" % (GameSession.season_number + 1), true, 40)
		next_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
		next_btn.custom_minimum_size = Vector2(165, 40)
		next_btn.pressed.connect(func() -> void:
			AudioManager.play("notify")
			GameSession.start_next_season()
			navigate_requested.emit("Dashboard")
		)
		hdr.add_child(next_btn)
	else:
		var play_btn := UI.make_button("PLAY NEXT GAME", true, 40)
		play_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
		play_btn.custom_minimum_size = Vector2(150, 40)
		play_btn.pressed.connect(func() -> void:
			AudioManager.play("click")
			navigate_requested.emit("Match")
		)
		hdr.add_child(play_btn)

	if standalone_mode:
		var back_btn := UI.make_button("← MENU", false, 40)
		back_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
		back_btn.custom_minimum_size = Vector2(96, 40)
		back_btn.pressed.connect(func() -> void:
			AudioManager.play("click")
			navigate_requested.emit("Main Menu")
		)
		hdr.add_child(back_btn)

	# Scrollable full 16-team bracket
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	body.add_child(scroll)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 24)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(cols)

	cols.add_child(_build_round_column("ROUND OF 16", bracket.get("round_1", []), 8, 12, is_projected, String(bracket.get("round", "")) == "ROUND OF 16"))
	cols.add_child(_build_round_column("QUARTERFINALS", bracket.get("qf", []), 4, 72, is_projected, String(bracket.get("round", "")) == "QUARTERFINALS"))
	cols.add_child(_build_round_column("SEMIFINALS", bracket.get("sf", []), 2, 185, is_projected, String(bracket.get("round", "")) == "SEMIFINALS"))
	cols.add_child(_build_round_column("STATE FINAL", bracket.get("final", []), 1, 320, is_projected, String(bracket.get("round", "")) == "STATE FINAL"))
	cols.add_child(_build_champion_column(String(bracket.get("champion_id", "")), is_projected))

func _build_round_column(title: String, matches: Array, expected: int, spacing: int, is_projected: bool, is_active_round: bool) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(236, 0)
	col.add_theme_constant_override("separation", 10)

	var hdr_pill := UI.make_pill(
		title + ("  ·  NEXT" if (not is_projected and is_active_round) else ""),
		UI.ACCENT_DARK if (not is_projected and is_active_round) else UI.PANEL_ALT,
		UI.ACCENT if (not is_projected and is_active_round) else UI.MUTED,
		10
	)
	col.add_child(hdr_pill)

	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", spacing)
	col.add_child(box)

	for i in range(expected):
		var m: Dictionary = matches[i] if i < matches.size() else {}
		box.add_child(_build_match_card(m, is_projected, is_active_round))
	return col

func _build_match_card(m: Dictionary, is_projected: bool, is_active_round: bool) -> PanelContainer:
	var hid := String(m.get("home_id", ""))
	var aid := String(m.get("away_id", ""))
	var wid := String(m.get("winner_id", ""))
	var hs := int(m.get("home_score", 0))
	var aws := int(m.get("away_score", 0))
	var h_seed := int(m.get("home_seed", 0))
	var a_seed := int(m.get("away_seed", 0))
	var ht: Team = GameSession.get_team(hid) if not hid.is_empty() else null
	var at: Team = GameSession.get_team(aid) if not aid.is_empty() else null

	var has_user := (hid == GameSession.user_team.id or aid == GameSession.user_team.id)
	var is_next_user := (not is_projected and is_active_round and wid.is_empty() and has_user)
	var border_col := UI.ACCENT if (has_user or is_next_user) else UI.BORDER
	var card := UI.make_panel(Color("#1D212A") if has_user else UI.PANEL, border_col, 8, is_next_user)
	var cm := MarginContainer.new()
	cm.add_theme_constant_override("margin_left", 10)
	cm.add_theme_constant_override("margin_right", 10)
	cm.add_theme_constant_override("margin_top", 7)
	cm.add_theme_constant_override("margin_bottom", 7)
	card.add_child(cm)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	cm.add_child(v)

	v.add_child(_team_line(ht, h_seed, hs, wid, hid, hid == GameSession.user_team.id))
	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0, 1)
	sep.color = UI.BORDER
	v.add_child(sep)
	v.add_child(_team_line(at, a_seed, aws, wid, aid, aid == GameSession.user_team.id))

	var footer_txt := "PROJECTED"
	var footer_col := UI.MUTED
	if not is_projected:
		if not wid.is_empty():
			var wt := GameSession.get_team(wid)
			footer_txt = "FINAL  ·  WINNER: %s" % (wt.abbreviation if wt != null else wid)
			footer_col = UI.SUCCESS if wid == GameSession.user_team.id else UI.MUTED
		elif is_next_user:
			footer_txt = "YOUR NEXT GAME"
			footer_col = UI.ACCENT
		elif not hid.is_empty() and not aid.is_empty():
			footer_txt = "UPCOMING"
			footer_col = UI.TEXT
		else:
			footer_txt = "TBD"
	var fl := UI.make_label(footer_txt, 9, footer_col, is_next_user or not wid.is_empty())
	fl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(fl)
	return card

func _team_line(team: Team, seed_num: int, score: int, winner_id: String, team_id: String, is_user: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var decided := not winner_id.is_empty()
	var is_winner := decided and winner_id == team_id
	var is_loser := decided and winner_id != team_id

	var seed_txt := ("#%d" % seed_num) if seed_num > 0 else "–"
	var s_lbl := UI.make_label(seed_txt, 10, UI.ACCENT if is_user else UI.MUTED, true)
	s_lbl.custom_minimum_size = Vector2(24, 0)
	row.add_child(s_lbl)

	var name_txt: String = team.name if team != null else "TBD"
	if team != null and name_txt.length() > 17:
		name_txt = "%s (%s)" % [team.mascot, team.abbreviation]
	var n_col := UI.ACCENT if (is_user and not is_loser) else (UI.TEXT if (not is_loser) else Color(0.50, 0.52, 0.56))
	var n_lbl := UI.make_label(name_txt, 11, n_col, is_winner or is_user)
	n_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(n_lbl)

	var sc_txt := str(score) if decided else "–"
	var sc_lbl := UI.make_label(sc_txt, 11, UI.ACCENT if is_winner else n_col, is_winner)
	row.add_child(sc_lbl)
	return row

func _build_champion_column(champ_id: String, is_projected: bool) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(210, 0)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 10)

	var card := UI.make_panel(UI.ACCENT_DARK if not champ_id.is_empty() else UI.PANEL, UI.GOLD if not champ_id.is_empty() else UI.BORDER, 12, not champ_id.is_empty())
	var cb := UI.panel_body(card, 20)
	cb.alignment = BoxContainer.ALIGNMENT_CENTER
	cb.add_theme_constant_override("separation", 8)

	var tag := UI.make_label("%s CHAMPION" % GameSession.high_school_level.to_upper(), 10, UI.GOLD, true)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cb.add_child(tag)

	if not is_projected and not champ_id.is_empty():
		var ct := GameSession.get_team(champ_id)
		var cname: String = ct.name.to_upper() if ct != null else "CHAMPION"
		var cl := UI.make_display_label(cname, 20, UI.TEXT)
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cb.add_child(cl)
		var sub := UI.make_label("Season %d Winner!" % GameSession.season_number, 12, UI.GOLD, true)
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cb.add_child(sub)
	else:
		var cl := UI.make_display_label("TBD", 26, UI.MUTED)
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cb.add_child(cl)
		var sub := UI.make_label("Win 4 playoff games to lift the trophy.", 11, UI.MUTED)
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cb.add_child(sub)

	col.add_child(card)
	return col
