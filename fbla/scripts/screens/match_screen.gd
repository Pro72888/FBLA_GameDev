extends Control

signal navigate_requested(screen_name: String)

const UI = preload("res://scripts/ui/ui_kit.gd")
const Art = preload("res://scripts/components/court_art.gd")

enum Phase { PLAYING, PASSING, SHOOTING, SCORE_FREEZE, GAME_OVER }
const OFF_STRATEGIES := ["5-OUT", "PICK & ROLL", "POST UP", "FAST BREAK"]
const DEF_SCHEMES := ["MAN-TO-MAN", "2-3 ZONE"]

var home_team: Team
var away_team: Team

# Match clock & score
var quarter := 1
var quarter_duration := 60.0
var clock_seconds := 60.0
var shot_clock := 24.0
var home_score := 0
var away_score := 0
var possession_home := true # home attacks RIGHT hoop, away attacks LEFT hoop
var sim_speed := 1.0
var paused := false

# Tactical state
var off_strategy := "5-OUT"
var def_scheme := "2-3 ZONE"
var coach_command := ""
var coach_cmd_timer := 0.0

# Normalized court coordinates [0..1, 0..1]
var home_agents: Array[Dictionary] = []
var away_agents: Array[Dictionary] = []
var box_home: Dictionary = {} # player_id -> stats dict
var box_away: Dictionary = {}

# Ball state
var phase: int = Phase.PLAYING
var ball_pos := Vector2(0.5, 0.5)
var ball_height := 0.0 # 0..1 visual arc height
var ball_holder_home := true
var ball_holder_idx := 0
var ball_rot := 0.0
var decision_timer := 1.2
var phase_timer := 0.0

# Flight state (passes & shots)
var flight_start := Vector2.ZERO
var flight_target := Vector2.ZERO
var flight_t := 0.0
var flight_duration := 0.35
var pass_to_idx := 0
var shot_will_score := false
var shot_points := 2
var shot_shooter_id := ""
var shot_assister_id := ""
var last_passer_id := ""
var last_pass_timer := 0.0

# FX
var fx_particles: Array[Dictionary] = []
var floating_texts: Array[Dictionary] = [] # {pos, text, color, life, max_life}
var hoop_flash_left := 0.0
var hoop_flash_right := 0.0
var score_flash_home := 0.0
var score_flash_away := 0.0
var anim_time := 0.0
var rng := RandomNumberGenerator.new()

# UI refs
var court_canvas: Control
var home_score_lbl: Label
var away_score_lbl: Label
var home_score_panel: PanelContainer
var away_score_panel: PanelContainer
var clock_lbl: Label
var shot_clock_lbl: Label
var quarter_lbl: Label
var ticker_lbl: Label
var poss_home_dot: ColorRect
var poss_away_dot: ColorRect
var pause_btn: Button
var speed_btn: Button
var strat_buttons: Dictionary = {}
var def_buttons: Dictionary = {}
var final_overlay: Control
var final_body: VBoxContainer

func _ready() -> void:
	rng.randomize()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	home_team = GameSession.user_team
	away_team = GameSession.get_selected_opponent()
	quarter_duration = float(GameSession.settings.get("quarter_seconds", 60))
	clock_seconds = quarter_duration
	_init_agents()
	_build_ui()
	_set_ticker("TIP-OFF! %s vs %s — Call plays & coach your squad!" % [home_team.abbreviation, away_team.abbreviation])

func _init_agents() -> void:
	home_agents.clear()
	away_agents.clear()
	box_home.clear()
	box_away.clear()

	var h_starters := home_team.starters()
	var a_starters := away_team.starters()
	var h_starts := [Vector2(0.38, 0.50), Vector2(0.30, 0.20), Vector2(0.30, 0.80), Vector2(0.20, 0.34), Vector2(0.18, 0.66)]
	var a_starts := [Vector2(0.62, 0.50), Vector2(0.70, 0.20), Vector2(0.70, 0.80), Vector2(0.80, 0.34), Vector2(0.82, 0.66)]

	for i in range(h_starters.size()):
		var p: Player = h_starters[i]
		home_agents.append({
			"player": p,
			"pos": h_starts[i],
			"vel": Vector2.ZERO,
			"target": h_starts[i],
			"facing": 0.0,
			"stride": rng.randf() * TAU,
		})
		box_home[p.id] = _empty_box(p)

	for i in range(a_starters.size()):
		var p: Player = a_starters[i]
		away_agents.append({
			"player": p,
			"pos": a_starts[i],
			"vel": Vector2.ZERO,
			"target": a_starts[i],
			"facing": PI,
			"stride": rng.randf() * TAU,
		})
		box_away[p.id] = _empty_box(p)

	possession_home = true
	ball_holder_home = true
	ball_holder_idx = 0
	ball_pos = home_agents[0].pos
	phase = Phase.PLAYING
	decision_timer = 1.0
	shot_clock = 24.0

