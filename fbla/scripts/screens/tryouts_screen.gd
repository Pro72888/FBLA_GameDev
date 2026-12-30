extends Control

signal navigate_requested(screen_name: String)

const UI = preload("res://scripts/ui/ui_kit.gd")
const PArt = preload("res://scripts/components/player_art.gd")

const MIN_ROSTER := 8
const MAX_ROSTER := 11

const FIRST_NAMES := [
	"Jayden", "Malik", "Cole", "Devon", "Tyson", "Mateo", "Caleb", "Nolan",
	"Xavier", "Isaiah", "Carter", "Jordan", "Ethan", "Miles", "Dante", "Keon",
	"Liam", "Marcus", "Owen", "Noah", "Lucas", "Andre", "Bryce", "Tariq",
]
const LAST_NAMES := [
	"Reed", "Brooks", "Carter", "Mitchell", "Hayes", "Price", "Turner", "King",
	"Lawson", "Foster", "Wallace", "Gaines", "Ortiz", "Vance", "Mercer", "Ellis",
	"Bennett", "Morgan", "Pierce", "Holloway", "Webb", "Grant", "Flynn", "Cruz",
]

enum Stage { DAY1_INTRO, DAY1_SIM, DAY1_REVIEW, DAY2_INTRO, DAY2_SIM, DAY2_REVIEW, CONGRATS }

var stage: int = Stage.DAY1_INTRO
var candidates: Array[Dictionary] = [] # {player: Player, kept: bool, d1: Dict, d2: Dict, rec: String}
var rng := RandomNumberGenerator.new()

# UI refs
var day_badge: Label
var count_badge: Label
var coach_name_lbl: Label
var coach_text_lbl: Label
var coach_action_btn: Button
var list_vbox: VBoxContainer
var sim_bar_wrap: VBoxContainer
var sim_bar: ProgressBar
var sim_status_lbl: Label
var sim_progress := 0.0
var bottom_bar: HBoxContainer
var primary_btn: Button
var secondary_btn: Button
var content_scroll: ScrollContainer
var congrats_root: VBoxContainer
var dialogue_step := 0

func _ready() -> void:
	rng.randomize()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_generate_candidates()
	_build_ui()
	_refresh_view()

