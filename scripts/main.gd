extends Node3D
## Wires player / spawner / HUD together and handles restart.

@onready var player = $Player
@onready var spawner = $EnemySpawner
@onready var hud = $HUD

func _ready() -> void:
	Engine.time_scale = 1.0  # a hit-stop must never survive a restart
	ThemeLoader.apply_to_world(self)
	ArenaBuilder.apply(self, ContentDefs.selected_arena())
	spawner.wave_started.connect(hud.set_wave)
	player.died.connect(_on_player_died)
	hud.restart_requested.connect(restart)
	hud.menu_requested.connect(func(): get_tree().change_scene_to_file("res://scenes/main_menu.tscn"))

func _on_player_died() -> void:
	var wave: int = spawner.wave if is_instance_valid(spawner) else 0
	hud.show_game_over(wave)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		restart()

func restart() -> void:
	if not player.dead:
		return
	get_tree().reload_current_scene()
