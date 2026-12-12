class_name ShardField
extends MultiMeshInstance3D
## Éclats de verre des ennemis brisés (GDD §6) : un seul MultiMesh pour tout le niveau,
## donc un seul appel de rendu, et aucune création de nœud en jeu (pool fixe).
##
## Simulation balistique simple en TEMPS MONDE (delta mis à l'échelle) : à l'arrêt du joueur, les
## éclats restent suspendus dans l'air. Rebond sur le sol (hauteur relevée au moment du bris),
## puis disparition par réduction d'échelle (pas de transparence à trier).

const MAX_SHARDS: int = 320
const GRAVITY: float = 14.0
const LIFETIME: float = 6.5
const FADE_TIME: float = 1.4
const BOUNCE: float = 0.32
const FRICTION: float = 0.55
const GLASS_SHADER: Shader = preload("res://shaders/glass_enemy.gdshader")

var _pos: PackedVector3Array = PackedVector3Array()
var _vel: PackedVector3Array = PackedVector3Array()
var _axis: PackedVector3Array = PackedVector3Array()
var _spin: PackedFloat32Array = PackedFloat32Array()
var _angle: PackedFloat32Array = PackedFloat32Array()
var _life: PackedFloat32Array = PackedFloat32Array()
var _floor: PackedFloat32Array = PackedFloat32Array()
var _size: PackedFloat32Array = PackedFloat32Array()
var _count: int = 0
var _floor_query := PhysicsRayQueryParameters3D.new()


func _ready() -> void:
	add_to_group(&"shard_field")
	top_level = true
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _build_shard_mesh()
	mm.instance_count = MAX_SHARDS
	mm.visible_instance_count = 0
	multimesh = mm
	var mat := ShaderMaterial.new()
	mat.shader = GLASS_SHADER
	mat.set_shader_parameter(&"base_alpha", 0.72)
	mat.set_shader_parameter(&"core_glow", 0.7)
	material_override = mat
	# AABB large : les éclats peuvent être n'importe où dans le niveau.
	custom_aabb = AABB(Vector3(-200, -50, -200), Vector3(400, 150, 400))
	_pos.resize(MAX_SHARDS)
	_vel.resize(MAX_SHARDS)
	_axis.resize(MAX_SHARDS)
	_spin.resize(MAX_SHARDS)
	_angle.resize(MAX_SHARDS)
	_life.resize(MAX_SHARDS)
	_floor.resize(MAX_SHARDS)
	_size.resize(MAX_SHARDS)


## Brise un corps : [param count] éclats répartis dans un volume autour de [param center],
## projetés surtout dans le sens de l'impact [param push].
func burst(center: Vector3, push: Vector3, count: int, height: float = 1.7) -> void:
	var floor_y: float = _ground_below(center + Vector3.UP * 0.5)
	for i: int in count:
		if _count >= MAX_SHARDS:
			_remove(0)
		var k: int = _count
		_count += 1
		var offset := Vector3(randf_range(-0.28, 0.28), randf_range(0.0, height), randf_range(-0.28, 0.28))
		_pos[k] = Vector3(center.x, floor_y, center.z) + offset
		var outward := Vector3(offset.x, 0.0, offset.z).normalized()
		_vel[k] = push * randf_range(0.5, 1.4) + outward * randf_range(1.0, 3.5) + Vector3.UP * randf_range(1.0, 4.5)
		_axis[k] = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized()
		_spin[k] = randf_range(-14.0, 14.0)
		_angle[k] = randf() * TAU
		_life[k] = 0.0
		_floor[k] = floor_y
		_size[k] = randf_range(0.5, 1.35)
	multimesh.visible_instance_count = _count
	_write_all()


func active_count() -> int:
	return _count


## Position d'un éclat actif (tests : le serveur de rendu factice ne conserve pas les transformations).
func shard_position(index: int) -> Vector3:
	return _pos[index]


func _physics_process(delta: float) -> void:
	if _count == 0:
		return
	var i: int = 0
	while i < _count:
		_life[i] += delta
		if _life[i] >= LIFETIME:
			_remove(i)
			continue
		var v: Vector3 = _vel[i]
		v.y -= GRAVITY * delta
		var p: Vector3 = _pos[i] + v * delta
		if p.y < _floor[i] + 0.02:
			p.y = _floor[i] + 0.02
			if v.y < 0.0:
				v.y = -v.y * BOUNCE
				v.x *= FRICTION
				v.z *= FRICTION
				_spin[i] *= 0.5
		_vel[i] = v
		_pos[i] = p
		_angle[i] += _spin[i] * delta
		i += 1
	multimesh.visible_instance_count = _count
	_write_all()


func _write_all() -> void:
	for i: int in _count:
		var fade: float = clampf((LIFETIME - _life[i]) / FADE_TIME, 0.0, 1.0)
		var s: float = _size[i] * fade
		var basis := Basis(_axis[i], _angle[i]).scaled(Vector3(s, s, s))
		multimesh.set_instance_transform(i, Transform3D(basis, _pos[i]))


func _remove(i: int) -> void:
	var last: int = _count - 1
	_pos[i] = _pos[last]
	_vel[i] = _vel[last]
	_axis[i] = _axis[last]
	_spin[i] = _spin[last]
	_angle[i] = _angle[last]
	_life[i] = _life[last]
	_floor[i] = _floor[last]
	_size[i] = _size[last]
	_count = last


func _ground_below(from: Vector3) -> float:
	_floor_query.from = from
	_floor_query.to = from + Vector3.DOWN * 6.0
	_floor_query.collision_mask = 1
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_floor_query)
	return from.y - 6.0 if hit.is_empty() else (hit["position"] as Vector3).y


## Éclat : petit tétraèdre irrégulier (4 faces), facettes nettes.
static func _build_shard_mesh() -> ArrayMesh:
	var a := Vector3(0.0, 0.11, 0.0)
	var b := Vector3(-0.06, -0.03, 0.035)
	var c := Vector3(0.07, -0.02, 0.03)
	var d := Vector3(0.0, -0.035, -0.07)
	var verts := PackedVector3Array([a, b, c, a, c, d, a, d, b, b, d, c])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v: Vector3 in verts:
		st.add_vertex(v)
	st.generate_normals()
	return st.commit()
