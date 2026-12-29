extends Control

signal loading_finished()

const UI = preload("res://scripts/ui/ui_kit.gd")
const Art = preload("res://scripts/components/court_art.gd")

const TOTAL_DURATION := 5.2
const STATUS_STEPS := [
	[0.0, "WARMING UP THE HARDWOOD..."],
	[0.28, "LOADING HIGH SCHOOL ROSTERS..."],
	[0.54, "SYNCING PLAYBOOK & STRATEGIES..."],
	[0.80, "ARENA LIGHTS ON — TIP-OFF READY"],
]

var elapsed := 0.0
var finished := false
var exiting := false

# Ball physics state
var ball_y := -120.0
var ball_vy := 0.0
var ball_rot := 0.0
var ball_stretch := Vector2.ONE
var ball_alpha := 1.0
var ball_glow := 0.0
var ball_shift_y := 0.0
var bounce_count := 0
var floor_y := 0.0
var particles: Array[Dictionary] = []
var shockwaves: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()

# Sequence flags
var logo_alpha := 0.0
var logo_scale := 0.62
var court_progress := 0.0
var tagline_alpha := 0.0
var tagline_offset := 18.0
var bar_alpha := 0.0
var load_progress := 0.0
var status_text := "WARMING UP THE HARDWOOD..."
var flash_alpha := 0.0

var canvas: Control
var title_holder: VBoxContainer
var crown_canvas: Control
var logo_label: Label
var logo_accent: ColorRect
var tagline_label: Label
var footer_holder: VBoxContainer
var progress_bar: ProgressBar
var progress_pct: Label
var status_label: Label
var bar_glint: ColorRect
var skip_label: Label

func _ready() -> void:
	rng.randomize()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	_reset_ball()
	AudioManager.play_menu_music()

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#090A0D")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	# Full-screen custom canvas for basketball, particles, shockwaves, court outline & spotlights
	canvas = Control.new()
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.draw.connect(_on_canvas_draw)
	add_child(canvas)

	# Center branding stack (fades & scales in after bounces)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	title_holder = VBoxContainer.new()
	title_holder.alignment = BoxContainer.ALIGNMENT_CENTER
	title_holder.add_theme_constant_override("separation", 6)
	title_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_holder.modulate.a = 0.0
	center.add_child(title_holder)

	crown_canvas = Control.new()
	crown_canvas.custom_minimum_size = Vector2(180, 56)
	crown_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crown_canvas.draw.connect(func() -> void:
		Art.draw_crown_emblem(crown_canvas, crown_canvas.size * 0.5 + Vector2(0, 6), 88.0, UI.ACCENT, 1.0)
	)
	title_holder.add_child(crown_canvas)

	# Two-tone bold display wordmark: COURT (white) + KINGZ (electric orange)
	var word_row := HBoxContainer.new()
	word_row.alignment = BoxContainer.ALIGNMENT_CENTER
	word_row.add_theme_constant_override("separation", 18)
	word_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_holder.add_child(word_row)

	var court_lbl := UI.make_display_label("COURT", 78, UI.TEXT)
	court_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.65))
	court_lbl.add_theme_constant_override("shadow_offset_y", 5)
	word_row.add_child(court_lbl)

	var kingz_lbl := UI.make_display_label("KINGZ", 78, UI.ACCENT)
	kingz_lbl.add_theme_color_override("font_shadow_color", Color(1.0, 0.42, 0.0, 0.45))
	kingz_lbl.add_theme_constant_override("shadow_offset_y", 0)
	kingz_lbl.add_theme_constant_override("shadow_outline_size", 10)
	word_row.add_child(kingz_lbl)

	logo_accent = ColorRect.new()
	logo_accent.custom_minimum_size = Vector2(280, 4)
	logo_accent.color = UI.ACCENT
	logo_accent.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	logo_accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_holder.add_child(logo_accent)

	tagline_label = UI.make_label("BUILD YOUR LEGACY.", 18, UI.TEXT, true)
	tagline_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tagline_label.modulate.a = 0.0
	tagline_label.add_theme_constant_override("outline_size", 0)
	title_holder.add_child(tagline_label)

	# Spacer so title sits slightly above center and leaves space for the court graphic underneath
	var court_spacer := Control.new()
	court_spacer.custom_minimum_size = Vector2(0, 155)
	court_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_holder.add_child(court_spacer)

	# Bottom animated loading bar
	footer_holder = VBoxContainer.new()
	footer_holder.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	footer_holder.offset_left = 180
	footer_holder.offset_right = -180
	footer_holder.offset_top = -102
	footer_holder.offset_bottom = -38
	footer_holder.add_theme_constant_override("separation", 8)
	footer_holder.modulate.a = 0.0
	footer_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(footer_holder)

	var bar_info := HBoxContainer.new()
	bar_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer_holder.add_child(bar_info)

	status_label = UI.make_label(status_text, 12, UI.MUTED, true)
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_info.add_child(status_label)

	progress_pct = UI.make_label("0%", 12, UI.ACCENT, true)
	bar_info.add_child(progress_pct)

	var bar_wrap := Control.new()
	bar_wrap.custom_minimum_size = Vector2(0, 10)
	bar_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer_holder.add_child(bar_wrap)

	progress_bar = ProgressBar.new()
	progress_bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	progress_bar.min_value = 0.0
	progress_bar.max_value = 100.0
	progress_bar.value = 0.0
	progress_bar.show_percentage = false
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color("#1F222B")
	bar_bg.border_color = Color("#343947")
	bar_bg.set_border_width_all(1)
	bar_bg.set_corner_radius_all(5)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = UI.ACCENT
	bar_fill.set_corner_radius_all(5)
	bar_fill.shadow_color = UI.ACCENT_GLOW
	bar_fill.shadow_size = 10
	bar_fill.shadow_offset = Vector2.ZERO
	progress_bar.add_theme_stylebox_override("background", bar_bg)
	progress_bar.add_theme_stylebox_override("fill", bar_fill)
	bar_wrap.add_child(progress_bar)

	bar_glint = ColorRect.new()
	bar_glint.color = Color(1.0, 0.92, 0.78, 0.85)
	bar_glint.size = Vector2(18, 10)
	bar_glint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_wrap.add_child(bar_glint)

	skip_label = UI.make_label("CLICK OR PRESS ANY KEY TO SKIP", 10, Color(0.62, 0.62, 0.62, 0.45), true)
	skip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer_holder.add_child(skip_label)

