extends Node

signal game_completed(result: Dictionary)
signal settings_changed()
signal career_updated()

var teams: Array[Team] = []
var user_team: Team
var selected_opponent_id: String = "wildcats"
var last_game_result: Dictionary = {}
var game_history: Array[Dictionary] = []
var games_played: int = 0
var training_points: int = 14

# Season & Career state
var season_number: int = 1
var current_week: int = 1
var schedule: Array[Dictionary] = []
var playoff_bracket: Dictionary = {}
var in_playoffs: bool = false
var championships_won: int = 0
var recruit_pool: Array[Player] = []
var notifications: Array[String] = []

var settings: Dictionary = {
	"sfx_volume": 0.8,
	"music_volume": 0.6,
	"music_track": "Arena Hype",
	"game_speed": 1.0,
	"quarter_seconds": 60,
	"difficulty": "Varsity",
	"fullscreen": false,
}

func _ready() -> void:
	start_new_career(false)

func start_new_career(delete_existing_save: bool = false) -> void:
	if delete_existing_save:
		SaveManager.delete_save()
	games_played = 0
	training_points = 14
	season_number = 1
	current_week = 1
	in_playoffs = false
	championships_won = 0
	last_game_result = {}
	game_history.clear()
	playoff_bracket = {}
	notifications = [
		"Welcome Coach! Review your Starting Five and preseason training.",
		"Goal: Qualify Top 4 and win the State Championship.",
	]
	_create_sample_league()
	schedule = SeasonManager.generate_schedule(teams)
	recruit_pool = RecruitingManager.generate_recruit_pool(10)
	_sync_next_opponent()
	career_updated.emit()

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

func get_next_matchup() -> Dictionary:
	if in_playoffs and not playoff_bracket.is_empty():
		var rnd := String(playoff_bracket.get("round", "SEMIFINALS"))
		if rnd == "SEMIFINALS":
			for key in ["semi1", "semi2"]:
				var m: Dictionary = playoff_bracket[key]
				if String(m.winner_id).is_empty() and (m.home_id == user_team.id or m.away_id == user_team.id):
					return {"week": "PLAYOFF SEMI", "home_id": m.home_id, "away_id": m.away_id, "slot": key}
		elif rnd == "FINAL":
			var f: Dictionary = playoff_bracket["final"]
			if String(f.winner_id).is_empty() and (f.home_id == user_team.id or f.away_id == user_team.id):
				return {"week": "STATE FINAL", "home_id": f.home_id, "away_id": f.away_id, "slot": "final"}
		return {}

	for g in schedule:
		if not bool(g.played) and (g.home_id == user_team.id or g.away_id == user_team.id):
			return g
	return {}

func _sync_next_opponent() -> void:
	var nxt := get_next_matchup()
	if not nxt.is_empty():
		selected_opponent_id = String(nxt.away_id) if String(nxt.home_id) == user_team.id else String(nxt.home_id)

func play_game(opponent_id: String) -> void:
	var opponent := get_team(opponent_id)
	if opponent == null or user_team == null or opponent == user_team:
		return
	var result := GameSimulator.simulate(user_team, opponent)
	record_game_result(result)

func record_game_result(result: Dictionary) -> void:
	last_game_result = result.duplicate(true)
	game_history.append(result.duplicate(true))
	var user_score := int(result.get("home_score", 0))
	var opp_score := int(result.get("away_score", 0))
	var won := user_score > opp_score

	var opp := get_team(String(result.get("away_team_id", "")))
	if opp == null or opp == user_team:
		opp = get_selected_opponent()

	# Update records & points
	user_team.points_for += user_score
	user_team.points_against += opp_score
	if won:
		user_team.wins += 1
		user_team.streak = maxi(1, user_team.streak + 1)
		training_points += 4
	else:
		user_team.losses += 1
		user_team.streak = mini(-1, user_team.streak - 1)
		training_points += 2

	if opp != null:
		opp.points_for += opp_score
		opp.points_against += user_score
		if not won:
			opp.wins += 1
			opp.streak = maxi(1, opp.streak + 1)
		else:
			opp.losses += 1
			opp.streak = mini(-1, opp.streak - 1)

	# Accumulate player career stats
	var box_map: Dictionary = {}
	for line in result.get("home_box_score", []):
		if line is Dictionary:
			var pid := String(line.get("player_id", ""))
			if not pid.is_empty():
				box_map[pid] = line
				var p := user_team.get_player_by_id(pid)
				if p != null:
					p.career_stats["games"] = int(p.career_stats["games"]) + 1
					p.career_stats["points"] = int(p.career_stats["points"]) + int(line.get("points", 0))
					p.career_stats["rebounds"] = int(p.career_stats["rebounds"]) + int(line.get("rebounds", 0))
					p.career_stats["assists"] = int(p.career_stats["assists"]) + int(line.get("assists", 0))
					p.career_stats["steals"] = int(p.career_stats["steals"]) + int(line.get("steals", 0))
					p.career_stats["blocks"] = int(p.career_stats["blocks"]) + int(line.get("blocks", 0))

	# Morale, Chemistry, Injury recovery
	MoraleManager.apply_game_morale(user_team, won, box_map)
	ChemistryManager.update_after_game(user_team, won)
	if opp != null:
		ChemistryManager.update_after_game(opp, not won)

	var recovered := InjuryManager.advance_recovery(user_team)
	for msg in recovered:
		_push_notification(msg)

	games_played += 1
	_advance_schedule_or_playoffs(opp, user_score, opp_score, won)
	_sync_next_opponent()
	save_career()
	game_completed.emit(last_game_result)
	career_updated.emit()

