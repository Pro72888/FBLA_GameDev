extends RefCounted
class_name Player

var id: String
var full_name: String
var position: String
var age: int
var overall: int
var offense: int
var defense: int

func _init(
	p_id: String,
	p_full_name: String,
	p_position: String,
	p_age: int,
	p_overall: int,
	p_offense: int,
	p_defense: int
) -> void:
	id = p_id
	full_name = p_full_name
	position = p_position
	age = p_age
	overall = p_overall
	offense = p_offense
	defense = p_defense