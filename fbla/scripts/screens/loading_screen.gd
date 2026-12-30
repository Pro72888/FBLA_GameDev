extends Control

signal loading_finished()

const UI = preload("res://scripts/ui/ui_kit.gd")
const Art = preload("res://scripts/components/court_art.gd")

const TOTAL_DURATION := 3.6
const STATUS_STEPS := [
	[0.0, "Setting up the gym..."],
	[0.32, "Loading high school teams..."],
	[0.64, "Preparing tryouts & schedule..."],
	[0.90, "Ready to tip off."],
]

var elapsed := 0.0
var finished := false
var exiting := false

# Simple, neat bouncing basketball animation
var ball_x := 0.0
var ball_y := 0.0
var ball_vy := 0.0
var ball_rot := 0.0
var ball_stretch := Vector2.ONE
var floor_y := 0.0
var bounce_count := 0
var ball_resting := false

var canvas: Control
var title_holder: VBoxContainer
var footer_holder: VBoxContainer
var progress_bar: ProgressBar
var progress_pct: Label
var status_label: Label
var court_progress := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	AudioManager.play_menu_music()

func _build_ui() -> void:
	# Clean matte dark slate background
	var bg := ColorRect.new()
	bg.color = Color("#111318")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	# Subtle custom canvas for court lines & clean bouncing basketball
	canvas = Control.new()
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.draw.connect(_on_canvas_draw)
	add_child(canvas)

	# Centered title stack
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	title_holder = VBoxContainer.new()
	title_holder.alignment = BoxContainer.ALIGNMENT_CENTER
	title_holder.add_theme_constant_override("separation", 8)
	title_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_holder.modulate.a = 0.0
	center.add_child(title_holder)

	var word_row := HBoxContainer.new()
	word_row.alignment = BoxContainer.ALIGNMENT_CENTER
	word_row.add_theme_constant_override("separation", 14)
	word_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_holder.add_child(word_row)

	word_row.add_child(UI.make_display_label("COURT", 64, UI.TEXT))
	word_row.add_child(UI.make_display_label("KINGZ", 64, UI.ACCENT))

	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(180, 3)
	rule.color = UI.ACCENT
	rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_holder.add_child(rule)

	var tagline := UI.make_label("High School Basketball Coach", 16, UI.MUTED, true)
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tagline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_holder.add_child(tagline)

	var levels := UI.make_label("FROSH  ·  JV  ·  VARSITY", 11, Color(0.68, 0.70, 0.76, 0.8), true)
	levels.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	levels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_holder.add_child(levels)

	# Space underneath title for the neat basketball bounce
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 150)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_holder.add_child(spacer)

	# Minimal, clean bottom loading bar
	footer_holder = VBoxContainer.new()
	footer_holder.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	footer_holder.offset_left = 220
	footer_holder.offset_right = -220
	footer_holder.offset_top = -90
	footer_holder.offset_bottom = -38
	footer_holder.add_theme_constant_override("separation", 8)
	footer_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(footer_holder)

	var bar_info := HBoxContainer.new()
	bar_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer_holder.add_child(bar_info)

	status_label = UI.make_label("Setting up the gym...", 12, UI.MUTED, false)
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_info.add_child(status_label)

	progress_pct = UI.make_label("0%", 12, UI.TEXT, true)
	bar_info.add_child(progress_pct)

	progress_bar = ProgressBar.new()
	progress_bar.custom_minimum_size = Vector2(0, 6)
	progress_bar.min_value = 0.0
	progress_bar.max_value = 100.0
	progress_bar.value = 0.0
	progress_bar.show_percentage = false
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color("#242833")
	bar_bg.set_corner_radius_all(3)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = UI.ACCENT
	bar_fill.set_corner_radius_all(3)
	progress_bar.add_theme_stylebox_override("background", bar_bg)
	progress_bar.add_theme_stylebox_override("fill", bar_fill)
	footer_holder.add_child(progress_bar)

	var skip := UI.make_label("Click or press any key to skip", 10, Color(0.58, 0.60, 0.65, 0.65), false)
	skip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer_holder.add_child(skip)

func _gui_input(event: InputEvent) -> void:
	if exiting or elapsed < 0.35:
		return
	if (event is InputEventMouseButton and event.pressed) or (event is InputEventKey and event.pressed):
		_trigger_exit()