func _empty_box(p: Player) -> Dictionary:
	return {
		"player_name": p.full_name,
		"position": p.position,
		"points": 0,
		"rebounds": 0,
		"assists": 0,
		"steals": 0,
		"blocks": 0,
	}

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = UI.INK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var root_col := VBoxContainer.new()
	root_col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_col.add_theme_constant_override("separation", 10)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.add_theme_constant_override("margin_left", 20)
	m.add_theme_constant_override("margin_right", 20)
	m.add_theme_constant_override("margin_top", 12)
	m.add_theme_constant_override("margin_bottom", 12)
	add_child(m)
	m.add_child(root_col)

	# 1. Broadcast Scoreboard Header
	var sb_panel := UI.make_glass_panel(UI.BORDER, 12)
	root_col.add_child(sb_panel)
	var sb_margin := MarginContainer.new()
	sb_margin.add_theme_constant_override("margin_left", 18)
	sb_margin.add_theme_constant_override("margin_right", 18)
	sb_margin.add_theme_constant_override("margin_top", 10)
	sb_margin.add_theme_constant_override("margin_bottom", 10)
	sb_panel.add_child(sb_margin)

	var sb_row := HBoxContainer.new()
	sb_row.alignment = BoxContainer.ALIGNMENT_CENTER
	sb_row.add_theme_constant_override("separation", 16)
	sb_margin.add_child(sb_row)

	var exit_btn := UI.make_button("← MENU", false, 36)
	exit_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	exit_btn.custom_minimum_size = Vector2(92, 36)
	exit_btn.pressed.connect(func() -> void: navigate_requested.emit("Main Menu"))
	sb_row.add_child(exit_btn)

	sb_row.add_spacer(false)

	# Home score box
	home_score_panel = UI.make_panel(UI.ACCENT_DARK, UI.ACCENT, 8)
	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 10)
	var hp_m := MarginContainer.new()
	hp_m.add_theme_constant_override("margin_left", 14)
	hp_m.add_theme_constant_override("margin_right", 14)
	hp_m.add_theme_constant_override("margin_top", 4)
	hp_m.add_theme_constant_override("margin_bottom", 4)
	home_score_panel.add_child(hp_m)
	hp_m.add_child(hp_row)
	poss_home_dot = ColorRect.new()
	poss_home_dot.custom_minimum_size = Vector2(8, 8)
	poss_home_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	poss_home_dot.color = UI.ACCENT
	hp_row.add_child(poss_home_dot)
	hp_row.add_child(UI.make_label(home_team.name.to_upper(), 13, UI.TEXT, true))
	home_score_lbl = UI.make_display_label("0", 30, UI.ACCENT)
	hp_row.add_child(home_score_lbl)
	sb_row.add_child(home_score_panel)

	# Clock center module
	var clock_box := UI.make_panel(Color("#12141A"), UI.BORDER, 8)
	clock_box.custom_minimum_size = Vector2(150, 0)
	var cb_m := MarginContainer.new()
	cb_m.add_theme_constant_override("margin_left", 14)
	cb_m.add_theme_constant_override("margin_right", 14)
	cb_m.add_theme_constant_override("margin_top", 4)
	cb_m.add_theme_constant_override("margin_bottom", 4)
	clock_box.add_child(cb_m)
	var cb_col := VBoxContainer.new()
	cb_col.alignment = BoxContainer.ALIGNMENT_CENTER
	cb_col.add_theme_constant_override("separation", 0)
	cb_m.add_child(cb_col)
	var q_row := HBoxContainer.new()
	q_row.alignment = BoxContainer.ALIGNMENT_CENTER
	q_row.add_theme_constant_override("separation", 10)
	cb_col.add_child(q_row)
	quarter_lbl = UI.make_label("Q1", 11, UI.ACCENT, true)
	q_row.add_child(quarter_lbl)
	shot_clock_lbl = UI.make_label(":24", 11, UI.MUTED, true)
	q_row.add_child(shot_clock_lbl)
	clock_lbl = UI.make_display_label(_fmt_clock(clock_seconds), 22, UI.TEXT)
	clock_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cb_col.add_child(clock_lbl)
	sb_row.add_child(clock_box)

	# Away score box
	away_score_panel = UI.make_panel(Color("#172536"), Color("#2D9CDB"), 8)
	var ap_row := HBoxContainer.new()
	ap_row.add_theme_constant_override("separation", 10)
	var ap_m := MarginContainer.new()
	ap_m.add_theme_constant_override("margin_left", 14)
	ap_m.add_theme_constant_override("margin_right", 14)
	ap_m.add_theme_constant_override("margin_top", 4)
	ap_m.add_theme_constant_override("margin_bottom", 4)
	away_score_panel.add_child(ap_m)
	ap_m.add_child(ap_row)
	away_score_lbl = UI.make_display_label("0", 30, Color("#5CC0FF"))
	ap_row.add_child(away_score_lbl)
	ap_row.add_child(UI.make_label(away_team.name.to_upper(), 13, UI.TEXT, true))
	poss_away_dot = ColorRect.new()
	poss_away_dot.custom_minimum_size = Vector2(8, 8)
	poss_away_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	poss_away_dot.color = Color("#5CC0FF")
	ap_row.add_child(poss_away_dot)
	sb_row.add_child(away_score_panel)

	sb_row.add_spacer(false)

	# Controls
	speed_btn = UI.make_button("1x", false, 36)
	speed_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	speed_btn.custom_minimum_size = Vector2(56, 36)
	speed_btn.pressed.connect(func() -> void:
		sim_speed = 2.0 if sim_speed < 1.5 else 1.0
		speed_btn.text = "%dx" % int(sim_speed)
	)
	sb_row.add_child(speed_btn)

	pause_btn = UI.make_button("PAUSE", false, 36)
	pause_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	pause_btn.custom_minimum_size = Vector2(82, 36)
	pause_btn.pressed.connect(func() -> void:
		paused = not paused
		pause_btn.text = "RESUME" if paused else "PAUSE"
	)
	sb_row.add_child(pause_btn)

	# Ticker strip
	var ticker_panel := UI.make_panel(Color("#15171D"), UI.BORDER, 6)
	var tm := MarginContainer.new()
	tm.add_theme_constant_override("margin_left", 14)
	tm.add_theme_constant_override("margin_right", 14)
	tm.add_theme_constant_override("margin_top", 5)
	tm.add_theme_constant_override("margin_bottom", 5)
	ticker_panel.add_child(tm)
	ticker_lbl = UI.make_label("", 12, UI.TEXT, true)
	ticker_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tm.add_child(ticker_lbl)
	root_col.add_child(ticker_panel)

	# 2. Top-down 2D Court Canvas
	var court_frame := UI.make_panel(Color("#12141A"), UI.BORDER, 12)
	court_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_col.add_child(court_frame)

	court_canvas = Control.new()
	court_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	court_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	court_canvas.draw.connect(_on_court_draw)
	court_frame.add_child(court_canvas)

	# 3. Coach Playbook & Live Directives Bar
	var coach_panel := UI.make_glass_panel(UI.BORDER, 10)
	root_col.add_child(coach_panel)
	var cm := MarginContainer.new()
	cm.add_theme_constant_override("margin_left", 14)
	cm.add_theme_constant_override("margin_right", 14)
	cm.add_theme_constant_override("margin_top", 8)
	cm.add_theme_constant_override("margin_bottom", 8)
	coach_panel.add_child(cm)

	var coach_row := HBoxContainer.new()
	coach_row.add_theme_constant_override("separation", 10)
	coach_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cm.add_child(coach_row)

	coach_row.add_child(UI.make_label("OFFENSE:", 10, UI.MUTED, true))
	for strat in OFF_STRATEGIES:
		var s: String = strat
		var b := UI.make_button(s, s == off_strategy, 34)
		b.add_theme_font_size_override("font_size", 11)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(func() -> void: _set_off_strategy(s))
		strat_buttons[s] = b
		coach_row.add_child(b)

	var sep1 := VSeparator.new()
	coach_row.add_child(sep1)

	coach_row.add_child(UI.make_label("DEFENSE:", 10, UI.MUTED, true))
	for ds in DEF_SCHEMES:
		var d: String = ds
		var b := UI.make_button(d, d == def_scheme, 34)
		b.add_theme_font_size_override("font_size", 11)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(func() -> void: _set_def_scheme(d))
		def_buttons[d] = b
		coach_row.add_child(b)

	var sep2 := VSeparator.new()
	coach_row.add_child(sep2)

	coach_row.add_child(UI.make_label("CALL PLAY:", 10, UI.ACCENT, true))
	for cmd in [["PASS!", "pass"], ["CUT!", "drive"], ["SHOOT!", "shoot"]]:
		var key := String(cmd[1])
		var b := UI.make_button(String(cmd[0]), key == "shoot", 34)
		b.add_theme_font_size_override("font_size", 11)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(func() -> void: _issue_coach_command(key))
		coach_row.add_child(b)

	_build_final_overlay()

