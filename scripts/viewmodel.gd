extends Node3D
## Everything the player sees of themself in first person: both weapon holders and the arms.
## Sways with movement and mouse look, plays the melee combo, and keeps the hands on the
## weapons. Weapon holders are posed in camera space.

const FpArms := preload("res://scripts/fp_arms.gd")
const BladeTrail := preload("res://scripts/blade_trail.gd")

## Sword held up and ready.
const MELEE_REST := [Vector3(0.24, -0.27, -0.48), Vector3(52, 14, -12)]
## Long weapons (scythes, spears) are carried lower so the head stays in view.
const LONG_REST := [Vector3(0.36, -0.40, -0.58), Vector3(36, 26, -24)]
const LONG_LENGTH := 1.2
## Each swing: wind-up, mid (forces the arc through the middle of the screen), end.
const COMBOS := {"combo": [
	[[Vector3(0.40, -0.04, -0.46), Vector3(68, -45, -55)], [Vector3(0.06, -0.21, -0.64), Vector3(30, 8, -70)], [Vector3(-0.26, -0.34, -0.50), Vector3(-12, 70, -75)]],
	[[Vector3(-0.24, -0.08, -0.46), Vector3(55, 62, 55)], [Vector3(0.04, -0.22, -0.64), Vector3(30, -8, 75)], [Vector3(0.42, -0.32, -0.50), Vector3(-10, -62, 80)]],
	[[Vector3(0.14, 0.02, -0.40), Vector3(118, 4, -6)], [Vector3(0.08, -0.10, -0.62), Vector3(35, 4, -4)], [Vector3(0.04, -0.40, -0.62), Vector3(-48, 4, 0)]],
	],
	# Short quick thrusts, one hand, alternating sides.
	"stab": [
		[[Vector3(0.22, -0.24, -0.30), Vector3(12, 8, -16)], [Vector3(0.16, -0.23, -0.54), Vector3(6, 6, -12)], [Vector3(0.10, -0.22, -0.80), Vector3(2, 4, -8)]],
		[[Vector3(0.10, -0.30, -0.32), Vector3(-6, -6, 18)], [Vector3(0.12, -0.26, -0.56), Vector3(-2, -2, 14)], [Vector3(0.14, -0.20, -0.82), Vector3(0, 2, 8)]],
		[[Vector3(0.30, -0.12, -0.34), Vector3(34, 10, -22)], [Vector3(0.18, -0.20, -0.56), Vector3(14, 6, -14)], [Vector3(0.08, -0.30, -0.78), Vector3(-6, 4, -6)]],
	],
	# Huge horizontal sweeps, alternating direction.
	"wide": [
		[[Vector3(0.55, -0.12, -0.36), Vector3(24, -85, -80)], [Vector3(0.05, -0.24, -0.66), Vector3(24, 0, -88)], [Vector3(-0.50, -0.20, -0.40), Vector3(26, 85, -96)]],
		[[Vector3(-0.50, -0.20, -0.40), Vector3(26, 85, 96)], [Vector3(0.05, -0.24, -0.66), Vector3(24, 0, 88)], [Vector3(0.55, -0.12, -0.36), Vector3(24, -85, 80)]],
	],
	# Heavy slams from above.
	"overhead": [
		[[Vector3(0.14, 0.04, -0.38), Vector3(122, 4, -6)], [Vector3(0.08, -0.10, -0.62), Vector3(38, 4, -4)], [Vector3(0.04, -0.42, -0.66), Vector3(-52, 4, 0)]],
		[[Vector3(0.30, 0.02, -0.40), Vector3(116, -24, -30)], [Vector3(0.12, -0.12, -0.62), Vector3(36, -10, -16)], [Vector3(-0.04, -0.42, -0.66), Vector3(-50, 18, 14)]],
	],
}
const RESTING_LEFT := {"point": Vector3(-0.2, -0.36, -0.36), "fingers": Vector3(0.3, -0.3, -1.0), "thumb": Vector3(0.0, 1.0, 0.2)}
const COMBO_RESET := 0.9  # seconds without swinging before the combo starts over
# Grips, in weapon-holder space (see fp_arms.gd).
const GRIPS := {
	"gun": {
		"r": [Vector3(0.0, -0.075, 0.035), Vector3(-0.25, 0.0, -1.0), Vector3(0.0, 1.0, 0.25)],
		"l": [Vector3(-0.02, -0.1, 0.025), Vector3(0.75, -0.1, -0.65), Vector3(0.0, 1.0, 0.25)],
	},
	"melee": {
		"r": [Vector3(0.0, 0.0, -0.01), Vector3(-0.6, -0.8, 0.0), Vector3(0.0, 0.0, -1.0)],
		"l": [Vector3(0.0, 0.0, 0.09), Vector3(0.6, -0.8, 0.0), Vector3(0.0, 0.0, -1.0)],
	},
}

