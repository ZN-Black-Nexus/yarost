extends CharacterBody3D

signal health_changed(value: int)
signal died
signal weapon_changed(weapon_name: String)

const JUMP_VELOCITY := 11.0
const GRAVITY := 28.0
const DASH_SPEED := 38.0
const DASH_TIME := 0.15
const GROUND_ACCEL_MULT := 10.0  # x speed per second: snappy, reaches top speed in ~0.1s
const AIR_ACCEL_MULT := 4.0
const AIR_DRAG := 6.0            # slow bleed-off when carrying more speed than running (slide-jumps)
const SLIDE_TIME := 0.8
const SLIDE_BOOST := 1.6
const GLORY_RANGE := 5.5
const GLORY_ARC_DEG := 75.0
const GLORY_INVULN := 0.85
const GLORY_IMPACT_TIME := 0.24  # lunge and wind-up before the killing blow
const GLORY_LUNGE_TIME := 0.12
const GLORY_STOP_DIST := 1.05
const HITSTOP_SCALE := 0.1
const HITSTOP_TIME := 0.16
const TRAUMA_DECAY := 1.6
const SHAKE_OFFSET := 0.12
const SHAKE_ROLL := 0.05
const FOV_RECOVER := 60.0
const DASH_FOV_KICK := 12.0
const SLIDE_FOV_KICK := 6.0
const STAND_HEIGHT := 0.7
const SLIDE_HEIGHT := 0.15
const AIM_RANGE := 120.0

# Weapon slots, in switch order. What sits in each slot comes from WeaponDefs (the loadout).
const WEAPONS: Array[String] = ["gun", "melee"]
const THIRD_PERSON_OFFSET := Vector3(0.6, 0.4, 3.2)  # camera offset from the pivot
const MIN_CAMERA_HEIGHT := 0.3

var max_health := 100
var health := 100
var speed := 7.0
var regen_per_sec := 0.0
var heal_on_kill := 0
var melee_heal_bonus := 0
var dash_cooldown := 1.0
var attack_speed := 1.0
var _regen_acc := 0.0
var _body_ap: AnimationPlayer
var _weapon_aps := {}
var _body_lock := 0.0
var max_dash_charges := 3
var invincible := false
var infinite_dashes := false
var dash_charges := 3
var _dash_recharge := 0.0
var _dash_left := 0.0
var _slide_left := 0.0
var _slide_dir := Vector3.ZERO
var _slide_speed := 0.0
var glory_heal := 25
var _glory_left := 0.0
var _glory_prompt := false
var _glory_label := ""
var _glory_heal_mult := 1.0
var _glory_crouch := 0.0
var _glory_pick := {}  # {key, variant, name}: the variant the prompt promised
var trauma := 0.0
var _fov_kick := 0.0
var viewmodel: Node3D
var _gun_base_pos := Vector3.ZERO
var _gun_base_rot := Vector3.ZERO
var _dash_dir := Vector3.ZERO
var dead := false
var mouse_captured := false
var weapon := 0
var first_person := true
var _attack_cd := 0.0
var alt_cd: Array[float] = [0.0, 0.0]
var gun_def: Dictionary
var melee_def: Dictionary
var character: Dictionary
var size := 1.0  # character height multiplier
var stand_height := STAND_HEIGHT
var slide_height := SLIDE_HEIGHT
var jump_velocity := JUMP_VELOCITY
var gravity := GRAVITY
var dash_speed := DASH_SPEED
var damage_mult := 1.0
var _air_jumps_left := 0
var _hand_weapons := {}  # weapon id -> node held by the body's hand in third person
const HAND_BONE := "hand_r"
const HAND_GRIP_ROTATION := Vector3(90, 0, 0)
const HAND_GRIP_OFFSET := Vector3(0, 0.05, 0)
var _pounding := false
var bullet_scene: PackedScene = preload("res://scenes/bullet.tscn")

@onready var pivot: Node3D = $CameraPivot
@onready var muzzle: Marker3D = $CameraPivot/MuzzlePoint
@onready var camera: Camera3D = $CameraPivot/Camera3D
@onready var gun_model: MeshInstance3D = $CameraPivot/GunModel
@onready var melee_model: MeshInstance3D = $CameraPivot/MeleeModel
@onready var body_model: MeshInstance3D = $BodyModel