func _build_final_overlay() -> void:
	final_overlay = Control.new()
	final_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	final_overlay.visible = false
	final_overlay.modulate.a = 0.0
	add_child(final_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.03, 0.05, 0.78)
	final_overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	final_overlay.add_child(center)

	var card := UI.make_glass_panel(UI.ACCENT, 14, true)
	card.custom_minimum_size = Vector2(520, 0)
	center.add_child(card)
	final_body = UI.panel_body(card, 28)

func _set_off_strategy(s: String) -> void:
	off_strategy = s
	for key in strat_buttons:
		_style_toggle_btn(strat_buttons[key], key == off_strategy)
	_set_ticker("COACH SET: %s OFFENSE" % s)

func _set_def_scheme(d: String) -> void:
	def_scheme = d
	for key in def_buttons:
		_style_toggle_btn(def_buttons[key], key == def_scheme)
	_set_ticker("COACH SET: %s DEFENSE" % d)

func _style_toggle_btn(btn: Button, active: bool) -> void:
	var bg := UI.ACCENT if active else UI.PANEL_ALT
	var border := UI.ACCENT_BRIGHT if active else UI.BORDER
	btn.add_theme_stylebox_override("normal", UI._button_style(bg, border, 1, active))
	btn.add_theme_stylebox_override("hover", UI._button_style(bg.lightened(0.1), UI.ACCENT, 2, true))

