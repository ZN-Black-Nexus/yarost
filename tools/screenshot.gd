extends SceneTree
func _initialize():
	run.call_deferred()
func run():
	if OS.get_environment("SHOT_MODS") == "1":  # load the example mods
		ModRegistry.extra_dirs = [ProjectSettings.globalize_path("res://examples/mods")]
		ModRegistry.rescan()
	var weapon_env := OS.get_environment("SHOT_LOADOUT")  # e.g. melee=dagger/dagger
	if weapon_env != "":
		GameSettings.loadout = {}
		for pair in weapon_env.split(","):  # e.g. character=acrobat,arena=pit
			GameSettings.loadout[pair.get_slice("=", 0)] = pair.get_slice("=", 1)
	if OS.get_environment("SHOT_THEME") != "":
		ThemeLoader.active_override = OS.get_environment("SHOT_THEME")
	if OS.get_environment("SHOT_SCENE") != "":
		var sc: Node = (load("res://scenes/%s.tscn" % OS.get_environment("SHOT_SCENE")) as PackedScene).instantiate()
		root.add_child(sc)
		for i in 20: await process_frame
		if OS.get_environment("SHOT_MODMENU") == "1":
			sc.mods_menu.open()
			ModRegistry.extra_dirs = [ProjectSettings.globalize_path("res://examples/mods")]
			sc.mods_menu.refresh(true)
			await process_frame
		if OS.get_environment("SHOT_MODMENU") == "" and OS.get_environment("SHOT_MODS") == "1":
			ModRegistry.extra_dirs = [ProjectSettings.globalize_path("res://examples/mods")]
			ModRegistry.rescan()
			sc._fill_all()
		if OS.get_environment("SHOT_MAKER") != "":
			sc.maker_button.pressed.emit()
			for i in 3: await process_frame
			var maker: ModMakerMenu = sc.mod_maker
			for i in maker.kind_option.item_count:
				if maker.kind_option.get_item_metadata(i) == OS.get_environment("SHOT_MAKER"):
					maker.kind_option.select(i)
					maker.kind_option.item_selected.emit(i)
			for i in 3: await process_frame
		if OS.get_environment("SHOT_OPTIONS") == "1":
			sc.options_panel.open()
			await process_frame
		_save()
		return
	var m = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(m)
	if OS.get_environment("SHOT_PAUSE") == "1":
		await process_frame
		m.get_node("PauseMenu").open()
	if OS.get_environment("SHOT_DEAD") == "1":
		m.get_node("Player").take_damage(1000)
	if OS.get_environment("SHOT_THIRD") == "1":
		m.get_node("Player").set_first_person(false)
	if OS.get_environment("SHOT_WEAPON") == "2":
		m.get_node("Player").set_weapon(1)
	if OS.get_environment("SHOT_CAM") != "":
		# SHOT_CAM="x,y,z": third-person camera placed relative to the player, looking at them
		var cam_p = m.get_node("Player")
		cam_p.set_first_person(false)
		cam_p.set_process(false)
		var v := OS.get_environment("SHOT_CAM").split(",")
		cam_p.camera.global_position = cam_p.global_position + Vector3(float(v[0]), float(v[1]), float(v[2]))
		cam_p.camera.look_at(cam_p.global_position + Vector3(0, 1.1 * cam_p.size, 0))
	m.get_node("EnemySpawner").queue_free()
	if OS.get_environment("SHOT_NOHUD") == "1":
		m.get_node("HUD").visible = false
	if OS.get_environment("SHOT_GLORY") == "1":
		var scene_name := "enemy" if OS.get_environment("SHOT_GLORY_TYPE") == "" else OS.get_environment("SHOT_GLORY_TYPE")
		var v: Node3D = (load("res://scenes/%s.tscn" % scene_name) as PackedScene).instantiate()
		v.position = Vector3(0.6, 1, -4)
		v.speed = 0.0
		v.glory_chance = 1.0
		m.add_child(v)
		await process_frame
		v.take_damage(22 if scene_name == "enemy" else 50)
		if OS.get_environment("SHOT_GLORY_PITCH") != "":
			# SHOT_GLORY_PITCH=<radians>: look there and start the glory kill (then SHOT_FRAMES/SHOT_DELAY pick the moment)
			v.position.x = 0.0
			var gp: Node = m.get_node("Player")
			gp.pivot.rotation.x = float(OS.get_environment("SHOT_GLORY_PITCH"))
			await create_timer(0.2).timeout
			gp.try_glory_kill()
	if OS.get_environment("SHOT_FIGHT") == "1":
		var victims: Array = []
		for x in [-1.5, 0.0, 1.5]:
			var v: Node3D = (load("res://scenes/enemy.tscn") as PackedScene).instantiate()
			v.position = Vector3(x, 1, -6)
			v.speed = 0.0
			m.add_child(v)
			victims.append(v)
		await process_frame
		await process_frame
		victims[0].take_damage(12, "gun")
		victims[1].take_damage(1000, "gun", Vector3(0, 0, -4))
		victims[2].take_damage(22, "gun")
		m.get_node("Player").shoot()
		m.get_node("Player").add_trauma(0.6)
	if OS.get_environment("SHOT_ENEMIES") == "1":
		var x := -3.0
		for n in ["enemy", "enemy_brute", "enemy_crawler"]:
			var e: Node3D = (load("res://scenes/%s.tscn" % n) as PackedScene).instantiate()
			e.position = Vector3(x, 1, -7)
			e.speed = 0.0
			m.add_child(e)
			x += 3.0
	var wait := int(OS.get_environment("SHOT_FRAMES")) if OS.get_environment("SHOT_FRAMES") != "" else 30
	for i in wait: await process_frame
	if OS.get_environment("SHOT_DELAY") != "":
		await create_timer(float(OS.get_environment("SHOT_DELAY"))).timeout
		await process_frame
	_save()

func _save() -> void:
	var img := root.get_viewport().get_texture().get_image()
	print("img ", img.get_size() if img else "null")
	if img and OS.get_environment("SHOT_SIZE") != "":  # e.g. 480x270
		var wh := OS.get_environment("SHOT_SIZE").split("x")
		img.resize(int(wh[0]), int(wh[1]), Image.INTERPOLATE_LANCZOS)
	if img:
		img.save_png(OS.get_environment("SHOT_OUT") if OS.get_environment("SHOT_OUT") != "" else "/tmp/yarost_shot.png")
	quit()