func _reset_ball() -> void:
	ball_y = -90.0
	ball_vy = 140.0
	ball_rot = -0.35
	ball_stretch = Vector2(0.92, 1.08)
	bounce_count = 0

func _gui_input(event: InputEvent) -> void:
	if exiting or elapsed < 0.55:
		return
	if (event is InputEventMouseButton and event.pressed) or (event is InputEventKey and event.pressed):
		_trigger_exit()

func _unhandled_key_input(event: InputEvent) -> void:
	if exiting or elapsed < 0.55:
		return
	if event is InputEventKey and event.pressed:
		_trigger_exit()

func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	elapsed += dt
	var view_size := size
	floor_y = view_size.y * 0.50

	# 1-3: Basketball drop + realistic bounce with squash-and-stretch (0.0s -> 2.1s)
	if elapsed >= 0.20 and elapsed < 2.25:
		var gravity := 2450.0
		ball_vy += gravity * dt
		ball_y += ball_vy * dt
		ball_rot += dt * (2.6 if bounce_count == 0 else 1.4 / float(bounce_count))
		# Stretch slightly while moving quickly vertically
		var speed_factor := clampf(absf(ball_vy) / 1400.0, 0.0, 0.16)
		ball_stretch = ball_stretch.lerp(Vector2(1.0 - speed_factor * 0.7, 1.0 + speed_factor), dt * 14.0)

		if ball_y >= floor_y:
			ball_y = floor_y
			bounce_count += 1
			var restitution := 0.62 if bounce_count == 1 else (0.50 if bounce_count == 2 else 0.34)
			ball_vy = -absf(ball_vy) * restitution
			var squash := 0.28 if bounce_count == 1 else (0.18 if bounce_count == 2 else 0.10)
			ball_stretch = Vector2(1.0 + squash, 1.0 - squash * 0.92)
			ball_glow = minf(1.0, ball_glow + 0.45)
			flash_alpha = maxf(flash_alpha, 0.16 if bounce_count == 1 else 0.08)
			_spawn_impact_particles(Vector2(view_size.x * 0.5, floor_y + 38.0), 26 if bounce_count == 1 else 14)
			shockwaves.append({
				"pos": Vector2(view_size.x * 0.5, floor_y + 42.0),
				"radius": 18.0,
				"max_radius": 220.0 if bounce_count == 1 else 135.0,
				"alpha": 0.75 if bounce_count == 1 else 0.45,
			})
			if absf(ball_vy) < 110.0:
				ball_vy = 0.0
	elif elapsed >= 2.25:
		# Smoothly float ball up to rest gently behind the crown/logo and fade subtly
		ball_y = lerpf(ball_y, floor_y - 16.0, dt * 4.0)
		ball_stretch = ball_stretch.lerp(Vector2.ONE, dt * 10.0)
		ball_alpha = lerpf(ball_alpha, 0.0, dt * 3.8)
		ball_rot += dt * 0.5

	# 4: Ambient orange glowing particles around center during logo reveal
	if elapsed > 0.75 and elapsed < TOTAL_DURATION and rng.randf() < dt * 24.0:
		var cx := view_size.x * 0.5
		var cy := view_size.y * 0.48
		particles.append({
			"pos": Vector2(cx + rng.randf_range(-240.0, 240.0), cy + rng.randf_range(-100.0, 140.0)),
			"vel": Vector2(rng.randf_range(-24.0, 24.0), rng.randf_range(-65.0, -20.0)),
			"size": rng.randf_range(2.0, 5.5),
			"life": 0.0,
			"max_life": rng.randf_range(0.7, 1.5),
			"color": Color(1.0, rng.randf_range(0.42, 0.68), rng.randf_range(0.0, 0.18), 1.0),
		})

	# Update particles & shockwaves
	for i in range(particles.size() - 1, -1, -1):
		var p: Dictionary = particles[i]
		p.life = float(p.life) + dt
		if float(p.life) >= float(p.max_life):
			particles.remove_at(i)
		else:
			p.vel = (p.vel as Vector2) + Vector2(0, 120.0 * dt) * (1.0 if float(p.get("gravity", 0.0)) > 0.0 else 0.0)
			p.pos = (p.pos as Vector2) + (p.vel as Vector2) * dt

	for i in range(shockwaves.size() - 1, -1, -1):
		var s: Dictionary = shockwaves[i]
		s.radius = lerpf(float(s.radius), float(s.max_radius), dt * 6.5)
		s.alpha = float(s.alpha) - dt * 1.4
		if float(s.alpha) <= 0.01:
			shockwaves.remove_at(i)

	ball_glow = maxf(0.0, ball_glow - dt * 0.45)
	flash_alpha = maxf(0.0, flash_alpha - dt * 0.8)

	# 5: COURT KINGZ logo fades and scales dramatically into view (1.75s -> 2.75s)
	if elapsed >= 1.75:
		var lt := clampf((elapsed - 1.75) / 0.72, 0.0, 1.0)
		var eased := 1.0 - pow(1.0 - lt, 3.0)
		logo_alpha = eased
		logo_scale = lerpf(0.68, 1.0, eased)
		title_holder.modulate.a = logo_alpha
		title_holder.pivot_offset = title_holder.size * 0.5
		title_holder.scale = Vector2.ONE * logo_scale

	# 6: Court graphic draws itself underneath the logo (2.15s -> 3.55s)
	if elapsed >= 2.15:
		var ct := clampf((elapsed - 2.15) / 1.35, 0.0, 1.0)
		court_progress = 1.0 - pow(1.0 - ct, 2.2)

	# 7: "BUILD YOUR LEGACY." fades in (2.65s -> 3.25s)
	if elapsed >= 2.65:
		var tt := clampf((elapsed - 2.65) / 0.55, 0.0, 1.0)
		tagline_alpha = 1.0 - pow(1.0 - tt, 2.5)
		tagline_label.modulate.a = tagline_alpha

	# 8: Animated orange loading bar (2.5s -> 4.95s)
	if elapsed >= 2.35:
		var bt := clampf((elapsed - 2.35) / 0.35, 0.0, 1.0)
		bar_alpha = bt
		footer_holder.modulate.a = bar_alpha
		var lt2 := clampf((elapsed - 2.45) / 2.45, 0.0, 1.0)
		load_progress = 1.0 - pow(1.0 - lt2, 1.65)
		progress_bar.value = load_progress * 100.0
		progress_pct.text = "%d%%" % roundi(load_progress * 100.0)
		var bar_w := progress_bar.size.x
		bar_glint.position.x = clampf(bar_w * load_progress - bar_glint.size.x * 0.5, 0.0, maxf(0.0, bar_w - bar_glint.size.x))
		bar_glint.visible = load_progress > 0.02 and load_progress < 0.99
		for step in STATUS_STEPS:
			if load_progress >= float(step[0]):
				status_text = String(step[1])
		status_label.text = status_text

	# 9: Auto-transition smoothly into main menu
	if elapsed >= TOTAL_DURATION and not exiting:
		_trigger_exit()

	canvas.queue_redraw()

