class_name GlassEnemy
extends CharacterBody3D
## Ennemi en verre (GDD §6) : silhouette humaine en verre cyan, se brise en éclats à la première balle.
##
## Tout est en TEMPS MONDE (delta mis à l'échelle) : déplacement, réaction, télégraphie, cadence.
## Machine à états : IDLE → ALERT → CHASE ⇄ AIM / MELEE → (STUNNED) → SHATTERED.
## Règle de lisibilité : aucune attaque sans télégraphie (laser + verre qui blanchit).
## Les recrues sans arme foncent et frappent ; les tireurs gardent leurs distances.

signal shattered(enemy: GlassEnemy)
signal telegraph_started
signal fired(direction: Vector3)
signal disarmed

enum State { IDLE, ALERT, CHASE, AIM, MELEE, STUNNED, SHATTERED }

## Arme de départ (null : recrue à mains nues).
@export var start_weapon: WeaponData
@export_group("Comportement (temps monde)")
@export var walk_speed: float = 2.6
@export var rush_speed: float = 3.4
@export var reaction_time: float = 0.6
@export var telegraph_time: float = 0.65
@export var aim_error_degrees: float = 2.5
@export var sight_range: float = 32.0
@export var engage_range: float = 17.0
@export var preferred_range: float = 7.0
@export var melee_range: float = 1.4
@export var melee_windup: float = 0.55
@export var stun_time: float = 1.5
@export var turn_speed: float = 5.0
## Vrai : l'ennemi est en alerte dès le début (il n'attend pas de voir le joueur).
@export var start_alert: bool = false

## Masques : balles ennemies → monde, joueur, ennemis (tir ami, GDD question ouverte) ; vue → monde + joueur.
const BULLET_MASK: int = 1 | 2 | (1 << 2)
const SIGHT_MASK: int = 1 | 2
const GRAVITY: float = 20.0
const SHARD_COUNT: int = 28
const REPATH_INTERVAL: float = 0.25
const FOV_COS: float = 0.2
const NEAR_SENSE: float = 4.0
const LASER_MAX_ALPHA: float = 0.9
const GLASS_SHADER: Shader = preload("res://shaders/glass_enemy.gdshader")

var state: State = State.IDLE
var weapon: WeaponData = null

var _timer: float = 0.0
var _cooldown: float = 0.0
var _repath: float = 0.0
var _walk_phase: float = 0.0
var _target: Player = null
var _glass: ShaderMaterial
var _sight_query := PhysicsRayQueryParameters3D.new()
var _agent: NavigationAgent3D
var _body: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _hand_weapon: Node3D = null
var _laser: MeshInstance3D
var _laser_mat: StandardMaterial3D

static var _part_meshes: Dictionary = {}


func _ready() -> void:
	add_to_group(&"enemies")
	collision_layer = 1 << 2
	collision_mask = 1 | 2 | (1 << 2)
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = 1.8
	shape.shape = capsule
	shape.position = Vector3(0, 0.9, 0)
	add_child(shape)
	_agent = NavigationAgent3D.new()
	_agent.path_desired_distance = 0.6
	_agent.target_desired_distance = 0.8
	_agent.agent_height_offset = 0.0
	add_child(_agent)
	_glass = ShaderMaterial.new()
	_glass.shader = GLASS_SHADER
	_build_body()
	_build_laser()
	_set_weapon(start_weapon)
	if start_alert:
		_enter(State.ALERT)


func is_alive() -> bool:
	return state != State.SHATTERED


func _physics_process(delta: float) -> void:
	if state == State.SHATTERED:
		return
	if _target == null or not is_instance_valid(_target):
		_target = get_tree().get_first_node_in_group(&"player") as Player
	_cooldown = maxf(_cooldown - delta, 0.0)
	var desired := Vector3.ZERO
	var alert_glow: float = 0.0
	var dead_target: bool = _target == null or _target.is_dead
	match state:
		State.IDLE:
			if not dead_target and _can_see_target(true):
				_enter(State.ALERT)
		State.ALERT:
			_face(_target_pos(), delta)
			_timer -= delta
			if _timer <= 0.0:
				_enter(State.CHASE)
		State.CHASE:
			if not dead_target:
				desired = _chase(delta)
		State.AIM:
			_face(_target_pos(), delta)
			_timer -= delta
			var progress: float = 1.0 - _timer / telegraph_time
			alert_glow = progress
			_update_laser(progress)
			if dead_target:
				_enter(State.CHASE)
			elif _timer <= 0.0:
				_fire()
				_enter(State.CHASE)
		State.MELEE:
			_face(_target_pos(), delta)
			_timer -= delta
			alert_glow = 1.0 - _timer / melee_windup
			if _timer <= 0.0:
				if not dead_target and global_position.distance_to(_target.global_position) <= melee_range + 0.5:
					_target.die()
				_cooldown = 0.8
				_enter(State.CHASE)
		State.STUNNED:
			_timer -= delta
			if _timer <= 0.0:
				_enter(State.CHASE)
	_glass.set_shader_parameter(&"alert", alert_glow)
	_move(desired, delta)
	_animate(delta)


