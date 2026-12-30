extends Control

signal action_requested(action: String)

const UI = preload("res://scripts/ui/ui_kit.gd")
const Art = preload("res://scripts/components/court_art.gd")

var bg_canvas: Control
var menu_stack: VBoxContainer
var settings_overlay: Control
var settings_card: PanelContainer
var level_overlay: Control
var level_card: PanelContainer

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_play_intro_animation()
	AudioManager.play_menu_music()

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = UI.INK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	# Clean subtle hardwood court background (no busy floating clutter)
	bg_canvas = Control.new()
	bg_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg_canvas.draw.connect(_on_bg_draw)
	add_child(bg_canvas)

	# Top bar: season, level & record
	var top_bar := HBoxContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 36
	top_bar.offset_right = -36
	top_bar.offset_top = 24
	top_bar.offset_bottom = 62
	add_child(top_bar)

	var lvl := String(GameSession.high_school_level).to_upper()
	var league_pill := UI.make_pill("SEASON %02d  ·  %s  ·  16-TEAM CHAMPIONSHIP" % [GameSession.season_number, lvl], UI.PANEL_GLASS, UI.ACCENT, 11)
	top_bar.add_child(league_pill)
	top_bar.add_spacer(false)

	var team_info := GameSession.user_team
	var record_text := "%s  %d-%d  ·  OVR %.0f" % [team_info.abbreviation, team_info.wins, team_info.losses, team_info.starting_five_rating()]
	var record_pill := UI.make_pill(record_text, UI.PANEL_GLASS, UI.TEXT, 11)
	top_bar.add_child(record_pill)

	# Centered clean menu stack
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	menu_stack = VBoxContainer.new()
	menu_stack.alignment = BoxContainer.ALIGNMENT_CENTER
	menu_stack.custom_minimum_size = Vector2(460, 0)
	menu_stack.add_theme_constant_override("separation", 12)
	center.add_child(menu_stack)

	var logo_row := HBoxContainer.new()
	logo_row.alignment = BoxContainer.ALIGNMENT_CENTER
	logo_row.add_theme_constant_override("separation", 14)
	menu_stack.add_child(logo_row)

	logo_row.add_child(UI.make_display_label("COURT", 68, UI.TEXT))
	logo_row.add_child(UI.make_display_label("KINGZ", 68, UI.ACCENT))

	var subtitle := UI.make_label("HIGH SCHOOL BASKETBALL COACH  ·  FROSH · JV · VARSITY", 11, UI.MUTED, true)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu_stack.add_child(subtitle)

	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(180, 3)
	divider.color = UI.ACCENT
	divider.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	menu_stack.add_child(divider)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 10)
	menu_stack.add_child(gap)

	# Primary buttons
	var play_btn := UI.make_button("PLAY MATCH", true, 52)
	play_btn.add_theme_font_size_override("font_size", 17)
	play_btn.pressed.connect(func() -> void:
		AudioManager.play("click")
		action_requested.emit("Match")
	)
	menu_stack.add_child(play_btn)

	var career_row := HBoxContainer.new()
	career_row.add_theme_constant_override("separation", 10)
	menu_stack.add_child(career_row)

	var start_career_btn := UI.make_button("NEW CAREER & TRYOUTS", false, 44)
	start_career_btn.pressed.connect(func() -> void:
		AudioManager.play("click")
		_open_level_picker()
	)
	career_row.add_child(start_career_btn)

	var cont_btn := UI.make_button("CONTINUE CAREER", false, 44)
	cont_btn.disabled = not SaveManager.has_save()
	cont_btn.pressed.connect(func() -> void:
		AudioManager.play("click")
		action_requested.emit("Continue Career")
	)
	career_row.add_child(cont_btn)

	var mgmt_row := HBoxContainer.new()
	mgmt_row.add_theme_constant_override("separation", 10)
	menu_stack.add_child(mgmt_row)

	var team_btn := UI.make_button("TEAM", false, 42)
	team_btn.pressed.connect(func() -> void:
		AudioManager.play("click")
		action_requested.emit("Team Management")
	)
	mgmt_row.add_child(team_btn)

	var train_btn := UI.make_button("TRAINING", false, 42)
	train_btn.pressed.connect(func() -> void:
		AudioManager.play("click")
		action_requested.emit("Training Center")
	)
	mgmt_row.add_child(train_btn)

	var bracket_btn := UI.make_button("BRACKETS", false, 42)
	bracket_btn.pressed.connect(func() -> void:
		AudioManager.play("click")
		action_requested.emit("Brackets")
	)
	mgmt_row.add_child(bracket_btn)

	var rec_btn := UI.make_button("RECRUITING", false, 42)
	rec_btn.pressed.connect(func() -> void:
		AudioManager.play("click")
		action_requested.emit("Recruiting")
	)
	mgmt_row.add_child(rec_btn)

	var sub_row := HBoxContainer.new()
	sub_row.add_theme_constant_override("separation", 10)
	menu_stack.add_child(sub_row)

	var settings_btn := UI.make_button("SETTINGS", false, 40)
	settings_btn.pressed.connect(func() -> void:
		AudioManager.play("click")
		_open_settings()
	)
	sub_row.add_child(settings_btn)

	var exit_btn := UI.make_button("EXIT", false, 40)
	exit_btn.pressed.connect(func() -> void: get_tree().quit())
	sub_row.add_child(exit_btn)

	var hub_btn := UI.make_button("FRONT OFFICE  ·  SEASON HUB", false, 36)
	hub_btn.add_theme_font_size_override("font_size", 11)
	hub_btn.modulate.a = 0.85
	hub_btn.pressed.connect(func() -> void:
		AudioManager.play("click")
		action_requested.emit("Front Office")
	)
	menu_stack.add_child(hub_btn)

	var footer := UI.make_label("COACH EDITION  ·  GODOT 4", 11, Color(0.62, 0.62, 0.62, 0.50), false)
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	footer.offset_top = -32
	footer.offset_bottom = -12
	add_child(footer)

	_build_settings_overlay()
	_build_level_overlay()