func _issue_coach_command(cmd: String) -> void:
	if phase != Phase.PLAYING or not ball_holder_home or paused:
		return
	coach_command = cmd
	coach_cmd_timer = 1.6
	var holder: Player = home_agents[ball_holder_idx].player
	match cmd:
		"pass":
			_set_ticker("COACH: \"SWING IT!\" — #%d %s looks for an open teammate." % [holder.jersey_number, holder.last_name()])
			_start_pass(true)
		"drive":
			_set_ticker("COACH: \"ATTACK THE PAINT!\" — #%d %s drives hard!" % [holder.jersey_number, holder.last_name()])
			floating_texts.append({
				"pos": home_agents[ball_holder_idx].pos + Vector2(0, -0.05),
				"text": "DRIVE!",
				"color": UI.ACCENT_BRIGHT,
				"life": 0.0,
				"max_life": 0.85,
			})
			decision_timer = 0.7
		"shoot":
			_set_ticker("COACH: \"FIRE IT!\" — #%d %s pulls up!" % [holder.jersey_number, holder.last_name()])
			_start_shot(true)

func _set_ticker(msg: String) -> void:
	ticker_lbl.text = msg

func _process(delta: float) -> void:
	var raw_dt := minf(delta, 0.05)
	anim_time += raw_dt

	# Decay visual flashes even if paused
	hoop_flash_left = maxf(0.0, hoop_flash_left - raw_dt * 1.8)
	hoop_flash_right = maxf(0.0, hoop_flash_right - raw_dt * 1.8)
	score_flash_home = maxf(0.0, score_flash_home - raw_dt * 2.2)
	score_flash_away = maxf(0.0, score_flash_away - raw_dt * 2.2)
	poss_home_dot.visible = possession_home and phase != Phase.GAME_OVER
	poss_away_dot.visible = not possession_home and phase != Phase.GAME_OVER

	if paused or phase == Phase.GAME_OVER:
		court_canvas.queue_redraw()
		return

	var dt := raw_dt * sim_speed
	coach_cmd_timer = maxf(0.0, coach_cmd_timer - dt)
	if coach_cmd_timer <= 0.0:
		coach_command = ""
	last_pass_timer = maxf(0.0, last_pass_timer - dt)

	# Game & shot clock
	if phase != Phase.SCORE_FREEZE:
		clock_seconds = maxf(0.0, clock_seconds - dt)
		shot_clock = maxf(0.0, shot_clock - dt)
		if shot_clock <= 0.0 and phase == Phase.PLAYING:
			_set_ticker("SHOT CLOCK VIOLATION — Turnover!")
			_turnover()
		if clock_seconds <= 0.0:
			_advance_quarter()

	clock_lbl.text = _fmt_clock(clock_seconds)
	shot_clock_lbl.text = ":%02d" % maxi(0, ceili(shot_clock))

	_update_targets()
	_move_agents(dt)
	_update_ball_and_phase(dt)
	_update_fx(raw_dt)
	court_canvas.queue_redraw()

func _advance_quarter() -> void:
	if quarter < 4:
		quarter += 1
		quarter_lbl.text = "Q%d" % quarter
		clock_seconds = quarter_duration
		shot_clock = 24.0
		_set_ticker("START OF QUARTER %d!" % quarter)
		_switch_possession(quarter % 2 == 0)
	elif home_score == away_score:
		quarter += 1
		quarter_lbl.text = "OT%d" % (quarter - 4)
		clock_seconds = 30.0
		shot_clock = 24.0
		_set_ticker("OVERTIME! Next buckets decide the championship!")
	else:
		_finish_game()

func _finish_game() -> void:
	phase = Phase.GAME_OVER
	var h_box: Array[Dictionary] = []
	var a_box: Array[Dictionary] = []
	for p in home_team.starters():
		h_box.append(box_home[p.id])
	for p in away_team.starters():
		a_box.append(box_away[p.id])
	var result := {
		"home_team_id": home_team.id,
		"home_team_name": home_team.name,
		"home_score": home_score,
		"away_team_id": away_team.id,
		"away_team_name": away_team.name,
		"away_score": away_score,
		"home_box_score": h_box,
		"away_box_score": a_box,
	}
	GameSession.record_game_result(result)
	_show_final_overlay(home_score > away_score)

