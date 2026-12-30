extends RefCounted
class_name RecruitingManager

const FIRST_NAMES := [
	"Jalen", "Devon", "Kobe", "Xavier", "Malachi", "Tyson", "Zaire", "Bryson",
	"Mateo", "Caleb", "Nolan", "Zion", "Dante", "Keon", "Landon", "Tariq",
]
const LAST_NAMES := [
	"Carter", "Mitchell", "Vance", "Holloway", "Mercer", "Simmons", "Gaines", "Frazier",
	"Delgado", "Knox", "Benson", "Thornton", "Alvarez", "Sterling", "Whitaker", "Pruitt",
]
const POSITIONS := ["PG", "SG", "SF", "PF", "C"]
const MAX_ROSTER_SIZE := 12

static func generate_recruit_pool(count: int = 10, seed_val: int = -1) -> Array[Player]:
	var rng := RandomNumberGenerator.new()
	if seed_val >= 0:
		rng.seed = seed_val
	else:
		rng.randomize()

	var pool: Array[Player] = []
	for i in range(count):
		var fn: String = FIRST_NAMES[rng.randi_range(0, FIRST_NAMES.size() - 1)].capitalize()
		var ln: String = LAST_NAMES[rng.randi_range(0, LAST_NAMES.size() - 1)].capitalize()
		var pos: String = POSITIONS[i % POSITIONS.size()]
		var age := rng.randi_range(14, 17)
		var base_ovr := rng.randi_range(71, 86)
		var off := clampi(base_ovr + rng.randi_range(-4, 6), 64, 93)
		var def := clampi(base_ovr + rng.randi_range(-4, 6), 64, 93)
		var arch: String = Player.ARCHETYPES[rng.randi_range(0, Player.ARCHETYPES.size() - 1)]
		var pers: String = Player.PERSONALITIES[rng.randi_range(0, Player.PERSONALITIES.size() - 1)]
		var pot := clampi(base_ovr + rng.randi_range(5, 16), base_ovr + 2, 98)
		var jersey := rng.randi_range(0, 55)

		var p := Player.new(
			"rec_%d_%d" % [i, rng.randi_range(100, 999)],
			"%s %s" % [fn, ln],
			pos,
			age,
			base_ovr,
			off,
			def,
			jersey,
			-1, -1, -1, "",
			arch,
			pers,
			pot
		)
		pool.append(p)
	pool.sort_custom(func(a: Player, b: Player) -> bool: return a.overall > b.overall)
	return pool

static func recruit_cost(p: Player) -> int:
	if p == null:
		return 4
	return clampi(roundi((float(p.overall) - 65.0) * 0.35), 2, 9)

static func strengths_and_weaknesses(p: Player) -> Dictionary:
	var attrs := {
		"3PT Shooting": p.three_point,
		"Inside Scoring": p.inside_scoring,
		"Passing": p.passing,
		"Ball Handling": p.ball_handling,
		"Perimeter D": p.perimeter_defense,
		"Interior D": p.interior_defense,
		"Rebounding": p.rebounding,
		"Speed": p.speed,
	}
	var pairs: Array[Dictionary] = []
	for k in attrs:
		pairs.append({"name": k, "val": int(attrs[k])})
	pairs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.val) > int(b.val))
	var strengths: Array[String] = []
	var weaknesses: Array[String] = []
	for i in range(mini(2, pairs.size())):
		strengths.append("%s (%d)" % [pairs[i].name, pairs[i].val])
	for i in range(maxi(0, pairs.size() - 2), pairs.size()):
		weaknesses.append("%s (%d)" % [pairs[i].name, pairs[i].val])
	return {"strengths": strengths, "weaknesses": weaknesses}

static func sign_recruit(team: Team, recruit: Player) -> Dictionary:
	if team == null or recruit == null:
		return {"ok": false, "message": "Invalid team or recruit."}
	if team.roster.size() >= MAX_ROSTER_SIZE:
		return {"ok": false, "message": "Roster is full (%d/%d). Release a bench player first." % [team.roster.size(), MAX_ROSTER_SIZE]}

	# Ensure unique jersey number
	var used_nums: Array[int] = []
	for p in team.roster:
		used_nums.append(p.jersey_number)
	while used_nums.has(recruit.jersey_number):
		recruit.jersey_number = (recruit.jersey_number + 1) % 99

	recruit.team_id = team.id
	recruit.role = "Bench"
	recruit.morale = 84.0
	team.roster.append(recruit)
	ChemistryManager.apply_roster_addition(team, recruit)
	return {"ok": true, "message": "Signed %s (%s, OVR %d) to %s!" % [recruit.full_name, recruit.position, recruit.overall, team.name]}
