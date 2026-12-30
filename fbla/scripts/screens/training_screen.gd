extends Control

signal navigate_requested(screen_name: String)

const UI = preload("res://scripts/ui/ui_kit.gd")
const Art = preload("res://scripts/components/court_art.gd")
const PArt = preload("res://scripts/components/player_art.gd")

var team: Team
var standalone_mode: bool = false
var selected_ids: Array[String] = []
var active_practice_ids: Array[String] = []
var skipped_tired_names: Array[String] = []
var selected_cat: String = "shooting"
var selected_intensity: String = "Normal"

var tp_label: Label
var preview_label: Label
var roster_list: VBoxContainer
var cat_buttons: Dictionary = {}
var int_buttons: Dictionary = {}
var start_btn: Button
var practice_canvas: Control
var results_box: VBoxContainer

var practice_active := false
var practice_timer := 0.0
var practice_duration := 1.65
var anim_time := 0.0

func _ready() -> void:
	team = GameSession.user_team
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not team.roster.is_empty():
		selected_ids.append(team.roster[0].id)
	_build_ui()
	_refresh_preview()

func _process(delta: float) -> void:
	anim_time += delta
	if practice_active:
		practice_timer += delta
		if practice_timer >= practice_duration:
			practice_active = false
			_finish_training()
	if practice_canvas != null:
		practice_canvas.queue_redraw()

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
	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 14)
	var hm := MarginContainer.new()
	for s in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		hm.add_theme_constant_override(s, 16)
	hdr.add_child(hm)
	hm.add_child(hrow)

	var tcol := VBoxContainer.new()
	tcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tcol.add_child(UI.make_label("TRAINING CENTER  ·  PLAYER DEVELOPMENT", 11, UI.ACCENT, true))
	tcol.add_child(UI.make_display_label("PRACTICE FACILITY", 26, UI.TEXT))
	hrow.add_child(tcol)

	tp_label = UI.make_display_label("TP: %d" % GameSession.training_points, 22, UI.GOLD)
	hrow.add_child(tp_label)

	if standalone_mode:
		var back_btn := UI.make_button("← MENU", false, 40)
		back_btn.custom_minimum_size = Vector2(104, 40)
		back_btn.pressed.connect(func() -> void:
			AudioManager.play("click")
			navigate_requested.emit("Main Menu")
		)
		hrow.add_child(back_btn)

	# Main 3-column split inside a ScrollContainer so nothing is ever cut off
	var main_scroll := ScrollContainer.new()
	main_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	main_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	body.add_child(main_scroll)

	var split := HBoxContainer.new()
	split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 14)
	main_scroll.add_child(split)

	# Col 1: Roster selection
	var roster_panel := UI.make_panel(UI.PANEL, UI.BORDER, 12)
	roster_panel.custom_minimum_size = Vector2(280, 0)
	split.add_child(roster_panel)
	var r_body := UI.panel_body(roster_panel, 14)
	var r_top := HBoxContainer.new()
	r_top.add_child(UI.make_label("SELECT PLAYERS", 12, UI.ACCENT, true))
	r_top.add_spacer(false)
	var all_btn := UI.make_button("ALL 5", false, 28)
	all_btn.custom_minimum_size = Vector2(64, 28)
	all_btn.pressed.connect(func() -> void:
		selected_ids.clear()
		for i in range(mini(5, team.roster.size())):
			if team.roster[i].is_available():
				selected_ids.append(team.roster[i].id)
		_populate_roster()
		_refresh_preview()
	)
	r_top.add_child(all_btn)
	r_body.add_child(r_top)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	r_body.add_child(scroll)
	roster_list = VBoxContainer.new()
	roster_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	roster_list.add_theme_constant_override("separation", 6)
	scroll.add_child(roster_list)
	_populate_roster()

	# Col 2: Category & Intensity (scrollable)
	var drill_panel := UI.make_panel(UI.PANEL, UI.BORDER, 12)
	drill_panel.custom_minimum_size = Vector2(300, 0)
	drill_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_child(drill_panel)
	var drill_scroll := ScrollContainer.new()
	drill_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	drill_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	drill_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	drill_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	drill_panel.add_child(drill_scroll)
	var dm := MarginContainer.new()
	dm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for s in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		dm.add_theme_constant_override(s, 14)
	drill_scroll.add_child(dm)
	var d_body := VBoxContainer.new()
	d_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_body.add_theme_constant_override("separation", 8)
	dm.add_child(d_body)
	d_body.add_child(UI.make_label("TRAINING CATEGORY", 12, UI.ACCENT, true))

	for c in TrainingManager.CATEGORIES:
		var cid := String(c.id)
		var btn := UI.make_button(String(c.name), cid == selected_cat, 36)
		btn.pressed.connect(func() -> void:
			AudioManager.play("click")
			selected_cat = cid
			_refresh_buttons()
			_refresh_preview()
		)
		d_body.add_child(btn)
		cat_buttons[cid] = btn

	d_body.add_child(UI.make_label("INTENSITY", 12, UI.ACCENT, true))
	var int_row := HBoxContainer.new()
	int_row.add_theme_constant_override("separation", 8)
	d_body.add_child(int_row)
	for iname: String in ["Light", "Normal", "Intensive"]:
		var btn := UI.make_button(iname.to_upper(), iname == selected_intensity, 36)
		btn.pressed.connect(func() -> void:
			AudioManager.play("click")
			selected_intensity = iname
			_refresh_buttons()
			_refresh_preview()
		)
		int_row.add_child(btn)
		int_buttons[iname] = btn

	preview_label = UI.make_label("", 12, UI.MUTED)
	preview_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_body.add_child(preview_label)

	d_body.add_spacer(false)
	start_btn = UI.make_button("▶  START PRACTICE", true, 48)
	start_btn.pressed.connect(_start_practice)
	d_body.add_child(start_btn)

	# Col 3: Animated Practice Court + Results
	var right_col := VBoxContainer.new()
	right_col.custom_minimum_size = Vector2(380, 0)
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 12)
	split.add_child(right_col)

	var court_panel := UI.make_panel(Color("#14171E"), UI.BORDER, 12)
	court_panel.custom_minimum_size = Vector2(0, 230)
	right_col.add_child(court_panel)
	practice_canvas = Control.new()
	practice_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	practice_canvas.draw.connect(_on_practice_draw)
	court_panel.add_child(practice_canvas)

	var res_panel := UI.make_panel(UI.PANEL, UI.BORDER, 12)
	res_panel.custom_minimum_size = Vector2(0, 200)
	res_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.add_child(res_panel)
	var res_scroll := ScrollContainer.new()
	res_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	res_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	res_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	res_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	res_panel.add_child(res_scroll)
	var rm := MarginContainer.new()
	rm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for s in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		rm.add_theme_constant_override(s, 14)
	res_scroll.add_child(rm)
	results_box = VBoxContainer.new()
	results_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	results_box.add_theme_constant_override("separation", 8)
	rm.add_child(results_box)
	results_box.add_child(UI.make_label("TRAINING RESULTS", 12, UI.ACCENT, true))
	results_box.add_child(UI.make_label("Select players, pick a drill & intensity, then run practice.", 12, UI.MUTED))