func _ready() -> void:
	add_to_group("player")
	max_health = int(Difficulty.value("player_max_health"))
	health = max_health
	speed = float(Difficulty.value("player_speed"))
	regen_per_sec = float(Difficulty.value("player_regen_per_sec"))
	heal_on_kill = int(Difficulty.value("heal_on_kill"))
	melee_heal_bonus = int(Difficulty.value("melee_heal_bonus"))
	dash_cooldown = float(Difficulty.value("dash_cooldown"))
	max_dash_charges = int(Difficulty.value("dash_charges"))
	glory_heal = int(Difficulty.value("glory_heal"))
	character = ContentDefs.selected_character()
	_apply_character()
	dash_charges = max_dash_charges
	invincible = bool(Difficulty.value("invincible"))
	infinite_dashes = bool(Difficulty.value("infinite_dashes"))
	attack_speed = float(Difficulty.value("attack_speed_mult"))
	camera.fov = GameSettings.fov
	_gun_base_pos = gun_model.position
	_gun_base_rot = gun_model.rotation
	gun_def = WeaponDefs.selected("gun")
	melee_def = WeaponDefs.selected("melee")
	_apply_theme_models()
	viewmodel = preload("res://scripts/viewmodel.gd").new()
	pivot.add_child(viewmodel)
	viewmodel.setup(gun_model, melee_model, muzzle, melee_def, character)
	_apply_view()
	set_mouse_captured(true)
	# HUD is a sibling that readies after us; wait one frame before first update.
	await get_tree().process_frame
	_update_hud()

## Body size, movement numbers and abilities from the chosen character definition.
func _apply_character() -> void:
	size = float(character["height"])
	var width: float = character["width"]
	if size != 1.0 or width != 1.0:
		var shape_node := $CollisionShape3D as CollisionShape3D
		var shape := shape_node.shape.duplicate() as CapsuleShape3D
		shape.radius = minf(0.4 * width, 0.85 * size)
		shape.height = 1.8 * size
		shape_node.shape = shape
		position.y = 0.9 * size + 0.02
	stand_height = STAND_HEIGHT * size
	slide_height = SLIDE_HEIGHT * size
	pivot.position.y = stand_height
	speed *= float(character["speed"])
	jump_velocity = JUMP_VELOCITY * float(character["jump"])
	gravity = GRAVITY * float(character["gravity"])
	var world := get_parent()
	if world:
		var arena := ContentDefs.selected_arena()
		if not arena.is_empty():
			gravity *= float(arena["gravity"])
	dash_speed = DASH_SPEED * float(character["dash_power"])
	if int(character["dash_charges"]) >= 0:
		max_dash_charges = int(character["dash_charges"])
	max_health = maxi(1, roundi(max_health * float(character["health"])))
	health = max_health
	regen_per_sec += float(character["regen"])
	melee_heal_bonus += int(character["lifesteal"])
	damage_mult = float(character["damage"])

## Damage after the character's multiplier.
func scaled_damage(base: Variant) -> int:
	return maxi(1, roundi(float(base) * damage_mult))

## Where on an enemy a swing is judged from. For normal-sized players that is its centre; taller
## or shorter ones reach the nearest point up or down its body, and tall ones reach further.
func _offset_to(e: Node3D, origin: Vector3) -> Vector3:
	var at := e.global_position
	if size != 1.0 and e.has_method("half_height"):
		var hh: float = e.half_height()
		at.y = clampf(origin.y, at.y - hh, at.y + hh)
		var out := at - origin
		out.y *= 0.35  # height difference should not eat the whole reach
		return out
	return at - origin

func _reach(base: Variant) -> float:
	return float(base) * maxf(1.0, size)

## Swaps the placeholder body / weapon meshes for the active theme's models, if provided.
## Slots: player/body, weapons/<weapon id>. Animations are optional and played by name.
func _apply_theme_models() -> void:
	var body := ContentDefs.make_model(character)
	if body == null:
		body = ThemeLoader.model("player/body")
	if body:
		ContentDefs.tint(body, character["color"])
		body_model.mesh = null
		var facing := body_model.get_node_or_null("Facing")
		if facing:
			body_model.remove_child(facing)
			facing.queue_free()
		body.name = "Model"
		body.position = Vector3(0, -0.9 * size, 0)  # models are authored with their origin at the feet
		body.scale *= Vector3(float(character["width"]), size, float(character["width"]))
		body_model.add_child(body)
		_body_ap = body.find_child("AnimationPlayer", true, false) as AnimationPlayer
		_attach_hand_weapons(body)
	for id in WEAPONS:
		var holder: MeshInstance3D = gun_model if id == "gun" else melee_model
		var own := WeaponDefs.make_model(gun_def if id == "gun" else melee_def)
		var wm := own if own != null else ThemeLoader.model("weapons/" + id)
		if wm == null:
			continue
		holder.mesh = null
		wm.name = "Weapon" if own != null else "Model"
		holder.add_child(wm)
		var ap := wm.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if ap:
			_weapon_aps[id] = ap
			ap.animation_finished.connect(func(n: StringName):
				if str(n) != ThemeLoader.resolve(ap, "idle"):
					_play_if(ap, "idle"))
			_play_if(ap, "idle")

