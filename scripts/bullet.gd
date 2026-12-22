class_name Bullet
extends Area3D
## Fast tracer round. Hits are found by sweeping a ray along each step, so nothing is skipped
## at high speed. The streak grows out of the muzzle instead of popping in behind it.

const DEFAULT_SPEED := 170.0
const DAMAGE := 10
const LIFETIME := 3.0
const TRACER_LENGTH := 3.0
const TRAIL_TIME := 0.09

var direction := Vector3.FORWARD
var damage := DAMAGE
var speed := DEFAULT_SPEED
var tint := Color(1.0, 0.85, 0.4)
var _travelled := 0.0
var _sweep_from := Vector3.ZERO
var _muzzle_pos := Vector3.ZERO
var _done := false
## What the most recent rounds hit (for tests and debugging).
static var recent_hits: Array[String] = []

@onready var mesh: MeshInstance3D = $MeshInstance3D

func _ready() -> void:
	add_to_group("bullets")
	monitoring = false  # the ray sweep below does all hit detection
	get_tree().create_timer(LIFETIME).timeout.connect(queue_free)
	if tint != Color(1.0, 0.85, 0.4):
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = tint
		mesh.material_override = mat

## `from` is the muzzle. `sweep_origin` is the shooter's eye: the first sweep starts there so an
## enemy closer than the muzzle is still hit.
func launch(from: Vector3, dir: Vector3, sweep_origin: Vector3 = Vector3.INF) -> void:
	global_position = from
	_muzzle_pos = from
	_sweep_from = from if sweep_origin == Vector3.INF else sweep_origin
	direction = dir.normalized()
	var up := Vector3.UP if absf(direction.y) < 0.99 else Vector3.RIGHT
	look_at(global_position + direction, up)  # tracer streak points along the flight path
	_update_tracer()

func _physics_process(delta: float) -> void:
	if _done:
		return
	var next := global_position + direction * speed * delta
	# Eye -> muzzle once (point-blank targets), then along the true flight path.
	if _sweep_from != global_position and _hit_between(_sweep_from, global_position):
		return
	if _hit_between(global_position, next):
		return
	_travelled += speed * delta
	global_position = next
	_sweep_from = next
	_update_tracer()

func _hit_between(a: Vector3, b: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(a, b)
	var player := get_tree().get_first_node_in_group("player") as CollisionObject3D
	if player:
		query.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return false
	_impact(hit["collider"], hit["position"])
	return true

## The mesh is a unit-length capsule lying along -Z: stretch it, keeping its tail at or ahead of
## the muzzle.
func _update_tracer() -> void:
	var length := clampf(_travelled, 0.3, TRACER_LENGTH)
	mesh.scale = Vector3(1.0, length / (mesh.mesh as CapsuleMesh).height, 1.0)
	mesh.position = Vector3(0, 0, length * 0.5)

func _impact(body: Object, point: Vector3) -> void:
	_done = true
	recent_hits.append("%s@%s" % [body.get_path() if body is Node and body.is_inside_tree() else str(body), point])
	if recent_hits.size() > 12:
		recent_hits.pop_front()
	Juice.burst(self, point, Color(1.0, 0.85, 0.4), 10, 5.0, 0.04, 0.3, "Spark")
	_trail(point)
	if body.has_method("take_damage"):
		body.take_damage(damage, "gun", direction * 2.0)
	queue_free()

## A streak from the muzzle to the impact that fades at once, so close-range shots still read.
func _trail(to: Vector3) -> void:
	var span := to - _muzzle_pos
	if span.length() < 0.5:
		return
	var trail := MeshInstance3D.new()
	trail.name = "Trail"
	var box := BoxMesh.new()
	box.size = Vector3(0.018, 0.018, span.length())
	trail.mesh = box
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.85, 0.5, 0.7)
	trail.material_override = mat
	var fx := Juice.effects_parent(self)
	fx.add_child(trail)
	var dir := span.normalized()
	trail.look_at_from_position(_muzzle_pos + span * 0.5, to, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT)
	var tween := trail.create_tween()
	tween.tween_property(mat, "albedo_color:a", 0.0, TRAIL_TIME)
	tween.tween_callback(trail.queue_free)
