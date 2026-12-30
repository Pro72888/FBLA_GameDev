extends Node

signal game_completed(result: Dictionary)
signal settings_changed()
signal career_updated()

const LEVELS := ["Frosh", "JV", "Varsity"]

var teams: Array[Team] = []
var user_team: Team
var selected_opponent_id: String = "wildcats"
var last_game_result: Dictionary = {}
var game_history: Array[Dictionary] = []
var games_played: int = 0
var training_points: int = 14

# Season & Career state
var high_school_level: String = "Varsity" # Frosh, JV, Varsity
var selected_start_level: String = "Varsity"
var tryouts_completed: bool = false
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
	_init_default_league("Varsity")

func _init_default_league(level: String) -> void:
	high_school_level = level if LEVELS.has(level) else "Varsity"
	settings["difficulty"] = high_school_level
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
		"Welcome Coach! Host 2-day tryouts to select 8–11 players.",
		"Play an 8-game season, then enter the 16-team Championship Bracket.",
	]
	_create_sample_league(high_school_level)
	schedule = SeasonManager.generate_schedule(teams)
	recruit_pool = RecruitingManager.generate_recruit_pool(10)
	_sync_next_opponent()

func start_new_career(delete_existing_save: bool = false, level: String = "") -> void:
	if delete_existing_save:
		SaveManager.delete_save()
	var chosen := level if not level.is_empty() else selected_start_level
	tryouts_completed = false
	_init_default_league(chosen)
	career_updated.emit()

func finalize_tryout_roster(selected_players: Array[Player]) -> void:
	if user_team == null or selected_players.is_empty():
		return
	var used_nums: Array[int] = []
	user_team.roster.clear()
	for i in range(selected_players.size()):
		var p: Player = selected_players[i]
		while used_nums.has(p.jersey_number) or p.jersey_number <= 0:
			p.jersey_number = ((p.jersey_number + 1) % 55) + 1
		used_nums.append(p.jersey_number)
		p.team_id = user_team.id
		p.morale = 86.0
		p.fatigue = 4.0
		p.injury_status = "Healthy"
		p.injury_name = ""
		p.recovery_games = 0
		if i < 5:
			p.role = "Starter"
		elif i == 5:
			p.role = "Sixth Man"
		elif i < 8:
			p.role = "Rotation"
		else:
			p.role = "Bench"
		user_team.roster.append(p)
	ChemistryManager.seed_initial_relationships(user_team)
	user_team.chemistry = 80.0
	tryouts_completed = true
	notifications = [
		"Roster locked! %d %s players made the cut." % [user_team.roster.size(), high_school_level],
		"Season %d is underway — 8 regular season games before the 16-team Championship!" % season_number,
	]
	_sync_next_opponent()
	save_career()
	career_updated.emit()

func level_rating_offset(level: String = "") -> int:
	var lv := level if not level.is_empty() else high_school_level
	match lv:
		"Frosh":
			return -12
		"JV":
			return -5
		_:
			return 0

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
		return SeasonManager.user_match_in_bracket(playoff_bracket, user_team.id)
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
							ht.streak = maxi(1, ht.streak + 1)
							at.losses += 1
							at.streak = mini(-1, at.streak - 1)
						else:
							at.wins += 1
							at.streak = maxi(1, at.streak + 1)
							ht.losses += 1
							ht.streak = mini(-1, ht.streak - 1)
			current_week = target_week + 1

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
	in_playoffs = true
	playoff_bracket = SeasonManager.build_playoff_bracket(teams)
	_push_notification("PLAYOFFS! %s enters the 16-Team Bracket as the #%d seed!" % [user_team.name, rank])

