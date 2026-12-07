extends CharacterBody3D

signal health_changed(value: int)

const SPEED := 7.0
const JUMP_VELOCITY := 7.0
const GRAVITY := 20.0
const MOUSE_SENSITIVITY := 0.003
const MAX_HEALTH := 100

var health := MAX_HEALTH
var dead := false
var mouse_captured := false
var bullet_scene: PackedScene = preload("res://scenes/bullet.tscn")

@onready var pivot: Node3D = $CameraPivot
@onready var muzzle: Marker3D = $CameraPivot/MuzzlePoint
@onready var camera: Camera3D = $CameraPivot/Camera3D

func _ready() -> void:
	add_to_group("player")
	set_mouse_captured(true)
	# HUD is a sibling that readies after us; wait one frame before first update.
	await get_tree().process_frame
	_update_hud()

func set_mouse_captured(captured: bool) -> void:
	mouse_captured = captured
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE

func _update_hud() -> void:
	var hud := get_node_or_null("/root/Main/HUD")
	if hud and hud.has_method("set_health"):
		hud.set_health(health)
	health_changed.emit(health)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
		set_mouse_captured(false)
	elif event.is_action_pressed("shoot"):
		if not mouse_captured:
			set_mouse_captured(true)
		else:
			shoot()
	elif event is InputEventMouseMotion and mouse_captured:
		rotate_y(-event.relative.x * MOUSE_SENSITIVITY)
		pivot.rotate_x(-event.relative.y * MOUSE_SENSITIVITY)
		pivot.rotation.x = clampf(pivot.rotation.x, deg_to_rad(-89.0), deg_to_rad(89.0))

func shoot() -> void:
	var bullet := bullet_scene.instantiate()
	get_parent().add_child(bullet)
	bullet.launch(muzzle.global_position, -camera.global_transform.basis.z)

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = JUMP_VELOCITY
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := (transform.basis * Vector3(input.x, 0, input.y)).normalized()
	velocity.x = dir.x * SPEED
	velocity.z = dir.z * SPEED
	move_and_slide()

func take_damage(amount: int) -> void:
	if dead:
		return
	health = maxi(0, health - amount)
	_update_hud()
	if health == 0:
		die()

func die() -> void:
	dead = true
	set_mouse_captured(false)
	set_process_unhandled_input(false)
	set_physics_process(false)
