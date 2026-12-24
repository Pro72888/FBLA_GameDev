extends PanelContainer
class_name PlayerCard

var _player: Dictionary = {}


func setup(player: Dictionary) -> void:
	_player = player
	if is_node_ready():
		_apply()


func _ready() -> void:
	custom_minimum_size = Vector2(210, 148)
	size_flags_horizontal = SIZE_EXPAND_FILL
	_apply()


func _apply() -> void:
	if _player.is_empty():
		return
	var starter := bool(_player.starter)
	var accent := DashboardTheme.BLUE if starter else DashboardTheme.LINE
	add_theme_stylebox_override("panel", DashboardTheme.panel_style(DashboardTheme.PANEL, 8, accent))
	var name_label: Label = $Margin/Body/Header/Identity/Name
	var meta_label: Label = $Margin/Body/Header/Identity/Meta
	var overall: Label = $Margin/Body/Header/Overall
	name_label.text = str(_player.name)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.clip_text = true
	var role := "Starter" if starter else "Bench"
	meta_label.text = "%s  ·  #%s  ·  %s" % [_player.position, str(_player.number), role]
	overall.text = str(int(_player.overall))
	DashboardTheme.style_label(name_label, 15, DashboardTheme.TEXT, true)
	DashboardTheme.style_label(meta_label, 12, DashboardTheme.MUTED, false)
	DashboardTheme.style_label(overall, 26, DashboardTheme.BLUE, true)
	_set_stat($Margin/Body/Stats/Ppg, "PPG", float(_player.ppg))
	_set_stat($Margin/Body/Stats/Rpg, "RPG", float(_player.rpg))
	_set_stat($Margin/Body/Stats/Apg, "APG", float(_player.apg))


func _set_stat(box: Node, caption: String, value: float) -> void:
	var caption_label: Label = box.get_node("Caption")
	var value_label: Label = box.get_node("Value")
	caption_label.text = caption
	value_label.text = "%.1f" % value
	DashboardTheme.style_label(caption_label, 11, DashboardTheme.MUTED, true)
	DashboardTheme.style_label(value_label, 15, DashboardTheme.TEXT, true)
