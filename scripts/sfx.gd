class_name Sfx
extends RefCounted
## One-shot sound effects from res://assets/sfx/<name>.wav. Fire and forget: the player node
## cleans itself up. Volume follows GameSettings.sfx_volume (0 = muted).

static var _cache := {}
static var _generation := -1

## A mod's sounds/<name>.wav or .ogg replaces the built-in sound of that name (later mods win);
## weapons can also name sounds of their own.
static func find(sfx_name: String) -> AudioStream:
	var gen := ModRegistry.current_generation()
	if gen != _generation:
		_cache.clear()
		_generation = gen
	if _cache.has(sfx_name):
		return _cache[sfx_name]
	var stream: AudioStream = null
	for mod in ModRegistry.enabled_mods():
		var base := "%s/sounds/%s" % [mod["dir"], sfx_name]
		if FileAccess.file_exists(base + ".wav"):
			stream = AudioStreamWAV.load_from_file(ProjectSettings.globalize_path(base + ".wav"))
		elif FileAccess.file_exists(base + ".ogg"):
			stream = AudioStreamOggVorbis.load_from_file(ProjectSettings.globalize_path(base + ".ogg"))
	var path := "res://assets/sfx/%s.wav" % sfx_name
	if stream == null and ResourceLoader.exists(path):
		stream = load(path)
	_cache[sfx_name] = stream
	return stream

static func play(from: Node, sfx_name: String, volume_db: float = 0.0, pitch_variance: float = 0.08) -> AudioStreamPlayer:
	if GameSettings.sfx_volume <= 0.001 or from == null or not from.is_inside_tree():
		return null
	var stream := find(sfx_name)
	if stream == null:
		return null
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = volume_db + linear_to_db(GameSettings.sfx_volume)
	p.pitch_scale = 1.0 + randf_range(-pitch_variance, pitch_variance)
	from.get_tree().root.add_child(p)
	p.play()
	p.finished.connect(p.queue_free)
	return p
