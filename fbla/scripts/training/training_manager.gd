extends RefCounted
class_name TrainingManager

const CATEGORIES := [
	{"id": "shooting", "name": "Shooting Practice", "desc": "Improves Three-Point, Mid-Range & Free Throws", "anim": "shooting"},
	{"id": "defense", "name": "Defensive Drills", "desc": "Improves Perimeter/Interior Defense & Stealing", "anim": "defense"},
	{"id": "passing", "name": "Passing Drills", "desc": "Improves Passing, Ball Handling & Basketball IQ", "anim": "dribble"},
	{"id": "stamina", "name": "Conditioning", "desc": "Builds Stamina & Endurance", "anim": "conditioning"},
	{"id": "rebounding", "name": "Rebounding Practice", "desc": "Improves Rebounding & Strength", "anim": "rebounding"},
	{"id": "speed", "name": "Speed and Agility", "desc": "Improves Speed & Acceleration", "anim": "conditioning"},
	{"id": "chemistry", "name": "Team Chemistry Training", "desc": "Improves Teamwork, Chemistry & Relationships", "anim": "team"},
]

const INTENSITIES := {
	"Light": {"gain_mult": 0.75, "fatigue": 6.0, "tp_cost": 1, "morale_delta": 2.0},
	"Normal": {"gain_mult": 1.10, "fatigue": 13.0, "tp_cost": 2, "morale_delta": 1.0},
	"Intensive": {"gain_mult": 1.55, "fatigue": 22.0, "tp_cost": 3, "morale_delta": -1.5},
}

static func get_category_info(cat_id: String) -> Dictionary:
	for c in CATEGORIES:
		if String(c.id) == cat_id:
			return c
	return CATEGORIES[0]

static func run_training(team: Team, players: Array[Player], cat_id: String, intensity_name: String) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	if team == null or players.is_empty():
		return results

	var cfg: Dictionary = INTENSITIES.get(intensity_name, INTENSITIES["Normal"])
	var mult := float(cfg.gain_mult)
	var base_fat := float(cfg.fatigue)
	var morale_d := float(cfg.morale_delta)

	if cat_id == "chemistry":
		var chem_before := team.chemistry
		var chem_gain := ChemistryManager.apply_team_training(team, players, mult)
		for p in players:
			var fat_before := p.fatigue
			var mor_before := p.morale
			p.fatigue = clampf(p.fatigue + base_fat * 0.75, 0.0, 100.0)
			p.morale = clampf(p.morale + 3.5, 0.0, 100.0)
			results.append({
				"player": p,
				"category": "Team Chemistry Training",
				"attr_name": "Team Chemistry",
				"before_val": roundi(chem_before),
				"after_val": roundi(team.chemistry),
				"ovr_before": p.overall,
				"ovr_after": p.overall,
				"fatigue_before": fat_before,
				"fatigue_after": p.fatigue,
				"morale_before": mor_before,
				"morale_after": p.morale,
				"chem_gain": chem_gain,
			})
		return results

	for p in players:
		if not p.is_available():
			continue
		var ovr_before := p.overall
		var fat_before := p.fatigue
		var mor_before := p.morale
		var attr_before := _read_primary_attr(p, cat_id)

		# Potential, morale, fatigue, and ceiling factor
		var pot_factor := clampf(float(p.potential - p.overall) * 0.08 + 0.85, 0.55, 1.50)
		var mor_factor := 0.85 + (p.morale / 100.0) * 0.28
		var fat_penalty := 1.0 - maxf(0.0, p.fatigue - 50.0) * 0.008
		var raw_gain := 2.0 * mult * pot_factor * mor_factor * fat_penalty
		var gain := clampi(roundi(raw_gain), 1, 5)

		var attr_after := p.train_attribute(cat_id, gain)
		var fat_delta := base_fat * (0.45 if cat_id == "stamina" else 1.0)
		p.fatigue = clampf(p.fatigue + fat_delta, 0.0, 100.0)
		p.morale = clampf(p.morale + morale_d + (1.5 if attr_after > attr_before else 0.0), 5.0, 100.0)

		results.append({
			"player": p,
			"category": String(get_category_info(cat_id).name),
			"attr_name": cat_id.capitalize(),
			"before_val": attr_before,
			"after_val": attr_after,
			"ovr_before": ovr_before,
			"ovr_after": p.overall,
			"fatigue_before": fat_before,
			"fatigue_after": p.fatigue,
			"morale_before": mor_before,
			"morale_after": p.morale,
			"chem_gain": 0.0,
		})
	return results

static func _read_primary_attr(p: Player, cat_id: String) -> int:
	match cat_id:
		"shooting":
			return p.shooting
		"defense":
			return p.defense
		"passing":
			return p.passing
		"stamina":
			return p.stamina
		"rebounding":
			return p.rebounding
		"speed":
			return p.speed
	return p.overall
