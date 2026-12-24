extends Node

signal game_completed(result: Dictionary)

var teams: Array[Team] = []
var user_team: Team
var last_game_result: Dictionary = {}
var game_history: Array[Dictionary] = []
var games_played: int = 0

func _ready() -> void:
	_create_sample_league()

func get_team(team_id: String) -> Team:
	for team in teams:
		if team.id == team_id:
			return team
	return null

func play_game(opponent_id: String) -> void:
	var opponent := get_team(opponent_id)
	if opponent == null or user_team == null or opponent == user_team:
		return

	last_game_result = GameSimulator.simulate(user_team, opponent)
	game_history.append(last_game_result.duplicate(true))
	var user_score := int(last_game_result.home_score)
	var opponent_score := int(last_game_result.away_score)
	if user_score > opponent_score:
		user_team.wins += 1
	else:
		user_team.losses += 1
	games_played += 1
	game_completed.emit(last_game_result)

func _create_sample_league() -> void:
	var pioneers := Team.new("pioneers", "Portland Pioneers", "POR", "Portland")
	var waves := Team.new("waves", "Harbor City Waves", "HCW", "Harbor City")
	var outlaws := Team.new("outlaws", "Canyon Ridge Outlaws", "CRO", "Canyon Ridge")
	_add_roster(pioneers, [
		["p01", "Marcus Reed", "PG", 27, 88, 91, 76],
		["p02", "Andre Lawson", "SG", 25, 84, 87, 72],
		["p03", "Caleb Brooks", "SF", 29, 82, 81, 82],
		["p04", "Darius King", "PF", 26, 85, 83, 86],
		["p05", "Eli Turner", "C", 31, 83, 78, 91],
		["p06", "Noah Bennett", "PG", 22, 76, 78, 70],
		["p07", "Jordan Ellis", "SF", 24, 78, 80, 77],
		["p08", "Trey Morgan", "C", 23, 74, 72, 81],
	])
	_add_roster(waves, [
		["w01", "Isaiah Cole", "PG", 28, 86, 89, 74],
		["w02", "Jamal Price", "SG", 26, 87, 90, 75],
		["w03", "Luca Hayes", "SF", 25, 80, 82, 78],
		["w04", "Grant Wallace", "PF", 30, 82, 79, 87],
		["w05", "Owen Foster", "C", 27, 84, 77, 92],
		["w06", "Micah Ross", "PG", 23, 75, 78, 69],
		["w07", "Devon Scott", "SF", 24, 77, 79, 76],
		["w08", "Riley Ward", "PF", 22, 73, 74, 77],
	])
	_add_roster(outlaws, [
		["o01", "Tyrese Young", "PG", 24, 85, 89, 72],
		["o02", "Cameron Bell", "SG", 29, 82, 84, 77],
		["o03", "Ethan James", "SF", 27, 86, 87, 80],
		["o04", "Malik Green", "PF", 25, 83, 82, 85],
		["o05", "Victor Stone", "C", 30, 88, 82, 95],
		["o06", "Avery Hill", "PG", 21, 74, 77, 68],
		["o07", "Samir Davis", "SF", 23, 76, 79, 73],
		["o08", "Parker Cruz", "C", 26, 75, 71, 83],
	])
	teams = [pioneers, waves, outlaws]
	user_team = pioneers

func _add_roster(team: Team, player_data: Array) -> void:
	for row in player_data:
		team.roster.append(Player.new(row[0], row[1], row[2], row[3], row[4], row[5], row[6]))