## Le joueur a tiré à proximité : l'ennemi se met en alerte.
func hear_noise(_origin: Vector3) -> void:
	if state == State.IDLE:
		_enter(State.ALERT)


## Une balle (du joueur ou d'un autre ennemi) : le verre se brise.
func take_bullet_hit(bullet: Node, _hit_position: Vector3, _hit_normal: Vector3) -> void:
	var push := Vector3.ZERO
	var b := bullet as Bullet
	if b != null:
		push = b.direction * 4.0
	shatter(push)


## Objet lancé : étourdi et désarmé (GDD §5).
func take_throw_hit(_pickup: Node) -> void:
	if state == State.SHATTERED:
		return
	_stun_and_disarm()


## Coup de poing : le premier étourdit et désarme, le second (sur un ennemi étourdi) brise.
func take_punch(puncher: Node3D) -> void:
	if state == State.SHATTERED:
		return
	if state == State.STUNNED:
		var push := Vector3.ZERO
		if puncher != null:
			push = (global_position - puncher.global_position).normalized() * 3.0
		shatter(push)
	else:
		_stun_and_disarm()


func shatter(push: Vector3 = Vector3.ZERO) -> void:
	if state == State.SHATTERED:
		return
	state = State.SHATTERED
	_drop_weapon(push * 0.5 + Vector3.UP * 2.0)
	var field := get_tree().get_first_node_in_group(&"shard_field") as ShardField
	if field != null:
		field.burst(global_position, push, SHARD_COUNT)
	collision_layer = 0
	collision_mask = 0
	visible = false
	shattered.emit(self)
	queue_free()


func _enter(new_state: State) -> void:
	state = new_state
	_laser.visible = false
	match new_state:
		State.ALERT:
			_timer = reaction_time * randf_range(0.8, 1.25)
		State.CHASE:
			_cooldown = maxf(_cooldown, 0.35)
			_glass.set_shader_parameter(&"stunned", 0.0)
		State.AIM:
			_timer = telegraph_time
			_laser.visible = true
			telegraph_started.emit()
		State.MELEE:
			_timer = melee_windup
			telegraph_started.emit()
		State.STUNNED:
			_timer = stun_time
			_glass.set_shader_parameter(&"stunned", 1.0)


func _chase(delta: float) -> Vector3:
	var target_pos: Vector3 = _target.global_position
	var dist: float = global_position.distance_to(target_pos)
	var sees: bool = _can_see_target(false)
	if weapon != null and weapon.is_firearm():
		if sees and dist <= engage_range and _cooldown <= 0.0:
			_enter(State.AIM)
			return Vector3.ZERO
		if sees and dist <= preferred_range:
			_face(_target_pos(), delta)
			return Vector3.ZERO
		return _path_direction(target_pos) * walk_speed
	# Mains nues : fonce et frappe.
	if dist <= melee_range and _cooldown <= 0.0:
		_enter(State.MELEE)
		return Vector3.ZERO
	return _path_direction(target_pos) * rush_speed


func _path_direction(target_pos: Vector3) -> Vector3:
	_repath -= get_physics_process_delta_time()
	if _repath <= 0.0:
		_repath = REPATH_INTERVAL
		_agent.target_position = target_pos
	var next: Vector3 = target_pos
	# Sans maillage de navigation (ou chemin vide), on fonce en ligne droite.
	if not _agent.get_current_navigation_path().is_empty() and not _agent.is_navigation_finished():
		next = _agent.get_next_path_position()
	var dir: Vector3 = next - global_position
	if Vector2(dir.x, dir.z).length_squared() < 0.0025:
		dir = target_pos - global_position
	dir.y = 0.0
	return dir.normalized() if dir.length_squared() > 0.0001 else Vector3.ZERO


