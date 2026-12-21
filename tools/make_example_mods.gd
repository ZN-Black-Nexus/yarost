extends SceneTree
## Regenerates the models of the example mods (examples/mods). They are built from code so the
## repo carries no third-party art for them.

var _materials := {}

func _initialize() -> void:
	_save(_scythe(), "res://examples/mods/giant_scythe/weapons/scythe.glb")
	_save(_dagger(), "res://examples/mods/dagger/weapons/dagger.glb")
	quit()

func _material(color: Color, metal: float) -> StandardMaterial3D:
	var key := color.to_html()
	if not _materials.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.metallic = metal
		m.roughness = 0.45
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_materials[key] = m
	return _materials[key]

func _box(root: Node3D, size: Vector3, at: Vector3, color: Color, metal: float = 0.0) -> void:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	box.material = _material(color, metal)
	mi.mesh = box
	mi.position = at
	root.add_child(mi)

## A flat blade drawn from a list of [edge, spine] point pairs, root to tip.
func _blade(root: Node3D, pairs: Array, color: Color) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in pairs.size() - 1:
		var a: Array = pairs[i]
		var b: Array = pairs[i + 1]
		for v in [a[0], a[1], b[1], a[0], b[1], b[0]]:
			st.add_vertex(v)
	st.generate_normals()
	st.set_material(_material(color, 0.6))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	root.add_child(mi)

## Grip at the origin, business end along -Z (the weapon convention).
func _scythe() -> Node3D:
	var root := Node3D.new()
	_box(root, Vector3(0.05, 0.05, 2.1), Vector3(0, 0, -0.55), Color(0.16, 0.09, 0.07))
	_box(root, Vector3(0.08, 0.08, 0.16), Vector3(0, 0, 0.5), Color(0.5, 0.05, 0.05), 0.4)
	_box(root, Vector3(0.13, 0.11, 0.2), Vector3(0, 0, -1.55), Color(0.2, 0.2, 0.22), 0.7)
	var pairs := []
	var steps := 10
	for i in steps + 1:
		var t := float(i) / steps
		var x := -1.25 * t
		var z := -1.62 + 0.75 * t * t
		var width := 0.34 * (1.0 - t)
		pairs.append([Vector3(x, 0, z + width), Vector3(x, 0, z - 0.05 * (1.0 - t))])
	_blade(root, pairs, Color(0.75, 0.77, 0.82))
	_blade(root, [[Vector3(0.05, 0, -1.65), Vector3(0.05, 0, -1.45)], [Vector3(0.42, 0, -1.5), Vector3(0.42, 0, -1.5)]], Color(0.6, 0.06, 0.06))
	return root

func _dagger() -> Node3D:
	var root := Node3D.new()
	_box(root, Vector3(0.035, 0.045, 0.14), Vector3(0, 0, 0.01), Color(0.1, 0.08, 0.08))
	_box(root, Vector3(0.16, 0.04, 0.035), Vector3(0, 0, -0.08), Color(0.55, 0.42, 0.12), 0.8)
	_blade(root, [[Vector3(-0.035, 0, -0.09), Vector3(0.035, 0, -0.09)], [Vector3(-0.03, 0, -0.3), Vector3(0.03, 0, -0.3)], [Vector3(0, 0, -0.42), Vector3(0, 0, -0.42)]], Color(0.8, 0.82, 0.86))
	return root

func _save(node: Node3D, path: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_scene(node, state)
	if err == OK:
		err = doc.write_to_filesystem(state, ProjectSettings.globalize_path(path))
	print(path, " -> ", error_string(err))
	node.free()
