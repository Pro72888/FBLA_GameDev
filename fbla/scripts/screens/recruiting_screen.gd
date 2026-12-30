extends Control

signal navigate_requested(screen_name: String)

const UI = preload("res://scripts/ui/ui_kit.gd")
const PArt = preload("res://scripts/components/player_art.gd")

var team: Team
var standalone_mode: bool = false
var pos_filter: String = "ALL"
var selected_recruit: Player = null

var roster_cap_lbl: PanelContainer
var tp_lbl: Label
var list_col: VBoxContainer
var detail_col: VBoxContainer
var filter_btns: Dictionary = {}

func _ready() -> void:
	team = GameSession.user_team
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if GameSession.recruit_pool.is_empty():
		GameSession.recruit_pool = RecruitingManager.generate_recruit_pool(10)
	if not GameSession.recruit_pool.is_empty():
		selected_recruit = GameSession.recruit_pool[0]
	_build_ui()
	_populate_recruits()
	_render_detail()

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = UI.INK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var body := UI.screen_body(self)

	# Header
	var hdr := UI.make_panel(UI.PANEL, UI.BORDER, 12)
	body.add_child(hdr)
	var hm := MarginContainer.new()
	for s in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		hm.add_theme_constant_override(s, 16)
	hdr.add_child(hm)
	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 14)
	hm.add_child(hrow)

	var tcol := VBoxContainer.new()
	tcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tcol.add_child(UI.make_label("SCOUTING & RECRUITING  ·  HIGH SCHOOL PROSPECTS", 11, UI.ACCENT, true))
	tcol.add_child(UI.make_display_label("RECRUITING BOARD", 26, UI.TEXT))
	hrow.add_child(tcol)

	roster_cap_lbl = UI.make_pill("ROSTER %d/%d" % [team.roster.size(), RecruitingManager.MAX_ROSTER_SIZE], UI.PANEL_ALT, UI.TEXT, 11)
	hrow.add_child(roster_cap_lbl)
	tp_lbl = UI.make_display_label("TP: %d" % GameSession.training_points, 20, UI.GOLD)
	hrow.add_child(tp_lbl)

	var refresh_btn := UI.make_button("SCOUT NEW", false, 38)
	refresh_btn.custom_minimum_size = Vector2(120, 38)
	refresh_btn.pressed.connect(func() -> void:
		AudioManager.play("click")
		GameSession.recruit_pool = RecruitingManager.generate_recruit_pool(10)
		selected_recruit = GameSession.recruit_pool[0] if not GameSession.recruit_pool.is_empty() else null
		_populate_recruits()
		_render_detail()
	)
	hrow.add_child(refresh_btn)

	if standalone_mode:
		var back_btn := UI.make_button("← MENU", false, 38)
		back_btn.custom_minimum_size = Vector2(104, 38)
		back_btn.pressed.connect(func() -> void:
			AudioManager.play("click")
			navigate_requested.emit("Main Menu")
		)
		hrow.add_child(back_btn)

	# Position filters
	var frow := HBoxContainer.new()
	frow.add_theme_constant_override("separation", 8)
	body.add_child(frow)
	for pos: String in ["ALL", "PG", "SG", "SF", "PF", "C"]:
		var btn := UI.make_button(pos, pos == pos_filter, 32)
		btn.custom_minimum_size = Vector2(68, 32)
		btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		btn.pressed.connect(func() -> void:
			AudioManager.play("click")
			pos_filter = pos
			_refresh_filters()
			_populate_recruits()
		)
		frow.add_child(btn)
		filter_btns[pos] = btn

	# Main split: Prospect list + Detail/Comparison panel
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 16)
	body.add_child(split)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	split.add_child(scroll)
	list_col = VBoxContainer.new()
	list_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_col.add_theme_constant_override("separation", 8)
	scroll.add_child(list_col)

	var d_panel := UI.make_panel(UI.PANEL, UI.ACCENT, 12, true)
	d_panel.custom_minimum_size = Vector2(360, 0)
	split.add_child(d_panel)
	var d_scroll := ScrollContainer.new()
	d_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	d_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	d_panel.add_child(d_scroll)
	var dm := MarginContainer.new()
	dm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for s in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		dm.add_theme_constant_override(s, 18)
	d_scroll.add_child(dm)
	detail_col = VBoxContainer.new()
	detail_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_col.add_theme_constant_override("separation", 10)
	dm.add_child(detail_col)

func _refresh_filters() -> void:
	for pos in filter_btns:
		var b: Button = filter_btns[pos]
		var on: bool = (String(pos) == pos_filter)
		b.add_theme_stylebox_override("normal", UI._button_style(UI.ACCENT if on else UI.PANEL_ALT, UI.ACCENT_BRIGHT if on else UI.BORDER, 0, on))

