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
				_strip_travel(anim, t)
		anim.loop_mode = Animation.LOOP_LINEAR if spec[1] else Animation.LOOP_NONE
		lib.add_animation(clip_name, anim)
		print("  %-5s %.2f s, %d tracks" % [clip_name, anim.length, anim.get_track_count()])
		scene.free()
	print("build_akitsune_anims: ", error_string(ResourceSaver.save(lib, OUT)))
	quit()


## Keeps the hips' vertical bob, removes forward/sideways travel.
func _strip_travel(anim: Animation, t: int) -> void:
	var first := anim.track_get_key_value(t, 0) as Vector3
	for k in anim.track_get_key_count(t):
		var v := anim.track_get_key_value(t, k) as Vector3
		anim.track_set_key_value(t, k, Vector3(first.x, v.y, first.z))
