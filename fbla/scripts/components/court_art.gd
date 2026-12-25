extends RefCounted
class_name CourtArt

# Draws a detailed, premium basketball centered at `pos` with given radius, squash scale, rotation, and optional orange glow.
static func draw_basketball(
	ci: CanvasItem,
	pos: Vector2,
	radius: float,
	stretch: Vector2 = Vector2.ONE,
	rot: float = 0.0,
	glow_strength: float = 0.0
) -> void:
	if glow_strength > 0.01:
		for i in range(4):
			var gr := radius * (1.28 + float(i) * 0.24)
			var ga := glow_strength * (0.22 - float(i) * 0.048)
			ci.draw_circle(pos, gr, Color(1.0, 0.42, 0.0, maxf(0.0, ga)))

	ci.draw_set_transform(pos, rot, stretch)

	# Outer rim darkening
	ci.draw_circle(Vector2.ZERO, radius, Color("#8C3100"))
	# Rich leather base
	ci.draw_circle(Vector2(-radius * 0.04, -radius * 0.05), radius * 0.96, Color("#D95300"))
	# Mid highlight
	ci.draw_circle(Vector2(-radius * 0.16, -radius * 0.18), radius * 0.72, Color("#FF6B00"))
	# Bright warm highlight
	ci.draw_circle(Vector2(-radius * 0.26, -radius * 0.28), radius * 0.36, Color("#FF9442"))
	# Specular sheen dot
	ci.draw_circle(Vector2(-radius * 0.32, -radius * 0.34), radius * 0.13, Color(1.0, 0.88, 0.72, 0.55))

	# Crisp basketball seams
	var seam_color := Color("#16100C")
	var seam_w := maxf(1.4, radius * 0.068)
	# Center horizontal & vertical seams
	ci.draw_line(Vector2(-radius * 0.96, 0.0), Vector2(radius * 0.96, 0.0), seam_color, seam_w, true)
	ci.draw_line(Vector2(0.0, -radius * 0.96), Vector2(0.0, radius * 0.96), seam_color, seam_w, true)
	# Curved side seams
	var curve_pts_l := PackedVector2Array()
	var curve_pts_r := PackedVector2Array()
	var segs := 20
	for i in range(segs + 1):
		var t := float(i) / float(segs)
		var angle := lerpf(-1.05, 1.05, t)
		var x_off := radius * (0.48 + 0.12 * cos(angle))
		var y_off := radius * sin(angle) * 0.88
		curve_pts_l.append(Vector2(-x_off, y_off))
		curve_pts_r.append(Vector2(x_off, y_off))
	ci.draw_polyline(curve_pts_l, seam_color, seam_w, true)
	ci.draw_polyline(curve_pts_r, seam_color, seam_w, true)

	# Subtle rim outline
	ci.draw_arc(Vector2.ZERO, radius * 0.985, 0.0, TAU, 48, Color(0.08, 0.05, 0.04, 0.85), maxf(1.2, radius * 0.045), true)

	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# Draws a sleek geometric basketball crown logo emblem for COURT KINGZ.
static func draw_crown_emblem(ci: CanvasItem, center: Vector2, width: float, color: Color = Color("#FF6B00"), alpha: float = 1.0) -> void:
	var h := width * 0.42
	var col := Color(color.r, color.g, color.b, color.a * alpha)
	var glow := Color(1.0, 0.45, 0.05, 0.22 * alpha)
	var pts := PackedVector2Array([
		center + Vector2(-width * 0.42, h * 0.5),
		center + Vector2(-width * 0.50, -h * 0.35),
		center + Vector2(-width * 0.22, h * 0.05),
		center + Vector2(0.0, -h * 0.58),
		center + Vector2(width * 0.22, h * 0.05),
		center + Vector2(width * 0.50, -h * 0.35),
		center + Vector2(width * 0.42, h * 0.5),
	])
	# Soft glow base
	ci.draw_line(center + Vector2(-width * 0.44, h * 0.62), center + Vector2(width * 0.44, h * 0.62), glow, 8.0, true)
	ci.draw_colored_polygon(pts, col)
	# Crisp base bar
	var bar := Rect2(center.x - width * 0.43, center.y + h * 0.58, width * 0.86, maxf(3.0, h * 0.16))
	ci.draw_rect(bar, col)
	# Inner jewel highlights
	ci.draw_circle(center + Vector2(0.0, -h * 0.64), maxf(2.5, width * 0.038), Color(1.0, 0.9, 0.72, alpha))
	ci.draw_circle(center + Vector2(-width * 0.50, -h * 0.41), maxf(2.0, width * 0.028), Color(1.0, 0.85, 0.6, alpha))
	ci.draw_circle(center + Vector2(width * 0.50, -h * 0.41), maxf(2.0, width * 0.028), Color(1.0, 0.85, 0.6, alpha))


