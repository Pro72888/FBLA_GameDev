extends VBoxContainer
class_name MatchupRow

var _row: Dictionary = {}


func setup(row: Dictionary) -> void:
	_row = row
	if is_node_ready():
		_apply()


func _ready() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	_apply()


func _apply() -> void:
	if _row.is_empty():
		return
	var tag: Label = $Row/Tag
	var title: Label = $Row/Info/Title
	var meta: Label = $Row/Info/Meta
	var trailing: Label = $Row/Trailing
	tag.text = str(_row.tag)
	title.text = str(_row.title)
	meta.text = str(_row.meta)
	trailing.text = str(_row.trailing)
	var tone := DashboardTheme.color_for(str(_row.tone))
	DashboardTheme.style_label(tag, 12, tone, true)
	DashboardTheme.style_label(title, 14, DashboardTheme.TEXT, true)
	DashboardTheme.style_label(meta, 12, DashboardTheme.MUTED, false)
	DashboardTheme.style_label(trailing, 14, DashboardTheme.TEXT, true)
	$Rule.color = DashboardTheme.LINE
