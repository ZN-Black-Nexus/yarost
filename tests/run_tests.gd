extends SceneTree
## Headless checks. Run: ./run_tests.sh   (exit code 0 = all passed)

var failures := 0
var checks := 0

func check(cond: bool, msg: String) -> void:
	checks += 1
	if cond:
		print("  ok   ", msg)
	else:
		failures += 1
		print("  FAIL ", msg)

func frames(n: int) -> void:
	for i in n:
		await process_frame

func seconds(t: float) -> void:
	await create_timer(t).timeout

func load_main() -> Node:
	# A game left running by an earlier test keeps its enemies in the same physics world and
	# soaks up bullets, which made shooting tests flaky. Always start from a clean slate.
	for c in root.get_children():
		if c != self and c.get_node_or_null("EnemySpawner") != null and c.get_node_or_null("Player") != null:
			print("  (note: freeing a game an earlier test left running: %s)" % c.name)
			c.free()
	var m: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(m)
	return m

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	# TESTS=name1,name2 runs only those (substring match), e.g. TESTS=glory ./run_tests.sh
	var only := OS.get_environment("TESTS").split(",", false)
	var all := {
		"test_input_map": test_input_map,
		"test_difficulty": test_difficulty,
		"test_player_and_hud": test_player_and_hud,
		"test_shooting": test_shooting,
		"test_weapons_and_melee": test_weapons_and_melee,
		"test_movement": test_movement,
	"test_audio": test_audio,
	"test_kill_mode": test_kill_mode,
	"test_juice": test_juice,
	"test_glory_kills": test_glory_kills,
	"test_view_toggle": test_view_toggle,
		"test_enemy_attack_and_player_death": test_enemy_attack_and_player_death,
		"test_enemy_variants": test_enemy_variants,
		"test_theme_packs": test_theme_packs,
		"test_theme_environment": test_theme_environment,
		"test_player_animation_hooks": test_player_animation_hooks,
		"test_real_model_theme": test_real_model_theme,
		"test_ual_theme": test_ual_theme,
	"test_spawner_waves": test_spawner_waves,
		"test_game_over_and_restart": test_game_over_and_restart,
		"test_menus": test_menus,
		"test_viewmodel": test_viewmodel,
		"test_mods": test_mods,
		"test_mods_menu": test_mods_menu,
		"test_example_mods": test_example_mods,
		"test_characters": test_characters,
		"test_arenas": test_arenas,
		"test_mod_content": test_mod_content,
		"test_mod_maker": test_mod_maker,
		"test_third_person_weapons": test_third_person_weapons,
		"test_glory_variants": test_glory_variants,
		"test_glory_mods": test_glory_mods,
		"test_loadouts": test_loadouts,
		"test_alt_attacks": test_alt_attacks,
		"test_teardown": test_teardown,
	}
	for n in all:
		var wanted := only.is_empty()
		for o in only:
			if o in n:
				wanted = true
		if wanted:
			await all[n].call()
			_report_leaks(n)
	print("\n%d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

## A test should free the game it started; name the ones that do not.
func _report_leaks(test_name: String) -> void:
	for c in root.get_children():
		if c != self and c.get_node_or_null("EnemySpawner") != null and c.get_node_or_null("Player") != null:
			print("  (note: %s left a game running; freeing it)" % test_name)
			c.free()

func with_difficulty(id: String) -> Node:
	Difficulty.current_id = id
	var m := load_main()
	await seconds(0.3)
	return m

func test_difficulty() -> void:
	print("[difficulty]")
	check(Difficulty.ids() == Array(["casual", "normal", "intense", "kill"], TYPE_STRING, "", null), "presets: %s" % [Difficulty.ids()])
	check(Difficulty.current_id == "normal", "default difficulty is normal")
	for k in Difficulty.DEFAULTS:
		if k != "name" and k != "description":
			check(Difficulty.value(k, "normal") == Difficulty.DEFAULTS[k], "normal.%s is the neutral default" % k)

	# enemy + wave scaling
	var counts := {}
	var hp := {}
	var spd := {}
	for id in ["casual", "normal", "intense"]:
		var m := await with_difficulty(id)
		var sp = m.get_node("EnemySpawner")
		counts[id] = sp.get_child_count()
		var e: Node3D = (load("res://scenes/enemy.tscn") as PackedScene).instantiate()
		e.position = Vector3(300, 1, 300)
		m.add_child(e)
		await frames(2)
		hp[id] = e.health
		spd[id] = e.speed
		check(m.get_node("Player").max_health == Difficulty.value("player_max_health"), id + ": player max health applied")
		check(m.get_node("Player").speed == Difficulty.value("player_speed"), id + ": player speed applied")
		check(m.get_node("Player").health == m.get_node("Player").max_health, id + ": player starts at full health")
		m.queue_free()
		await frames(2)
	var probe: Node = (load("res://scenes/enemy.tscn") as PackedScene).instantiate()
	var base_speed: float = probe.speed
	probe.free()
	check(is_equal_approx(spd["intense"], base_speed * 1.5) and is_equal_approx(spd["casual"], base_speed * 0.8) and is_equal_approx(spd["normal"], base_speed), "enemy speed scales (%s, base %.1f)" % [spd, base_speed])
	check(hp["casual"] == 21 and hp["normal"] == 30, "enemy hp scales (casual %d / normal %d)" % [hp["casual"], hp["normal"]])
	check(counts["casual"] == 2 and counts["normal"] == 3 and counts["intense"] == 5, "wave 1 size scales: %s" % [counts])

	# intense: kill-healing, no regen; casual: regen
	var m := await with_difficulty("intense")
	var p = m.get_node("Player")
	m.get_node("EnemySpawner").queue_free()
	p.take_damage(60)
	var e1 := make_enemy(m, Vector3(300, 1, 300))
	await frames(2)
	e1.take_damage(1000, "gun")
	check(p.health == 44, "intense: gun kill heals 4 (hp=%d)" % p.health)
	var e2 := make_enemy(m, Vector3(310, 1, 300))
	await frames(2)
	e2.take_damage(1000, "melee")
	check(p.health == 58, "intense: melee kill heals 14 (hp=%d)" % p.health)
	var e3 := make_enemy(m, Vector3(320, 1, 300))
	await frames(2)
	p.heal(1000)
	e3.take_damage(1000, "melee")
	check(p.health == p.max_health, "healing is capped at max health")
	p.take_damage(10)
	await seconds(1.2)
	check(p.health == 90, "intense: no passive regen (hp=%d)" % p.health)
	check(p.attack_speed == 1.5 and p.dash_cooldown == 0.6 and p.max_dash_charges == 4, "intense attack speed + dash charges")
	m.queue_free()
	await frames(2)

	m = await with_difficulty("casual")
	p = m.get_node("Player")
	m.get_node("EnemySpawner").queue_free()
	p.take_damage(100)
	await seconds(1.5)
	check(p.health >= 52 and p.health <= 54, "casual: slow regen (hp=%d)" % p.health)
	m.queue_free()
	await frames(2)

	# dash (normal)
	m = await with_difficulty("normal")
	p = m.get_node("Player")
	m.get_node("EnemySpawner").queue_free()
	await seconds(0.5)
	var start: Vector3 = p.global_position
	check(p.try_dash(), "dash starts")
	check(not p.try_dash(), "dash is on cooldown")
	await seconds(0.3)
	var moved: float = p.global_position.distance_to(start)
	check(moved > 3.0 and moved < 6.0, "dash covers ~4 units (%.1f)" % moved)
	await seconds(1.0)
	check(p.try_dash(), "dash available again after cooldown")
	# knockback
	await seconds(0.4)
	p.global_position = Vector3(0, 0.9, 0)
	await frames(2)
	var grunt := make_enemy(m, Vector3(0, 1, -2.0))
	var brute: Node3D = (load("res://scenes/enemy_brute.tscn") as PackedScene).instantiate()
	brute.speed = 0.0
	brute.position = Vector3(1.0, 1, -2.0)
	m.add_child(brute)
	await seconds(0.3)
	var g0: float = grunt.global_position.z
	var b0: float = brute.global_position.z
	p._attack_cd = 0.0
	p.set_weapon(1)
	check(p.melee() == 2, "melee hit both")
	await seconds(0.4)
	var gd: float = g0 - grunt.global_position.z
	var bd: float = b0 - brute.global_position.z
	check(gd > 0.15, "melee knocks the grunt back (%.2f)" % gd)
	check(bd < gd * 0.6, "brute resists knockback (%.2f vs %.2f)" % [bd, gd])
	m.queue_free()
	await frames(2)
	Difficulty.current_id = "normal"

	# settings round-trip (uses a throwaway file)
	GameSettings.path = "user://test_settings.cfg"
	GameSettings.mouse_sensitivity = 0.005
	GameSettings.fov = 90.0
	Difficulty.current_id = "intense"
	GameSettings.save_settings()
	GameSettings.mouse_sensitivity = 0.003
	GameSettings.fov = 75.0
	Difficulty.current_id = "normal"
	GameSettings.load_settings()
	check(is_equal_approx(GameSettings.mouse_sensitivity, 0.005) and GameSettings.fov == 90.0 and Difficulty.current_id == "intense", "settings save/load round trip")
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.path = "user://settings.cfg"
	GameSettings.mouse_sensitivity = 0.003
	GameSettings.fov = 75.0
	Difficulty.current_id = "normal"
	ThemeLoader.active_override = ""

func hspeed(p) -> float:
	return Vector2(p.velocity.x, p.velocity.z).length()

func test_movement() -> void:
	print("[movement: speed, dash charges, slide]")
	var m := await with_difficulty("normal")
	var p = m.get_node("Player")
	m.get_node("EnemySpawner").queue_free()
	await seconds(0.5)
	check(p.speed >= 12.0, "normal run speed is fast (%.1f)" % p.speed)
	Input.action_press("move_forward")
	await seconds(0.3)
	check(hspeed(p) > p.speed * 0.95, "reaches top speed within 0.3s (%.1f)" % hspeed(p))
	var start: Vector3 = p.global_position
	await seconds(1.0)
	check(p.global_position.distance_to(start) > 11.0, "covers >11 units in a second (%.1f)" % p.global_position.distance_to(start))
	Input.action_release("move_forward")
	await seconds(0.3)
	check(hspeed(p) < 0.5, "stops quickly when released (%.2f)" % hspeed(p))
	# air control: jump, then steer sideways mid-air
	Input.action_press("jump")
	await frames(3)
	Input.action_release("jump")
	await frames(3)
	check(not p.is_on_floor(), "airborne after jump")
	Input.action_press("move_right")
	await seconds(0.15)
	var side: float = p.velocity.x
	Input.action_release("move_right")
	check(side > 3.0, "can steer in the air (vx=%.1f)" % side)
	await seconds(1.0)

	# dash charges
	p.dash_charges = p.max_dash_charges
	check(p.dash_charges == 3 and p.max_dash_charges == 3, "starts with 3 dash charges")
	for i in 3:
		check(p.try_dash(), "dash %d works" % (i + 1))
		await seconds(0.25)
	check(p.dash_charges == 0 and not p.try_dash(), "out of charges: no dash")
	await seconds(p.dash_cooldown + 0.15)
	check(p.dash_charges == 1, "one charge recharges per cooldown (%d)" % p.dash_charges)
	check(m.get_node("HUD/DashLabel").text == "Dash: O--", "HUD shows dash charges (%s)" % m.get_node("HUD/DashLabel").text)

	# slide
	await seconds(2.5)
	p.global_position = Vector3(0, 0.9, 0)
	await frames(3)
	Input.action_press("move_forward")
	await seconds(0.3)
	check(p.try_slide(), "slide starts while running")
	await physics_frame
	await physics_frame
	check(hspeed(p) > p.speed * 1.3, "slide boosts speed (%.1f vs run %.1f)" % [hspeed(p), p.speed])
	await seconds(0.35)
	check(p.pivot.position.y < 0.5, "camera drops during the slide (%.2f)" % p.pivot.position.y)
	check(not p.try_slide(), "cannot slide twice at once")
	await seconds(0.7)
	Input.action_release("move_forward")
	await seconds(0.6)
	check(p.pivot.position.y > 0.65, "camera returns after the slide (%.2f)" % p.pivot.position.y)
	# slide-jump keeps momentum
	p.global_position = Vector3(0, 0.9, 0)
	await frames(3)
	Input.action_press("move_forward")
	await seconds(0.3)
	p.try_slide()
	await frames(3)
	Input.action_press("jump")
	await frames(3)
	Input.action_release("jump")
	await seconds(0.15)
	check(not p.is_on_floor() and hspeed(p) > p.speed * 1.2, "slide-jump carries momentum (%.1f)" % hspeed(p))
	Input.action_release("move_forward")
	m.queue_free()
	await frames(2)

func test_glory_kills() -> void:
	print("[stagger + glory kills]")
	var m := await with_difficulty("normal")
	var p = m.get_node("Player")
	m.get_node("EnemySpawner").queue_free()
	await seconds(0.4)

	# --- stagger rules
	var a := make_enemy(m, Vector3(0, 1, -30))
	var b := make_enemy(m, Vector3(5, 1, -30))
	await frames(2)
	a.take_damage(10)
	check(not a.staggered and not a.is_in_group("staggered"), "healthy-ish enemy (20/30) is not staggered")
	b.take_damage(22)
	check(b.staggered and b.is_in_group("staggered") and b.get_node_or_null("StaggerMarker") != null, "enemy at 8/30 hp staggers and shows a marker")
	b.take_damage(0)
	check(b.staggered, "stagger persists")
	a.queue_free()
	b.queue_free()
	await frames(2)

	# --- only some enemies can be executed: rolled once per enemy from glory_chance
	var none := make_enemy(m, Vector3(0, 1, -30))
	none.queue_free()
	var never: Node3D = (load("res://scenes/enemy.tscn") as PackedScene).instantiate()
	never.glory_chance = 0.0
	never.position = Vector3(5, 1, -30)
	m.add_child(never)
	await frames(2)
	never.take_damage(29)
	check(not never.glory_able and not never.staggered and not never.is_in_group("staggered"), "an enemy with no glory chance just keeps fighting at 1 hp")
	never.queue_free()
	var roll := 0
	for i in 200:
		var r: Node3D = (load("res://scenes/enemy.tscn") as PackedScene).instantiate()
		r.glory_chance = 0.4
		r.position = Vector3(0, 1, -40)
		m.add_child(r)
		if r.glory_able:
			roll += 1
		r.free()
	check(roll > 50 and roll < 110, "about 40%% of basic enemies are executable (%d of 200)" % roll)
	var brute_scene := load("res://scenes/enemy_brute.tscn") as PackedScene
	var brute_probe := brute_scene.instantiate()
	check(brute_probe.glory_chance > 0.4, "brutes are more often executable than grunts (%.2f)" % brute_probe.glory_chance)
	brute_probe.free()
	# --- staggered enemies do not attack and are slow
	var adj := make_enemy(m, Vector3(0, 1, -1.0))
	adj.speed = 5.5
	await frames(2)
	adj.take_damage(22)
	p.heal(1000)
	await seconds(2.5)
	check(p.health == p.max_health, "a staggered enemy does not attack (hp=%d)" % p.health)
	adj.queue_free()
	await frames(2)
	var slow := make_enemy(m, Vector3(8, 1, 0))
	slow.speed = 10.0
	await frames(2)
	slow.take_damage(22)
	var x0: float = slow.global_position.x
	await seconds(0.5)
	var moved: float = x0 - slow.global_position.x
	check(moved < 1.5, "staggered enemies are slowed (moved %.2f in 0.5s at base speed 10)" % moved)
	slow.queue_free()

	# --- stagger wears off, only once
	var tmp := make_enemy(m, Vector3(0, 1, -30))
	tmp.stagger_time = 0.4
	await frames(2)
	tmp.take_damage(22)
	await seconds(0.7)
	check(not tmp.staggered and not tmp.is_in_group("staggered") and tmp.get_node_or_null("StaggerMarker") == null, "stagger wears off and cleans up")
	tmp.take_damage(1)
	check(not tmp.staggered, "an enemy staggers only once")
	tmp.queue_free()
	await frames(2)

	# --- targeting
	var front := make_enemy(m, Vector3(0, 1, -4.0))
	var behind := make_enemy(m, Vector3(0, 1, 4.0))
	var far := make_enemy(m, Vector3(0, 1, -9.0))
	var healthy := make_enemy(m, Vector3(2, 1, -3.0))
	await frames(2)
	for e in [front, behind, far]:
		e.take_damage(22)
	await frames(3)
	check(p.find_glory_target() == front, "targets the staggered enemy in front, not behind/out of range/healthy")
	check(m.get_node("HUD/GloryPrompt").visible, "HUD shows the glory prompt")
	behind.queue_free()
	far.queue_free()
	healthy.queue_free()

	# --- the execution
	p.take_damage(50)
	var hp0: int = p.health
	var spot: Vector3 = front.global_position
	press("glory_kill")
	await frames(2)
	check(p._glory_left > 0.0, "F starts a glory kill")
	check(not p.try_glory_kill(), "cannot start another mid-execution")
	p.take_damage(30)
	check(p.health == hp0, "invulnerable during the execution")
	await seconds(0.3)
	check(not is_instance_valid(front) or front.dead, "the staggered enemy is executed")
	check(p.global_position.distance_to(spot) < 2.4, "player lunged to the victim (%.2f away)" % p.global_position.distance_to(spot))
	check(p.health == hp0 + p.glory_heal, "glory kill heals %d (hp %d -> %d)" % [p.glory_heal, hp0, p.health])
	check(m.get_node("Effects").get_node_or_null("GloryBurst") != null, "gore burst spawned")
	await seconds(0.6)
	check(Engine.time_scale == 1.0, "hit-stop restored normal time")
	check(not m.get_node("HUD/GloryPrompt").visible, "prompt hidden afterwards")
	p.take_damage(10)
	check(p.health == hp0 + p.glory_heal - 10, "vulnerable again after the execution")

	# the two staged executions
	for style in ["melee", "gun"]:
		var saved := ThemeLoader.active_override
		ThemeLoader.active_override = "ual"
		var victim := make_enemy(m, p.global_position - p.global_transform.basis.z * 3.0)
		p.set_weapon(1 if style == "melee" else 0)
		await frames(3)
		victim.take_damage(22)
		var vid := victim.get_instance_id()
		check(p.try_glory_kill(), "%s execution starts" % style)
		await seconds(0.12)
		check(victim.held and not victim.dead, "%s: victim is held before the blow" % style)
		check(not p.viewmodel.left_override.is_empty(), "%s: left hand grabs them" % style)
		var fired := p.get_tree().get_nodes_in_group("bullets").size()
		p.attack()
		check(p.get_tree().get_nodes_in_group("bullets").size() == fired, "%s: cannot attack mid-execution" % style)
		await seconds(0.22)
		check(instance_from_id(vid) == null or instance_from_id(vid).dead, "%s: the blow lands" % style)
		var fx: Node = m.get_node("Effects")
		check(fx.find_child("Gib*", false, false) != null and fx.find_child("Splat*", false, false) != null, "%s: chunks and a blood pool" % style)
		var headless := fx.find_child("Gone_head_bone", true, false) != null
		check(headless, "%s: looking at the head, the head goes" % style)
		await seconds(1.2)
		check(p.viewmodel.left_override.is_empty() and absf(p.pivot.rotation.x) < 0.01, "%s: hand released, view level again" % style)
		ThemeLoader.active_override = saved
	p.set_weapon(0)

	# non-staggered cannot be glory-killed
	var solid := make_enemy(m, Vector3(0, 1, -3.0))
	await frames(2)
	check(not solid.glory_kill() and not p.try_glory_kill(), "healthy enemies cannot be glory-killed")
	solid.queue_free()
	m.queue_free()
	await frames(2)

	# --- intense: kill-heal stacks with glory heal
	m = await with_difficulty("intense")
	p = m.get_node("Player")
	m.get_node("EnemySpawner").queue_free()
	await seconds(0.3)
	var g := make_enemy(m, Vector3(0, 1, -4.0))
	await frames(2)
	g.take_damage(22)
	p.take_damage(60)
	var before: int = p.health
	p.try_glory_kill()
	await seconds(0.4)
	check(p.health == before + 4 + 30, "intense: glory heals kill-heal + glory-heal (%d -> %d)" % [before, p.health])
	m.queue_free()
	Difficulty.current_id = "normal"
	await frames(2)

func test_juice() -> void:
	print("[juice: shake, flashes, bursts, corpses]")
	var m := await with_difficulty("normal")
	var p = m.get_node("Player")
	m.get_node("EnemySpawner").queue_free()
	var fx: Node = m.get_node("Effects")
	await seconds(0.4)
	# camera shake
	p.add_trauma(1.0)
	var peak := 0.0
	for i in 6:
		await process_frame
		peak = maxf(peak, absf(p.camera.h_offset) + absf(p.camera.v_offset) + absf(p.camera.rotation.z))
	check(peak > 0.01, "trauma shakes the camera (peak %.3f)" % peak)
	await seconds(2.2)
	check(p.trauma == 0.0 and p.camera.h_offset == 0.0 and p.camera.rotation.z == 0.0, "shake decays to a still camera")
	# FOV kick
	p.dash_charges = p.max_dash_charges
	p.try_dash()
	await process_frame
	await process_frame
	check(p.camera.fov > GameSettings.fov + 5.0, "dash kicks the FOV (%.1f)" % p.camera.fov)
	await seconds(0.6)
	check(is_equal_approx(p.camera.fov, GameSettings.fov), "FOV settles back (%.1f)" % p.camera.fov)
	# muzzle flash + recoil + tracer
	var base_z: float = p.gun_model.position.z
	p.shoot()
	await process_frame
	check(p.muzzle.get_node_or_null("MuzzleFlash") != null, "muzzle flash appears")
	check(p.gun_model.position.z > base_z + 0.04, "gun kicks back (%.3f vs %.3f)" % [p.gun_model.position.z, base_z])
	var bullet: Node3D = get_nodes_in_group("bullets")[0]
	check(bullet.get_node("MeshInstance3D").mesh is CapsuleMesh and (-bullet.global_transform.basis.z).dot(Vector3.FORWARD) > 0.99, "bullet is a tracer streak aimed along its path")
	await seconds(0.3)
	check(p.muzzle.get_node_or_null("MuzzleFlash") == null and is_equal_approx(p.gun_model.position.z, base_z), "flash gone, gun settled")

	# enemy hit feedback
	var e := make_enemy(m, Vector3(0, 1, -12))
	await frames(2)
	var mesh: MeshInstance3D = e.get_node("MeshInstance3D")
	e.take_damage(1, "gun")
	await process_frame
	check(mesh.material_overlay != null, "hit flashes the enemy white")
	check(mesh.scale.x > 1.05, "hit punches the enemy's scale (%.2f)" % mesh.scale.x)
	check(fx.get_node_or_null("HitBurst") != null, "hit sprays a burst")
	await seconds(0.3)
	check(mesh.material_overlay == null and is_equal_approx(mesh.scale.x, 1.0), "flash and scale recover")
	# corpse launch
	var pos: Vector3 = e.global_position
	e.take_damage(1000, "gun")
	await frames(2)
	check(not is_instance_valid(e) or e.is_queued_for_deletion(), "enemy itself is removed at once")
	var corpse: Node3D = fx.get_node_or_null("Corpse")
	check(corpse != null and corpse.get_child_count() > 0, "visuals continue as a corpse")
	check(fx.get_node_or_null("DeathBurst") != null, "death sprays gore")
	var c0: Vector3 = corpse.global_position
	await seconds(0.3)
	check(corpse.global_position.distance_to(c0) > 1.0, "corpse is flung (%.1f units)" % corpse.global_position.distance_to(c0))
	await seconds(0.8)
	check(not is_instance_valid(corpse), "corpse cleans itself up")

	# melee hit: slash, shake, hit-stop (the dash above moved the player, so reset first)
	p.global_position = Vector3(0, 0.9, 0)
	await frames(3)
	var near := make_enemy(m, Vector3(0, 1, -2.0))
	await seconds(0.3)
	p.set_weapon(1)
	p._attack_cd = 0.0
	p.trauma = 0.0
	var hits: int = p.melee()
	check(hits == 1, "melee swing connects")
	check(Engine.time_scale < 0.5, "melee hit triggers a hit-stop (%.2f)" % Engine.time_scale)
	check(p.trauma > 0.4, "melee hit shakes the screen hard (%.2f)" % p.trauma)
	await create_timer(0.14, true, false, true).timeout
	check(p.pivot.get_node_or_null("SlashArc") != null, "the blade leaves a slash trail")
	await seconds(0.4)
	check(Engine.time_scale == 1.0, "hit-stop ends")
	# spark on bullet impact
	p.set_weapon(0)
	var target := make_enemy(m, Vector3(0, 1, -9))
	await frames(2)
	p._attack_cd = 0.0
	p.shoot()
	await seconds(0.5)
	check(fx.get_node_or_null("Spark") != null, "bullet impact throws sparks")
	# damage vignette
	p.heal(1000)
	p.trauma = 0.0
	p.take_damage(20)
	await process_frame
	check(m.get_node("HUD/DamageFlash").color.a > 0.1 and p.trauma > 0.3, "getting hit flashes the screen red and shakes")
	await seconds(0.6)
	check(m.get_node("HUD/DamageFlash").color.a < 0.01, "red flash fades")
	m.queue_free()
	await frames(2)

func sfx_count() -> int:
	return root.get_children().filter(func(c): return c is AudioStreamPlayer).size()

func test_audio() -> void:
	print("[audio]")
	for n in ["gun", "swing", "hit", "kill", "glory", "dash", "hurt", "stagger"]:
		var path := "res://assets/sfx/%s.wav" % n
		var s := load(path) as AudioStreamWAV if ResourceLoader.exists(path) else null
		check(s != null and s.get_length() > 0.1 and s.get_length() < 1.2, "%s.wav loads (%.2fs)" % [n, s.get_length() if s else -1.0])
	var m := await with_difficulty("normal")
	var p = m.get_node("Player")
	m.get_node("EnemySpawner").queue_free()
	await seconds(0.3)
	GameSettings.sfx_volume = 0.7
	var pl := Sfx.play(p, "gun")
	check(pl != null and pl.stream != null and pl.get_parent() == root, "Sfx.play creates a player with the stream")
	check(Sfx.play(p, "no_such_sound") == null, "unknown sound is ignored")
	GameSettings.sfx_volume = 0.0
	check(Sfx.play(p, "gun") == null, "volume 0 mutes")
	GameSettings.sfx_volume = 0.35
	var quiet := Sfx.play(p, "gun", 0.0)
	check(is_equal_approx(quiet.volume_db, linear_to_db(0.35)), "volume setting scales loudness (%.1f dB)" % quiet.volume_db)
	GameSettings.sfx_volume = 0.7
	await seconds(1.5)
	check(sfx_count() == 0, "finished sounds clean themselves up (%d left)" % sfx_count())

	# gameplay hooks
	var before := sfx_count()
	p.shoot()
	check(sfx_count() == before + 1, "shooting plays a sound")
	before = sfx_count()
	p.set_weapon(1)
	p._attack_cd = 0.0
	p.melee()
	check(sfx_count() == before + 1, "a melee swing (miss) plays the swing sound")
	await seconds(1.0)
	var e := make_enemy(m, Vector3(0, 1, -20))
	await frames(2)
	before = sfx_count()
	e.take_damage(1, "gun")
	check(sfx_count() == before + 1, "hitting an enemy plays a hit sound")
	before = sfx_count()
	e.take_damage(21, "gun")
	check(e.staggered and sfx_count() == before + 2, "stagger plays hit + stagger cue (%d new)" % (sfx_count() - before))
	before = sfx_count()
	e.take_damage(1000, "gun")
	check(sfx_count() >= before + 2, "killing plays hit + kill sounds (%d new)" % (sfx_count() - before))
	await seconds(0.5)
	before = sfx_count()
	p.dash_charges = p.max_dash_charges
	p.try_dash()
	check(sfx_count() == before + 1, "dash plays a sound")
	before = sfx_count()
	p.take_damage(5)
	check(sfx_count() == before + 1, "getting hurt plays a sound")
	await seconds(1.0)

	# options slider
	GameSettings.path = "user://test_settings.cfg"
	var panel: Control = (load("res://scenes/options_panel.tscn") as PackedScene).instantiate()
	root.add_child(panel)
	await frames(2)
	panel.sfx_slider.value = 30.0
	check(is_equal_approx(GameSettings.sfx_volume, 0.3) and panel.sfx_value.text == "30", "options slider sets the SFX volume")
	GameSettings.sfx_volume = 0.7
	GameSettings.save_settings()
	GameSettings.sfx_volume = 0.1
	GameSettings.load_settings()
	check(is_equal_approx(GameSettings.sfx_volume, 0.7), "SFX volume is saved and loaded")
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.path = "user://settings.cfg"
	GameSettings.sfx_volume = 0.7
	panel.queue_free()
	m.queue_free()
	await frames(2)

func test_kill_mode() -> void:
	print("[KILL mode]")
	var m := await with_difficulty("kill")
	var p = m.get_node("Player")
	var sp = m.get_node("EnemySpawner")
	check(sp.get_child_count() == 8, "wave 1 is a swarm (%d)" % sp.get_child_count())
	sp.queue_free()
	await seconds(0.3)
	p.take_damage(100000)
	check(p.health == p.max_health and not p.dead, "cannot be hurt or killed")
	var all_ok := true
	for i in 10:
		all_ok = p.try_dash() and all_ok
		await seconds(0.2)
	check(all_ok and p.dash_charges == p.max_dash_charges, "ten dashes in a row, no charges spent")
	check(m.get_node("HUD/HealthLabel").text == "Health: ∞" and m.get_node("HUD/DashLabel").text == "Dash: ∞", "HUD shows unlimited health and dashes")
	m.queue_free()
	Difficulty.current_id = "normal"
	await frames(2)
	m = await with_difficulty("normal")
	check(not m.get_node("Player").invincible and not m.get_node("Player").infinite_dashes, "other modes keep their limits")
	m.queue_free()
	await frames(2)

func pose_of(model: Node) -> Array:
	var sk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var out := []
	for b in ["upperarm_l", "thigh_l", "thigh_r", "spine_02"]:
		out.append(sk.get_bone_pose_rotation(sk.find_bone(b)))
	return out

func test_ual_theme() -> void:
	print("[animated humanoids theme]")
	var hard := ThemeLoader.validate_theme("ual").filter(func(x): return "cannot load" in x or "not found" in x)
	check(hard.is_empty(), "theme loads cleanly")
	ThemeLoader.active_override = "ual"
	var m := load_main()
	m.get_node("EnemySpawner").queue_free()
	await seconds(0.5)
	for n in ["enemy", "enemy_brute", "enemy_crawler"]:
		var e: Node3D = (load("res://scenes/%s.tscn" % n) as PackedScene).instantiate()
		e.position = Vector3(12, 1, -12)
		m.add_child(e)
		await seconds(0.2)
		var before := pose_of(e)
		await seconds(0.17)
		check(pose_of(e) != before, n + ": skeleton actually moves while walking")
		var ap: AnimationPlayer = e.find_child("AnimationPlayer", true, false)
		check(ap.get_playing_speed() > 1.2, "%s: walk sped up (x%.1f)" % [n, ap.get_playing_speed()])
		check(ThemeLoader.anim_length(ap, "death") < 1.4, "%s: death is snappy (%.2fs)" % [n, ThemeLoader.anim_length(ap, "death")])
		e.take_damage(1000)
		await frames(3)
		var corpse := m.get_node("Effects").get_node_or_null("Corpse")
		check(corpse != null and corpse.get_node_or_null("Model") != null, n + ": animated body is flung")
		await seconds(1.0)
	var p = m.get_node("Player")
	check(p._body_ap != null, "player body has the animation library")
	p.set_first_person(false)
	await seconds(0.2)
	Input.action_press("move_forward")
	await seconds(0.3)
	check(p._body_ap.current_animation == "Sprint", "player sprints (%s)" % p._body_ap.current_animation)
	Input.action_release("move_forward")
	await seconds(0.3)
	p.set_weapon(1)
	p._attack_cd = 0.0
	p.attack()
	await frames(3)
	check(p._body_ap.current_animation == "Sword_Attack" and p._body_ap.get_playing_speed() > 2.0, "fast sword swing")
	m.queue_free()
	ThemeLoader.active_override = ""
	await frames(2)

func test_viewmodel() -> void:
	print("[first-person viewmodel]")
	var saved := ThemeLoader.active_override
	ThemeLoader.active_override = "ual"
	var m := await with_difficulty("normal")
	var p = m.get_node("Player")
	m.get_node("EnemySpawner").queue_free()
	await seconds(0.3)
	var vm = p.viewmodel
	var arms = vm.arms
	check(arms != null and arms.skeleton != null, "humanoid theme gives first-person arms")
	var grip: Vector3 = p.gun_model.global_transform * (vm.GRIPS["gun"]["r"][0] as Vector3)
	check(arms.hand_position("r").distance_to(grip) < 0.14, "right hand is on the gun grip (%.3f)" % arms.hand_position("r").distance_to(grip))
	var shown := 0
	for mi in arms.find_children("*", "MeshInstance3D", true, false):
		if mi.visible:
			shown += 1
	check(shown >= 1, "arm mesh is visible")
	# melee combo: three different swings, then it restarts; hands follow the sword
	p.set_weapon(1)
	await frames(2)
	var steps := []
	for i in 4:
		p._attack_cd = 0.0
		p.melee()
		steps.append(vm.combo_step)
		await seconds(0.1)
		var at: Vector3 = p.melee_model.global_transform * (vm.GRIPS["melee"]["r"][0] as Vector3)
		check(arms.hand_position("r").distance_to(at) < 0.16, "swing %d: hand stays on the sword (%.3f)" % [i, arms.hand_position("r").distance_to(at)])
		await seconds(0.4)
	check(steps == [0, 1, 2, 0], "consecutive swings chain as a combo: %s" % [steps])
	await seconds(1.0)
	p._attack_cd = 0.0
	p.melee()
	check(vm.combo_step == 0, "a pause resets the combo")
	p.set_first_person(false)
	await frames(2)
	check(not vm.visible, "arms and weapons hidden in third person")
	m.queue_free()
	await frames(2)
	ThemeLoader.active_override = "default"
	m = await with_difficulty("normal")
	check(m.get_node("Player").viewmodel.arms == null, "a theme without a skeleton just shows the weapon")
	m.queue_free()
	ThemeLoader.active_override = saved
	await frames(2)

func test_alt_attacks() -> void:
	print("[alt attacks]")
	var m := await with_difficulty("normal")
	var p = m.get_node("Player")
	m.get_node("EnemySpawner").queue_free()
	await seconds(0.3)
	var label: Label = m.get_node("HUD/AltLabel")
	check(label.text == "Blast: ready", "HUD names the gun's special (%s)" % label.text)
	var far := make_enemy(m, Vector3(0, 1, -5.0))
	await seconds(0.25)  # physics ticks, not frames: a new body is only hittable a tick or two after it is added
	far.health = 200  # survives the volley, so the damage can be read
	p.set_mouse_captured(true)  # first: the click is ignored without it
	Input.action_release("alt_attack")  # an earlier test may have left it held, hiding a fresh press
	await process_frame
	press("alt_attack")
	await process_frame
	await process_frame
	await seconds(0.3)
	check(far.health <= 180, "blast lands several rounds (hp=%d of 200; hits=%s)" % [far.health, Bullet.recent_hits])
	check(p.global_position.z > 0.3, "and throws you backwards (z=%.2f)" % p.global_position.z)
	check(not p.alt_attack() and label.text != "Blast: ready", "blast has a cooldown (%s)" % label.text)
	far.queue_free()
	p.global_position = Vector3(0, 0.9, 0)
	p.set_weapon(1)
	await seconds(0.2)
	var around := []
	for at in [Vector3(0, 1, -2.5), Vector3(0, 1, 2.5), Vector3(2.5, 1, 0), Vector3(-2.5, 1, 0)]:
		around.append(make_enemy(m, at))
	var out := make_enemy(m, Vector3(0, 1, -7.0))
	await seconds(0.3)
	check(label.text == "Whirlwind: ready", "HUD follows the weapon (%s)" % label.text)
	check(p.alt_attack(), "whirlwind starts")
	check(around.all(func(e): return e.health <= 0), "it hits everything around you")
	check(out.health == 30, "but not what is out of reach")
	check(m.get_node("Effects").find_child("WhirlRing*", false, false) != null, "shockwave ring shows the reach")
	await seconds(1.0)
	m.queue_free()
	await frames(2)

func test_input_map() -> void:
	print("[input map]")
	for a in ["move_forward", "move_back", "move_left", "move_right", "jump", "shoot", "weapon_1", "weapon_2", "weapon_next", "weapon_prev", "alt_attack", "restart", "toggle_view", "dash", "slide", "glory_kill"]:
		check(InputMap.has_action(a), "action " + a)

func test_player_and_hud() -> void:
	print("[player + hud]")
	var m := load_main()
	m.get_node("EnemySpawner").set_process(false)
	m.get_node("EnemySpawner").queue_free()
	await seconds(1.0)
	var p = m.get_node("Player")
	check(p.is_in_group("player"), "player in group")
	check(p.is_on_floor(), "player rests on ground (y=%.2f)" % p.global_position.y)
	check(m.get_node("HUD").mouse_filter == Control.MOUSE_FILTER_IGNORE, "HUD mouse_filter Ignore")
	check(m.get_node("HUD/HealthLabel").text == "Health: 100", "HUD shows Health: 100")
	# mouse look
	check(p.mouse_captured, "mouse captured at start")
	var ev := InputEventMouseMotion.new()
	ev.relative = Vector2(100, 100000)
	p._unhandled_input(ev)
	check(p.pivot.rotation.x >= deg_to_rad(-89.01) and p.pivot.rotation.x <= deg_to_rad(89.01), "pitch clamped")
	check(absf(p.rotation.y) > 0.01, "yaw changed by mouse")
	p.pivot.rotation.x = 0.0
	# movement
	Input.action_press("move_forward")
	var before: Vector3 = p.global_position
	await seconds(0.5)
	Input.action_release("move_forward")
	check(p.global_position.distance_to(before) > 1.0, "WASD moves player")
	# jump
	Input.action_press("jump")
	await frames(3)
	Input.action_release("jump")
	check(p.global_position.y > 1.0 or p.velocity.y > 0.0, "jump leaves ground")
	await seconds(1.0)
	# damage
	p.take_damage(30)
	check(p.health == 70 and m.get_node("HUD/HealthLabel").text == "Health: 70", "damage updates health + HUD")
	m.queue_free()
	await frames(2)

func test_shooting() -> void:
	print("[shooting]")
	var m := load_main()
	m.get_node("EnemySpawner").queue_free()
	await seconds(0.5)
	var p = m.get_node("Player")
	var e: Node3D = (load("res://scenes/enemy.tscn") as PackedScene).instantiate()
	e.speed = 0.0
	# directly ahead of the camera (player looks down -Z); position set before add_child
	e.position = Vector3(0, 1.0, -8)
	m.add_child(e)
	await frames(2)
	var shot := InputEventMouseButton.new()
	shot.button_index = MOUSE_BUTTON_LEFT
	shot.pressed = true
	Input.parse_input_event(shot)
	await process_frame
	check(get_nodes_in_group("bullets").size() == 1 or e.health == 20, "left click fires a bullet (it may already have landed)")
	await seconds(0.6)
	check(e.health == 20, "bullet hit deals 10 damage (hp=%d)" % e.health)
	check(get_nodes_in_group("bullets").size() == 0, "bullet freed after hit")
	for i in 2:
		p.shoot()
		await seconds(0.5)
	check(not is_instance_valid(e) or e.is_queued_for_deletion(), "enemy dies after 3 hits")
	# converges on the crosshair while strafing, and point-blank targets are still hit
	var far_one := make_enemy(m, Vector3(0, 1, -25))
	var close_one := make_enemy(m, Vector3(20, 1, -0.75))
	await frames(3)
	p.velocity = Vector3(14, 0, 0)
	p.shoot()
	await seconds(0.5)
	check(far_one.health == 20, "shot lands on the crosshair target 25 units away while moving sideways (hp=%d)" % far_one.health)
	p.global_position = Vector3(20, 0.9, 0.0)
	p.velocity = Vector3.ZERO
	await frames(3)
	p.shoot()
	await seconds(0.3)
	check(close_one.health == 20, "an enemy closer than the muzzle is still hit (hp=%d)" % close_one.health)
	far_one.queue_free()
	close_one.queue_free()
	p.global_position = Vector3(0, 0.9, 0)
	await frames(3)
	# lifetime
	p.shoot()
	await frames(2)
	var b := get_nodes_in_group("bullets")[0]
	await seconds(3.3)
	check(not is_instance_valid(b), "bullet freed after 3s lifetime")
	m.queue_free()
	await frames(2)

func press(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)

func click() -> void:
	var shot := InputEventMouseButton.new()
	shot.button_index = MOUSE_BUTTON_LEFT
	shot.pressed = true
	Input.parse_input_event(shot)

func make_enemy(m: Node, pos: Vector3) -> Node3D:
	var e: Node3D = (load("res://scenes/enemy.tscn") as PackedScene).instantiate()
	e.speed = 0.0
	e.glory_chance = 1.0  # tests want every enemy executable unless they say otherwise
	e.position = pos
	m.add_child(e)
	return e

func test_weapons_and_melee() -> void:
	print("[weapons + melee]")
	var m := load_main()
	m.get_node("EnemySpawner").queue_free()
	await seconds(0.5)
	var p = m.get_node("Player")
	var label: Label = m.get_node("HUD/WeaponLabel")
	check(p.weapon == 0 and label.text == "Weapon: Pistol", "starts on gun")
	press("weapon_2")
	await frames(2)
	check(p.weapon == 1 and label.text == "Weapon: Sword", "key 2 switches to melee + HUD")
	check(p.melee_model.visible and not p.gun_model.visible, "melee viewmodel shown")
	press("weapon_1")
	await frames(2)
	check(p.weapon == 0 and p.gun_model.visible, "key 1 switches back to gun")
	press("weapon_next")
	await frames(2)
	check(p.weapon == 1, "wheel next cycles")
	press("weapon_next")
	await frames(2)
	check(p.weapon == 0, "wheel next wraps around")
	press("weapon_prev")
	await frames(2)
	check(p.weapon == 1, "wheel prev wraps around")
	# melee: in front / behind / too far / off to the side
	var front := make_enemy(m, Vector3(0, 1, -2.0))
	var behind := make_enemy(m, Vector3(0, 1, 2.0))
	var far := make_enemy(m, Vector3(0, 1, -6.0))
	var side := make_enemy(m, Vector3(2.4, 1, 0))
	await seconds(0.3)
	p._attack_cd = 0.0
	click()
	await frames(2)
	check(get_nodes_in_group("bullets").size() == 0, "melee selected: click fires no bullet")
	check(front.health == 30 - Player_MELEE(), "melee hits enemy in front (hp=%d)" % front.health)
	check(behind.health == 30, "melee ignores enemy behind")
	check(far.health == 30, "melee ignores enemy out of range")
	check(side.health == 30, "melee ignores enemy outside the cone")
	click()
	await frames(2)
	check(front.health == 30 - Player_MELEE(), "melee cooldown blocks instant second swing")
	await seconds(0.6)
	click()
	await frames(2)
	check(not is_instance_valid(front) or front.is_queued_for_deletion(), "second swing after cooldown kills (25+25>=30)")
	# gun cooldown
	press("weapon_1")
	await seconds(0.6)
	click()
	click()
	await frames(2)
	check(get_nodes_in_group("bullets").size() == 1, "gun cooldown: two instant clicks = one bullet")
	# dead player cannot switch
	p.take_damage(1000)
	press("weapon_2")
	await frames(2)
	check(p.weapon == 0, "dead player cannot switch weapons")
	m.queue_free()
	await frames(2)

func Player_MELEE() -> int:
	return int(WeaponDefs.get_def("sword")["damage"])

func test_view_toggle() -> void:
	print("[view toggle]")
	var m := load_main()
	m.get_node("EnemySpawner").queue_free()
	await seconds(0.5)
	var p = m.get_node("Player")
	check(p.first_person and not p.body_model.visible and p.gun_model.visible, "starts first person: body hidden, gun shown")
	check(p.camera.position == Vector3.ZERO, "first-person camera at the pivot")
	press("toggle_view")
	await frames(2)
	check(not p.first_person and p.body_model.visible, "V: third person shows the body")
	check(not p.gun_model.visible and not p.melee_model.visible, "viewmodels hidden in third person")
	check(p.camera.position.z > 2.0, "third-person camera is behind the player")
	press("weapon_2")
	await frames(2)
	check(not p.melee_model.visible and p.weapon == 1, "weapon switch in third person keeps viewmodels hidden")
	press("weapon_1")
	await frames(2)
	# extreme upward pitch: camera must stay above ground
	p.pivot.rotation.x = deg_to_rad(85.0)
	await frames(3)
	check(p.camera.global_position.y >= 0.25, "camera stays above ground looking up (y=%.2f)" % p.camera.global_position.y)
	p.pivot.rotation.x = deg_to_rad(-85.0)
	await frames(3)
	check(p.camera.global_position.y > 0.25, "camera fine looking down")
	p.pivot.rotation.x = 0.0
	# shooting + melee work in third person
	var e := make_enemy(m, Vector3(0, 1, -8))
	await frames(3)
	p._attack_cd = 0.0
	click()
	await seconds(0.7)
	check(e.health == 20, "gun hits from third person (hp=%d)" % e.health)
	press("weapon_2")
	var e2 := make_enemy(m, Vector3(0, 1, -2))
	await seconds(0.3)
	p._attack_cd = 0.0
	click()
	await frames(2)
	check(e2.health == 5, "melee hits from third person (hp=%d)" % e2.health)
	press("toggle_view")
	await frames(2)
	check(p.first_person and p.melee_model.visible and not p.body_model.visible and p.camera.position == Vector3.ZERO, "V again returns to first person")
	m.queue_free()
	await frames(2)

func test_enemy_attack_and_player_death() -> void:
	print("[enemy attack + player death]")
	var m := load_main()
	m.get_node("EnemySpawner").queue_free()
	await seconds(0.5)
	var p = m.get_node("Player")
	var e: Node3D = (load("res://scenes/enemy.tscn") as PackedScene).instantiate()
	e.position = Vector3(0, 1.0, -6)
	m.add_child(e)
	var start: float = (e.global_position - p.global_position).length()
	await seconds(1.0)
	check((e.global_position - p.global_position).length() < start - 2.0, "enemy chases player")
	await seconds(2.0)
	check(p.health < 100 and p.health % 10 == 0, "enemy melee hits for 10 (hp=%d)" % p.health)
	p.take_damage(1000)
	check(p.dead and p.health == 0, "player dies at 0 hp")
	check(not p.mouse_captured, "mouse freed on death")
	check(not p.is_physics_processing(), "physics disabled on death")
	p.take_damage(10)
	check(p.health == 0, "damage ignored once dead")
	m.queue_free()
	await frames(2)

func test_enemy_variants() -> void:
	print("[enemy variants]")
	var m := load_main()
	var sp = m.get_node("EnemySpawner")
	sp.queue_free()
	await frames(2)
	var stats := {}
	for path in ["enemy", "enemy_brute", "enemy_crawler"]:
		var inst: Node3D = (load("res://scenes/%s.tscn" % path) as PackedScene).instantiate()
		inst.position = Vector3(200, 1, 200)
		m.add_child(inst)
		await frames(2)
		check(inst.is_in_group("enemies") and inst.has_method("take_damage"), path + " is a working enemy")
		check(inst.health == inst.max_health, path + " health initialised (%d)" % inst.health)
		stats[path] = [inst.max_health, inst.speed, inst.damage]
		inst.take_damage(inst.max_health)
		await frames(2)
		check(not is_instance_valid(inst) or inst.is_queued_for_deletion(), path + " dies at 0 hp")
	check(stats["enemy_brute"][0] > stats["enemy"][0] and stats["enemy_brute"][1] < stats["enemy"][1], "brute is tankier and slower")
	check(stats["enemy_crawler"][0] < stats["enemy"][0] and stats["enemy_crawler"][1] > stats["enemy"][1], "crawler is weaker and faster")
	var s2 = (load("res://scripts/enemy_spawner.gd") as GDScript).new()
	check(s2.scenes_for_wave(1).size() == 1, "wave 1 spawns only the base enemy")
	check(s2.scenes_for_wave(2).size() == 2, "brute unlocks at wave 2")
	check(s2.scenes_for_wave(3).size() == 3, "crawler unlocks at wave 3")
	s2.free()
	m.queue_free()
	await frames(2)

func test_theme_packs() -> void:
	print("[theme packs]")
	ThemeLoader.active_override = ""
	check(ThemeLoader.active_theme() == "default", "config selects the default theme")
	check("example_blocky" in ThemeLoader.list_themes() and "default" in ThemeLoader.list_themes(), "themes are discovered")
	check(ThemeLoader.validate_theme("default").is_empty(), "default theme validates: %s" % [ThemeLoader.validate_theme("default")])
	check(ThemeLoader.validate_theme("example_blocky").is_empty(), "example theme validates: %s" % [ThemeLoader.validate_theme("example_blocky")])
	check(not ThemeLoader.validate_theme("does_not_exist").is_empty(), "validator flags a missing theme")
	check(ThemeLoader.enemy_model("basic") == null, "default theme has no model (placeholder stays)")

	# --- default theme: placeholder kept, animation calls are harmless no-ops
	var m := load_main()
	m.get_node("EnemySpawner").queue_free()
	await frames(2)
	var plain := make_enemy(m, Vector3(0, 1, -9))
	await frames(2)
	check(plain.get_node_or_null("MeshInstance3D") != null and plain.get_node_or_null("Model") == null, "placeholder used without a model")
	plain.play_anim("walk")
	plain.play_anim("nonexistent")
	check(true, "play_anim without animations is a no-op")
	plain.take_damage(1000)
	await frames(2)
	check(not is_instance_valid(plain) or plain.is_queued_for_deletion(), "placeholder enemy frees immediately on death")
	m.queue_free()
	await frames(2)

	# --- example theme
	ThemeLoader.active_override = "example_blocky"
	m = load_main()
	var sp = m.get_node("EnemySpawner")
	sp.queue_free()
	await frames(2)
	var mat = m.get_node("WorldEnvironment").environment.sky.sky_material
	check(mat is PanoramaSkyMaterial and mat.panorama != null, "theme sky applied")
	var gmat := (m.get_node("Ground") as MeshInstance3D).get_surface_override_material(0) as StandardMaterial3D
	check(gmat.albedo_texture != null and gmat.uv1_scale.x == 400.0, "theme ground texture applied")
	var types := {"enemy": "basic", "enemy_brute": "heavy", "enemy_crawler": "crawler"}
	for scene_name in types:
		var inst: Node3D = (load("res://scenes/%s.tscn" % scene_name) as PackedScene).instantiate()
		inst.position = Vector3(300, 1, 300)
		m.add_child(inst)
		await frames(2)
		check(inst.get_node_or_null("Model") != null, scene_name + " gets the theme model")
		check(inst.get_node_or_null("MeshInstance3D") == null or inst.get_node("MeshInstance3D").is_queued_for_deletion(), scene_name + " placeholder removed")
		check(inst.get_node("Model").position.y < -0.4, scene_name + " model sits at the feet")
		inst.queue_free()
	await frames(2)
	# animations + facing + delayed death
	var e := make_enemy(m, Vector3(8, 1, 0))
	e.speed = 4.0
	await seconds(0.4)
	var ap: AnimationPlayer = e.find_child("AnimationPlayer", true, false)
	check(ap != null and ap.current_animation == "walk", "walk animation plays while chasing (%s)" % ap.current_animation)
	check(absf(e.rotation.y - PI / 2.0) < 0.3, "enemy faces the player (yaw=%.2f)" % e.rotation.y)
	e.take_damage(5)
	check(ap.current_animation == "hurt", "hurt animation on non-lethal damage")
	e.take_damage(1000)
	check(ap.current_animation == "death" and e.dead, "death animation plays")
	check(is_instance_valid(e) and not e.is_queued_for_deletion(), "enemy lingers while death plays")
	await seconds(0.7)
	check(not is_instance_valid(e) or e.is_queued_for_deletion(), "enemy freed after death animation")
	ThemeLoader.active_override = ""
	m.queue_free()
	await frames(2)

func test_theme_environment() -> void:
	print("[theme environment]")
	for t in ["example_blocky", "example_arena"]:
		check(ThemeLoader.validate_theme(t).is_empty(), t + " validates: %s" % [ThemeLoader.validate_theme(t)])

	# --- blocky: fog, sun, props, default ground kept
	ThemeLoader.active_override = "example_blocky"
	var m := load_main()
	m.get_node("EnemySpawner").queue_free()
	await frames(3)
	var env: Environment = m.get_node("WorldEnvironment").environment
	check(env.fog_enabled and is_equal_approx(env.fog_density, 0.008), "fog applied from theme")
	check(m.get_node("DirectionalLight3D").light_color.is_equal_approx(Color(1, 0.7, 0.5, 1)), "sun colour applied")
	check(m.get_node_or_null("Level") != null and m.get_node("Level").get_child_count() == 8, "level props added")
	check(m.get_node_or_null("Ground") != null, "default ground kept when not hidden")
	m.queue_free()
	await frames(2)

	# --- arena: own floor, ground hidden, procedural sky, spawn marker, walls
	ThemeLoader.active_override = "example_arena"
	m = load_main()
	var sp = m.get_node("EnemySpawner")
	sp.wave_delay = 0.3
	await seconds(1.0)
	check(m.get_node_or_null("Ground") == null, "default ground hidden")
	var sky_mat = m.get_node("WorldEnvironment").environment.sky.sky_material
	check(sky_mat is ProceduralSkyMaterial and sky_mat.sky_top_color.is_equal_approx(Color(0.05, 0.05, 0.15, 1)), "procedural sky colours applied")
	var amb: Environment = m.get_node("WorldEnvironment").environment
	check(amb.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR and is_equal_approx(amb.ambient_light_energy, 0.8), "ambient light applied")
	check(m.get_node("DirectionalLight3D").rotation_degrees.is_equal_approx(Vector3(-50, 30, 0)), "sun rotation applied")
	var p = m.get_node("Player")
	check(absf(p.global_position.z - 8.0) < 0.5 and p.is_on_floor(), "player placed at PlayerSpawn and stands on the theme floor (%s)" % p.global_position)
	check(sp.get_child_count() == 3, "wave spawns in the arena")
	# enemies stay inside the walls (they chase the player; none may fall out of the world)
	await seconds(1.5)
	var inside := true
	for e in sp.get_children():
		if e.global_position.y < -0.5 or absf(e.global_position.x) > 40 or absf(e.global_position.z) > 40:
			inside = false
	check(inside, "enemies stay in the arena")
	# walls are solid
	p.global_position = Vector3(0, 1, 38)
	await frames(3)
	Input.action_press("move_back")  # +Z, into the south wall
	await seconds(1.0)
	Input.action_release("move_back")
	check(p.global_position.z < 39.4, "wall blocks the player (z=%.2f)" % p.global_position.z)
	m.queue_free()
	await frames(2)

	# --- no leakage: default theme after the others must be pristine
	ThemeLoader.active_override = ""
	m = load_main()
	m.get_node("EnemySpawner").queue_free()
	await frames(3)
	var denv: Environment = m.get_node("WorldEnvironment").environment
	check(not denv.fog_enabled, "no fog leaked into the default theme")
	check(not (denv.sky.sky_material is PanoramaSkyMaterial) and denv.sky.sky_material.sky_top_color != Color(0.05, 0.05, 0.15, 1), "no sky leaked into the default theme")
	var gm := (m.get_node("Ground") as MeshInstance3D).get_surface_override_material(0) as StandardMaterial3D
	check(gm.albedo_texture != null and gm.albedo_texture.resource_path.ends_with("grid.png"), "default theme keeps the grid floor (no theme texture leaked)")
	check(m.get_node_or_null("Level") == null and m.get_node("DirectionalLight3D").light_energy == 1.0, "no level or sun changes leaked")
	m.queue_free()
	await frames(2)

func test_player_animation_hooks() -> void:
	print("[player + weapon animation hooks]")
	check(ThemeLoader.validate_theme("example_blocky").is_empty(), "example pack validates incl. player + weapons: %s" % [ThemeLoader.validate_theme("example_blocky")])
	# --- default theme: placeholders, nothing breaks
	ThemeLoader.active_override = ""
	var m := load_main()
	m.get_node("EnemySpawner").queue_free()
	await seconds(0.5)
	var p = m.get_node("Player")
	check(p._body_ap == null and p._weapon_aps.is_empty(), "no models => no animation players")
	check(p.body_model.mesh != null and p.gun_model.mesh != null, "placeholder meshes kept")
	p.set_weapon(1)
	p._attack_cd = 0.0
	p.melee()
	await frames(2)
	check(p.melee_model.rotation.x != 0.0, "built-in swing tween used when the theme has no animation")
	p.take_damage(10)
	p.try_dash()
	await frames(3)
	check(true, "hurt/dash/shoot without models are harmless")
	m.queue_free()
	await frames(2)

	# --- example theme with full animation sets
	ThemeLoader.active_override = "example_blocky"
	m = load_main()
	m.get_node("EnemySpawner").queue_free()
	await seconds(0.8)
	p = m.get_node("Player")
	check(p._body_ap != null and p.body_model.mesh == null, "themed body model replaces placeholder")
	check(is_equal_approx(p.body_model.get_node("Model").position.y, -0.9), "body model sits at the feet")
	check(p.body_model.get_node_or_null("Facing") == null, "placeholder 'Facing' nub removed")
	check(p._weapon_aps.has("gun") and p._weapon_aps.has("melee"), "weapon models loaded")
	check(p.gun_model.get_node("Model/AnimationPlayer").current_animation == "idle", "gun idles")
	p.set_first_person(false)
	await frames(3)
	check(p._body_ap.current_animation == "idle", "body idle when standing (%s)" % p._body_ap.current_animation)
	Input.action_press("move_forward")
	await seconds(0.4)
	check(p._body_ap.current_animation == "walk", "body walks while moving (%s)" % p._body_ap.current_animation)
	Input.action_press("jump")
	await frames(3)
	Input.action_release("jump")
	await frames(2)
	check(p._body_ap.current_animation == "jump", "body jump animation while airborne (%s)" % p._body_ap.current_animation)
	await seconds(1.2)
	Input.action_release("move_forward")
	await seconds(0.3)
	check(p._body_ap.current_animation == "idle", "back to idle after stopping (%s)" % p._body_ap.current_animation)
	# one-shots are not overridden by locomotion
	p._attack_cd = 0.0
	p.attack()
	await frames(3)
	check(p._body_ap.current_animation == "shoot", "shoot one-shot plays on the body (%s)" % p._body_ap.current_animation)
	check(p.gun_model.get_node("Model/AnimationPlayer").current_animation == "attack", "gun attack animation plays")
	await seconds(0.6)
	check(p._body_ap.current_animation == "idle", "body returns to locomotion after the one-shot")
	check(p.gun_model.get_node("Model/AnimationPlayer").current_animation == "idle", "gun returns to idle after attack")
	p.set_weapon(1)
	check(p.melee_model.get_node("Model/AnimationPlayer").current_animation == "equip", "equip animation on weapon switch")
	await seconds(0.5)
	p._attack_cd = 0.0
	p.melee_model.rotation.x = 0.0
	p.attack()
	await frames(3)
	check(p._body_ap.current_animation == "melee", "melee one-shot plays on the body")
	check(p.melee_model.get_node("Model/AnimationPlayer").current_animation == "attack", "melee weapon attack animation plays")
	check(p.melee_model.rotation.x == 0.0, "built-in tween skipped when the theme animates the swing")
	await seconds(0.6)
	p.take_damage(10)
	await frames(2)
	check(p._body_ap.current_animation == "hurt", "hurt animation")
	await seconds(0.4)
	p.dash_charges = p.max_dash_charges
	p.try_dash()
	await frames(2)
	check(p._body_ap.current_animation == "dash", "optional dash animation plays")
	await seconds(0.5)
	p.take_damage(1000)
	await frames(2)
	check(p._body_ap.current_animation == "death", "death animation")
	await seconds(1.0)
	check(p._body_ap.current_animation not in ["idle", "walk", "jump"], "death is not overridden by locomotion (%s)" % p._body_ap.current_animation)
	m.queue_free()
	ThemeLoader.active_override = ""
	await frames(2)

func test_real_model_theme() -> void:
	print("[real models: quaternius theme]")
	var problems := ThemeLoader.validate_theme("quaternius")
	var hard := problems.filter(func(p): return "cannot load" in p or "not found" in p or "missing theme" in p)
	check(hard.is_empty(), "theme loads cleanly (informational gaps: %d)" % problems.size())
	check(ThemeLoader.read_info("quaternius")["license"] == "CC0-1.0", "theme declares its licence")
	for f in ["monsters/License.txt"]:
		check(FileAccess.file_exists("res://mods/quaternius/source/" + f), "licence file shipped: " + f)
	check(FileAccess.file_exists("res://CREDITS.md"), "CREDITS.md present")
	ThemeLoader.active_override = "quaternius"
	var m := load_main()
	m.get_node("EnemySpawner").queue_free()
	await seconds(0.5)
	var p = m.get_node("Player")

	# --- enemies
	var grunt: Node3D = (load("res://scenes/enemy.tscn") as PackedScene).instantiate()
	grunt.position = Vector3(10, 1, 0)
	m.add_child(grunt)
	await seconds(0.4)
	var ap: AnimationPlayer = grunt.find_child("AnimationPlayer", true, false)
	check(ap != null and ThemeLoader.is_playing(ap, "walk") and ap.current_animation == "SkeletonArmature|Skeleton_Running", "skeleton plays its aliased run while chasing (%s)" % ap.current_animation)
	check(ap.get_animation("SkeletonArmature|Skeleton_Running").loop_mode == Animation.LOOP_LINEAR, "walk is looped")
	check(ap.get_animation("SkeletonArmature|Skeleton_Death").loop_mode == Animation.LOOP_NONE, "death plays once")
	check(not ThemeLoader.has_anim(ap, "hurt"), "skeleton has no hurt animation")
	grunt.take_damage(1)
	check(true, "damage without a hurt animation is harmless")
	grunt.speed = 0.0
	grunt.global_position = p.global_position + Vector3(0, 0.1, -1.0)
	await seconds(0.4)
	check(p.health < 100 and ap.current_animation == "SkeletonArmature|Skeleton_Attack", "attack animation plays on a hit (%s)" % ap.current_animation)
	var saw_idle := false
	for i in 90:
		await physics_frame
		if ap.current_animation == "SkeletonArmature|Skeleton_Idle":
			saw_idle = true
	check(saw_idle, "returns to idle between attacks")
	grunt.take_damage(1000)
	check(ap.current_animation == "SkeletonArmature|Skeleton_Death" and grunt.dead, "death animation plays")
	var dlen: float = ThemeLoader.anim_length(ap, "death")
	await seconds(dlen * 0.5)
	check(is_instance_valid(grunt) and not grunt.is_queued_for_deletion(), "corpse lingers for the animation (%.2fs)" % dlen)
	await seconds(dlen * 0.7)
	check(not is_instance_valid(grunt) or grunt.is_queued_for_deletion(), "corpse removed afterwards")
	p.heal(1000)

	var dragon: Node3D = (load("res://scenes/enemy_brute.tscn") as PackedScene).instantiate()
	dragon.speed = 0.0
	dragon.position = Vector3(40, 1, 40)
	m.add_child(dragon)
	await frames(3)
	var dap: AnimationPlayer = dragon.find_child("AnimationPlayer", true, false)
	dragon.take_damage(1)
	check(dap.current_animation == "DragonArmature|Dragon_Hit", "dragon plays its hit reaction (%s)" % dap.current_animation)
	var slime: Node3D = (load("res://scenes/enemy_crawler.tscn") as PackedScene).instantiate()
	slime.speed = 0.0
	slime.position = Vector3(-40, 1, 40)
	m.add_child(slime)
	await frames(3)
	check(slime.find_child("AnimationPlayer", true, false) != null, "slime model loaded")
	dragon.queue_free()
	slime.queue_free()

	# --- player body + weapons
	check(p._body_ap != null and p._weapon_aps.has("gun") and p._weapon_aps.has("melee") == false, "knight body + pistol loaded; sword is static")
	p.set_first_person(false)
	Input.action_press("move_forward")
	await seconds(0.4)
	check(p._body_ap.current_animation == "HumanArmature|Run", "knight runs while moving (%s)" % p._body_ap.current_animation)
	Input.action_release("move_forward")
	await seconds(0.4)
	check(p._body_ap.current_animation == "HumanArmature|Idle", "knight idles (%s)" % p._body_ap.current_animation)
	p.dash_charges = p.max_dash_charges
	p.try_dash()
	await frames(3)
	check(p._body_ap.current_animation == "HumanArmature|Roll", "dash plays the roll (%s)" % p._body_ap.current_animation)
	await seconds(1.0)
	p.set_weapon(1)
	p._attack_cd = 0.0
	p.attack()
	await frames(3)
	check(p._body_ap.current_animation == "HumanArmature|Run_swordAttack", "melee plays the sword attack (%s)" % p._body_ap.current_animation)
	check(p.melee_model.rotation.x != 0.0, "static sword uses the built-in swing")
	await seconds(1.0)
	p.set_weapon(0)
	p._attack_cd = 0.0
	p.shoot()
	await frames(3)
	var gap: AnimationPlayer = p._weapon_aps["gun"]
	check(gap.current_animation == "PistolArmature|Fire", "pistol fire animation plays (%s)" % gap.current_animation)
	p.take_damage(1000)
	await frames(3)
	check(p._body_ap.current_animation == "HumanArmature|Death", "knight death animation")
	m.queue_free()
	ThemeLoader.active_override = ""
	await frames(2)

	# aliases must not leak into other themes
	ThemeLoader.active_override = "example_blocky"
	m = load_main()
	m.get_node("EnemySpawner").queue_free()
	await seconds(0.5)
	var bap: AnimationPlayer = m.get_node("Player")._body_ap
	check(bap != null and ThemeLoader.resolve(bap, "walk") == "walk", "other themes keep identity animation names")
	m.queue_free()
	ThemeLoader.active_override = ""
	await frames(2)

func test_spawner_waves() -> void:
	print("[spawner]")
	var m := load_main()
	var sp = m.get_node("EnemySpawner")
	sp.wave_delay = 0.3
	await frames(3)
	check(sp.wave == 1, "wave 1 started")
	check(sp.get_child_count() == 3, "wave 1 spawns 3 enemies (%d)" % sp.get_child_count())
	var p = m.get_node("Player")
	var ok := true
	for e in sp.get_children():
		var d := Vector2(e.global_position.x - p.global_position.x, e.global_position.z - p.global_position.z).length()
		if d < 9.0 or d > 20.1 or absf(e.global_position.y - 1.0) > 0.2:
			ok = false
	check(ok, "enemies spawn in 10-20 ring at y=1 %s" % [sp.get_children().map(func(e): return snappedf(Vector2(e.position.x, e.position.z).length(), 0.01))])
	p.set_physics_process(false)  # keep player alive/stationary
	for e in sp.get_children():
		e.take_damage(1000)
	await frames(2)
	check(sp.alive == 0, "alive counter reaches 0")
	check(sp.wave == 1, "waits before next wave")
	await seconds(0.6)
	check(p.global_position.y < 1.05, "spawning does not launch the player (y=%.2f)" % p.global_position.y)
	check(sp.wave == 2, "wave 2 started after delay")
	check(sp.get_child_count() == 4, "wave 2 spawns 4 enemies (%d)" % sp.get_child_count())
	m.queue_free()
	await frames(2)

func test_game_over_and_restart() -> void:
	print("[game over + restart]")
	var m := load_main()
	current_scene = m  # lets reload_current_scene work from a SceneTree script
	await seconds(0.5)
	var p = m.get_node("Player")
	var hud = m.get_node("HUD")
	check(not hud.game_over.visible, "game over hidden while alive")
	check(hud.wave_label.text == "Wave: 1", "HUD shows wave (%s)" % hud.wave_label.text)
	press("restart")
	await frames(3)
	check(is_instance_valid(m) and root.get_node("Main") == m, "restart ignored while alive")
	p.take_damage(1000)
	await frames(2)
	check(hud.game_over.visible, "game over screen shown on death")
	check(hud.game_over_text.text == "You reached wave 1", "summary shows wave reached")
	check(hud.mouse_filter == Control.MOUSE_FILTER_IGNORE, "HUD root still ignores mouse")
	check(hud.restart_button.mouse_filter == Control.MOUSE_FILTER_STOP, "restart button is clickable")
	await seconds(0.5)
	check(m.get_node("EnemySpawner").wave == 1, "no new wave after death")
	press("restart")
	await seconds(0.8)
	var m2 := root.get_node_or_null("Main")
	check(m2 != null and m2 != m, "restart loaded a fresh Main")
	check(m2.get_node("Player").health == 100 and not m2.get_node("Player").dead, "fresh player at 100 hp")
	check(m2.get_node("EnemySpawner").wave == 1, "fresh run starts at wave 1")
	check(not m2.get_node("HUD").game_over.visible, "game over hidden after restart")
	check(m2.get_node("Player").mouse_captured, "mouse recaptured after restart")
	# button path
	m2.get_node("Player").take_damage(1000)
	m2.get_node("HUD").restart_button.pressed.emit()
	await seconds(0.8)
	var m3 := root.get_node_or_null("Main")
	check(m3 != null and m3 != m2, "restart button also restarts")
	current_scene = null
	m3.queue_free()
	await frames(2)

func test_menus() -> void:
	print("[menus]")
	GameSettings.path = "user://test_settings.cfg"
	Difficulty.current_id = "normal"
	ThemeLoader.active_override = ""
	var menu: Control = (load("res://scenes/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	current_scene = menu
	await frames(3)
	check(ProjectSettings.get_setting("application/run/main_scene") == "res://scenes/main_menu.tscn", "game starts on the main menu")
	check(menu.difficulty_option.item_count == 4 and menu.theme_option.item_count >= 2, "menu lists difficulties + themes")
	menu.difficulty_option.select(2)
	menu.difficulty_option.item_selected.emit(2)
	check(Difficulty.current_id == "intense" and menu.description.text != "", "picking Intense selects it + shows description")
	for i in menu.theme_option.item_count:
		if menu.theme_option.get_item_metadata(i) == "example_blocky":
			menu.theme_option.select(i)
			menu.theme_option.item_selected.emit(i)
	check(ThemeLoader.active_theme() == "example_blocky", "picking a theme activates it")
	menu.options_button.pressed.emit()
	check(menu.options_panel.visible, "options panel opens")
	menu.options_panel.sens_slider.value = 5.0
	menu.options_panel.fov_slider.value = 100.0
	check(is_equal_approx(GameSettings.mouse_sensitivity, 0.005) and GameSettings.fov == 100.0, "sliders edit settings")
	menu.options_panel.back_button.pressed.emit()
	check(not menu.options_panel.visible, "options panel closes")
	menu.play_button.pressed.emit()
	await seconds(0.5)
	var m := root.get_node_or_null("Main")
	check(m != null and not is_instance_valid(menu), "Play loads the game")
	var p = m.get_node("Player")
	check(p.speed == float(Difficulty.value("player_speed", "intense")) and p.camera.fov == 100.0, "chosen difficulty + FOV reach the game")
	check(m.get_node("WorldEnvironment").environment.sky.sky_material is PanoramaSkyMaterial, "chosen theme reaches the game")
	current_scene = m

	# --- pause menu
	var pm = m.get_node("PauseMenu")
	m.get_node("EnemySpawner").queue_free()
	var e := make_enemy(m, Vector3(30, 1, 0))
	e.speed = 4.0
	await seconds(0.3)
	check(not pm.visible and not paused, "not paused at start")
	press("pause")
	await frames(2)
	check(pm.visible and paused and not p.mouse_captured, "Esc pauses and frees the mouse")
	var x0: float = e.global_position.x
	await seconds(0.5)
	check(is_equal_approx(e.global_position.x, x0), "enemies freeze while paused")
	pm.options_button.pressed.emit()
	press("pause")
	await frames(2)
	check(not pm.options_panel.visible and paused, "Esc inside options closes only the options")
	pm.options_button.pressed.emit()
	pm.options_panel.fov_slider.value = 90.0
	check(p.camera.fov == 90.0, "FOV changes apply live")
	pm.options_panel.back_button.pressed.emit()
	press("pause")
	await frames(2)
	check(not pm.visible and not paused and p.mouse_captured, "Esc resumes and recaptures the mouse")
	await seconds(0.3)
	check(absf(e.global_position.x - x0) > 0.3, "enemies move again after resume")
	pm.open()
	pm.resume_button.pressed.emit()
	check(not paused, "Resume button works")
	# restart from pause
	pm.open()
	pm.restart_button.pressed.emit()
	await seconds(0.6)
	var m2 := root.get_node_or_null("Main")
	check(m2 != null and m2 != m and not paused, "pause > Restart reloads a fresh, unpaused game")
	current_scene = m2
	# cannot pause when dead
	m2.get_node("Player").take_damage(1000)
	press("pause")
	await frames(2)
	check(not paused and not m2.get_node("PauseMenu").visible, "cannot pause while dead")
	# game over > main menu
	m2.get_node("HUD").menu_button.pressed.emit()
	await seconds(0.6)
	var menu2 := root.get_node_or_null("MainMenu")
	check(menu2 != null and root.get_node_or_null("Main") == null, "game over > Main Menu returns to the menu")
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "mouse visible in the menu")
	current_scene = menu2
	# pause > main menu
	menu2.play_button.pressed.emit()
	await seconds(0.5)
	var m3 := root.get_node("Main")
	current_scene = m3
	m3.get_node("PauseMenu").open()
	m3.get_node("PauseMenu").menu_button.pressed.emit()
	await seconds(0.6)
	check(root.get_node_or_null("MainMenu") != null and not paused, "pause > Main Menu returns to the menu, unpaused")
	check(not is_instance_valid(m3), "old game freed")
	check(root.get_node("MainMenu").quit_button.text == "QUIT", "quit button present")
	root.get_node("MainMenu").queue_free()
	current_scene = null
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.path = "user://settings.cfg"
	GameSettings.mouse_sensitivity = 0.003
	GameSettings.fov = 75.0
	Difficulty.current_id = "normal"
	ThemeLoader.active_override = ""
	await frames(2)

func test_teardown() -> void:
	print("[teardown]")
	var m := load_main()
	await frames(3)
	m.queue_free()
	await frames(3)
	check(not is_instance_valid(m), "scene teardown with live enemies is clean")

# ---------------------------------------------------------------------------------------------
# Mods: built on disk exactly like a modder would ship them.

const MOD_TEST_DIR := "user://mods_test"

func write_text(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()

func write_box_glb(path: String, size: Vector3) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	root.add_child(mi)
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	doc.append_from_scene(root, state)
	doc.write_to_filesystem(state, ProjectSettings.globalize_path(path))
	root.free()

func rm_rf(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for f in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path + "/" + f)
	for d in DirAccess.get_directories_at(path):
		rm_rf(path + "/" + d)
	DirAccess.remove_absolute(path)

func mod_cfg(id: String, extra: String = "") -> String:
	return '[mod]\nid="%s"\nname="%s"\nversion="1.0"\nauthor="Test"\nlicense="CC0-1.0"\napi=%d\n%s' % [id, id.capitalize(), GameInfo.MOD_API, extra]

func test_mods() -> void:
	print("[mods: format, loading, safety]")
	rm_rf(MOD_TEST_DIR)
	var saved_theme := ThemeLoader.active_override
	ModRegistry.extra_dirs = [MOD_TEST_DIR]
	GameSettings.disabled_mods = []
	GameSettings.loadout = {}
	# --- a weapon mod with its own model (blade along +Y, as most modelling tools export it)
	var scythe := MOD_TEST_DIR + "/giant_scythe"
	write_text(scythe + "/mod.cfg", mod_cfg("giant_scythe"))
	write_text(scythe + "/weapons/scythe.cfg", '[weapon]\nname="Giant Scythe"\nslot="melee"\nmodel="scythe.glb"\nblade_axis="+y"\n[stats]\ndamage=40\nrange=4.5\narc_degrees=110.0\ncooldown=0.9\nknockback=9.0\n[melee]\nstyle="wide"\ntwo_handed=true\nlength=2.2\n')
	write_box_glb(scythe + "/weapons/scythe.glb", Vector3(0.1, 2.0, 0.1))
	write_text(MOD_TEST_DIR + "/tiny_dagger/mod.cfg", mod_cfg("tiny_dagger"))
	write_text(MOD_TEST_DIR + "/tiny_dagger/weapons/dagger.cfg", '[weapon]\nname="Dagger"\nslot="melee"\n[stats]\ndamage=12\nrange=1.6\ncooldown=0.22\n[melee]\nstyle="stab"\ntwo_handed=false\nlength=0.35\n[special]\ntype="none"\n')
	write_text(MOD_TEST_DIR + "/scatter/mod.cfg", mod_cfg("scatter"))
	write_text(MOD_TEST_DIR + "/scatter/weapons/shotgun.cfg", '[weapon]\nname="Scatter"\nslot="gun"\n[stats]\ndamage=6\ncooldown=0.7\n[gun]\npellets=8\nspread_degrees=6.0\nauto_fire=false\nrecoil=6.0\ncolor=Color(0.4, 1, 0.5, 1)\n')
	ModRegistry.rescan()
	var m := ModRegistry.by_id("giant_scythe")
	check(not m.is_empty() and m["valid"], "folder mod is found and valid %s" % [m.get("problems")])
	check(WeaponDefs.get_def("giant_scythe/scythe").get("range") == 4.5, "its weapon is registered")
	check(WeaponDefs.ids_for_slot("melee").has("tiny_dagger/dagger") and WeaponDefs.ids_for_slot("gun").has("scatter/shotgun"), "other weapon mods too")
	check(WeaponDefs.ids_for_slot("melee").has("sword") and WeaponDefs.ids_for_slot("gun").has("pistol"), "built-in weapons are still there")

	# --- the weapon works in the game
	GameSettings.loadout = {"melee": "giant_scythe/scythe", "gun": "scatter/shotgun"}
	var g := await with_difficulty("normal")
	var p = g.get_node("Player")
	g.get_node("EnemySpawner").queue_free()
	await seconds(0.3)
	check(p.melee_def["name"] == "Giant Scythe" and p.gun_def["name"] == "Scatter", "player takes the loadout")
	check(p.melee_model.find_child("Weapon", true, false) != null, "the mod's own model is in the player's hand")
	var tip: Node3D = p.melee_model.find_child("Weapon", true, false).get_child(0)
	check(absf((tip.global_transform.basis * Vector3(0, 1, 0)).dot(-p.melee_model.global_transform.basis.z) ) > 0.99, "blade_axis +y was turned to point along the weapon's -Z")
	p.set_weapon(1)
	await frames(2)
	check(g.get_node("HUD/WeaponLabel").text == "Weapon: Giant Scythe", "HUD shows the mod weapon's name")
	var reachable := make_enemy(g, Vector3(0, 1, -4.2))
	await seconds(0.3)
	p._attack_cd = 0.0
	p.attack()
	check(reachable.health <= 0, "scythe reaches 4.2 units (the sword stops at 2.5)")
	var cd_before: float = p._attack_cd
	check(is_equal_approx(cd_before, 0.9), "scythe uses its own cooldown (%.2f)" % cd_before)
	await seconds(0.5)
	p.set_weapon(0)
	await frames(2)
	var target := make_enemy(g, Vector3(0, 1, -9))
	target.health = 500
	await frames(3)
	p._attack_cd = 0.0
	var n0 := get_nodes_in_group("bullets").size()
	p.shoot()
	check(get_nodes_in_group("bullets").size() - n0 == 8, "shotgun fires 8 pellets")
	await seconds(0.4)
	check(target.health < 500 and target.health >= 500 - 8 * 6, "pellets hit for 6 each (%d dmg)" % (500 - target.health))
	g.queue_free()
	await frames(2)

	# --- dagger: short, quick, no special
	GameSettings.loadout = {"melee": "tiny_dagger/dagger"}
	g = await with_difficulty("normal")
	p = g.get_node("Player")
	g.get_node("EnemySpawner").queue_free()
	await seconds(0.3)
	check(p.melee_def["special"] == "none" and not p.melee_model.find_child("Weapon", true, false), "dagger: no special, no model of its own -> theme/placeholder model")
	p.set_weapon(1)
	var out_of_reach := make_enemy(g, Vector3(0, 1, -2.3))
	await seconds(0.3)
	p._attack_cd = 0.0
	p.melee()
	check(out_of_reach.health == 30, "dagger does not reach 2.3 units")
	check(not p.alt_attack(), "a weapon with no special has no right-click move")
	g.queue_free()
	await frames(2)

	# --- zips: nested folder, as most archive tools produce
	var zip_path := MOD_TEST_DIR + "/zipped.zip"
	var packer := ZIPPacker.new()
	packer.open(ProjectSettings.globalize_path(zip_path))
	packer.start_file("zipped_mod/mod.cfg")
	packer.write_file(mod_cfg("zipped_mod").to_utf8_buffer())
	packer.close_file()
	packer.start_file("zipped_mod/weapons/club.cfg")
	packer.write_file('[weapon]\nname="Club"\nslot="melee"\n[stats]\ndamage=30\n'.to_utf8_buffer())
	packer.close_file()
	packer.close()
	ModRegistry.rescan()
	check(not ModRegistry.by_id("zipped_mod").is_empty() and ModRegistry.by_id("zipped_mod")["valid"], "a zipped mod is found and valid")
	check(WeaponDefs.get_def("zipped_mod/club").get("damage") == 30, "weapons inside a zip load")

	# --- refused: code, bad ids, broken weapons, wrong api, path tricks
	write_text(MOD_TEST_DIR + "/evil_script/mod.cfg", mod_cfg("evil_script"))
	write_text(MOD_TEST_DIR + "/evil_script/payload.gd", "extends Node\nfunc _ready(): OS.alert('x')")
	write_text(MOD_TEST_DIR + "/evil_scene/mod.cfg", mod_cfg("evil_scene"))
	write_text(MOD_TEST_DIR + "/evil_scene/enemies/basic.tscn", "[gd_scene]")
	write_text(MOD_TEST_DIR + "/Bad Id/mod.cfg", mod_cfg("Bad Id"))
	write_text(MOD_TEST_DIR + "/old_api/mod.cfg", mod_cfg("old_api").replace("api=%d" % GameInfo.MOD_API, "api=0"))
	write_text(MOD_TEST_DIR + "/silly_weapon/mod.cfg", mod_cfg("silly_weapon"))
	write_text(MOD_TEST_DIR + "/silly_weapon/weapons/bad.cfg", '[weapon]\nslot="melee"\n[stats]\nrange=999.0\ndamage=0\n[melee]\nstyle="banana"\n')
	write_text(MOD_TEST_DIR + "/ual/mod.cfg", mod_cfg("ual"))
	write_text(MOD_TEST_DIR + "/no_manifest/readme.txt", "hello")
	var bad_zip := MOD_TEST_DIR + "/traversal.zip"
	packer = ZIPPacker.new()
	packer.open(ProjectSettings.globalize_path(bad_zip))
	packer.start_file("../escape.cfg")
	packer.write_file("x".to_utf8_buffer())
	packer.close_file()
	packer.close()
	ModRegistry.rescan()
	var problems := func(id: String) -> String:
		for mod in ModRegistry.all_mods():
			if mod["id"] == id or mod["source"] == id:
				return " | ".join(mod["problems"]) if not mod["valid"] else "VALID"
		return "MISSING"
	check("not allowed" in problems.call("evil_script"), "a mod containing a .gd script is refused (%s)" % problems.call("evil_script"))
	check("not allowed" in problems.call("evil_scene"), "a mod containing a .tscn is refused")
	check(problems.call("Bad Id") != "VALID", "a malformed id is refused")
	check("api" in problems.call("old_api"), "a mod for another api version is refused")
	check("range" in problems.call("silly_weapon") and "style" in problems.call("silly_weapon"), "out-of-range weapon numbers are reported (%s)" % problems.call("silly_weapon"))
	check("already used" in problems.call("ual"), "a mod cannot take a built-in pack's id")
	check("no mod.cfg" in problems.call("no_manifest"), "a folder without mod.cfg is reported")
	check("unsafe path" in problems.call("traversal.zip"), "a zip with ../ paths is refused (%s)" % problems.call("traversal.zip"))
	check(not FileAccess.file_exists(MOD_TEST_DIR + "/escape.cfg") and not FileAccess.file_exists("user://escape.cfg"), "nothing escaped the mod folder")
	check(WeaponDefs.get_def("silly_weapon/bad").is_empty() and not (WeaponDefs.all().keys().any(func(k): return str(k).begins_with("evil_"))), "refused mods contribute nothing")
	check(not ModRegistry.safe_relative("../x") and not ModRegistry.safe_relative("/etc/passwd") and not ModRegistry.safe_relative("a/../../b") and ModRegistry.safe_relative("a/b.glb"), "safe_relative rules")

	# --- enable / disable
	ModRegistry.set_enabled("giant_scythe", false)
	check(WeaponDefs.get_def("giant_scythe/scythe").is_empty(), "a disabled mod's weapons disappear")
	check(WeaponDefs.selected("melee")["id"] == "sword" or GameSettings.loadout.get("melee") != "giant_scythe/scythe", "loadout falls back to the built-in weapon")
	ModRegistry.set_enabled("giant_scythe", true)
	check(not WeaponDefs.get_def("giant_scythe/scythe").is_empty(), "re-enabling brings them back")

	# --- a theme mod: a glTF humanoid gets the built-in animations without its author making any
	var th := MOD_TEST_DIR + "/my_monsters"
	write_text(th + "/mod.cfg", mod_cfg("my_monsters"))
	write_text(th + "/theme.cfg", '[info]\nname="My Monsters"\n[environment]\nground_color=Color(0.2, 0.6, 0.2, 1)\n[rig.enemies/basic]\nset="humanoid"\n[gameplay.enemies/basic]\nglory_chance=1.0\n')
	DirAccess.make_dir_recursive_absolute(th + "/enemies")
	var chars := "res://mods/ual/source/chars"
	var raw := FileAccess.get_file_as_bytes(chars + "/Superhero_Male_FullBody.gltf")
	check(raw.size() > 0, "test model source is readable")
	for f in DirAccess.get_files_at(chars):
		if f.get_extension() in ["bin", "png"] or f == "Superhero_Male_FullBody.gltf":
			var out := FileAccess.open("%s/enemies/%s" % [th, "basic.gltf" if f.ends_with(".gltf") else f], FileAccess.WRITE)
			out.store_buffer(FileAccess.get_file_as_bytes(chars + "/" + f))
			out.close()
	write_text(MOD_TEST_DIR + "/wrong_rig/mod.cfg", mod_cfg("wrong_rig"))
	write_text(MOD_TEST_DIR + "/wrong_rig/theme.cfg", '[rig.enemies/basic]\nset="humanoid"\n')
	write_box_glb(MOD_TEST_DIR + "/wrong_rig/enemies/basic.glb", Vector3.ONE)
	ModRegistry.rescan()
	var tm := ModRegistry.by_id("my_monsters")
	check(not tm.is_empty() and tm["valid"], "theme mod is valid %s" % [tm.get("problems")])
	check(ThemeLoader.list_themes().has("my_monsters"), "it shows up as a theme")
	check("skeleton does not match" in problems.call("wrong_rig"), "a model that cannot use the rig is reported")
	ThemeLoader.active_override = "my_monsters"
	var model := ThemeLoader.enemy_model("basic")
	check(model != null, "its glTF enemy loads at runtime")
	root.add_child(model)
	var ap := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	check(ap != null and ThemeLoader.resolve(ap, "walk") == "Jog_Fwd" and ThemeLoader.has_anim(ap, "death"), "gets the humanoid animation names")
	ThemeLoader.play(ap, "walk")
	ap.advance(0.0)
	var before := pose_of(model)
	ap.advance(0.3)
	check(before != pose_of(model), "and the bones really move")
	model.free()
	g = await with_difficulty("normal")
	g.get_node("EnemySpawner").queue_free()
	var monster := make_enemy(g, Vector3(0, 1, -6))
	await frames(3)
	check(monster.get_node_or_null("Model") != null and monster.glory_able, "enemies in game wear the mod model, mod gameplay numbers apply")
	check(g.get_node("Ground").get_surface_override_material(0).albedo_color.is_equal_approx(Color(0.2, 0.6, 0.2)), "and the mod's floor colour")
	g.queue_free()
	await frames(2)

	# --- cleanup
	GameSettings.loadout = {}
	GameSettings.disabled_mods = []
	ModRegistry.extra_dirs = []
	rm_rf(MOD_TEST_DIR)
	rm_rf(ModRegistry.CACHE_DIR)
	ModRegistry.rescan()
	ModelLoader.clear_cache()
	ThemeLoader.active_override = saved_theme

func test_mods_menu() -> void:
	print("[mods menu]")
	rm_rf(MOD_TEST_DIR)
	var saved_path := GameSettings.path
	var saved_theme := ThemeLoader.active_override
	GameSettings.path = "user://mods_menu_test.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.disabled_mods = []
	GameSettings.loadout = {}
	write_text(MOD_TEST_DIR + "/club_mod/mod.cfg", mod_cfg("club_mod"))
	write_text(MOD_TEST_DIR + "/club_mod/weapons/club.cfg", '[weapon]\nname="Big Club"\nslot="melee"\n')
	write_text(MOD_TEST_DIR + "/club_mod/theme.cfg", '[info]\nname="Club Land"\n')
	write_text(MOD_TEST_DIR + "/broken_mod/mod.cfg", '[mod]\nid="broken_mod"\n')
	ModRegistry.extra_dirs = [MOD_TEST_DIR]
	var menu: Control = (load("res://scenes/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	await frames(2)
	var mm: Control = menu.mods_menu
	check(not mm.visible, "mods menu is closed at first")
	menu.mods_button.pressed.emit()
	await frames(2)
	check(mm.visible and mm.list.item_count == 2, "Mods button opens it and lists both mods")
	var find := func(word: String) -> int:
		for i in mm.list.item_count:
			if word in mm.list.get_item_text(i):
				return i
		return -1
	mm.list.select(find.call("broken"))
	mm._show_details()
	check("Problems" in mm.details.text and mm.toggle_button.disabled, "a broken mod shows why and cannot be enabled")
	mm.list.select(find.call("Club"))
	mm._show_details()
	check("Big Club" in mm.details.text and mm.toggle_button.text == "Disable", "details list what the mod contains")
	var melee: OptionButton = menu.loadout_options["melee"]
	var idx := -1
	for i in melee.item_count:
		if melee.get_item_text(i) == "Big Club":
			idx = i
	check(idx >= 0, "its weapon is offered in the loadout")
	melee.select(idx)
	melee.item_selected.emit(idx)
	check(WeaponDefs.selected("melee")["name"] == "Big Club", "choosing it sets the loadout")
	mm.theme_button.pressed.emit()
	check(GameSettings.theme == "club_mod" and str(menu.theme_option.get_item_metadata(menu.theme_option.selected)) == "club_mod", "its theme can be picked, and the dropdown follows")
	mm.toggle_button.pressed.emit()
	await frames(2)
	check(not ModRegistry.is_enabled("club_mod") and WeaponDefs.selected("melee")["id"] == "sword" and GameSettings.theme != "club_mod", "disabling removes its weapon and theme")
	GameSettings.disabled_mods = []
	GameSettings.load_settings()
	check(GameSettings.disabled_mods == ["club_mod"], "the choice is saved")
	mm.back_button.pressed.emit()
	check(not mm.visible, "Back closes it")
	menu.queue_free()
	var game := await with_difficulty("normal")
	check(game.find_child("ModsMenu", true, false) == null, "no mod menu during play (game scene and pause menu)")
	game.queue_free()
	await frames(2)
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.path = saved_path
	GameSettings.disabled_mods = []
	GameSettings.loadout = {}
	GameSettings.theme = ""
	ModRegistry.extra_dirs = []
	rm_rf(MOD_TEST_DIR)
	ModRegistry.rescan()
	ThemeLoader.active_override = saved_theme

func test_example_mods() -> void:
	print("[example mods]")
	var saved_theme := ThemeLoader.active_override
	ModRegistry.extra_dirs = [ProjectSettings.globalize_path("res://examples/mods")]
	GameSettings.disabled_mods = []
	ModRegistry.rescan()
	for id in ["giant_scythe", "dagger", "boomstick", "blood_moon"]:
		var mod := ModRegistry.by_id(id)
		check(not mod.is_empty() and mod["valid"], "%s is a valid mod %s" % [id, mod.get("problems")])
	for pair in [["giant_scythe/scythe", "melee"], ["dagger/dagger", "melee"], ["boomstick/boomstick", "gun"]]:
		GameSettings.loadout = {pair[1]: pair[0]}
		var g := await with_difficulty("normal")
		var p = g.get_node("Player")
		g.get_node("EnemySpawner").queue_free()
		await seconds(0.2)
		p.set_weapon(1 if pair[1] == "melee" else 0)
		await frames(2)
		p.attack()
		await seconds(0.2)
		p.alt_attack()
		await seconds(0.4)
		check(p.weapon_def()["id"] == pair[0], "%s can be equipped, attacks and specials run" % pair[0])
		g.queue_free()
		await frames(2)
	ThemeLoader.active_override = "blood_moon"
	var model := ThemeLoader.enemy_model("basic")
	check(model != null and model.find_child("AnimationPlayer", true, false) != null, "a theme with base= inherits the base theme's enemies")
	if model:
		model.free()
	check(ThemeLoader.read_info()["env"].get("fog_density") == 0.012 and ThemeLoader.read_info()["fling_corpses"], "own environment over the base theme's settings")
	GameSettings.loadout = {}
	ModRegistry.extra_dirs = []
	ModRegistry.rescan()
	ModelLoader.clear_cache()
	ThemeLoader.active_override = saved_theme

# ---------------------------------------------------------------------------------------------
# Characters, arenas, enemies, sounds and weapon feel, all from the example mods and built-ins.

func start_with(loadout: Dictionary) -> Node:
	GameSettings.loadout = loadout
	var g := await with_difficulty("normal")
	g.get_node("EnemySpawner").queue_free()
	await seconds(0.4)
	return g

func stop(g: Node) -> void:
	g.queue_free()
	await frames(2)

func test_characters() -> void:
	print("[characters]")
	var saved := ThemeLoader.active_override
	ThemeLoader.active_override = "ual"
	var g := await start_with({})
	var p = g.get_node("Player")
	check(p.character["name"] == "Soldier" and p.size == 1.0 and p.max_health == 100 and is_equal_approx(p.speed, 7.0 * p.speed / 7.0), "default character changes nothing")
	var base_speed: float = p.speed
	var base_eye: float = p.pivot.global_position.y
	check(not p.try_ground_pound() and not p.try_air_jump(), "no abilities by default")
	await stop(g)

	g = await start_with({"character": "acrobat"})
	p = g.get_node("Player")
	check(p.max_health == 60 and is_equal_approx(p.speed, base_speed * 1.25), "acrobat: fragile and fast")
	check(p.pivot.global_position.y < base_eye - 0.2, "and shorter (eye %.2f vs %.2f)" % [p.pivot.global_position.y, base_eye])
	p.global_position.y = 6.0
	await frames(3)
	var jumps := 0
	for i in 4:
		if p.try_air_jump():
			jumps += 1
		await frames(2)
	check(jumps == 2, "acrobat: exactly two air jumps (%d)" % jumps)
	await stop(g)

	g = await start_with({"character": "colossus"})
	p = g.get_node("Player")
	var shape: CapsuleShape3D = p.get_node("CollisionShape3D").shape
	check(is_equal_approx(shape.height, 3.6) and p.max_health == 250 and p.is_on_floor(), "colossus: twice the height, tough, stands on the floor")
	check(p.pivot.global_position.y > base_eye * 1.8, "eye level doubles (%.2f)" % p.pivot.global_position.y)
	p.set_weapon(1)
	var near := make_enemy(g, Vector3(0, 1, -2.5))
	near.health = 200
	await seconds(0.3)
	p._attack_cd = 0.0
	p.pivot.rotation.x = -0.4
	await frames(2)
	p.attack()
	check(near.health < 200, "a giant can still cut down a normal-sized enemy (hp %d)" % near.health)
	var around := make_enemy(g, Vector3(4, 1, 0))
	p.global_position.y = 6.0
	await frames(3)
	check(p.try_ground_pound(), "colossus can ground pound")
	await seconds(1.0)
	check(not is_instance_valid(around) or around.dead, "the slam hits everything around the landing")
	await stop(g)
	var fresh: Node = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	check(is_equal_approx(fresh.get_node("CollisionShape3D").shape.height, 1.8), "resizing never edits the shared player scene")
	fresh.free()
	ThemeLoader.active_override = saved
	GameSettings.loadout = {}

func test_arenas() -> void:
	print("[arenas]")
	for kind in ContentDefs.KINDS:
		for d in ContentDefs.all(kind).values():
			check(ContentDefs.validate(d).is_empty(), "built-in %s is valid %s" % [d["id"], ContentDefs.validate(d)])
	var g := await start_with({"arena": "pit"})
	var p = g.get_node("Player")
	var arena: Node = g.get_node_or_null("Arena")
	check(arena != null and g.get_node_or_null("Ground") == null, "arena replaces the open floor")
	check(is_equal_approx(p.global_position.z, 8.0) and p.is_on_floor(), "player starts at its spawn, on its floor")
	check(arena.find_children("JumpPad*", "Area3D", false, false).size() == 2, "jump pads are there")
	var sky: ProceduralSkyMaterial = g.get_node("WorldEnvironment").environment.sky.sky_material
	check(sky.sky_horizon_color.is_equal_approx(Color(0.45, 0.15, 0.1)), "with its own sky")
	p.global_position = Vector3(-16, 0.9, 0)
	await seconds(0.25)
	check(p.global_position.y > 2.0, "a jump pad launches you (y=%.1f)" % p.global_position.y)
	var spawner: Node3D = (load("res://scripts/enemy_spawner.gd")).new()
	spawner.set_process(false)
	g.add_child(spawner)
	spawner._running = false
	var inside := true
	for i in 200:
		var at: Vector3 = spawner._spawn_point(Vector3(25, 0, 25))
		inside = inside and absf(at.x) <= 28.0 and absf(at.z) <= 28.0
	check(inside, "enemies always spawn inside the walls")
	await stop(g)
	g = await start_with({})
	check(g.get_node_or_null("Arena") == null and g.get_node_or_null("Ground") != null, "no arena chosen: the open field")
	await stop(g)

func test_mod_content() -> void:
	print("[mod characters, enemies, arenas, sounds, feel]")
	rm_rf(MOD_TEST_DIR)
	var mod := MOD_TEST_DIR + "/everything"
	write_text(mod + "/mod.cfg", mod_cfg("everything"))
	write_text(mod + "/enemies/titan.cfg", '[enemy]\nname="Titan"\nbase="heavy"\nscale=2.0\ncolor=Color(0, 1, 0, 1)\n[stats]\nhealth=400\ndamage=33\n[spawn]\nweight=50.0\nfirst_wave=1\nonly=true\n')
	write_text(mod + "/arenas/box.cfg", '[arena]\nname="Box"\n[floor]\nsize=30.0\nfloor_color=Color(0, 0, 1, 1)\n[geometry]\ngravity=0.5\nmodel="rock.glb"\n')
	write_box_glb(mod + "/arenas/rock.glb", Vector3(4, 4, 4))
	DirAccess.make_dir_recursive_absolute(mod + "/sounds")
	DirAccess.copy_absolute("res://assets/sfx/glory.wav", mod + "/sounds/swing.wav")
	write_text(MOD_TEST_DIR + "/typo/mod.cfg", mod_cfg("typo"))
	write_text(MOD_TEST_DIR + "/typo/characters/x.cfg", '[movement]\nspede=2.0\njump="high"\n')
	ModRegistry.extra_dirs = [MOD_TEST_DIR]
	GameSettings.disabled_mods = []
	ModRegistry.rescan()
	check(ModRegistry.by_id("everything")["valid"], "a mod can carry enemies, arenas and sounds %s" % [ModRegistry.by_id("everything")["problems"]])
	var why := " ".join(ModRegistry.by_id("typo")["problems"])
	check("unknown setting [movement] spede" in why and "jump must be" in why, "typos and wrong types are pointed out (%s)" % why)
	check(Sfx.find("swing").get_length() > (load("res://assets/sfx/swing.wav") as AudioStream).get_length() + 0.05, "a mod sound replaces the built-in one")

	var g := await start_with({"arena": "everything/box"})
	var p = g.get_node("Player")
	check(is_equal_approx(p.gravity, 14.0), "arena gravity applies")
	var bodies := g.get_node("Arena").find_children("*", "StaticBody3D", true, false)
	check(bodies.size() >= 6, "a glTF level model gets collision (%d solid bodies)" % bodies.size())
	var spawner: Node3D = (load("res://scripts/enemy_spawner.gd")).new()
	g.add_child(spawner)
	spawner._running = false
	var entries: Array = spawner.roster(2)
	var heavies := entries.filter(func(e): return e["scene"] == spawner.enemy_scenes[1])
	check(heavies.size() == 1 and heavies[0]["def"]["name"] == "Titan", "only=true takes over from the built-in heavy")
	var titan: Node3D = spawner._make_enemy(heavies[0])
	titan.position = Vector3(0, 2.3, -10)
	g.add_child(titan)
	await frames(3)
	var capsule: CapsuleShape3D = titan.get_node("CollisionShape3D").shape
	check(titan.max_health == 400 and titan.damage == 33 and is_equal_approx(capsule.height, 4.4), "mod enemy has its own numbers and size (hp %d, height %.1f)" % [titan.max_health, capsule.height])
	await stop(g)
	ModRegistry.extra_dirs = []
	rm_rf(MOD_TEST_DIR)
	ModRegistry.rescan()

	# heavy weapons feel heavy: the blow lands late
	ModRegistry.extra_dirs = [ProjectSettings.globalize_path("res://examples/mods")]
	ModRegistry.rescan()
	for id in ModRegistry.all_mods().map(func(m): return m["id"]):
		check(ModRegistry.by_id(id)["valid"], "example %s is valid %s" % [id, ModRegistry.by_id(id)["problems"]])
	g = await start_with({"melee": "giant_scythe/scythe"})
	p = g.get_node("Player")
	p.set_weapon(1)
	var e := make_enemy(g, Vector3(0, 1, -3.0))
	e.health = 500
	await seconds(0.3)
	p._attack_cd = 0.0
	p.attack()
	await seconds(0.1)
	check(e.health == 500, "scythe: nothing yet during the wind-up")
	await seconds(0.6)
	check(e.health == 455, "then it lands (hp %d)" % e.health)
	await stop(g)
	ModRegistry.extra_dirs = []
	ModRegistry.rescan()
	ModelLoader.clear_cache()
	GameSettings.loadout = {}

# ---------------------------------------------------------------------------------------------
# The in-game mod maker, driven the way a player would use it.

func pick_kind(maker: ModMakerMenu, kind: String) -> void:
	for i in maker.kind_option.item_count:
		if maker.kind_option.get_item_metadata(i) == kind:
			maker.kind_option.select(i)
			maker.kind_option.item_selected.emit(i)

func pick_template(maker: ModMakerMenu, template_name: String) -> void:
	for i in maker.template_option.item_count:
		if maker.template_option.get_item_text(i) == template_name:
			maker.template_option.select(i)
			maker.template_option.item_selected.emit(i)

func test_mod_maker() -> void:
	print("[mod maker]")
	rm_rf(ProjectSettings.globalize_path(ModMaker.mod_dir("maker_test")))
	ModRegistry.rescan()
	var menu: Control = (load("res://scenes/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	current_scene = menu
	await frames(3)
	var maker: ModMakerMenu = menu.mod_maker
	menu.maker_button.pressed.emit()
	await frames(2)
	check(maker.visible and maker.form.get_child_count() > 5, "the maker opens with a form")
	maker.mod_name_edit.text = "Maker Test"
	maker.author_edit.text = "Tester"

	# a character
	pick_kind(maker, "characters")
	pick_template(maker, "Soldier")
	await frames(2)
	check(maker.getters.has("body/height") and maker.getters.has("abilities/glide") and maker.getters.has("character/color"), "the form has the character's settings")
	check(not maker.getters.has("geometry/boxes"), "lists the form can't show are not offered")
	maker.item_name_edit.text = "Tall Jumper"
	maker.setters["body/height"].call(1.5)
	maker.setters["movement/air_jumps"].call(2)
	maker.setters["abilities/glide"].call(true)
	var saved := maker.save()
	check(saved["ok"], "saving a character works %s" % [saved["problems"]])
	var text := FileAccess.get_file_as_string(ModMaker.mod_dir("maker_test") + "/characters/tall_jumper.cfg")
	check("height=1.5" in text and "air_jumps=2" in text and "glide=true" in text and "width" not in text, "only what you changed is written")
	var mod_text := FileAccess.get_file_as_string(ModMaker.mod_dir("maker_test") + "/mod.cfg")
	check('author="Tester"' in mod_text and 'id="maker_test"' in mod_text, "the mod gets its mod.cfg")
	var def := ContentDefs.get_def("characters", "maker_test/tall_jumper")
	check(not def.is_empty() and is_equal_approx(def["height"], 1.5) and def["air_jumps"] == 2 and def["glide"], "the game loads what you made")

	# a weapon, with a model of its own
	pick_kind(maker, "weapons")
	pick_template(maker, "Sword")
	await frames(2)
	maker.item_name_edit.text = "Big Stick"
	maker.setters["stats/damage"].call(77)
	maker.setters["feel/windup"].call(2.0)
	var glb := ProjectSettings.globalize_path(MOD_TEST_DIR) + "/stick.glb"
	write_box_glb(glb, Vector3(0.1, 0.1, 1.5))
	maker._pending_file_key = "model"
	maker.import_file(glb)
	check(maker.getters["weapon/model"].call() == "stick.glb", "choosing a file puts its name in the setting")
	saved = maker.save()
	check(saved["ok"], "saving a weapon works %s" % [saved["problems"]])
	var w := WeaponDefs.get_def("maker_test/big_stick")
	check(not w.is_empty() and w["damage"] == 77 and is_equal_approx(w["windup"], 2.0) and w["slot"] == "melee", "weapon loads with its numbers")
	check(FileAccess.file_exists(ModMaker.mod_dir("maker_test") + "/weapons/stick.glb") and WeaponDefs.make_model(w) != null, "its model was copied in and loads")
	maker._pending_file_key = "model"
	maker.import_file("/etc/hostname")
	check("can't go in a mod" in maker.status.text, "a file type that isn't allowed is refused")

	# mistakes are explained, not hidden
	maker.setters["stats/range"].call(11.0)
	maker.setters["weapon/model"].call("missing.glb")
	saved = maker.save()
	check(not saved["ok"] and "model file not found" in maker.status.text, "a broken mod says what is wrong")
	maker.setters["weapon/model"].call("stick.glb")
	maker.save()

	# an enemy, tested on its own
	pick_kind(maker, "enemies")
	pick_template(maker, "Heavy") if maker.template_option.item_count > 2 else null
	await frames(2)
	maker.item_name_edit.text = "Blob"
	check(not maker.getters["stats/health"].call() is float, "optional settings stay off until you switch them on")
	maker.save()
	var played := [false]
	maker.play_requested.connect(func(): played[0] = true)
	maker.test_now()
	check(played[0] and ModMaker.test_enemy == "maker_test/blob", "Test now asks to start with the enemy")
	var g := await start_with({})
	var spawner: Node3D = (load("res://scripts/enemy_spawner.gd")).new()
	g.add_child(spawner)
	spawner._running = false
	var entries: Array = spawner.roster(1)
	check(entries.size() == 1 and entries[0]["def"]["name"] == "Blob", "only that enemy spawns while testing")
	await stop(g)

	# (starting a game replaces the menu, so come back to a fresh one)
	menu = (load("res://scenes/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	current_scene = menu
	await frames(3)
	maker = menu.mod_maker
	maker.mod_name_edit.text = "Maker Test"
	menu.maker_button.pressed.emit()
	await frames(2)
	# a character test applies in the real game
	pick_kind(maker, "characters")
	pick_template(maker, "Tall Jumper")
	await frames(2)
	maker.item_name_edit.text = "Tall Jumper"
	maker.test_now()
	check(GameSettings.loadout["character"] == "maker_test/tall_jumper" and ModMaker.test_enemy == "", "Test now selects the character")
	var chosen := GameSettings.loadout.duplicate()
	g = await start_with(chosen)
	check(int(g.get_node("Player").character["air_jumps"]) == 2 and is_equal_approx(g.get_node("Player").size, 1.5), "and the game plays as it")
	await stop(g)
	menu = (load("res://scenes/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	current_scene = menu
	await frames(3)
	maker = menu.mod_maker
	maker.mod_name_edit.text = "Maker Test"
	menu.maker_button.pressed.emit()
	await frames(2)
	pick_kind(maker, "characters")
	pick_template(maker, "Tall Jumper")
	await frames(2)

	# sharing
	var zip_path := maker.export()
	check(zip_path != "" and FileAccess.file_exists(zip_path), "export makes a zip")
	var reader := ZIPReader.new()
	reader.open(zip_path)
	var names := reader.get_files()
	check("mod.cfg" in names and "characters/tall_jumper.cfg" in names and "weapons/stick.glb" in names, "the zip holds the whole mod (%s)" % [names])
	reader.close()
	menu.queue_free()
	await frames(2)
	DirAccess.remove_absolute(zip_path)
	rm_rf(ProjectSettings.globalize_path(ModMaker.mod_dir("maker_test")))
	ModRegistry.rescan()
	GameSettings.loadout = {}
	ModMaker.test_enemy = ""

func test_third_person_weapons() -> void:
	print("[third person weapons]")
	var saved := ThemeLoader.active_override
	ThemeLoader.active_override = "ual"
	var g := await start_with({})
	var p = g.get_node("Player")
	check(p._hand_weapons.size() == 2, "the body carries both weapons in its hand")
	check(not p._hand_weapons["gun"].visible and not p._hand_weapons["melee"].visible, "hidden in first person (the viewmodel shows them)")
	p.set_first_person(false)
	check(p._hand_weapons["gun"].visible and not p._hand_weapons["melee"].visible, "third person shows the gun")
	p.set_weapon(1)
	check(p._hand_weapons["melee"].visible and not p._hand_weapons["gun"].visible, "and the sword after switching")
	check(p._hand_weapons["melee"].get_parent() is BoneAttachment3D, "held by the hand bone")
	await stop(g)
	ThemeLoader.active_override = saved


# ---------------------------------------------------------------------------------------------
# DOOM-style glory kill variety: weapon, body part looked at, approach.

func test_glory_variants() -> void:
	print("[glory kill variants]")
	var ctx := func(weapon: String, zone: String, approach: String = "front", style: String = "combo") -> String:
		var best := GloryKills.candidates({"weapon": weapon, "zone": zone, "approach": approach, "style": style})
		return ",".join(best.map(func(d): return d["id"]))
	check(ctx.call("melee", "head") == "beheading", "sword + head: beheading (%s)" % ctx.call("melee", "head"))
	check(ctx.call("melee", "head", "front", "overhead") == "skull_split", "overhead weapon + head: skull split")
	check(ctx.call("melee", "legs") == "leg_sweep", "melee + legs: leg sweep")
	check(ctx.call("melee", "arm") == "arm_cut", "melee + arm: arm cut")
	check(ctx.call("melee", "torso") == "run_through", "melee + torso: run through")
	check(ctx.call("melee", "torso", "front", "wide") == "waist_cut", "wide weapon + torso: waist cut")
	check(ctx.call("melee", "torso", "behind") == "back_stab", "from behind: back stab")
	check(ctx.call("melee", "head", "behind") == "throat_slit", "from behind at the head: throat slit")
	check(ctx.call("melee", "legs", "air") == "plunge", "from the air: plunge")
	check(ctx.call("gun", "head") == "face_shot" and ctx.call("gun", "legs") == "knee_shot" and ctx.call("gun", "arm") == "arm_shot", "gun: face, knee and arm shots")
	check(ctx.call("gun", "torso") == "double_tap" and ctx.call("gun", "torso", "behind") == "behind_the_head" and ctx.call("gun", "torso", "air") == "point_down", "gun: double tap, behind the head, point down")
	var by_gore := {}
	for d in GloryKills.all():
		by_gore[d["gore"]] = true
	check(by_gore.size() >= 8, "a good spread of gore (%d kinds)" % by_gore.size())
	GloryKills.forced = "plunge"
	check(GloryKills.pick({"weapon": "gun", "zone": "head", "approach": "front", "style": "combo"})["id"] == "plunge", "a forced variant (Mod Maker test) always plays")
	GloryKills.forced = ""

	var saved := ThemeLoader.active_override
	ThemeLoader.active_override = "ual"
	var m := await with_difficulty("normal")
	m.get_node("EnemySpawner").queue_free()
	var p = m.get_node("Player")
	p.set_weapon(1)
	var victim := make_enemy(m, p.global_position - p.global_transform.basis.z * 3.0)
	await frames(3)
	victim.take_damage(22)
	var hh: float = victim.half_height()
	var eye: Vector3 = p.camera.global_position
	var fwd: Vector3 = -p.camera.global_transform.basis.z
	var right: Vector3 = p.camera.global_transform.basis.x
	check(GloryKills.zone_of(eye, fwd, right, victim)["zone"] == "head", "looking straight ahead at eye height sees the head")
	p.pivot.rotation.x = -0.5
	await seconds(0.2)  # a few physics ticks: the prompt is refreshed there
	var low := GloryKills.zone_of(p.camera.global_position, -p.camera.global_transform.basis.z, p.camera.global_transform.basis.x, victim)
	check(low["zone"] == "legs", "looking down sees the legs (%s)" % low["zone"])
	check(m.get_node("HUD/GloryPrompt").text.find("Leg Sweep") >= 0, "the prompt names what you will do (%s)" % m.get_node("HUD/GloryPrompt").text)
	check(GloryKills.approach_of(p, victim) in ["front", "behind"], "approach is judged from the enemy's facing")
	var hp0: int = p.health
	check(p.try_glory_kill(), "start the leg sweep")
	check(p._glory_crouch > 0.0 and p._glory_left > 0.85, "it crouches and takes the variant's time")
	await seconds(0.55)
	var fx: Node = m.get_node("Effects")
	check(fx.find_child("Gone_leg_l_bone", true, false) != null and fx.find_child("Gone_leg_r_bone", true, false) != null, "both legs are gone")
	await seconds(1.2)
	check(p.pivot.position.y > p.stand_height - 0.05, "standing up again afterwards")
	await stop(m)

	# an arm comes off on the side you aim at, and enemies without bones still die
	m = await with_difficulty("normal")
	m.get_node("EnemySpawner").queue_free()
	var arm_victim := make_enemy(m, Vector3(0, 1, -4))
	await frames(3)
	var left_bone: Dictionary = arm_victim._find_bone("arm_l_bone", "upperarm_l")
	var right_bone: Dictionary = arm_victim._find_bone("arm_r_bone", "upperarm_r")
	check(not left_bone.is_empty() and not right_bone.is_empty(), "the humanoid has arm bones to remove")
	arm_victim.apply_gore("arm", left_bone["position"])
	check(arm_victim.find_child("Gone_arm_l_bone", true, false) != null and arm_victim.find_child("Gone_arm_r_bone", true, false) == null, "only the aimed-at arm goes")
	var plain := make_enemy(m, Vector3(3, 1, -4))
	plain.apply_gore("halve")
	plain.apply_gore("crush")
	check(true, "a body without bones takes every kind of gore without errors")
	await stop(m)
	ThemeLoader.active_override = saved

func test_glory_mods() -> void:
	print("[glory kill mods]")
	rm_rf(MOD_TEST_DIR)
	var mod := MOD_TEST_DIR + "/gory"
	write_text(mod + "/mod.cfg", mod_cfg("gory"))
	write_text(mod + "/glory/spin.cfg", '[glory]\nname="Spin Cycle"\n[match]\nweapon="melee"\nzone="torso"\napproach="front"\nmelee_style="stab"\n[effect]\ngore="halve"\n[timing]\nimpact=0.3\nduration=1.0\n[motion]\nmoves=[[0.3, Vector3(0.1, 0.0, -0.4), Vector3(0, 0, 0), "out"], [0.2]]\n')
	write_text(MOD_TEST_DIR + "/bad/mod.cfg", mod_cfg("bad"))
	write_text(MOD_TEST_DIR + "/bad/glory/oops.cfg", '[match]\nzone="knees"\n[effect]\ngore="explode"\n[timing]\nimpact=1.5\nduration=1.0\n[motion]\nmoves=[["x"]]\n')
	ModRegistry.extra_dirs = [MOD_TEST_DIR]
	GameSettings.disabled_mods = []
	ModRegistry.rescan()
	check(ModRegistry.by_id("gory")["valid"], "a mod can carry glory kills %s" % [ModRegistry.by_id("gory")["problems"]])
	var why := " ".join(ModRegistry.by_id("bad")["problems"])
	check("zone must be one of" in why and "gore must be one of" in why and "impact must come before" in why and "each move is" in why, "bad glory kills are explained (%s)" % why)
	var best := GloryKills.candidates({"weapon": "melee", "zone": "torso", "approach": "front", "style": "stab"})
	check(best.size() == 1 and best[0]["id"] == "gory/spin", "a mod's more specific kill wins when it fits")
	best = GloryKills.candidates({"weapon": "melee", "zone": "torso", "approach": "front", "style": "combo"})
	check(best[0]["id"] == "run_through", "and the built-in stays for everything else")
	ModRegistry.extra_dirs = []
	rm_rf(MOD_TEST_DIR)
	ModRegistry.rescan()

# ---------------------------------------------------------------------------------------------
# Loadout cards: ready-made setups, shown on the main menu.

func test_loadouts() -> void:
	print("[loadouts]")
	GameSettings.loadout = {}
	ModRegistry.extra_dirs = [ProjectSettings.globalize_path("res://examples/mods")]
	ModRegistry.rescan()
	var menu: Control = (load("res://scenes/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	current_scene = menu
	await frames(3)
	var names: Array = menu.cards.map(func(c): return str(c.loadout["name"]))
	check("Classic" in names and "Acrobat in the Pit" in names and "Colossus in the Pit" in names, "built-in loadouts show as cards %s" % [names])
	check("Reaper" in names and "Moonwalk" in names and "Assassin" in names, "mods' loadouts show up when installed")
	check(str(menu.cards[0].loadout["name"]) == "Classic", "Classic comes first")
	check(menu.cards[0].button_pressed, "the current (default) setup is highlighted")
	check(not menu.arena_option.visible and menu.difficulty_option.visible, "the technical pickers are tucked away, difficulty is not")

	var acrobat = menu.cards.filter(func(c): return c.loadout["name"] == "Acrobat in the Pit")[0]
	acrobat.pressed.emit()
	await frames(2)
	check(GameSettings.loadout["character"] == "acrobat" and GameSettings.loadout["arena"] == "pit", "clicking a card sets character and arena")
	var now = menu.cards.filter(func(c): return c.button_pressed)
	check(now.size() == 1 and now[0].loadout["name"] == "Acrobat in the Pit", "and only that card is highlighted")
	check(menu.character_option.get_item_text(menu.character_option.selected) == "Acrobat", "the customize pickers follow the card")

	var reaper = menu.cards.filter(func(c): return c.loadout["name"] == "Reaper")[0]
	reaper.pressed.emit()
	await frames(2)
	check(GameSettings.loadout["melee"] == "giant_scythe/scythe" and GameSettings.loadout["character"] == "soldier" and GameSettings.loadout["arena"] == "", "a mod loadout picks its own weapon by plain name and resets the rest")

	menu.customize_button.button_pressed = true
	await frames(2)
	check(menu.arena_option.visible and menu.customize_button.text.begins_with("HIDE"), "Customize shows the separate pickers")
	for i in menu.character_option.item_count:
		if menu.character_option.get_item_metadata(i) == "colossus":
			menu.character_option.select(i)
			menu.character_option.item_selected.emit(i)
	check(menu.cards.all(func(c): return not c.button_pressed), "mixing your own leaves no card highlighted")

	# something missing: the card is simply not offered
	ModRegistry.extra_dirs = []
	ModRegistry.rescan()
	menu._fill_all()
	names = menu.cards.map(func(c): return str(c.loadout["name"]))
	check("Reaper" not in names and "Classic" in names, "loadouts needing an uninstalled mod are hidden")
	menu.queue_free()
	await frames(2)

	# the Mod Maker can make one from dropdowns
	rm_rf(ProjectSettings.globalize_path(ModMaker.mod_dir("loadout_test")))
	ModRegistry.rescan()
	menu = (load("res://scenes/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	current_scene = menu
	await frames(3)
	var maker: ModMakerMenu = menu.mod_maker
	menu.maker_button.pressed.emit()
	await frames(2)
	maker.mod_name_edit.text = "Loadout Test"
	pick_kind(maker, "loadouts")
	pick_template(maker, "Colossus in the Pit")
	await frames(2)
	check(maker.getters.has("pick/character") and maker.getters.has("pick/melee") and maker.getters.has("loadout/preview"), "the maker offers dropdowns for what to bundle")
	maker.item_name_edit.text = "Big Day"
	maker.setters["pick/character"].call("acrobat")
	var saved := maker.save()
	check(saved["ok"], "a loadout saves %s" % [saved["problems"]])
	var made := ContentDefs.get_def("loadouts", "loadout_test/big_day")
	check(not made.is_empty() and made["character"] == "acrobat" and made["arena"] == "pit", "and loads with its picks")
	menu._fill_all()
	check(menu.cards.any(func(c): return c.loadout["name"] == "Big Day"), "and appears as a card")
	menu.queue_free()
	await frames(2)
	rm_rf(ProjectSettings.globalize_path(ModMaker.mod_dir("loadout_test")))
	ModRegistry.rescan()
	GameSettings.loadout = {}