func _show_final_overlay(won: bool) -> void:
	for c in final_body.get_children():
		c.queue_free()

	var badge := UI.make_pill("FINAL BUZZER  ·  VICTORY!" if won else "FINAL BUZZER  ·  TOUGH LOSS", UI.ACCENT_DARK if won else Color("#2A181B"), UI.ACCENT if won else UI.CORAL, 11)
	badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	final_body.add_child(badge)

	var score_row := HBoxContainer.new()
	score_row.alignment = BoxContainer.ALIGNMENT_CENTER
	score_row.add_theme_constant_override("separation", 24)
	final_body.add_child(score_row)

	var hc := VBoxContainer.new()
	hc.alignment = BoxContainer.ALIGNMENT_CENTER
	hc.add_child(UI.make_label(home_team.abbreviation, 13, UI.MUTED, true))
	hc.add_child(UI.make_display_label(str(home_score), 52, UI.ACCENT))
	score_row.add_child(hc)

	score_row.add_child(UI.make_display_label("–", 34, UI.MUTED))

	var ac := VBoxContainer.new()
	ac.alignment = BoxContainer.ALIGNMENT_CENTER
	ac.add_child(UI.make_label(away_team.abbreviation, 13, UI.MUTED, true))
	ac.add_child(UI.make_display_label(str(away_score), 52, Color("#5CC0FF")))
	score_row.add_child(ac)

	# Top scorer highlight
	var top_name := ""
	var top_pts := -1
	for id in box_home:
		var line: Dictionary = box_home[id]
		if int(line.points) > top_pts:
			top_pts = int(line.points)
			top_name = String(line.player_name)
	var mvp_lbl := UI.make_label("PLAYER OF THE GAME: %s (%d PTS)" % [top_name.to_upper(), top_pts], 12, UI.GOLD, true)
	mvp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	final_body.add_child(mvp_lbl)

	var tp_note := UI.make_label("+%d COACH TRAINING POINTS EARNED" % (4 if won else 2), 11, UI.SUCCESS, true)
	tp_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	final_body.add_child(tp_note)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	final_body.add_child(btn_row)

	var rematch_btn := UI.make_button("REMATCH", true, 44)
	rematch_btn.pressed.connect(func() -> void:
		quarter = 1
		clock_seconds = quarter_duration
		home_score = 0
		away_score = 0
		home_score_lbl.text = "0"
		away_score_lbl.text = "0"
		quarter_lbl.text = "Q1"
		final_overlay.visible = false
		_init_agents()
	)
	btn_row.add_child(rematch_btn)

	var box_btn := UI.make_button("BOX SCORE", false, 44)
	box_btn.pressed.connect(func() -> void: navigate_requested.emit("Box Score"))
	btn_row.add_child(box_btn)

	var menu_btn := UI.make_button("MAIN MENU", false, 44)
	menu_btn.pressed.connect(func() -> void: navigate_requested.emit("Main Menu"))
	btn_row.add_child(menu_btn)

	final_overlay.visible = true
	final_overlay.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(final_overlay, "modulate:a", 1.0, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _update_targets() -> void:
	var wobble_x := sin(anim_time * 1.35) * 0.025
	var wobble_y := cos(anim_time * 1.1) * 0.032

	# Home offensive spots (attacking RIGHT hoop at ~0.948, 0.50)
	var h_off_spots := _offensive_formation(true, off_strategy if possession_home else "5-OUT")
	# Away offensive spots (attacking LEFT hoop at ~0.052, 0.50)
	var a_off_spots := _offensive_formation(false, "5-OUT")

	if possession_home:
		for i in range(home_agents.size()):
			var tgt: Vector2 = (h_off_spots[i] as Vector2) + Vector2(wobble_x * (1 if i % 2 == 0 else -1), wobble_y * (1 if i % 2 == 1 else -1))
			if i == ball_holder_idx and coach_command == "drive":
				tgt = Vector2(0.84, 0.50)
			home_agents[i].target = _clamp_court(tgt)
		# Away plays man-to-man defense against home
		for i in range(away_agents.size()):
			var att: Vector2 = home_agents[i].pos
			var guard_dir := (Vector2(0.94, 0.50) - att).normalized()
			away_agents[i].target = _clamp_court(att + guard_dir * 0.058)
	else:
		for i in range(away_agents.size()):
			var tgt: Vector2 = (a_off_spots[i] as Vector2) + Vector2(wobble_x * (1 if i % 2 == 1 else -1), wobble_y * (1 if i % 2 == 0 else -1))
			away_agents[i].target = _clamp_court(tgt)
		# Home plays coach's chosen defense!
		var zone_spots := [Vector2(0.24, 0.34), Vector2(0.24, 0.66), Vector2(0.14, 0.24), Vector2(0.14, 0.50), Vector2(0.14, 0.76)]
		for i in range(home_agents.size()):
			if def_scheme == "2-3 ZONE":
				var z: Vector2 = zone_spots[i]
				# Drift slightly toward ball
				home_agents[i].target = _clamp_court(z.lerp(ball_pos, 0.24))
			else:
				var att: Vector2 = away_agents[i].pos
				var guard_dir := (Vector2(0.06, 0.50) - att).normalized()
				home_agents[i].target = _clamp_court(att + guard_dir * 0.054)

func _offensive_formation(is_home: bool, strat: String) -> Array[Vector2]:
	var pts: Array[Vector2] = []
	match strat:
		"PICK & ROLL":
			pts = [Vector2(0.68, 0.50), Vector2(0.76, 0.16), Vector2(0.76, 0.84), Vector2(0.71, 0.43), Vector2(0.84, 0.58)]
		"POST UP":
			pts = [Vector2(0.66, 0.50), Vector2(0.70, 0.20), Vector2(0.70, 0.80), Vector2(0.84, 0.35), Vector2(0.85, 0.63)]
		"FAST BREAK":
			pts = [Vector2(0.78, 0.50), Vector2(0.82, 0.18), Vector2(0.82, 0.82), Vector2(0.86, 0.38), Vector2(0.80, 0.62)]
		_: # 5-OUT
			pts = [Vector2(0.62, 0.50), Vector2(0.72, 0.16), Vector2(0.72, 0.84), Vector2(0.82, 0.28), Vector2(0.82, 0.72)]
	if not is_home:
		var mirrored: Array[Vector2] = []
		for p in pts:
			mirrored.append(Vector2(1.0 - p.x, p.y))
		return mirrored
	return pts

func _move_agents(dt: float) -> void:
	var spd_mult := 1.24 if off_strategy == "FAST BREAK" else 1.0
	for group in [[home_agents, true], [away_agents, false]]:
		var list: Array = group[0]
		var is_h: bool = group[1]
		for i in range(list.size()):
			var a: Dictionary = list[i]
			var p: Player = a.player
			var base_spd := 0.22 + (float(p.stamina) - 70.0) * 0.0022
			if (is_h and possession_home) or (not is_h and not possession_home):
				base_spd *= spd_mult
			var diff: Vector2 = (a.target as Vector2) - (a.pos as Vector2)
			var desired_vel := diff.normalized() * minf(diff.length() * 3.0, base_spd) if diff.length() > 0.008 else Vector2.ZERO
			a.vel = (a.vel as Vector2).lerp(desired_vel, minf(1.0, dt * 6.5))
			a.pos = _clamp_court((a.pos as Vector2) + (a.vel as Vector2) * dt)
			if (a.vel as Vector2).length() > 0.01:
				a.stride = float(a.stride) + dt * 11.0
			# Face ball or hoop
			var look_target := ball_pos
			if phase == Phase.PLAYING and ((is_h and ball_holder_home and i == ball_holder_idx) or (not is_h and not ball_holder_home and i == ball_holder_idx)):
				look_target = Vector2(0.95, 0.50) if is_h else Vector2(0.05, 0.50)
			var dir := look_target - (a.pos as Vector2)
			if dir.length() > 0.01:
				a.facing = lerp_angle(float(a.facing), dir.angle(), minf(1.0, dt * 10.0))

func _update_ball_and_phase(dt: float) -> void:
	match phase:
		Phase.PLAYING:
			var holder_list := home_agents if ball_holder_home else away_agents
			var holder: Dictionary = holder_list[ball_holder_idx]
			var hand_offset := Vector2.from_angle(float(holder.facing)) * 0.022
			ball_pos = (holder.pos as Vector2) + hand_offset
			# Subtle live dribble bounce
			ball_height = absf(sin(anim_time * 9.5)) * 0.16
			ball_rot += dt * 4.5
			decision_timer -= dt
			if decision_timer <= 0.0:
				var shot_prob := 0.44 if (off_strategy == "FAST BREAK" or shot_clock < 7.0) else 0.34
				if rng.randf() < shot_prob:
					_start_shot(ball_holder_home)
				else:
					_start_pass(ball_holder_home)

		Phase.PASSING:
			flight_t += dt / maxf(0.1, flight_duration)
			var t := clampf(flight_t, 0.0, 1.0)
			var dest_list := home_agents if ball_holder_home else away_agents
			flight_target = dest_list[pass_to_idx].pos
			ball_pos = flight_start.lerp(flight_target, t)
			ball_height = sin(t * PI) * 0.32
			ball_rot += dt * 12.0
			if t >= 1.0:
				ball_holder_idx = pass_to_idx
				phase = Phase.PLAYING
				decision_timer = rng.randf_range(0.65, 1.35)

		Phase.SHOOTING:
			flight_t += dt / maxf(0.1, flight_duration)
			var t := clampf(flight_t, 0.0, 1.0)
			ball_pos = flight_start.lerp(flight_target, t)
			ball_height = sin(t * PI) * (0.92 if shot_points == 3 else 0.68)
			ball_rot += dt * 16.0
			if t >= 1.0:
				_resolve_shot()

		Phase.SCORE_FREEZE:
			phase_timer -= dt
			ball_height = maxf(0.0, ball_height - dt * 1.4)
			if phase_timer <= 0.0:
				_switch_possession(not possession_home)

func _start_pass(is_home: bool) -> void:
	var team_list := home_agents if is_home else away_agents
	var candidates: Array[int] = []
	for i in range(team_list.size()):
		if i != ball_holder_idx:
			candidates.append(i)
	if candidates.is_empty():
		return
	var passer: Player = team_list[ball_holder_idx].player
	last_passer_id = passer.id
	last_pass_timer = 3.2
	pass_to_idx = candidates[rng.randi_range(0, candidates.size() - 1)]
	flight_start = ball_pos
	flight_target = team_list[pass_to_idx].pos
	flight_duration = clampf(flight_start.distance_to(flight_target) * 0.95, 0.22, 0.50)
	flight_t = 0.0
	phase = Phase.PASSING

func _start_shot(is_home: bool) -> void:
	var team_list := home_agents if is_home else away_agents
	var opp_list := away_agents if is_home else home_agents
	var shooter: Player = team_list[ball_holder_idx].player
	var shoot_pos: Vector2 = team_list[ball_holder_idx].pos
	var hoop := Vector2(0.948, 0.50) if is_home else Vector2(0.052, 0.50)
	var dist := shoot_pos.distance_to(hoop)
	shot_points = 3 if dist > 0.265 else 2

	# Find nearest defender contest
	var min_def_dist := 999.0
	var defender: Player = opp_list[0].player
	for d in opp_list:
		var dd := shoot_pos.distance_to(d.pos as Vector2)
		if dd < min_def_dist:
			min_def_dist = dd
			defender = d.player

	var base_pct := 0.48 if shot_points == 2 else 0.37
	base_pct += (float(shooter.shooting) - 78.0) * 0.008
	base_pct -= maxf(0.0, (0.095 - min_def_dist)) * 1.4
	base_pct -= (float(defender.defense) - 80.0) * 0.003
	if is_home and coach_command == "shoot":
		base_pct += 0.07
	shot_will_score = rng.randf() < clampf(base_pct, 0.20, 0.80)
	shot_shooter_id = shooter.id
	shot_assister_id = last_passer_id if (last_pass_timer > 0.0 and last_passer_id != shooter.id) else ""

	flight_start = ball_pos
	flight_target = hoop
	flight_duration = clampf(dist * 1.35, 0.42, 0.78)
	flight_t = 0.0
	phase = Phase.SHOOTING
	_set_ticker("#%d %s launches a %dPT shot!" % [shooter.jersey_number, shooter.last_name(), shot_points])

func _resolve_shot() -> void:
	var is_home := possession_home
	var hoop := flight_target
	var bdict := box_home if is_home else box_away
	if shot_will_score:
		if is_home:
			home_score += shot_points
			home_score_lbl.text = str(home_score)
			score_flash_home = 1.0
			hoop_flash_right = 1.0
			_pop_control(home_score_panel)
		else:
			away_score += shot_points
			away_score_lbl.text = str(away_score)
			score_flash_away = 1.0
			hoop_flash_left = 1.0
			_pop_control(away_score_panel)
		if bdict.has(shot_shooter_id):
			bdict[shot_shooter_id].points = int(bdict[shot_shooter_id].points) + shot_points
		if not shot_assister_id.is_empty() and bdict.has(shot_assister_id):
			bdict[shot_assister_id].assists = int(bdict[shot_assister_id].assists) + 1
		var shooter_line: Dictionary = bdict[shot_shooter_id]
		_set_ticker("SWISH! %s scores +%d (%s %d – %d %s)" % [String(shooter_line.player_name), shot_points, home_team.abbreviation, home_score, away_score, away_team.abbreviation])
		floating_texts.append({
			"pos": hoop + Vector2(0, -0.05),
			"text": "+%d!" % shot_points,
			"color": UI.ACCENT if is_home else Color("#5CC0FF"),
			"life": 0.0,
			"max_life": 1.1,
		})
		_spawn_score_burst(hoop, UI.ACCENT if is_home else Color("#5CC0FF"))
		phase = Phase.SCORE_FREEZE
		phase_timer = 0.95
	else:
		_set_ticker("OFF THE RIM — Rebound!")
		floating_texts.append({
			"pos": hoop + Vector2(0, -0.04),
			"text": "MISS",
			"color": UI.MUTED,
			"life": 0.0,
			"max_life": 0.75,
		})
		# Rebound chance favors defense
		var def_gets := rng.randf() < 0.72
		var reb_home := (not is_home) if def_gets else is_home
		var reb_list := home_agents if reb_home else away_agents
		var ridx := rng.randi_range(2, reb_list.size() - 1)
		var rp: Player = reb_list[ridx].player
		var rbdict := box_home if reb_home else box_away
		if rbdict.has(rp.id):
			rbdict[rp.id].rebounds = int(rbdict[rp.id].rebounds) + 1
		possession_home = reb_home
		ball_holder_home = reb_home
		ball_holder_idx = ridx
		shot_clock = 24.0
		decision_timer = 0.9
		phase = Phase.PLAYING

func _turnover() -> void:
	_switch_possession(not possession_home)

func _switch_possession(to_home: bool) -> void:
	possession_home = to_home
	ball_holder_home = to_home
	ball_holder_idx = 0
	shot_clock = 24.0
	decision_timer = 1.0
	phase = Phase.PLAYING

func _spawn_score_burst(norm_pos: Vector2, color: Color) -> void:
	for i in range(22):
		var a := rng.randf_range(0.0, TAU)
		var spd := rng.randf_range(0.08, 0.28)
		fx_particles.append({
			"pos": norm_pos,
			"vel": Vector2(cos(a) * spd, sin(a) * spd),
			"color": color,
			"life": 0.0,
			"max_life": rng.randf_range(0.35, 0.75),
			"size": rng.randf_range(3.0, 6.5),
		})

func _update_fx(dt: float) -> void:
	for i in range(fx_particles.size() - 1, -1, -1):
		var p: Dictionary = fx_particles[i]
		p.life = float(p.life) + dt
		if float(p.life) >= float(p.max_life):
			fx_particles.remove_at(i)
		else:
			p.pos = (p.pos as Vector2) + (p.vel as Vector2) * dt
	for i in range(floating_texts.size() - 1, -1, -1):
		var ft: Dictionary = floating_texts[i]
		ft.life = float(ft.life) + dt
		ft.pos = (ft.pos as Vector2) + Vector2(0, -0.055 * dt)
		if float(ft.life) >= float(ft.max_life):
			floating_texts.remove_at(i)

func _pop_control(node: Control) -> void:
	node.pivot_offset = node.size * 0.5
	node.scale = Vector2.ONE * 1.18
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "scale", Vector2.ONE, 0.28)

