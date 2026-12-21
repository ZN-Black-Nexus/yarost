extends MeshInstance3D
## Ribbon swept out by a blade: samples the weapon holder every frame while the swing lasts.

const SWEEP_TIME := 0.18
const FADE_TIME := 0.1
const HILT := Vector3(0, 0, -0.2)  # holder space: blades point along -Z
const TIP := Vector3(0, 0, -0.8)

var blade: Node3D
var time_scale := 1.0
var _age := 0.0
var _points: Array = []  # [hilt, tip, age] in the parent's space
var _im := ImmediateMesh.new()

func _ready() -> void:
	mesh = _im
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = mat
	_sample()

func _process(delta: float) -> void:
	_age += delta * time_scale
	if _age > SWEEP_TIME + FADE_TIME or not is_instance_valid(blade):
		queue_free()
		return
	if _age <= SWEEP_TIME:
		_sample()
	_rebuild()

func _sample() -> void:
	var t := blade.transform
	var p := blade.get_parent() as Node3D
	while p != get_parent() and p != null:
		t = p.transform * t
		p = p.get_parent() as Node3D
	_points.append([t * HILT, t * TIP, _age])

func _rebuild() -> void:
	_im.clear_surfaces()
	if _points.size() < 2:
		return
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for pt in _points:
		var fade := clampf(1.0 - (_age - pt[2]) / FADE_TIME, 0.0, 1.0)
		_im.surface_set_color(Color(1.0, 0.85, 0.8, 0.0))
		_im.surface_add_vertex(pt[0])
		_im.surface_set_color(Color(1.0, 0.92, 0.85, 0.75 * fade))
		_im.surface_add_vertex(pt[1])
	_im.surface_end()