func _advance_playoffs(_opp: Team, user_score: int, opp_score: int, won: bool) -> void:
	if playoff_bracket.is_empty():
		return
	var rnd := String(playoff_bracket.get("round", "ROUND OF 16"))
	var key := SeasonManager.round_key(rnd)
	if key.is_empty() or not playoff_bracket.has(key):
		return

	var matches: Array = playoff_bracket[key]
	for i in range(matches.size()):
		var m: Dictionary = matches[i]
		if not String(m.get("winner_id", "")).is_empty():
			continue
		var hid := String(m.get("home_id", ""))
		var aid := String(m.get("away_id", ""))
		if hid == user_team.id or aid == user_team.id:
			m["home_score"] = user_score if hid == user_team.id else opp_score
			m["away_score"] = opp_score if hid == user_team.id else user_score
			m["winner_id"] = user_team.id if won else (aid if hid == user_team.id else hid)
		else:
			var ht := get_team(hid)
			var at := get_team(aid)
			if ht != null and at != null:
				var sim := GameSimulator.simulate(ht, at)
				var hs := int(sim.home_score)
				var aws := int(sim.away_score)
				m["home_score"] = hs
				m["away_score"] = aws
				m["winner_id"] = ht.id if hs >= aws else at.id

	# Advance winners into next round
	var next_rnd := SeasonManager.next_round_name(rnd)
	var next_key := SeasonManager.round_key(next_rnd)
	if not next_key.is_empty() and playoff_bracket.has(next_key):
		var next_matches: Array = playoff_bracket[next_key]
		for i in range(next_matches.size()):
			var m1: Dictionary = matches[i * 2]
			var m2: Dictionary = matches[i * 2 + 1]
			var w1 := String(m1.get("winner_id", ""))
			var w2 := String(m2.get("winner_id", ""))
			var nm: Dictionary = next_matches[i]
			nm["home_id"] = w1
			nm["away_id"] = w2
			nm["home_seed"] = int(m1.home_seed) if w1 == String(m1.home_id) else int(m1.away_seed)
			nm["away_seed"] = int(m2.home_seed) if w2 == String(m2.home_id) else int(m2.away_seed)
		playoff_bracket["round"] = next_rnd
		if won:
			_push_notification("%s WIN! Advancing to the %s!" % [rnd, next_rnd])
		else:
			playoff_bracket["eliminated_user"] = true
			_simulate_remaining_bracket_to_champion()
			_push_notification("Eliminated in %s. Check the Brackets page for the champion!" % rnd)
	else:
		var fin: Dictionary = matches[0]
		var champ_id := String(fin.get("winner_id", ""))
		playoff_bracket["champion_id"] = champ_id
		playoff_bracket["round"] = "COMPLETE"
		if won:
			championships_won += 1
			training_points += 10
			_push_notification("CHAMPIONS! %s wins the %s Championship!" % [user_team.name, high_school_level])
		else:
			playoff_bracket["eliminated_user"] = true
			_push_notification("Runner-Up! Tough loss in the Championship Game.")

func _simulate_remaining_bracket_to_champion() -> void:
	while String(playoff_bracket.get("round", "COMPLETE")) != "COMPLETE":
		var rnd := String(playoff_bracket.get("round", "COMPLETE"))
		var key := SeasonManager.round_key(rnd)
		if key.is_empty():
			break
		var matches: Array = playoff_bracket[key]
		for i in range(matches.size()):
			var m: Dictionary = matches[i]
			if not String(m.get("winner_id", "")).is_empty():
				continue
			var ht := get_team(String(m.get("home_id", "")))
			var at := get_team(String(m.get("away_id", "")))
			if ht != null and at != null:
				var sim := GameSimulator.simulate(ht, at)
				m["home_score"] = int(sim.home_score)
				m["away_score"] = int(sim.away_score)
				m["winner_id"] = ht.id if int(sim.home_score) >= int(sim.away_score) else at.id
		var next_rnd := SeasonManager.next_round_name(rnd)
		var next_key := SeasonManager.round_key(next_rnd)
		if not next_key.is_empty():
			var next_matches: Array = playoff_bracket[next_key]
			for i in range(next_matches.size()):
				var m1: Dictionary = matches[i * 2]
				var m2: Dictionary = matches[i * 2 + 1]
				var w1 := String(m1.get("winner_id", ""))
				var w2 := String(m2.get("winner_id", ""))
				var nm: Dictionary = next_matches[i]
				nm["home_id"] = w1
				nm["away_id"] = w2
				nm["home_seed"] = int(m1.home_seed) if w1 == String(m1.home_id) else int(m1.away_seed)
				nm["away_seed"] = int(m2.home_seed) if w2 == String(m2.home_id) else int(m2.away_seed)
			playoff_bracket["round"] = next_rnd
		else:
			playoff_bracket["champion_id"] = String(matches[0].get("winner_id", ""))
			playoff_bracket["round"] = "COMPLETE"

