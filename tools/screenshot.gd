extends SceneTree
func _initialize():
	run.call_deferred()
func run():
	if OS.get_environment("SHOT_THEME") != "":
		ThemeLoader.active_override = OS.get_environment("SHOT_THEME")
	if OS.get_environment("SHOT_SCENE") != "":
		var sc: Node = (load("res://scenes/%s.tscn" % OS.get_environment("SHOT_SCENE")) as PackedScene).instantiate()
		root.add_child(sc)
		for i in 20: await process_frame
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
	m.get_node("EnemySpawner").queue_free()
	if OS.get_environment("SHOT_GLORY") == "1":
		var scene_name := "enemy" if OS.get_environment("SHOT_GLORY_TYPE") == "" else OS.get_environment("SHOT_GLORY_TYPE")
		var v: Node3D = (load("res://scenes/%s.tscn" % scene_name) as PackedScene).instantiate()
		v.position = Vector3(0.6, 1, -4)
		v.speed = 0.0
		m.add_child(v)
		await process_frame
		v.take_damage(22 if scene_name == "enemy" else 50)
	if OS.get_environment("SHOT_ENEMIES") == "1":
		var x := -3.0
		for n in ["enemy", "enemy_brute", "enemy_crawler"]:
			var e: Node3D = (load("res://scenes/%s.tscn" % n) as PackedScene).instantiate()
			e.position = Vector3(x, 1, -7)
			e.speed = 0.0
			m.add_child(e)
			x += 3.0
	for i in 30: await process_frame
	_save()

func _save() -> void:
	var img := root.get_viewport().get_texture().get_image()
	print("img ", img.get_size() if img else "null")
	if img:
		img.save_png(OS.get_environment("SHOT_OUT") if OS.get_environment("SHOT_OUT") != "" else "/tmp/yarost_shot.png")
	quit()