## In third person the weapons are carried by the body's right hand (a copy of each model, since
## the first-person ones belong to the camera). Bodies without that bone simply show no weapon.
func _attach_hand_weapons(body: Node) -> void:
	var skeleton := body.find_child("*", true, false) as Skeleton3D
	for s in body.find_children("*", "Skeleton3D", true, false):
		skeleton = s
	if skeleton == null or skeleton.find_bone(HAND_BONE) < 0:
		return
	var attach := BoneAttachment3D.new()
	attach.name = "HandAttachment"
	attach.bone_name = HAND_BONE
	skeleton.add_child(attach)
	for id in WEAPONS:
		var def: Dictionary = gun_def if id == "gun" else melee_def
		var holder: MeshInstance3D = gun_model if id == "gun" else melee_model
		var copy := WeaponDefs.make_model(def)
		if copy == null:
			copy = ThemeLoader.model("weapons/" + id)
		if copy == null and holder.mesh != null:
			copy = MeshInstance3D.new()
			(copy as MeshInstance3D).mesh = holder.mesh
			(copy as MeshInstance3D).material_override = holder.material_override
		if copy == null:
			continue
		for ap in copy.find_children("*", "AnimationPlayer", true, false):
			ap.queue_free()
		var grip := Node3D.new()
		grip.name = "Grip_" + id
		grip.rotation_degrees = HAND_GRIP_ROTATION
		grip.position = HAND_GRIP_OFFSET
		grip.add_child(copy)
		attach.add_child(grip)
		grip.visible = false  # shown by _apply_view in third person
		_hand_weapons[id] = grip

## The definition of the weapon currently in hand.
func weapon_def() -> Dictionary:
	return gun_def if WEAPONS[weapon] == "gun" else melee_def

static func _play_if(ap: AnimationPlayer, anim: String) -> bool:
	return ThemeLoader.play(ap, anim)

## Plays a one-shot on the body and keeps locomotion animations from overriding it.
func _body_oneshot(anim: String) -> void:
	if _play_if(_body_ap, anim):
		_body_lock = ThemeLoader.anim_length(_body_ap, anim)

func _weapon_anim(id: String, anim: String) -> bool:
	return _play_if(_weapon_aps.get(id), anim)

func _update_body_locomotion(delta: float) -> void:
	_body_lock = maxf(0.0, _body_lock - delta)
	if _body_ap == null or _body_lock > 0.0 or dead:
		return
	var state := "idle"
	if not is_on_floor():
		state = "jump"
	elif Vector2(velocity.x, velocity.z).length() > 0.5:
		state = "walk"
	if not ThemeLoader.is_playing(_body_ap, state):
		_play_if(_body_ap, state)

func set_mouse_captured(captured: bool) -> void:
	mouse_captured = captured
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE

func _update_hud() -> void:
	var hud := get_node_or_null("/root/Main/HUD")
	if hud and hud.has_method("set_health"):
		hud.set_health(health, invincible, max_health)
		hud.set_weapon(weapon_def()["name"])
		if hud.has_method("set_dash"):
			hud.set_dash(dash_charges, max_dash_charges, infinite_dashes)
	health_changed.emit(health)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("shoot"):
		if not mouse_captured:
			set_mouse_captured(true)
		else:
			attack()
	elif event.is_action_pressed("alt_attack") and mouse_captured:
		alt_attack()
	elif event.is_action_pressed("slide"):
		if not try_ground_pound():
			try_slide()
	elif event.is_action_pressed("glory_kill"):
		try_glory_kill()
	elif event.is_action_pressed("toggle_view"):
		set_first_person(not first_person)
	elif event.is_action_pressed("weapon_1"):
		set_weapon(0)
	elif event.is_action_pressed("weapon_2"):
		set_weapon(1)
	elif event.is_action_pressed("weapon_next"):
		set_weapon((weapon + 1) % WEAPONS.size())
	elif event.is_action_pressed("weapon_prev"):
		set_weapon((weapon - 1 + WEAPONS.size()) % WEAPONS.size())
	elif event is InputEventMouseMotion and mouse_captured:
		rotate_y(-event.relative.x * GameSettings.mouse_sensitivity)
		pivot.rotate_x(-event.relative.y * GameSettings.mouse_sensitivity)
		pivot.rotation.x = clampf(pivot.rotation.x, deg_to_rad(-89.0), deg_to_rad(89.0))
		viewmodel.add_look(event.relative)

func set_weapon(index: int) -> void:
	if dead or _glory_left > 0.0 or index == weapon or index < 0 or index >= WEAPONS.size():
		return
	weapon = index
	_apply_view()
	_weapon_anim(WEAPONS[weapon], "equip")
	var hud := get_node_or_null("/root/Main/HUD")
	if hud and hud.has_method("set_weapon"):
		hud.set_weapon(weapon_def()["name"])
	weapon_changed.emit(WEAPONS[weapon])

func set_first_person(value: bool) -> void:
	first_person = value
	_apply_view()

## Viewmodels only in first person, body only in third person.
func _apply_view() -> void:
	gun_model.visible = first_person and WEAPONS[weapon] == "gun"
	melee_model.visible = first_person and WEAPONS[weapon] == "melee"
	body_model.visible = not first_person
	for id in _hand_weapons:
		_hand_weapons[id].visible = not first_person and WEAPONS[weapon] == id
	viewmodel.visible = first_person
	_update_camera()

