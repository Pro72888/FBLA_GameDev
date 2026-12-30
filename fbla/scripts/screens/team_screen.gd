extends Control

signal navigate_requested(screen_name: String)

const UI = preload("res://scripts/ui/ui_kit.gd")
const Art = preload("res://scripts/components/court_art.gd")
const PArt = preload("res://scripts/components/player_art.gd")

var team: Team
var selected_player: Player = null
var card_map: Dictionary = {} # player.id -> PanelContainer
var starters_row: GridContainer
var bench_row: HBoxContainer
var detail_panel: PanelContainer
var detail_body: VBoxContainer
var team_ovr_label: Label
var tp_label: Label
var standalone_mode: bool = false

func _ready() -> void:
	team = GameSession.user_team
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	if not team.roster.is_empty():
		_select_player(team.roster[0], false)

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = UI.INK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var body := UI.screen_body(self)

	# Premium header with school logo, name, record & team overall rating
	var header_panel := UI.make_panel(UI.PANEL, UI.BORDER, 12)
	body.add_child(header_panel)
	var header_margin := MarginContainer.new()
	header_margin.add_theme_constant_override("margin_left", 22)
	header_margin.add_theme_constant_override("margin_right", 22)
	header_margin.add_theme_constant_override("margin_top", 16)
	header_margin.add_theme_constant_override("margin_bottom", 16)
	header_panel.add_child(header_margin)

	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 18)
	header_margin.add_child(header_row)

	# Custom-drawn geometric school logo crest
	var logo := Control.new()
	logo.custom_minimum_size = Vector2(72, 72)
	logo.draw.connect(func() -> void: _draw_team_logo(logo))
	header_row.add_child(logo)

	var title_col := VBoxContainer.new()
	title_col.alignment = BoxContainer.ALIGNMENT_CENTER
	title_col.add_theme_constant_override("separation", 3)
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(title_col)

	var school_tag := UI.make_label("%s  ·  VARSITY BASKETBALL" % team.school_name.to_upper(), 11, UI.ACCENT, true)
	title_col.add_child(school_tag)
	title_col.add_child(UI.make_display_label(team.name.to_upper(), 30, UI.TEXT))
	title_col.add_child(UI.make_label("RECORD %d-%d  ·  CHEM %.0f%% (%s)  ·  MORALE %.0f  ·  INJ %d" % [
		team.wins, team.losses, team.chemistry, team.chemistry_label(), team.average_morale(), team.injured_players().size()
	], 12, UI.MUTED, true))

	# Training points & Team OVR badge
	var right_badges := HBoxContainer.new()
	right_badges.add_theme_constant_override("separation", 14)
	right_badges.alignment = BoxContainer.ALIGNMENT_CENTER
	header_row.add_child(right_badges)

	var tp_box := UI.make_panel(UI.PANEL_ALT, UI.BORDER, 10)
	var tp_inner := UI.panel_body(tp_box, 12)
	tp_inner.add_theme_constant_override("separation", 2)
	var tp_title := UI.make_label("COACH TP", 10, UI.MUTED, true)
	tp_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tp_inner.add_child(tp_title)
	tp_label = UI.make_display_label(str(GameSession.training_points), 24, UI.GOLD)
	tp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tp_inner.add_child(tp_label)
	right_badges.add_child(tp_box)

	var ovr_box := UI.make_panel(UI.ACCENT_DARK, UI.ACCENT, 10, true)
	ovr_box.custom_minimum_size = Vector2(96, 0)
	var ovr_inner := UI.panel_body(ovr_box, 12)
	ovr_inner.add_theme_constant_override("separation", 2)
	var ovr_title := UI.make_label("TEAM OVR", 10, UI.TEXT, true)
	ovr_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ovr_inner.add_child(ovr_title)
	team_ovr_label = UI.make_display_label("%.0f" % team.starting_five_rating(), 32, UI.ACCENT)
	team_ovr_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ovr_inner.add_child(team_ovr_label)
	right_badges.add_child(ovr_box)

	if standalone_mode:
		var back_btn := UI.make_button("← MENU", false, 40)
		back_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
		back_btn.custom_minimum_size = Vector2(104, 40)
		back_btn.pressed.connect(func() -> void: navigate_requested.emit("Main Menu"))
		right_badges.add_child(back_btn)

	# Main split: Roster cards (left) + animated player detail panel (right)
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 18)
	body.add_child(split)

	var roster_scroll := ScrollContainer.new()
	roster_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	roster_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	roster_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	split.add_child(roster_scroll)

	var roster_col := VBoxContainer.new()
	roster_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	roster_col.add_theme_constant_override("separation", 14)
	roster_scroll.add_child(roster_col)

	var starters_hdr := HBoxContainer.new()
	roster_col.add_child(starters_hdr)
	starters_hdr.add_child(UI.make_label("STARTING FIVE", 12, UI.ACCENT, true))
	starters_hdr.add_spacer(false)
	starters_hdr.add_child(UI.make_label("CLICK A PLAYER TO INSPECT & TRAIN", 11, UI.MUTED, true))

	starters_row = GridContainer.new()
	starters_row.columns = 2
	starters_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	starters_row.add_theme_constant_override("h_separation", 12)
	starters_row.add_theme_constant_override("v_separation", 12)
	roster_col.add_child(starters_row)

	var bench_hdr := UI.make_label("BENCH ROTATION", 12, UI.MUTED, true)
	roster_col.add_child(bench_hdr)

	var bench_scroll := ScrollContainer.new()
	bench_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bench_scroll.custom_minimum_size = Vector2(0, 148)
	bench_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	bench_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	roster_col.add_child(bench_scroll)

	bench_row = HBoxContainer.new()
	bench_row.add_theme_constant_override("separation", 12)
	bench_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bench_scroll.add_child(bench_row)

	_populate_cards()

	# Detailed Player Info Side Panel (slides/fades in on selection)
	detail_panel = UI.make_panel(UI.PANEL, UI.ACCENT, 12, true)
	detail_panel.custom_minimum_size = Vector2(360, 0)
	detail_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_child(detail_panel)

	var detail_scroll := ScrollContainer.new()
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_panel.add_child(detail_scroll)

	var dm := MarginContainer.new()
	dm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dm.add_theme_constant_override("margin_left", 20)
	dm.add_theme_constant_override("margin_right", 20)
	dm.add_theme_constant_override("margin_top", 20)
	dm.add_theme_constant_override("margin_bottom", 20)
	detail_scroll.add_child(dm)

	detail_body = VBoxContainer.new()
	detail_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_body.add_theme_constant_override("separation", 12)
	dm.add_child(detail_body)

