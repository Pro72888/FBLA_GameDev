extends Control

signal navigate_requested(screen_name: String)

const UI = preload("res://scripts/ui/ui_kit.gd")
const Art = preload("res://scripts/components/court_art.gd")
const PArt = preload("res://scripts/components/player_art.gd")

enum Phase { PLAYING, PASSING, SHOOTING, SCORE_FREEZE, GAME_OVER }
enum PossStage { BRING_UP, CALL_PLAY, RUN_PLAY }
const OFF_STRATEGIES := ["5-OUT", "PICK & ROLL", "POST UP", "FAST BREAK"]
const DEF_SCHEMES := ["MAN-TO-MAN", "2-3 ZONE"]
const SPEED_OPTIONS := [0.5, 1.0, 2.0]
const COURT_ASPECT := 1.88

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
var speed_idx := 1
var paused := false

# Tactical state
var off_strategy := "5-OUT"
var def_scheme := "2-3 ZONE"
var active_play_name := "5-OUT"
var poss_stage: int = PossStage.BRING_UP
var stage_timer := 0.0
var passes_in_play := 0
var play_step := 0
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
var is_dunk := false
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
var modal_overlay: Control
var modal_body: VBoxContainer
var sub_out_idx: int = 0
var crowd_cheer := 0.0
var event_cooldown := 14.0
var coach_advice := ""
var coach_advice_timer := 0.0

func _ready() -> void:
	rng.randomize()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	home_team = GameSession.user_team
	away_team = GameSession.get_selected_opponent()
	quarter_duration = float(GameSession.settings.get("quarter_seconds", 60))
	clock_seconds = quarter_duration
	_init_agents()
	_build_ui()
	AudioManager.stop_music()
	_set_ticker("TIP-OFF! %s vs %s — Call plays & coach your squad!" % [home_team.abbreviation, away_team.abbreviation])

func _init_agents() -> void:
	home_agents.clear()
	away_agents.clear()
	box_home.clear()
	box_away.clear()

	var h_starters := home_team.available_starters()
	if h_starters.size() < 5:
		h_starters = home_team.starters()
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
	_begin_possession_stage(true)
	shot_clock = 24.0