func _generate_candidates() -> void:
	candidates.clear()
	var lvl := GameSession.high_school_level
	var offset := GameSession.level_rating_offset(lvl)
	var min_age := 14 if lvl == "Frosh" else (15 if lvl == "JV" else 16)
	var max_age := 15 if lvl == "Frosh" else (17 if lvl == "JV" else 18)
	var pos_cycle := ["PG", "SG", "SF", "PF", "C"]
	var used_names: Array[String] = []

	for i in range(16):
		var full := ""
		for attempt in range(20):
			var fn: String = String(FIRST_NAMES[rng.randi_range(0, FIRST_NAMES.size() - 1)])
			var ln: String = String(LAST_NAMES[rng.randi_range(0, LAST_NAMES.size() - 1)])
			full = "%s %s" % [fn, ln]
			if not used_names.has(full):
				break
		used_names.append(full)

		var pos: String = pos_cycle[i % pos_cycle.size()]
		var age := rng.randi_range(min_age, max_age)
		# Give a realistic mix of standout starters, solid role players, and bubble hopefuls
		var tier_bonus := 5 if i < 5 else (0 if i < 11 else -6)
		var base_ovr := clampi(80 + offset + tier_bonus + rng.randi_range(-3, 3), 50, 92)
		var off := clampi(base_ovr + rng.randi_range(-6, 6), 48, 94)
		var def := clampi(base_ovr + rng.randi_range(-6, 6), 48, 94)
		var arch: String = String(Player.ARCHETYPES[rng.randi_range(0, Player.ARCHETYPES.size() - 1)])
		var pers: String = String(Player.PERSONALITIES[rng.randi_range(0, Player.PERSONALITIES.size() - 1)])
		var jersey := rng.randi_range(1, 55)
		var p := Player.new(
			"try_%02d_%d" % [i, rng.randi_range(100, 999)],
			full,
			pos,
			age,
			base_ovr,
			off,
			def,
			jersey,
			-1, -1, -1, "",
			arch,
			pers
		)
		candidates.append({
			"player": p,
			"kept": true,
			"eliminated_day1": false,
			"d1": {},
			"d2": {},
			"rec": "BUBBLE",
		})
	# Shuffle so top players aren't just the first 5 rows
	candidates.shuffle()

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = UI.INK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var body := UI.screen_body(self)

	# Header
	var hdr := UI.make_panel(UI.PANEL, UI.BORDER, 10)
	body.add_child(hdr)
	var hm := MarginContainer.new()
	for s in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		hm.add_theme_constant_override(s, 16)
	hdr.add_child(hm)
	var hr := HBoxContainer.new()
	hr.add_theme_constant_override("separation", 14)
	hm.add_child(hr)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 2)
	day_badge = UI.make_label("%s TRYOUTS  ·  DAY 1 OF 2" % GameSession.high_school_level.to_upper(), 11, UI.ACCENT, true)
	title_col.add_child(day_badge)
	title_col.add_child(UI.make_display_label("%s OPEN TRYOUTS" % GameSession.user_team.school_name.to_upper(), 24, UI.TEXT))
	hr.add_child(title_col)

	var count_box := UI.make_panel(UI.PANEL_ALT, UI.BORDER, 8)
	var cb := UI.panel_body(count_box, 10)
	count_badge = UI.make_label("KEEPING: 16 / 16", 12, UI.TEXT, true)
	cb.add_child(count_badge)
	hr.add_child(count_box)

	var quit_btn := UI.make_button("← MENU", false, 36)
	quit_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	quit_btn.custom_minimum_size = Vector2(92, 36)
	quit_btn.pressed.connect(func() -> void:
		AudioManager.play("click")
		navigate_requested.emit("Main Menu")
	)
	hr.add_child(quit_btn)

	# Coach Dialogue Card
	var coach_card := UI.make_panel(Color("#1D2029"), UI.ACCENT, 10)
	body.add_child(coach_card)
	var cm := MarginContainer.new()
	cm.add_theme_constant_override("margin_left", 18)
	cm.add_theme_constant_override("margin_right", 18)
	cm.add_theme_constant_override("margin_top", 12)
	cm.add_theme_constant_override("margin_bottom", 12)
	coach_card.add_child(cm)
	var cr := HBoxContainer.new()
	cr.add_theme_constant_override("separation", 14)
	cm.add_child(cr)

	var coach_icon := UI.make_panel(UI.ACCENT_DARK, UI.ACCENT, 8)
	coach_icon.custom_minimum_size = Vector2(56, 56)
	var ci_lbl := UI.make_display_label("HC", 22, UI.ACCENT)
	ci_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ci_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	coach_icon.add_child(ci_lbl)
	cr.add_child(coach_icon)

	var c_col := VBoxContainer.new()
	c_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c_col.add_theme_constant_override("separation", 4)
	coach_name_lbl = UI.make_label("HEAD COACH  ·  %s" % GameSession.user_team.name.to_upper(), 11, UI.ACCENT, true)
	c_col.add_child(coach_name_lbl)
	coach_text_lbl = UI.make_label("", 13, UI.TEXT)
	coach_text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c_col.add_child(coach_text_lbl)
	cr.add_child(c_col)

	coach_action_btn = UI.make_button("NEXT →", true, 36)
	coach_action_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	coach_action_btn.custom_minimum_size = Vector2(124, 36)
	coach_action_btn.visible = false
	coach_action_btn.pressed.connect(_advance_congrats_dialogue)
	cr.add_child(coach_action_btn)

	# Sim progress bar (shown cleanly during Day 1 / Day 2 simulation)
	sim_bar_wrap = VBoxContainer.new()
	sim_bar_wrap.add_theme_constant_override("separation", 6)
	sim_bar_wrap.visible = false
	sim_status_lbl = UI.make_label("Running tryout drills...", 12, UI.MUTED, true)
	sim_bar_wrap.add_child(sim_status_lbl)
	sim_bar = UI.make_stat_bar(0.0, 100.0, UI.ACCENT, 10)
	sim_bar_wrap.add_child(sim_bar)
	body.add_child(sim_bar_wrap)

	# Scrollable Candidate Evaluation List
	content_scroll = ScrollContainer.new()
	content_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(content_scroll)

	list_vbox = VBoxContainer.new()
	list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vbox.add_theme_constant_override("separation", 8)
	content_scroll.add_child(list_vbox)

	# Congratulations Roster Reveal (replaces list after finalizing)
	congrats_root = VBoxContainer.new()
	congrats_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	congrats_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	congrats_root.add_theme_constant_override("separation", 14)
	congrats_root.visible = false
	body.add_child(congrats_root)

	# Bottom action bar
	bottom_bar = HBoxContainer.new()
	bottom_bar.add_theme_constant_override("separation", 12)
	body.add_child(bottom_bar)

	secondary_btn = UI.make_button("AUTO-PICK RECOMMENDED", false, 44)
	secondary_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	secondary_btn.custom_minimum_size = Vector2(220, 44)
	secondary_btn.pressed.connect(_auto_pick_recommended)
	bottom_bar.add_child(secondary_btn)

	bottom_bar.add_spacer(false)

	primary_btn = UI.make_button("RUN DAY 1 DRILLS", true, 46)
	primary_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	primary_btn.custom_minimum_size = Vector2(260, 46)
	primary_btn.pressed.connect(_on_primary_pressed)
	bottom_bar.add_child(primary_btn)

