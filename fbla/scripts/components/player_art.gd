extends RefCounted
class_name PlayerArt

const SKIN_TONES := [
	Color("#F5CFA0"),
	Color("#E0AC7E"),
	Color("#C68652"),
	Color("#9C6138"),
	Color("#6B3E23"),
	Color("#4A2916"),
]

const HAIR_COLORS := [
	Color("#161311"),
	Color("#2D1D14"),
	Color("#4E3220"),
	Color("#1F1F24"),
	Color("#7A4B2A"),
]

# Returns deterministic appearance dictionary from a Player
static func get_traits(p: Player) -> Dictionary:
	var s: int = p.appearance_seed if p != null else 42
	return {
		"skin": SKIN_TONES[s % SKIN_TONES.size()],
		"hair_color": HAIR_COLORS[(s >> 3) % HAIR_COLORS.size()],
		"hair_style": (s >> 6) % 7, # 0:Fade, 1:Afro, 2:Braids, 3:Spiky, 4:Buzz, 5:SidePart, 6:CurlyTop
		"has_headband": ((s >> 10) % 4) == 0,
		"facial_hair": ((s >> 12) % 4) == 0 and (p == null or p.age >= 17),
		"eye_color": Color("#1E1916"),
		"jersey_num": p.jersey_number if p != null else 0,
	}

