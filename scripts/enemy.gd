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
## Chance (0..1) that a given enemy is one of the few that can be dazed and glory-killed. Rolled
## once when it spawns; the rest just keep fighting until they die. Themes can override it with
## `[gameplay.enemies/<type>] glory_chance=` in theme.cfg.
@export var glory_chance := 0.4
## Seconds an enemy stays staggered (dazed, glory-killable) once its health gets low.
@export var stagger_time := 5.0

const GRAVITY := 20.0
const KNOCKBACK_DECAY := 40.0
const STAGGER_SPEED_MULT := 0.2

var health := 0
var dead := false
var _cooldown := 0.0
var _player: Node3D
var _knock := Vector3.ZERO
var last_source := ""
var _anim_lock := 0.0
var staggered := false
var glory_killed := false
var glory_able := false  # decided at spawn from glory_chance
var held := false  # in the middle of being executed
var _stagger_used := false
var _stagger_left := 0.0
var _stagger_threshold := 0.3
var _marker: Node3D

var def := {}  # a mod enemy definition, or {} for a built-in type

## Takes on a definition's numbers. Call before adding to the tree.
func apply_def(d: Dictionary) -> void:
	def = d
	if d.is_empty():
		return
	for key in ["health", "speed", "damage", "attack_range", "attack_cooldown", "knockback_resist", "glory_chance"]:
		if d[key] != null:
			var property: String = "max_health" if key == "health" else key
			set(property, int(d[key]) if key in ["health", "damage"] else float(d[key]))

## Grows or shrinks the hitbox and look together.
func _apply_scale() -> void:
	var factor: float = def.get("scale", 1.0)
	if is_equal_approx(factor, 1.0):
		if get_node_or_null("Model") == null and def.get("color") != null:
			ContentDefs.tint(self, def["color"])
		return
	var shape_node := $CollisionShape3D as CollisionShape3D
	var shape := shape_node.shape.duplicate() as CapsuleShape3D
	shape.radius *= factor
	shape.height *= factor
	shape_node.shape = shape
	attack_range *= maxf(1.0, factor)
	var visual := _visual()
	if visual:
		visual.scale *= factor
		if visual.name == "Model":
			visual.position.y = -shape.height / 2.0
		else:
			ContentDefs.tint(self, def.get("color"))

func _ready() -> void:
	add_to_group("enemies")
	# Difficulty scales every enemy's stats.
	max_health = maxi(1, roundi(max_health * float(Difficulty.value("enemy_health_mult"))))
	speed *= float(Difficulty.value("enemy_speed_mult"))
	damage = roundi(damage * float(Difficulty.value("enemy_damage_mult")))
	attack_cooldown *= float(Difficulty.value("enemy_attack_cooldown_mult"))
	_stagger_threshold = float(Difficulty.value("stagger_threshold"))
	health = max_health
	_apply_theme_model()
	_apply_scale()
	var gameplay := ThemeLoader.gameplay("enemies/" + type_id)
	glory_able = randf() < float(gameplay.get("glory_chance", glory_chance))

## Swaps the placeholder mesh for the active theme's model, if the theme has one.
func _apply_theme_model() -> void:
	var model: Node3D = ContentDefs.make_model(def) if not def.is_empty() else null
	if model == null:
		model = ThemeLoader.enemy_model(type_id)
	if model != null and not def.is_empty():
		ContentDefs.tint(model, def["color"])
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
	_hit_feedback(knockback)
	if health <= 0:
		die()
	elif glory_able and not _stagger_used and health <= max_health * _stagger_threshold:
		_enter_stagger()
	else:
		_oneshot("hurt")

## White flash, scale pop and a spray of blood-red sparks on every hit.
func _hit_feedback(knockback: Vector3) -> void:
	Sfx.play(self, "hit", -5.0)
	Juice.flash(self)
	Juice.punch_scale(_visual(), 1.14)
	var pos := global_position + Vector3(0, 0.8, 0)
	Juice.burst(self, pos, Color(0.85, 0.08, 0.05), 12, 5.0, 0.03, 0.4, "HitBurst")

## The node that holds the look: the theme model, or the placeholder mesh.
func _visual() -> Node3D:
	var model := get_node_or_null("Model") as Node3D
	return model if model != null else get_node_or_null("MeshInstance3D") as Node3D

## Low-health daze: the enemy stops attacking, slows down and glows, and can be glory-killed.
func _enter_stagger() -> void:
	staggered = true
	_stagger_used = true
	_stagger_left = stagger_time
	Sfx.play(self, "stagger", -2.0, 0.02)
	add_to_group("staggered")
	_marker = MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.18
	mesh.height = 0.36
	_marker.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.55, 0.1)
	_marker.material_override = mat
	_marker.name = "StaggerMarker"
	var shape := ($CollisionShape3D as CollisionShape3D).shape
	var half_height: float = 0.9
	if shape is CapsuleShape3D:
		half_height = shape.height / 2.0
	_marker.position = Vector3(0, half_height + 0.35, 0)
	add_child(_marker)
	_oneshot("hurt")

