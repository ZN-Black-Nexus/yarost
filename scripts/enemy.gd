extends CharacterBody3D
## Generic chase + melee enemy. Theme-agnostic: reskin by swapping the model.

signal died

## Generic id the theme pack uses to pick a model (mods/<theme>/enemies/<type_id>.tscn).
@export var type_id := "basic"
@export var max_health := 30
@export var speed := 5.5
@export var damage := 10
@export var attack_range := 1.5
@export var attack_cooldown := 1.0
## 1.0 = full knockback, 0.0 = immovable.
@export var knockback_resist := 1.0

const GRAVITY := 20.0
const KNOCKBACK_DECAY := 40.0

var health := 0
var dead := false
var _cooldown := 0.0
var _player: Node3D
var _knock := Vector3.ZERO
var last_source := ""
var _anim_lock := 0.0

func _ready() -> void:
	add_to_group("enemies")
	# Difficulty scales every enemy's stats.
	max_health = maxi(1, roundi(max_health * float(Difficulty.value("enemy_health_mult"))))
	speed *= float(Difficulty.value("enemy_speed_mult"))
	damage = roundi(damage * float(Difficulty.value("enemy_damage_mult")))
	attack_cooldown *= float(Difficulty.value("enemy_attack_cooldown_mult"))
	health = max_health
	_apply_theme_model()

## Swaps the placeholder mesh for the active theme's model, if the theme has one.
func _apply_theme_model() -> void:
	var model := ThemeLoader.enemy_model(type_id)
	if model == null:
		return
	model.name = "Model"
	var placeholder := get_node_or_null("MeshInstance3D")
	if placeholder:
		placeholder.queue_free()
	add_child(model)
	# Body origin is the capsule centre; models are authored with their origin at the feet.
	var shape := ($CollisionShape3D as CollisionShape3D).shape
	var half_height := 0.9
	if shape is CapsuleShape3D:
		half_height = shape.height / 2.0
	model.position = Vector3(0, -half_height, 0)

func _anim_player() -> AnimationPlayer:
	return find_child("AnimationPlayer", true, false) as AnimationPlayer

## Plays by name if the model has an AnimationPlayer with that animation; otherwise no-op.
func play_anim(anim_name: String) -> void:
	ThemeLoader.play(_anim_player(), anim_name)

## One-shot (attack, hurt): locomotion animations will not interrupt it while it plays.
func _oneshot(anim_name: String) -> void:
	var ap := _anim_player()
	if ThemeLoader.play(ap, anim_name):
		_anim_lock = ThemeLoader.anim_length(ap, anim_name)

## Locomotion animation, unless a one-shot is still playing.
func _loco(anim_name: String) -> void:
	if _anim_lock <= 0.0:
		play_anim(anim_name)

## source: "gun", "melee", ... (lets the player reward kills); knockback: impulse velocity.
func take_damage(amount: int, source: String = "", knockback: Vector3 = Vector3.ZERO) -> void:
	if dead:
		return
	last_source = source
	_knock += knockback * knockback_resist
	health -= amount
	if health <= 0:
		die()
	else:
		_oneshot("hurt")

func die() -> void:
	if dead:
		return
	dead = true
	died.emit()
	get_tree().call_group("player", "on_enemy_killed", last_source)
	($CollisionShape3D as CollisionShape3D).set_deferred("disabled", true)
	var ap := _anim_player()
	if ThemeLoader.has_anim(ap, "death"):
		ThemeLoader.play(ap, "death")
		await get_tree().create_timer(ThemeLoader.anim_length(ap, "death")).timeout
	if is_inside_tree():
		queue_free()

func _physics_process(delta: float) -> void:
	if dead:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = 0.0
	_cooldown = maxf(0.0, _cooldown - delta)
	_anim_lock = maxf(0.0, _anim_lock - delta)
	if _player == null:
		velocity.x = 0.0
		velocity.z = 0.0
		_loco("idle")
		move_and_slide()
		return
	var to_player := _player.global_position - global_position
	to_player.y = 0.0
	if to_player.length() > 0.01:
		rotation.y = atan2(-to_player.x, -to_player.z)  # face the player (-Z is forward)
	if to_player.length() > attack_range:
		var dir := to_player.normalized()
		velocity.x = dir.x * speed
		velocity.z = dir.z * speed
		_loco("walk")
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		_loco("idle")
		if _cooldown <= 0.0 and _player.has_method("take_damage"):
			_player.take_damage(damage)
			_cooldown = attack_cooldown
			_oneshot("attack")
	velocity.x += _knock.x
	velocity.z += _knock.z
	_knock = _knock.move_toward(Vector3.ZERO, KNOCKBACK_DECAY * delta)
	move_and_slide()
