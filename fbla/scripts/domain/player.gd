extends RefCounted
class_name Player

const ARCHETYPES := [
	"Sharpshooter",
	"Playmaker",
	"Defensive Specialist",
	"Slasher",
	"Rebounding Specialist",
	"All-Around Player",
]

const PERSONALITIES := [
	"Leader",
	"Competitor",
	"Team Player",
	"Quiet Player",
	"Ambitious Player",
	"Emotional Player",
]

var id: String
var full_name: String
var position: String
var age: int
var overall: int
var offense: int
var defense: int
var potential: int = 85
var height_inches: int = 74
var team_id: String = ""

# Extended identity
var jersey_number: int
var year_label: String
var archetype: String = "All-Around Player"
var personality: String = "Team Player"
var appearance_seed: int = 0

# Legacy summary attributes (kept synced for compatibility)
var shooting: int
var passing: int
var stamina: int

# Offensive attributes (1-100)
var inside_scoring: int = 75
var mid_range: int = 75
var three_point: int = 75
var free_throw: int = 76
var layups: int = 76
var dunking: int = 68
var ball_handling: int = 74
var offensive_awareness: int = 75

# Defensive attributes (1-100)
var perimeter_defense: int = 74
var interior_defense: int = 72
var stealing: int = 72
var blocking: int = 68
var rebounding: int = 72
var defensive_awareness: int = 74

# Physical attributes (1-100)
var speed: int = 76
var acceleration: int = 76
var strength: int = 72
var vertical: int = 74

# Mental attributes (1-100)
var basketball_iq: int = 76
var clutch: int = 75
var consistency: int = 75
var discipline: int = 78
var leadership: int = 72

# Dynamic career state
var morale: float = 78.0
var fatigue: float = 8.0
var injury_status: String = "Healthy" # Healthy, Minor, Moderate, Severe
var injury_name: String = ""
var recovery_games: int = 0
var role: String = "Rotation"
var promise: Dictionary = {} # {type, games_left, fulfilled}
var relationships: Dictionary = {} # other_player_id -> float (-50..+50)
var career_stats: Dictionary = {
	"games": 0,
	"points": 0,
	"rebounds": 0,
	"assists": 0,
	"steals": 0,
	"blocks": 0,
	"turnovers": 0,
	"fgm": 0,
	"fga": 0,
	"tpm": 0,
	"tpa": 0,
	"ftm": 0,
	"fta": 0,
	"minutes": 0,
}

func _init(
	p_id: String = "",
	p_full_name: String = "Player",
	p_position: String = "SG",
	p_age: int = 17,
	p_overall: int = 78,
	p_offense: int = 78,
	p_defense: int = 76,
	p_jersey_number: int = 0,
	p_shooting: int = -1,
	p_passing: int = -1,
	p_stamina: int = -1,
	p_year_label: String = "",
	p_archetype: String = "",
	p_personality: String = "",
	p_potential: int = -1
) -> void:
	id = p_id
	full_name = p_full_name
	position = p_position
	age = p_age
	overall = p_overall
	offense = p_offense
	defense = p_defense
	jersey_number = p_jersey_number
	appearance_seed = absi(hash(p_id + ":" + p_full_name))

	shooting = p_shooting if p_shooting >= 0 else clampi(p_offense, 45, 99)
	passing = p_passing if p_passing >= 0 else clampi(roundi((p_offense + p_overall) * 0.5) - (5 if p_position == "C" else 0), 45, 99)
	stamina = p_stamina if p_stamina >= 0 else clampi(88 - maxi(0, p_age - 17) * 2 + (3 if p_position in ["PG", "SG"] else 0), 60, 99)

	if p_year_label.is_empty():
		match p_age:
			14, 15:
				year_label = "FR"
			16:
				year_label = "SO"
			17:
				year_label = "JR"
			_:
				year_label = "SR"
	else:
		year_label = p_year_label

	archetype = p_archetype if not p_archetype.is_empty() else _infer_archetype()
	personality = p_personality if not p_personality.is_empty() else PERSONALITIES[appearance_seed % PERSONALITIES.size()]
	potential = p_potential if p_potential >= 0 else clampi(p_overall + (18 - mini(p_age, 18)) * 3 + (appearance_seed % 7), p_overall, 99)

	_seed_detailed_attributes()
	recalc_overall()

func _infer_archetype() -> String:
	if shooting >= passing + 6 and shooting >= defense + 4:
		return "Sharpshooter"
	if passing >= shooting + 4 or (position == "PG" and passing >= 82):
		return "Playmaker"
	if defense >= offense + 5:
		return "Defensive Specialist"
	if position in ["PF", "C"] and defense >= 82:
		return "Rebounding Specialist"
	if position in ["SG", "SF"] and offense >= 84:
		return "Slasher"
	return "All-Around Player"

