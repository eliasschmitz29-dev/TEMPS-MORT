class_name Bullet
extends Node3D
## Balle physique visible (jamais de hitscan, GDD §5).
##
## Elle avance en TEMPS MONDE (delta de _physics_process, déjà mis à l'échelle) :
## à l'arrêt du joueur, elle est quasi figée en l'air.
## Détection continue : à chaque tick, un rayon couvre exactement le segment
## parcouru. Aucune balle ne peut traverser un mur, quelle que soit sa vitesse.
## Gérée par un ProjectilePool : on ne crée ni ne détruit de nœud en jeu.

signal expired(bullet: Bullet)

## Durée de vie maximale en secondes MONDE (une balle perdue finit par disparaître).
@export var max_lifetime: float = 8.0
## Longueur maximale de la traînée (m).
@export var trail_max_length: float = 3.0

var active: bool = false
var speed: float = 25.0
var direction: Vector3 = Vector3.FORWARD
var collision_mask: int = 0
var shooter: Node = null

var _exclude: Array[RID] = []
var _lifetime: float = 0.0
var _travelled: float = 0.0
var _query := PhysicsRayQueryParameters3D.new()

@onready var _trail: MeshInstance3D = $Trail
@onready var _head: MeshInstance3D = $Head


func _ready() -> void:
	_trail.mesh = _build_trail_mesh()
	deactivate()


## Tire la balle. [param exclude] : corps à ignorer (le tireur lui-même).
func launch(origin: Vector3, dir: Vector3, bullet_speed: float, mask: int,
		exclude: Array[RID] = [], source: Node = null) -> void:
	global_position = origin
	direction = dir.normalized()
	speed = bullet_speed
	collision_mask = mask
	shooter = source
	_exclude = exclude
	_lifetime = 0.0
	_travelled = 0.0
	# Orientation : -Z local vers l'avant, la traînée s'étend vers +Z (derrière).
	var up: Vector3 = Vector3.UP if absf(direction.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	global_basis = Basis.looking_at(direction, up)
	_update_trail()
	active = true
	visible = true
	set_physics_process(true)


func deactivate() -> void:
	active = false
	visible = false
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	if not active:
		return
	var step: Vector3 = direction * speed * delta
	var from: Vector3 = global_position
	var to: Vector3 = from + step
	_query.from = from
	_query.to = to
	_query.collision_mask = collision_mask
	_query.exclude = _exclude
	_query.collide_with_areas = false
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_query)
	if not hit.is_empty():
		global_position = hit["position"]
		_on_hit(hit)
		return
	global_position = to
	_travelled += step.length()
	_update_trail()
	_lifetime += delta
	if _lifetime >= max_lifetime:
		_expire()


func _on_hit(hit: Dictionary) -> void:
	var collider: Object = hit["collider"]
	if collider != null and collider.has_method(&"take_bullet_hit"):
		collider.call(&"take_bullet_hit", self, hit["position"], hit["normal"])
	_expire()


func _expire() -> void:
	deactivate()
	expired.emit(self)


func _update_trail() -> void:
	var length: float = clampf(_travelled, 0.001, trail_max_length)
	_trail.scale = Vector3(1.0, 1.0, length)


## Ruban plat : largeur 1 sur X (±0,5), longueur 1 sur +Z. UV.y = 0 à la tête.
static func _build_trail_mesh() -> ArrayMesh:
	var verts := PackedVector3Array([
		Vector3(-0.5, 0, 0), Vector3(0.5, 0, 0), Vector3(-0.5, 0, 1), Vector3(0.5, 0, 1)])
	var uvs := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)])
	var indices := PackedInt32Array([0, 2, 1, 1, 2, 3])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	# Le ruban est déformé dans le shader : AABB généreuse pour éviter un culling erroné.
	mesh.custom_aabb = AABB(Vector3(-0.5, -0.5, -0.1), Vector3(1.0, 1.0, 1.2))
	return mesh
