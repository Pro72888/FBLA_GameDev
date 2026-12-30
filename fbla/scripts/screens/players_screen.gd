extends Control

const UI = preload("res://scripts/ui/ui_kit.gd")

func _ready() -> void:
	var body := UI.screen_body(self)
	var team: Team = GameSession.user_team
	UI.add_heading(body, "Player management", "%s  /  %d players" % [team.name, team.roster.size()])

	var summary := HBoxContainer.new()
	summary.add_theme_constant_override("separation", 20)
	body.add_child(summary)
	summary.add_child(UI.make_label("AVERAGE AGE  %.1f" % _average_age(team), 12, UI.MUTED, true))
	summary.add_child(UI.make_label("ROSTER RATING  %.1f" % team.average_rating(), 12, UI.ACCENT, true))

	var table := UI.make_panel()
	table.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(table)
	var table_scroll := ScrollContainer.new()
	table_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	table_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	table_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	table.add_child(table_scroll)
	var table_margin := MarginContainer.new()
	table_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	table_margin.add_theme_constant_override("margin_left", 18)
	table_margin.add_theme_constant_override("margin_right", 18)
	table_margin.add_theme_constant_override("margin_top", 12)
	table_margin.add_theme_constant_override("margin_bottom", 12)
	table_scroll.add_child(table_margin)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 4)
	table_margin.add_child(rows)
	var header := _row()
	for pair: Array in [["PLAYER", 3], ["POS", 1], ["AGE", 1], ["OVR", 1], ["OFF", 1], ["DEF", 1]]:
		var cell := UI.make_label(String(pair[0]), 11, UI.MUTED, true)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.size_flags_stretch_ratio = pair[1]
		header.add_child(cell)
	rows.add_child(header)
	var divider := HSeparator.new()
	divider.modulate = UI.BORDER
	rows.add_child(divider)
	for player in team.roster:
		var row := _row()
		for data: Array in [[player.full_name, 3, UI.TEXT], [player.position, 1, UI.MUTED], [str(player.age), 1, UI.MUTED], [str(player.overall), 1, UI.ACCENT], [str(player.offense), 1, UI.MUTED], [str(player.defense), 1, UI.MUTED]]:
			var cell := UI.make_label(String(data[0]), 13, data[2] as Color, String(data[0]) == str(player.overall))
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cell.size_flags_stretch_ratio = data[1]
			row.add_child(cell)
		rows.add_child(row)

func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 38
	row.add_theme_constant_override("separation", 8)
	return row

func _average_age(team: Team) -> float:
	var total := 0
	for player in team.roster:
		total += player.age
	return float(total) / maxf(1.0, float(team.roster.size()))
