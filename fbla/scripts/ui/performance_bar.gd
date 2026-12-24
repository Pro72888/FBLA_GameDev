extends HBoxContainer
class_name PerformanceBar

var _item: Dictionary = {}


func setup(item: Dictionary) -> void:
	_item = item
	if is_node_ready():
		_apply()


func _ready() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	_apply()


func _apply() -> void:
	if _item.is_empty():
		return
	var name_label: Label = $Name
	var value_label: Label = $Value
	var bar: ProgressBar = $Bar
	name_label.text = str(_item.label)
	value_label.text = str(_item.value)
	DashboardTheme.style_label(name_label, 13, DashboardTheme.TEXT, false)
	DashboardTheme.style_label(value_label, 13, DashboardTheme.BLUE, true)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.step = 0.001
	bar.show_percentage = false
	bar.value = clampf(float(_item.ratio), 0.0, 1.0)
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	DashboardTheme.style_progress(bar)