## Third-person camera sits behind the pivot but never sinks below the ground.
func _update_camera() -> void:
	if first_person:
		camera.position = Vector3.ZERO
		return
	var offset := THIRD_PERSON_OFFSET * maxf(1.0, size)
	var pitch := pivot.rotation.x
	var sin_p := sin(pitch)
	if sin_p > 0.001:
		var max_d := (pivot.global_position.y + offset.y * cos(pitch) - MIN_CAMERA_HEIGHT) / sin_p
		offset.z = clampf(max_d, 0.3, offset.z)
	camera.position = offset

func _process(delta: float) -> void:
	if not first_person:
		_update_camera()
	_update_shake(delta)
	viewmodel.animate(delta, global_transform.basis.inverse() * velocity, is_on_floor(), WEAPONS[weapon])

## Screen shake ("trauma" model: shake grows with the square of trauma and decays quickly) and
## field-of-view kicks. Uses camera offsets, so it never fights aiming or the third-person rig.
func _update_shake(delta: float) -> void:
	trauma = maxf(0.0, trauma - TRAUMA_DECAY * delta)
	var s := trauma * trauma
	camera.h_offset = randf_range(-1.0, 1.0) * SHAKE_OFFSET * s
	camera.v_offset = randf_range(-1.0, 1.0) * SHAKE_OFFSET * s
	camera.rotation.z = randf_range(-1.0, 1.0) * SHAKE_ROLL * s
	var floor_kick := SLIDE_FOV_KICK if _slide_left > 0.0 else 0.0
	_fov_kick = move_toward(_fov_kick, floor_kick, FOV_RECOVER * delta)
	camera.fov = GameSettings.fov + _fov_kick

func add_trauma(amount: float) -> void:
	trauma = minf(1.0, trauma + amount)

func attack() -> void:
	if dead or _attack_cd > 0.0 or _glory_left > 0.0:
		return
	match WEAPONS[weapon]:
		"gun":
			shoot()
			_attack_cd = float(gun_def["cooldown"]) / attack_speed
		"melee":
			melee()
			_attack_cd = float(melee_def["cooldown"]) / attack_speed

## The current weapon's special move. False if it is still cooling down (or it has none).
func alt_attack() -> bool:
	var d := weapon_def()
	if dead or _glory_left > 0.0 or alt_cd[weapon] > 0.0 or d["special"] == "none":
		return false
	alt_cd[weapon] = float(d["special_cooldown"]) / attack_speed
	if d["special"] == "blast":
		blast()
	else:
		whirlwind()
	return true

## Every barrel at once: a cone of rounds that throws you backwards.
func blast() -> void:
	var from := muzzle.global_position
	var aim := (aim_point() - from).normalized()
	var side := aim.cross(Vector3.UP).normalized()
	var up := side.cross(aim)
	var pellets := int(gun_def["special_pellets"])
	var spread := deg_to_rad(float(gun_def["special_spread"]))
	for i in pellets:
		var offset := Vector2.ZERO if i == 0 else Vector2.from_angle(TAU * i / maxf(1.0, pellets - 1.0)) * spread * (1.0 if i % 2 else 0.55)
		_fire_bullet(from, aim + side * offset.x + up * offset.y)
	var back := global_transform.basis.z * float(gun_def["special_recoil"])
	velocity.x += back.x
	velocity.z += back.z
	_attack_cd = float(gun_def["cooldown"]) * 2.0 / attack_speed
	_body_oneshot("shoot")
	_weapon_anim("gun", "attack")
	_muzzle_flash()
	_gun_recoil()
	viewmodel.kick()
	add_trauma(0.55)
	_fov_kick = 9.0
	Sfx.play(self, "gun", 2.0)
	Sfx.play(self, "kill", -6.0)

## A full turn of the blade: hits everything around you and flings it back.
func whirlwind() -> void:
	var hits := 0
	var reach := _reach(melee_def["special_range"])
	for e in get_tree().get_nodes_in_group("enemies"):
		if not (e is Node3D) or e.get("dead") == true:
			continue
		var to_enemy := _offset_to(e, global_position)
		if to_enemy.length() > reach:
			continue
		to_enemy.y = 0.0
		e.take_damage(scaled_damage(melee_def["special_damage"]), "melee", to_enemy.normalized() * float(melee_def["special_knockback"]))
		hits += 1
	_attack_cd = float(melee_def["cooldown"]) / attack_speed
	_body_oneshot("melee")
	viewmodel.whirl(attack_speed * _tempo(), pivot)
	_ring_effect(reach)
	add_trauma(0.45)
	_fov_kick = 10.0
	Sfx.play(self, "swing", 1.0)
	Sfx.play(self, "dash", -6.0)
	if hits > 0:
		add_trauma(0.3)
		Juice.hitstop(get_tree(), 0.15, 0.1)

## Swing animations are timed for a 0.5 s weapon; faster/slower weapons scale them.
func _tempo() -> float:
	return clampf(0.5 / float(melee_def["cooldown"]), 0.5, 3.0)

