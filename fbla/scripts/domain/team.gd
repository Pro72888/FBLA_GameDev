extends RefCounted
class_name Team

var id: String
var name: String
var abbreviation: String
var city: String
var school_name: String
var mascot: String
var primary_color: Color
var secondary_color: Color
var roster: Array[Player] = []
var wins: int = 0
var losses: int = 0
var points_for: int = 0
var points_against: int = 0
var streak: int = 0 # positive = win streak, negative = loss streak

var chemistry: float = 74.0
var playing_style: String = "Balanced Offense"
var defensive_style: String = "Zone Defense"

func _init(
	p_id: String = "",
	p_name: String = "",
	p_abbreviation: String = "",
	p_city: String = "",
	p_primary: Color = Color("#FF6B00"),
	p_secondary: Color = Color("#FFFFFF"),
	p_school_name: String = "",
	p_mascot: String = "",
	p_playing_style: String = "Balanced Offense",
	p_defensive_style: String = "Zone Defense"
) -> void:
	id = p_id
	name = p_name
	abbreviation = p_abbreviation
	city = p_city
	primary_color = p_primary
	secondary_color = p_secondary
	school_name = p_school_name if not p_school_name.is_empty() else ("%s High School" % p_name)
	mascot = p_mascot if not p_mascot.is_empty() else (p_name.split(" ")[-1] if not p_name.is_empty() else "Team")
	playing_style = p_playing_style
	defensive_style = p_defensive_style

func average_rating() -> float:
	if roster.is_empty():
		return 0.0
	var rating_total := 0
	for player in roster:
		rating_total += player.overall
	return float(rating_total) / roster.size()

func starters() -> Array[Player]:
	var result: Array[Player] = []
	for index in mini(5, roster.size()):
		result.append(roster[index])
	return result

func available_starters() -> Array[Player]:
	var active: Array[Player] = []
	for p in roster:
		if p.is_available() and active.size() < 5:
			active.append(p)
	return active

func bench() -> Array[Player]:
	var result: Array[Player] = []
	for index in range(5, roster.size()):
		result.append(roster[index])
	return result

func available_bench() -> Array[Player]:
	var active := available_starters()
	var result: Array[Player] = []
	for p in roster:
		if p.is_available() and not active.has(p):
			result.append(p)
	return result

func starting_five_rating() -> float:
	var five := starters()
	if five.is_empty():
		return 0.0
	var total := 0
	for player in five:
		total += player.overall
	return float(total) / five.size()

func average_morale() -> float:
	if roster.is_empty():
		return 75.0
	var total := 0.0
	for p in roster:
		total += p.morale
	return total / float(roster.size())

func average_fatigue() -> float:
	if roster.is_empty():
		return 0.0
	var total := 0.0
	for p in roster:
		total += p.fatigue
	return total / float(roster.size())

func chemistry_label() -> String:
	if chemistry >= 90.0:
		return "Exceptional"
	if chemistry >= 75.0:
		return "Strong"
	if chemistry >= 50.0:
		return "Average"
	if chemistry >= 30.0:
		return "Poor"
	return "Very Poor"

func swap_roster_slots(idx_a: int, idx_b: int) -> bool:
	if idx_a < 0 or idx_b < 0 or idx_a >= roster.size() or idx_b >= roster.size() or idx_a == idx_b:
		return false
	var tmp: Player = roster[idx_a]
	roster[idx_a] = roster[idx_b]
	roster[idx_b] = tmp
	_sync_roles()
	return true

func _sync_roles() -> void:
	for i in range(roster.size()):
		if i < 5:
			roster[i].role = "Starter"
		elif i == 5:
			roster[i].role = "Sixth Man"
		elif i < 8:
			roster[i].role = "Rotation"
		else:
			roster[i].role = "Bench"

func get_player_by_id(pid: String) -> Player:
	for p in roster:
		if p.id == pid:
			return p
	return null

func injured_players() -> Array[Player]:
	var res: Array[Player] = []
	for p in roster:
		if p.injury_status != "Healthy":
			res.append(p)
	return res

func win_pct() -> float:
	var gp := wins + losses
	return float(wins) / float(gp) if gp > 0 else 0.0

func to_dict() -> Dictionary:
	var r_arr: Array[Dictionary] = []
	for p in roster:
		r_arr.append(p.to_dict())
	return {
		"id": id,
		"name": name,
		"abbreviation": abbreviation,
		"city": city,
		"school_name": school_name,
		"mascot": mascot,
		"primary_color": primary_color.to_html(),
		"secondary_color": secondary_color.to_html(),
		"wins": wins,
		"losses": losses,
		"points_for": points_for,
		"points_against": points_against,
		"streak": streak,
		"chemistry": chemistry,
		"playing_style": playing_style,
		"defensive_style": defensive_style,
		"roster": r_arr,
	}

static func from_dict(d: Dictionary) -> Team:
	var t := Team.new(
		String(d.get("id", "")),
		String(d.get("name", "")),
		String(d.get("abbreviation", "")),
		String(d.get("city", "")),
		Color.html(String(d.get("primary_color", "#FF6B00"))),
		Color.html(String(d.get("secondary_color", "#FFFFFF"))),
		String(d.get("school_name", "")),
		String(d.get("mascot", "")),
		String(d.get("playing_style", "Balanced Offense")),
		String(d.get("defensive_style", "Zone Defense"))
	)
	t.wins = int(d.get("wins", 0))
	t.losses = int(d.get("losses", 0))
	t.points_for = int(d.get("points_for", 0))
	t.points_against = int(d.get("points_against", 0))
	t.streak = int(d.get("streak", 0))
	t.chemistry = float(d.get("chemistry", 74.0))
	var r_arr: Array = d.get("roster", [])
	for pd in r_arr:
		if pd is Dictionary:
			var p := Player.from_dict(pd)
			p.team_id = t.id
			t.roster.append(p)
	return t