func _populate_cards() -> void:
	for c in starters_row.get_children():
		c.queue_free()
	for c in bench_row.get_children():
		c.queue_free()
	card_map.clear()

	for p in team.starters():
		var card := _build_player_card(p, true)
		starters_row.add_child(card)
		card_map[p.id] = card

	for p in team.bench():
		var card := _build_player_card(p, false)
		bench_row.add_child(card)
		card_map[p.id] = card

func _build_player_card(player: Player, is_starter: bool) -> PanelContainer:
	var is_selected := selected_player != null and selected_player.id == player.id
	var card := UI.make_panel(
		Color("#21242E") if is_selected else UI.PANEL,
		UI.ACCENT if is_selected else UI.BORDER,
		10,
		is_selected
	)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not is_starter:
		card.custom_minimum_size.x = 225
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_select_player(player, true)
	)
	card.mouse_entered.connect(func() -> void:
		if not is_instance_valid(card):
			return
		if selected_player == null or selected_player.id != player.id:
			var base_st: StyleBox = card.get_theme_stylebox("panel")
			if base_st != null:
				var st: StyleBoxFlat = base_st.duplicate() as StyleBoxFlat
				if st != null:
					st.border_color = UI.ACCENT_BRIGHT
					card.add_theme_stylebox_override("panel", st)
	)
	card.mouse_exited.connect(func() -> void:
		if not is_instance_valid(card):
			return
		if selected_player == null or selected_player.id != player.id:
			var base_st: StyleBox = card.get_theme_stylebox("panel")
			if base_st != null:
				var st: StyleBoxFlat = base_st.duplicate() as StyleBoxFlat
				if st != null:
					st.border_color = UI.BORDER
					card.add_theme_stylebox_override("panel", st)
	)

	var inner := UI.panel_body(card, 14 if is_starter else 12)
	inner.add_theme_constant_override("separation", 8)

	# Top row: Illustrated Portrait + Name + Position + Overall
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	inner.add_child(top)

	var port := Control.new()
	port.custom_minimum_size = Vector2(44, 48)
	port.draw.connect(func() -> void: PArt.draw_portrait(port, Rect2(Vector2.ZERO, port.size), player, true))
	top.add_child(port)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 1)
	top.add_child(info)
	var status_tag := "" if player.is_available() else " [INJ]"
	info.add_child(UI.make_label(player.full_name + status_tag, 14 if is_starter else 13, UI.TEXT if player.is_available() else UI.CORAL, true))
	info.add_child(UI.make_label("%s · %s · #%d · MOR %.0f · FAT %.0f%%" % [player.position, player.year_label, player.jersey_number, player.morale, player.fatigue], 10, UI.MUTED, true))

	var ovr_col := UI.rating_color(player.overall)
	var ovr_lbl := UI.make_display_label(str(player.overall), 24 if is_starter else 20, ovr_col)
	top.add_child(ovr_lbl)

	# 4 attribute mini-bars on starters (compact grid on bench)
	if is_starter:
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 12)
		grid.add_theme_constant_override("v_separation", 5)
		inner.add_child(grid)
		for stat in [["SHT", player.shooting], ["DEF", player.defense], ["PAS", player.passing], ["STM", player.stamina]]:
			grid.add_child(_mini_stat(String(stat[0]), int(stat[1])))
	else:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		inner.add_child(row)
		for stat in [["SHT", player.shooting], ["DEF", player.defense], ["PAS", player.passing], ["STM", player.stamina]]:
			row.add_child(UI.make_label("%s %d" % [stat[0], int(stat[1])], 10, UI.MUTED, true))

	return card