func _process(delta: float) -> void:
	if stage == Stage.DAY1_SIM or stage == Stage.DAY2_SIM:
		sim_progress = minf(1.0, sim_progress + delta * 0.85)
		sim_bar.value = sim_progress * 100.0
		if stage == Stage.DAY1_SIM:
			sim_status_lbl.text = "Running shooting drills, ball-handling & 3-on-3... %d%%" % roundi(sim_progress * 100.0)
			if sim_progress >= 1.0:
				_compute_day_stats(1)
				stage = Stage.DAY1_REVIEW
				AudioManager.play("notify")
				_refresh_view()
		elif stage == Stage.DAY2_SIM:
			sim_status_lbl.text = "Simulating final 5-on-5 scrimmage... %d%%" % roundi(sim_progress * 100.0)
			if sim_progress >= 1.0:
				_compute_day_stats(2)
				stage = Stage.DAY2_REVIEW
				AudioManager.play("notify")
				_refresh_view()

func _compute_day_stats(day: int) -> void:
	var scores: Array[Dictionary] = []
	for i in range(candidates.size()):
		var c: Dictionary = candidates[i]
		if day == 2 and bool(c.eliminated_day1):
			continue
		var p: Player = c.player
		var off_f := float(p.offense) + rng.randf_range(-8.0, 10.0)
		var def_f := float(p.defense) + rng.randf_range(-8.0, 10.0)
		var hustle_f := float(p.stamina) + rng.randf_range(-10.0, 10.0)
		var pts := clampi(roundi((off_f - 52.0) * 0.48 + rng.randf_range(0.0, 6.0)), 2, 26)
		var ast := clampi(roundi((float(p.passing) - 52.0) * 0.19 + rng.randf_range(-1.0, 3.0)), 0, 10)
		var reb := clampi(roundi((float(p.rebounding) - 50.0) * 0.24 + rng.randf_range(-1.0, 3.0)), 0, 13)
		var total_score := off_f * 0.45 + def_f * 0.35 + hustle_f * 0.20
		var st := {
			"pts": pts,
			"ast": ast,
			"reb": reb,
			"def_grade": _to_grade(def_f),
			"hustle_grade": _to_grade(hustle_f),
			"score": total_score,
		}
		if day == 1:
			c["d1"] = st
		else:
			c["d2"] = st
		scores.append({"idx": i, "score": total_score})

	scores.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.score) > float(b.score))
	var keep_target := 12 if day == 1 else 10
	for rank in range(scores.size()):
		var ci := int(scores[rank].idx)
		var c: Dictionary = candidates[ci]
		if rank < keep_target - 2:
			c["rec"] = "KEEP"
			c["kept"] = true
		elif rank < keep_target + 1:
			c["rec"] = "BUBBLE"
			c["kept"] = (rank < keep_target)
		else:
			c["rec"] = "CUT"
			c["kept"] = false

