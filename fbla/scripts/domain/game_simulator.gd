extends RefCounted
class_name GameSimulator

static func simulate(home_team: Team, away_team: Team, seed: int = -1) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	if seed >= 0:
		rng.seed = seed
	else:
		rng.randomize()

	var h_eff := _team_effective_power(home_team) + 2.2 # home court
	var a_eff := _team_effective_power(away_team)

	var home_score := clampi(roundi(h_eff * 0.72 + rng.randf_range(12.0, 26.0)), 52, 118)
	var away_score := clampi(roundi(a_eff * 0.72 + rng.randf_range(12.0, 26.0)), 52, 118)
	if home_score == away_score:
		if rng.randi_range(0, 1) == 0:
			home_score += 2
		else:
			away_score += 2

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

static func _team_effective_power(team: Team) -> float:
	if team == null or team.roster.is_empty():
		return 75.0
	var five := team.available_starters()
	if five.is_empty():
		five = team.starters()
	var total := 0.0
	for p in five:
		total += float(p.overall) * p.effective_multiplier()
	var avg := total / float(maxi(1, five.size()))
	var chem_mod := 0.94 + (team.chemistry / 100.0) * 0.10
	return avg * chem_mod

static func _build_box_score(team: Team, team_points: int, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var lines: Array[Dictionary] = []
	if team.roster.is_empty():
		return lines

	var active: Array[Player] = []
	for p in team.roster:
		if p.is_available():
			active.append(p)
	if active.is_empty():
		active = team.starters()

	var weights: Array[float] = []
	var total_weight := 0.0
	for i in range(active.size()):
		var player: Player = active[i]
		var starter_boost := 1.45 if i < 5 else 0.55
		var weight := maxf(1.0, float(player.offense) * starter_boost * rng.randf_range(0.8, 1.2))
		weights.append(weight)
		total_weight += weight

	var points_left := team_points
	for index in active.size():
		var player: Player = active[index]
		var points := points_left if index == active.size() - 1 else mini(points_left, roundi(team_points * weights[index] / total_weight))
		points_left -= points
		lines.append({
			"player_id": player.id,
			"player_name": player.full_name,
			"position": player.position,
			"points": points,
			"rebounds": clampi(roundi(float(player.rebounding) * 0.08 * rng.randf_range(0.5, 1.5)), 0, 16),
			"assists": clampi(roundi(float(player.passing) * 0.07 * rng.randf_range(0.3, 1.4)), 0, 14),
			"steals": rng.randi_range(0, 3),
			"blocks": rng.randi_range(0, 3),
		})
	return lines
