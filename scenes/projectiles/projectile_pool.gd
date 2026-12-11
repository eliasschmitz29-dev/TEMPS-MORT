class_name ProjectilePool
extends Node3D
## Pool de balles : tout est instancié au chargement du niveau, puis recyclé.
## Aucune allocation pendant le jeu (pas d'à-coups de GC, pas de compilation de
## shader tardive : les balles sont préchauffées dès le départ).
##
## Les tireurs trouvent le pool via le groupe `projectile_pool`.

@export var bullet_scene: PackedScene = preload("res://scenes/projectiles/bullet.tscn")
## Nombre de balles créées d'avance.
@export var prewarm_count: int = 48

var _free: Array[Bullet] = []
var _all: Array[Bullet] = []


func _ready() -> void:
	add_to_group(&"projectile_pool")
	for i: int in prewarm_count:
		_create()


## Balle prête à être lancée (agrandit le pool si nécessaire, avec un avertissement).
func acquire() -> Bullet:
	if _free.is_empty():
		push_warning("ProjectilePool épuisé (%d balles) : agrandissement." % _all.size())
		_create()
	return _free.pop_back()


func active_count() -> int:
	return _all.size() - _free.size()


func _create() -> void:
	var bullet: Bullet = bullet_scene.instantiate() as Bullet
	add_child(bullet)
	bullet.top_level = true
	bullet.expired.connect(_on_bullet_expired)
	_all.append(bullet)
	_free.append(bullet)


func _on_bullet_expired(bullet: Bullet) -> void:
	_free.append(bullet)


## Trouve le pool du niveau courant.
static func find_in(tree: SceneTree) -> ProjectilePool:
	return tree.get_first_node_in_group(&"projectile_pool") as ProjectilePool