func _populate_roster() -> void:
	for ch in roster_list.get_children():
		ch.queue_free()
	for p in team.roster:
		var is_sel := selected_ids.has(p.id)
		var card := UI.make_panel(UI.ACCENT_DARK if is_sel else UI.PANEL_ALT, UI.ACCENT if is_sel else UI.BORDER, 8)
		roster_list.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var cm := MarginContainer.new()
		for s in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
			cm.add_theme_constant_override(s, 8)
		card.add_child(cm)
		cm.add_child(row)

		var port := Control.new()
		port.custom_minimum_size = Vector2(36, 40)
		port.draw.connect(func() -> void: PArt.draw_portrait(port, Rect2(Vector2.ZERO, port.size), p, true))
		row.add_child(port)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var status := p.short_name() if p.is_available() else "%s (INJ)" % p.short_name()
		info.add_child(UI.make_label("#%d %s" % [p.jersey_number, status], 12, UI.TEXT if p.is_available() else UI.CORAL, true))
		var energy := roundi(100.0 - p.fatigue)
		info.add_child(UI.make_label("%s · OVR %d · ENG %d%%" % [p.position, p.overall, energy], 10, UI.CORAL if energy < 20 else UI.MUTED))
		row.add_child(info)

		var btn := Button.new()
		btn.flat = true
		btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.disabled = not p.is_available()
		btn.pressed.connect(func() -> void:
			AudioManager.play("click")
			if selected_ids.has(p.id):
				selected_ids.erase(p.id)
			else:
				selected_ids.append(p.id)
			_populate_roster()
			_refresh_preview()
		)
		card.add_child(btn)