func _build_level_overlay() -> void:
	level_overlay = Control.new()
	level_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	level_overlay.visible = false
	level_overlay.modulate.a = 0.0
	add_child(level_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.03, 0.05, 0.78)
	dim.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			_close_level_picker()
	)
	level_overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	level_overlay.add_child(center)

	level_card = UI.make_panel(UI.PANEL, UI.ACCENT, 12)
	level_card.custom_minimum_size = Vector2(540, 0)
	center.add_child(level_card)

	var body := UI.panel_body(level_card, 26)
	var header := HBoxContainer.new()
	body.add_child(header)
	var t := UI.make_display_label("CHOOSE YOUR LEVEL", 24, UI.TEXT)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(t)
	var close_x := UI.make_button("X", false, 32)
	close_x.size_flags_horizontal = Control.SIZE_SHRINK_END
	close_x.custom_minimum_size = Vector2(36, 32)
	close_x.pressed.connect(_close_level_picker)
	header.add_child(close_x)

	var sub := UI.make_label("Pick the division you will coach. After choosing, you'll host 2-day tryouts to build your roster (8–11 players).", 12, UI.MUTED)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(sub)

	var tiers: Array = [
		["Frosh", "FRESHMAN (9TH GRADE)", "Best starting level. Younger players with big room to grow.", Color("#3EC1D3")],
		["JV", "JUNIOR VARSITY", "Balanced competition with stronger athletes and sharper defense.", Color("#FFB020")],
		["Varsity", "VARSITY (HIGHEST LEVEL)", "Top high school basketball. Toughest 16-team championship field.", UI.ACCENT],
	]
	for info: Array in tiers:
		var lvl_name := String(info[0])
		var tag := String(info[1])
		var desc := String(info[2])
		var col: Color = info[3] as Color
		var card := UI.make_panel(UI.PANEL_ALT, col.darkened(0.25), 10)
		var cb := UI.panel_body(card, 14)
		cb.add_theme_constant_override("separation", 6)
		var top_r := HBoxContainer.new()
		cb.add_child(top_r)
		var l_col := VBoxContainer.new()
		l_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l_col.add_child(UI.make_display_label(lvl_name.to_upper(), 20, col))
		l_col.add_child(UI.make_label(tag, 10, UI.MUTED, true))
		top_r.add_child(l_col)
		var pick_btn := UI.make_button("HOST TRYOUTS", lvl_name == "Varsity", 38)
		pick_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
		pick_btn.custom_minimum_size = Vector2(142, 38)
		pick_btn.pressed.connect(func() -> void:
			AudioManager.play("click")
			GameSession.selected_start_level = lvl_name
			_close_level_picker()
			action_requested.emit("Start Career")
		)
		top_r.add_child(pick_btn)
		var dl := UI.make_label(desc, 12, UI.TEXT)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cb.add_child(dl)
		body.add_child(card)