func _seed_detailed_attributes() -> void:
	var h := appearance_seed
	var jitter := func(offset: int, span: int = 7) -> int:
		return ((h >> (offset % 20)) % (span * 2 + 1)) - span

	# Height by position
	match position:
		"PG":
			height_inches = 70 + (h % 5) # 5'10" - 6'2"
		"SG":
			height_inches = 73 + (h % 5) # 6'1" - 6'5"
		"SF":
			height_inches = 76 + (h % 4) # 6'4" - 6'7"
		"PF":
			height_inches = 78 + (h % 4) # 6'6" - 6'9"
		"C":
			height_inches = 80 + (h % 4) # 6'8" - 6'11"

	var is_guard := position in ["PG", "SG"]
	var is_big := position in ["PF", "C"]

	inside_scoring = clampi(offense + (6 if is_big else -4) + jitter.call(1, 5), 40, 99)
	mid_range = clampi(shooting + jitter.call(2, 5), 40, 99)
	three_point = clampi(shooting + (4 if is_guard else (-10 if position == "C" else 0)) + jitter.call(3, 5), 35, 99)
	free_throw = clampi(roundi(shooting * 0.85 + 12.0) + jitter.call(4, 5), 45, 99)
	layups = clampi(offense + (3 if position in ["PG", "SG", "SF"] else 0) + jitter.call(5, 5), 45, 99)
	dunking = clampi(offense + (10 if is_big else (-12 if position == "PG" else 2)) + jitter.call(6, 7), 30, 99)
	ball_handling = clampi(passing + (6 if is_guard else (-14 if position == "C" else -4)) + jitter.call(7, 4), 35, 99)
	offensive_awareness = clampi(roundi((offense + overall) * 0.5) + jitter.call(8, 4), 45, 99)

	perimeter_defense = clampi(defense + (5 if is_guard else (-10 if position == "C" else 2)) + jitter.call(9, 4), 40, 99)
	interior_defense = clampi(defense + (8 if is_big else (-12 if position == "PG" else 0)) + jitter.call(10, 4), 35, 99)
	stealing = clampi(defense + (5 if is_guard else -6) + jitter.call(11, 5), 38, 99)
	blocking = clampi(defense + (10 if is_big else (-16 if position == "PG" else -4)) + jitter.call(12, 5), 28, 99)
	rebounding = clampi(defense + (12 if is_big else (-14 if position == "PG" else 0)) + jitter.call(13, 5), 35, 99)
	defensive_awareness = clampi(defense + jitter.call(14, 4), 45, 99)

	speed = clampi(stamina + (6 if is_guard else (-10 if position == "C" else 0)) + jitter.call(15, 5), 45, 99)
	acceleration = clampi(speed + jitter.call(16, 4), 45, 99)
	strength = clampi(overall + (10 if is_big else (-10 if position == "PG" else 0)) + jitter.call(17, 5), 40, 99)
	vertical = clampi(roundi((speed + dunking) * 0.5) + jitter.call(18, 6), 40, 99)

	basketball_iq = clampi(roundi((passing + offensive_awareness + defensive_awareness) / 3.0) + jitter.call(19, 4), 45, 99)
	clutch = clampi(overall + jitter.call(2, 6), 45, 99)
	consistency = clampi(overall + (4 if age >= 17 else -4) + jitter.call(5, 5), 45, 99)
	discipline = clampi(76 + (5 if personality in ["Leader", "Team Player"] else (-6 if personality == "Emotional Player" else 0)) + jitter.call(8, 5), 45, 99)
	leadership = clampi(70 + (14 if personality == "Leader" else 0) + (age - 15) * 3 + jitter.call(11, 4), 40, 99)

	# Archetype specialization boosts
	match archetype:
		"Sharpshooter":
			three_point = clampi(three_point + 8, 40, 99)
			mid_range = clampi(mid_range + 6, 40, 99)
			shooting = clampi(roundi(three_point * 0.55 + mid_range * 0.45), 45, 99)
		"Playmaker":
			passing = clampi(passing + 7, 45, 99)
			ball_handling = clampi(ball_handling + 8, 45, 99)
			basketball_iq = clampi(basketball_iq + 6, 45, 99)
		"Defensive Specialist":
			perimeter_defense = clampi(perimeter_defense + 7, 45, 99)
			stealing = clampi(stealing + 6, 45, 99)
			defensive_awareness = clampi(defensive_awareness + 6, 45, 99)
		"Slasher":
			speed = clampi(speed + 6, 45, 99)
			acceleration = clampi(acceleration + 7, 45, 99)
			layups = clampi(layups + 8, 45, 99)
			dunking = clampi(dunking + 7, 40, 99)
		"Rebounding Specialist":
			rebounding = clampi(rebounding + 9, 45, 99)
			strength = clampi(strength + 7, 45, 99)
			inside_scoring = clampi(inside_scoring + 5, 45, 99)