func _exit_stagger() -> void:
	staggered = false
	remove_from_group("staggered")
	if _marker:
		_marker.queue_free()
		_marker = null

## Freezes a staggered enemy while the player's execution plays out.
func hold_for_execution() -> void:
	held = true
	_knock = Vector3.ZERO
	velocity = Vector3.ZERO
	if _marker:
		_marker.visible = false
	play_anim("stagger")

func half_height() -> float:
	var shape := ($CollisionShape3D as CollisionShape3D).shape
	return shape.height / 2.0 if shape is CapsuleShape3D else 0.9

## Roughly where a throat would be.
func neck_position() -> Vector3:
	return global_position + Vector3(0, half_height() * 0.6, 0)

## Executes a staggered enemy. Returns false if it is not staggered.
## style: the weapon used; "gun" takes the head off.
## `how` is a glory-kill variant (see GloryKills), or just the weapon name ("gun" takes the head
## off, anything else is a gut kill). `aim` is where the player was looking, for picking a side.
func glory_kill(how: Variant = "", aim: Vector3 = Vector3.INF) -> bool:
	if dead or not (staggered or held):
		return false
	last_source = "glory"
	glory_killed = true
	_spawn_burst()
	var gore := "head" if str(how) == "gun" else "gut"
	if how is Dictionary:
		gore = str(how.get("gore", "gut"))
	apply_gore(gore, aim)
	Juice.splat(self, global_position - Vector3(0, half_height() - 0.02, 0) + _away() * 0.5)
	health = 0
	die()
	return true

func _away() -> Vector3:
	if _player != null and is_instance_valid(_player):
		var d := global_position - _player.global_position
		d.y = 0.0
		if d.length() > 0.01:
			return d.normalized()
	return Vector3.FORWARD

## Where a body part is, for aiming at and for effects.
func zone_point(zone: String) -> Vector3:
	match zone:
		"head":
			return neck_position() + Vector3(0, 0.15, 0)
		"legs":
			return global_position - Vector3(0, half_height() * 0.55, 0)
	return global_position + Vector3(0, half_height() * 0.2, 0)

## The gruesome part of an execution. Themes can name bones in [execution]: head_bone, arm_l_bone,
## arm_r_bone, leg_l_bone, leg_r_bone, torso_bone. A body without them still gets the gibs.
func apply_gore(effect: String, aim: Vector3 = Vector3.INF) -> void:
	var away := _away()
	var at := zone_point("torso")
	var amount := 16
	match effect:
		"head", "cleave":
			var p := _remove_bone("head_bone", "Head")
			at = p if p != Vector3.INF else zone_point("head")
			amount = 30 if effect == "cleave" else 18
		"arm":
			var p := _remove_nearest(["arm_l_bone", "arm_r_bone"], ["upperarm_l", "upperarm_r"], aim)
			at = p if p != Vector3.INF else zone_point("torso")
			amount = 18
		"leg":
			var p := _remove_nearest(["leg_l_bone", "leg_r_bone"], ["thigh_l", "thigh_r"], aim)
			at = p if p != Vector3.INF else zone_point("legs")
			amount = 18
		"legs":
			_remove_bone("leg_l_bone", "thigh_l")
			_remove_bone("leg_r_bone", "thigh_r")
			at = zone_point("legs")
			amount = 26
		"halve":
			var p := _remove_bone("torso_bone", "spine_02")
			at = p if p != Vector3.INF else zone_point("torso")
			amount = 36
		"crush":
			var v := _visual()
			if v != null:
				var tween := v.create_tween()
				tween.tween_property(v, "scale", Vector3(v.scale.x * 1.5, v.scale.y * 0.12, v.scale.z * 1.5), 0.12)
			at = global_position + Vector3(0, 0.2, 0)
			amount = 34
		"gut":
			amount = 24
	Juice.gibs(self, at, away, amount)

## Shrinks a bone (and so everything attached to it) to nothing. Returns where it was, or INF.
func _remove_bone(config_key: String, default_name: String) -> Vector3:
	var found := _find_bone(config_key, default_name)
	if found.is_empty():
		return Vector3.INF
	var hider := preload("res://scripts/bone_hider.gd").new()
	hider.name = "Gone_" + config_key
	hider.bone = found["bone"]
	(found["skeleton"] as Skeleton3D).add_child(hider)
	return found["position"]

func _find_bone(config_key: String, default_name: String) -> Dictionary:
	var model := get_node_or_null("Model")
	if model == null:
		return {}
	var cfg := ThemeLoader.config()
	for sk in model.find_children("*", "Skeleton3D", true, false):
		var bone: int = sk.find_bone(str(cfg.get_value("execution", config_key, default_name)))
		if bone >= 0:
			return {"skeleton": sk, "bone": bone, "position": sk.global_transform * sk.get_bone_global_pose(bone).origin}
	return {}