func _clamp_court(p: Vector2) -> Vector2:
	return Vector2(clampf(p.x, 0.05, 0.95), clampf(p.y, 0.07, 0.93))

func _fmt_clock(sec: float) -> String:
	var s := maxi(0, ceili(sec))
	return "%02d:%02d" % [s / 60, s % 60]

func _on_court_draw() -> void:
	var vs := court_canvas.size
	var pad := 22.0
	var avail_w := maxf(100.0, vs.x - pad * 2.0)
	var avail_h := maxf(100.0, vs.y - pad * 2.0)
	# Maintain pro-ish aspect ratio ~ 1.88:1
	var cw := avail_w
	var ch := cw / 1.88
	if ch > avail_h:
		ch = avail_h
		cw = ch * 1.88
	var rect := Rect2((vs.x - cw) * 0.5, (vs.y - ch) * 0.5, cw, ch)

	# Draw dark hardwood court
	Art.draw_court_outline(
		court_canvas,
		rect,
		Color(1.0, 1.0, 1.0, 0.50),
		UI.ACCENT,
		1.0,
		2.2,
		true,
		Color("#1C1F27")
	)

	# Center court crown emblem watermark
	Art.draw_crown_emblem(court_canvas, rect.get_center(), minf(cw, ch) * 0.14, UI.ACCENT, 0.34)

	# Scoring hoop glow flashes
	if hoop_flash_left > 0.01:
		var lh := Vector2(rect.position.x + rect.size.x * 0.052, rect.get_center().y)
		court_canvas.draw_circle(lh, 46.0, Color(0.35, 0.75, 1.0, hoop_flash_left * 0.45))
	if hoop_flash_right > 0.01:
		var rh := Vector2(rect.position.x + rect.size.x * 0.948, rect.get_center().y)
		court_canvas.draw_circle(rh, 46.0, Color(1.0, 0.42, 0.0, hoop_flash_right * 0.48))

	# Draw all 10 player sprites
	var p_rad := maxf(12.0, minf(cw, ch) * 0.039)
	_draw_team_agents(rect, away_agents, false, Color("#2477B5"), Color("#78CBFF"), p_rad)
	_draw_team_agents(rect, home_agents, true, UI.ACCENT, Color("#FFB070"), p_rad)

	# Draw score FX particles
	for pt in fx_particles:
		var screen_p := rect.position + (pt.pos as Vector2) * rect.size
		var t := float(pt.life) / float(pt.max_life)
		var c: Color = pt.color
		court_canvas.draw_circle(screen_p, float(pt.size) * (1.0 - t * 0.5), Color(c.r, c.g, c.b, 1.0 - t))

	# Draw basketball sprite with height arc & shadow
	var ball_ground := rect.position + ball_pos * rect.size
	var ball_lift := Vector2(0.0, -ball_height * ch * 0.24)
	var b_rad := maxf(6.5, p_rad * 0.44) * (1.0 + ball_height * 0.36)
	# Shadow
	court_canvas.draw_set_transform(ball_ground + Vector2(3, 5), 0.0, Vector2(1.0, 0.55))
	court_canvas.draw_circle(Vector2.ZERO, maxf(4.0, b_rad * 0.85 * (1.0 - ball_height * 0.35)), Color(0, 0, 0, 0.45))
	court_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	Art.draw_basketball(court_canvas, ball_ground + ball_lift, b_rad, Vector2.ONE, ball_rot, 0.35)

	# Draw floating score / command texts
	var font := UI.font_display()
	for ft in floating_texts:
		var sp := rect.position + (ft.pos as Vector2) * rect.size
		var t := float(ft.life) / float(ft.max_life)
		var col: Color = ft.color
		court_canvas.draw_string(font, sp + Vector2(-45, 0), String(ft.text), HORIZONTAL_ALIGNMENT_CENTER, 90, 20, Color(col.r, col.g, col.b, 1.0 - t))

