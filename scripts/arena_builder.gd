class_name ArenaBuilder
extends RefCounted
## Builds an arena definition into the world, on top of whatever the theme set up.

const ENV_KEYS := {
	"sky_top_color": "sky_top_color", "sky_horizon_color": "sky_horizon_color", "sun_color": "sun_color",
	"sun_energy": "sun_energy", "sun_angle": "sun_rotation_degrees", "ambient_color": "ambient_color",
	"ambient_energy": "ambient_energy", "fog_color": "fog_color", "fog_density": "fog_density",
}

static func apply(world: Node3D, d: Dictionary) -> void:
	if d.is_empty():
		return
	var env := {}
	for key in ENV_KEYS:
		if d[key] != null:
			env[ENV_KEYS[key]] = d[key]
	if d["fog_density"] != null or d["fog_color"] != null:
		env["fog_enabled"] = true
	if d["sky_image"] != "":
		env["sky"] = ContentDefs.file_path(d, "sky_image")
	# A fill light by default, so faces turned from the sun are not pitch black.
	if not env.has("ambient_color"):
		env["ambient_color"] = Color(0.45, 0.43, 0.5)
	if not env.has("ambient_energy"):
		env["ambient_energy"] = 0.8
	ThemeLoader.apply_environment(world, env)

	var arena := Node3D.new()
	arena.name = "Arena"
	world.add_child(arena)
	var size: float = d["size"]
	_floor(world, arena, d, size)
	var h: float = d["height"]
	if h > 0.0:
		for side in [Vector3(0, 0, -1), Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(1, 0, 0)]:
			var along_x: bool = side.x == 0.0
			_box(arena, side * (size * 0.5 + 0.5) + Vector3(0, h * 0.5, 0),
				Vector3(size + 2.0, h, 1.0) if along_x else Vector3(1.0, h, size + 2.0), d["color"])
	var solids: Array[AABB] = []
	for box in d["boxes"]:
		var color: Color = box[2] if box.size() > 2 and box[2] is Color else d["color"]
		_box(arena, box[0], (box[1] as Vector3).abs(), color)
		var extent: Vector3 = (box[1] as Vector3).abs()
		solids.append(AABB(box[0] - extent * 0.5, extent))
	for pad in d["pads"]:
		_pad(arena, pad[0], clampf(float(pad[1]) if pad.size() > 1 else 16.0, 5.0, 60.0))
	var model_path := ContentDefs.file_path(d, "model")
	if model_path != "":
		var model := ModelLoader.load_scene(model_path)
		if model:
			arena.add_child(model)
			for mi in model.find_children("*", "MeshInstance3D", true, false):
				(mi as MeshInstance3D).create_trimesh_collision()
	# The spawner keeps enemies inside and out of the solid blocks.
	world.set_meta("arena_half", size * 0.5)
	world.set_meta("arena_solids", solids)
	var player := world.get_node_or_null("Player") as Node3D
	if player:
		var spawn: Vector3 = d["player_spawn"]
		player.position = spawn + Vector3(0, player.position.y, 0)

static func _floor(world: Node3D, arena: Node3D, d: Dictionary, size: float) -> void:
	var material: StandardMaterial3D = null
	var ground := world.get_node_or_null("Ground") as MeshInstance3D
	if ground:
		var current := ground.get_surface_override_material(0) as StandardMaterial3D
		if current:
			material = current.duplicate()
		world.remove_child(ground)
		ground.queue_free()
	if material == null:
		material = StandardMaterial3D.new()
	var texture := ThemeLoader.load_texture(ContentDefs.file_path(d, "floor_texture"))
	if texture:
		material.albedo_texture = texture
	if d["floor_color"] != null:
		material.albedo_color = d["floor_color"]
	material.uv1_scale = Vector3(size / d["tile"], size / d["tile"], 1.0)
	var body := StaticBody3D.new()
	body.name = "Floor"
	var mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(size, size)
	mesh.mesh = plane
	mesh.material_override = material
	body.add_child(mesh)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size, 2.0, size)
	shape.shape = box
	shape.position.y = -1.0
	body.add_child(shape)
	arena.add_child(body)

static func _box(arena: Node3D, at: Vector3, size: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.position = at
	var mesh := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = size
	mesh.mesh = box_mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh.material_override = mat
	body.add_child(mesh)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	arena.add_child(body)

static func _pad(arena: Node3D, at: Vector3, strength: float) -> void:
	var area := Area3D.new()
	area.name = "JumpPad"
	area.position = at
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.4, 0.6, 2.4)
	shape.shape = box
	shape.position.y = 0.3
	area.add_child(shape)
	var mesh := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.2
	disc.bottom_radius = 1.3
	disc.height = 0.12
	mesh.mesh = disc
	mesh.position.y = 0.06
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.55, 0.1)
	mesh.material_override = mat
	area.add_child(mesh)
	area.body_entered.connect(func(body: Node3D):
		if body is CharacterBody3D:
			body.velocity.y = strength
			Sfx.play(body, "dash", -4.0))
	arena.add_child(area, true)