func _mini_stat(abbr: String, val: int) -> VBoxContainer:
	var wrap := VBoxContainer.new()
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.add_theme_constant_override("separation", 2)
	var row := HBoxContainer.new()
	wrap.add_child(row)
	var l1 := UI.make_label(abbr, 10, UI.MUTED, true)
	l1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l1)
	row.add_child(UI.make_label(str(val), 10, UI.rating_color(val), true))
	wrap.add_child(UI.make_stat_bar(float(val), 99.0, UI.ACCENT if val >= 84 else Color("#D97A34"), 5))
	return wrap

func _select_player(player: Player, animate: bool) -> void:
	selected_player = player
	_populate_cards()
	_render_detail_panel(player)
	if animate:
		detail_panel.modulate.a = 0.0
		var orig_x := detail_panel.position.x
		detail_panel.position.x = orig_x + 28.0
		var tw := create_tween().set_parallel(true)
		tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(detail_panel, "modulate:a", 1.0, 0.24)
		tw.tween_property(detail_panel, "position:x", orig_x, 0.26)

func _render_detail_panel(player: Player) -> void:
	for c in detail_body.get_children():
		c.queue_free()

	# Player header banner with Illustrated Portrait
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	detail_body.add_child(top)

	var port := Control.new()
	port.custom_minimum_size = Vector2(68, 76)
	port.draw.connect(func() -> void: PArt.draw_portrait(port, Rect2(Vector2.ZERO, port.size), player, true))
	top.add_child(port)

	var name_col := VBoxContainer.new()
	name_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_col.alignment = BoxContainer.ALIGNMENT_CENTER
	name_col.add_theme_constant_override("separation", 3)
	top.add_child(name_col)
	name_col.add_child(UI.make_display_label(player.full_name.to_upper(), 18, UI.TEXT))
	var tag_row := HBoxContainer.new()
	tag_row.add_theme_constant_override("separation", 6)
	tag_row.add_child(UI.make_pill("#%d %s" % [player.jersey_number, player.position], UI.ACCENT_DARK, UI.ACCENT, 10))
	tag_row.add_child(UI.make_pill("%s · %s · POT %d" % [player.year_label, player.height_formatted(), player.potential], UI.PANEL_ALT, UI.MUTED, 10))
	name_col.add_child(tag_row)
	name_col.add_child(UI.make_label("%s  ·  %s" % [player.archetype, player.personality], 10, UI.ACCENT_BRIGHT, true))

	var ovr_big := UI.make_display_label(str(player.overall), 32, UI.ACCENT)
	top.add_child(ovr_big)

	# Morale, Fatigue & Lineup Swap bar
	var status_row := HBoxContainer.new()
	status_row.add_theme_constant_override("separation", 8)
	detail_body.add_child(status_row)
	status_row.add_child(UI.make_pill("MORALE: %s (%.0f)" % [player.morale_label(), player.morale], UI.PANEL_ALT, UI.SUCCESS if player.morale >= 75.0 else (UI.CORAL if player.morale < 50.0 else UI.GOLD), 10))
	status_row.add_child(UI.make_pill("FATIGUE: %.0f%%" % player.fatigue, UI.PANEL_ALT, UI.CORAL if player.fatigue >= 65.0 else UI.TEXT, 10))

	if player.injury_status != "Healthy":
		detail_body.add_child(UI.make_pill("INJURY: %s (%s · %d gm)" % [player.injury_name, player.injury_status, player.recovery_games], Color("#3D1215"), UI.CORAL, 10))

	var idx := team.roster.find(player)
	var is_starter := idx >= 0 and idx < 5
	var swap_btn := UI.make_button("MOVE TO BENCH" if is_starter else "PROMOTE TO STARTING 5", not is_starter, 34)
	swap_btn.pressed.connect(func() -> void:
		AudioManager.play("click")
		if is_starter and team.roster.size() > 5:
			team.swap_roster_slots(idx, 5)
		elif not is_starter and idx >= 5:
			MoraleManager.apply_coach_action(team, player, "make_starter")
		team_ovr_label.text = "%.0f" % team.starting_five_rating()
		_populate_cards()
		_render_detail_panel(player)
	)
	detail_body.add_child(swap_btn)

	# Coach Morale / Role Actions
	var coach_row := HBoxContainer.new()
	coach_row.add_theme_constant_override("separation", 6)
	detail_body.add_child(coach_row)
	for act: Array in [["ENCOURAGE", "encourage"], ["PROMISE START", "promise_starter"], ["REST DAY", "rest"]]:
		var ab := UI.make_button(String(act[0]), false, 30)
		ab.add_theme_font_size_override("font_size", 10)
		var aid := String(act[1])
		ab.pressed.connect(func() -> void:
			AudioManager.play("notify")
			MoraleManager.apply_coach_action(team, player, aid)
			_populate_cards()
			_render_detail_panel(player)
		)
		coach_row.add_child(ab)

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0, 1)
	sep.color = UI.BORDER
	detail_body.add_child(sep)

	# 4-axis attribute radar graphic
	var radar := Control.new()
	radar.custom_minimum_size = Vector2(0, 148)
	radar.draw.connect(func() -> void: _draw_radar(radar, player))
	detail_body.add_child(radar)

	# Detailed attribute bars
	for attr_pair in [
		["SHOOTING", "shooting", player.shooting],
		["DEFENSE", "defense", player.defense],
		["PASSING", "passing", player.passing],
		["STAMINA", "stamina", player.stamina],
	]:
		var row_wrap := VBoxContainer.new()
		row_wrap.add_theme_constant_override("separation", 4)
		var lr := HBoxContainer.new()
		row_wrap.add_child(lr)
		var lbl := UI.make_label(String(attr_pair[0]), 11, UI.MUTED, true)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lr.add_child(lbl)
		var v := int(attr_pair[2])
		lr.add_child(UI.make_label("%d / 99" % v, 12, UI.rating_color(v), true))
		row_wrap.add_child(UI.make_stat_bar(float(v), 99.0, UI.ACCENT if v >= 85 else Color("#FF8A33"), 8))
		detail_body.add_child(row_wrap)

	# Coach Insight Card (ties directly to coaching/training vision)
	var insight := UI.make_panel(Color("#16181F"), UI.BORDER, 8)
	var ibody := UI.panel_body(insight, 12)
	ibody.add_theme_constant_override("separation", 4)
	ibody.add_child(UI.make_label("COACH'S SCOUTING REPORT", 10, UI.ACCENT, true))
	var tip := UI.make_label(player.coach_tip(), 12, UI.TEXT)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ibody.add_child(tip)
	detail_body.add_child(insight)

	# Training actions (spend 1 Coach TP to train +2 in any skill)
	detail_body.add_child(UI.make_label("QUICK TRAINING DRILL  (1 TP → +2)", 11, UI.MUTED, true))
	var train_grid := GridContainer.new()
	train_grid.columns = 2
	train_grid.add_theme_constant_override("h_separation", 8)
	train_grid.add_theme_constant_override("v_separation", 8)
	detail_body.add_child(train_grid)

	for drill in [
		["+ SHOOTING", "shooting"],
		["+ DEFENSE", "defense"],
		["+ PASSING", "passing"],
		["+ STAMINA", "stamina"],
	]:
		var key := String(drill[1])
		var btn := UI.make_button(String(drill[0]), false, 36)
		btn.add_theme_font_size_override("font_size", 11)
		btn.disabled = GameSession.training_points <= 0
		btn.pressed.connect(func() -> void: _train_player(player, key))
		train_grid.add_child(btn)

