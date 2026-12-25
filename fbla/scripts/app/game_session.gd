#Setting up Teams and Names

extends Node

signal game_completed(result: Dictionary)
signal settings_changed()

var teams: Array[Team] = []
var user_team: Team
var selected_opponent_id: String = "waves"
var last_game_result: Dictionary = {}
var game_history: Array[Dictionary] = []
var games_played: int = 0
var training_points: int = 12

var settings: Dictionary = {
	"sfx_volume": 0.8,
	"music_volume": 0.6,
	"game_speed": 1.0,
	"quarter_seconds": 60,
	"difficulty": "Varsity",
	"fullscreen": false,
}

func _ready() -> void:
	_create_sample_league()

func get_team(team_id: String) -> Team:
	for team in teams:
		if team.id == team_id:
			return team
	return null

func get_selected_opponent() -> Team:
	var opponent := get_team(selected_opponent_id)
	if opponent != null and opponent != user_team:
		return opponent
	for team in teams:
		if team != user_team:
			selected_opponent_id = team.id
			return team
	return null

func play_game(opponent_id: String) -> void:
	var opponent := get_team(opponent_id)
	if opponent == null or user_team == null or opponent == user_team:
		return
	var result := GameSimulator.simulate(user_team, opponent)
	record_game_result(result)

func record_game_result(result: Dictionary) -> void:
	last_game_result = result.duplicate(true)
	game_history.append(result.duplicate(true))
	var user_score := int(result.home_score)
	var opponent_score := int(result.away_score)
	if user_score > opponent_score:
		user_team.wins += 1
		training_points += 4
	else:
		user_team.losses += 1
		training_points += 2
	games_played += 1
	game_completed.emit(last_game_result)

func update_setting(key: String, value: Variant) -> void:
	settings[key] = value
	if key == "fullscreen":
		var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if bool(value) else DisplayServer.WINDOW_MODE_WINDOWED
		DisplayServer.window_set_mode(mode)
	settings_changed.emit()

func _create_sample_league() -> void:
	var pioneers := Team.new(
		"pioneers",
		"Salt Lake City Stars",
		"SLCS",
		"Salt Lake City",
		Color("#9d91f9ff"),
		Color("#020202ff"),
		"Salt Lake Prep Academy",
		"Stars"
	)
	var waves := Team.new(
		"Bruins",
		"Boise Bruins",
		"BB",
		"Boise",
		Color("#2098deff"),
		Color("#E6F4FF"),
		"Boise City High",
		"Bruins"
	)
	var outlaws := Team.new(
		"outlaws",
		"Canyon Ridge Outlaws",
		"CRO",
		"Canyon Ridge",
		Color("#E74C3C"),
		Color("#FFFFFF"),
		"Canyon Ridge High",
		"Outlaws"
	)
	# [id, name, pos, age, ovr, off, def, jersey, shooting, passing, stamina, year]
	_add_roster(pioneers, [
		["p01", "Marcus Reed", "PG", 18, 88, 91, 82, 1, 87, 94, 92, "SR"],
		["p02", "Andre Lawson", "SG", 17, 85, 88, 79, 4, 91, 80, 88, "JR"],
		["p03", "Caleb Brooks", "SF", 18, 83, 82, 85, 11, 82, 79, 86, "SR"],
		["p04", "Darius King", "PF", 17, 86, 84, 88, 23, 81, 78, 89, "JR"],
		["p05", "Eli Turner", "C", 18, 84, 79, 91, 34, 76, 74, 84, "SR"],
		["p06", "Noah Bennett", "PG", 16, 77, 79, 73, 5, 76, 83, 85, "SO"],
		["p07", "Jordan Ellis", "SF", 16, 79, 80, 78, 14, 81, 76, 84, "SO"],
		["p08", "Trey Morgan", "C", 15, 75, 73, 81, 42, 70, 68, 82, "FR"],
	])
	_add_roster(waves, [
		["w01", "Isaiah Cole", "PG", 18, 86, 89, 78, 2, 86, 90, 90, "SR"],
		["w02", "Jamal Price", "SG", 17, 87, 90, 79, 7, 92, 81, 86, "JR"],
		["w03", "Luca Hayes", "SF", 17, 81, 82, 80, 12, 82, 78, 83, "JR"],
		["w04", "Grant Wallace", "PF", 18, 83, 80, 86, 21, 77, 74, 85, "SR"],
		["w05", "Owen Foster", "C", 18, 84, 78, 91, 33, 74, 71, 83, "SR"],
		["w06", "Micah Ross", "PG", 16, 76, 78, 72, 3, 75, 80, 84, "SO"],
		["w07", "Devon Scott", "SF", 16, 77, 79, 76, 15, 79, 75, 82, "SO"],
		["w08", "Riley Ward", "PF", 15, 74, 74, 77, 25, 72, 69, 80, "FR"],
	])
	_add_roster(outlaws, [
		["o01", "Tyrese Young", "PG", 17, 85, 88, 77, 0, 85, 89, 91, "JR"],
		["o02", "Cameron Bell", "SG", 18, 83, 85, 80, 8, 86, 79, 84, "SR"],
		["o03", "Ethan James", "SF", 18, 86, 87, 83, 10, 87, 82, 88, "SR"],
		["o04", "Malik Green", "PF", 17, 84, 82, 86, 24, 79, 76, 87, "JR"],
		["o05", "Victor Stone", "C", 18, 88, 82, 94, 55, 76, 73, 85, "SR"],
		["o06", "Avery Hill", "PG", 15, 75, 77, 70, 6, 74, 79, 83, "FR"],
		["o07", "Samir Davis", "SF", 16, 77, 79, 74, 13, 78, 75, 81, "SO"],
		["o08", "Parker Cruz", "C", 17, 76, 72, 83, 44, 68, 66, 79, "JR"],
	])
	teams = [pioneers, waves, outlaws]
	user_team = pioneers

func _add_roster(team: Team, player_data: Array) -> void:
	for row in player_data:
		team.roster.append(Player.new(
			row[0], row[1], row[2], row[3], row[4], row[5], row[6],
			row[7], row[8], row[9], row[10], row[11]
		))