# Draws a matching illustrated bust portrait inside `rect`
static func draw_portrait(
	ci: CanvasItem,
	rect: Rect2,
	p: Player,
	is_user_team: bool = true,
	team_primary: Color = Color("#FF6B00"),
	team_secondary: Color = Color("#FFFFFF")
) -> void:
	var traits := get_traits(p)
	var skin: Color = traits.skin
	var hair_col: Color = traits.hair_color
	var style: int = int(traits.hair_style)
	var cx := rect.position.x + rect.size.x * 0.5
	var w := rect.size.x
	var h := rect.size.y

	# Background card gradient feel
	var bg_col := Color("#161920") if is_user_team else Color("#141C28")
	var accent := Color("#FF6B00") if is_user_team else Color("#2878D0")
	var jersey_base := Color("#14161B") if is_user_team else Color("#F2F5FA")
	var jersey_trim := Color("#FF6B00") if is_user_team else Color("#2878D0")
	var num_col := Color("#FFFFFF") if is_user_team else Color("#102038")
	if not is_user_team and team_primary != Color("#FF6B00"):
		jersey_trim = team_primary

	ci.draw_rect(rect, bg_col)
	# Subtle diagonal athletic stripe in background
	var stripe := PackedVector2Array([
		Vector2(rect.position.x, rect.position.y + h * 0.72),
		Vector2(rect.position.x + w, rect.position.y + h * 0.35),
		Vector2(rect.position.x + w, rect.position.y + h * 0.52),
		Vector2(rect.position.x, rect.position.y + h * 0.89),
	])
	ci.draw_colored_polygon(stripe, Color(accent.r, accent.g, accent.b, 0.14))

	# Shoulders & Jersey
	var shoulder_y := rect.position.y + h * 0.73
	var shoulder_pts := PackedVector2Array([
		Vector2(cx - w * 0.42, rect.position.y + h),
		Vector2(cx - w * 0.36, shoulder_y + h * 0.04),
		Vector2(cx - w * 0.14, shoulder_y - h * 0.03),
		Vector2(cx + w * 0.14, shoulder_y - h * 0.03),
		Vector2(cx + w * 0.36, shoulder_y + h * 0.04),
		Vector2(cx + w * 0.42, rect.position.y + h),
	])
	ci.draw_colored_polygon(shoulder_pts, jersey_base)

	# Jersey shoulder trim & V-neck
	ci.draw_line(Vector2(cx - w * 0.35, shoulder_y + h * 0.04), Vector2(cx - w * 0.14, shoulder_y - h * 0.03), jersey_trim, maxf(2.0, w * 0.032), true)
	ci.draw_line(Vector2(cx + w * 0.35, shoulder_y + h * 0.04), Vector2(cx + w * 0.14, shoulder_y - h * 0.03), jersey_trim, maxf(2.0, w * 0.032), true)

	# Neck
	var neck_w := w * 0.16
	var neck_rect := Rect2(cx - neck_w * 0.5, rect.position.y + h * 0.54, neck_w, h * 0.21)
	ci.draw_rect(neck_rect, skin.darkened(0.14))

	# Jersey collar V
	var collar_pts := PackedVector2Array([
		Vector2(cx - w * 0.13, shoulder_y - h * 0.03),
		Vector2(cx, shoulder_y + h * 0.11),
		Vector2(cx + w * 0.13, shoulder_y - h * 0.03),
	])
	ci.draw_polyline(collar_pts, jersey_trim, maxf(2.2, w * 0.035), true)

	# Head & Ears
	var head_center := Vector2(cx, rect.position.y + h * 0.40)
	var head_rx := w * 0.21
	var head_ry := h * 0.23
	ci.draw_circle(head_center + Vector2(-head_rx * 0.96, h * 0.02), w * 0.045, skin.darkened(0.10))
	ci.draw_circle(head_center + Vector2(head_rx * 0.96, h * 0.02), w * 0.045, skin.darkened(0.10))

	# Back hair for afro / braids
	if style == 1:
		ci.draw_circle(head_center + Vector2(0, -head_ry * 0.32), head_rx * 1.28, hair_col)
	elif style == 2:
		for bx in [-0.75, -0.45, 0.45, 0.75]:
			ci.draw_line(
				head_center + Vector2(head_rx * bx, -head_ry * 0.55),
				head_center + Vector2(head_rx * bx * 1.08, head_ry * 0.55),
				hair_col, maxf(3.0, w * 0.05), true
			)

	# Face oval
	ci.draw_set_transform(head_center, 0.0, Vector2(1.0, head_ry / head_rx))
	ci.draw_circle(Vector2.ZERO, head_rx, skin)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Eyes, Brows, Nose, Mouth
	var eye_y := head_center.y - head_ry * 0.08
	var eye_dx := head_rx * 0.40
	var eye_r := maxf(1.8, w * 0.026)
	ci.draw_circle(Vector2(cx - eye_dx, eye_y), eye_r * 1.25, Color.WHITE)
	ci.draw_circle(Vector2(cx + eye_dx, eye_y), eye_r * 1.25, Color.WHITE)
	ci.draw_circle(Vector2(cx - eye_dx, eye_y), eye_r * 0.78, Color("#1A1614"))
	ci.draw_circle(Vector2(cx + eye_dx, eye_y), eye_r * 0.78, Color("#1A1614"))

	# Eyebrows
	var brow_w := head_rx * 0.28
	ci.draw_line(Vector2(cx - eye_dx - brow_w, eye_y - head_ry * 0.17), Vector2(cx - eye_dx + brow_w, eye_y - head_ry * 0.20), hair_col, maxf(1.8, w * 0.026), true)
	ci.draw_line(Vector2(cx + eye_dx - brow_w, eye_y - head_ry * 0.20), Vector2(cx + eye_dx + brow_w, eye_y - head_ry * 0.17), hair_col, maxf(1.8, w * 0.026), true)

	# Nose & Confident Smile
	ci.draw_line(Vector2(cx, eye_y + head_ry * 0.06), Vector2(cx - w * 0.015, head_center.y + head_ry * 0.22), skin.darkened(0.24), maxf(1.4, w * 0.018), true)
	ci.draw_arc(Vector2(cx, head_center.y + head_ry * 0.36), head_rx * 0.26, 0.2, PI - 0.2, 12, skin.darkened(0.38), maxf(1.6, w * 0.022), true)

	# Optional facial hair
	if bool(traits.facial_hair):
		ci.draw_arc(Vector2(cx, head_center.y + head_ry * 0.15), head_rx * 0.78, 0.25, PI - 0.25, 18, Color(hair_col.r, hair_col.g, hair_col.b, 0.65), maxf(2.4, w * 0.036), true)

	# Top Hairstyle
	_draw_portrait_hair(ci, head_center, head_rx, head_ry, hair_col, style)

	# Optional Headband
	if bool(traits.has_headband):
		var hb_y := head_center.y - head_ry * 0.44
		ci.draw_line(Vector2(cx - head_rx * 0.94, hb_y), Vector2(cx + head_rx * 0.94, hb_y), jersey_trim, maxf(3.0, h * 0.055), true)

	# Jersey number on chest
	if w >= 42.0:
		var num_font := ThemeDB.fallback_font
		var fsize := clampi(int(h * 0.16), 9, 18)
		ci.draw_string(num_font, Vector2(cx - w * 0.22, rect.position.y + h * 0.94), "#%d" % int(traits.jersey_num), HORIZONTAL_ALIGNMENT_CENTER, w * 0.44, fsize, num_col)

	# Crisp frame border
	ci.draw_rect(rect, Color(accent.r, accent.g, accent.b, 0.55), false, 1.5)

