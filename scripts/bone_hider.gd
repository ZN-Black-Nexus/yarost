extends SkeletonModifier3D
## Keeps one bone (and so whatever hangs off it) shrunk to nothing, after animation has run.

var bone := -1

func _process_modification_with_delta(_delta: float) -> void:
	get_skeleton().set_bone_pose_scale(bone, Vector3.ONE * 0.001)
