extends RefCounted
class_name GameSimulator

static func simulate(home_team: Team, away_team: Team, seed: int = -1) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	if seed >= 0:
		rng.seed = seed
	else:
		rng.randomize()

	var home_score := clampi(roundi(home_team.average_rating() * 0.72 + rng.randf_range(44.0, 56.0) + 2.0), 75, 145)
	var away_score := clampi(roundi(away_team.average_rating() * 0.72 + rng.randf_range(44.0, 56.0)), 75, 145)
	if home_score == away_score:
		if rng.randi_range(0, 1) == 0:
			home_score += 1
		else:
			away_score += 1

	return {
		"home_team_id": home_team.id,
		"home_team_name": home_team.name,
		"home_score": home_score,
		"away_team_id": away_team.id,
		"away_team_name": away_team.name,
		"away_score": away_score,
		"home_box_score": _build_box_score(home_team, home_score, rng),
		"away_box_score": _build_box_score(away_team, away_score, rng),
	}

static func _build_box_score(team: Team, team_points: int, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var lines: Array[Dictionary] = []
	if team.roster.is_empty():
		return lines

	var weights: Array[float] = []
	var total_weight := 0.0
	for player in team.roster:
		var weight := maxf(1.0, float(player.offense) * rng.randf_range(0.8, 1.2))
		weights.append(weight)
		total_weight += weight

	var points_left := team_points
	for index in team.roster.size():
		var player := team.roster[index]
		var points := points_left if index == team.roster.size() - 1 else mini(points_left, roundi(team_points * weights[index] / total_weight))
		points_left -= points
		lines.append({
			"player_name": player.full_name,
			"position": player.position,
			"points": points,
			"rebounds": rng.randi_range(1, 11),
			"assists": rng.randi_range(0, 9),
			"steals": rng.randi_range(0, 3),
			"blocks": rng.randi_range(0, 3),
		})
	return lines
