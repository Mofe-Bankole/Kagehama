extends SceneTree
## Builds the Bell Warden's two phase tables:
##   res://actors/boss/warden_phase1.tres  "The Guardian"
##   res://actors/boss/warden_phase2.tres  "The Broken Pact"
## Run: godot --headless --path . -s res://tools/build_warden.gd
## Every number is an exported field: tune in the Inspector afterwards.
##
## Reading guide (what each tell asks of the player):
##   orange glow, white glint at impact   -> deflect on the glint
##   cold blue-white glow + thin whistle  -> thrust: step in (dodge toward)
##   red pulse + low warning              -> undeflectable: dodge
##   bronze pulse (the Final Toll)        -> perfect deflect only
##   dagger: draw click + left-hand glint -> a second, faster rhythm


func _initialize() -> void:
	var p1 := EnemyData.new()
	p1.display_name = "The Bell Warden"
	p1.max_hp = 220.0
	p1.max_posture = 260.0
	p1.posture_regen_delay = 2.0
	p1.posture_regen_rate = 11.0
	p1.deflect_chance = 0.4
	p1.block_chance = 0.45
	p1.max_deflect_chance = 0.85
	# The Guardian never hurries: a measured slow walk, no running.
	p1.move_speed = 1.15
	p1.circle_speed = 0.85
	p1.run_speed = 0.0
	p1.circle_distance = 4.0
	p1.alert_range = 11.0
	p1.cooldown_min = 1.0
	p1.cooldown_max = 1.8
	p1.recoil_time = 0.9
	p1.recover_time = 0.55
	p1.attack_turn_speed = 3.5

	var cut := _atk("Measured Cut", 0.55, 0.12, 0.6, 22, 26, 0.35, 1.0)
	var cut_r := _atk("Returning Cut", 0.4, 0.12, 0.55, 20, 24, 0.35, 0.7, -1)
	var overhead := _atk("Descending Duty", 1.0, 0.12, 0.7, 30, 34, 0.45, 0.8, 1, &"overhead")
	var hour_bow := _atk("The Hour Bows", 0.7, 0.05, 0.05, 0, 0, 0, -0.6, 1, &"bow_ritual")
	hour_bow.no_hit = true
	var s1 := _atk("First Hour", 0.38, 0.1, 0.18, 16, 20, 0.3, 0.6)
	var s2 := _atk("Second Hour", 0.3, 0.1, 0.18, 16, 20, 0.3, 0.5, -1)
	var s3 := _atk("Third Hour", 0.3, 0.1, 0.2, 16, 20, 0.3, 0.5)
	var s4 := _atk("Fourth Hour (ringing)", 0.55, 0.12, 0.75, 24, 30, 0.45, 0.9, 1, &"overhead")
	s4.silences = true
	var thrust := _atk("Pillar Thrust", 0.7, 0.15, 0.75, 26, 30, 0.45, 2.2, 1, &"thrust")
	thrust.is_thrust = true
	var grab := _atk("Taking the Dead", 0.85, 0.15, 0.9, 32, 0, 0.9, 1.4, 1, &"grab")
	grab.undeflectable = true
	grab.is_grab = true
	var cut_fast := _atk("Measured Cut", 0.45, 0.12, 0.25, 18, 22, 0.3, 0.8)
	var stab := _atk("Hidden Needle", 0.24, 0.08, 0.55, 14, 18, 0.3, 0.9, 1, &"stab_left", &"katana_dagger")
	var feint := _atk("Feigned Duty", 0.42, 0.05, 0.0, 0, 0, 0, 0.2, 1, &"overhead", &"katana_dagger")
	feint.no_hit = true
	var stab_late := _atk("Needle After the Feint", 0.3, 0.08, 0.6, 16, 20, 0.35, 1.0, 1, &"stab_left", &"katana_dagger")
	var bow_ready := _atk("Takes Up the Bow", 0.5, 0.05, 0.05, 0, 0, 0, 0.0, 1, &"none", &"bow")
	bow_ready.no_hit = true
	var aimed := _atk("Aimed Shot", 0.85, 0.05, 0.45, 16, 14, 0.3, 0.0, 1, &"bow", &"bow")
	aimed.projectile_speed = 24.0
	var katana_back := _atk("Draws Wasurene", 0.4, 0.05, 0.05, 0, 0, 0, 0.0, 1, &"none", &"katana")
	katana_back.no_hit = true

	p1.patterns = [
		_pat("Measured Cut", [cut], 2.8, 3.0),
		_pat("Cut and Return", [cut, cut_r], 2.8, 3.0),
		_pat("Descending Duty", [overhead], 2.6, 2.0),
		_pat("The Four Strikes of the Hour", [hour_bow, s1, s2, s3, s4], 2.6, 2.0),
		_pat("Pillar Thrust", [thrust], 4.2, 2.0),
		_pat("Taking the Dead", [grab], 2.2, 0.6, 0.0, 6.0),
		_pat("Hidden Needle", [cut_fast, stab, _sheathe_dagger()], 2.6, 2.0),
		_pat("Feigned Duty", [feint, stab_late, _sheathe_dagger()], 2.4, 1.2),
		_pat("The Bow", [bow_ready, aimed, katana_back], 30.0, 0.6, 7.0, 0.0, 6.0),
	]
	_save(p1, "warden_phase1")

	# Phase 2: the tanto stays drawn; strings interleave blade and dagger,
	# the bow punishes distance, and the Final Toll answers everything.
	var p2 := p1.duplicate(true) as EnemyData
	p2.display_name = "The Bell Warden"
	p2.max_hp = 240.0
	p2.max_posture = 320.0
	p2.posture_regen_rate = 12.0
	p2.cooldown_min = 0.5
	p2.cooldown_max = 1.1
	p2.recover_time = 0.45
	p2.recoil_time = 0.85
	p2.move_speed = 2.0
	p2.circle_speed = 1.4
	p2.run_speed = 4.6
	p2.run_distance = 7.0
	p2.circle_distance = 3.4
	p2.deflect_chance = 0.45
	var kd := &"katana_dagger"
	var o1 := _atk("Broken Oath I", 0.36, 0.1, 0.16, 18, 22, 0.3, 0.7, 1, &"swing", kd)
	var o2 := _atk("Broken Oath II", 0.3, 0.1, 0.16, 18, 22, 0.3, 0.5, -1, &"swing", kd)
	var o3 := _atk("Broken Oath III", 0.2, 0.08, 0.16, 14, 18, 0.3, 0.6, 1, &"stab_left", kd)
	var o4 := _atk("Broken Oath IV (held)", 0.55, 0.08, 0.16, 14, 18, 0.3, 0.6, 1, &"stab_left", kd)
	var o5 := _atk("Broken Oath V (ringing)", 0.45, 0.12, 0.7, 24, 30, 0.45, 0.9, 1, &"overhead", kd)
	o5.silences = true
	var thrust2 := _atk("Pillar Thrust", 0.6, 0.15, 0.25, 26, 30, 0.45, 2.4, 1, &"thrust", kd)
	thrust2.is_thrust = true
	var stab2 := _atk("Needle Behind the Pillar", 0.22, 0.08, 0.6, 14, 18, 0.3, 0.9, 1, &"stab_left", kd)
	var overhead2 := _atk("Descending Duty", 0.85, 0.12, 0.2, 30, 34, 0.45, 0.8, 1, &"overhead", kd)
	var stab3 := _atk("Needle Under the Blade", 0.25, 0.08, 0.6, 14, 18, 0.3, 0.8, 1, &"stab_left", kd)
	var q1 := _atk("First Hour", 0.32, 0.1, 0.16, 16, 20, 0.3, 0.6, 1, &"swing", kd)
	var q2 := _atk("Second Hour", 0.26, 0.1, 0.16, 16, 20, 0.3, 0.5, -1, &"swing", kd)
	var q3 := _atk("Third Hour", 0.26, 0.1, 0.18, 16, 20, 0.3, 0.5, 1, &"swing", kd)
	var q4 := _atk("Fourth Hour (ringing)", 0.48, 0.12, 0.7, 24, 30, 0.45, 0.9, 1, &"overhead", kd)
	q4.silences = true
	var grab2 := grab.duplicate() as AttackData
	grab2.weapon_set = kd
	var bow2 := bow_ready.duplicate() as AttackData
	bow2.startup = 0.35
	var quick1 := _atk("Quick Shot", 0.5, 0.05, 0.12, 14, 12, 0.3, 0.0, 1, &"bow", &"bow")
	quick1.projectile_speed = 26.0
	var quick2 := quick1.duplicate() as AttackData
	quick2.startup = 0.42
	quick2.recovery = 0.45
	var charged := _atk("Toll Arrow (charged)", 1.5, 0.05, 0.6, 34, 20, 0.6, 0.0, 1, &"bow", &"bow")
	charged.projectile_speed = 30.0
	charged.undeflectable = true
	var back2 := katana_back.duplicate() as AttackData
	back2.weapon_set = kd
	back2.startup = 0.35
	# He steps back toward the bell as he raises his fist, so the wave always
	# has distance to travel and can be read.
	var toll := _atk("The Final Toll", 1.2, 0.05, 0.8, 38, 90, 0.7, -3.0, 1, &"toll", kd)
	toll.projectile_speed = 8.0
	toll.perfect_only = true

	p2.patterns = [
		_pat("Broken Oath", [o1, o2, o3, o4, o5], 2.6, 4.0),
		_pat("Needle Behind the Pillar", [thrust2, stab2], 4.0, 2.5),
		_pat("Duty, Then the Needle", [overhead2, stab3], 2.6, 2.0),
		_pat("The Hours, Hurried", [q1, q2, q3, q4], 2.6, 1.5),
		_pat("Taking the Dead", [grab2], 2.2, 0.6, 0.0, 8.0),
		_pat("Volley", [bow2, quick1, quick2, back2], 30.0, 0.5, 6.0, 0.0, 7.0),
		_pat("Toll Arrow", [bow2, charged, back2], 30.0, 0.4, 8.0, 0.0, 4.0),
		_pat("The Final Toll", [toll], 30.0, 0.6, 0.0),
	]
	_save(p2, "warden_phase2")
	quit()