func _move(desired: Vector3, delta: float) -> void:
	var v: Vector3 = velocity
	v.x = desired.x
	v.z = desired.z
	if is_on_floor():
		v.y = minf(v.y, 0.0)
	else:
		v.y -= GRAVITY * delta
	velocity = v
	move_and_slide()
	if desired.length_squared() > 0.01:
		_face(global_position + desired, delta)
		_walk_phase += desired.length() * delta * 2.6


func _face(point: Vector3, delta: float) -> void:
	var to: Vector3 = point - global_position
	to.y = 0.0
	if to.length_squared() < 0.0001:
		return
	var goal: float = atan2(-to.x, -to.z)
	rotation.y = rotate_toward(rotation.y, goal, turn_speed * delta)


func _fire() -> void:
	var pool: ProjectilePool = ProjectilePool.find_in(get_tree())
	if pool == null or weapon == null:
		return
	var origin: Vector3 = _muzzle_position()
	var aim: Vector3 = (_target.get_aim_point() - origin).normalized()
	var exclude: Array[RID] = [get_rid()]
	for i: int in weapon.pellets:
		var dir: Vector3 = _deviate(aim, aim_error_degrees + (weapon.spread_degrees if i > 0 else 0.0))
		pool.acquire().launch(origin, dir, weapon.bullet_speed, BULLET_MASK, exclude, self)
	_cooldown = weapon.enemy_cooldown
	fired.emit(aim)


func _stun_and_disarm() -> void:
	_drop_weapon(Vector3.UP * 3.5 - global_basis.z * -0.8)
	_enter(State.STUNNED)


func _drop_weapon(launch_velocity: Vector3) -> void:
	if weapon == null:
		return
	var pickup := WeaponPickup.create(weapon, -1)
	var parent: Node = get_parent()
	var spawn: Vector3 = _muzzle_position() if _hand_weapon != null else global_position + Vector3.UP
	_set_weapon(null)
	parent.add_child(pickup)
	pickup.global_position = spawn
	pickup.linear_velocity = launch_velocity
	pickup.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
	disarmed.emit()


func _set_weapon(data: WeaponData) -> void:
	weapon = data
	if _hand_weapon != null:
		_hand_weapon.queue_free()
		_hand_weapon = null
	if data != null:
		_hand_weapon = WeaponModel.build(data.model)
		_hand_weapon.position = Vector3(0, -0.62, 0)
		_hand_weapon.rotation = Vector3(-PI * 0.5, 0, 0)
		_arm_r.add_child(_hand_weapon)


func _muzzle_position() -> Vector3:
	if _hand_weapon != null:
		return _hand_weapon.to_global(_hand_weapon.get_meta(&"muzzle", Vector3.ZERO))
	return global_position + Vector3.UP * 1.4 - global_basis.z * 0.5


func _target_pos() -> Vector3:
	return _target.global_position if _target != null else global_position - global_basis.z


func _can_see_target(use_fov: bool) -> bool:
	if _target == null:
		return false
	var eye: Vector3 = global_position + Vector3.UP * 1.65
	var aim: Vector3 = _target.get_aim_point()
	var to: Vector3 = aim - eye
	var dist: float = to.length()
	if dist > sight_range:
		return false
	if use_fov and dist > NEAR_SENSE and (-global_basis.z).dot(to / dist) < FOV_COS:
		return false
	_sight_query.from = eye
	_sight_query.to = aim
	_sight_query.collision_mask = SIGHT_MASK
	_sight_query.exclude = [get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_sight_query)
	return not hit.is_empty() and hit["collider"] == _target


func _update_laser(progress: float) -> void:
	var origin: Vector3 = _muzzle_position()
	var aim: Vector3 = _target.get_aim_point() if _target != null else origin - global_basis.z
	var length: float = origin.distance_to(aim)
	if length < 0.05:
		return
	_laser.global_transform = Transform3D(Basis.looking_at((aim - origin) / length, Vector3.UP), origin)
	_laser.scale = Vector3(1, 1, length)
	var c: Color = _laser_mat.albedo_color
	c.a = lerpf(0.12, LASER_MAX_ALPHA, progress * progress)
	_laser_mat.albedo_color = c