func _open_level_picker() -> void:
	level_overlay.visible = true
	level_overlay.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(level_overlay, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _close_level_picker() -> void:
	var tw := create_tween()
	tw.tween_property(level_overlay, "modulate:a", 0.0, 0.14)
	tw.tween_callback(func() -> void: level_overlay.visible = false)

func _build_settings_overlay() -> void:
	settings_overlay = Control.new()
	settings_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	settings_overlay.visible = false
	settings_overlay.modulate.a = 0.0
	add_child(settings_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.03, 0.05, 0.72)
	dim.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			_close_settings()
	)
	settings_overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	settings_overlay.add_child(center)

	settings_card = UI.make_panel(UI.PANEL, UI.ACCENT, 12)
	settings_card.custom_minimum_size = Vector2(460, 0)
	center.add_child(settings_card)

	var body := UI.panel_body(settings_card, 26)
	var header := HBoxContainer.new()
	body.add_child(header)
	var title := UI.make_display_label("SETTINGS", 24, UI.TEXT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_x := UI.make_button("X", false, 32)
	close_x.size_flags_horizontal = Control.SIZE_SHRINK_END
	close_x.custom_minimum_size = Vector2(36, 32)
	close_x.pressed.connect(_close_settings)
	header.add_child(close_x)

	var line := ColorRect.new()
	line.custom_minimum_size = Vector2(0, 1)
	line.color = UI.BORDER
	body.add_child(line)

	body.add_child(_slider_row("SFX VOLUME", "sfx_volume"))
	body.add_child(_slider_row("MUSIC VOLUME", "music_volume"))

	var mus_row := HBoxContainer.new()
	mus_row.add_theme_constant_override("separation", 12)
	body.add_child(mus_row)
	var mus_lbl := UI.make_label("MUSIC STYLE", 13, UI.MUTED, true)
	mus_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mus_row.add_child(mus_lbl)
	var mus_opt := OptionButton.new()
	mus_opt.custom_minimum_size = Vector2(160, 36)
	var tracks: Array[String] = ["Arena Hype", "Chill Lo-Fi", "Championship Rock"]
	for i in range(tracks.size()):
		mus_opt.add_item(tracks[i])
		if String(GameSession.settings.get("music_track", "Arena Hype")) == tracks[i]:
			mus_opt.selected = i
	mus_opt.item_selected.connect(func(idx: int) -> void:
		GameSession.update_setting("music_track", tracks[idx])
	)
	mus_row.add_child(mus_opt)

	# High school level / difficulty selector: Frosh, JV, Varsity
	var diff_row := HBoxContainer.new()
	diff_row.add_theme_constant_override("separation", 12)
	body.add_child(diff_row)
	var diff_lbl := UI.make_label("SCHOOL LEVEL", 13, UI.MUTED, true)
	diff_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	diff_row.add_child(diff_lbl)
	var diff_opt := OptionButton.new()
	diff_opt.custom_minimum_size = Vector2(160, 36)
	var diffs: Array[String] = ["Frosh", "JV", "Varsity"]
	for i in range(diffs.size()):
		diff_opt.add_item(diffs[i])
		if String(GameSession.settings.get("difficulty", "Varsity")) == diffs[i]:
			diff_opt.selected = i
	diff_opt.item_selected.connect(func(idx: int) -> void:
		GameSession.update_setting("difficulty", diffs[idx])
	)
	diff_row.add_child(diff_opt)

	var q_row := HBoxContainer.new()
	q_row.add_theme_constant_override("separation", 12)
	body.add_child(q_row)
	var q_lbl := UI.make_label("QUARTER CLOCK", 13, UI.MUTED, true)
	q_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	q_row.add_child(q_lbl)
	var q_opt := OptionButton.new()
	q_opt.custom_minimum_size = Vector2(160, 36)
	var q_vals: Array[int] = [45, 60, 90, 120]
	for i in range(q_vals.size()):
		q_opt.add_item("%d sec" % q_vals[i])
		if int(GameSession.settings.quarter_seconds) == q_vals[i]:
			q_opt.selected = i
	q_opt.item_selected.connect(func(idx: int) -> void:
		GameSession.update_setting("quarter_seconds", q_vals[idx])
	)
	q_row.add_child(q_opt)

	var fs_row := HBoxContainer.new()
	body.add_child(fs_row)
	var fs_lbl := UI.make_label("FULLSCREEN MODE", 13, UI.MUTED, true)
	fs_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fs_row.add_child(fs_lbl)
	var fs_check := CheckButton.new()
	fs_check.button_pressed = bool(GameSession.settings.fullscreen)
	fs_check.toggled.connect(func(pressed: bool) -> void:
		GameSession.update_setting("fullscreen", pressed)
	)
	fs_row.add_child(fs_check)

	var done_btn := UI.make_button("SAVE & CLOSE", true, 42)
	done_btn.pressed.connect(_close_settings)
	body.add_child(done_btn)

func _slider_row(label_text: String, key: String) -> VBoxContainer:
	var wrap := VBoxContainer.new()
	wrap.add_theme_constant_override("separation", 4)
	var row := HBoxContainer.new()
	wrap.add_child(row)
	var lbl := UI.make_label(label_text, 12, UI.MUTED, true)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)
	var val_lbl := UI.make_label("%d%%" % roundi(float(GameSession.settings[key]) * 100.0), 12, UI.ACCENT, true)
	row.add_child(val_lbl)

	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = float(GameSession.settings[key])
	slider.value_changed.connect(func(v: float) -> void:
		GameSession.update_setting(key, v)
		val_lbl.text = "%d%%" % roundi(v * 100.0)
	)
	wrap.add_child(slider)
	return wrap

