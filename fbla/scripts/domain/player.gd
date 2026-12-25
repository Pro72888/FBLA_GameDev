extends RefCounted
class_name Player

var id: String
var full_name: String
var position: String
var age: int
var overall: int
var offense: int
var defense: int

# Extended attributes for COURT KINGZ
var jersey_number: int
var shooting: int
var passing: int
var stamina: int
var year_label: String

func _init(
	p_id: String,
	p_full_name: String,
	p_position: String,
	p_age: int,
	p_overall: int,
	p_offense: int,
	p_defense: int,
	p_jersey_number: int = 0,
	p_shooting: int = -1,
	p_passing: int = -1,
	p_stamina: int = -1,
	p_year_label: String = ""
) -> void:
	id = p_id
	full_name = p_full_name
	position = p_position
	age = p_age
	overall = p_overall
	offense = p_offense
	defense = p_defense
	jersey_number = p_jersey_number
	shooting = p_shooting if p_shooting >= 0 else clampi(p_offense, 50, 99)
	passing = p_passing if p_passing >= 0 else clampi(roundi((p_offense + p_overall) * 0.5) - (4 if p_position == "C" else 0), 50, 99)
	stamina = p_stamina if p_stamina >= 0 else clampi(88 - maxi(0, p_age - 17) * 2 + (3 if p_position in ["PG", "SG"] else 0), 65, 99)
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

func short_name() -> String:
	var parts := full_name.split(" ")
	if parts.size() >= 2:
		return "%s. %s" % [parts[0].substr(0, 1), parts[parts.size() - 1]]
	return full_name

func last_name() -> String:
	var parts := full_name.split(" ")
	return parts[parts.size() - 1] if not parts.is_empty() else full_name

func recalc_overall() -> void:
	overall = clampi(roundi((float(shooting) + float(defense) + float(passing) + float(stamina)) / 4.0), 50, 99)
	offense = clampi(roundi(float(shooting) * 0.65 + float(passing) * 0.35), 50, 99)

func train_attribute(attr: String, amount: int = 2) -> int:
	var updated := 0
	match attr:
		"shooting":
			shooting = clampi(shooting + amount, 50, 99)
			updated = shooting
		"defense":
			defense = clampi(defense + amount, 50, 99)
			updated = defense
		"passing":
			passing = clampi(passing + amount, 50, 99)
			updated = passing
		"stamina":
			stamina = clampi(stamina + amount, 50, 99)
			updated = stamina
	recalc_overall()
	return updated

func coach_tip() -> String:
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