func _draw_team_agents(rect: Rect2, agents: Array[Dictionary], is_home: bool, jersey_col: Color, rim_col: Color, radius: float) -> void:
	var font := UI.font_bold()
	for i in range(agents.size()):
		var a: Dictionary = agents[i]
		var p: Player = a.player
		var sp := rect.position + (a.pos as Vector2) * rect.size
		var bob := sin(float(a.stride)) * 1.4
		sp.y += bob
		var has_ball := phase == Phase.PLAYING and ((is_home and ball_holder_home) or (not is_home and not ball_holder_home)) and i == ball_holder_idx

		# Contact shadow
		court_canvas.draw_circle(sp + Vector2(2, 4), radius * 1.02, Color(0, 0, 0, 0.42))

		# Glowing active ball-handler ring
		if has_ball:
			var pulse := 1.24 + 0.14 * sin(anim_time * 8.0)
			court_canvas.draw_arc(sp, radius * pulse, 0.0, TAU, 32, Color(rim_col.r, rim_col.g, rim_col.b, 0.85), 2.5, true)

		# Subtle facing indicator nose
		var fwd := Vector2.from_angle(float(a.facing))
		court_canvas.draw_circle(sp + fwd * radius * 0.85, radius * 0.30, rim_col)

		# Jersey disc
		court_canvas.draw_circle(sp, radius, jersey_col.darkened(0.28))
		court_canvas.draw_circle(sp, radius * 0.86, jersey_col)
		court_canvas.draw_arc(sp, radius, 0.0, TAU, 28, rim_col, 1.8, true)

		# Jersey number
		court_canvas.draw_string(font, sp + Vector2(-radius, radius * 0.34), "%d" % p.jersey_number, HORIZONTAL_ALIGNMENT_CENTER, radius * 2.0, int(radius * 0.82), UI.TEXT)

		# Compact last-name tag underneath
		court_canvas.draw_string(font, sp + Vector2(-38, radius + 12), p.last_name(), HORIZONTAL_ALIGNMENT_CENTER, 76, 9, Color(1.0, 1.0, 1.0, 0.72))