func _to_grade(val: float) -> String:
	if val >= 84.0:
		return "A"
	if val >= 78.0:
		return "A-"
	if val >= 72.0:
		return "B+"
	if val >= 66.0:
		return "B"
	if val >= 60.0:
		return "C+"
	if val >= 54.0:
		return "C"
	return "D"

func _kept_count() -> int:
	var n := 0
	for c in candidates:
		if not bool(c.eliminated_day1) and bool(c.kept):
			n += 1
	return n

func _active_count() -> int:
	var n := 0
	for c in candidates:
		if not bool(c.eliminated_day1):
			n += 1
	return n

func _auto_pick_recommended() -> void:
	AudioManager.play("click")
	var scored: Array[Dictionary] = []
	for i in range(candidates.size()):
		var c: Dictionary = candidates[i]
		if bool(c.eliminated_day1):
			continue
		var d: Dictionary = c.d2 if stage == Stage.DAY2_REVIEW else c.d1
		scored.append({"idx": i, "score": float(d.get("score", 0.0))})
	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.score) > float(b.score))
	var target := 12 if stage == Stage.DAY1_REVIEW else 10
	for r in range(scored.size()):
		var idx := int(scored[r].idx)
		candidates[idx]["kept"] = (r < target)
	_refresh_list()
	_refresh_counts_and_buttons()

func _on_primary_pressed() -> void:
	AudioManager.play("click")
	match stage:
		Stage.DAY1_INTRO:
			stage = Stage.DAY1_SIM
			sim_progress = 0.0
			_refresh_view()
		Stage.DAY1_REVIEW:
			if _kept_count() < MIN_ROSTER:
				return
			for c in candidates:
				if not bool(c.kept):
					c["eliminated_day1"] = true
			stage = Stage.DAY2_INTRO
			_refresh_view()
		Stage.DAY2_INTRO:
			stage = Stage.DAY2_SIM
			sim_progress = 0.0
			_refresh_view()
		Stage.DAY2_REVIEW:
			var k := _kept_count()
			if k < MIN_ROSTER or k > MAX_ROSTER:
				return
			stage = Stage.CONGRATS
			dialogue_step = 0
			AudioManager.play("cheer")
			_refresh_view()
		Stage.CONGRATS:
			var chosen: Array[Player] = []
			for c in candidates:
				if not bool(c.eliminated_day1) and bool(c.kept):
					chosen.append(c.player as Player)
			# Sort starters best-first by overall so the best 5 naturally start
			chosen.sort_custom(func(a: Player, b: Player) -> bool: return a.overall > b.overall)
			GameSession.finalize_tryout_roster(chosen)
			navigate_requested.emit("Dashboard")

func _advance_congrats_dialogue() -> void:
	AudioManager.play("click")
	dialogue_step += 1
	var lines := _congrats_lines()
	if dialogue_step >= lines.size():
		dialogue_step = lines.size() - 1
		coach_action_btn.visible = false
		primary_btn.disabled = false
		AudioManager.play("notify")
	else:
		coach_text_lbl.text = lines[dialogue_step]
		if dialogue_step == lines.size() - 1:
			coach_action_btn.text = "BREAK HUDDLE!"
		# Subtle cheer pop on the team cards
		for ch in congrats_root.get_children():
			if ch is Control:
				var tw := create_tween()
				tw.tween_property(ch, "modulate:a", 0.78, 0.08)
				tw.tween_property(ch, "modulate:a", 1.0, 0.16)

func _congrats_lines() -> Array[String]:
	var lvl := GameSession.high_school_level
	var mascot := GameSession.user_team.mascot.to_upper()
	var kept := _kept_count()
	return [
		"\"Alright everyone, bring it in! If you're standing here right now — congratulations. All %d of you earned a spot on the %s %s team!\"" % [kept, lvl, GameSession.user_team.name],
		"\"We have an 8-game regular season ahead, then all 16 schools enter the Championship Bracket. Listen to the play calls, defend together, and we can win it all.\"",
		"\"Hands in the middle! On three — 1, 2, 3... %s!\"" % mascot,
	]

