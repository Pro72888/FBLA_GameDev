extends RefCounted
class_name InjuryManager

const MINOR_INJURIES := ["Mild Ankle Tweaks", "Finger Jam", "Calf Tightness", "Bruised Shoulder"]
const MODERATE_INJURIES := ["Ankle Sprain", "Hamstring Strain", "Knee Soreness", "Wrist Sprain"]
const SEVERE_INJURIES := ["High Ankle Sprain", "MCL Sprain", "Back Strain"]

static func roll_in_game_injury(player: Player, rng: RandomNumberGenerator) -> Dictionary:
	# Uncommon by design; rises when fatigue > 65 or stamina is low
	var fatigue_risk := maxf(0.0, (player.fatigue - 55.0) * 0.0005)
	var stam_risk := maxf(0.0, (80.0 - float(player.stamina)) * 0.0003)
	var prob := 0.0035 + fatigue_risk + stam_risk
	if rng.randf() >= prob:
		return {}

	var roll := rng.randf()
	var severity := "Minor"
	var duration := 0
	var inj_name: String = String(MINOR_INJURIES[rng.randi_range(0, MINOR_INJURIES.size() - 1)])
	if roll > 0.88:
		severity = "Severe"
		duration = rng.randi_range(2, 4)
		inj_name = String(SEVERE_INJURIES[rng.randi_range(0, SEVERE_INJURIES.size() - 1)])
	elif roll > 0.45:
		severity = "Moderate"
		duration = rng.randi_range(1, 2)
		inj_name = String(MODERATE_INJURIES[rng.randi_range(0, MODERATE_INJURIES.size() - 1)])

	player.injury_status = severity
	player.injury_name = inj_name
	player.recovery_games = duration
	if severity != "Minor":
		player.morale = maxf(10.0, player.morale - 6.0)
	return {
		"player": player,
		"severity": severity,
		"injury_name": inj_name,
		"recovery_games": duration,
	}

static func advance_recovery(team: Team) -> Array[String]:
	var recovered: Array[String] = []
	if team == null:
		return recovered
	for p in team.roster:
		# Natural fatigue recovery between games
		p.fatigue = maxf(0.0, p.fatigue - 24.0)
		if p.injury_status == "Minor":
			p.injury_status = "Healthy"
			p.injury_name = ""
			p.recovery_games = 0
			recovered.append("%s cleared from minor soreness." % p.full_name)
		elif p.injury_status != "Healthy":
			p.recovery_games = maxi(0, p.recovery_games - 1)
			if p.recovery_games == 0:
				var old_inj := p.injury_name
				p.injury_status = "Healthy"
				p.injury_name = ""
				p.morale = minf(100.0, p.morale + 5.0)
				recovered.append("%s has recovered from %s and is cleared to play!" % [p.full_name, old_inj])
	return recovered
