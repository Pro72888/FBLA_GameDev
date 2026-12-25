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

func _init(
	p_id: String,
	p_name: String,
	p_abbreviation: String,
	p_city: String,
	p_primary: Color = Color("#FF6B00"),
	p_secondary: Color = Color("#FFFFFF"),
	p_school_name: String = "",
	p_mascot: String = ""
) -> void:
	id = p_id
	name = p_name
	abbreviation = p_abbreviation
	city = p_city
	primary_color = p_primary
	secondary_color = p_secondary
	school_name = p_school_name if not p_school_name.is_empty() else ("%s High School" % p_name)
	mascot = p_mascot if not p_mascot.is_empty() else p_name.split(" ")[-1]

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

func bench() -> Array[Player]:
	var result: Array[Player] = []
	for index in range(5, roster.size()):
		result.append(roster[index])
	return result

func starting_five_rating() -> float:
	var five := starters()
	if five.is_empty():
		return 0.0
	var total := 0
	for player in five:
		total += player.overall
	return float(total) / five.size()