func _advance_schedule_or_playoffs(opp: Team, user_score: int, opp_score: int, won: bool) -> void:
	if not in_playoffs:
		# Mark user's scheduled game as played & simulate other games in that week
		var target_week := -1
		for g in schedule:
			if not bool(g.played) and (g.home_id == user_team.id or g.away_id == user_team.id):
				g.played = true
				g.home_score = user_score if g.home_id == user_team.id else opp_score
				g.away_score = opp_score if g.home_id == user_team.id else user_score
				target_week = int(g.week)
				break
		if target_week > 0:
			for g in schedule:
				if int(g.week) == target_week and not bool(g.played):
					var ht := get_team(String(g.home_id))
					var at := get_team(String(g.away_id))
					if ht != null and at != null:
						var sim := GameSimulator.simulate(ht, at)
						var hs := int(sim.home_score)
						var aws := int(sim.away_score)
						g.played = true
						g.home_score = hs
						g.away_score = aws
						ht.points_for += hs
						ht.points_against += aws
						at.points_for += aws
						at.points_against += hs
						if hs > aws:
							ht.wins += 1
							at.losses += 1
						else:
							at.wins += 1
							ht.losses += 1
			current_week = target_week + 1

		# Check if regular season is complete
		var remaining := 0
		for g in schedule:
			if not bool(g.played) and (g.home_id == user_team.id or g.away_id == user_team.id):
				remaining += 1
		if remaining == 0:
			_start_playoffs()
	else:
		_advance_playoffs(opp, user_score, opp_score, won)

func _start_playoffs() -> void:
	var rank := SeasonManager.user_standing_rank(teams, user_team)
	if rank <= 4:
		in_playoffs = true
		playoff_bracket = SeasonManager.build_playoff_bracket(teams)
		_push_notification("PLAYOFFS! %s qualified as #%d seed!" % [user_team.name, rank])
	else:
		_push_notification("Season ended at #%d. Starting Season %d!" % [rank, season_number + 1])
		start_next_season()

func _advance_playoffs(_opp: Team, user_score: int, opp_score: int, won: bool) -> void:
	var rnd := String(playoff_bracket.get("round", "SEMIFINALS"))
	if rnd == "SEMIFINALS":
		for key in ["semi1", "semi2"]:
			var m: Dictionary = playoff_bracket[key]
			if m.home_id == user_team.id or m.away_id == user_team.id:
				m.home_score = user_score if m.home_id == user_team.id else opp_score
				m.away_score = opp_score if m.home_id == user_team.id else user_score
				m.winner_id = user_team.id if won else (m.away_id if m.home_id == user_team.id else m.home_id)
			elif String(m.winner_id).is_empty():
				var ht := get_team(String(m.home_id))
				var at := get_team(String(m.away_id))
				var sim := GameSimulator.simulate(ht, at)
				m.home_score = sim.home_score
				m.away_score = sim.away_score
				m.winner_id = ht.id if int(sim.home_score) > int(sim.away_score) else at.id
		playoff_bracket["final"]["home_id"] = playoff_bracket["semi1"]["winner_id"]
		playoff_bracket["final"]["away_id"] = playoff_bracket["semi2"]["winner_id"]
		playoff_bracket["round"] = "FINAL"
		if won:
			_push_notification("SEMIFINAL WIN! Advancing to the State Championship!")
		else:
			_push_notification("Eliminated in Semifinals. Prepare for next season!")
			start_next_season()
	elif rnd == "FINAL":
		var f: Dictionary = playoff_bracket["final"]
		f.home_score = user_score if f.home_id == user_team.id else opp_score
		f.away_score = opp_score if f.home_id == user_team.id else user_score
		f.winner_id = user_team.id if won else (f.away_id if f.home_id == user_team.id else f.home_id)
		playoff_bracket["champion_id"] = f.winner_id
		playoff_bracket["round"] = "COMPLETE"
		if won:
			championships_won += 1
			training_points += 10
			_push_notification("STATE CHAMPIONS! %s wins the Season %d Championship!" % [user_team.name, season_number])
		else:
			_push_notification("State Runner-Up! Tough loss in the Finals.")
		start_next_season()