func start_next_season() -> void:
	season_number += 1
	current_week = 1
	in_playoffs = false
	playoff_bracket = {}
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
	_sync_next_opponent()
	_push_notification("Season %d tipped off! New 8-game schedule is ready." % season_number)
	save_career()
	career_updated.emit()

func _push_notification(msg: String) -> void:
	notifications.push_front(msg)
	if notifications.size() > 8:
		notifications.resize(8)

func update_setting(key: String, value: Variant) -> void:
	settings[key] = value
	if key == "difficulty" and LEVELS.has(String(value)):
		high_school_level = String(value)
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
		"version": 2,
		"user_team_id": user_team.id if user_team != null else "",
		"selected_opponent_id": selected_opponent_id,
		"high_school_level": high_school_level,
		"tryouts_completed": tryouts_completed,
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
	high_school_level = String(d.get("high_school_level", "Varsity"))
	tryouts_completed = bool(d.get("tryouts_completed", true))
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
	var saved_settings: Variant = d.get("settings", {})
	if saved_settings is Dictionary:
		for sk in (saved_settings as Dictionary):
			settings[sk] = saved_settings[sk]
	_sync_next_opponent()
	career_updated.emit()
	return {"ok": true}

func _create_sample_league(level: String = "Varsity") -> void:
	var offset := level_rating_offset(level)
	var team_defs: Array = [
		["stars", "Salt Lake City Stars", "SLCS", "Salt Lake City", Color("#FF6B00"), Color("#101114"), "Salt Lake Prep Academy", "Stars", "Balanced Offense", "Zone Defense", 84],
		["wildcats", "West High Wildcats", "WHW", "West Valley", Color("#2878D0"), Color("#FFFFFF"), "West High School", "Wildcats", "Balanced Offense", "Man-to-Man", 83],
		["eagles", "East Ridge Eagles", "ERE", "East Ridge", Color("#1F8A70"), Color("#FFFFFF"), "East Ridge High", "Eagles", "Fast Break", "Full-Court Press", 82],
		["wolves", "North Valley Wolves", "NVW", "North Valley", Color("#6C5CE7"), Color("#FFFFFF"), "North Valley High", "Wolves", "Three-Point Focus", "Zone Defense", 82],
		["titans", "Central City Titans", "CCT", "Central City", Color("#D63031"), Color("#FFFFFF"), "Central City High", "Titans", "Inside Scoring", "Man-to-Man", 83],
		["bruins", "Boise Bruins", "BB", "Boise", Color("#2098DE"), Color("#E6F4FF"), "Boise City High", "Bruins", "Motion Offense", "Zone Defense", 80],
		["hawks", "Highland Hawks", "HH", "Highland", Color("#E17055"), Color("#FFFFFF"), "Highland High School", "Hawks", "Fast Break", "Man-to-Man", 79],
		["knights", "Oakridge Knights", "ORK", "Oakridge", Color("#00A8CC"), Color("#FFFFFF"), "Oakridge Academy", "Knights", "Balanced Offense", "Zone Defense", 81],
		["lions", "Liberty Lions", "LL", "Liberty", Color("#FDCB6E"), Color("#101114"), "Liberty High School", "Lions", "Inside Scoring", "Man-to-Man", 78],
		["panthers", "Pinecrest Panthers", "PP", "Pinecrest", Color("#00B894"), Color("#FFFFFF"), "Pinecrest High", "Panthers", "Motion Offense", "Zone Defense", 80],
		["cougars", "Cedar Creek Cougars", "CCC", "Cedar Creek", Color("#0984E3"), Color("#FFFFFF"), "Cedar Creek High", "Cougars", "Three-Point Focus", "Man-to-Man", 77],
		["mustangs", "Mesa Mustangs", "MM", "Mesa", Color("#E84393"), Color("#FFFFFF"), "Mesa High School", "Mustangs", "Fast Break", "Zone Defense", 79],
		["falcons", "Foothill Falcons", "FF", "Foothill", Color("#636E72"), Color("#FFFFFF"), "Foothill Prep", "Falcons", "Balanced Offense", "Man-to-Man", 76],
		["bears", "Bayside Bears", "BSB", "Bayside", Color("#C0392B"), Color("#FFFFFF"), "Bayside High School", "Bears", "Inside Scoring", "Zone Defense", 81],
		["sharks", "Silverlake Sharks", "SLS", "Silverlake", Color("#16A085"), Color("#FFFFFF"), "Silverlake High", "Sharks", "Motion Offense", "Man-to-Man", 78],
		["thunder", "Valley Thunder", "VT", "Valley", Color("#2C3E50"), Color("#FFFFFF"), "Valley Regional High", "Thunder", "Three-Point Focus", "Zone Defense", 80],
	]

	teams.clear()
	for i in range(team_defs.size()):
		var td: Array = team_defs[i]
		var t := Team.new(
			String(td[0]), String(td[1]), String(td[2]), String(td[3]),
			td[4] as Color, td[5] as Color, String(td[6]), String(td[7]),
			String(td[8]), String(td[9])
		)
		var base_ovr := clampi(int(td[10]) + offset, 58, 92)
		if t.id == "stars":
			_add_user_default_roster(t, offset, level)
		else:
			_populate_generated_roster(t, base_ovr, level, 1000 + i * 37)
		t.chemistry = float(72 + (i * 5) % 16)
		ChemistryManager.seed_initial_relationships(t)
		teams.append(t)

	user_team = teams[0]