## Flat shockwave that shows the reach of the whirlwind.
func _ring_effect(radius: float) -> void:
	var ring := MeshInstance3D.new()
	ring.name = "WhirlRing"
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.92
	mesh.outer_radius = 1.0
	ring.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.8, 0.7, 0.8)
	ring.material_override = mat
	Juice.effects_parent(self).add_child(ring)
	ring.global_position = global_position - Vector3(0, 0.9 * size - 0.15, 0)
	ring.scale = Vector3(0.3, 0.15, 0.3)
	var tween := ring.create_tween().set_parallel(true)
	tween.tween_property(ring, "scale", Vector3(radius, 0.15, radius), 0.18)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.28)
	tween.chain().tween_callback(ring.queue_free)

## Hits every living enemy inside a cone in front of the camera. Returns the hit count.
## A swing. Light weapons connect at once; heavy ones (windup > 1.2) land when the blade does.
## Returns the number hit right away.
func melee() -> int:
	var tempo := attack_speed * _tempo()
	var windup: float = melee_def["windup"]
	_body_oneshot("melee")
	if not _weapon_anim("melee", "attack"):
		viewmodel.swing(tempo, pivot)  # no themed animation: built-in combo
	add_trauma(0.18 * float(melee_def["shake"]))
	_play_weapon_sound(melee_def, "swing", -2.0)
	if windup <= 1.2:
		return _melee_hit()
	var delay: float = (0.05 * windup + 0.05 * float(melee_def["strike"])) / tempo
	get_tree().create_timer(delay, false).timeout.connect(_melee_hit)
	return 0

func _melee_hit() -> int:
	if dead:
		return 0
	var origin := pivot.global_position  # body-relative so it works in third person too
	var forward := -camera.global_transform.basis.z
	var min_dot := cos(deg_to_rad(float(melee_def["arc_degrees"])))
	var hits := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if not (e is Node3D) or e.get("dead") == true:
			continue
		var to_enemy := _offset_to(e, origin)
		if to_enemy.length() > _reach(melee_def["range"]):
			continue
		if to_enemy.normalized().dot(forward) < min_dot:
			continue
		var push := to_enemy
		push.y = 0.0
		e.take_damage(scaled_damage(melee_def["damage"]), "melee", push.normalized() * float(melee_def["knockback"]))
		hits += 1
	if hits > 0:
		add_trauma(0.3 * float(melee_def["shake"]))
		var stop: float = melee_def["hitstop"]
		if stop > 0.0:
			Juice.hitstop(get_tree(), 0.2, 0.07 * stop)
	return hits

func _play_weapon_sound(d: Dictionary, fallback: String, volume: float) -> void:
	var own := str(d["sound"])
	var p := Sfx.play(self, own if own != "" and Sfx.find(own) != null else fallback, volume)
	if p:
		p.pitch_scale *= float(d["pitch"])

## Short bright flash plus a light at the muzzle.
func _muzzle_flash() -> void:
	var flash := MeshInstance3D.new()
	flash.name = "MuzzleFlash"
	var mesh := SphereMesh.new()
	mesh.radius = 0.08
	mesh.height = 0.16
	flash.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.85, 0.4)
	flash.material_override = mat
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.7, 0.3)
	light.light_energy = 2.5
	light.omni_range = 6.0
	flash.add_child(light)
	muzzle.add_child(flash)
	get_tree().create_timer(0.05).timeout.connect(flash.queue_free)

## Viewmodel kicks back and tilts up, then settles.
func _gun_recoil() -> void:
	gun_model.position = _gun_base_pos + Vector3(0, 0.015, 0.09)
	gun_model.rotation = _gun_base_rot + Vector3(0.22, 0, 0)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(gun_model, "position", _gun_base_pos, 0.13)
	tween.tween_property(gun_model, "rotation", _gun_base_rot, 0.13)

func shoot() -> void:
	_body_oneshot("shoot")
	_weapon_anim("gun", "attack")
	_muzzle_flash()
	_gun_recoil()
	add_trauma(0.12 + 0.03 * minf(gun_def["pellets"], 8))
	_play_weapon_sound(gun_def, "gun", -3.0)
	var from := muzzle.global_position
	var aim := aim_point() - from
	var pellets := int(gun_def["pellets"])
	var spread := deg_to_rad(float(gun_def["spread_degrees"]))
	var side := aim.normalized().cross(Vector3.UP).normalized()
	var up := side.cross(aim.normalized())
	for i in pellets:
		var offset := Vector2.from_angle(randf() * TAU) * randf() * spread if pellets > 1 else Vector2.ZERO
		_fire_bullet(from, aim.normalized() + side * offset.x + up * offset.y)
	if float(gun_def["recoil"]) > 0.0:
		var back := global_transform.basis.z * float(gun_def["recoil"])
		velocity.x += back.x
		velocity.z += back.z

