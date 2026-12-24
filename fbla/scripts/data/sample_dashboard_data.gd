extends RefCounted
class_name SampleDashboardData

## Sample front-office view data. UI reads this module and does not own the roster.


static func snapshot() -> Dictionary:
	return {
		"team_name": "Portland Pioneers",
		"season_label": "2026-27 Season",
		"header_detail": "Regular season",
		"sidebar_foot": "Week 12  ·  18-7",
		"gm_name": "Alex Rivera",
		"gm_role": "General Manager",
		"city": "Portland",
		"arena": "Northbank Arena",
		"coach": "Denise Carter",
		"notifications": [
			"Caleb Brooks is questionable with a sore ankle and is tracking toward available.",
			"The league trade deadline is 12 days away.",
			"Yesterday's practice report has been filed for the coaching staff.",
		],
		"dashboard_subtitle": "Season position, rotation, and the games on either side of today.",
		"status_chip": "2nd in the Pacific",
		"players_subtitle": "Current rotation with season per-game averages.",
		"metrics": [
			{"eyebrow": "Team overall", "value": "86", "detail": "Roster average", "emphasize": true},
			{"eyebrow": "Record", "value": "18-7", "detail": "25 games played", "emphasize": false},
			{"eyebrow": "League standing", "value": "2nd", "detail": "4th in the West", "emphasize": false},
		],
		"form": ["W", "W", "L", "W", "W"],
		"players": [
			{"name": "Marcus Reed", "number": 5, "position": "PG", "age": 27, "overall": 88, "starter": true, "ppg": 21.6, "rpg": 4.1, "apg": 7.4},
			{"name": "Andre Lawson", "number": 11, "position": "SG", "age": 25, "overall": 84, "starter": true, "ppg": 18.2, "rpg": 3.6, "apg": 3.1},
			{"name": "Caleb Brooks", "number": 22, "position": "SF", "age": 29, "overall": 82, "starter": true, "ppg": 15.8, "rpg": 6.2, "apg": 2.7},
			{"name": "Darius King", "number": 32, "position": "PF", "age": 26, "overall": 85, "starter": true, "ppg": 17.4, "rpg": 8.8, "apg": 2.4},
			{"name": "Eli Turner", "number": 15, "position": "C", "age": 31, "overall": 83, "starter": true, "ppg": 13.9, "rpg": 10.2, "apg": 1.5},
			{"name": "Noah Bennett", "number": 2, "position": "PG", "age": 22, "overall": 76, "starter": false, "ppg": 8.6, "rpg": 2.2, "apg": 4.4},
			{"name": "Jordan Ellis", "number": 8, "position": "SF", "age": 24, "overall": 78, "starter": false, "ppg": 9.4, "rpg": 4.1, "apg": 1.6},
			{"name": "Trey Morgan", "number": 44, "position": "C", "age": 23, "overall": 74, "starter": false, "ppg": 6.1, "rpg": 4.8, "apg": 0.6},
		],
		"recent_games": [
			{"tag": "W", "tone": "win", "title": "Harbor City Waves", "meta": "Home  ·  Dec 18", "trailing": "112-104"},
			{"tag": "W", "tone": "win", "title": "Metro Kings", "meta": "Home  ·  Dec 15", "trailing": "118-109"},
			{"tag": "L", "tone": "loss", "title": "Canyon Ridge Outlaws", "meta": "Away  ·  Dec 12", "trailing": "98-101"},
			{"tag": "W", "tone": "win", "title": "Metro Kings", "meta": "Away  ·  Dec 8", "trailing": "107-99"},
			{"tag": "W", "tone": "win", "title": "Ironwood Athletic", "meta": "Home  ·  Dec 4", "trailing": "121-110"},
		],
		"upcoming_games": [
			{"tag": "HOME", "tone": "blue", "title": "Harbor City Waves", "meta": "Regular season", "trailing": "Dec 28"},
			{"tag": "AWAY", "tone": "blue", "title": "Canyon Ridge Outlaws", "meta": "Regular season", "trailing": "Jan 2"},
			{"tag": "HOME", "tone": "blue", "title": "Metro Kings", "meta": "Regular season", "trailing": "Jan 5"},
		],
		"performance": [
			{"label": "Offensive rating", "value": "116.8", "ratio": _span(116.8, 100.0, 125.0)},
			{"label": "Defensive rating", "value": "109.1", "ratio": _span(125.0 - 109.1, 0.0, 25.0)},
			{"label": "Net rating", "value": "+7.7", "ratio": _span(7.7, -10.0, 15.0)},
			{"label": "Pace", "value": "101.4", "ratio": _span(101.4, 95.0, 110.0)},
			{"label": "Field goal %", "value": "48.2", "ratio": _span(48.2, 42.0, 52.0)},
			{"label": "Three-point %", "value": "37.4", "ratio": _span(37.4, 32.0, 42.0)},
			{"label": "Free throw %", "value": "79.6", "ratio": _span(79.6, 70.0, 90.0)},
			{"label": "Rebound margin", "value": "+3.4", "ratio": _span(3.4, -6.0, 8.0)},
		],
		"team_ppg": "112.6",
		"team_oppg": "105.2",
		"team_diff": "+7.4",
		"standings": [
			"1    Canyon Ridge Outlaws    20-5",
			"2    Portland Pioneers    18-7    You",
			"3    Harbor City Waves    14-11",
			"4    Metro Kings    11-14",
			"5    Ironwood Athletic    9-16",
		],
	}