func _add_user_default_roster(stars: Team, offset: int, level: String) -> void:
	var age_shift := -3 if level == "Frosh" else (-1 if level == "JV" else 0)
	_add_roster(stars, [
		["p01", "Marcus Reed", "PG", maxi(14, 18 + age_shift), 88 + offset, 91 + offset, 82 + offset, 1, 87 + offset, 94 + offset, 92, "", "Playmaker", "Leader"],
		["p02", "Andre Lawson", "SG", maxi(14, 17 + age_shift), 85 + offset, 88 + offset, 79 + offset, 4, 91 + offset, 80 + offset, 88, "", "Sharpshooter", "Competitor"],
		["p03", "Caleb Brooks", "SF", maxi(14, 18 + age_shift), 83 + offset, 82 + offset, 85 + offset, 11, 82 + offset, 79 + offset, 86, "", "All-Around Player", "Team Player"],
		["p04", "Darius King", "PF", maxi(14, 17 + age_shift), 86 + offset, 84 + offset, 88 + offset, 23, 81 + offset, 78 + offset, 89, "", "Slasher", "Competitor"],
		["p05", "Eli Turner", "C", maxi(14, 18 + age_shift), 84 + offset, 79 + offset, 91 + offset, 34, 76 + offset, 74 + offset, 84, "", "Rebounding Specialist", "Quiet Player"],
		["p06", "Noah Bennett", "PG", maxi(14, 16 + age_shift), 77 + offset, 79 + offset, 73 + offset, 5, 76 + offset, 83 + offset, 85, "", "Playmaker", "Ambitious Player"],
		["p07", "Jordan Ellis", "SF", maxi(14, 16 + age_shift), 79 + offset, 80 + offset, 78 + offset, 14, 81 + offset, 76 + offset, 84, "", "Sharpshooter", "Team Player"],
		["p08", "Trey Morgan", "C", maxi(14, 15 + age_shift), 75 + offset, 73 + offset, 81 + offset, 42, 70 + offset, 68 + offset, 82, "", "Defensive Specialist", "Quiet Player"],
	])