func _train_player(player: Player, attr: String) -> void:
	if GameSession.training_points <= 0:
		return
	GameSession.training_points -= 1
	player.train_attribute(attr, 2)
	tp_label.text = str(GameSession.training_points)
	team_ovr_label.text = "%.0f" % team.starting_five_rating()
	_populate_cards()
	_render_detail_panel(player)
	# Subtle pop animation on team overall
	team_ovr_label.pivot_offset = team_ovr_label.size * 0.5
	team_ovr_label.scale = Vector2.ONE * 1.25
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(team_ovr_label, "scale", Vector2.ONE, 0.25)

func _draw_team_logo(ci: Control) -> void:
	var c := ci.size * 0.5
	var r := minf(ci.size.x, ci.size.y) * 0.44
	# Shield silhouette
	var shield := PackedVector2Array([
		c + Vector2(0, -r),
		c + Vector2(r * 0.88, -r * 0.55),
		c + Vector2(r * 0.72, r * 0.45),
		c + Vector2(0, r * 1.02),
		c + Vector2(-r * 0.72, r * 0.45),
		c + Vector2(-r * 0.88, -r * 0.55),
	])
	ci.draw_colored_polygon(shield, UI.ACCENT_DARK)
	var border_pts: PackedVector2Array = shield.duplicate()
	border_pts.append(shield[0])
	ci.draw_polyline(border_pts, UI.ACCENT, 2.5, true)
	Art.draw_crown_emblem(ci, c + Vector2(0, -r * 0.22), r * 0.95, UI.ACCENT, 1.0)
	ci.draw_string(UI.font_display(), c + Vector2(-r * 0.55, r * 0.54), team.abbreviation, HORIZONTAL_ALIGNMENT_CENTER, r * 1.1, 15, UI.TEXT)