func _empty_box(p: Player) -> Dictionary:
	return {
		"player_id": p.id,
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
	speed_btn.custom_minimum_size = Vector2(68, 36)
	speed_btn.pressed.connect(func() -> void:
		speed_idx = (speed_idx + 1) % SPEED_OPTIONS.size()
		sim_speed = float(SPEED_OPTIONS[speed_idx])
		speed_btn.text = "0.5x" if sim_speed < 0.75 else ("%dx" % int(sim_speed))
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

	# 3. Coach Playbook & Live Directives Bar (horizontally scrollable)
	var coach_panel := UI.make_glass_panel(UI.BORDER, 10)
	root_col.add_child(coach_panel)
	var cm := MarginContainer.new()
	cm.add_theme_constant_override("margin_left", 14)
	cm.add_theme_constant_override("margin_right", 14)
	cm.add_theme_constant_override("margin_top", 8)
	cm.add_theme_constant_override("margin_bottom", 8)
	coach_panel.add_child(cm)

	var coach_scroll := ScrollContainer.new()
	coach_scroll.custom_minimum_size = Vector2(0, 44)
	coach_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	coach_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	coach_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cm.add_child(coach_scroll)

	var coach_row := HBoxContainer.new()
	coach_row.add_theme_constant_override("separation", 10)
	coach_row.alignment = BoxContainer.ALIGNMENT_CENTER
	coach_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	coach_scroll.add_child(coach_row)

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
	for cmd: Array in [["PASS!", "pass"], ["CUT!", "drive"], ["SHOOT!", "shoot"]]:
		var key := String(cmd[1])
		var b := UI.make_button(String(cmd[0]), key == "shoot", 34)
		b.add_theme_font_size_override("font_size", 11)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(func() -> void: _issue_coach_command(key))
		coach_row.add_child(b)

	var sep3 := VSeparator.new()
	coach_row.add_child(sep3)

	var sub_btn := UI.make_button("SUBS", false, 34)
	sub_btn.add_theme_font_size_override("font_size", 11)
	sub_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sub_btn.pressed.connect(_open_sub_modal)
	coach_row.add_child(sub_btn)

	var to_btn := UI.make_button("TIMEOUT", false, 34)
	to_btn.add_theme_font_size_override("font_size", 11)
	to_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	to_btn.pressed.connect(_call_timeout)
	coach_row.add_child(to_btn)

	_build_final_overlay()
	_build_modal_overlay()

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
	if possession_home and poss_stage != PossStage.BRING_UP:
		active_play_name = s
		if phase == Phase.PLAYING and poss_stage == PossStage.RUN_PLAY:
			_announce_play_call(true)
			return
	_set_ticker("COACH SET: %s OFFENSE (called at the 3pt arc)" % s)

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
	if is_instance_valid(ticker_lbl):
		ticker_lbl.text = msg

func _process(delta: float) -> void:
	var raw_dt := minf(delta, 0.05)
	anim_time += raw_dt

	# Decay visual flashes even if paused
	hoop_flash_left = maxf(0.0, hoop_flash_left - raw_dt * 1.8)
	hoop_flash_right = maxf(0.0, hoop_flash_right - raw_dt * 1.8)
	score_flash_home = maxf(0.0, score_flash_home - raw_dt * 2.2)
	score_flash_away = maxf(0.0, score_flash_away - raw_dt * 2.2)
	crowd_cheer = maxf(0.0, crowd_cheer - raw_dt * 1.2)
	poss_home_dot.visible = possession_home and phase != Phase.GAME_OVER
	poss_away_dot.visible = not possession_home and phase != Phase.GAME_OVER

	if paused or phase == Phase.GAME_OVER:
		court_canvas.queue_redraw()
		return

	var dt := raw_dt * sim_speed
	coach_cmd_timer = maxf(0.0, coach_cmd_timer - dt)
	if coach_cmd_timer <= 0.0:
		coach_command = ""
	coach_advice_timer = maxf(0.0, coach_advice_timer - dt)
	if coach_advice_timer <= 0.0:
		coach_advice = ""
	last_pass_timer = maxf(0.0, last_pass_timer - dt)
	event_cooldown -= dt

	# Accumulate slight fatigue on active players & check rare injury/coaching events
	for a in home_agents:
		var p: Player = a.player
		p.fatigue = clampf(p.fatigue + dt * 0.22 * (1.15 - float(p.stamina) * 0.004), 0.0, 100.0)
	if event_cooldown <= 0.0 and phase == Phase.PLAYING:
		event_cooldown = 16.0
		var check_idx := rng.randi_range(0, home_agents.size() - 1)
		var cand: Player = home_agents[check_idx].player
		var inj := InjuryManager.roll_in_game_injury(cand, rng)
		if not inj.is_empty():
			_trigger_injury_modal(check_idx, inj)
			return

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
	AudioManager.play("buzzer")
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
	AudioManager.play("cheer" if home_score > away_score else "buzzer")
	var h_box: Array[Dictionary] = []
	var a_box: Array[Dictionary] = []
	for pid in box_home:
		h_box.append(box_home[pid])
	for pid in box_away:
		a_box.append(box_away[pid])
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
	var wobble_x := sin(anim_time * 1.1) * 0.014
	var wobble_y := cos(anim_time * 0.95) * 0.018

	var h_play := active_play_name if possession_home else "5-OUT"
	var a_play := active_play_name if not possession_home else "5-OUT"
	var h_off_spots := _offensive_formation(true, h_play)
	var a_off_spots := _offensive_formation(false, a_play)

	if possession_home:
		for i in range(home_agents.size()):
			var tgt: Vector2 = (h_off_spots[i] as Vector2) + Vector2(wobble_x * (1 if i % 2 == 0 else -1), wobble_y * (1 if i % 2 == 1 else -1))
			if poss_stage == PossStage.BRING_UP or poss_stage == PossStage.CALL_PLAY:
				if i == ball_holder_idx:
					tgt = _top_of_arc(true)
				else:
					# Teammates jog smoothly into half-court spacing behind/near the arc
					tgt.x = minf(tgt.x, 0.80)
			elif poss_stage == PossStage.RUN_PLAY and i == ball_holder_idx:
				if coach_command == "drive":
					tgt = Vector2(0.87, 0.50)
				elif active_play_name == "PICK & ROLL" and play_step >= 1:
					tgt = Vector2(0.83, 0.44)
				elif active_play_name == "FAST BREAK":
					tgt = Vector2(0.86, 0.50)
			if poss_stage == PossStage.RUN_PLAY and active_play_name == "PICK & ROLL" and i == 3:
				# Power forward steps up to set the screen, then rolls toward the hoop
				tgt = Vector2(0.73, 0.45) if play_step == 0 else Vector2(0.85, 0.52)
			home_agents[i].target = _clamp_court(tgt)
		# Away plays man-to-man defense against home
		for i in range(away_agents.size()):
			var att: Vector2 = home_agents[i].pos
			var guard_dir := (Vector2(0.948, 0.50) - att).normalized()
			var def_tgt := att + guard_dir * 0.056
			if poss_stage == PossStage.BRING_UP:
				# Retreat back into the half-court set instead of chasing full court
				def_tgt.x = maxf(def_tgt.x, 0.72)
			away_agents[i].target = _clamp_court(def_tgt)
	else:
		for i in range(away_agents.size()):
			var tgt: Vector2 = (a_off_spots[i] as Vector2) + Vector2(wobble_x * (1 if i % 2 == 1 else -1), wobble_y * (1 if i % 2 == 0 else -1))
			if poss_stage == PossStage.BRING_UP or poss_stage == PossStage.CALL_PLAY:
				if i == ball_holder_idx:
					tgt = _top_of_arc(false)
				else:
					tgt.x = maxf(tgt.x, 0.20)
			elif poss_stage == PossStage.RUN_PLAY and i == ball_holder_idx and active_play_name == "PICK & ROLL" and play_step >= 1:
				tgt = Vector2(0.17, 0.44)
			away_agents[i].target = _clamp_court(tgt)
		# Home plays coach's chosen defense!
		var zone_spots := [Vector2(0.24, 0.34), Vector2(0.24, 0.66), Vector2(0.14, 0.24), Vector2(0.14, 0.50), Vector2(0.14, 0.76)]
		for i in range(home_agents.size()):
			if def_scheme == "2-3 ZONE":
				var z: Vector2 = zone_spots[i]
				home_agents[i].target = _clamp_court(z.lerp(ball_pos, 0.22))
			else:
				var att: Vector2 = away_agents[i].pos
				var guard_dir := (Vector2(0.052, 0.50) - att).normalized()
				var def_tgt := att + guard_dir * 0.054
				if poss_stage == PossStage.BRING_UP:
					def_tgt.x = minf(def_tgt.x, 0.28)
				home_agents[i].target = _clamp_court(def_tgt)

func _offensive_formation(is_home: bool, strat: String) -> Array[Vector2]:
	var pts: Array[Vector2] = []
	match strat:
		"PICK & ROLL":
			# Guard at top of 3pt arc, wings wide, PF screens, C low block
			pts = [Vector2(0.71, 0.50), Vector2(0.76, 0.14), Vector2(0.76, 0.86), Vector2(0.74, 0.42), Vector2(0.86, 0.60)]
		"POST UP":
			# Guard at arc, wing shooters spaced, C seals low block
			pts = [Vector2(0.71, 0.50), Vector2(0.74, 0.18), Vector2(0.74, 0.82), Vector2(0.84, 0.30), Vector2(0.86, 0.62)]
		"FAST BREAK":
			# Push right to the arc & rim lanes
			pts = [Vector2(0.74, 0.50), Vector2(0.82, 0.16), Vector2(0.82, 0.84), Vector2(0.87, 0.36), Vector2(0.84, 0.64)]
		_: # 5-OUT
			# Balanced 5-out perimeter spacing around the 3pt arc
			pts = [Vector2(0.71, 0.50), Vector2(0.74, 0.18), Vector2(0.74, 0.82), Vector2(0.85, 0.16), Vector2(0.85, 0.84)]
	if not is_home:
		var mirrored: Array[Vector2] = []
		for p in pts:
			mirrored.append(Vector2(1.0 - p.x, p.y))
		return mirrored
	return pts

func _move_agents(dt: float) -> void:
	var spd_mult := 1.0
	if poss_stage == PossStage.BRING_UP:
		spd_mult = 0.88
	elif poss_stage == PossStage.CALL_PLAY:
		spd_mult = 0.52
	elif active_play_name == "FAST BREAK":
		spd_mult = 1.18
	else:
		spd_mult = 0.72
	for group in [[home_agents, true], [away_agents, false]]:
		var list: Array = group[0]
		var is_h: bool = group[1]
		for i in range(list.size()):
			var a: Dictionary = list[i]
			var p: Player = a.player
			var base_spd := 0.19 + (float(p.stamina) - 70.0) * 0.0018
			if (is_h and possession_home) or (not is_h and not possession_home):
				base_spd *= spd_mult
			else:
				base_spd *= 0.84
			var diff: Vector2 = (a.target as Vector2) - (a.pos as Vector2)
			var desired_vel := diff.normalized() * minf(diff.length() * 2.8, base_spd) if diff.length() > 0.008 else Vector2.ZERO
			a.vel = (a.vel as Vector2).lerp(desired_vel, minf(1.0, dt * 6.0))
			a.pos = _clamp_court((a.pos as Vector2) + (a.vel as Vector2) * dt)
			if (a.vel as Vector2).length() > 0.01:
				a.stride = float(a.stride) + dt * 10.0
			# Face ball or hoop
			var look_target := ball_pos
			if phase == Phase.PLAYING and ((is_h and ball_holder_home and i == ball_holder_idx) or (not is_h and not ball_holder_home and i == ball_holder_idx)):
				look_target = Vector2(0.948, 0.50) if is_h else Vector2(0.052, 0.50)
			var dir := look_target - (a.pos as Vector2)
			if dir.length() > 0.01:
				a.facing = lerp_angle(float(a.facing), dir.angle(), minf(1.0, dt * 9.0))

func _update_ball_and_phase(dt: float) -> void:
	match phase:
		Phase.PLAYING:
			var holder_list := home_agents if ball_holder_home else away_agents
			var holder: Dictionary = holder_list[ball_holder_idx]
			var holder_pos: Vector2 = holder.pos
			var hand_offset := Vector2.from_angle(float(holder.facing)) * 0.022
			ball_pos = holder_pos + hand_offset
			# Subtle live dribble bounce
			ball_height = absf(sin(anim_time * (7.5 if sim_speed < 0.75 else 9.0))) * 0.16
			ball_rot += dt * 4.5

			# Authentic 3-stage half-court possession:
			# 1. Bring ball up to the 3pt arc (no half-court chucking!)
			if poss_stage == PossStage.BRING_UP:
				var arc_spot := _top_of_arc(ball_holder_home)
				if _is_in_offensive_frontcourt(holder_pos, ball_holder_home) and holder_pos.distance_to(arc_spot) < 0.065:
					_announce_play_call(ball_holder_home)
				return

			# 2. Pause briefly at the arc while calling out the selected offense play
			if poss_stage == PossStage.CALL_PLAY:
				stage_timer -= dt
				if stage_timer <= 0.0:
					poss_stage = PossStage.RUN_PLAY
					play_step = 0
					decision_timer = 1.05 if active_play_name == "FAST BREAK" else 1.45
				return

			# 3. Deliberately run the called play & take realistic shots near/inside the arc
			decision_timer -= dt
			if decision_timer <= 0.0:
				play_step += 1
				var in_range := _is_in_shot_range(holder_pos, ball_holder_home)
				if not in_range:
					_start_pass(ball_holder_home)
					return

				var force_shot := shot_clock < 5.5
				var min_passes := 1 if active_play_name == "FAST BREAK" else 2
				var shot_prob := 0.25
				if active_play_name == "FAST BREAK":
					shot_prob = 0.58
				elif active_play_name == "POST UP" and ball_holder_idx >= 3:
					shot_prob = 0.72
				elif active_play_name == "PICK & ROLL" and play_step >= 2:
					shot_prob = 0.56
				elif passes_in_play >= min_passes:
					shot_prob = 0.46
				if force_shot or rng.randf() < shot_prob:
					_start_shot(ball_holder_home)
				else:
					_start_pass(ball_holder_home)

		Phase.PASSING:
			flight_t += dt / maxf(0.14, flight_duration)
			var t := clampf(flight_t, 0.0, 1.0)
			var dest_list := home_agents if ball_holder_home else away_agents
			flight_target = dest_list[pass_to_idx].pos
			ball_pos = flight_start.lerp(flight_target, t)
			ball_height = sin(t * PI) * 0.28
			ball_rot += dt * 11.0
			if t >= 1.0:
				ball_holder_idx = pass_to_idx
				passes_in_play += 1
				phase = Phase.PLAYING
				if poss_stage == PossStage.BRING_UP:
					# Let the receiver still bring it up to the arc & call the play
					decision_timer = 0.8
				else:
					decision_timer = rng.randf_range(1.1, 1.75)

		Phase.SHOOTING:
			flight_t += dt / maxf(0.15, flight_duration)
			var t := clampf(flight_t, 0.0, 1.0)
			if is_dunk:
				var dunk_list := home_agents if ball_holder_home else away_agents
				var rim_offset := Vector2(-0.018, 0.0) if ball_holder_home else Vector2(0.018, 0.0)
				var dpos := flight_start.lerp(flight_target + rim_offset, t)
				dunk_list[ball_holder_idx].pos = dpos
				dunk_list[ball_holder_idx].facing = (flight_target - flight_start).angle()
				ball_pos = dpos.lerp(flight_target, clampf(t * 1.1, 0.0, 1.0))
				ball_height = sin(t * PI) * 0.56 + 0.14
			else:
				ball_pos = flight_start.lerp(flight_target, t)
				ball_height = sin(t * PI) * (0.90 if shot_points == 3 else 0.64)
				ball_rot += dt * 15.0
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
	last_pass_timer = 4.0
	# Prefer passing to the big man on POST UP or screener on PICK & ROLL
	if active_play_name == "POST UP" and poss_stage == PossStage.RUN_PLAY and ball_holder_idx < 3 and rng.randf() < 0.7:
		pass_to_idx = 4 if rng.randf() < 0.7 else 3
	elif active_play_name == "PICK & ROLL" and poss_stage == PossStage.RUN_PLAY and ball_holder_idx == 0 and play_step == 1:
		pass_to_idx = 3 if rng.randf() < 0.6 else candidates[rng.randi_range(0, candidates.size() - 1)]
	else:
		pass_to_idx = candidates[rng.randi_range(0, candidates.size() - 1)]
	flight_start = ball_pos
	flight_target = team_list[pass_to_idx].pos
	flight_duration = clampf(flight_start.distance_to(flight_target) * 1.15, 0.28, 0.60)
	flight_t = 0.0
	AudioManager.play("pass")

	# Check steal chance based on defender stealing & team chemistry
	var def_list := away_agents if is_home else home_agents
	var best_steal := 70
	var thief_idx := 0
	for i in range(def_list.size()):
		var dp: Player = def_list[i].player
		if dp.stealing > best_steal:
			best_steal = dp.stealing
			thief_idx = i
	var chem_bonus := ChemistryManager.passing_bonus(home_team if is_home else away_team)
	var steal_prob := clampf((float(best_steal) - float(passer.passing) * chem_bonus) * 0.0025 + 0.025, 0.015, 0.11)
	if rng.randf() < steal_prob:
		var thief: Player = def_list[thief_idx].player
		var rbdict := box_away if is_home else box_home
		if rbdict.has(thief.id):
			rbdict[thief.id].steals = int(rbdict[thief.id].steals) + 1
		_set_ticker("STEAL! #%d %s picks off the pass!" % [thief.jersey_number, thief.last_name()])
		floating_texts.append({"pos": def_list[thief_idx].pos + Vector2(0, -0.05), "text": "STEAL!", "color": UI.GOLD, "life": 0.0, "max_life": 1.0})
		_switch_possession(not is_home)
		ball_holder_idx = thief_idx
		return

	phase = Phase.PASSING

func _start_shot(is_home: bool) -> void:
	var team_list := home_agents if is_home else away_agents
	var opp_list := away_agents if is_home else home_agents
	var shooter: Player = team_list[ball_holder_idx].player
	var shoot_pos: Vector2 = team_list[ball_holder_idx].pos
	var hoop := Vector2(0.948, 0.50) if is_home else Vector2(0.052, 0.50)
	var dist := shoot_pos.distance_to(hoop)
	# Aspect-corrected distance against the drawn 3-point arc radius (0.415 of court height)
	var arc_dist := _hoop_arc_distance(shoot_pos, is_home)
	shot_points = 3 if arc_dist > 0.415 else 2

	# Find nearest defender contest
	var min_def_dist := 999.0
	var defender: Player = opp_list[0].player
	for d in opp_list:
		var dd := shoot_pos.distance_to(d.pos as Vector2)
		if dd < min_def_dist:
			min_def_dist = dd
			defender = d.player

	var base_pct := 0.48 if shot_points == 2 else 0.37
	var shooter_attr := shooter.three_point if shot_points == 3 else shooter.mid_range
	base_pct += (float(shooter_attr) * shooter.effective_multiplier() - 78.0) * 0.008
	base_pct -= maxf(0.0, (0.095 - min_def_dist)) * 1.4
	base_pct -= (float(defender.perimeter_defense if shot_points == 3 else defender.interior_defense) - 80.0) * 0.003
	if is_home and coach_command == "shoot":
		base_pct += 0.07
	if is_home and coach_advice == "offense":
		base_pct += 0.06
	elif not is_home and coach_advice == "defense":
		base_pct -= 0.06
	shot_will_score = rng.randf() < clampf(base_pct, 0.18, 0.82)
	shot_shooter_id = shooter.id
	shot_assister_id = last_passer_id if (last_pass_timer > 0.0 and last_passer_id != shooter.id) else ""

	# Check for Dunk when close to the rim with sufficient dunking rating
	var can_dunk := dist <= 0.24 and shooter.dunking >= 70
	if can_dunk and rng.randf() < clampf((float(shooter.dunking) - 55.0) * 0.02, 0.35, 0.80):
		is_dunk = true
		shot_points = 2
		shot_will_score = rng.randf() < clampf(0.84 + (float(shooter.dunking) - 75.0) * 0.004 - maxf(0.0, 0.08 - min_def_dist) * 0.9, 0.72, 0.96)
		flight_start = shoot_pos
		flight_target = hoop
		flight_duration = clampf(dist * 2.1, 0.36, 0.54)
		flight_t = 0.0
		phase = Phase.SHOOTING
		AudioManager.play("shoot")
		_set_ticker("#%d %s rises up for a SLAM DUNK!" % [shooter.jersey_number, shooter.last_name()])
		return

	is_dunk = false
	flight_start = ball_pos
	flight_target = hoop
	flight_duration = clampf(dist * 1.35, 0.42, 0.78)
	flight_t = 0.0
	phase = Phase.SHOOTING
	AudioManager.play("shoot")
	_set_ticker("#%d %s launches a %dPT shot!" % [shooter.jersey_number, shooter.last_name(), shot_points])

func _resolve_shot() -> void:
	var was_dunk := is_dunk
	is_dunk = false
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
		if was_dunk:
			_set_ticker("SLAM DUNK! %s throws it down! (%s %d – %d %s)" % [String(shooter_line.player_name), home_team.abbreviation, home_score, away_score, away_team.abbreviation])
			AudioManager.play("rim")
		else:
			_set_ticker("SWISH! %s scores +%d (%s %d – %d %s)" % [String(shooter_line.player_name), shot_points, home_team.abbreviation, home_score, away_score, away_team.abbreviation])
			AudioManager.play("swish")
		if is_home or shot_points == 3 or was_dunk:
			AudioManager.play("cheer")
		crowd_cheer = 1.0 if (shot_points == 3 or was_dunk) else 0.72
		floating_texts.append({
			"pos": hoop + Vector2(0, -0.05),
			"text": "SLAM DUNK!" if was_dunk else ("THREE!" if shot_points == 3 else "+%d!" % shot_points),
			"color": UI.ACCENT if is_home else Color("#5CC0FF"),
			"life": 0.0,
			"max_life": 1.2 if was_dunk else 1.1,
		})
		_spawn_score_burst(hoop, UI.ACCENT if is_home else Color("#5CC0FF"))
		phase = Phase.SCORE_FREEZE
		phase_timer = 0.95
	else:
		AudioManager.play("rim")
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
		_begin_possession_stage(reb_home)
		phase = Phase.PLAYING

func _turnover() -> void:
	_switch_possession(not possession_home)

func _switch_possession(to_home: bool) -> void:
	is_dunk = false
	possession_home = to_home
	ball_holder_home = to_home
	ball_holder_idx = 0
	shot_clock = 24.0
	_begin_possession_stage(to_home)
	phase = Phase.PLAYING

func _begin_possession_stage(is_home: bool) -> void:
	active_play_name = off_strategy if is_home else OFF_STRATEGIES[rng.randi_range(0, OFF_STRATEGIES.size() - 1)]
	poss_stage = PossStage.BRING_UP
	stage_timer = 0.0
	passes_in_play = 0
	play_step = 0
	decision_timer = 1.15
	var team_list := home_agents if is_home else away_agents
	if not team_list.is_empty():
		var handler: Player = team_list[ball_holder_idx].player
		_set_ticker("#%d %s brings it up to the 3pt arc..." % [handler.jersey_number, handler.last_name()])

func _announce_play_call(is_home: bool) -> void:
	poss_stage = PossStage.CALL_PLAY
	stage_timer = 0.55 if active_play_name == "FAST BREAK" else 1.05
	var team_list := home_agents if is_home else away_agents
	var handler: Player = team_list[ball_holder_idx].player
	var holder_pos: Vector2 = team_list[ball_holder_idx].pos
	var tag := "CALL: %s!" % active_play_name
	_set_ticker("%s #%d %s calls %s!" % [home_team.abbreviation if is_home else away_team.abbreviation, handler.jersey_number, handler.last_name(), active_play_name])
	floating_texts.append({
		"pos": holder_pos + Vector2(0, -0.055),
		"text": tag,
		"color": UI.ACCENT_BRIGHT if is_home else Color("#78CBFF"),
		"life": 0.0,
		"max_life": 1.35,
	})

func _top_of_arc(is_home: bool) -> Vector2:
	# Just outside the top of the drawn 3-point arc (hoop at 0.948 / 0.052, radius ~0.221 in X)
	return Vector2(0.71, 0.50) if is_home else Vector2(0.29, 0.50)

func _is_in_offensive_frontcourt(pos: Vector2, is_home: bool) -> bool:
	return pos.x >= 0.56 if is_home else pos.x <= 0.44

func _hoop_arc_distance(pos: Vector2, is_home: bool) -> float:
	var hoop := Vector2(0.948, 0.50) if is_home else Vector2(0.052, 0.50)
	var d := pos - hoop
	return Vector2(d.x * COURT_ASPECT, d.y).length()

func _is_in_shot_range(pos: Vector2, is_home: bool) -> bool:
	# Must be at or inside realistic 3-point shooting distance (never half court!)
	if is_home and pos.x < 0.67:
		return false
	if not is_home and pos.x > 0.33:
		return false
	return _hoop_arc_distance(pos, is_home) <= 0.49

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

	# Draw subtle bleachers & animated crowd along top and bottom sidelines
	var crowd_cols := [UI.ACCENT, Color("#2878D0"), Color("#E2E6EE"), Color("#5C6475")]
	for row_y in [rect.position.y - 10.0, rect.position.y + rect.size.y + 10.0]:
		for cx_i in range(32):
			var px := rect.position.x + (float(cx_i) + 0.5) * (rect.size.x / 32.0)
			var bounce := absf(sin(anim_time * (6.0 if crowd_cheer > 0.1 else 1.8) + float(cx_i) * 0.7)) * (4.5 * crowd_cheer + 1.0)
			var cc: Color = crowd_cols[cx_i % crowd_cols.size()]
			court_canvas.draw_circle(Vector2(px, row_y - bounce), 3.6, Color(cc.r, cc.g, cc.b, 0.55 + crowd_cheer * 0.35))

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
		court_canvas.draw_string(font, sp + Vector2(-110, 0), String(ft.text), HORIZONTAL_ALIGNMENT_CENTER, 220, 18, Color(col.r, col.g, col.b, 1.0 - t))

func _draw_team_agents(rect: Rect2, agents: Array[Dictionary], is_home: bool, _jersey_col: Color, _rim_col: Color, radius: float) -> void:
	var font := UI.font_bold()
	var on_offense := (is_home and possession_home) or (not is_home and not possession_home)
	for i in range(agents.size()):
		var a: Dictionary = agents[i]
		var p: Player = a.player
		var sp := rect.position + (a.pos as Vector2) * rect.size
		var bob := sin(float(a.stride)) * 1.4
		sp.y += bob
		var has_ball := phase == Phase.PLAYING and ((is_home and ball_holder_home) or (not is_home and not ball_holder_home)) and i == ball_holder_idx
		var spd := (a.vel as Vector2).length()
		var anim_state := "idle"
		if phase == Phase.SCORE_FREEZE and on_offense:
			anim_state = "celebrate"
		elif phase == Phase.SHOOTING and on_offense and i == ball_holder_idx:
			if is_dunk:
				anim_state = "dunk"
				sp.y -= ball_height * rect.size.y * 0.22
			else:
				anim_state = "shoot"
		elif has_ball:
			anim_state = "dribble"
		elif not on_offense:
			anim_state = "defend" if spd < 0.14 else "run"
		elif spd > 0.04:
			anim_state = "run"

		PArt.draw_court_player(court_canvas, sp, radius, p, is_home, float(a.facing), float(a.stride), has_ball, anim_state, font, anim_time)

func _build_modal_overlay() -> void:
	modal_overlay = Control.new()
	modal_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_overlay.visible = false
	add_child(modal_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.03, 0.05, 0.78)
	modal_overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_overlay.add_child(center)

	var card := UI.make_glass_panel(UI.ACCENT, 14, true)
	card.custom_minimum_size = Vector2(540, 0)
	center.add_child(card)
	modal_body = UI.panel_body(card, 22)

func _open_sub_modal() -> void:
	if phase == Phase.GAME_OVER:
		return
	paused = true
	pause_btn.text = "RESUME"
	AudioManager.play("click")
	_render_sub_modal()
	modal_overlay.visible = true

func _render_sub_modal() -> void:
	for ch in modal_body.get_children():
		ch.queue_free()
	modal_body.add_child(UI.make_display_label("SUBSTITUTIONS", 22, UI.TEXT))
	modal_body.add_child(UI.make_label("Select an active player to sub out, then choose a bench replacement:", 12, UI.MUTED))

	var active_row := HBoxContainer.new()
	active_row.add_theme_constant_override("separation", 6)
	modal_body.add_child(active_row)
	for i in range(home_agents.size()):
		var p: Player = home_agents[i].player
		var b := UI.make_button("#%d %s\n%.0f%%" % [p.jersey_number, p.last_name(), p.fatigue], i == sub_out_idx, 46)
		b.add_theme_font_size_override("font_size", 10)
		var idx := i
		b.pressed.connect(func() -> void:
			sub_out_idx = idx
			_render_sub_modal()
		)
		active_row.add_child(b)

	modal_body.add_child(UI.make_label("AVAILABLE BENCH", 11, UI.ACCENT, true))
	var bench_players := home_team.available_bench()
	if bench_players.is_empty():
		modal_body.add_child(UI.make_label("No available bench players.", 12, UI.MUTED))
	else:
		for bp in bench_players:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 10)
			modal_body.add_child(row)
			var port := Control.new()
			port.custom_minimum_size = Vector2(36, 40)
			var p_ref: Player = bp
			port.draw.connect(func() -> void: PArt.draw_portrait(port, Rect2(Vector2.ZERO, port.size), p_ref, true))
			row.add_child(port)
			var lbl := UI.make_label("#%d %s (%s)  ·  OVR %d  ·  FAT %.0f%%" % [bp.jersey_number, bp.full_name, bp.position, bp.overall, bp.fatigue], 12, UI.TEXT, true)
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(lbl)
			var sub_b := UI.make_button("SUB IN", true, 32)
			sub_b.custom_minimum_size = Vector2(88, 32)
			sub_b.size_flags_horizontal = Control.SIZE_SHRINK_END
			sub_b.pressed.connect(func() -> void: _perform_sub(sub_out_idx, p_ref))
			row.add_child(sub_b)

	var close_b := UI.make_button("RESUME MATCH", false, 38)
	close_b.pressed.connect(func() -> void:
		modal_overlay.visible = false
		paused = false
		pause_btn.text = "PAUSE"
	)
	modal_body.add_child(close_b)

func _perform_sub(out_idx: int, in_player: Player) -> void:
	if out_idx < 0 or out_idx >= home_agents.size() or in_player == null:
		return
	var out_player: Player = home_agents[out_idx].player
	var r_out := home_team.roster.find(out_player)
	var r_in := home_team.roster.find(in_player)
	if r_out >= 0 and r_in >= 0:
		home_team.swap_roster_slots(r_out, r_in)
	home_agents[out_idx].player = in_player
	if not box_home.has(in_player.id):
		box_home[in_player.id] = _empty_box(in_player)
	AudioManager.play("notify")
	_set_ticker("SUBSTITUTION: #%d %s checks in for #%d %s." % [in_player.jersey_number, in_player.last_name(), out_player.jersey_number, out_player.last_name()])
	modal_overlay.visible = false
	paused = false
	pause_btn.text = "PAUSE"

func _call_timeout() -> void:
	if phase == Phase.GAME_OVER:
		return
	paused = true
	pause_btn.text = "RESUME"
	AudioManager.play("buzzer")
	for ch in modal_body.get_children():
		ch.queue_free()
	modal_body.add_child(UI.make_display_label("TIMEOUT HUDDLE", 22, UI.GOLD))
	modal_body.add_child(UI.make_label("Give your squad tactical advice before play resumes (also restores stamina):", 12, UI.MUTED))

	var advice_options := [
		["FIRE UP THE DEFENSE", "Tightens shot contests & boosts steals for 20s (-10% Fatigue)", "defense"],
		["PUSH PACE & SHOOT", "Boosts team shooting accuracy +6% for 20s (-10% Fatigue)", "offense"],
		["CALM DOWN & PROTECT BALL", "Raises morale (+3) and steadies passing for 20s (-12% Fatigue)", "calm"],
		["REST & RECOVER", "Focus on breathing and hydration (-18% Fatigue)", "rest"],
	]
	for opt in advice_options:
		var title := String(opt[0])
		var desc := String(opt[1])
		var key := String(opt[2])
		var btn := UI.make_button("%s\n%s" % [title, desc], key == "offense", 52)
		btn.add_theme_font_size_override("font_size", 11)
		btn.pressed.connect(func() -> void: _apply_timeout_advice(key, title))
		modal_body.add_child(btn)

	modal_overlay.visible = true

func _apply_timeout_advice(advice_key: String, title: String) -> void:
	coach_advice = advice_key
	coach_advice_timer = 20.0
	var rec := 18.0 if advice_key == "rest" else (12.0 if advice_key == "calm" else 10.0)
	for a in home_agents:
		var p: Player = a.player
		p.fatigue = maxf(0.0, p.fatigue - rec)
		if advice_key == "calm":
			p.morale = clampf(p.morale + 3.0, 5.0, 100.0)
	AudioManager.play("notify")
	_set_ticker("COACH ADVICE (%s): \"%s!\" (-%.0f%% Fatigue)" % [home_team.abbreviation, title, rec])
	floating_texts.append({"pos": Vector2(0.5, 0.45), "text": title + "!", "color": UI.GOLD, "life": 0.0, "max_life": 1.4})
	modal_overlay.visible = false
	paused = false
	pause_btn.text = "PAUSE"

func _trigger_injury_modal(agent_idx: int, inj: Dictionary) -> void:
	paused = true
	pause_btn.text = "RESUME"
	AudioManager.play("notify")
	var p: Player = inj.player
	var sev := String(inj.severity)
	for ch in modal_body.get_children():
		ch.queue_free()
	modal_body.add_child(UI.make_display_label("PLAYER INJURY", 22, UI.CORAL))
	modal_body.add_child(UI.make_label("%s #%d suffered a %s (%s)." % [p.full_name, p.jersey_number, String(inj.injury_name), sev], 13, UI.TEXT, true))

	if sev == "Minor":
		var keep_b := UI.make_button("KEEP %s IN GAME (Minor penalty)" % p.last_name(), false, 38)
		keep_b.pressed.connect(func() -> void:
			modal_overlay.visible = false
			paused = false
			pause_btn.text = "PAUSE"
		)
		modal_body.add_child(keep_b)

	var bench_players := home_team.available_bench()
	for bp in bench_players:
		var p_ref: Player = bp
		var rep_b := UI.make_button("SUB IN #%d %s (%s · OVR %d)" % [bp.jersey_number, bp.last_name(), bp.position, bp.overall], true, 38)
		rep_b.pressed.connect(func() -> void: _perform_sub(agent_idx, p_ref))
		modal_body.add_child(rep_b)

	if bench_players.is_empty() and sev != "Minor":
		var cont_b := UI.make_button("CONTINUE", true, 38)
		cont_b.pressed.connect(func() -> void:
			modal_overlay.visible = false
			paused = false
			pause_btn.text = "PAUSE"
		)
		modal_body.add_child(cont_b)
	modal_overlay.visible = true