var arms: Node3D
var combos: Array = []
var _def := {}
var _rest: Array = MELEE_REST
var combo_step := -1
## When set, overrides the left hand's grip (already in camera space), e.g. to grab an enemy.
var left_override := {}
var _gun: Node3D
var _melee: Node3D
var _combo_left := 0.0
var _swing: Tween
var _bob := 0.0
var _sway := Vector3.ZERO
var _tilt := Vector3.ZERO
var _look := Vector2.ZERO

## Takes over the existing weapon holders (children of `pivot`) so they sway with the arms.
func setup(gun: Node3D, melee: Node3D, muzzle: Node3D, melee_def: Dictionary = {}, character: Dictionary = {}) -> void:
	name = "ViewRig"
	_def = melee_def
	combos = COMBOS.get(str(melee_def.get("style", "combo")), COMBOS["combo"])
	_gun = gun
	_melee = melee
	for n in [gun, melee, muzzle]:
		n.get_parent().remove_child(n)
		add_child(n)
	_rest = LONG_REST if float(_def.get("length", 0.8)) > LONG_LENGTH else MELEE_REST
	_pose(_melee, _rest)
	arms = FpArms.new()
	arms.name = "Arms"
	add_child(arms)
	if not arms.setup(character):
		arms.queue_free()
		arms = null

func add_look(relative: Vector2) -> void:
	_look += relative

## Called each frame: velocity in the player's local space, and which weapon is out.
func animate(delta: float, local_velocity: Vector3, grounded: bool, weapon_id: String) -> void:
	_combo_left -= delta
	var flat := Vector2(local_velocity.x, local_velocity.z).length()
	if grounded and flat > 1.0:
		_bob += delta * minf(flat, 14.0) * 1.1
	var moving := 1.0 if grounded and flat > 1.0 else 0.0
	var bob := Vector3(cos(_bob) * 0.012, -absf(sin(_bob)) * 0.014, 0.0) * moving
	var lag := Vector3(-local_velocity.x * 0.0022 - _look.x * 0.0005, _look.y * 0.0005, -local_velocity.z * 0.0014)
	_look = _look.lerp(Vector2.ZERO, minf(1.0, 12.0 * delta))
	_sway = _sway.lerp(lag.limit_length(0.07), minf(1.0, 12.0 * delta))
	_tilt = _tilt.lerp(Vector3(0, 0, -local_velocity.x * 0.007), minf(1.0, 10.0 * delta))
	if _sway.length() < 0.0005 and flat < 0.1:
		_sway = Vector3.ZERO
		_tilt = Vector3.ZERO
	position = _sway + bob
	rotation = _tilt
	_update_arms(weapon_id)

func _update_arms(weapon_id: String) -> void:
	if arms == null or not visible:
		return
	var holder := _melee if weapon_id == "melee" else _gun
	arms.visible = holder.visible
	if not holder.visible:
		return
	var grips: Dictionary = GRIPS.get(weapon_id, GRIPS["gun"])
	arms.reach("r", grip_on(holder, grips["r"]))
	var left := left_override
	if left.is_empty():
		if weapon_id == "melee" and not bool(_def.get("two_handed", true)):
			left = RESTING_LEFT  # one-handed weapon: the other hand hangs ready
		elif weapon_id == "melee":
			var g: Array = (grips["l"] as Array).duplicate()
			g[0] = Vector3(0, 0, float(_def.get("off_hand", 0.09)))
			left = grip_on(holder, g)
		else:
			left = grip_on(holder, grips["l"])
	arms.reach("l", left)

static func grip_on(holder: Node3D, g: Array) -> Dictionary:
	var t := holder.transform
	return {"point": t * (g[0] as Vector3), "fingers": t.basis * (g[1] as Vector3), "thumb": t.basis * (g[2] as Vector3)}

static func _pose(node: Node3D, key: Array) -> void:
	node.position = key[0]
	node.quaternion = _quat(key[1])

static func _quat(degrees: Vector3) -> Quaternion:
	return Quaternion.from_euler(degrees * PI / 180.0)

func _to(tween: Tween, node: Node3D, key: Array, time: float, trans: int = Tween.TRANS_SINE, ease: int = Tween.EASE_IN_OUT) -> void:
	tween.tween_property(node, "position", key[0], time).set_trans(trans).set_ease(ease)
	tween.parallel().tween_property(node, "quaternion", _quat(key[1]), time).set_trans(trans).set_ease(ease)

## The next swing of the three-hit combo. `speed` shortens it on fast difficulties.
func swing(speed: float, trail_parent: Node3D) -> void:
	combo_step = (combo_step + 1) % combos.size() if _combo_left > 0.0 else 0
	_combo_left = COMBO_RESET
	var keys: Array = combos[combo_step]
	if _swing and _swing.is_valid():
		_swing.kill()
	var windup: float = _def.get("windup", 1.0)
	var strike: float = _def.get("strike", 1.0)
	var recovery: float = _def.get("recovery", 1.0)
	_swing = create_tween()
	_to(_swing, _melee, keys[0], 0.05 * windup / speed, Tween.TRANS_QUAD, Tween.EASE_OUT)
	_swing.tween_callback(_start_trail.bind(speed / strike, trail_parent))
	_to(_swing, _melee, keys[1], 0.045 * strike / speed, Tween.TRANS_LINEAR)
	_to(_swing, _melee, keys[2], 0.06 * strike / speed, Tween.TRANS_QUAD, Tween.EASE_OUT)
	_swing.tween_interval(0.08 * recovery / speed)  # follow-through hangs for a beat
	_to(_swing, _melee, _rest, 0.18 * recovery / speed)

