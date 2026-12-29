extends RefCounted
class_name SeasonManager

# Generates a double round-robin regular season schedule for all teams,
# manages standings, simulates AI vs AI games, and runs the 4-team State Playoff bracket.

static func generate_schedule(teams: Array[Team]) -> Array[Dictionary]:
	var schedule: Array[Dictionary] = []
	if teams.size() < 2:
		return schedule
	var ids: Array[String] = []
	for t in teams:
		ids.append(t.id)
	# Round-robin circle algorithm (2 cycles = home & away)
	var n := ids.size()
	var fixed := ids[0]
	var rotating := ids.slice(1)
	var week := 1
	for cycle in range(2):
		for r in range(n - 1):
			var round_ids: Array[String] = [fixed] + rotating
			for i in range(n / 2):
				var t1 := round_ids[i]
				var t2 := round_ids[n - 1 - i]
				var home := t1 if (cycle == 0) else t2
				var away := t2 if (cycle == 0) else t1
				schedule.append({
					"week": week,
					"home_id": home,
					"away_id": away,
					"played": false,
					"home_score": 0,
					"away_score": 0,
				})
			week += 1
			var last := rotating.pop_back()
			rotating.push_front(last)
	return schedule

static func get_standings(teams: Array[Team]) -> Array[Team]:
	var sorted := teams.duplicate()
	sorted.sort_custom(func(a: Team, b: Team) -> bool:
		if a.wins != b.wins:
			return a.wins > b.wins
		var diff_a := a.points_for - a.points_against
		var diff_b := b.points_for - b.points_against
		return diff_a > diff_b
	)
	return sorted

static func user_standing_rank(teams: Array[Team], user_team: Team) -> int:
	var st := get_standings(teams)
	for i in range(st.size()):
		if st[i] == user_team:
			return i + 1
	return 1

static func build_playoff_bracket(teams: Array[Team]) -> Dictionary:
	var st := get_standings(teams)
	if st.size() < 4:
		return {}
	return {
		"round": "SEMIFINALS",
		"semi1": {"home_id": st[0].id, "away_id": st[3].id, "winner_id": "", "home_score": 0, "away_score": 0},
		"semi2": {"home_id": st[1].id, "away_id": st[2].id, "winner_id": "", "home_score": 0, "away_score": 0},
		"final": {"home_id": "", "away_id": "", "winner_id": "", "home_score": 0, "away_score": 0},
		"champion_id": "",
	}
