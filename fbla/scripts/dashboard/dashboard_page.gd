extends ScrollContainer
class_name DashboardPage

const METRIC_CARD := preload("res://scenes/components/metric_card.tscn")
const PLAYER_CARD := preload("res://scenes/components/player_card.tscn")
const MATCHUP_ROW := preload("res://scenes/components/matchup_row.tscn")
const PERFORMANCE_BAR := preload("res://scenes/components/performance_bar.tscn")

@onready var page_title: Label = $Margin/Content/Header/Titles/PageTitle
@onready var page_sub: Label = $Margin/Content/Header/Titles/PageSub
@onready var status_chip: Label = $Margin/Content/Header/StatusChip
@onready var overview_heading: Label = $Margin/Content/OverviewHeading
@onready var overview_grid: GridContainer = $Margin/Content/OverviewGrid
@onready var form_caption: Label = $Margin/Content/FormRow/FormCaption
@onready var form_hint: Label = $Margin/Content/FormRow/FormHint
@onready var form_pills: HBoxContainer = $Margin/Content/FormRow/FormPills
@onready var players_heading: Label = $Margin/Content/PlayersHeading
@onready var players_sub: Label = $Margin/Content/PlayersSub
@onready var player_flow: HFlowContainer = $Margin/Content/PlayerFlow
@onready var recent_heading: Label = $Margin/Content/GamesGrid/RecentPanel/RecentMargin/RecentBody/RecentHeading
@onready var recent_sub: Label = $Margin/Content/GamesGrid/RecentPanel/RecentMargin/RecentBody/RecentSub
@onready var recent_list: VBoxContainer = $Margin/Content/GamesGrid/RecentPanel/RecentMargin/RecentBody/RecentList
@onready var upcoming_heading: Label = $Margin/Content/GamesGrid/UpcomingPanel/UpcomingMargin/UpcomingBody/UpcomingHeading
@onready var upcoming_sub: Label = $Margin/Content/GamesGrid/UpcomingPanel/UpcomingMargin/UpcomingBody/UpcomingSub
@onready var upcoming_list: VBoxContainer = $Margin/Content/GamesGrid/UpcomingPanel/UpcomingMargin/UpcomingBody/UpcomingList
@onready var performance_heading: Label = $Margin/Content/PerformancePanel/PerformanceMargin/PerformanceBody/PerformanceHeading
@onready var performance_sub: Label = $Margin/Content/PerformancePanel/PerformanceMargin/PerformanceBody/PerformanceSub
@onready var performance_note: Label = $Margin/Content/PerformancePanel/PerformanceMargin/PerformanceBody/PerformanceNote
@onready var performance_list: VBoxContainer = $Margin/Content/PerformancePanel/PerformanceMargin/PerformanceBody/PerformanceList


func _ready() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	_style_static()
	_populate()
	resized.connect(_apply_layout)
	_apply_layout()


func _apply_layout() -> void:
	if size.x < 80:
		return
	overview_grid.columns = 1 if size.x < 760 else 3
	$Margin/Content/GamesGrid.columns = 1 if size.x < 860 else 2


func _style_static() -> void:
	DashboardTheme.style_label(page_title, 26, DashboardTheme.TEXT, true)
	DashboardTheme.style_label(page_sub, 14, DashboardTheme.MUTED, false)
	DashboardTheme.style_label(status_chip, 13, DashboardTheme.BLUE, true)
	for heading in [overview_heading, players_heading, recent_heading, upcoming_heading, performance_heading]:
		DashboardTheme.style_label(heading, 18, DashboardTheme.TEXT, true)
	for caption in [form_caption, recent_sub, upcoming_sub, players_sub, performance_sub]:
		DashboardTheme.style_label(caption, 13, DashboardTheme.MUTED, false)
	DashboardTheme.style_label(form_hint, 12, DashboardTheme.MUTED, false)
	performance_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DashboardTheme.style_label(performance_note, 12, DashboardTheme.MUTED, false)
	page_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for panel in [$Margin/Content/GamesGrid/RecentPanel, $Margin/Content/GamesGrid/UpcomingPanel, $Margin/Content/PerformancePanel]:
		panel.add_theme_stylebox_override("panel", DashboardTheme.panel_style(DashboardTheme.PANEL))


func _populate() -> void:
	var data := SampleDashboardData.snapshot()
	page_sub.text = data.dashboard_subtitle
	status_chip.text = data.status_chip
	players_sub.text = data.players_subtitle
	_clear(overview_grid)
	for metric in data.metrics:
		var card := METRIC_CARD.instantiate() as MetricCard
		card.setup(metric.eyebrow, metric.value, metric.detail, bool(metric.emphasize))
		overview_grid.add_child(card)
	_clear(form_pills)
	for result in data.form:
		form_pills.add_child(DashboardTheme.make_result_pill(str(result)))
	_clear(player_flow)
	for player in data.players:
		var card := PLAYER_CARD.instantiate() as PlayerCard
		card.setup(player)
		player_flow.add_child(card)
	_fill_games(recent_list, data.recent_games)
	_fill_games(upcoming_list, data.upcoming_games)
	_clear(performance_list)
	for item in data.performance:
		var bar := PERFORMANCE_BAR.instantiate() as PerformanceBar
		bar.setup(item)
		performance_list.add_child(bar)


func _fill_games(parent: VBoxContainer, games: Array) -> void:
	_clear(parent)
	for game in games:
		var row := MATCHUP_ROW.instantiate() as MatchupRow
		row.setup(game)
		parent.add_child(row)


func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.free()
