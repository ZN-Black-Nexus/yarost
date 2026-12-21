class_name Juice
extends RefCounted
## Game-feel helpers: bursts, hit flashes, scale punches, hit-stop. All static, all safe to call
## on nodes that may be freed a moment later.

static var _flash_mat: StandardMaterial3D

## Where effect nodes live, so they never end up as children of enemies or spawners.
static func effects_parent(from: Node) -> Node:
	var root := from.get_tree().root
	var fx := root.get_node_or_null("Main/Effects")
	return fx if fx != null else root

static func burst(from: Node, pos: Vector3, color: Color, amount: int = 14, speed: float = 5.0,
		size: float = 0.06, life: float = 0.5, burst_name: String = "Burst") -> CPUParticles3D:
	var b := CPUParticles3D.new()
	b.name = burst_name
	var mesh := SphereMesh.new()
	mesh.radius = size
	mesh.height = size * 2.0
	mesh.radial_segments = 6
	mesh.rings = 3
	b.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	b.material_override = mat
	b.amount = amount
	b.lifetime = life
	b.one_shot = true
	b.explosiveness = 1.0
	b.direction = Vector3.UP
	b.spread = 180.0
	b.initial_velocity_min = speed * 0.5
	b.initial_velocity_max = speed
	b.gravity = Vector3(0, -14, 0)
	effects_parent(from).add_child(b)
	b.global_position = pos
	b.emitting = true
	from.get_tree().create_timer(life + 1.0).timeout.connect(b.queue_free)
	return b

## Chunks that fly off, tumble and drop to the floor.
static func gibs(from: Node, pos: Vector3, away: Vector3, amount: int = 14) -> void:
	var parent := effects_parent(from)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.45, 0.02, 0.02)
	mat.roughness = 0.4
	for i in amount:
		var chunk := MeshInstance3D.new()
		chunk.name = "Gib"
		var mesh := BoxMesh.new()
		mesh.size = Vector3(randf_range(0.02, 0.07), randf_range(0.02, 0.05), randf_range(0.03, 0.11))
		chunk.mesh = mesh
		chunk.material_override = mat
		parent.add_child(chunk, true)
		chunk.global_position = pos
		var vel := away * randf_range(1.0, 5.0) + Vector3(randf_range(-3, 3), randf_range(1.5, 6.0), randf_range(-3, 3))
		var floor_y := pos.y - randf_range(1.1, 1.4)
		var spin := Vector3(randf_range(-12, 12), randf_range(-12, 12), randf_range(-12, 12))
		var tween := chunk.create_tween()
		tween.tween_method(func(t: float):
			var p := pos + vel * t + Vector3(0, -9.0 * t * t, 0)
			if p.y > floor_y:
				chunk.rotation = spin * t
			p.y = maxf(p.y, floor_y)
			chunk.global_position = p, 0.0, 0.8, 0.8)
		tween.tween_interval(1.5)
		tween.tween_property(chunk, "scale", Vector3.ZERO, 0.4)
		tween.tween_callback(chunk.queue_free)

## A pool of blood on the floor that spreads, lingers and fades.
static func splat(from: Node, pos: Vector3) -> void:
	var pool := MeshInstance3D.new()
	pool.name = "Splat"
	var mesh := CylinderMesh.new()
	mesh.top_radius = randf_range(0.6, 0.9)
	mesh.bottom_radius = mesh.top_radius
	mesh.height = 0.01
	mesh.radial_segments = 11
	pool.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.28, 0.0, 0.0, 0.85)
	pool.material_override = mat
	effects_parent(from).add_child(pool, true)
	pool.global_position = pos
	pool.scale = Vector3(0.2, 1.0, 0.2)
	var tween := pool.create_tween()
	tween.tween_property(pool, "scale", Vector3(1.0, 1.0, randf_range(0.7, 1.3)), 0.35)
	tween.tween_interval(6.0)
	tween.tween_property(mat, "albedo_color:a", 0.0, 1.5)
	tween.tween_callback(pool.queue_free)

## Flashes every mesh under `root` bright white for a moment (works on any imported model).
static func flash(root: Node, duration: float = 0.07) -> void:
	if _flash_mat == null:
		_flash_mat = StandardMaterial3D.new()
		_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flash_mat.albedo_color = Color(1, 1, 1)
	var meshes := root.find_children("*", "MeshInstance3D", true, false)
	for m in meshes:
		if m.name != "StaggerMarker":
			(m as MeshInstance3D).material_overlay = _flash_mat
	root.get_tree().create_timer(duration).timeout.connect(func():
		for m in meshes:
			if is_instance_valid(m):
				(m as MeshInstance3D).material_overlay = null)

## Quick scale pop (1 -> amount -> 1).
static func punch_scale(node: Node3D, amount: float = 1.15, time: float = 0.12) -> void:
	if node == null or not node.is_inside_tree():
		return
	if not node.has_meta("base_scale"):
		node.set_meta("base_scale", node.scale)
	var base: Vector3 = node.get_meta("base_scale")
	node.scale = base * amount
	node.create_tween().tween_property(node, "scale", base, time)

## Brief slow motion for impact. Never lets a weaker hit-stop shorten a stronger one, and the
## restore timer ignores time scale so it always fires.
static func hitstop(tree: SceneTree, time_scale: float, seconds: float) -> void:
	Engine.time_scale = minf(Engine.time_scale, time_scale)
	tree.create_timer(seconds, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0)
