extends RefCounted
class_name ChemistryManager

# Updates team chemistry and interpersonal relationships gradually.
static func seed_initial_relationships(team: Team) -> void:
	if team == null:
		return
	for i in range(team.roster.size()):
		for j in range(i + 1, team.roster.size()):
			var a: Player = team.roster[i]
			var b: Player = team.roster[j]
			if not a.relationships.has(b.id):
				var base := 6.0
				if a.personality == "Team Player" or b.personality == "Team Player":
					base += 8.0
				if a.personality == "Leader" or b.personality == "Leader":
					base += 6.0
				if a.personality == "Emotional Player" and b.personality == "Ambitious Player":
					base -= 10.0
				a.relationships[b.id] = base
				b.relationships[a.id] = base

static func relationship_label(score: float) -> String:
	if score >= 28.0:
		return "Strong Friendship"
	if score >= 12.0:
		return "Good Relationship"
	if score >= -10.0:
		return "Neutral"
	if score >= -25.0:
		return "Competitive Rivalry"
	return "Poor Relationship"

static func update_after_game(team: Team, won: bool) -> void:
	if team == null:
		return
	var delta := 2.2 if won else -1.5
	var avg_morale := team.average_morale()
	if avg_morale >= 78.0:
		delta += 0.8
	elif avg_morale < 50.0:
		delta -= 1.2

	# Leaders stabilize chemistry
	var leader_bonus := 0.0
	for p in team.roster:
		if p.personality == "Leader":
			leader_bonus += 0.6
	delta += minf(1.5, leader_bonus)

	team.chemistry = clampf(team.chemistry + delta, 10.0, 100.0)

	# Strengthen relationships among starters who played together
	var five := team.starters()
	var rel_delta := 2.0 if won else 0.5
	for i in range(five.size()):
		for j in range(i + 1, five.size()):
			var a: Player = five[i]
			var b: Player = five[j]
			var cur := float(a.relationships.get(b.id, 0.0))
			var nxt := clampf(cur + rel_delta, -50.0, 50.0)
			a.relationships[b.id] = nxt
			b.relationships[a.id] = nxt

static func apply_team_training(team: Team, players: Array[Player], intensity_mult: float) -> float:
	if team == null:
		return 0.0
	var gain := (2.5 + float(players.size()) * 0.35) * intensity_mult
	var before := team.chemistry
	team.chemistry = clampf(team.chemistry + gain, 10.0, 100.0)
	for i in range(players.size()):
		for j in range(i + 1, players.size()):
			var a: Player = players[i]
			var b: Player = players[j]
			var cur := float(a.relationships.get(b.id, 0.0))
			var nxt := clampf(cur + 3.0 * intensity_mult, -50.0, 50.0)
			a.relationships[b.id] = nxt
			b.relationships[a.id] = nxt
	return team.chemistry - before

static func apply_roster_addition(team: Team, newcomer: Player) -> void:
	if team == null or newcomer == null:
		return
	# New player causes a realistic temporary chemistry dip while adjusting
	team.chemistry = clampf(team.chemistry - 3.5, 15.0, 100.0)
	for p in team.roster:
		if p != newcomer:
			var init_rel := 4.0 if (p.personality == "Leader" or newcomer.personality == "Team Player") else 0.0
			p.relationships[newcomer.id] = init_rel
			newcomer.relationships[p.id] = init_rel

static func passing_bonus(team: Team) -> float:
	if team == null:
		return 1.0
	return 0.90 + (team.chemistry / 100.0) * 0.18
