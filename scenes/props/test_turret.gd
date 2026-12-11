class_name TestTurret
extends StaticBody3D
## Tourelle de test (phase 1) : tire en continu sur le joueur pour régler le ralenti.
##
## Tout ce qu'elle fait est en TEMPS MONDE (delta mis à l'échelle) : rotation,
## recharge, télégraphie. À l'arrêt du joueur, elle est quasi figée elle aussi.
## Règle de lisibilité (GDD §6) : jamais de tir sans télégraphie. Un laser de
## visée apparaît et s'intensifie pendant `telegraph_time` avant chaque balle.

## Émis quand le laser de visée apparaît (début de la télégraphie).
signal telegraph_started
## Émis au départ de chaque balle.
signal fired(bullet: Bullet)

enum State { COOLDOWN, TELEGRAPH }

## Secondes monde entre deux tirs (après la télégraphie).
@export var fire_interval: float = 1.2
## Secondes monde de télégraphie avant chaque tir (laser visible).
@export var telegraph_time: float = 0.6
## Vitesse des balles en m/s monde (GDD : ~25).
@export var bullet_speed: float = 25.0
## Vitesse de rotation (rad/s monde) : la tourelle suit, sans viser parfaitement.
@export var turn_speed: float = 2.5
## Portée de détection (m).
@export var detection_range: float = 45.0
## Décalage aléatoire du premier tir, pour désynchroniser plusieurs tourelles.
@export var initial_delay_jitter: float = 0.8

## Masque des balles : monde (1) + joueur (2).
const BULLET_MASK: int = 1 | 2
## Masque de la ligne de vue : monde (1) + joueur (2).
const SIGHT_MASK: int = 1 | 2
const LASER_MAX_ALPHA: float = 0.85

var state: State = State.COOLDOWN
var _timer: float = 0.0
var _target: Player = null
var _laser_material: StandardMaterial3D
var _sight_query := PhysicsRayQueryParameters3D.new()

@onready var _pivot: Node3D = $Pivot
@onready var _muzzle: Marker3D = $Pivot/Muzzle
@onready var _laser: MeshInstance3D = $Pivot/Muzzle/Laser


func _ready() -> void:
	_timer = fire_interval + randf() * initial_delay_jitter
	_laser_material = _laser.material_override as StandardMaterial3D
	_laser.visible = false


func _physics_process(delta: float) -> void:
	if _target == null or not is_instance_valid(_target):
		_target = get_tree().get_first_node_in_group(&"player") as Player
		if _target == null:
			return
	if _target.is_dead:
		_laser.visible = false
		return
	_track(delta)
	var sees_target: bool = _has_line_of_sight()
	match state:
		State.COOLDOWN:
			_timer -= delta
			if _timer <= 0.0 and sees_target:
				state = State.TELEGRAPH
				_timer = telegraph_time
				_laser.visible = true
				telegraph_started.emit()
		State.TELEGRAPH:
			_timer -= delta
			_update_laser(1.0 - _timer / telegraph_time)
			if _timer <= 0.0:
				_fire()
				state = State.COOLDOWN
				_timer = fire_interval
				_laser.visible = false


func _track(delta: float) -> void:
	var to_target: Vector3 = _target.get_aim_point() - _pivot.global_position
	if to_target.length_squared() < 0.01:
		return
	var desired: Basis = Basis.looking_at(to_target.normalized(), Vector3.UP)
	var current: Quaternion = _pivot.global_basis.get_rotation_quaternion()
	var goal: Quaternion = desired.get_rotation_quaternion()
	var angle: float = current.angle_to(goal)
	if angle < 1e-4:
		return
	var t: float = minf(1.0, turn_speed * delta / angle)
	_pivot.global_basis = Basis(current.slerp(goal, t))


func _has_line_of_sight() -> bool:
	var from: Vector3 = _muzzle.global_position
	var to: Vector3 = _target.get_aim_point()
	if from.distance_to(to) > detection_range:
		return false
	_sight_query.from = from
	_sight_query.to = to
	_sight_query.collision_mask = SIGHT_MASK
	_sight_query.exclude = [get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_sight_query)
	return not hit.is_empty() and hit["collider"] == _target


## Le laser s'étend jusqu'au premier obstacle et s'intensifie avant le tir.
func _update_laser(progress: float) -> void:
	_sight_query.from = _muzzle.global_position
	_sight_query.to = _muzzle.global_position - _muzzle.global_basis.z * detection_range
	_sight_query.collision_mask = SIGHT_MASK
	_sight_query.exclude = [get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_sight_query)
	var length: float = detection_range
	if not hit.is_empty():
		length = _muzzle.global_position.distance_to(hit["position"])
	_laser.scale = Vector3(1.0, 1.0, length)
	_laser.position = Vector3(0.0, 0.0, -length * 0.5)
	var color: Color = _laser_material.albedo_color
	color.a = lerpf(0.15, LASER_MAX_ALPHA, progress * progress)
	_laser_material.albedo_color = color


func _fire() -> void:
	var pool: ProjectilePool = ProjectilePool.find_in(get_tree())
	if pool == null:
		push_warning("TestTurret : aucun ProjectilePool dans le niveau.")
		return
	var bullet: Bullet = pool.acquire()
	var dir: Vector3 = -_muzzle.global_basis.z
	bullet.launch(_muzzle.global_position, dir, bullet_speed, BULLET_MASK, [get_rid()], self)
	fired.emit(bullet)