func _draw_radar(ci: Control, player: Player) -> void:
	var c := ci.size * 0.5
	var max_r := minf(ci.size.x, ci.size.y) * 0.36
	# Concentric diamonds
	for ring: float in [0.33, 0.66, 1.0]:
		var rr: float = max_r * ring
		var pts := PackedVector2Array([
			c + Vector2(0, -rr),
			c + Vector2(rr, 0),
			c + Vector2(0, rr),
			c + Vector2(-rr, 0),
			c + Vector2(0, -rr),
		])
		ci.draw_polyline(pts, Color(1.0, 1.0, 1.0, 0.14), 1.0, true)
	# Axes
	ci.draw_line(c + Vector2(0, -max_r), c + Vector2(0, max_r), Color(1.0, 1.0, 1.0, 0.12), 1.0, true)
	ci.draw_line(c + Vector2(-max_r, 0), c + Vector2(max_r, 0), Color(1.0, 1.0, 1.0, 0.12), 1.0, true)

	# Player polygon (top=SHT, right=PAS, bottom=STM, left=DEF)
	var s_sht := clampf(float(player.shooting) / 99.0, 0.15, 1.0) * max_r
	var s_pas := clampf(float(player.passing) / 99.0, 0.15, 1.0) * max_r
	var s_stm := clampf(float(player.stamina) / 99.0, 0.15, 1.0) * max_r
	var s_def := clampf(float(player.defense) / 99.0, 0.15, 1.0) * max_r
	var ppts := PackedVector2Array([
		c + Vector2(0, -s_sht),
		c + Vector2(s_pas, 0),
		c + Vector2(0, s_stm),
		c + Vector2(-s_def, 0),
	])
	ci.draw_colored_polygon(ppts, Color(1.0, 0.42, 0.0, 0.32))
	var outline: PackedVector2Array = ppts.duplicate()
	outline.append(ppts[0])
	ci.draw_polyline(outline, UI.ACCENT, 2.2, true)
	for pt in ppts:
		ci.draw_circle(pt, 4.0, UI.ACCENT_BRIGHT)

	# Axis labels
	var font := UI.font_bold()
	ci.draw_string(font, c + Vector2(-22, -max_r - 8), "SHT %d" % player.shooting, HORIZONTAL_ALIGNMENT_CENTER, 44, 10, UI.TEXT)
	ci.draw_string(font, c + Vector2(-24, max_r + 16), "STM %d" % player.stamina, HORIZONTAL_ALIGNMENT_CENTER, 48, 10, UI.TEXT)
	ci.draw_string(font, c + Vector2(max_r + 8, 4), "PAS %d" % player.passing, HORIZONTAL_ALIGNMENT_LEFT, 54, 10, UI.TEXT)
	ci.draw_string(font, c + Vector2(-max_r - 58, 4), "DEF %d" % player.defense, HORIZONTAL_ALIGNMENT_RIGHT, 50, 10, UI.TEXT)
