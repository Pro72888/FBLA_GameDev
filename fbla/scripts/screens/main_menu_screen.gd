extends Control

signal action_requested(action: String)

const UI = preload("res://scripts/ui/ui_kit.gd")
const Art = preload("res://scripts/components/court_art.gd")

var bg_canvas: Control
var menu_stack: VBoxContainer
var settings_overlay: Control
var settings_card: PanelContainer
var anim_time := 0.0
var floaters: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.randomize()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_seed_floaters()
	_build_ui()
	_play_intro_animation()
	AudioManager.play_menu_music()

func _seed_floaters() -> void:
	floaters.clear()
	for i in range(18):
		floaters.append({
			"x": rng.randf(),
			"y": rng.randf(),
			"vx": rng.randf_range(-0.012, 0.012),
			"vy": rng.randf_range(-0.022, -0.006),
			"size": rng.randf_range(10.0, 28.0),
			"rot": rng.randf_range(0.0, TAU),
			"vrot": rng.randf_range(-0.45, 0.45),
			"kind": i % 3, # 0 = basketball outline, 1 = ember dot, 2 = diamond/chevron spark
			"alpha": rng.randf_range(0.08, 0.28),
		})

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = UI.INK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	# Animated court, moving spotlights & floating basketball elements
	bg_canvas = Control.new()
	bg_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg_canvas.draw.connect(_on_bg_draw)
	add_child(bg_canvas)

	# Subtle top status strip (season & school badge)
	var top_bar := HBoxContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 36
	top_bar.offset_right = -36
	top_bar.offset_top = 24
	top_bar.offset_bottom = 62
	add_child(top_bar)

	var league_pill := UI.make_pill("SEASON 01  ·  HIGH SCHOOL CHAMPIONSHIP", UI.PANEL_GLASS, UI.ACCENT, 11)
	top_bar.add_child(league_pill)
	top_bar.add_spacer(false)

	var team_info := GameSession.user_team
	var record_text := "%s  %d-%d  ·  OVR %.0f" % [team_info.abbreviation, team_info.wins, team_info.losses, team_info.starting_five_rating()]
	var record_pill := UI.make_pill(record_text, UI.PANEL_GLASS, UI.TEXT, 11)
	top_bar.add_child(record_pill)

	# Main layout: bold centered-left sports hero menu
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	menu_stack = VBoxContainer.new()
	menu_stack.alignment = BoxContainer.ALIGNMENT_CENTER
	menu_stack.custom_minimum_size = Vector2(460, 0)
	menu_stack.add_theme_constant_override("separation", 14)
	center.add_child(menu_stack)

	# Crown emblem above logo
	var crown := Control.new()
	crown.custom_minimum_size = Vector2(180, 56)
	crown.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	crown.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crown.draw.connect(func() -> void:
		var pulse := 0.88 + 0.12 * sin(anim_time * 2.6)
		Art.draw_crown_emblem(crown, crown.size * 0.5 + Vector2(0, 6), 84.0, UI.ACCENT, pulse)
	)
	menu_stack.add_child(crown)

	# Large COURT KINGZ logo
	var logo_row := HBoxContainer.new()
	logo_row.alignment = BoxContainer.ALIGNMENT_CENTER
	logo_row.add_theme_constant_override("separation", 16)
	menu_stack.add_child(logo_row)

	var l1 := UI.make_display_label("COURT", 72, UI.TEXT)
	l1.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.72))
	l1.add_theme_constant_override("shadow_offset_y", 5)
	logo_row.add_child(l1)

	var l2 := UI.make_display_label("KINGZ", 72, UI.ACCENT)
	l2.add_theme_color_override("font_shadow_color", Color(1.0, 0.42, 0.0, 0.48))
	l2.add_theme_constant_override("shadow_offset_y", 0)
	l2.add_theme_constant_override("shadow_outline_size", 12)
	logo_row.add_child(l2)

	var subtitle := UI.make_label("BUILD YOUR LEGACY  ·  COACH. TRAIN. DOMINATE.", 12, UI.MUTED, true)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu_stack.add_child(subtitle)

	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(210, 3)
	divider.color = UI.ACCENT
	divider.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	menu_stack.add_child(divider)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 14)
	menu_stack.add_child(gap)

	# Prominent PLAY / CAREER buttons
	var play_btn := UI.make_button("▶   PLAY MATCH", true, 54)
	play_btn.add_theme_font_size_override("font_size", 18)
	play_btn.pressed.connect(func() -> void:
		AudioManager.play("click")
		action_requested.emit("Match")
	)
	menu_stack.add_child(play_btn)

	var career_row := HBoxContainer.new()
	career_row.add_theme_constant_override("separation", 10)
	menu_stack.add_child(career_row)

	var start_career_btn := UI.make_button("START CAREER", false, 44)
	start_career_btn.pressed.connect(func() -> void:
		AudioManager.play("click")
		action_requested.emit("Start Career")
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

	var team_btn := UI.make_button("TEAM", false, 44)
	team_btn.pressed.connect(func() -> void:
		AudioManager.play("click")
		action_requested.emit("Team Management")
	)
	mgmt_row.add_child(team_btn)

	var train_btn := UI.make_button("TRAINING", false, 44)
	train_btn.pressed.connect(func() -> void:
		AudioManager.play("click")
		action_requested.emit("Training Center")
	)
	mgmt_row.add_child(train_btn)

	var rec_btn := UI.make_button("RECRUITING", false, 44)
	rec_btn.pressed.connect(func() -> void:
		AudioManager.play("click")
		action_requested.emit("Recruiting")
	)
	mgmt_row.add_child(rec_btn)

	# Settings & Exit row
	var sub_row := HBoxContainer.new()
	sub_row.add_theme_constant_override("separation", 12)
	menu_stack.add_child(sub_row)

	var settings_btn := UI.make_button("SETTINGS", false, 42)
	settings_btn.pressed.connect(func() -> void:
		AudioManager.play("click")
		_open_settings()
	)
	sub_row.add_child(settings_btn)

	var exit_btn := UI.make_button("EXIT", false, 42)
	exit_btn.pressed.connect(func() -> void: get_tree().quit())
	sub_row.add_child(exit_btn)

	# Subtle quick-access button for season dashboard / box scores
	var hub_btn := UI.make_button("FRONT OFFICE  ·  STATS & SEASON HUB", false, 38)
	hub_btn.add_theme_font_size_override("font_size", 12)
	hub_btn.modulate.a = 0.85
	hub_btn.pressed.connect(func() -> void: action_requested.emit("Front Office"))
	menu_stack.add_child(hub_btn)

	# Bottom subtle branding line
	var footer := UI.make_label("COACH EDITION  ·  GODOT 4", 11, Color(0.62, 0.62, 0.62, 0.55), true)
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	footer.offset_top = -34
	footer.offset_bottom = -12
	add_child(footer)

	_build_settings_overlay()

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

	settings_card = UI.make_glass_panel(UI.ACCENT, 14, true)
	settings_card.custom_minimum_size = Vector2(460, 0)
	center.add_child(settings_card)

	var body := UI.panel_body(settings_card, 26)
	var header := HBoxContainer.new()
	body.add_child(header)
	var title := UI.make_display_label("SETTINGS", 26, UI.TEXT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_x := UI.make_button("✕", false, 34)
	close_x.size_flags_horizontal = Control.SIZE_SHRINK_END
	close_x.custom_minimum_size = Vector2(40, 34)
	close_x.pressed.connect(_close_settings)
	header.add_child(close_x)

	var line := ColorRect.new()
	line.custom_minimum_size = Vector2(0, 2)
	line.color = UI.BORDER
	body.add_child(line)

	body.add_child(_slider_row("MASTER / SFX VOLUME", "sfx_volume"))
	body.add_child(_slider_row("ARENA MUSIC VOLUME", "music_volume"))

	# Music Style selector
	var mus_row := HBoxContainer.new()
	mus_row.add_theme_constant_override("separation", 12)
	body.add_child(mus_row)
	var mus_lbl := UI.make_label("MUSIC STYLE", 13, UI.MUTED, true)
	mus_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mus_row.add_child(mus_lbl)
	var mus_opt := OptionButton.new()
	mus_opt.custom_minimum_size = Vector2(160, 36)
	var tracks := ["Arena Hype", "Chill Lo-Fi", "Championship Rock"]
	for i in range(tracks.size()):
		mus_opt.add_item(tracks[i])
		if String(GameSession.settings.get("music_track", "Arena Hype")) == tracks[i]:
			mus_opt.selected = i
	mus_opt.item_selected.connect(func(idx: int) -> void:
		GameSession.update_setting("music_track", tracks[idx])
	)
	mus_row.add_child(mus_opt)

	# Difficulty selector
	var diff_row := HBoxContainer.new()
	diff_row.add_theme_constant_override("separation", 12)
	body.add_child(diff_row)
	var diff_lbl := UI.make_label("DIFFICULTY", 13, UI.MUTED, true)
	diff_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	diff_row.add_child(diff_lbl)
	var diff_opt := OptionButton.new()
	diff_opt.custom_minimum_size = Vector2(160, 36)
	var diffs := ["JV", "Varsity", "All-State"]
	for i in range(diffs.size()):
		diff_opt.add_item(diffs[i])
		if String(GameSession.settings.difficulty) == diffs[i]:
			diff_opt.selected = i
	diff_opt.item_selected.connect(func(idx: int) -> void:
		GameSession.update_setting("difficulty", diffs[idx])
	)
	diff_row.add_child(diff_opt)

	# Quarter length selector
	var q_row := HBoxContainer.new()
	q_row.add_theme_constant_override("separation", 12)
	body.add_child(q_row)
	var q_lbl := UI.make_label("QUARTER CLOCK", 13, UI.MUTED, true)
	q_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	q_row.add_child(q_lbl)
	var q_opt := OptionButton.new()
	q_opt.custom_minimum_size = Vector2(160, 36)
	var q_vals := [45, 60, 90, 120]
	for i in range(q_vals.size()):
		q_opt.add_item("%d sec" % q_vals[i])
		if int(GameSession.settings.quarter_seconds) == q_vals[i]:
			q_opt.selected = i
	q_opt.item_selected.connect(func(idx: int) -> void:
		GameSession.update_setting("quarter_seconds", q_vals[idx])
	)
	q_row.add_child(q_opt)

	# Fullscreen toggle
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
	settings_card.pivot_offset = settings_card.size * 0.5
	settings_card.scale = Vector2.ONE * 0.92
	var tw := create_tween().set_parallel(true)
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(settings_overlay, "modulate:a", 1.0, 0.20)
	tw.tween_property(settings_card, "scale", Vector2.ONE, 0.24)

func _close_settings() -> void:
	var tw := create_tween().set_parallel(true)
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(settings_overlay, "modulate:a", 0.0, 0.16)
	tw.tween_property(settings_card, "scale", Vector2.ONE * 0.94, 0.16)
	tw.chain().tween_callback(func() -> void: settings_overlay.visible = false)

func _play_intro_animation() -> void:
	var delay := 0.04
	for child in menu_stack.get_children():
		if child is Control:
			child.modulate.a = 0.0
			var tw := create_tween()
			tw.tween_interval(delay)
			tw.tween_property(child, "modulate:a", 1.0, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			delay += 0.055

func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	anim_time += dt
	for f in floaters:
		f.x = float(f.x) + float(f.vx) * dt
		f.y = float(f.y) + float(f.vy) * dt
		f.rot = float(f.rot) + float(f.vrot) * dt
		if float(f.y) < -0.06:
			f.y = 1.06
			f.x = rng.randf()
		if float(f.x) < -0.06:
			f.x = 1.06
		elif float(f.x) > 1.06:
			f.x = -0.06
	bg_canvas.queue_redraw()
	# Trigger crown pulse redraw
	if menu_stack.get_child_count() > 0:
		menu_stack.get_child(0).queue_redraw()

func _on_bg_draw() -> void:
	var vs := bg_canvas.size
	var cx := vs.x * 0.5
	var cy := vs.y * 0.5

	# Subtle animated basketball court in background
	var court_w := vs.x * 0.90
	var court_h := vs.y * 0.78
	var court_rect := Rect2(cx - court_w * 0.5, cy - court_h * 0.46, court_w, court_h)
	var line_pulse := 0.09 + 0.03 * sin(anim_time * 1.4)
	var accent_pulse := 0.16 + 0.07 * sin(anim_time * 1.8)
	Art.draw_court_outline(
		bg_canvas,
		court_rect,
		Color(1.0, 1.0, 1.0, line_pulse),
		Color(1.0, 0.42, 0.0, accent_pulse),
		1.0,
		2.0,
		true,
		Color("#14161C")
	)

	# Sweeping arena spotlights
	var sweep1_x := cx + sin(anim_time * 0.42) * vs.x * 0.34
	var sweep2_x := cx + cos(anim_time * 0.33 + 1.1) * vs.x * 0.38
	_draw_spotlight(Vector2(vs.x * 0.18, -30.0), Vector2(sweep1_x, vs.y + 40.0), 170.0, Color(1.0, 0.48, 0.12, 0.06))
	_draw_spotlight(Vector2(vs.x * 0.82, -30.0), Vector2(sweep2_x, vs.y + 40.0), 185.0, Color(1.0, 1.0, 1.0, 0.04))

	# Warm center vignette glow
	for i in range(4):
		bg_canvas.draw_circle(Vector2(cx, cy - 20.0), 160.0 + float(i) * 115.0, Color(1.0, 0.42, 0.0, 0.032 - float(i) * 0.006))

	# Floating basketball-related visual elements
	for f in floaters:
		var pos := Vector2(float(f.x) * vs.x, float(f.y) * vs.y)
		var sz := float(f.size)
		var a := float(f.alpha)
		var kind := int(f.kind)
		if kind == 0:
			# Translucent stylized basketball wireframe
			bg_canvas.draw_set_transform(pos, float(f.rot), Vector2.ONE)
			bg_canvas.draw_arc(Vector2.ZERO, sz, 0.0, TAU, 24, Color(1.0, 0.42, 0.0, a * 0.85), 1.4, true)
			bg_canvas.draw_line(Vector2(-sz, 0), Vector2(sz, 0), Color(1.0, 0.42, 0.0, a * 0.65), 1.1, true)
			bg_canvas.draw_line(Vector2(0, -sz), Vector2(0, sz), Color(1.0, 0.42, 0.0, a * 0.65), 1.1, true)
			bg_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		elif kind == 1:
			# Warm floating arena ember
			bg_canvas.draw_circle(pos, sz * 0.34, Color(1.0, 0.50, 0.12, a * 0.35))
			bg_canvas.draw_circle(pos, sz * 0.14, Color(1.0, 0.72, 0.32, a * 1.1))
		else:
			# Minimal geometric hoop diamond / spark
			bg_canvas.draw_set_transform(pos, float(f.rot), Vector2.ONE)
			var pts := PackedVector2Array([
				Vector2(0, -sz * 0.4),
				Vector2(sz * 0.4, 0),
				Vector2(0, sz * 0.4),
				Vector2(-sz * 0.4, 0),
			])
			bg_canvas.draw_colored_polygon(pts, Color(1.0, 1.0, 1.0, a * 0.35))
			bg_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Dark top & bottom framing gradient bands for crisp readability
	bg_canvas.draw_rect(Rect2(0, 0, vs.x, 76), Color(0.04, 0.04, 0.06, 0.45))
	bg_canvas.draw_rect(Rect2(0, vs.y - 68, vs.x, 68), Color(0.04, 0.04, 0.06, 0.50))

func _draw_spotlight(origin: Vector2, target: Vector2, spread: float, col: Color) -> void:
	var pts := PackedVector2Array([
		origin + Vector2(-18.0, 0.0),
		origin + Vector2(18.0, 0.0),
		target + Vector2(spread, 0.0),
		target + Vector2(-spread, 0.0),
	])
	bg_canvas.draw_colored_polygon(pts, col)
