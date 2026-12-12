extends Area3D

const SPEED := 40.0
const DAMAGE := 10
const LIFETIME := 3.0

var direction := Vector3.FORWARD

func _ready() -> void:
	add_to_group("bullets")
	body_entered.connect(_on_body_entered)
	get_tree().create_timer(LIFETIME).timeout.connect(queue_free)

func launch(from: Vector3, dir: Vector3) -> void:
	global_position = from
	direction = dir.normalized()
	var up := Vector3.UP if absf(direction.y) < 0.99 else Vector3.RIGHT
	look_at(global_position + direction, up)  # tracer streak points along the flight path

func _physics_process(delta: float) -> void:
	global_position += direction * SPEED * delta

func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		return
	Juice.burst(self, global_position, Color(1.0, 0.85, 0.4), 10, 5.0, 0.04, 0.3, "Spark")
	if body.has_method("take_damage"):
		body.take_damage(DAMAGE, "gun")
	queue_free()
