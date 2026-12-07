extends SceneTree
func _initialize():
	run.call_deferred()
func run():
	var m = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(m)
	if OS.get_environment("SHOT_WEAPON") == "2":
		m.get_node("Player").set_weapon(1)
	m.get_node("EnemySpawner").queue_free()
	for i in 30: await process_frame
	var img = root.get_viewport().get_texture().get_image()
	print("img ", img.get_size() if img else "null")
	if img: img.save_png(OS.get_environment("SHOT_OUT") if OS.get_environment("SHOT_OUT") != "" else "/tmp/yarost_shot.png")
	quit()