func short_name() -> String:
	var parts := full_name.split(" ")
	if parts.size() >= 2:
		return "%s. %s" % [parts[0].substr(0, 1), parts[parts.size() - 1]]
	return full_name

func last_name() -> String:
	var parts := full_name.split(" ")
	return parts[parts.size() - 1] if not parts.is_empty() else full_name

func height_formatted() -> String:
	return "%d'%d\"" % [height_inches / 12, height_inches % 12]

func is_available() -> bool:
	return injury_status == "Healthy" or injury_status == "Minor"

func morale_label() -> String:
	if morale >= 90.0:
		return "Excellent"
	if morale >= 75.0:
		return "Happy"
	if morale >= 50.0:
		return "Neutral"
	if morale >= 30.0:
		return "Unhappy"
	return "Very Unhappy"

func effective_multiplier() -> float:
	# Morale is a secondary modifier (0.93..1.05), fatigue & minor injury reduce effectiveness
	var morale_mod := 0.94 + (morale / 100.0) * 0.11
	var fatigue_mod := 1.0 - maxf(0.0, fatigue - 35.0) * 0.0028
	var inj_mod := 0.88 if injury_status == "Minor" else (0.0 if not is_available() else 1.0)
	return clampf(morale_mod * fatigue_mod * inj_mod, 0.55, 1.08)

func recalc_overall() -> void:
	shooting = clampi(roundi(float(three_point) * 0.45 + float(mid_range) * 0.35 + float(free_throw) * 0.20), 40, 99)
	offense = clampi(roundi(float(shooting) * 0.42 + float(inside_scoring) * 0.22 + float(layups) * 0.14 + float(passing) * 0.22), 40, 99)
	defense = clampi(roundi(float(perimeter_defense) * 0.30 + float(interior_defense) * 0.25 + float(rebounding) * 0.20 + float(stealing) * 0.12 + float(blocking) * 0.13), 40, 99)

	var weighted := 75.0
	match position:
		"PG":
			weighted = passing * 0.22 + ball_handling * 0.18 + basketball_iq * 0.14 + three_point * 0.14 + speed * 0.12 + perimeter_defense * 0.12 + stamina * 0.08
		"SG":
			weighted = three_point * 0.22 + mid_range * 0.16 + layups * 0.14 + speed * 0.12 + perimeter_defense * 0.14 + ball_handling * 0.10 + offensive_awareness * 0.12
		"SF":
			weighted = three_point * 0.14 + mid_range * 0.12 + layups * 0.14 + perimeter_defense * 0.16 + rebounding * 0.12 + speed * 0.12 + basketball_iq * 0.10 + strength * 0.10
		"PF":
			weighted = inside_scoring * 0.20 + rebounding * 0.20 + interior_defense * 0.18 + strength * 0.14 + blocking * 0.10 + mid_range * 0.08 + stamina * 0.10
		"C":
			weighted = interior_defense * 0.22 + rebounding * 0.22 + blocking * 0.18 + inside_scoring * 0.18 + strength * 0.12 + stamina * 0.08
		_:
			weighted = (offense + defense + speed + stamina) * 0.25
	overall = clampi(roundi(weighted), 45, 99)

func train_attribute(attr: String, amount: int = 2) -> int:
	var updated := 0
	match attr:
		"shooting":
			three_point = clampi(three_point + amount, 40, 99)
			mid_range = clampi(mid_range + amount, 40, 99)
			free_throw = clampi(free_throw + maxi(1, amount - 1), 45, 99)
			updated = shooting
		"defense":
			perimeter_defense = clampi(perimeter_defense + amount, 40, 99)
			interior_defense = clampi(interior_defense + amount, 40, 99)
			stealing = clampi(stealing + maxi(1, amount - 1), 40, 99)
			defensive_awareness = clampi(defensive_awareness + maxi(1, amount - 1), 40, 99)
			updated = defense
		"passing":
			passing = clampi(passing + amount, 40, 99)
			ball_handling = clampi(ball_handling + amount, 40, 99)
			basketball_iq = clampi(basketball_iq + maxi(1, amount - 1), 40, 99)
			updated = passing
		"stamina":
			stamina = clampi(stamina + amount, 40, 99)
			updated = stamina
		"rebounding":
			rebounding = clampi(rebounding + amount, 40, 99)
			strength = clampi(strength + maxi(1, amount - 1), 40, 99)
			updated = rebounding
		"speed":
			speed = clampi(speed + amount, 40, 99)
			acceleration = clampi(acceleration + amount, 40, 99)
			updated = speed
		"inside":
			inside_scoring = clampi(inside_scoring + amount, 40, 99)
			layups = clampi(layups + amount, 40, 99)
			dunking = clampi(dunking + maxi(1, amount - 1), 35, 99)
			updated = inside_scoring
	recalc_overall()
	if attr == "shooting":
		updated = shooting
	elif attr == "defense":
		updated = defense
	return updated