func _spawn_impact_particles(origin: Vector2, count: int) -> void:
	for i in range(count):
		var angle := rng.randf_range(-PI, 0.0)
		var spd := rng.randf_range(95.0, 360.0)
		particles.append({
			"pos": origin + Vector2(rng.randf_range(-18.0, 18.0), 0.0),
			"vel": Vector2(cos(angle) * spd, sin(angle) * spd * 0.85),
			"size": rng.randf_range(2.5, 6.5),
			"life": 0.0,
			"max_life": rng.randf_range(0.45, 1.05),
			"gravity": 1.0,
			"color": Color(1.0, rng.randf_range(0.42, 0.78), rng.randf_range(0.0, 0.25), 1.0),
		})

func _on_canvas_draw() -> void:
	var vs := canvas.size
	var cx := vs.x * 0.5
	var cy := vs.y * 0.5

	# Subtle warm arena ambient radial glow in the background
	var ambient := clampf(elapsed / 2.2, 0.0, 1.0)
	for i in range(5):
		var rad := (120.0 + float(i) * 95.0) * (0.85 + 0.15 * ambient)
		var a := (0.045 - float(i) * 0.008) * ambient
		canvas.draw_circle(Vector2(cx, cy - 10.0), rad, Color(1.0, 0.42, 0.0, maxf(0.0, a)))

	# Impact flash
	if flash_alpha > 0.005:
		canvas.draw_rect(Rect2(Vector2.ZERO, vs), Color(1.0, 0.55, 0.18, flash_alpha))

	# Expanding bounce shockwave rings
	for s in shockwaves:
		var spos: Vector2 = s.pos
		var sr := float(s.radius)
		var sa := float(s.alpha)
		canvas.draw_set_transform(spos, 0.0, Vector2(1.0, 0.26))
		canvas.draw_arc(Vector2.ZERO, sr, 0.0, TAU, 48, Color(1.0, 0.48, 0.08, sa), 3.0, true)
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Basketball court schematic drawing itself underneath the logo (step 6)
	if court_progress > 0.001:
		var court_w := minf(vs.x * 0.56, 560.0)
		var court_h := minf(vs.y * 0.27, 175.0)
		var court_rect := Rect2(cx - court_w * 0.5, cy + 48.0, court_w, court_h)
		Art.draw_court_outline(
			canvas,
			court_rect,
			Color(1.0, 1.0, 1.0, 0.28),
			Color(1.0, 0.42, 0.0, 0.72),
			court_progress,
			2.0,
			true,
			Color(0.106, 0.114, 0.145, 0.72)
		)

	# Basketball shadow on floor (scales with height)
	if ball_alpha > 0.02 and elapsed >= 0.18:
		var height_norm := clampf((floor_y - ball_y) / (floor_y + 120.0), 0.0, 1.0)
		var sh_w := lerpf(46.0, 14.0, height_norm)
		var sh_a := lerpf(0.55, 0.10, height_norm) * ball_alpha
		canvas.draw_set_transform(Vector2(cx, floor_y + 42.0), 0.0, Vector2(1.0, 0.28))
		canvas.draw_circle(Vector2.ZERO, sh_w, Color(0.0, 0.0, 0.0, sh_a))
		canvas.draw_circle(Vector2.ZERO, sh_w * 0.72, Color(1.0, 0.42, 0.0, sh_a * 0.25))
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Glowing particles
	for p in particles:
		var t := float(p.life) / float(p.max_life)
		var a := (1.0 - t) * (0.95 if t > 0.1 else t / 0.1)
		var col: Color = p.color
		var sz := float(p.size) * (1.0 - t * 0.45)
		canvas.draw_circle(p.pos, sz * 2.2, Color(col.r, col.g, col.b, a * 0.22))
		canvas.draw_circle(p.pos, sz, Color(col.r, col.g, col.b, a))

	# Basketball sprite with squash-and-stretch
	if ball_alpha > 0.02 and elapsed >= 0.18:
		canvas.modulate.a = 1.0
		Art.draw_basketball(canvas, Vector2(cx, ball_y), 42.0, ball_stretch, ball_rot, clampf(ball_glow + 0.35, 0.0, 1.0) * ball_alpha)

func _trigger_exit() -> void:
	if exiting or finished:
		return
	exiting = true
	var tw := create_tween().set_parallel(true)
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(self, "modulate:a", 0.0, 0.42)
	tw.tween_property(title_holder, "scale", Vector2.ONE * 1.08, 0.42)
	tw.chain().tween_callback(func() -> void:
		finished = true
		loading_finished.emit()
	)
