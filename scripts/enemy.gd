extends CharacterBody3D
## Generic chase + melee enemy. Theme-agnostic: reskin by swapping the model.

signal died

@export var max_health := 30
@export var speed := 4.0
@export var damage := 10
@export var attack_range := 1.5
@export var attack_cooldown := 1.0

const GRAVITY := 20.0

var health := 0
var dead := false
var _cooldown := 0.0
var _player: Node3D

func _ready() -> void:
	add_to_group("enemies")
	health = max_health

func play_anim(anim_name: String) -> void:
	# Plays by name if the model has an AnimationPlayer with that animation; otherwise no-op.
	var ap := find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap and ap.has_animation(anim_name):
		ap.play(anim_name)

func take_damage(amount: int) -> void:
	if dead:
		return
	health -= amount
	if health <= 0:
		die()
	else:
		play_anim("hurt")

func die() -> void:
	if dead:
		return
	dead = true
	play_anim("death")
	died.emit()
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
	if _player == null:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return
	var to_player := _player.global_position - global_position
	to_player.y = 0.0
	if to_player.length() > attack_range:
		var dir := to_player.normalized()
		velocity.x = dir.x * speed
		velocity.z = dir.z * speed
		play_anim("walk")
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		if _cooldown <= 0.0 and _player.has_method("take_damage"):
			_player.take_damage(damage)
			_cooldown = attack_cooldown
			play_anim("attack")
	move_and_slide()
