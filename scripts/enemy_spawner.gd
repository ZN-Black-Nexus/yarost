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
		var enemy := _pick_scene(wave).instantiate() as Node3D
		var angle := randf() * TAU
		var radius := randf_range(min_radius, max_radius)
		# Set the position BEFORE add_child: otherwise the enemy exists at the origin for a
		# physics frame and can shove a player standing there.
		enemy.position = to_local(Vector3(
			player.global_position.x + cos(angle) * radius, 1.0,
			player.global_position.z + sin(angle) * radius))
		add_child(enemy)
		enemy.tree_exited.connect(_on_enemy_gone)
	wave_started.emit(wave)

func scenes_for_wave(wave_number: int) -> Array[PackedScene]:
	var out: Array[PackedScene] = []
	for i in enemy_scenes.size():
		if enemy_min_waves[i] <= wave_number:
			out.append(enemy_scenes[i])
	return out

func _pick_scene(wave_number: int) -> PackedScene:
	var pool := scenes_for_wave(wave_number)
	return pool[randi() % pool.size()]

func _on_enemy_gone() -> void:
	# tree_exited also fires on scene teardown; ignore it then.
	if not _running or not is_inside_tree():
		return
	alive -= 1
	if alive <= 0:
		await get_tree().create_timer(wave_delay).timeout
		_start_next_wave()
