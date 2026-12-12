class_name Sfx
extends RefCounted
## One-shot sound effects from res://assets/sfx/<name>.wav. Fire and forget: the player node
## cleans itself up. Volume follows GameSettings.sfx_volume (0 = muted).

static var _cache := {}

static func play(from: Node, sfx_name: String, volume_db: float = 0.0, pitch_variance: float = 0.08) -> AudioStreamPlayer:
	if GameSettings.sfx_volume <= 0.001 or from == null or not from.is_inside_tree():
		return null
	var stream: AudioStream = _cache.get(sfx_name)
	if stream == null:
		var path := "res://assets/sfx/%s.wav" % sfx_name
		if not ResourceLoader.exists(path):
			return null
		stream = load(path)
		_cache[sfx_name] = stream
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = volume_db + linear_to_db(GameSettings.sfx_volume)
	p.pitch_scale = 1.0 + randf_range(-pitch_variance, pitch_variance)
	from.get_tree().root.add_child(p)
	p.play()
	p.finished.connect(p.queue_free)
	return p
