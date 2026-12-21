extends Node3D
## First-person arms: the theme's player model with everything but the arms cut away, posed each
## frame by two-bone IK so the hands follow whatever the weapon is doing.
##
## A "grip" is a Dictionary in this node's space (= camera space):
##   point: where the palm closes, fingers: direction the knuckles point,
##   thumb: direction the gripped handle runs, out of the thumb side.
## Themes without the needed bones simply get no arms. theme.cfg [viewmodel] can override the
## bone names and the animation the closed-fist finger pose is taken from.

const DEFAULT_BONES := {
	"r": ["upperarm_r", "lowerarm_r", "hand_r"],
	"l": ["upperarm_l", "lowerarm_l", "hand_l"],
}
const SHOULDERS := {"r": Vector3(0.24, -0.50, 0.04), "l": Vector3(-0.16, -0.54, 0.0)}
const ELBOW_POLES := {"r": Vector3(0.6, -1.0, 0.2), "l": Vector3(-0.3, -1.0, 0.2)}
const PALM_LENGTH := 0.085
const PALM_DEPTH := 0.03
const MAX_STRETCH := 0.97

var skeleton: Skeleton3D
var _bones := {}  # side -> [upper, fore, hand] bone indices
static var _mesh_cache := {}

## Builds the arms. False if the active theme's model cannot provide them.
func setup(character: Dictionary = {}) -> bool:
	var cfg := ThemeLoader.config()
	var model: Node3D = ContentDefs.make_model(character) if not character.is_empty() else null
	if model == null:
		model = ThemeLoader.model(str(cfg.get_value("viewmodel", "body", "player/body")))
	if model != null and not character.is_empty():
		ContentDefs.tint(model, character["color"])
	if model == null:
		return false
	add_child(model)
	var found := model.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		model.queue_free()
		return false
	skeleton = found[0]
	for side in DEFAULT_BONES:
		var names: Array = cfg.get_value("viewmodel", "arm_" + side, DEFAULT_BONES[side])
		var ids: Array[int] = []
		for n in names:
			ids.append(skeleton.find_bone(n))
		if ids.size() != 3 or ids.has(-1):
			model.queue_free()
			skeleton = null
			return false
		_bones[side] = ids
	_close_fists(model, str(cfg.get_value("viewmodel", "fist_anim", "idle")))
	_cut_to_arms(model)
	return true

## Takes the finger pose from an animation, then drops the AnimationPlayer so only IK moves us.
func _close_fists(model: Node, anim: String) -> void:
	var ap := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap == null:
		return
	var real := ThemeLoader.resolve(ap, anim)
	if real == "":
		real = anim if ap.has_animation(anim) else ""
	if real != "":
		ap.play(real)
		ap.seek(0.0, true)
		ap.stop(true)
	ap.get_parent().remove_child(ap)
	ap.free()

func _arm_bone_names() -> Array[String]:
	var out: Array[String] = []
	for i in skeleton.get_bone_count():
		var b := i
		while b >= 0:
			if b == _bones["r"][0] or b == _bones["l"][0]:
				out.append(skeleton.get_bone_name(i))
				break
			b = skeleton.get_bone_parent(b)
	return out

func _cut_to_arms(model: Node) -> void:
	var keep := _arm_bone_names()
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or mi.skin == null:
			mi.visible = false
			continue
		var materials: Array[Material] = []
		for s in mi.mesh.get_surface_count():
			materials.append(mi.get_active_material(s))
		var key := mi.mesh.get_rid()
		if not _mesh_cache.has(key):
			_mesh_cache[key] = _filter_mesh(mi.mesh, mi.skin, keep)
		var cut: ArrayMesh = _mesh_cache[key]
		if cut == null:
			mi.visible = false
			continue
		mi.mesh = cut
		for s in cut.get_surface_count():
			mi.set_surface_override_material(s, materials[int(cut.surface_get_name(s))])
		mi.custom_aabb = AABB(Vector3(-3, -3, -3), Vector3(6, 6, 6))  # posed far from rest
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Keeps the triangles whose corners are all mostly weighted to arm bones. Null if none are.
static func _filter_mesh(mesh: Mesh, skin: Skin, keep: Array[String]) -> ArrayMesh:
	var arm_bind := {}
	for i in skin.get_bind_count():
		if keep.has(str(skin.get_bind_name(i))):
			arm_bind[i] = true
	var out := ArrayMesh.new()
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var count: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		if count == 0 or bones.is_empty():
			continue
		var per := bones.size() / count
		var is_arm := PackedByteArray()
		is_arm.resize(count)
		for v in count:
			var total := 0.0
			for k in per:
				if arm_bind.has(bones[v * per + k]):
					total += weights[v * per + k]
			is_arm[v] = 1 if total > 0.5 else 0
			if is_arm[v]:  # drop torso influence, or those corners stay behind at the rest pose
				for k in per:
					weights[v * per + k] = weights[v * per + k] / total if arm_bind.has(bones[v * per + k]) else 0.0
		var kept := PackedInt32Array()
		for t in range(0, index.size(), 3):
			if is_arm[index[t]] and is_arm[index[t + 1]] and is_arm[index[t + 2]]:
				kept.append_array([index[t], index[t + 1], index[t + 2]])
		if kept.is_empty():
			continue
		arrays[Mesh.ARRAY_INDEX] = kept
		arrays[Mesh.ARRAY_WEIGHTS] = weights
		var flags := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per == 8 else 0
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		out.surface_set_name(out.get_surface_count() - 1, str(s))  # remembers the source surface
	return out if out.get_surface_count() > 0 else null