func _fire_bullet(from: Vector3, dir: Vector3) -> void:
	var bullet := bullet_scene.instantiate()
	bullet.damage = scaled_damage(gun_def["damage"])
	bullet.speed = float(gun_def["speed"])
	bullet.tint = gun_def["color"]
	get_parent().add_child(bullet)
	bullet.launch(from, dir, pivot.global_position)

## What the crosshair is on (or a far point along it). Shots leave the muzzle but converge here.
func aim_point() -> Vector3:
	var forward := -camera.global_transform.basis.z
	var origin := camera.global_position
	var query := PhysicsRayQueryParameters3D.create(origin, origin + forward * AIM_RANGE)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var point: Vector3 = hit["position"] if not hit.is_empty() else origin + forward * AIM_RANGE
	if (point - muzzle.global_position).dot(forward) < 0.5:
		return muzzle.global_position + forward * AIM_RANGE  # target is beside the muzzle
	return point

func _physics_process(delta: float) -> void:
	_attack_cd = maxf(0.0, _attack_cd - delta)
	if mouse_captured and not dead and WEAPONS[weapon] == "gun" and gun_def["auto_fire"] and Input.is_action_pressed("shoot"):
		attack()
	for i in alt_cd.size():
		alt_cd[i] = maxf(0.0, alt_cd[i] - delta)
	var hud := get_node_or_null("/root/Main/HUD")
	if hud and hud.has_method("set_alt"):
		hud.set_alt("" if weapon_def()["special"] == "none" else str(weapon_def()["special"]).capitalize(), alt_cd[weapon])
	_glory_left = maxf(0.0, _glory_left - delta)
	_update_glory_prompt()
	if not is_on_floor():
		velocity.y -= gravity * delta
		if Input.is_action_just_pressed("jump"):
			try_air_jump()
		if character["glide"] and Input.is_action_pressed("jump") and velocity.y < -3.0 and not _pounding:
			velocity.y = -3.0
	else:
		_air_jumps_left = int(character["air_jumps"])
		if _pounding:
			_land_pound()
		if Input.is_action_just_pressed("jump"):
			velocity.y = jump_velocity
			_slide_left = 0.0  # jumping out of a slide keeps the momentum
	_recharge_dash(delta)
	if Input.is_action_just_pressed("dash"):
		try_dash()
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := (transform.basis * Vector3(input.x, 0, input.y)).normalized()
	if _glory_left > 0.0:  # mid-execution: the lunge tween moves us
		velocity.x = 0.0
		velocity.z = 0.0
	elif _dash_left > 0.0:
		_dash_left -= delta
		velocity.x = _dash_dir.x * dash_speed
		velocity.z = _dash_dir.z * dash_speed
		if _dash_left <= 0.0:  # crisp end: back to running speed, no skid
			velocity.x = dir.x * speed
			velocity.z = dir.z * speed
	elif _slide_left > 0.0:
		var t := _slide_left / SLIDE_TIME
		var slide_now := lerpf(speed * 0.9, _slide_speed, t)
		velocity.x = _slide_dir.x * slide_now
		velocity.z = _slide_dir.z * slide_now
		_slide_left -= delta
	else:
		_accelerate(dir, delta)
	var eye_target := slide_height if _slide_left > 0.0 else stand_height
	if _glory_left > 0.0 and _glory_crouch > 0.0:
		eye_target = stand_height * (1.0 - _glory_crouch * 0.45)
	pivot.position.y = move_toward(pivot.position.y, eye_target, 6.0 * delta)
	if regen_per_sec > 0.0 and health < max_health:
		_regen_acc += regen_per_sec * delta
		if _regen_acc >= 1.0:
			var whole := int(_regen_acc)
			_regen_acc -= whole
			heal(whole)
	move_and_slide()
	_update_body_locomotion(delta)

## Momentum movement: fast acceleration toward the wanted velocity, weaker control in the air,
## and speed gained from slides/dashes is bled off slowly in the air.
func _accelerate(dir: Vector3, delta: float) -> void:
	var target := Vector2(dir.x, dir.z) * speed
	var cur := Vector2(velocity.x, velocity.z)
	var rate := speed * (GROUND_ACCEL_MULT if is_on_floor() else AIR_ACCEL_MULT)
	if not is_on_floor() and cur.length() > speed:
		rate = AIR_DRAG
	cur = cur.move_toward(target, rate * delta)
	velocity.x = cur.x
	velocity.z = cur.y

func _recharge_dash(delta: float) -> void:
	if dash_charges >= max_dash_charges:
		_dash_recharge = 0.0
		return
	_dash_recharge += delta
	if _dash_recharge >= dash_cooldown:
		_dash_recharge = 0.0
		dash_charges += 1
		_update_hud()

## Burst of speed in the movement direction (or forward when standing still). Costs one charge.
func try_dash() -> bool:
	if dead or dash_charges <= 0 or _dash_left > 0.0:
		return false
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := transform.basis * Vector3(input.x, 0, input.y)
	if dir.length() < 0.01:
		dir = -transform.basis.z
	_dash_dir = dir.normalized()
	_dash_left = DASH_TIME
	_slide_left = 0.0
	if not infinite_dashes:
		dash_charges -= 1
	_update_hud()
	_fov_kick = DASH_FOV_KICK
	add_trauma(0.1)
	Sfx.play(self, "dash", -4.0)
	_body_oneshot("dash")
	return true