func coach_tip() -> String:
	if injury_status != "Healthy":
		return "%s (%s) — Monitor workload and avoid overexertion." % [injury_name, injury_status]
	if morale < 50.0:
		return "Morale is low (%s). Consider talking to %s, adjusting role, or giving minutes." % [morale_label(), short_name()]
	var stats := {
		"shooting": shooting,
		"defense": defense,
		"passing": passing,
		"stamina": stamina,
	}
	var lowest_key := "shooting"
	var lowest_val := 999
	for key in stats:
		if int(stats[key]) < lowest_val:
			lowest_val = int(stats[key])
			lowest_key = key
	match lowest_key:
		"shooting":
			return "Focus on catch-and-shoot reps and pull-up jumpers to punish sagging defenses."
		"defense":
			return "Run lateral slide & closeout drills so they stay locked on quick perimeter scorers."
		"passing":
			return "Work pick-and-roll reads in practice to cut turnovers and unlock extra assists."
		_:
			return "Boost conditioning sprints so ratings stay sharp late in the 4th quarter."

func to_dict() -> Dictionary:
	return {
		"id": id,
		"full_name": full_name,
		"position": position,
		"age": age,
		"overall": overall,
		"offense": offense,
		"defense": defense,
		"potential": potential,
		"height_inches": height_inches,
		"team_id": team_id,
		"jersey_number": jersey_number,
		"year_label": year_label,
		"archetype": archetype,
		"personality": personality,
		"appearance_seed": appearance_seed,
		"shooting": shooting,
		"passing": passing,
		"stamina": stamina,
		"inside_scoring": inside_scoring,
		"mid_range": mid_range,
		"three_point": three_point,
		"free_throw": free_throw,
		"layups": layups,
		"dunking": dunking,
		"ball_handling": ball_handling,
		"offensive_awareness": offensive_awareness,
		"perimeter_defense": perimeter_defense,
		"interior_defense": interior_defense,
		"stealing": stealing,
		"blocking": blocking,
		"rebounding": rebounding,
		"defensive_awareness": defensive_awareness,
		"speed": speed,
		"acceleration": acceleration,
		"strength": strength,
		"vertical": vertical,
		"basketball_iq": basketball_iq,
		"clutch": clutch,
		"consistency": consistency,
		"discipline": discipline,
		"leadership": leadership,
		"morale": morale,
		"fatigue": fatigue,
		"injury_status": injury_status,
		"injury_name": injury_name,
		"recovery_games": recovery_games,
		"role": role,
		"promise": promise.duplicate(true),
		"relationships": relationships.duplicate(true),
		"career_stats": career_stats.duplicate(true),
	}

static func from_dict(d: Dictionary) -> Player:
	var p := Player.new(
		String(d.get("id", "")),
		String(d.get("full_name", "Player")),
		String(d.get("position", "SG")),
		int(d.get("age", 17)),
		int(d.get("overall", 75)),
		int(d.get("offense", 75)),
		int(d.get("defense", 75)),
		int(d.get("jersey_number", 0)),
		int(d.get("shooting", -1)),
		int(d.get("passing", -1)),
		int(d.get("stamina", -1)),
		String(d.get("year_label", "")),
		String(d.get("archetype", "")),
		String(d.get("personality", "")),
		int(d.get("potential", -1))
	)
	for key in [
		"height_inches", "appearance_seed", "inside_scoring", "mid_range", "three_point",
		"free_throw", "layups", "dunking", "ball_handling", "offensive_awareness",
		"perimeter_defense", "interior_defense", "stealing", "blocking", "rebounding",
		"defensive_awareness", "speed", "acceleration", "strength", "vertical",
		"basketball_iq", "clutch", "consistency", "discipline", "leadership", "recovery_games"
	]:
		if d.has(key):
			p.set(key, int(d[key]))
	p.team_id = String(d.get("team_id", ""))
	p.morale = float(d.get("morale", 78.0))
	p.fatigue = float(d.get("fatigue", 8.0))
	p.injury_status = String(d.get("injury_status", "Healthy"))
	p.injury_name = String(d.get("injury_name", ""))
	p.role = String(d.get("role", "Rotation"))
	p.promise = (d.get("promise", {}) as Dictionary).duplicate(true)
	p.relationships = (d.get("relationships", {}) as Dictionary).duplicate(true)
	var cs: Dictionary = d.get("career_stats", {})
	for k in cs:
		p.career_stats[k] = cs[k]
	p.recalc_overall()
	return p
