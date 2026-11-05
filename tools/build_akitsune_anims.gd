extends SceneTree
## Builds res://assets/characters/akitsune/akitsune_anims.tres from the
## retargeted Mixamo clips (bones already renamed to the humanoid profile by
## the FBX import settings). Rewrites track paths to the LOWPO skeleton,
## strips hip travel (movement is code-driven), sets loop modes.
##   godot --headless --path . -s res://tools/build_akitsune_anims.gd

const SRC := "res://assets/characters/mixamo_action_adventure/"
const OUT := "res://assets/characters/akitsune/akitsune_anims.tres"
## Path from the AnimationPlayer's root (the samurai model root) to its skeleton.
const SKELETON_PATH := "Samurai_metarig/GeneralSkeleton"

# name -> [file, loop]
const CLIPS := {
	"idle": ["idle.fbx", true],
	"walk": ["walk.fbx", true],
	"run": ["run.fbx", true],
	"roll": ["roll.fbx", false],
}


func _initialize() -> void:
	var lib := AnimationLibrary.new()
	for clip_name: String in CLIPS:
		var spec: Array = CLIPS[clip_name]
		var scene := (load(SRC + spec[0]) as PackedScene).instantiate()
		var player := scene.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
		var source := player.get_animation(player.get_animation_list()[0])
		var anim := source.duplicate(true) as Animation
		for t in anim.get_track_count():
			var path := String(anim.track_get_path(t))
			anim.track_set_path(t, NodePath(path.replace("%GeneralSkeleton", SKELETON_PATH)))
			if anim.track_get_type(t) == Animation.TYPE_POSITION_3D and path.ends_with(":Hips"):
				# Natural stride speed, in hips-height units per second. The
				# animator multiplies by each body's size to match playback to
				# ground speed (no foot sliding).
				var p0: Vector3 = anim.position_track_interpolate(t, 0.0)
				var p1: Vector3 = anim.position_track_interpolate(t, anim.length)
				lib.set_meta(clip_name + "_stride", Vector2(p1.x - p0.x, p1.z - p0.z).length() / anim.length)
				_strip_travel(anim, t)
		anim.loop_mode = Animation.LOOP_LINEAR if spec[1] else Animation.LOOP_NONE
		lib.add_animation(clip_name, anim)
		print("  %-5s %.2f s, %d tracks" % [clip_name, anim.length, anim.get_track_count()])
		scene.free()
	# Combat stance: the idle's first frame held still (the idle itself looks
	# around, which must never play under guard or in a fight).
	lib.add_animation(&"stance", _hold_frame(lib.get_animation(&"idle"), 0.0))
	var guard_walk := lib.get_animation(&"walk").duplicate(true) as Animation
	lib.add_animation(&"guard_walk", guard_walk)
	print("  stance (held frame), guard_walk")
	print("build_akitsune_anims: ", error_string(ResourceSaver.save(lib, OUT)))
	quit()


func _hold_frame(source: Animation, time: float) -> Animation:
	var anim := Animation.new()
	anim.length = 0.5
	anim.loop_mode = Animation.LOOP_LINEAR
	for t in source.get_track_count():
		var type := source.track_get_type(t)
		var value: Variant
		match type:
			Animation.TYPE_ROTATION_3D:
				value = source.rotation_track_interpolate(t, time)
			Animation.TYPE_POSITION_3D:
				value = source.position_track_interpolate(t, time)
			Animation.TYPE_SCALE_3D:
				value = source.scale_track_interpolate(t, time)
			_:
				continue
		var nt := anim.add_track(type)
		anim.track_set_path(nt, source.track_get_path(t))
		anim.track_insert_key(nt, 0.0, value)
	return anim


## Keeps the hips' vertical bob, removes forward/sideways travel.
func _strip_travel(anim: Animation, t: int) -> void:
	var first := anim.track_get_key_value(t, 0) as Vector3
	for k in anim.track_get_key_count(t):
		var v := anim.track_get_key_value(t, k) as Vector3
		anim.track_set_key_value(t, k, Vector3(first.x, v.y, first.z))