func start_next_season() -> void:
	season_number += 1
	current_week = 1
	in_playoffs = false
	for t in teams:
		t.wins = 0
		t.losses = 0
		t.points_for = 0
		t.points_against = 0
		t.streak = 0
		for p in t.roster:
			p.fatigue = 0.0
			p.injury_status = "Healthy"
			p.injury_name = ""
			p.recovery_games = 0
	schedule = SeasonManager.generate_schedule(teams)
	recruit_pool = RecruitingManager.generate_recruit_pool(10)

func _push_notification(msg: String) -> void:
	notifications.push_front(msg)
	if notifications.size() > 8:
		notifications.resize(8)

func update_setting(key: String, value: Variant) -> void:
	settings[key] = value
	if key == "fullscreen":
		var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if bool(value) else DisplayServer.WINDOW_MODE_WINDOWED
		DisplayServer.window_set_mode(mode)
	settings_changed.emit()

func save_career() -> Dictionary:
	var teams_arr: Array[Dictionary] = []
	for t in teams:
		teams_arr.append(t.to_dict())
	var rec_arr: Array[Dictionary] = []
	for r in recruit_pool:
		rec_arr.append(r.to_dict())
	var data := {
		"version": 1,
		"user_team_id": user_team.id if user_team != null else "",
		"selected_opponent_id": selected_opponent_id,
		"games_played": games_played,
		"training_points": training_points,
		"season_number": season_number,
		"current_week": current_week,
		"in_playoffs": in_playoffs,
		"championships_won": championships_won,
		"schedule": schedule,
		"playoff_bracket": playoff_bracket,
		"notifications": notifications,
		"teams": teams_arr,
		"recruit_pool": rec_arr,
		"settings": settings,
	}
	return SaveManager.save_career(data)

func load_career() -> Dictionary:
	var res := SaveManager.load_career()
	if not bool(res.ok):
		return res
	var d: Dictionary = res.data
	teams.clear()
	for td in d.get("teams", []):
		if td is Dictionary:
			teams.append(Team.from_dict(td))
	var uid := String(d.get("user_team_id", ""))
	user_team = get_team(uid)
	if user_team == null and not teams.is_empty():
		user_team = teams[0]
	selected_opponent_id = String(d.get("selected_opponent_id", ""))
	games_played = int(d.get("games_played", 0))
	training_points = int(d.get("training_points", 12))
	season_number = int(d.get("season_number", 1))
	current_week = int(d.get("current_week", 1))
	in_playoffs = bool(d.get("in_playoffs", false))
	championships_won = int(d.get("championships_won", 0))
	schedule.clear()
	for s in d.get("schedule", []):
		if s is Dictionary:
			schedule.append(s)
	playoff_bracket = (d.get("playoff_bracket", {}) as Dictionary).duplicate(true)
	notifications.clear()
	for n in d.get("notifications", []):
		notifications.append(String(n))
	recruit_pool.clear()
	for rd in d.get("recruit_pool", []):
		if rd is Dictionary:
			recruit_pool.append(Player.from_dict(rd))
	_sync_next_opponent()
	career_updated.emit()
	return {"ok": true}