func _populate_generated_roster(team: Team, base_ovr: int, level: String, seed_val: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var firsts := ["Isaiah", "Jamal", "Luca", "Grant", "Owen", "Micah", "Devon", "Riley", "Tyrese", "Cameron", "Ethan", "Malik", "Victor", "Avery", "Samir", "Parker", "Kieran", "Brayden", "Julian", "Cole", "Theo", "Leo", "Jonas", "Damon", "Kobe", "Roman", "Xavier", "Andre", "Mason", "Jaden", "Bryce", "Carter", "Miles", "Tariq"]
	var lasts := ["Cole", "Price", "Hayes", "Wallace", "Foster", "Ross", "Scott", "Ward", "Young", "Bell", "James", "Green", "Stone", "Hill", "Davis", "Cruz", "Shaw", "Fox", "Ortiz", "Mercer", "Brooks", "Vance", "Reed", "Pierce", "Gaines", "Tate", "Holt", "Webb", "Grant", "Ford", "Cage", "Flynn", "Holloway", "Benson"]
	var pos_order := ["PG", "SG", "SF", "PF", "C", "PG", "SF", "PF"]
	var min_age := 14 if level == "Frosh" else (15 if level == "JV" else 16)
	var max_age := 15 if level == "Frosh" else (17 if level == "JV" else 18)

	for i in range(8):
		var fn: String = String(firsts[rng.randi_range(0, firsts.size() - 1)])
		var ln: String = String(lasts[rng.randi_range(0, lasts.size() - 1)])
		var pos: String = pos_order[i]
		var starter_adj := 2 if i < 5 else -6
		var ovr := clampi(base_ovr + starter_adj + rng.randi_range(-3, 4), 52, 92)
		var off := clampi(ovr + rng.randi_range(-5, 5), 50, 94)
		var def := clampi(ovr + rng.randi_range(-5, 5), 50, 94)
		var age := rng.randi_range(min_age, max_age)
		var num: int = [1, 4, 11, 23, 34, 5, 14, 42][i]
		var arch: String = String(Player.ARCHETYPES[rng.randi_range(0, Player.ARCHETYPES.size() - 1)])
		var pers: String = String(Player.PERSONALITIES[rng.randi_range(0, Player.PERSONALITIES.size() - 1)])
		var p := Player.new(
			"%s_%02d" % [team.id, i + 1],
			"%s %s" % [fn, ln],
			pos,
			age,
			ovr,
			off,
			def,
			int(num),
			-1, -1, -1, "",
			arch,
			pers
		)
		p.team_id = team.id
		p.role = "Starter" if i < 5 else ("Sixth Man" if i == 5 else "Rotation")
		team.roster.append(p)

func _add_roster(team: Team, player_data: Array) -> void:
	for i in range(player_data.size()):
		var row: Array = player_data[i]
		var p := Player.new(
			String(row[0]), String(row[1]), String(row[2]), int(row[3]),
			clampi(int(row[4]), 52, 95), clampi(int(row[5]), 50, 95), clampi(int(row[6]), 50, 95),
			int(row[7]), clampi(int(row[8]), 50, 95), clampi(int(row[9]), 50, 95), clampi(int(row[10]), 55, 95), String(row[11]),
			String(row[12]) if row.size() > 12 else "",
			String(row[13]) if row.size() > 13 else ""
		)
		p.team_id = team.id
		p.role = "Starter" if i < 5 else ("Sixth Man" if i == 5 else "Rotation")
		team.roster.append(p)