func _refresh_view() -> void:
	var is_sim := (stage == Stage.DAY1_SIM or stage == Stage.DAY2_SIM)
	var is_congrats := (stage == Stage.CONGRATS)
	sim_bar_wrap.visible = is_sim
	content_scroll.visible = not is_congrats
	congrats_root.visible = is_congrats
	coach_action_btn.visible = is_congrats and dialogue_step < 2

	match stage:
		Stage.DAY1_INTRO:
			day_badge.text = "%s TRYOUTS  ·  DAY 1 OF 2  ·  OPEN GYM" % GameSession.high_school_level.to_upper()
			coach_text_lbl.text = "\"Welcome to Day 1 of %s tryouts! We have 16 players competing for 8 to 11 roster spots. Let's run drills and see who shows up.\"" % GameSession.high_school_level
		Stage.DAY1_SIM:
			day_badge.text = "%s TRYOUTS  ·  DAY 1 IN PROGRESS" % GameSession.high_school_level.to_upper()
			coach_text_lbl.text = "\"Good energy out there! Move your feet, talk on defense, and run the floor.\""
		Stage.DAY1_REVIEW:
			day_badge.text = "%s TRYOUTS  ·  END OF DAY 1 REPORT" % GameSession.high_school_level.to_upper()
			coach_text_lbl.text = "\"Here's how everyone performed on Day 1. Mark who you want to KEEP for Day 2 scrimmages and who to CUT (keep at least %d).\"" % MIN_ROSTER
		Stage.DAY2_INTRO:
			day_badge.text = "%s TRYOUTS  ·  DAY 2 OF 2  ·  FINAL SCRIMMAGE" % GameSession.high_school_level.to_upper()
			coach_text_lbl.text = "\"Welcome back for Day 2! %d players survived the first cut. Today's 5-on-5 scrimmage decides our final roster of 8 to 11 players.\"" % _active_count()
		Stage.DAY2_SIM:
			day_badge.text = "%s TRYOUTS  ·  DAY 2 SCRIMMAGE" % GameSession.high_school_level.to_upper()
			coach_text_lbl.text = "\"Play smart basketball — look for open teammates and contest every shot!\""
		Stage.DAY2_REVIEW:
			day_badge.text = "%s TRYOUTS  ·  FINAL ROSTER DECISIONS" % GameSession.high_school_level.to_upper()
			coach_text_lbl.text = "\"Day 2 is in the books. Pick between %d and %d players for your final roster. Once you're ready, we'll bring the team together.\"" % [MIN_ROSTER, MAX_ROSTER]
		Stage.CONGRATS:
			day_badge.text = "%s ROSTER COMPLETE  ·  CONGRATULATIONS!" % GameSession.high_school_level.to_upper()
			var lines := _congrats_lines()
			coach_text_lbl.text = lines[dialogue_step]
			coach_action_btn.text = "NEXT →"
			_build_congrats_roster()

	if not is_congrats:
		_refresh_list()
	_refresh_counts_and_buttons()