func _refresh_buttons() -> void:
	for cid in cat_buttons:
		var b: Button = cat_buttons[cid]
		var on: bool = (String(cid) == selected_cat)
		b.add_theme_stylebox_override("normal", UI._button_style(UI.ACCENT if on else UI.PANEL_ALT, UI.ACCENT_BRIGHT if on else UI.BORDER, 0, on))
	for iname in int_buttons:
		var b: Button = int_buttons[iname]
		var on: bool = (String(iname) == selected_intensity)
		b.add_theme_stylebox_override("normal", UI._button_style(UI.ACCENT if on else UI.PANEL_ALT, UI.ACCENT_BRIGHT if on else UI.BORDER, 0, on))

func _required_fatigue() -> float:
	var cfg: Dictionary = TrainingManager.INTENSITIES.get(selected_intensity, TrainingManager.INTENSITIES["Normal"])
	var base := float(cfg.fatigue)
	if selected_cat == "stamina":
		return base * 0.45
	if selected_cat == "chemistry":
		return base * 0.75
	return base

func _refresh_preview() -> void:
	var cfg: Dictionary = TrainingManager.INTENSITIES.get(selected_intensity, TrainingManager.INTENSITIES["Normal"])
	var info := TrainingManager.get_category_info(selected_cat)
	var cost := int(cfg.tp_cost)
	var req_fat := _required_fatigue()
	tp_label.text = "TP: %d" % GameSession.training_points
	preview_label.text = "%s\nCost: %d TP  ·  Energy Needed: %.0f%%\nSelected: %d player(s)" % [
		String(info.desc), cost, req_fat, selected_ids.size()
	]
	start_btn.disabled = practice_active or selected_ids.is_empty() or GameSession.training_points < cost

func _start_practice() -> void:
	var cfg: Dictionary = TrainingManager.INTENSITIES.get(selected_intensity, TrainingManager.INTENSITIES["Normal"])
	var cost := int(cfg.tp_cost)
	if GameSession.training_points < cost or selected_ids.is_empty():
		return
	var req_fat := _required_fatigue()
	active_practice_ids.clear()
	skipped_tired_names.clear()
	for pid in selected_ids:
		var p := team.get_player_by_id(pid)
		if p == null:
			continue
		if (100.0 - p.fatigue) < req_fat:
			skipped_tired_names.append("%s (%d%%)" % [p.short_name(), roundi(100.0 - p.fatigue)])
		else:
			active_practice_ids.append(pid)
	if active_practice_ids.is_empty():
		AudioManager.play("rim")
		_show_energy_warning(skipped_tired_names, req_fat)
		return
	AudioManager.play("dribble")
	GameSession.training_points -= cost
	practice_active = true
	practice_timer = 0.0
	start_btn.disabled = true
	_refresh_preview()

func _show_energy_warning(tired_names: Array[String], req_fat: float) -> void:
	for ch in results_box.get_children():
		ch.queue_free()
	results_box.add_child(UI.make_label("NOT ENOUGH ENERGY!", 13, UI.CORAL, true))
	var msg := UI.make_label(
		"%s do not have enough energy (need %.0f%% energy for %s training). Choose Light intensity or rest them first!" % [
			", ".join(tired_names), req_fat, selected_intensity
		],
		12,
		UI.TEXT
	)
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	results_box.add_child(msg)

func _finish_training() -> void:
	var players: Array[Player] = []
	for pid in active_practice_ids:
		var p := team.get_player_by_id(pid)
		if p != null:
			players.append(p)
	var res := TrainingManager.run_training(team, players, selected_cat, selected_intensity)
	AudioManager.play("notify")
	_populate_roster()
	_refresh_preview()
	_show_results(res)