func _open_settings() -> void:
	settings_overlay.visible = true
	settings_overlay.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(settings_overlay, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _close_settings() -> void:
	var tw := create_tween()
	tw.tween_property(settings_overlay, "modulate:a", 0.0, 0.14)
	tw.tween_callback(func() -> void: settings_overlay.visible = false)

func _play_intro_animation() -> void:
	menu_stack.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(menu_stack, "modulate:a", 1.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _on_bg_draw() -> void:
	var vs := bg_canvas.size
	var cx := vs.x * 0.5
	var cy := vs.y * 0.5
	var court_w := vs.x * 0.88
	var court_h := vs.y * 0.76
	var court_rect := Rect2(cx - court_w * 0.5, cy - court_h * 0.46, court_w, court_h)
	Art.draw_court_outline(
		bg_canvas,
		court_rect,
		Color(1.0, 1.0, 1.0, 0.075),
		Color(1.0, 0.42, 0.0, 0.14),
		1.0,
		1.8,
		true,
		Color("#14171E")
	)
	bg_canvas.draw_rect(Rect2(0, 0, vs.x, 72), Color(0.05, 0.05, 0.07, 0.42))
	bg_canvas.draw_rect(Rect2(0, vs.y - 54, vs.x, 54), Color(0.05, 0.05, 0.07, 0.45))
