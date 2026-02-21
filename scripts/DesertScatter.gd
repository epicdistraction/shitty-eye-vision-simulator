extends Node3D
class_name DesertScatter

## Procedurally scatters simple low-poly desert vegetation props.

@export var cactus_count: int = 70
@export var tumbleweed_count: int = 90
@export var shrub_count: int = 110
@export var tree_count: int = 36

var _terrain = null
var current_seed: int = 1337

var _mat_cactus: StandardMaterial3D
var _mat_tumbleweed: StandardMaterial3D
var _mat_shrub: StandardMaterial3D
var _mat_tree_trunk: StandardMaterial3D
var _mat_tree_leaves: StandardMaterial3D

func _ready() -> void:
	_setup_materials()

func set_terrain(terrain) -> void:
	_terrain = terrain

func regenerate(seed_value: int) -> void:
	current_seed = seed_value
	_clear_existing()
	if _terrain == null:
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = int(seed_value) * 9931 + 67

	_spawn_type(rng, cactus_count, _build_cactus)
	_spawn_type(rng, tumbleweed_count, _build_tumbleweed)
	_spawn_type(rng, shrub_count, _build_shrub)
	_spawn_type(rng, tree_count, _build_mesquite)

func _setup_materials() -> void:
	_mat_cactus = StandardMaterial3D.new()
	_mat_cactus.albedo_color = Color(0.21, 0.42, 0.24)
	_mat_cactus.roughness = 0.86

	_mat_tumbleweed = StandardMaterial3D.new()
	_mat_tumbleweed.albedo_color = Color(0.57, 0.43, 0.26)
	_mat_tumbleweed.roughness = 1.0

	_mat_shrub = StandardMaterial3D.new()
	_mat_shrub.albedo_color = Color(0.42, 0.52, 0.33)
	_mat_shrub.roughness = 0.92

	_mat_tree_trunk = StandardMaterial3D.new()
	_mat_tree_trunk.albedo_color = Color(0.35, 0.26, 0.18)
	_mat_tree_trunk.roughness = 0.94

	_mat_tree_leaves = StandardMaterial3D.new()
	_mat_tree_leaves.albedo_color = Color(0.38, 0.46, 0.29)
	_mat_tree_leaves.roughness = 0.9

func _clear_existing() -> void:
	for child in get_children():
		child.queue_free()

func _spawn_type(rng: RandomNumberGenerator, count: int, builder: Callable) -> void:
	for i in range(count):
		var p := _sample_position(rng)
		var y: float = float(_terrain.get_height_at(p.x, p.y))
		var node: Node3D = builder.call(rng)
		add_child(node)
		node.position = Vector3(p.x, y, p.y)
		node.rotation.y = rng.randf_range(0.0, TAU)

func _sample_position(rng: RandomNumberGenerator) -> Vector2:
	var extent = _terrain.get_half_extent()
	var band_roll := rng.randf()
	var distance := 0.0
	if band_roll < 0.33:
		distance = rng.randf_range(10.0, 42.0)
	elif band_roll < 0.74:
		distance = rng.randf_range(42.0, 112.0)
	else:
		distance = rng.randf_range(112.0, min(extent.x, extent.y) * 0.95)

	var angle := rng.randf_range(0.0, TAU)
	var x := cos(angle) * distance + rng.randf_range(-6.0, 6.0)
	var z := sin(angle) * distance + rng.randf_range(-6.0, 6.0)
	x = clamp(x, -extent.x + 3.0, extent.x - 3.0)
	z = clamp(z, -extent.y + 3.0, extent.y - 3.0)
	return Vector2(x, z)

func _build_cactus(rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	var scale_factor := rng.randf_range(0.8, 1.55)

	var trunk := MeshInstance3D.new()
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.32 * scale_factor
	trunk_mesh.bottom_radius = 0.38 * scale_factor
	trunk_mesh.height = 3.8 * scale_factor
	trunk_mesh.radial_segments = 7
	trunk.mesh = trunk_mesh
	trunk.material_override = _mat_cactus
	trunk.position.y = trunk_mesh.height * 0.5
	root.add_child(trunk)

	for side in [-1.0, 1.0]:
		if rng.randf() < 0.85:
			var arm := MeshInstance3D.new()
			var arm_mesh := CylinderMesh.new()
			arm_mesh.top_radius = 0.16 * scale_factor
			arm_mesh.bottom_radius = 0.18 * scale_factor
			arm_mesh.height = rng.randf_range(1.4, 2.1) * scale_factor
			arm_mesh.radial_segments = 6
			arm.mesh = arm_mesh
			arm.material_override = _mat_cactus
			arm.rotation.z = side * deg_to_rad(83.0)
			arm.position = Vector3(side * 0.45 * scale_factor, rng.randf_range(1.5, 2.4) * scale_factor, 0.0)
			root.add_child(arm)

	return root

func _build_tumbleweed(rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	var mesh_instance := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = rng.randf_range(0.22, 0.48)
	sphere.height = sphere.radius * 2.0
	sphere.radial_segments = 8
	sphere.rings = 6
	mesh_instance.mesh = sphere
	mesh_instance.material_override = _mat_tumbleweed
	mesh_instance.position.y = sphere.radius * 0.9
	root.add_child(mesh_instance)
	root.rotation_degrees = Vector3(rng.randf_range(-12.0, 12.0), rng.randf_range(0.0, 360.0), rng.randf_range(-12.0, 12.0))
	return root

func _build_shrub(rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	var base_scale := rng.randf_range(0.7, 1.45)
	for i in range(3):
		var puff := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = rng.randf_range(0.25, 0.5) * base_scale
		sphere.height = sphere.radius * 2.0
		sphere.radial_segments = 8
		sphere.rings = 6
		puff.mesh = sphere
		puff.material_override = _mat_shrub
		puff.position = Vector3(rng.randf_range(-0.28, 0.28), sphere.radius * 0.85, rng.randf_range(-0.28, 0.28))
		root.add_child(puff)
	return root

func _build_mesquite(rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	var trunk_height := rng.randf_range(1.8, 3.2)
	var trunk := MeshInstance3D.new()
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.13
	trunk_mesh.bottom_radius = 0.22
	trunk_mesh.height = trunk_height
	trunk_mesh.radial_segments = 7
	trunk.mesh = trunk_mesh
	trunk.material_override = _mat_tree_trunk
	trunk.position.y = trunk_height * 0.5
	root.add_child(trunk)

	var canopy := MeshInstance3D.new()
	var canopy_mesh := SphereMesh.new()
	canopy_mesh.radius = rng.randf_range(1.0, 1.8)
	canopy_mesh.height = canopy_mesh.radius * 1.45
	canopy_mesh.radial_segments = 9
	canopy_mesh.rings = 6
	canopy.mesh = canopy_mesh
	canopy.material_override = _mat_tree_leaves
	canopy.position = Vector3(0.0, trunk_height + canopy_mesh.radius * 0.35, 0.0)
	canopy.scale = Vector3(1.3, 0.62, 1.05)
	root.add_child(canopy)

	return root
