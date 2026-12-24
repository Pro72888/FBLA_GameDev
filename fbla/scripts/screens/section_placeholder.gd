extends ScrollContainer
class_name SectionPlaceholder

const METRIC_CARD := preload("res://scenes/components/metric_card.tscn")

var _section_id := ""

@onready var content: VBoxContainer = $Margin/Content
@onready var facts_grid: GridContainer = $Margin/Content/FactsGrid


func setup(section_id: String) -> void:
	_section_id = section_id
	if is_node_ready():
		_render()


func _ready() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	resized.connect(_apply_layout)
	_render()
	_apply_layout()


func _apply_layout() -> void:
	if facts_grid == null or size.x < 80:
		return
	facts_grid.columns = 1 if size.x < 760 else 3


func _render() -> void:
	if content == null:
		return
	for child in content.get_children():
		if child == facts_grid:
			continue
		content.remove_child(child)
		child.free()
	for child in facts_grid.get_children():
		facts_grid.remove_child(child)
		child.free()

	var section: Dictionary = SampleDashboardData.section(_section_id if _section_id != "" else "my_team")
	var title := Label.new()
	title.text = section.title
	DashboardTheme.style_label(title, 26, DashboardTheme.TEXT, true)
	content.add_child(title)
	content.move_child(title, 0)

	var subtitle := Label.new()
	subtitle.text = section.subtitle
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DashboardTheme.style_label(subtitle, 14, DashboardTheme.MUTED, false)
	content.add_child(subtitle)
	content.move_child(subtitle, 1)
	content.move_child(facts_grid, 2)

	for fact in section.facts:
		var card := METRIC_CARD.instantiate() as MetricCard
		card.setup(fact.eyebrow, fact.value, fact.detail, bool(fact.emphasize))
		facts_grid.add_child(card)

	if not section.lines.is_empty():
		var panel := PanelContainer.new()
		panel.size_flags_horizontal = SIZE_EXPAND_FILL
		panel.add_theme_stylebox_override("panel", DashboardTheme.panel_style(DashboardTheme.PANEL))
		var margin := MarginContainer.new()
		for side in ["left", "top", "right", "bottom"]:
			margin.add_theme_constant_override("margin_%s" % side, 16)
		panel.add_child(margin)
		var body := VBoxContainer.new()
		body.add_theme_constant_override("separation", 8)
		margin.add_child(body)
		var lines_title := Label.new()
		lines_title.text = section.lines_title
		DashboardTheme.style_label(lines_title, 16, DashboardTheme.TEXT, true)
		body.add_child(lines_title)
		for line in section.lines:
			var label := Label.new()
			label.text = str(line)
			DashboardTheme.style_label(label, 14, DashboardTheme.MUTED, false)
			body.add_child(label)
		content.add_child(panel)

	if str(section.summary) != "":
		var summary := Label.new()
		summary.text = section.summary
		summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		DashboardTheme.style_label(summary, 13, DashboardTheme.MUTED, false)
		content.add_child(summary)
