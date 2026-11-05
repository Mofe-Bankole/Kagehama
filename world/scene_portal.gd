extends Area3D
## Walk into it to travel to another scene (e.g. the shrine path to the estate).

@export_file("*.tscn") var target_scene: String


func _ready() -> void:
	body_entered.connect(func(body: Node3D) -> void:
		if body.is_in_group(&"player") and target_scene != "":
			get_tree().change_scene_to_file.call_deferred(target_scene))