static func _draw_portrait_hair(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color, style: int) -> void:
	match style:
		0: # High-top Fade
			var pts := PackedVector2Array([
				c + Vector2(-rx * 0.88, -ry * 0.35),
				c + Vector2(-rx * 0.82, -ry * 1.18),
				c + Vector2(rx * 0.82, -ry * 1.18),
				c + Vector2(rx * 0.88, -ry * 0.35),
				c + Vector2(0.0, -ry * 0.55),
			])
			ci.draw_colored_polygon(pts, col)
		1: # Afro (top cap)
			ci.draw_circle(c + Vector2(0, -ry * 0.58), rx * 1.12, col)
		2: # Braids crown
			ci.draw_arc(c + Vector2(0, -ry * 0.25), rx * 0.98, PI, TAU, 20, col, rx * 0.35, true)
		3: # Spiky
			var pts := PackedVector2Array([
				c + Vector2(-rx * 0.92, -ry * 0.30),
				c + Vector2(-rx * 0.70, -ry * 1.10),
				c + Vector2(-rx * 0.30, -ry * 0.85),
				c + Vector2(0.0, -ry * 1.28),
				c + Vector2(rx * 0.35, -ry * 0.85),
				c + Vector2(rx * 0.75, -ry * 1.08),
				c + Vector2(rx * 0.92, -ry * 0.30),
				c + Vector2(0.0, -ry * 0.52),
			])
			ci.draw_colored_polygon(pts, col)
		4: # Buzz cut
			ci.draw_arc(c + Vector2(0, -ry * 0.20), rx * 0.92, PI + 0.12, TAU - 0.12, 20, col, rx * 0.26, true)
		5: # Side part
			var pts := PackedVector2Array([
				c + Vector2(-rx * 0.95, -ry * 0.22),
				c + Vector2(-rx * 0.90, -ry * 0.98),
				c + Vector2(rx * 0.25, -ry * 1.14),
				c + Vector2(rx * 0.95, -ry * 0.65),
				c + Vector2(rx * 0.90, -ry * 0.25),
				c + Vector2(0.0, -ry * 0.54),
			])
			ci.draw_colored_polygon(pts, col)
		_: # Curly top
			for i in range(-3, 4):
				ci.draw_circle(c + Vector2(rx * 0.26 * float(i), -ry * (0.72 + (0.14 if i % 2 == 0 else 0.0))), rx * 0.34, col)