## Jumping while airborne: off a wall if the character can, else one of its extra jumps.
func try_air_jump() -> bool:
	if dead or is_on_floor():
		return false
	if character["wall_jump"] and is_on_wall():
		var away := get_wall_normal()
		velocity = Vector3(away.x * speed, jump_velocity, away.z * speed)
		return true
	if _air_jumps_left <= 0:
		return false
	_air_jumps_left -= 1
	velocity.y = jump_velocity
	Sfx.play(self, "dash", -10.0)
	return true

## Slam straight down; hits everything around where you land.
func try_ground_pound() -> bool:
	if dead or _pounding or not character["ground_pound"] or is_on_floor():
		return false
	_pounding = true
	velocity = Vector3(0, -40.0, 0)
	return true

func _land_pound() -> void:
	_pounding = false
	var radius: float = character["pound_radius"]
	for e in get_tree().get_nodes_in_group("enemies"):
		if not (e is Node3D) or e.get("dead") == true:
			continue
		var flat: Vector3 = e.global_position - global_position
		flat.y = 0.0
		if flat.length() <= radius:
			e.take_damage(scaled_damage(character["pound_damage"]), "melee", flat.normalized() * 14.0)
	_ring_effect(radius)
	add_trauma(0.7)
	Sfx.play(self, "kill", 2.0)

## Low, fast slide along the current direction. Jump out of it to keep the speed.
func try_slide() -> bool:
	if dead or not is_on_floor() or _slide_left > 0.0 or _dash_left > 0.0:
		return false
	var h := Vector3(velocity.x, 0.0, velocity.z)
	var dir := h.normalized() if h.length() > 1.0 else (transform.basis * Vector3(
		Input.get_axis("move_left", "move_right"), 0, Input.get_axis("move_forward", "move_back")))
	if dir.length() < 0.01:
		dir = -transform.basis.z
	_slide_dir = dir.normalized()
	_slide_speed = speed * SLIDE_BOOST
	_slide_left = SLIDE_TIME
	return true

## The nearest staggered enemy in reach and roughly in front of us, or null.
func find_glory_target() -> Node3D:
	var origin := pivot.global_position
	var forward := -camera.global_transform.basis.z
	var min_dot := cos(deg_to_rad(GLORY_ARC_DEG))
	var best: Node3D = null
	var best_dist := INF
	for e in get_tree().get_nodes_in_group("staggered"):
		if not (e is Node3D) or e.get("dead") == true:
			continue
		var to_e := _offset_to(e, origin)
		var dist := to_e.length()
		if dist > _reach(GLORY_RANGE) or to_e.normalized().dot(forward) < min_dot:
			continue
		if dist < best_dist:
			best = e
			best_dist = dist
	return best

## What a glory kill on this target would be right now: weapon, what you are looking at, how
## you came at them. The prompt shows its name, and the kill plays exactly that one.
func glory_plan(target: Node3D) -> Dictionary:
	var look := GloryKills.zone_of(camera.global_position, -camera.global_transform.basis.z, camera.global_transform.basis.x, target)
	var ctx := {
		"weapon": WEAPONS[weapon], "style": str(melee_def.get("style", "combo")),
		"zone": look["zone"], "approach": GloryKills.approach_of(self, target),
	}
	var key := "%d|%s" % [target.get_instance_id(), str(ctx)]
	if _glory_pick.get("key", "") != key:
		_glory_pick = {"key": key, "variant": GloryKills.pick(ctx), "point": look["point"], "ctx": ctx}
	_glory_pick["point"] = look["point"]
	return _glory_pick

## DOOM-style execution: lunge to the nearest staggered enemy and kill it the way the weapon, the
## body part you are looking at and your approach call for. Invulnerable for the duration.
## Returns false if there is nothing to execute.
func try_glory_kill() -> bool:
	if dead or _glory_left > 0.0:
		return false
	var target := find_glory_target()
	if target == null:
		return false
	var plan := glory_plan(target)
	var variant: Dictionary = plan["variant"]
	if variant.is_empty():
		variant = ContentDefs.get_def("glory", "run_through")
	GloryKills.played(variant)
	_glory_pick = {}
	_glory_left = float(variant["duration"])
	_glory_heal_mult = float(variant["heal"])
	_glory_crouch = float(variant["crouch"])
	_slide_left = 0.0
	_dash_left = 0.0
	var flat := target.global_position - global_position
	flat.y = 0.0
	if flat.length() > 0.01:
		rotation.y = atan2(-flat.x, -flat.z)  # face the victim
	_execute(target, flat.normalized(), WEAPONS[weapon], variant, plan["point"])
	return true

