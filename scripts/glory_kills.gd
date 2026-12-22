class_name GloryKills
extends RefCounted
## Chooses which glory kill plays, DOOM-style: the weapon in hand, the body part you are looking
## at, and how you came at them (front, behind, from the air) all matter. Variants are data
## (res://data/glory/*.cfg, and <mod>/glory/*.cfg). The most specific match wins; among equals one
## is picked by weight, never the one that just played.

## Set by the Mod Maker's "Test now": always play this one.
static var forced := ""
static var _last := ""

static func all() -> Array:
	return ContentDefs.all("glory").values()

## How well a variant fits: -1 = does not fit, otherwise how many specific things it matches.
static func score(d: Dictionary, ctx: Dictionary) -> float:
	var s := 0.0
	for key in ["weapon", "zone", "approach"]:
		var want := str(d[key])
		if want == "any":
			continue
		if want != str(ctx[key]):
			return -1.0
		s += 1.5 if key == "approach" else 1.0  # how you came at them outranks where you looked
	var style := str(d["melee_style"])
	if style != "any":
		if str(ctx["weapon"]) != "melee" or style != str(ctx["style"]):
			return -1.0
		s += 1.0
	return s

static func candidates(ctx: Dictionary) -> Array:
	var best := -1.0
	var out := []
	for d in all():
		var s := score(d, ctx)
		if s < 0 or float(d["weight"]) <= 0.0:
			continue
		if s > best:
			best = s
			out = []
		if s == best:
			out.append(d)
	return out

## ctx: {weapon: "melee"/"gun", style: melee style, zone: head/torso/legs/arm, approach: front/behind/air}
static func pick(ctx: Dictionary) -> Dictionary:
	if forced != "":
		var f := ContentDefs.get_def("glory", forced)
		if not f.is_empty():
			return f
	var pool := candidates(ctx)
	if pool.size() > 1:
		pool = pool.filter(func(d): return d["id"] != _last)
	if pool.is_empty():
		return {}
	var total := 0.0
	for d in pool:
		total += float(d["weight"])
	var roll := randf() * total
	for d in pool:
		roll -= float(d["weight"])
		if roll <= 0.0:
			return d
	return pool.back()

static func played(d: Dictionary) -> void:
	_last = str(d.get("id", ""))

## Which part of `target` the player is looking at, from the crosshair's height and sideways
## offset where it passes the target.
static func zone_of(eye: Vector3, forward: Vector3, right: Vector3, target: Node3D) -> Dictionary:
	var hh: float = target.half_height()
	var flat := Vector2(forward.x, forward.z).length()
	var to := target.global_position - eye
	to.y = 0.0
	var point := eye + forward * (to.length() / maxf(flat, 0.2))
	var frac := clampf((point.y - (target.global_position.y - hh)) / (2.0 * hh), 0.0, 1.0)
	var lateral := (point - target.global_position).dot(right)
	var zone := "torso"
	if frac > 0.75:
		zone = "head"
	elif frac < 0.4:
		zone = "legs"
	elif absf(lateral) > 0.4:
		zone = "arm"
	return {"zone": zone, "point": point}

## front / behind / air
static func approach_of(player: CharacterBody3D, target: Node3D) -> String:
	if not player.is_on_floor():
		return "air"
	var facing := -target.global_transform.basis.z
	var to_player := player.global_position - target.global_position
	to_player.y = 0.0
	facing.y = 0.0
	if facing.length() > 0.01 and to_player.length() > 0.01 and facing.normalized().dot(to_player.normalized()) < -0.25:
		return "behind"
	return "front"
