extends CharacterBody3D

signal health_changed(value: int)
signal died
signal weapon_changed(weapon_name: String)

const SPEED := 7.0
const JUMP_VELOCITY := 7.0
const GRAVITY := 20.0
const MOUSE_SENSITIVITY := 0.003
const MAX_HEALTH := 100

# Weapons, in switch order. Ids are theme-agnostic; the HUD shows the display names.
const WEAPONS: Array[String] = ["gun", "melee"]
const WEAPON_NAMES: Array[String] = ["Gun", "Melee"]
const GUN_COOLDOWN := 0.25
const MELEE_COOLDOWN := 0.5
const MELEE_RANGE := 2.5
const MELEE_DAMAGE := 25
const MELEE_ARC_DEG := 50.0  # half-angle of the swing cone

var health := MAX_HEALTH
var dead := false
var mouse_captured := false
var weapon := 0
var _attack_cd := 0.0
var bullet_scene: PackedScene = preload("res://scenes/bullet.tscn")

@onready var pivot: Node3D = $CameraPivot
@onready var muzzle: Marker3D = $CameraPivot/MuzzlePoint
@onready var camera: Camera3D = $CameraPivot/Camera3D
@onready var gun_model: Node3D = $CameraPivot/GunModel
@onready var melee_model: Node3D = $CameraPivot/MeleeModel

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
		hud.set_weapon(WEAPON_NAMES[weapon])
	health_changed.emit(health)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
		set_mouse_captured(false)
	elif event.is_action_pressed("shoot"):
		if not mouse_captured:
			set_mouse_captured(true)
		else:
			attack()
	elif event.is_action_pressed("weapon_1"):
		set_weapon(0)
	elif event.is_action_pressed("weapon_2"):
		set_weapon(1)
	elif event.is_action_pressed("weapon_next"):
		set_weapon((weapon + 1) % WEAPONS.size())
	elif event.is_action_pressed("weapon_prev"):
		set_weapon((weapon - 1 + WEAPONS.size()) % WEAPONS.size())
	elif event is InputEventMouseMotion and mouse_captured:
		rotate_y(-event.relative.x * MOUSE_SENSITIVITY)
		pivot.rotate_x(-event.relative.y * MOUSE_SENSITIVITY)
		pivot.rotation.x = clampf(pivot.rotation.x, deg_to_rad(-89.0), deg_to_rad(89.0))

func set_weapon(index: int) -> void:
	if dead or index == weapon or index < 0 or index >= WEAPONS.size():
		return
	weapon = index
	gun_model.visible = WEAPONS[weapon] == "gun"
	melee_model.visible = WEAPONS[weapon] == "melee"
	var hud := get_node_or_null("/root/Main/HUD")
	if hud and hud.has_method("set_weapon"):
		hud.set_weapon(WEAPON_NAMES[weapon])
	weapon_changed.emit(WEAPONS[weapon])

func attack() -> void:
	if dead or _attack_cd > 0.0:
		return
	match WEAPONS[weapon]:
		"gun":
			shoot()
			_attack_cd = GUN_COOLDOWN
		"melee":
			melee()
			_attack_cd = MELEE_COOLDOWN

## Hits every living enemy inside a cone in front of the camera. Returns the hit count.
func melee() -> int:
	var origin := camera.global_position
	var forward := -camera.global_transform.basis.z
	var min_dot := cos(deg_to_rad(MELEE_ARC_DEG))
	var hits := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if not (e is Node3D) or e.get("dead") == true:
			continue
		var to_enemy: Vector3 = e.global_position - origin
		if to_enemy.length() > MELEE_RANGE:
			continue
		if to_enemy.normalized().dot(forward) < min_dot:
			continue
		e.take_damage(MELEE_DAMAGE)
		hits += 1
	_swing_animation()
	return hits

func _swing_animation() -> void:
	var tween := create_tween()
	melee_model.rotation.x = deg_to_rad(-70.0)
	tween.tween_property(melee_model, "rotation:x", 0.0, 0.25)

func shoot() -> void:
	var bullet := bullet_scene.instantiate()
	get_parent().add_child(bullet)
	bullet.launch(muzzle.global_position, -camera.global_transform.basis.z)

func _physics_process(delta: float) -> void:
	_attack_cd = maxf(0.0, _attack_cd - delta)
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
	died.emit()
	set_mouse_captured(false)
	set_process_unhandled_input(false)
	set_physics_process(false)