func _unhandled_key_input(event: InputEvent) -> void:
	if exiting or elapsed < 0.35:
		return
	if event is InputEventKey and event.pressed:
		_trigger_exit()

func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	var vs := size
	if elapsed == 0.0:
		floor_y = vs.y * 0.63
		ball_x = vs.x * 0.5
		ball_y = floor_y - 125.0
		ball_vy = 0.0

	elapsed += dt
	floor_y = vs.y * 0.63
	ball_x = vs.x * 0.5

	# Title gently fades in cleanly
	var title_t := clampf((elapsed - 0.12) / 0.55, 0.0, 1.0)
	title_holder.modulate.a = 1.0 - pow(1.0 - title_t, 2.2)

	# Simple, subtle court line draw-in
	court_progress = clampf((elapsed - 0.25) / 1.1, 0.0, 1.0)

	# Neat 3-bounce basketball physics (no particles, no flash, no neon)
	if not ball_resting:
		ball_vy += 1700.0 * dt
		ball_y += ball_vy * dt
		ball_rot += dt * 1.6
		ball_stretch = ball_stretch.lerp(Vector2.ONE, dt * 12.0)

		if ball_y >= floor_y:
			ball_y = floor_y
			bounce_count += 1
			if bounce_count <= 3:
				var rest := 0.62 if bounce_count == 1 else (0.48 if bounce_count == 2 else 0.30)
				ball_vy = -absf(ball_vy) * rest
				var sq := 0.16 if bounce_count == 1 else (0.10 if bounce_count == 2 else 0.05)
				ball_stretch = Vector2(1.0 + sq, 1.0 - sq)
				AudioManager.play("dribble", 0.06)
			else:
				ball_vy = 0.0
				ball_resting = true
				ball_stretch = Vector2.ONE
	else:
		ball_stretch = ball_stretch.lerp(Vector2.ONE, dt * 10.0)

	# Smooth flat progress bar
	var p := clampf(elapsed / (TOTAL_DURATION - 0.25), 0.0, 1.0)
	var eased_p := 1.0 - pow(1.0 - p, 1.4)
	progress_bar.value = eased_p * 100.0
	progress_pct.text = "%d%%" % roundi(eased_p * 100.0)
	for step: Array in STATUS_STEPS:
		if eased_p >= float(step[0]):
			status_label.text = String(step[1])

	if elapsed >= TOTAL_DURATION and not exiting:
		_trigger_exit()

	canvas.queue_redraw()

func _on_canvas_draw() -> void:
	var vs := canvas.size
	var pad := 28.0
	# Subtle outer frame line like a classic sports broadcast card
	canvas.draw_rect(Rect2(pad, pad, maxf(0.0, vs.x - pad * 2.0), maxf(0.0, vs.y - pad * 2.0)), Color(1.0, 1.0, 1.0, 0.06), false, 1.0)

	# Subtle minimal court outline behind the title
	var cw := minf(vs.x * 0.68, 680.0)
	var ch := minf(vs.y * 0.44, 290.0)
	var rect := Rect2((vs.x - cw) * 0.5, (vs.y - ch) * 0.46, cw, ch)
	Art.draw_court_outline(
		canvas,
		rect,
		Color(1.0, 1.0, 1.0, 0.09),
		Color(1.0, 0.42, 0.0, 0.26),
		court_progress,
		1.5,
		false
	)

	# Simple contact shadow on the baseline under the ball
	var height_norm := clampf((floor_y - ball_y) / 130.0, 0.0, 1.0)
	var sh_w := lerpf(24.0, 10.0, height_norm)
	var sh_a := lerpf(0.38, 0.12, height_norm)
	canvas.draw_set_transform(Vector2(ball_x, floor_y + 24.0), 0.0, Vector2(1.0, 0.26))
	canvas.draw_circle(Vector2.ZERO, sh_w, Color(0.0, 0.0, 0.0, sh_a))
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Clean, realistic basketball (zero glow halo)
	Art.draw_basketball(canvas, Vector2(ball_x, ball_y), 24.0, ball_stretch, ball_rot, 0.0)

func _trigger_exit() -> void:
	if exiting or finished:
		return
	exiting = true
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		finished = true
		loading_finished.emit()
	)