# Draws a top-down basketball court schematic with progressive stroke reveal (progress in [0.0, 1.0]).
static func draw_court_outline(
	ci: CanvasItem,
	rect: Rect2,
	line_color: Color,
	accent_color: Color,
	progress: float = 1.0,
	line_width: float = 2.0,
	filled_floor: bool = false,
	floor_color: Color = Color("#181B22")
) -> void:
	if progress <= 0.001:
		return
	var p := clampf(progress, 0.0, 1.0)
	var x := rect.position.x
	var y := rect.position.y
	var w := rect.size.x
	var h := rect.size.y
	var cx := x + w * 0.5
	var cy := y + h * 0.5

	if filled_floor:
		ci.draw_rect(rect, floor_color)
		# Alternating subtle plank bands
		var plank_count := 16
		var plank_h := h / float(plank_count)
		for i in range(plank_count):
			if i % 2 == 0:
				ci.draw_rect(Rect2(x, y + i * plank_h, w, plank_h), Color(1.0, 1.0, 1.0, 0.018))

	# Outer boundary progress
	var border_p := clampf(p * 2.2, 0.0, 1.0)
	_draw_partial_rect(ci, rect, line_color, border_p, line_width)

	# Half-court line
	if p > 0.25:
		var hp := clampf((p - 0.25) / 0.25, 0.0, 1.0)
		var half_len := h * 0.5 * hp
		ci.draw_line(Vector2(cx, cy - half_len), Vector2(cx, cy + half_len), line_color, line_width, true)

	# Center circle & inner orange ring
	if p > 0.35:
		var cp := clampf((p - 0.35) / 0.35, 0.0, 1.0)
		var cr := minf(w, h) * 0.135
		ci.draw_arc(Vector2(cx, cy), cr, -PI * 0.5, -PI * 0.5 + TAU * cp, 48, accent_color, line_width * 1.15, true)
		ci.draw_arc(Vector2(cx, cy), cr * 0.42, -PI * 0.5, -PI * 0.5 + TAU * cp, 32, line_color, line_width * 0.85, true)

	# Paint / keys & free-throw circles
	if p > 0.45:
		var kp := clampf((p - 0.45) / 0.4, 0.0, 1.0)
		var key_w := w * 0.165
		var key_h := h * 0.34
		var left_key := Rect2(x, cy - key_h * 0.5, key_w, key_h)
		var right_key := Rect2(x + w - key_w, cy - key_h * 0.5, key_w, key_h)
		if filled_floor:
			var paint_alpha := 0.20 * kp
			ci.draw_rect(left_key, Color(accent_color.r, accent_color.g, accent_color.b, paint_alpha))
			ci.draw_rect(right_key, Color(0.22, 0.55, 0.88, paint_alpha))
		_draw_partial_rect(ci, left_key, line_color, kp, line_width)
		_draw_partial_rect(ci, right_key, line_color, kp, line_width)
		var ft_r := key_h * 0.36
		ci.draw_arc(Vector2(x + key_w, cy), ft_r, -PI * 0.5, -PI * 0.5 + PI * kp, 28, line_color, line_width * 0.9, true)
		ci.draw_arc(Vector2(x + w - key_w, cy), ft_r, PI * 0.5, PI * 0.5 + PI * kp, 28, line_color, line_width * 0.9, true)

	# Three-point arcs
	if p > 0.60:
		var tp := clampf((p - 0.60) / 0.4, 0.0, 1.0)
		var three_r := h * 0.415
		var hoop_inset := w * 0.052
		var left_hoop := Vector2(x + hoop_inset, cy)
		var right_hoop := Vector2(x + w - hoop_inset, cy)
		ci.draw_arc(left_hoop, three_r, -1.26 * tp, 1.26 * tp, 44, accent_color.darkened(0.08), line_width * 0.95, true)
		ci.draw_arc(right_hoop, three_r, PI - 1.26 * tp, PI + 1.26 * tp, 44, accent_color.darkened(0.08), line_width * 0.95, true)
		# Small backboards & rims
		var rim_r := maxf(4.0, h * 0.022)
		if tp > 0.55:
			var ra := (tp - 0.55) / 0.45
			var rim_col := Color(1.0, 0.42, 0.0, ra)
			var board_col := Color(1.0, 1.0, 1.0, 0.85 * ra)
			ci.draw_line(left_hoop + Vector2(-rim_r * 1.4, -h * 0.055), left_hoop + Vector2(-rim_r * 1.4, h * 0.055), board_col, line_width * 1.2, true)
			ci.draw_line(right_hoop + Vector2(rim_r * 1.4, -h * 0.055), right_hoop + Vector2(rim_r * 1.4, h * 0.055), board_col, line_width * 1.2, true)
			ci.draw_arc(left_hoop, rim_r, 0.0, TAU, 24, rim_col, maxf(1.8, line_width), true)
			ci.draw_arc(right_hoop, rim_r, 0.0, TAU, 24, rim_col, maxf(1.8, line_width), true)


static func _draw_partial_rect(ci: CanvasItem, rect: Rect2, color: Color, progress: float, width: float) -> void:
	if progress <= 0.0:
		return
	var p := clampf(progress, 0.0, 1.0)
	var tl := rect.position
	var tr := Vector2(rect.end.x, rect.position.y)
	var br := rect.end
	var bl := Vector2(rect.position.x, rect.end.y)
	var segs := [[tl, tr], [tr, br], [br, bl], [bl, tl]]
	var total := p * 4.0
	for i in range(4):
		var sp := clampf(total - float(i), 0.0, 1.0)
		if sp <= 0.0:
			break
		var a: Vector2 = segs[i][0]
		var b: Vector2 = segs[i][1]
		ci.draw_line(a, a.lerp(b, sp), color, width, true)