func _create_sample_league() -> void:
	var stars := Team.new("stars", "Salt Lake City Stars", "SLCS", "Salt Lake City", Color("#FF6B00"), Color("#101114"), "Salt Lake Prep Academy", "Stars", "Balanced Offense", "Zone Defense")
	var wildcats := Team.new("wildcats", "West High Wildcats", "WHW", "West Valley", Color("#2878D0"), Color("#FFFFFF"), "West High School", "Wildcats", "Balanced Offense", "Man-to-Man")
	var eagles := Team.new("eagles", "East Ridge Eagles", "ERE", "East Ridge", Color("#1F8A70"), Color("#FFFFFF"), "East Ridge High", "Eagles", "Fast Break", "Full-Court Press")
	var wolves := Team.new("wolves", "North Valley Wolves", "NVW", "North Valley", Color("#6C5CE7"), Color("#FFFFFF"), "North Valley High", "Wolves", "Three-Point Focus", "Zone Defense")
	var titans := Team.new("titans", "Central City Titans", "CCT", "Central City", Color("#D63031"), Color("#FFFFFF"), "Central City High", "Titans", "Inside Scoring", "Man-to-Man")
	var bruins := Team.new("bruins", "Boise Bruins", "BB", "Boise", Color("#2098DE"), Color("#E6F4FF"), "Boise City High", "Bruins", "Motion Offense", "Zone Defense")

	_add_roster(stars, [
		["p01", "Marcus Reed", "PG", 18, 88, 91, 82, 1, 87, 94, 92, "SR", "Playmaker", "Leader"],
		["p02", "Andre Lawson", "SG", 17, 85, 88, 79, 4, 91, 80, 88, "JR", "Sharpshooter", "Competitor"],
		["p03", "Caleb Brooks", "SF", 18, 83, 82, 85, 11, 82, 79, 86, "SR", "All-Around Player", "Team Player"],
		["p04", "Darius King", "PF", 17, 86, 84, 88, 23, 81, 78, 89, "JR", "Slasher", "Competitor"],
		["p05", "Eli Turner", "C", 18, 84, 79, 91, 34, 76, 74, 84, "SR", "Rebounding Specialist", "Quiet Player"],
		["p06", "Noah Bennett", "PG", 16, 77, 79, 73, 5, 76, 83, 85, "SO", "Playmaker", "Ambitious Player"],
		["p07", "Jordan Ellis", "SF", 16, 79, 80, 78, 14, 81, 76, 84, "SO", "Sharpshooter", "Team Player"],
		["p08", "Trey Morgan", "C", 15, 75, 73, 81, 42, 70, 68, 82, "FR", "Defensive Specialist", "Quiet Player"],
	])
	_add_roster(wildcats, [
		["w01", "Isaiah Cole", "PG", 18, 86, 89, 78, 2, 86, 90, 90, "SR", "Playmaker", "Leader"],
		["w02", "Jamal Price", "SG", 17, 87, 90, 79, 7, 92, 81, 86, "JR", "Sharpshooter", "Competitor"],
		["w03", "Luca Hayes", "SF", 17, 81, 82, 80, 12, 82, 78, 83, "JR", "All-Around Player", "Team Player"],
		["w04", "Grant Wallace", "PF", 18, 83, 80, 86, 21, 77, 74, 85, "SR", "Rebounding Specialist", "Team Player"],
		["w05", "Owen Foster", "C", 18, 84, 78, 91, 33, 74, 71, 83, "SR", "Defensive Specialist", "Quiet Player"],
		["w06", "Micah Ross", "PG", 16, 76, 78, 72, 3, 75, 80, 84, "SO", "Playmaker", "Team Player"],
		["w07", "Devon Scott", "SF", 16, 77, 79, 76, 15, 79, 75, 82, "SO", "Slasher", "Ambitious Player"],
		["w08", "Riley Ward", "PF", 15, 74, 74, 77, 25, 72, 69, 80, "FR", "All-Around Player", "Quiet Player"],
	])
	_add_roster(eagles, [
		["e01", "Tyrese Young", "PG", 17, 85, 86, 84, 0, 82, 88, 92, "JR", "Defensive Specialist", "Competitor"],
		["e02", "Cameron Bell", "SG", 18, 83, 84, 85, 8, 83, 79, 88, "SR", "Defensive Specialist", "Leader"],
		["e03", "Ethan James", "SF", 18, 86, 87, 84, 10, 85, 82, 90, "SR", "Slasher", "Competitor"],
		["e04", "Malik Green", "PF", 17, 84, 81, 87, 24, 77, 75, 87, "JR", "Defensive Specialist", "Team Player"],
		["e05", "Victor Stone", "C", 18, 87, 80, 93, 55, 74, 72, 86, "SR", "Rebounding Specialist", "Quiet Player"],
		["e06", "Avery Hill", "PG", 15, 75, 76, 74, 6, 74, 79, 85, "FR", "Playmaker", "Team Player"],
		["e07", "Samir Davis", "SF", 16, 77, 78, 78, 13, 77, 75, 83, "SO", "Slasher", "Emotional Player"],
		["e08", "Parker Cruz", "C", 17, 76, 72, 83, 44, 68, 66, 79, "JR", "Rebounding Specialist", "Quiet Player"],
	])
	_add_roster(wolves, [
		["n01", "Kieran Shaw", "PG", 18, 85, 89, 77, 3, 89, 91, 89, "SR", "Playmaker", "Leader"],
		["n02", "Brayden Fox", "SG", 18, 88, 92, 78, 11, 95, 80, 86, "SR", "Sharpshooter", "Competitor"],
		["n03", "Julian Ortiz", "SF", 17, 84, 87, 78, 22, 90, 79, 85, "JR", "Sharpshooter", "Team Player"],
		["n04", "Cole Mercer", "PF", 17, 81, 83, 80, 31, 84, 75, 83, "JR", "Sharpshooter", "Quiet Player"],
		["n05", "Theo Brooks", "C", 18, 82, 78, 85, 40, 76, 73, 82, "SR", "All-Around Player", "Team Player"],
		["n06", "Leo Vance", "SG", 16, 78, 82, 72, 12, 85, 74, 84, "SO", "Sharpshooter", "Ambitious Player"],
		["n07", "Jonas Reed", "PF", 16, 76, 76, 77, 35, 75, 72, 81, "SO", "All-Around Player", "Team Player"],
	])
	_add_roster(titans, [
		["t01", "Damon Pierce", "PG", 17, 82, 83, 79, 5, 80, 86, 87, "JR", "Playmaker", "Team Player"],
		["t02", "Kobe Gaines", "SG", 18, 83, 85, 79, 9, 82, 78, 86, "SR", "Slasher", "Competitor"],
		["t03", "Roman Tate", "SF", 18, 85, 86, 83, 20, 81, 79, 88, "SR", "Slasher", "Leader"],
		["t04", "Xavier Holt", "PF", 18, 87, 86, 88, 32, 78, 74, 89, "SR", "Rebounding Specialist", "Competitor"],
		["t05", "Andre Titan", "C", 18, 89, 85, 92, 50, 73, 71, 88, "SR", "Rebounding Specialist", "Leader"],
		["t06", "Miles Holloway", "PF", 16, 78, 77, 81, 41, 72, 70, 84, "SO", "Rebounding Specialist", "Quiet Player"],
		["t07", "Tariq Benson", "PG", 16, 76, 77, 74, 1, 75, 80, 85, "SO", "Playmaker", "Ambitious Player"],
	])
	_add_roster(bruins, [
		["b01", "Mason Webb", "PG", 17, 84, 86, 79, 4, 84, 89, 88, "JR", "Playmaker", "Team Player"],
		["b02", "Jaden Cole", "SG", 18, 84, 87, 78, 10, 88, 80, 85, "SR", "Sharpshooter", "Competitor"],
		["b03", "Eliot Grant", "SF", 17, 82, 83, 81, 15, 82, 79, 84, "JR", "All-Around Player", "Leader"],
		["b04", "Bryce Ford", "PF", 18, 83, 81, 84, 24, 78, 76, 85, "SR", "All-Around Player", "Team Player"],
		["b05", "Noah Cage", "C", 18, 83, 79, 87, 30, 74, 72, 83, "SR", "Defensive Specialist", "Quiet Player"],
		["b06", "Carter Flynn", "SG", 16, 76, 78, 74, 7, 80, 74, 82, "SO", "Sharpshooter", "Team Player"],
		["b07", "Owen Cruz", "C", 15, 74, 72, 78, 45, 69, 68, 80, "FR", "Rebounding Specialist", "Quiet Player"],
	])

	wildcats.chemistry = 84.0
	eagles.chemistry = 78.0
	wolves.chemistry = 80.0
	titans.chemistry = 82.0
	bruins.chemistry = 76.0
	stars.chemistry = 75.0

	teams = [stars, wildcats, eagles, wolves, titans, bruins]
	for t in teams:
		ChemistryManager.seed_initial_relationships(t)
	user_team = stars

func _add_roster(team: Team, player_data: Array) -> void:
	for i in range(player_data.size()):
		var row: Array = player_data[i]
		var p := Player.new(
			row[0], row[1], row[2], row[3], row[4], row[5], row[6],
			row[7], row[8], row[9], row[10], row[11],
			row[12] if row.size() > 12 else "",
			row[13] if row.size() > 13 else ""
		)
		p.team_id = team.id
		p.role = "Starter" if i < 5 else ("Sixth Man" if i == 5 else "Rotation")
		team.roster.append(p)