## Poses one arm ("r" or "l") so its palm sits on the grip.
func reach(side: String, grip: Dictionary) -> void:
	if skeleton == null or not is_inside_tree():
		return
	var ids: Array = _bones[side]
	var to_skel := (global_transform.affine_inverse() * skeleton.global_transform).affine_inverse()
	var upper_rest := skeleton.get_bone_global_rest(ids[0])
	var fore_rest := skeleton.get_bone_global_rest(ids[1])
	var hand_rest := skeleton.get_bone_global_rest(ids[2])
	var upper_len := upper_rest.origin.distance_to(fore_rest.origin)
	var fore_len := fore_rest.origin.distance_to(hand_rest.origin)

	# Hand orientation: map the rest hand's (fingers, thumb) axes onto the grip's.
	var rest_fingers := (hand_rest.origin - fore_rest.origin).normalized()
	var rest_thumb := Vector3(0, 0, 1)  # T-pose hands: thumbs toward the character's front
	var rest_back := rest_fingers.cross(rest_thumb).normalized() * (1.0 if side == "r" else -1.0)
	var fingers: Vector3 = (to_skel.basis * (grip["fingers"] as Vector3)).normalized()
	var thumb: Vector3 = (to_skel.basis * (grip["thumb"] as Vector3)).normalized()
	var turn := _frame(fingers, thumb) * _frame(rest_fingers, rest_thumb).inverse()
	var hand_basis := turn * hand_rest.basis
	var palm := rest_fingers * PALM_LENGTH - rest_back * PALM_DEPTH
	var wrist: Vector3 = to_skel * (grip["point"] as Vector3) - turn * palm

	# Two-bone IK. Out of reach: the shoulder (never on screen) comes forward instead.
	var shoulder: Vector3 = to_skel * (SHOULDERS[side] as Vector3)
	var span := wrist - shoulder
	var limit := (upper_len + fore_len) * MAX_STRETCH
	if span.length() > limit:
		shoulder = wrist - span.normalized() * limit
		span = wrist - shoulder
	var dist := maxf(span.length(), absf(upper_len - fore_len) + 0.01)
	var along := span.normalized()
	var pole: Vector3 = to_skel.basis * (ELBOW_POLES[side] as Vector3)
	var out := (pole - along * pole.dot(along)).normalized()
	var bend := acos(clampf((upper_len * upper_len + dist * dist - fore_len * fore_len) / (2.0 * upper_len * dist), -1.0, 1.0))
	var elbow := shoulder + (along * cos(bend) + out * sin(bend)) * upper_len

	var q1 := Quaternion((fore_rest.origin - upper_rest.origin).normalized(), (elbow - shoulder).normalized())
	var fore_dir := q1 * (hand_rest.origin - fore_rest.origin).normalized()
	var q2 := Quaternion(fore_dir, (wrist - elbow).normalized()) * q1
	# Half of the hand's twist goes into the forearm so the wrist does not pinch.
	var axis := (wrist - elbow).normalized()
	var rel := (hand_basis * (Basis(q2) * hand_rest.basis).inverse()).get_rotation_quaternion()
	var proj := axis * Vector3(rel.x, rel.y, rel.z).dot(axis)
	var twist := Quaternion(proj.x, proj.y, proj.z, rel.w)
	if twist.length_squared() > 0.0001:
		q2 = Quaternion.IDENTITY.slerp(twist.normalized(), 0.5) * q2

	skeleton.set_bone_global_pose(ids[0], Transform3D(Basis(q1) * upper_rest.basis, shoulder))
	skeleton.set_bone_global_pose(ids[1], Transform3D(Basis(q2) * fore_rest.basis, elbow))
	skeleton.set_bone_global_pose(ids[2], Transform3D(hand_basis, wrist))

static func _frame(forward: Vector3, up: Vector3) -> Basis:
	var x := forward.normalized()
	var y := up - x * up.dot(x)
	if y.length_squared() < 0.0001:
		y = x.cross(Vector3.RIGHT)
	y = y.normalized()
	return Basis(x, y, x.cross(y))

## World position of a hand, for effects and tests.
func hand_position(side: String) -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(_bones[side][2]).origin
