extends Node3D
class_name TerrainGenerator

## Procedural desert terrain built from noise + broad dune waves.

@export var terrain_size: Vector2 = Vector2(260.0, 260.0)
@export_range(24, 260, 1) var resolution: int = 140
@export_range(0.5, 30.0, 0.1) var height_scale: float = 11.5
@export_range(0.001, 0.2, 0.001) var noise_frequency: float = 0.02

var current_seed: int = 1337

var _noise := FastNoiseLite.new()
var _mesh_instance: MeshInstance3D
var _material: StandardMaterial3D

func _ready() -> void:
	_ensure_nodes()
	generate(current_seed)

func _ensure_nodes() -> void:
	if _mesh_instance == null:
		_mesh_instance = MeshInstance3D.new()
		_mesh_instance.name = "TerrainMesh"
		add_child(_mesh_instance)

	if _material == null:
		_material = StandardMaterial3D.new()
		_material.albedo_color = Color(0.86, 0.74, 0.48)
		_material.roughness = 0.95
		_material.metallic = 0.0
		_material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		_material.vertex_color_use_as_albedo = false

func generate(seed_value: int) -> void:
	current_seed = seed_value
	_noise.seed = current_seed
	_noise.frequency = noise_frequency
	_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_noise.fractal_octaves = 4
	_noise.fractal_gain = 0.5
	_noise.fractal_lacunarity = 2.0

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var half := terrain_size * 0.5
	for z in range(resolution):
		for x in range(resolution):
			var u0 := float(x) / float(resolution)
			var v0 := float(z) / float(resolution)
			var u1 := float(x + 1) / float(resolution)
			var v1 := float(z + 1) / float(resolution)

			var p00 := Vector3(lerp(-half.x, half.x, u0), _sample_height(lerp(-half.x, half.x, u0), lerp(-half.y, half.y, v0)), lerp(-half.y, half.y, v0))
			var p10 := Vector3(lerp(-half.x, half.x, u1), _sample_height(lerp(-half.x, half.x, u1), lerp(-half.y, half.y, v0)), lerp(-half.y, half.y, v0))
			var p01 := Vector3(lerp(-half.x, half.x, u0), _sample_height(lerp(-half.x, half.x, u0), lerp(-half.y, half.y, v1)), lerp(-half.y, half.y, v1))
			var p11 := Vector3(lerp(-half.x, half.x, u1), _sample_height(lerp(-half.x, half.x, u1), lerp(-half.y, half.y, v1)), lerp(-half.y, half.y, v1))

			st.set_uv(Vector2(u0, v0))
			st.add_vertex(p00)
			st.set_uv(Vector2(u1, v0))
			st.add_vertex(p10)
			st.set_uv(Vector2(u1, v1))
			st.add_vertex(p11)

			st.set_uv(Vector2(u0, v0))
			st.add_vertex(p00)
			st.set_uv(Vector2(u1, v1))
			st.add_vertex(p11)
			st.set_uv(Vector2(u0, v1))
			st.add_vertex(p01)

	st.generate_normals()
	st.generate_tangents()
	var mesh := st.commit()
	mesh.surface_set_material(0, _material)
	_mesh_instance.mesh = mesh

func _sample_height(x: float, z: float) -> float:
	var n := _noise.get_noise_2d(x, z)
	var broad_dune := sin(x * 0.028) * 0.75 + cos(z * 0.023) * 0.55
	var cross_wave := sin((x + z) * 0.016) * 0.35
	return (n * 0.75 + broad_dune * 0.2 + cross_wave * 0.15) * height_scale

func get_height_at(world_x: float, world_z: float) -> float:
	return _sample_height(world_x, world_z)

func get_half_extent() -> Vector2:
	return terrain_size * 0.5
