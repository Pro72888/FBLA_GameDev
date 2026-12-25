extends RefCounted
class_name StatisticsService

static func player_totals(game_history: Array[Dictionary]) -> Array[Dictionary]:
	var totals_by_player: Dictionary = {}
	for game in game_history:
		for score_key in ["home_box_score", "away_box_score"]:
			for line in game.get(score_key, []):
				var player_name: String = line.player_name
				if not totals_by_player.has(player_name):
					totals_by_player[player_name] = {
						"player_name": player_name,
						"games": 0,
						"points": 0,
						"rebounds": 0,
						"assists": 0,
					}
				var totals: Dictionary = totals_by_player[player_name]
				totals.games += 1
				totals.points += int(line.points)
				totals.rebounds += int(line.rebounds)
				totals.assists += int(line.assists)
	var result: Array[Dictionary] = []
	for totals in totals_by_player.values():
		result.append(totals)
	result.sort_custom(func(a: Dictionary, b: Dictionary): return a.points > b.points)
	return result
