extends Control

const DASHBOARD_SCENE := preload("res://scenes/dashboard/dashboard_page.tscn")
const PLACEHOLDER_SCENE := preload("res://scenes/screens/section_placeholder.tscn")
const SIDEBAR_BUTTON := preload("res://scenes/components/sidebar_button.tscn")

const NAVIGATION: Array[Array] = [
	["dashboard", "Dashboard"],
	["my_team", "My Team"],
	["players", "Players"],
	["statistics", "Statistics"],
	["schedule", "Schedule"],
	["league", "League"],
]

@onready var sidebar: PanelContainer = $Layout/Sidebar
@onready var side_rule: ColorRect = $Layout/SideRule
@onready var brand: Label = $Layout/Sidebar/SidebarMargin/SidebarStack/BrandBlock/Brand
@onready var brand_sub: Label = $Layout/Sidebar/SidebarMargin/SidebarStack/BrandBlock/BrandSub
@onready var nav_list: VBoxContainer = $Layout/Sidebar/SidebarMargin/SidebarStack/NavList
@onready var season_foot: Label = $Layout/Sidebar/SidebarMargin/SidebarStack/SeasonFoot
@onready var top_bar: PanelContainer = $Layout/MainColumn/TopBar
@onready var team_name: Label = $Layout/MainColumn/TopBar/TopMargin/TopRow/Heading/TeamName
@onready var season_label: Label = $Layout/MainColumn/TopBar/TopMargin/TopRow/Heading/SeasonLabel
@onready var notify_button: Button = $Layout/MainColumn/TopBar/TopMargin/TopRow/NotifyButton
@onready var profile_button: Button = $Layout/MainColumn/TopBar/TopMargin/TopRow/ProfileButton
@onready var top_rule: ColorRect = $Layout/MainColumn/TopRule
@onready var page_host: MarginContainer = $Layout/MainColumn/PageHost

var _nav_buttons: Array[SidebarButton] = []
var _popover: PanelContainer
var _popover_kind := ""
var _anchor: Control


func _ready() -> void:
	DashboardTheme.apply(self)
	_style_chrome()
	_fill_header()
	_build_navigation()
	_show_section("dashboard")
	notify_button.pressed.connect(_on_notify_pressed)
	profile_button.pressed.connect(_on_profile_pressed)


func _style_chrome() -> void:
	$Background.color = DashboardTheme.NAVY
	sidebar.add_theme_stylebox_override("panel", DashboardTheme.panel_style(DashboardTheme.SIDEBAR, 0, DashboardTheme.SIDEBAR))
	top_bar.add_theme_stylebox_override("panel", DashboardTheme.panel_style(DashboardTheme.TOPBAR, 0, DashboardTheme.TOPBAR))
	side_rule.color = DashboardTheme.LINE
	top_rule.color = DashboardTheme.LINE
	DashboardTheme.style_label(brand, 20, DashboardTheme.TEXT, true)
	DashboardTheme.style_label(brand_sub, 11, DashboardTheme.MUTED, true)
	DashboardTheme.style_label(season_foot, 12, DashboardTheme.MUTED, false)
	DashboardTheme.style_label(team_name, 20, DashboardTheme.TEXT, true)
	DashboardTheme.style_label(season_label, 13, DashboardTheme.MUTED, false)
	team_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	season_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _fill_header() -> void:
	var data := SampleDashboardData.snapshot()
	team_name.text = data.team_name
	season_label.text = "%s  ·  %s" % [data.season_label, data.header_detail]
	season_foot.text = data.sidebar_foot
	notify_button.text = "Alerts  %d" % data.notifications.size()


func _build_navigation() -> void:
	for child in nav_list.get_children():
		nav_list.remove_child(child)
		child.free()
	_nav_buttons.clear()
	for item in NAVIGATION:
		var button := SIDEBAR_BUTTON.instantiate() as SidebarButton
		button.setup(item[0], item[1])
		button.section_selected.connect(_show_section)
		nav_list.add_child(button)
		_nav_buttons.append(button)


func _show_section(section_id: String) -> void:
	_close_menu()
	for button in _nav_buttons:
		button.set_selected(button.section_id == section_id)
	for child in page_host.get_children():
		page_host.remove_child(child)
		child.free()
	if section_id == "dashboard":
		page_host.add_child(DASHBOARD_SCENE.instantiate())
		return
	var page := PLACEHOLDER_SCENE.instantiate() as SectionPlaceholder
	page.setup(section_id)
	page_host.add_child(page)


func _on_notify_pressed() -> void:
	var data := SampleDashboardData.snapshot()
	_toggle_menu("alerts", notify_button, "Notifications", data.notifications)


func _on_profile_pressed() -> void:
	var data := SampleDashboardData.snapshot()
	_toggle_menu("profile", profile_button, "Profile", [data.gm_name, data.gm_role, data.team_name])


func _toggle_menu(kind: String, anchor: Button, title: String, lines: Array) -> void:
	if _popover != null and _popover_kind == kind:
		_close_menu()
		return
	_close_menu()
	_popover_kind = kind
	_anchor = anchor
	_popover = PanelContainer.new()
	_popover.top_level = true
	_popover.z_index = 20
	_popover.mouse_filter = MOUSE_FILTER_STOP
	_popover.custom_minimum_size = Vector2(300, 0)
	_popover.add_theme_stylebox_override("panel", DashboardTheme.panel_style(DashboardTheme.PANEL_RAISED, 8, DashboardTheme.BLUE))
	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_%s" % side, 14)
	_popover.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)
	var heading := Label.new()
	heading.text = title
	DashboardTheme.style_label(heading, 13, DashboardTheme.BLUE, true)
	box.add_child(heading)
	for line in lines:
		var label := Label.new()
		label.text = str(line)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = 272
		DashboardTheme.style_label(label, 13, DashboardTheme.TEXT, false)
		box.add_child(label)
	add_child(_popover)
	call_deferred("_place_popover", anchor)


func _place_popover(anchor: Control) -> void:
	if _popover == null:
		return
	var pop_size := _popover.get_combined_minimum_size()
	_popover.size = pop_size
	var x := anchor.global_position.x + anchor.size.x - pop_size.x
	var y := anchor.global_position.y + anchor.size.y + 8.0
	x = clampf(x, 8.0, maxf(8.0, size.x - pop_size.x - 8.0))
	_popover.global_position = Vector2(x, y)


func _close_menu() -> void:
	if _popover != null:
		_popover.queue_free()
		_popover = null
	_popover_kind = ""
	_anchor = null


func _input(event: InputEvent) -> void:
	if _popover == null or not (event is InputEventMouseButton) or not event.pressed:
		return
	var click := event as InputEventMouseButton
	if _popover.get_global_rect().has_point(click.global_position):
		return
	if _anchor != null and _anchor.get_global_rect().has_point(click.global_position):
		return
	_close_menu()