static func section(section_id: String) -> Dictionary:
	var data := snapshot()
	var players: Array = data.players
	match section_id:
		"my_team":
			return {
				"title": "My Team",
				"subtitle": "%s  ·  %s" % [data.team_name, data.city],
				"summary": "Club identity for the active career. Roster moves and staff tools will extend this page.",
				"lines_title": "Club profile",
				"lines": [
					"Arena    %s" % data.arena,
					"Head coach    %s" % data.coach,
					"General manager    %s" % data.gm_name,
					"Season    %s" % data.season_label,
				],
				"facts": [
					{"eyebrow": "Overall", "value": "86", "detail": "Roster average", "emphasize": true},
					{"eyebrow": "Record", "value": "18-7", "detail": data.status_chip, "emphasize": false},
					{"eyebrow": "Roster", "value": str(players.size()), "detail": "Active players", "emphasize": false},
					{"eyebrow": "Home floor", "value": "Northbank", "detail": data.arena, "emphasize": false},
				],
			}
		"players":
			return {
				"title": "Players",
				"subtitle": "%d players on the Portland roster." % players.size(),
				"summary": "Directory preview from the current rotation. Player profiles will open from here.",
				"lines_title": "Rotation",
				"lines": _player_lines(players),
				"facts": [
					{"eyebrow": "Roster size", "value": str(players.size()), "detail": "Active contracts", "emphasize": false},
					{"eyebrow": "Average overall", "value": "%.1f" % _average(players, "overall"), "detail": "Full roster", "emphasize": true},
					{"eyebrow": "Starters", "value": str(_starter_count(players)), "detail": "Opening five", "emphasize": false},
					{"eyebrow": "Average age", "value": "%.1f" % _average(players, "age"), "detail": "Years", "emphasize": false},
				],
			}
		"statistics":
			return {
				"title": "Statistics",
				"subtitle": "Season team rates through 25 games.",
				"summary": "Team scoring is live. Player leaderboards will extend this page.",
				"lines_title": "Season lines",
				"lines": [
					"Points per game    %s" % data.team_ppg,
					"Opponent points    %s" % data.team_oppg,
					"Point differential    %s" % data.team_diff,
					"Offensive rating    116.8",
					"Defensive rating    109.1",
				],
				"facts": [
					{"eyebrow": "Points for", "value": data.team_ppg, "detail": "Per game", "emphasize": true},
					{"eyebrow": "Points against", "value": data.team_oppg, "detail": "Per game", "emphasize": false},
					{"eyebrow": "Differential", "value": data.team_diff, "detail": "Per game", "emphasize": false},
				],
			}
		"schedule":
			return {
				"title": "Schedule",
				"subtitle": "Next three games on the league slate.",
				"summary": "The immediate slate is listed below. A full calendar will extend this page.",
				"lines_title": "Upcoming",
				"lines": _game_lines(data.upcoming_games),
				"facts": [
					{"eyebrow": "Next game", "value": "Dec 28", "detail": "vs Harbor City Waves", "emphasize": true},
					{"eyebrow": "Site", "value": "Home", "detail": "Northbank Arena", "emphasize": false},
					{"eyebrow": "Played", "value": "25", "detail": "Regular season", "emphasize": false},
				],
			}
		"league":
			return {
				"title": "League",
				"subtitle": "Pacific Division through Week 12.",
				"summary": "Division snapshot for the sample league. Full standings will extend this page.",
				"lines_title": "Pacific Division",
				"lines": data.standings,
				"facts": [
					{"eyebrow": "Division", "value": "2nd", "detail": "Pacific", "emphasize": true},
					{"eyebrow": "Conference", "value": "4th", "detail": "West", "emphasize": false},
					{"eyebrow": "Record", "value": "18-7", "detail": data.team_name, "emphasize": false},
				],
			}
		_:
			return {
				"title": "Workspace",
				"subtitle": "Choose a section from the sidebar.",
				"summary": "",
				"lines_title": "",
				"lines": [],
				"facts": [],
			}


static func _player_lines(players: Array) -> Array:
	var lines: Array = []
	for player in players:
		var role := "Starter" if player.starter else "Bench"
		lines.append("%s    %s #%s    %d OVR    %s" % [player.position, player.name, str(player.number), int(player.overall), role])
	return lines


static func _game_lines(games: Array) -> Array:
	var lines: Array = []
	for game in games:
		lines.append("%s    %s    %s" % [game.trailing, game.tag, game.title])
	return lines


static func _average(players: Array, key: String) -> float:
	if players.is_empty():
		return 0.0
	var total := 0.0
	for player in players:
		total += float(player[key])
	return total / players.size()


static func _starter_count(players: Array) -> int:
	var count := 0
	for player in players:
		if player.starter:
			count += 1
	return count


static func _span(value: float, low: float, high: float) -> float:
	if high <= low:
		return 0.0
	return clampf((value - low) / (high - low), 0.08, 1.0)
