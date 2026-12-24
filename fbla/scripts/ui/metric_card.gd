extends PanelContainer
class_name MetricCard

var _eyebrow := ""
var _value := ""
var _detail := ""
var _emphasize := false


func setup(eyebrow: String, value: String, detail: String, emphasize: bool = false) -> void:
	_eyebrow = eyebrow
	_value = value
	_detail = detail
	_emphasize = emphasize
	if is_node_ready():
		_apply()


func _ready() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	_apply()


func _apply() -> void:
	if _eyebrow == "":
		return
	var border := DashboardTheme.BLUE if _emphasize else DashboardTheme.LINE
	add_theme_stylebox_override("panel", DashboardTheme.panel_style(DashboardTheme.PANEL, 8, border))
	var eyebrow: Label = $Margin/Body/Eyebrow
	var value: Label = $Margin/Body/Value
	var detail: Label = $Margin/Body/Detail
	eyebrow.text = _eyebrow
	value.text = _value
	detail.text = _detail
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DashboardTheme.style_label(eyebrow, 12, DashboardTheme.MUTED, true)
	DashboardTheme.style_label(value, 30, DashboardTheme.BLUE if _emphasize else DashboardTheme.TEXT, true)
	DashboardTheme.style_label(detail, 13, DashboardTheme.MUTED, false)