## Extra shove on the whole view for the heavy shot.
func kick() -> void:
	_sway += Vector3(0, 0.05, 0.16)

## The whirlwind: the blade sweeps the whole width of the view.
func whirl(speed: float, trail_parent: Node3D) -> void:
	if _swing and _swing.is_valid():
		_swing.kill()
	_swing = create_tween()
	_to(_swing, _melee, [Vector3(0.52, -0.14, -0.42), Vector3(30, -90, -88)], 0.05 / speed, Tween.TRANS_QUAD, Tween.EASE_OUT)
	_swing.tween_callback(_start_trail.bind(speed, trail_parent))
	_to(_swing, _melee, [Vector3(0.05, -0.22, -0.66), Vector3(22, 0, -90)], 0.05 / speed, Tween.TRANS_LINEAR)
	_to(_swing, _melee, [Vector3(-0.42, -0.18, -0.42), Vector3(30, 90, -92)], 0.06 / speed, Tween.TRANS_LINEAR)
	_swing.tween_interval(0.1 / speed)
	_to(_swing, _melee, _rest, 0.2 / speed)

## A glory kill's choreography from data: rows of [seconds, position, rotation degrees, ease] or
## [seconds] to hold still, then back to rest.
func play_moves(weapon_id: String, moves: Array) -> void:
	if _swing and _swing.is_valid():
		_swing.kill()
	_swing = create_tween()
	var node: Node3D = _melee if weapon_id == "melee" else _gun
	var rest: Array = _rest if weapon_id == "melee" else [_gun.position, _gun.rotation_degrees]
	for m in moves:
		if m.size() == 1:
			_swing.tween_interval(float(m[0]))
			continue
		var trans := Tween.TRANS_SINE
		var ease := Tween.EASE_IN_OUT
		match str(m[3]) if m.size() > 3 else "smooth":
			"out":
				trans = Tween.TRANS_QUAD
				ease = Tween.EASE_OUT
			"in":
				trans = Tween.TRANS_QUAD
				ease = Tween.EASE_IN
			"snap":
				trans = Tween.TRANS_EXPO
				ease = Tween.EASE_IN
			"pop":
				trans = Tween.TRANS_EXPO
				ease = Tween.EASE_OUT
		_to(_swing, node, [m[1], m[2]], maxf(0.001, float(m[0])), trans, ease)
	_to(_swing, node, rest, 0.18)

## Execution choreography; the blow lands at `impact` seconds.
func execute(weapon_id: String, impact: float) -> void:
	if _swing and _swing.is_valid():
		_swing.kill()
	_swing = create_tween()
	if weapon_id == "melee":
		# Draw back, run them through, twist, rip out sideways.
		_to(_swing, _melee, [Vector3(0.36, -0.16, -0.30), Vector3(4, 14, -20)], impact - 0.04, Tween.TRANS_QUAD, Tween.EASE_OUT)
		_to(_swing, _melee, [Vector3(0.07, -0.30, -0.74), Vector3(6, 10, -35)], 0.04, Tween.TRANS_EXPO, Tween.EASE_IN)
		_to(_swing, _melee, [Vector3(0.07, -0.28, -0.70), Vector3(10, 10, 55)], 0.16)
		_to(_swing, _melee, [Vector3(0.52, -0.02, -0.46), Vector3(40, -75, -60)], 0.09, Tween.TRANS_QUAD, Tween.EASE_IN)
		_swing.tween_interval(0.1)
		_to(_swing, _melee, _rest, 0.18)
	else:
		# Raise the pistol, jam it into their face, fire, ride the recoil.
		var rest := [_gun.position, _gun.rotation_degrees]
		_to(_swing, _gun, [Vector3(0.26, -0.06, -0.40), Vector3(28, 14, 30)], impact - 0.07, Tween.TRANS_QUAD, Tween.EASE_OUT)
		_to(_swing, _gun, [Vector3(0.08, -0.13, -0.58), Vector3(4, 8, 68)], 0.07, Tween.TRANS_EXPO, Tween.EASE_IN)
		_to(_swing, _gun, [Vector3(0.17, 0.0, -0.44), Vector3(55, 10, 75)], 0.07, Tween.TRANS_EXPO, Tween.EASE_OUT)
		_swing.tween_interval(0.22)
		_to(_swing, _gun, rest, 0.2)

func _start_trail(speed: float, parent: Node3D) -> void:
	var trail := BladeTrail.new()
	trail.name = "SlashArc"
	trail.blade = _melee
	trail.time_scale = speed
	trail.tip = Vector3(0, 0, -float(_def.get("length", 0.8)))
	parent.add_child(trail)