func _populate_recruits() -> void:
	for ch in list_col.get_children():
		ch.queue_free()
	for r in GameSession.recruit_pool:
		if pos_filter != "ALL" and r.position != pos_filter:
			continue
		var sel := (r == selected_recruit)
		var card := UI.make_panel(UI.ACCENT_DARK if sel else UI.PANEL, UI.ACCENT if sel else UI.BORDER, 10)
		list_col.add_child(card)
		var cm := MarginContainer.new()
		for s in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
			cm.add_theme_constant_override(s, 10)
		card.add_child(cm)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		cm.add_child(row)

		var port := Control.new()
		port.custom_minimum_size = Vector2(46, 52)
		port.draw.connect(func() -> void: PArt.draw_portrait(port, Rect2(Vector2.ZERO, port.size), r, false))
		row.add_child(port)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_child(UI.make_label("%s  ·  %s (%s)" % [r.full_name, r.position, r.year_label], 14, UI.TEXT, true))
		info.add_child(UI.make_label("%s  ·  %s  ·  POT %d" % [r.archetype, r.personality, r.potential], 11, UI.MUTED))
		row.add_child(info)

		var ovr_lbl := UI.make_display_label(str(r.overall), 24, UI.ACCENT)
		row.add_child(ovr_lbl)

		var btn := Button.new()
		btn.flat = true
		btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.pressed.connect(func() -> void:
			AudioManager.play("click")
			selected_recruit = r
			_populate_recruits()
			_render_detail()
		)
		card.add_child(btn)

func _render_detail() -> void:
	for ch in detail_col.get_children():
		ch.queue_free()
	if selected_recruit == null:
		detail_col.add_child(UI.make_label("Select a prospect to scout.", 13, UI.MUTED))
		return
	var r := selected_recruit

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	detail_col.add_child(top)
	var port := Control.new()
	port.custom_minimum_size = Vector2(76, 86)
	port.draw.connect(func() -> void: PArt.draw_portrait(port, Rect2(Vector2.ZERO, port.size), r, false))
	top.add_child(port)

	var tcol := VBoxContainer.new()
	tcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tcol.add_child(UI.make_display_label(r.full_name.to_upper(), 18, UI.TEXT))
	tcol.add_child(UI.make_label("#%d  ·  %s  ·  %s  ·  %s" % [r.jersey_number, r.position, r.year_label, r.height_formatted()], 11, UI.ACCENT, true))
	tcol.add_child(UI.make_label("%s  ·  %s" % [r.archetype, r.personality], 11, UI.MUTED))
	tcol.add_child(UI.make_label("OVR %d   |   POT %d" % [r.overall, r.potential], 13, UI.GOLD, true))
	top.add_child(tcol)

	var sw := RecruitingManager.strengths_and_weaknesses(r)
	detail_col.add_child(UI.make_label("STRENGTHS: " + ", ".join(sw.strengths), 11, UI.SUCCESS, true))
	detail_col.add_child(UI.make_label("WEAKNESSES: " + ", ".join(sw.weaknesses), 11, UI.CORAL))

	for pair in [
		["3PT Shooting", r.three_point],
		["Inside Scoring", r.inside_scoring],
		["Passing / IQ", roundi((r.passing + r.basketball_iq) * 0.5)],
		["Defense", r.defense],
		["Rebounding", r.rebounding],
		["Speed / Stamina", roundi((r.speed + r.stamina) * 0.5)],
	]:
		var prow := HBoxContainer.new()
		var lbl := UI.make_label(String(pair[0]), 11, UI.MUTED)
		lbl.custom_minimum_size = Vector2(115, 0)
		prow.add_child(lbl)
		var bar := ProgressBar.new()
		bar.max_value = 99
		bar.value = int(pair[1])
		bar.show_percentage = false
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.custom_minimum_size = Vector2(0, 8)
		prow.add_child(bar)
		var val := UI.make_label(str(pair[1]), 11, UI.TEXT, true)
		val.custom_minimum_size = Vector2(28, 0)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		prow.add_child(val)
		detail_col.add_child(prow)

	var cost := RecruitingManager.recruit_cost(r)
	var note := UI.make_label("Note: Signing a new player temporarily adjusts team chemistry (-3.5) as the rotation adapts.", 10, UI.MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_col.add_child(note)

	var sign_btn := UI.make_button("SIGN RECRUIT  (%d TP)" % cost, true, 46)
	sign_btn.disabled = GameSession.training_points < cost or team.roster.size() >= RecruitingManager.MAX_ROSTER_SIZE
	sign_btn.pressed.connect(func() -> void:
		if GameSession.training_points < cost:
			return
		var res := RecruitingManager.sign_recruit(team, r)
		if bool(res.ok):
			AudioManager.play("cheer")
			GameSession.training_points -= cost
			GameSession.recruit_pool.erase(r)
			selected_recruit = GameSession.recruit_pool[0] if not GameSession.recruit_pool.is_empty() else null
			tp_lbl.text = "TP: %d" % GameSession.training_points
			(roster_cap_lbl.get_child(0) as Label).text = "ROSTER %d/%d" % [team.roster.size(), RecruitingManager.MAX_ROSTER_SIZE]
			_populate_recruits()
			_render_detail()
	)
	detail_col.add_child(sign_btn)