func _refresh_counts_and_buttons() -> void:
	var kept := _kept_count()
	var active := _active_count()
	match stage:
		Stage.DAY1_INTRO, Stage.DAY1_SIM:
			count_badge.text = "CANDIDATES: %d" % active
			count_badge.add_theme_color_override("font_color", UI.TEXT)
			secondary_btn.visible = false
			primary_btn.text = "RUN DAY 1 DRILLS"
			primary_btn.disabled = (stage == Stage.DAY1_SIM)
		Stage.DAY1_REVIEW:
			count_badge.text = "ADVANCING TO DAY 2: %d / %d (MIN %d)" % [kept, active, MIN_ROSTER]
			count_badge.add_theme_color_override("font_color", UI.SUCCESS if kept >= MIN_ROSTER else UI.CORAL)
			secondary_btn.visible = true
			primary_btn.text = "START DAY 2 →"
			primary_btn.disabled = (kept < MIN_ROSTER)
		Stage.DAY2_INTRO, Stage.DAY2_SIM:
			count_badge.text = "DAY 2 PLAYERS: %d" % active
			count_badge.add_theme_color_override("font_color", UI.TEXT)
			secondary_btn.visible = false
			primary_btn.text = "RUN DAY 2 SCRIMMAGE"
			primary_btn.disabled = (stage == Stage.DAY2_SIM)
		Stage.DAY2_REVIEW:
			var valid := kept >= MIN_ROSTER and kept <= MAX_ROSTER
			count_badge.text = "FINAL ROSTER: %d / %d (MIN %d)" % [kept, MAX_ROSTER, MIN_ROSTER]
			count_badge.add_theme_color_override("font_color", UI.SUCCESS if valid else UI.CORAL)
			secondary_btn.visible = true
			primary_btn.text = "FINALIZE ROSTER (%d)" % kept
			primary_btn.disabled = not valid
		Stage.CONGRATS:
			count_badge.text = "ROSTER LOCKED: %d PLAYERS" % kept
			count_badge.add_theme_color_override("font_color", UI.ACCENT)
			secondary_btn.visible = false
			primary_btn.text = "START SEASON →"
			primary_btn.disabled = false

func _refresh_list() -> void:
	for ch in list_vbox.get_children():
		ch.queue_free()

	var show_d1 := (stage == Stage.DAY1_REVIEW or stage == Stage.DAY2_INTRO or stage == Stage.DAY2_SIM or stage == Stage.DAY2_REVIEW)
	var show_d2 := (stage == Stage.DAY2_REVIEW)
	var allow_toggle := (stage == Stage.DAY1_REVIEW or stage == Stage.DAY2_REVIEW)

	for i in range(candidates.size()):
		var c: Dictionary = candidates[i]
		if bool(c.eliminated_day1):
			continue
		var p: Player = c.player
		var kept := bool(c.kept)
		var card := UI.make_panel(
			Color("#1F232C") if (kept or not allow_toggle) else Color("#15161A"),
			UI.SUCCESS.darkened(0.25) if (allow_toggle and kept) else (UI.BORDER if kept else Color("#3A2424")),
			9
		)
		if allow_toggle and not kept:
			card.modulate.a = 0.72
		var cm := MarginContainer.new()
		cm.add_theme_constant_override("margin_left", 12)
		cm.add_theme_constant_override("margin_right", 12)
		cm.add_theme_constant_override("margin_top", 8)
		cm.add_theme_constant_override("margin_bottom", 8)
		card.add_child(cm)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		cm.add_child(row)

		# Small portrait
		var portrait := Control.new()
		portrait.custom_minimum_size = Vector2(46, 46)
		var p_ref: Player = p
		portrait.draw.connect(func() -> void:
			PArt.draw_portrait(portrait, Rect2(Vector2.ZERO, portrait.size), p_ref, true, UI.ACCENT, UI.TEXT)
		)
		row.add_child(portrait)

		# Player identity
		var info := VBoxContainer.new()
		info.custom_minimum_size = Vector2(185, 0)
		info.add_theme_constant_override("separation", 1)
		info.add_child(UI.make_label("%s  ·  %s" % [p.full_name, p.position], 13, UI.TEXT, true))
		info.add_child(UI.make_label("%s · %s · OVR %d" % [p.year_label, p.archetype, p.overall], 10, UI.MUTED))
		row.add_child(info)

		# Stats columns
		var stats_row := HBoxContainer.new()
		stats_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stats_row.add_theme_constant_override("separation", 14)
		row.add_child(stats_row)

		if show_d1 and not (c.d1 as Dictionary).is_empty():
			var d1: Dictionary = c.d1
			stats_row.add_child(_stat_chip("DAY 1", "%d PTS · %d AST · %d REB" % [int(d1.pts), int(d1.ast), int(d1.reb)], "DEF %s · HUS %s" % [String(d1.def_grade), String(d1.hustle_grade)]))
		if show_d2 and not (c.d2 as Dictionary).is_empty():
			var d2: Dictionary = c.d2
			stats_row.add_child(_stat_chip("DAY 2", "%d PTS · %d AST · %d REB" % [int(d2.pts), int(d2.ast), int(d2.reb)], "DEF %s · HUS %s" % [String(d2.def_grade), String(d2.hustle_grade)]))
		if not show_d1:
			stats_row.add_child(_stat_chip("RATINGS", "SHT %d · PAS %d · DEF %d" % [p.shooting, p.passing, p.defense], "HT %s · STM %d" % [p.height_formatted(), p.stamina]))

		# Coach recommendation pill
		if allow_toggle:
			var rec := String(c.rec)
			var r_bg := Color("#163322") if rec == "KEEP" else (Color("#332912") if rec == "BUBBLE" else Color("#33181A"))
			var r_fg := UI.SUCCESS if rec == "KEEP" else (UI.GOLD if rec == "BUBBLE" else UI.CORAL)
			var r_pill := UI.make_pill("REC: " + rec, r_bg, r_fg, 10)
			r_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(r_pill)

			var idx := i
			var keep_btn := UI.make_button("KEEP" if kept else "CUT", kept, 34)
			keep_btn.custom_minimum_size = Vector2(88, 34)
			keep_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
			if not kept:
				keep_btn.add_theme_stylebox_override("normal", UI._button_style(Color("#3A1A1D"), UI.CORAL, 1, false))
			keep_btn.pressed.connect(func() -> void:
				AudioManager.play("click")
				candidates[idx]["kept"] = not bool(candidates[idx]["kept"])
				_refresh_list()
				_refresh_counts_and_buttons()
			)
			row.add_child(keep_btn)

		list_vbox.add_child(card)

