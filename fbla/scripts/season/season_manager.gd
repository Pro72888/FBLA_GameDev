extends RefCounted
class_name SeasonManager

# Generates an 8-game regular season schedule across all 16 teams,
# manages standings, and runs the full 16-team single-elimination Championship Bracket.

const REGULAR_SEASON_WEEKS := 8
const ROUND_ORDER := ["ROUND OF 16", "QUARTERFINALS", "SEMIFINALS", "STATE FINAL"]
const ROUND_KEYS := {
	"ROUND OF 16": "round_1",
	"QUARTERFINALS": "qf",
	"SEMIFINALS": "sf",
	"STATE FINAL": "final",
}

static func generate_schedule(teams: Array[Team], max_weeks: int = REGULAR_SEASON_WEEKS) -> Array[Dictionary]:
	var schedule: Array[Dictionary] = []
	if teams.size() < 2:
		return schedule
	var ids: Array[String] = []
	for t in teams:
		ids.append(t.id)
	var n := ids.size()
	if n % 2 == 1:
		ids.append("__BYE__")
		n += 1
	var fixed: String = ids[0]
	var rotating: Array[String] = []
	for i in range(1, n):
		rotating.append(ids[i])

	var total_weeks := mini(max_weeks, n - 1) if n >= 4 else (n - 1)
	var week := 1
	for r in range(total_weeks):
		var round_ids: Array[String] = [fixed]
		round_ids.append_array(rotating)
		for i in range(n / 2):
			var t1: String = round_ids[i]
			var t2: String = round_ids[n - 1 - i]
			if t1 == "__BYE__" or t2 == "__BYE__":
				continue
			var home := t1 if ((r + i) % 2 == 0) else t2
			var away := t2 if ((r + i) % 2 == 0) else t1
			schedule.append({
				"week": week,
				"home_id": home,
				"away_id": away,
				"played": false,
				"home_score": 0,
				"away_score": 0,
			})
		week += 1
		var last: String = String(rotating.pop_back())
		rotating.push_front(last)
	return schedule

static func get_standings(teams: Array[Team]) -> Array[Team]:
	var sorted: Array[Team] = []
	for t in teams:
		sorted.append(t)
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
	if st.size() < 2:
		return {}
	# Ensure 16-slot seeding order (if fewer than 16, pad safely with "")
	var seeds: Array[String] = []
	for i in range(16):
		seeds.append(st[i].id if i < st.size() else "")

	# Classic 16-team bracket pairings: 1v16, 8v9, 5v12, 4v13, 3v14, 6v11, 7v10, 2v15
	var pairs := [
		[0, 15], [7, 8], [4, 11], [3, 12],
		[2, 13], [5, 10], [6, 9], [1, 14],
	]
	var round_1: Array = []
	for p: Array in pairs:
		var h_idx := int(p[0])
		var a_idx := int(p[1])
		round_1.append({
			"home_id": seeds[h_idx],
			"away_id": seeds[a_idx],
			"home_seed": h_idx + 1,
			"away_seed": a_idx + 1,
			"winner_id": "",
			"home_score": 0,
			"away_score": 0,
		})

	var qf: Array = []
	for i in range(4):
		qf.append({"home_id": "", "away_id": "", "home_seed": 0, "away_seed": 0, "winner_id": "", "home_score": 0, "away_score": 0})
	var sf: Array = []
	for i in range(2):
		sf.append({"home_id": "", "away_id": "", "home_seed": 0, "away_seed": 0, "winner_id": "", "home_score": 0, "away_score": 0})
	var final_arr: Array = [
		{"home_id": "", "away_id": "", "home_seed": 0, "away_seed": 0, "winner_id": "", "home_score": 0, "away_score": 0},
	]

	return {
		"round": "ROUND OF 16",
		"round_1": round_1,
		"qf": qf,
		"sf": sf,
		"final": final_arr,
		"champion_id": "",
		"eliminated_user": false,
	}

static func round_key(round_name: String) -> String:
	return String(ROUND_KEYS.get(round_name, ""))

static func next_round_name(round_name: String) -> String:
	var idx := ROUND_ORDER.find(round_name)
	if idx >= 0 and idx < ROUND_ORDER.size() - 1:
		return String(ROUND_ORDER[idx + 1])
	return "COMPLETE"

static func user_match_in_bracket(bracket: Dictionary, team_id: String) -> Dictionary:
	if bracket.is_empty():
		return {}
	var rnd := String(bracket.get("round", ""))
	var key := round_key(rnd)
	if key.is_empty() or not bracket.has(key):
		return {}
	var arr: Variant = bracket[key]
	if arr is Array:
		for i in range((arr as Array).size()):
			var m: Dictionary = arr[i]
			if String(m.get("winner_id", "")).is_empty() and (String(m.get("home_id", "")) == team_id or String(m.get("away_id", "")) == team_id):
				return {"week": rnd, "home_id": m.home_id, "away_id": m.away_id, "round_key": key, "slot_idx": i}
	return {}