## Of a left/right pair, removes the one closest to `aim`.
func _remove_nearest(keys: Array, defaults: Array, aim: Vector3) -> Vector3:
	var best := 0
	var best_dist := INF
	if aim != Vector3.INF:
		for i in keys.size():
			var f := _find_bone(keys[i], defaults[i])
			if not f.is_empty() and (f["position"] as Vector3).distance_to(aim) < best_dist:
				best_dist = (f["position"] as Vector3).distance_to(aim)
				best = i
	return _remove_bone(keys[best], defaults[best])

func _spawn_burst() -> void:
	Juice.burst(self, global_position + Vector3(0, 0.8, 0), Color(1.0, 0.45, 0.1), 48, 9.0, 0.05, 0.7, "GloryBurst")

## Detaches the visuals into a corpse that is flung away from the player and spins, then vanishes,
## while the enemy itself is removed immediately (game logic never waits for the show).
func _launch_corpse() -> void:
	var fx := Juice.effects_parent(self)
	var corpse := Node3D.new()
	corpse.name = "Corpse"
	fx.add_child(corpse)
	corpse.global_transform = global_transform
	var moved := 0
	for c in get_children():
		if c is CollisionShape3D or c.is_queued_for_deletion():
			continue
		c.reparent(corpse, true)
		moved += 1
	if moved == 0:
		corpse.queue_free()
		return
	var away := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
	if _player != null and is_instance_valid(_player):
		away = global_position - _player.global_position
		away.y = 0.0
	away = away.normalized() if away.length() > 0.01 else Vector3.FORWARD
	# Executions drop the body close by, where it can be enjoyed; ordinary kills send it flying.
	var power := 3.5 if glory_killed else 7.0
	var vel := away * power + Vector3(0, power * 0.7, 0)
	var spin := Vector3(randf_range(-9, 9), randf_range(-6, 6), randf_range(-9, 9))
	var start := corpse.global_position
	var life := 0.9 if glory_killed else 0.75
	var tween := corpse.create_tween()
	tween.tween_method(func(t: float):
		corpse.global_position = start + vel * t + Vector3(0, -14.0 * t * t, 0)
		corpse.rotation += spin * 0.016, 0.0, life, life)  # no reference to self: we are freed next frame
	tween.tween_callback(corpse.queue_free)

func die() -> void:
	if dead:
		return
	dead = true
	_exit_stagger()
	died.emit()
	Sfx.play(self, "glory" if glory_killed else "kill", 0.0 if glory_killed else -2.0)
	Juice.burst(self, global_position + Vector3(0, 0.8, 0), Color(0.7, 0.05, 0.03), 30, 8.0, 0.04, 0.6, "DeathBurst")
	get_tree().call_group("player", "on_enemy_killed", last_source)
	($CollisionShape3D as CollisionShape3D).set_deferred("disabled", true)
	var ap := _anim_player()
	var death_anim := "glory" if glory_killed and ThemeLoader.has_anim(ap, "glory") else "death"
	if ThemeLoader.has_anim(ap, death_anim):
		ThemeLoader.play(ap, death_anim)
		if ThemeLoader.read_info()["fling_corpses"]:
			_launch_corpse()  # the model keeps playing its death animation in mid-air
		else:
			await get_tree().create_timer(ThemeLoader.anim_length(ap, death_anim)).timeout
	elif is_inside_tree():
		_launch_corpse()
	if is_inside_tree():
		queue_free()

func _physics_process(delta: float) -> void:
	if dead or held:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = maxf(velocity.y, 0.0)
	_cooldown = maxf(0.0, _cooldown - delta)
	_anim_lock = maxf(0.0, _anim_lock - delta)
	if staggered:
		_stagger_left -= delta
		if _stagger_left <= 0.0:
			_exit_stagger()
	var spd := speed * (STAGGER_SPEED_MULT if staggered else 1.0)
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
		velocity.x = dir.x * spd
		velocity.z = dir.z * spd
		_loco("stagger" if staggered and ThemeLoader.has_anim(_anim_player(), "stagger") else ("idle" if staggered else "walk"))
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		_loco("idle")
		if _cooldown <= 0.0 and not staggered and _player.has_method("take_damage"):
			_player.take_damage(damage)
			_cooldown = attack_cooldown
			_oneshot("attack")
	velocity.x += _knock.x
	velocity.z += _knock.z
	_knock = _knock.move_toward(Vector3.ZERO, KNOCKBACK_DECAY * delta)
	move_and_slide()
	if is_on_wall() and is_on_floor() and not staggered:
		velocity.y = 8.0  # no pathfinding: hop the obstacle instead