func _animate(_delta: float) -> void:
	var moving: bool = Vector2(velocity.x, velocity.z).length() > 0.1
	var swing: float = sin(_walk_phase * PI) * (0.55 if moving else 0.0)
	_leg_l.rotation.x = swing
	_leg_r.rotation.x = -swing
	_arm_l.rotation.x = -swing * 0.7
	match state:
		State.AIM:
			_arm_r.rotation.x = PI * 0.5 - 0.02
		State.MELEE:
			var t: float = 1.0 - _timer / melee_windup
			_arm_r.rotation.x = lerpf(0.0, -2.6, t)
			_arm_l.rotation.x = lerpf(0.0, -1.3, t)
		State.STUNNED:
			_arm_r.rotation.x = -0.6
			_arm_l.rotation.x = -0.6
			_body.rotation.x = 0.25
		_:
			_body.rotation.x = 0.0
			_arm_r.rotation.x = PI * 0.5 * 0.85 if weapon != null else swing * 0.7


func _build_body() -> void:
	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)
	_part(_body, "pelvis", Vector3(0.34, 0.2, 0.2), Vector3(0, 0.98, 0), false)
	_part(_body, "torso", Vector3(0.5, 0.56, 0.3), Vector3(0, 1.36, 0), false)
	_part(_body, "head", Vector3(0.24, 0.27, 0.25), Vector3(0, 1.78, 0), true)
	_leg_l = _limb(_body, Vector3(-0.1, 0.92, 0), Vector3(0.19, 0.9, 0.19))
	_leg_r = _limb(_body, Vector3(0.1, 0.92, 0), Vector3(0.19, 0.9, 0.19))
	_arm_l = _limb(_body, Vector3(-0.3, 1.56, 0), Vector3(0.14, 0.64, 0.14))
	_arm_r = _limb(_body, Vector3(0.3, 1.56, 0), Vector3(0.14, 0.64, 0.14))


## Membre : pivot à l'articulation, segment qui pend en dessous.
func _limb(parent: Node3D, pivot_pos: Vector3, size: Vector3) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pivot_pos
	parent.add_child(pivot)
	_part(pivot, "seg", size, Vector3(0, -size.y * 0.5, 0), false)
	return pivot


func _part(parent: Node3D, part: String, size: Vector3, pos: Vector3, faceted_head: bool) -> void:
	var key: String = "%s%s" % [part, size]
	if not _part_meshes.has(key):
		if faceted_head:
			var sphere := SphereMesh.new()
			sphere.radius = size.x * 0.5
			sphere.height = size.y
			sphere.radial_segments = 7
			sphere.rings = 4
			_part_meshes[key] = sphere
		else:
			# Prisme à 6 pans plutôt qu'un pavé : silhouette plus organique, facettes de verre.
			var prism := CylinderMesh.new()
			prism.top_radius = size.x * 0.5
			prism.bottom_radius = size.x * 0.42
			prism.height = size.y
			prism.radial_segments = 6
			prism.rings = 1
			_part_meshes[key] = prism
	var mi := MeshInstance3D.new()
	mi.name = part
	mi.mesh = _part_meshes[key]
	mi.material_override = _glass
	mi.position = pos
	mi.scale = Vector3(1.0, 1.0, size.z / size.x)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)


func _build_laser() -> void:
	_laser = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.014, 0.014, 1.0)
	_laser.mesh = box
	# Le pavé est centré : on le décale pour qu'il parte de l'origine vers -Z.
	var arr: Array = box.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i: int in verts.size():
		verts[i].z -= 0.5
	arr[Mesh.ARRAY_VERTEX] = verts
	var shifted := ArrayMesh.new()
	shifted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_laser.mesh = shifted
	_laser_mat = StandardMaterial3D.new()
	_laser_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_laser_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_laser_mat.albedo_color = Color(1.0, 0.35, 0.12, 0.12)
	_laser.material_override = _laser_mat
	_laser.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_laser.top_level = true
	_laser.visible = false
	add_child(_laser)


static func _deviate(dir: Vector3, degrees: float) -> Vector3:
	if degrees <= 0.0:
		return dir
	var side: Vector3 = dir.cross(Vector3.UP)
	if side.length_squared() < 0.001:
		side = Vector3.RIGHT
	side = side.normalized()
	var up: Vector3 = side.cross(dir).normalized()
	var angle: float = randf() * TAU
	var radius: float = deg_to_rad(degrees) * sqrt(randf())
	return (dir + (side * cos(angle) + up * sin(angle)) * tan(radius)).normalized()
