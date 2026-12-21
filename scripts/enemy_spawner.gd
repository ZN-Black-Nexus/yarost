extends Node3D
## Wave spawner. Wave N spawns 2+N enemies in a ring around the player.

signal wave_started(wave: int)

## Enemy types, parallel arrays: scene i first appears at wave enemy_min_waves[i].
@export var enemy_scenes: Array[PackedScene] = [
	preload("res://scenes/enemy.tscn"),
	preload("res://scenes/enemy_brute.tscn"),
	preload("res://scenes/enemy_crawler.tscn"),
]
@export var enemy_min_waves: Array[int] = [1, 2, 3]
@export var wave_delay := 3.0
@export var min_radius := 10.0
@export var max_radius := 20.0

var wave := 0
var alive := 0
var _running := true

func _ready() -> void:
	wave_delay = float(Difficulty.value("wave_delay"))
	# Defer so the player exists.
	_start_next_wave.call_deferred()

func _exit_tree() -> void:
	_running = false

func _start_next_wave() -> void:
	if not _running or not is_inside_tree():
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null or player.get("dead") == true:
		return
	wave += 1
	var count := maxi(1, roundi((2 + wave) * float(Difficulty.value("wave_size_mult"))))
	alive = count
	for i in count:
		var enemy := _make_enemy(_pick(wave))
		# Set the position BEFORE add_child: otherwise the enemy exists at the origin for a
		# physics frame and can shove a player standing there.
		var at := _spawn_point(player.global_position)
		at.y = 1.0 if enemy.def.is_empty() else 1.1 * float(enemy.def["scale"]) + 0.1
		enemy.position = to_local(at)
		add_child(enemy)
		enemy.tree_exited.connect(_on_enemy_gone)
	wave_started.emit(wave)

func scenes_for_wave(wave_number: int) -> Array[PackedScene]:
	var out: Array[PackedScene] = []
	for i in enemy_scenes.size():
		if enemy_min_waves[i] <= wave_number:
			out.append(enemy_scenes[i])
	return out

## What can appear in a wave: the built-in types plus enabled mods' enemies, with weights.
## A mod enemy with only=true takes over from the built-in of the same base.
func roster(wave_number: int) -> Array:
	var out := []
	if ModMaker.test_enemy != "":
		var t := ContentDefs.get_def("enemies", ModMaker.test_enemy)
		if not t.is_empty():
			return [{"scene": _scene_for(t["base"]), "def": t, "weight": 1.0}]
	var replaced := {}
	for d in ContentDefs.all("enemies").values():
		if int(d["first_wave"]) <= wave_number and float(d["weight"]) > 0.0:
			out.append({"scene": _scene_for(d["base"]), "def": d, "weight": float(d["weight"])})
			if d["only"]:
				replaced[d["base"]] = true
	var bases := ["basic", "heavy", "crawler"]
	var scenes := scenes_for_wave(wave_number)
	for i in enemy_scenes.size():
		var base: String = bases[i] if i < bases.size() else ""
		if scenes.has(enemy_scenes[i]) and not replaced.has(base):
			out.append({"scene": enemy_scenes[i], "def": {}, "weight": 1.0})
	return out

func _scene_for(base: String) -> PackedScene:
	return enemy_scenes[maxi(0, ["basic", "heavy", "crawler"].find(base))]

func _pick(wave_number: int) -> Dictionary:
	var pool := roster(wave_number)
	var total := 0.0
	for entry in pool:
		total += entry["weight"]
	var roll := randf() * total
	for entry in pool:
		roll -= entry["weight"]
		if roll <= 0.0:
			return entry
	return pool.back()

func _make_enemy(entry: Dictionary) -> Node3D:
	var enemy := (entry["scene"] as PackedScene).instantiate() as Node3D
	enemy.apply_def(entry["def"])
	return enemy

## A point in a ring around the player, kept inside the arena and out of its blocks.
func _spawn_point(around: Vector3) -> Vector3:
	var world := get_parent()
	var half: float = world.get_meta("arena_half", 0.0)
	var solids: Array = world.get_meta("arena_solids", [])
	var at := Vector3.ZERO
	for attempt in 20:
		var angle := randf() * TAU
		var radius := randf_range(min_radius, max_radius)
		at = Vector3(around.x + cos(angle) * radius, 0.0, around.z + sin(angle) * radius)
		if half > 0.0:
			at.x = clampf(at.x, -half + 2.0, half - 2.0)
			at.z = clampf(at.z, -half + 2.0, half - 2.0)
		var blocked := Vector2(at.x - around.x, at.z - around.z).length() < 4.0
		for box in solids:
			if (box as AABB).grow(1.0).has_point(Vector3(at.x, clampf(1.0, box.position.y, box.end.y), at.z)):
				blocked = true
		if not blocked:
			break
	return at

func _on_enemy_gone() -> void:
	# tree_exited also fires on scene teardown; ignore it then.
	if not _running or not is_inside_tree():
		return
	alive -= 1
	if alive <= 0:
		await get_tree().create_timer(wave_delay).timeout
		_start_next_wave()