## The staged kill: lunge and grab, wind up, then the blow described by the variant.
func _execute(target: Node3D, toward: Vector3, weapon_id: String, variant: Dictionary, aim: Vector3) -> void:
	target.hold_for_execution()
	var impact := float(variant["impact"])
	var look_zone := str(variant["look"])
	if look_zone == "auto":
		look_zone = "torso"
	var focus: Vector3 = target.zone_point(look_zone)
	var stop := target.global_position - toward * float(variant["distance"])
	stop.y = global_position.y
	var look := atan2(focus.y - (stop.y + stand_height * (1.0 - _glory_crouch * 0.45)), float(variant["distance"]))
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "global_position", stop, GLORY_LUNGE_TIME)
	tween.tween_property(pivot, "rotation:x", clampf(look, -0.7, 0.5), GLORY_LUNGE_TIME)
	if (variant["moves"] as Array).is_empty():
		viewmodel.execute(weapon_id, impact)
	else:
		viewmodel.play_moves(weapon_id, variant["moves"])
	_grab(target.get_instance_id(), impact + 0.2)
	_body_oneshot("melee" if weapon_id == "melee" else "glory")
	_weapon_anim(weapon_id, "equip")
	Sfx.play(self, "swing", -4.0)
	_fov_kick = -8.0  # the view closes in on the victim
	var finish := create_tween()
	finish.tween_interval(impact)
	finish.tween_callback(_impact.bind(target.get_instance_id(), weapon_id, variant, aim))
	finish.tween_interval(maxf(0.0, float(variant["duration"]) - impact - 0.15))
	finish.tween_property(pivot, "rotation:x", 0.0, 0.15)

## Left hand holds the victim by the throat for `time` seconds.
func _grab(target_id: int, time: float) -> void:
	var update := func(_t: float):
		var target := instance_from_id(target_id) as Node3D  # it may be freed mid-grab
		if target != null and target.is_inside_tree() and not target.dead:
			var at: Vector3 = viewmodel.to_local(target.neck_position() + global_transform.basis.z * 0.3)
			viewmodel.left_override = {"point": at, "fingers": Vector3(0.35, 0.25, -1.0), "thumb": Vector3(0.6, 0.8, 0.0)}
	var tween := create_tween()
	tween.tween_method(update, 0.0, 1.0, time)
	tween.tween_callback(func(): viewmodel.left_override = {})

func _impact(target_id: int, weapon_id: String, variant: Dictionary, aim: Vector3) -> void:
	var target := instance_from_id(target_id) as Node3D
	if dead or target == null or not target.glory_kill(variant, aim):
		return
	if weapon_id == "gun":
		_weapon_anim("gun", "attack")
		_muzzle_flash()
		Sfx.play(self, "gun", 0.0)
	else:
		_weapon_anim("melee", "attack")
	add_trauma(float(variant["shake"]))
	_fov_kick = float(variant["fov"])
	_hitstop()
	var hud := get_node_or_null("/root/Main/HUD")
	if hud and hud.has_method("flash_damage"):
		hud.flash_damage(0.55)  # blood in your eyes

## A few frames of slow motion for impact. The timer ignores time scale, so it always restores.
func _hitstop() -> void:
	Juice.hitstop(get_tree(), HITSTOP_SCALE, HITSTOP_TIME)

func _update_glory_prompt() -> void:
	var target: Node3D = null if (dead or _glory_left > 0.0) else find_glory_target()
	var label := ""
	if target != null:
		var plan := glory_plan(target)
		label = str(plan["variant"].get("name", ""))
	if (target != null) == _glory_prompt and label == _glory_label:
		return
	_glory_prompt = target != null
	_glory_label = label
	var hud := get_node_or_null("/root/Main/HUD")
	if hud and hud.has_method("set_glory_prompt"):
		hud.set_glory_prompt(_glory_prompt, label)

func heal(amount: int) -> void:
	if dead or amount <= 0:
		return
	health = mini(max_health, health + amount)
	_update_hud()

## Called (via group) by an enemy that just died; source is how it was killed.
func on_enemy_killed(source: String) -> void:
	var amount := heal_on_kill
	if source == "melee":
		amount += melee_heal_bonus
	elif source == "glory":
		amount += roundi(glory_heal * _glory_heal_mult)
	add_trauma(0.15)
	heal(amount)

func take_damage(amount: int) -> void:
	if dead or invincible or _glory_left > 0.0:
		return
	health = maxi(0, health - amount)
	_update_hud()
	add_trauma(0.25 + amount / 60.0)
	Sfx.play(self, "hurt", 0.0, 0.04)
	var hud := get_node_or_null("/root/Main/HUD")
	if hud and hud.has_method("flash_damage"):
		hud.flash_damage(clampf(amount / 25.0, 0.3, 1.0))
	if health == 0:
		die()
	else:
		_body_oneshot("hurt")

func die() -> void:
	dead = true
	_play_if(_body_ap, "death")
	died.emit()
	set_mouse_captured(false)
	set_process_unhandled_input(false)
	set_physics_process(false)
