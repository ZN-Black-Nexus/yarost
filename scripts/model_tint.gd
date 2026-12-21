extends Node3D
## Multiplies every surface colour under this node, so one model can serve several enemy types.

@export var tint := Color.WHITE

static var _cache := {}  # one tinted copy per (material, colour), shared by every enemy

func _ready() -> void:
	for m in find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(i) as BaseMaterial3D
			if mat:
				var key := [mat.get_rid(), tint]
				if not _cache.has(key):
					var copy := mat.duplicate() as BaseMaterial3D
					copy.albedo_color = mat.albedo_color * tint
					_cache[key] = copy
				mi.set_surface_override_material(i, _cache[key])