func _sheathe_dagger() -> AttackData:
	var a := _atk("Returns the Needle", 0.3, 0.05, 0.05, 0, 0, 0, 0.0, 1, &"none", &"katana")
	a.no_hit = true
	return a


func _atk(n: String, st: float, act: float, rec: float, dmg: float, pd: float, stun: float, lunge: float,
		dir: int = 1, pose: StringName = &"swing", set: StringName = &"katana") -> AttackData:
	var a := AttackData.new()
	a.display_name = n
	a.startup = st
	a.active = act
	a.recovery = rec
	a.chain_from = 99.0
	a.cancel_from = 99.0
	a.damage = dmg
	a.posture_damage = pd
	a.hit_stun = stun
	a.lunge_distance = lunge
	a.swing_direction = dir
	a.pose = pose
	a.weapon_set = set
	return a


func _pat(n: String, attacks: Array, max_range: float, weight: float, min_range: float = 0.0,
		turtle: float = 0.0, retreat: float = 0.0) -> AttackPattern:
	var p := AttackPattern.new()
	p.display_name = n
	var typed: Array[AttackData] = []
	for a in attacks:
		typed.append(a)
	p.attacks = typed
	p.max_range = max_range
	p.weight = weight
	p.min_range = min_range
	p.turtle_weight = turtle
	p.retreat_weight = retreat
	return p


func _save(d: EnemyData, file: String) -> void:
	print(file, ": ", d.patterns.size(), " patterns -> ", error_string(ResourceSaver.save(d, "res://actors/boss/%s.tres" % file)))