func _show_results(res: Array[Dictionary]) -> void:
	for ch in results_box.get_children():
		ch.queue_free()
	results_box.add_child(UI.make_label("PRACTICE COMPLETE  ·  %d PLAYER(S)" % res.size(), 12, UI.SUCCESS, true))
	if not skipped_tired_names.is_empty():
		var skip_lbl := UI.make_label("Skipped (not enough energy): " + ", ".join(skipped_tired_names), 11, UI.CORAL, true)
		skip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		results_box.add_child(skip_lbl)
	for r in res:
		var p: Player = r.player
		var row_panel := UI.make_panel(UI.PANEL_ALT, UI.BORDER, 8)
		results_box.add_child(row_panel)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var m := MarginContainer.new()
		for s in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
			m.add_theme_constant_override(s, 8)
		row_panel.add_child(m)
		m.add_child(row)

		var port := Control.new()
		port.custom_minimum_size = Vector2(40, 44)
		port.draw.connect(func() -> void: PArt.draw_portrait(port, Rect2(Vector2.ZERO, port.size), p, true))
		row.add_child(port)

		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var gain := int(r.after_val) - int(r.before_val)
		col.add_child(UI.make_label("%s  ·  %s: %d → %d (+%d)" % [p.full_name, String(r.attr_name), int(r.before_val), int(r.after_val), gain], 12, UI.TEXT, true))
		col.add_child(UI.make_label("OVR %d → %d   ·   Fatigue %.0f%%   ·   Morale %.0f" % [int(r.ovr_before), int(r.ovr_after), float(r.fatigue_after), float(r.morale_after)], 10, UI.MUTED))
		var bar := ProgressBar.new()
		bar.max_value = 99
		bar.value = int(r.before_val)
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 6)
		col.add_child(bar)
		var tw := create_tween()
		tw.tween_property(bar, "value", float(r.after_val), 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		row.add_child(col)

func _on_practice_draw() -> void:
	var vs := practice_canvas.size
	var rect := Rect2(14, 14, vs.x - 28, vs.y - 28)
	Art.draw_court_outline(practice_canvas, rect, Color(1, 1, 1, 0.42), UI.ACCENT, 1.0, 2.0, true, Color("#1A1D24"))
	var info := TrainingManager.get_category_info(selected_cat)
	var anim_kind := String(info.anim)
	var font := UI.font_bold()

	var count := mini(5, selected_ids.size())
	var hoop := Vector2(rect.position.x + rect.size.x * 0.92, rect.get_center().y)
	for i in range(count):
		var p := team.get_player_by_id(selected_ids[i])
		if p == null:
			continue
		var phase_t := anim_time * (3.2 if practice_active else 1.2) + float(i) * 1.1
		var pos := rect.get_center() + Vector2(-rect.size.x * 0.12, (float(i) - float(count - 1) * 0.5) * 34.0)
		var state := "idle"
		var facing := 0.0
		if practice_active:
			match anim_kind:
				"shooting":
					pos = Vector2(rect.position.x + rect.size.x * 0.65, rect.position.y + rect.size.y * (0.2 + 0.15 * float(i)))
					state = "shoot" if sin(phase_t) > 0.3 else "dribble"
					facing = (hoop - pos).angle()
				"defense":
					pos.x += sin(phase_t * 2.0) * 35.0
					pos.y += cos(phase_t * 1.5) * 18.0
					state = "defend"
					facing = 0.0
				"conditioning":
					var ang := phase_t * 0.8 + float(i) * 0.5
					pos = rect.get_center() + Vector2(cos(ang) * rect.size.x * 0.34, sin(ang) * rect.size.y * 0.34)
					state = "run"
					facing = ang + PI * 0.5
				_:
					var ang := float(i) * (TAU / maxf(1.0, float(count))) + (phase_t * 0.2 if anim_kind == "team" else 0.0)
					pos = rect.get_center() + Vector2(cos(ang) * 70.0, sin(ang) * 52.0)
					state = "dribble"
					facing = (rect.get_center() - pos).angle()
		PArt.draw_court_player(practice_canvas, pos, 13.0, p, true, facing, phase_t * 2.0, i == 0, state, font, anim_time)

	if practice_active:
		var bt := fmod(anim_time * 2.2, 1.0)
		var bpos := Vector2(rect.position.x + rect.size.x * 0.65, rect.get_center().y).lerp(hoop, bt)
		bpos.y -= sin(bt * PI) * 36.0
		Art.draw_basketball(practice_canvas, bpos, 7.0, Vector2.ONE, anim_time * 6.0, 0.3)
