extends RefCounted
class_name MoraleManager

# Updates player morale after games, training, and coaching actions.
static func apply_game_morale(team: Team, won: bool, box_score: Dictionary) -> void:
	if team == null:
		return
	for i in range(team.roster.size()):
		var p: Player = team.roster[i]
		var delta := 3.5 if won else -3.0
		var is_starter := i < 5

		# Personality modifiers
		match p.personality:
			"Competitor":
				delta += 2.0 if won else -2.5
			"Team Player":
				delta += 1.5 if team.chemistry >= 70.0 else 0.0
			"Emotional Player":
				delta *= 1.35
			"Ambitious Player":
				if not is_starter and p.overall >= 79:
					delta -= 3.5
			"Leader":
				if not won:
					delta += 1.0 # resilient

		# Playing time / performance factor
		if box_score.has(p.id):
			var line: Dictionary = box_score[p.id]
			var pts := int(line.get("points", 0))
			if pts >= 14:
				delta += 2.5
			elif pts >= 8:
				delta += 1.0
		elif is_starter:
			delta += 0.5
		elif p.overall >= 78:
			delta -= 2.0 # talented bench player wants minutes

		# Check active promise
		if not p.promise.is_empty():
			var ptype := String(p.promise.get("type", ""))
			var left := int(p.promise.get("games_left", 0)) - 1
			p.promise["games_left"] = left
			if ptype == "starter" and is_starter:
				delta += 6.0
				p.promise.clear()
			elif left <= 0:
				if ptype == "starter" and not is_starter:
					delta -= 12.0 # broken promise penalty
				p.promise.clear()

		p.morale = clampf(p.morale + delta, 5.0, 100.0)

static func apply_coach_action(team: Team, player: Player, action: String) -> String:
	if player == null:
		return ""
	match action:
		"encourage":
			player.morale = clampf(player.morale + 7.5, 5.0, 100.0)
			return "Encouraged %s — Morale +8 (now %.0f)" % [player.short_name(), player.morale]
		"promise_starter":
			player.promise = {"type": "starter", "games_left": 2}
			player.morale = clampf(player.morale + 10.0, 5.0, 100.0)
			return "Promised %s a starting spot within 2 games (+10 Morale)" % player.short_name()
		"make_starter":
			if team != null:
				var idx := team.roster.find(player)
				if idx >= 5:
					# Swap with lowest-rated starter
					var worst_idx := 0
					var worst_ovr := 999
					for i in range(5):
						if team.roster[i].overall < worst_ovr:
							worst_ovr = team.roster[i].overall
							worst_idx = i
					team.swap_roster_slots(idx, worst_idx)
					player.morale = clampf(player.morale + 12.0, 5.0, 100.0)
					return "Moved %s into Starting Five (+12 Morale)" % player.short_name()
			return "%s is already in the Starting Five." % player.short_name()
		"rest":
			player.fatigue = maxf(0.0, player.fatigue - 22.0)
			player.morale = clampf(player.morale + 4.0, 5.0, 100.0)
			return "Gave %s a recovery day (-22 Fatigue, +4 Morale)" % player.short_name()
	return ""