# Draws an animated, distinct top-down/2.5D basketball player on the court.
# `anim_state`: "idle", "run", "dribble", "shoot", "defend", "celebrate", "injured"
static func draw_court_player(
	ci: CanvasItem,
	sp: Vector2,
	radius: float,
	p: Player,
	is_home: bool,
	facing: float,
	stride: float,
	has_ball: bool,
	anim_state: String,
	font: Font,
	anim_time: float
) -> void:
	var traits := get_traits(p)
	var skin: Color = traits.skin
	var hair_col: Color = traits.hair_color
	var style: int = int(traits.hair_style)

	# User team: Black/Orange uniforms; Opponent: White/Blue uniforms
	var jersey_col := Color("#16181F") if is_home else Color("#F3F6FA")
	var trim_col := Color("#FF6B00") if is_home else Color("#2878D0")
	var num_col := Color("#FFFFFF") if is_home else Color("#10223A")

	# Contact shadow
	ci.draw_circle(sp + Vector2(2.0, 4.0), radius * 1.05, Color(0, 0, 0, 0.44))

	# Active ball-handler glow ring
	if has_ball:
		var pulse := 1.28 + 0.14 * sin(anim_time * 8.0)
		ci.draw_arc(sp, radius * pulse, 0.0, TAU, 32, Color(trim_col.r, trim_col.g, trim_col.b, 0.88), 2.5, true)

	var fwd := Vector2.from_angle(facing)
	var right := Vector2(-fwd.y, fwd.x)

	# Animated feet / sneakers
	var stride_sin := sin(stride)
	var leg_amp := radius * (0.48 if anim_state == "run" or anim_state == "dribble" else 0.15)
	var foot_l := sp - fwd * (stride_sin * leg_amp) - right * (radius * 0.36) + Vector2(0, radius * 0.25)
	var foot_r := sp + fwd * (stride_sin * leg_amp) + right * (radius * 0.36) + Vector2(0, radius * 0.25)
	ci.draw_circle(foot_l, radius * 0.24, trim_col.darkened(0.2))
	ci.draw_circle(foot_r, radius * 0.24, trim_col.darkened(0.2))

	# Animated arms based on action state
	var arm_len := radius * 0.92
	var hand_l := sp - right * (radius * 0.88) + fwd * (radius * 0.25)
	var hand_r := sp + right * (radius * 0.88) + fwd * (radius * 0.25)
	if anim_state == "shoot":
		hand_l = sp - right * (radius * 0.45) + fwd * arm_len - Vector2(0, radius * 0.5)
		hand_r = sp + right * (radius * 0.45) + fwd * arm_len - Vector2(0, radius * 0.5)
	elif anim_state == "dunk":
		hand_l = sp - right * (radius * 0.35) + fwd * (arm_len * 1.15) - Vector2(0, radius * 0.95)
		hand_r = sp + right * (radius * 0.35) + fwd * (arm_len * 1.15) - Vector2(0, radius * 0.95)
	elif anim_state == "defend":
		hand_l = sp - right * (radius * 1.18) + fwd * (radius * 0.42)
		hand_r = sp + right * (radius * 1.18) + fwd * (radius * 0.42)
	elif anim_state == "celebrate":
		var wave := sin(anim_time * 10.0) * radius * 0.25
		hand_l = sp - right * (radius * 0.85) + Vector2(0, -radius * 0.95 + wave)
		hand_r = sp + right * (radius * 0.85) + Vector2(0, -radius * 0.95 - wave)
	elif anim_state == "dribble":
		hand_r = sp + right * (radius * 0.78) + fwd * (radius * 0.58)
		hand_l = sp - right * (radius * 0.76) - fwd * (stride_sin * radius * 0.24)
	elif anim_state == "run":
		hand_l = sp - right * (radius * 0.78) + fwd * (stride_sin * radius * 0.35)
		hand_r = sp + right * (radius * 0.78) - fwd * (stride_sin * radius * 0.35)

	ci.draw_line(sp - right * (radius * 0.55), hand_l, skin.darkened(0.08), maxf(3.0, radius * 0.30), true)
	ci.draw_line(sp + right * (radius * 0.55), hand_r, skin.darkened(0.08), maxf(3.0, radius * 0.30), true)
	ci.draw_circle(hand_l, radius * 0.18, skin)
	ci.draw_circle(hand_r, radius * 0.18, skin)

	# Torso / Jersey (slightly oval shoulders oriented toward facing)
	ci.draw_set_transform(sp, facing + PI * 0.5, Vector2(1.08, 0.84))
	ci.draw_circle(Vector2.ZERO, radius * 0.96, trim_col)
	ci.draw_circle(Vector2.ZERO, radius * 0.84, jersey_col)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Jersey number on chest/back
	ci.draw_string(font, sp + Vector2(-radius, radius * 0.36), "%d" % p.jersey_number, HORIZONTAL_ALIGNMENT_CENTER, radius * 2.0, int(radius * 0.78), num_col)

	# Head (offset slightly forward so player reads in 2.5D top-down)
	var head_pos := sp + fwd * (radius * 0.22) + Vector2(0, -radius * 0.36)
	var head_r := radius * 0.46
	ci.draw_circle(head_pos, head_r, skin)
	# Hair cap oriented by facing
	var hair_offset := -fwd * (head_r * 0.22) + Vector2(0, -head_r * 0.18)
	match style:
		1: # Afro
			ci.draw_circle(head_pos + hair_offset, head_r * 1.10, hair_col)
		2: # Braids
			ci.draw_circle(head_pos + hair_offset, head_r * 0.92, hair_col)
			ci.draw_line(head_pos - right * head_r * 0.5, head_pos - fwd * head_r * 1.1, hair_col, maxf(2.0, head_r * 0.35), true)
			ci.draw_line(head_pos + right * head_r * 0.5, head_pos - fwd * head_r * 1.1, hair_col, maxf(2.0, head_r * 0.35), true)
		_:
			ci.draw_circle(head_pos + hair_offset, head_r * 0.86, hair_col)
	if bool(traits.has_headband):
		ci.draw_arc(head_pos, head_r * 0.92, facing - 1.1, facing + 1.1, 10, trim_col, maxf(2.0, head_r * 0.28), true)

	# Compact name tag underneath
	var name_col := Color(1.0, 1.0, 1.0, 0.82) if is_home else Color(0.82, 0.90, 1.0, 0.78)
	ci.draw_string(font, sp + Vector2(-42, radius + 13), p.last_name(), HORIZONTAL_ALIGNMENT_CENTER, 84, 9, name_col)
