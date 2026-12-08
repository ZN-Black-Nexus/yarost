extends SceneTree
## Renders a row of models for inspection. Env: FILES=res://a.fbx,res://b.fbx  ANIMS=name,name (optional,
## one per file, matched by index)  SPACING=6  CAM_Y=3  CAM_Z=14  SHOT_OUT=/tmp/x.png
func _initialize(): run.call_deferred()
func run():
	var files := OS.get_environment("FILES").split(",")
	var anims := OS.get_environment("ANIMS").split(",")
	var spacing := float(OS.get_environment("SPACING")) if OS.get_environment("SPACING") != "" else 6.0
	var cam := Camera3D.new()
	root.add_child(cam)
	var n := files.size()
	var cy := float(OS.get_environment("CAM_Y")) if OS.get_environment("CAM_Y") != "" else 3.0
	var cz := float(OS.get_environment("CAM_Z")) if OS.get_environment("CAM_Z") != "" else 14.0
	cam.position = Vector3(0, cy, cz)
	cam.look_at(Vector3(0, cy * 0.6, 0))
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-40, 30, 0)
	root.add_child(light)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.25, 0.25, 0.3)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.7, 0.7)
	root.add_child(env)
	for i in n:
		var inst := (load(files[i]) as PackedScene).instantiate() as Node3D
		inst.position = Vector3((i - (n - 1) / 2.0) * spacing, 0, 0)
		root.add_child(inst)
		var ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if ap and i < anims.size() and anims[i] != "":
			ap.play(anims[i])
			ap.seek(float(OS.get_environment("SEEK")) if OS.get_environment("SEEK") != "" else 0.3, true)
			ap.pause()
	for i in 10: await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(OS.get_environment("SHOT_OUT") if OS.get_environment("SHOT_OUT") != "" else "/tmp/preview.png")
	quit()
