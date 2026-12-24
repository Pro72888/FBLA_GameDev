extends RefCounted
class_name Team

var id: String
var name: String
var abbreviation: String
var city: String
var roster: Array[Player] = []
var wins: int = 0
var losses: int = 0

func _init(p_id: String, p_name: String, p_abbreviation: String, p_city: String) -> void:
	id = p_id
	name = p_name
	abbreviation = p_abbreviation
	city = p_city

func average_rating() -> float:
	if roster.is_empty():
		return 0.0
	var rating_total := 0
	for player in roster:
		rating_total += player.overall
	return float(rating_total) / roster.size()