func _stat_chip(title: String, line1: String, line2: String) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	v.add_child(UI.make_label(title, 9, UI.ACCENT, true))
	v.add_child(UI.make_label(line1, 11, UI.TEXT, true))
	v.add_child(UI.make_label(line2, 10, UI.MUTED))
	return v

func _build_congrats_roster() -> void:
	for ch in congrats_root.get_children():
		ch.queue_free()

	var banner := UI.make_panel(UI.ACCENT_DARK, UI.ACCENT, 10)
	var bm := MarginContainer.new()
	for s in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		bm.add_theme_constant_override(s, 14)
	banner.add_child(bm)
	var bl := UI.make_display_label("CONGRATULATIONS — WELCOME TO THE %s %s!" % [GameSession.high_school_level.to_upper(), GameSession.user_team.mascot.to_upper()], 22, UI.TEXT)
	bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bm.add_child(bl)
	congrats_root.add_child(banner)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	congrats_root.add_child(scroll)

	var grid := GridContainer.new()
	grid.columns = 4
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(grid)

	var kept_players: Array[Player] = []
	for c in candidates:
		if not bool(c.eliminated_day1) and bool(c.kept):
			kept_players.append(c.player as Player)
	kept_players.sort_custom(func(a: Player, b: Player) -> bool: return a.overall > b.overall)

	for i in range(kept_players.size()):
		var p: Player = kept_players[i]
		var card := UI.make_panel(UI.PANEL, UI.ACCENT if i < 5 else UI.BORDER, 10)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.modulate.a = 0.0
		var cb := UI.panel_body(card, 12)
		cb.add_theme_constant_override("separation", 6)

		var port := Control.new()
		port.custom_minimum_size = Vector2(0, 82)
		var p_ref: Player = p
		port.draw.connect(func() -> void:
			PArt.draw_portrait(port, Rect2(Vector2.ZERO, port.size), p_ref, true, UI.ACCENT, UI.TEXT)
		)
		cb.add_child(port)

		var role_txt := "STARTER" if i < 5 else ("6TH MAN" if i == 5 else "BENCH")
		cb.add_child(UI.make_label("%s  ·  %s" % [role_txt, p.position], 10, UI.ACCENT if i < 5 else UI.MUTED, true))
		cb.add_child(UI.make_label(p.full_name, 13, UI.TEXT, true))
		cb.add_child(UI.make_label("%s  ·  OVR %d" % [p.year_label, p.overall], 11, UI.MUTED))
		grid.add_child(card)

		# Neat staggered fade-in for each new teammate
		var tw := create_tween()
		tw.tween_interval(0.06 * float(i))
		tw.tween_property(card, "modulate:a", 1.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
