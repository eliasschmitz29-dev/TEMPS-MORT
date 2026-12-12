class_name WeaponHolder
extends Node3D
## Arme en main du joueur (GDD §5) : tir, lancer, ramassage, poing, animation procédurale.
##
## Enfant de la caméra. Le joueur échappe au ralenti : cadence, animations et liseré des objets
## sont en temps RÉEL. Les balles et objets lancés, eux, appartiennent au monde (temps monde).
## Chaque tir déclenche une courte salve de temps (TimeManager.burst) : la balle part vraiment.

signal weapon_changed(weapon: WeaponData, ammo: int)
signal prompt_changed(text: String)
signal fired(origin: Vector3, direction: Vector3)
signal punched(target: Node)

## Balles du joueur : détectent le monde (1) et les ennemis (3).
const BULLET_MASK: int = 1 | (1 << 2)
## Rayon de visée : monde + ennemis.
const AIM_MASK: int = 1 | (1 << 2)
const AIM_DISTANCE: float = 200.0
## Ramassage : portée (m) et cône de visée (cosinus) ; tout près, le cône est ignoré.
const PICKUP_RANGE: float = 2.6
const PICKUP_CONE_COS: float = 0.82
const PICKUP_NEAR: float = 1.1
## Poing : portée (m), cadence (s réelles), salve de temps.
const PUNCH_RANGE: float = 1.9
const PUNCH_COOLDOWN: float = 0.45
const PUNCH_BURST: float = 0.12
const THROW_BURST: float = 0.18
const THROW_BURST_SCALE: float = 0.7
## Portée à laquelle les ennemis entendent un tir (m).
const NOISE_RADIUS: float = 22.0
## Position de repos de l'arme dans le champ (repère caméra).
const REST_OFFSET: Vector3 = Vector3(0.17, -0.19, -0.46)
const LOWERED_OFFSET: Vector3 = Vector3(0.15, -0.42, -0.28)
## Arme en main : un peu plus petite que nature (champ de vision large) et tournée vers le centre.
const VIEW_SCALE: float = 0.78
const VIEW_YAW: float = 0.05
## Canon légèrement relevé vers le point visé : on voit l'arme de l'arrière, pas du dessus.
const VIEW_PITCH: float = 0.12
## Animation procédurale (temps réel).
const BOB_FREQ: float = 1.9
const BOB_AMP: Vector2 = Vector2(0.012, 0.009)
const SWAY_AMOUNT: float = 0.018
const SWAY_MAX: float = 0.05
const RECOIL_RETURN: float = 16.0
const EQUIP_TIME: float = 0.22
const FLASH_TIME: float = 0.05
const FLASH_ENERGY: float = 3.5

var weapon: WeaponData = null
var ammo: int = 0
## Objet que le joueur peut ramasser en ce moment (ou null).
var candidate: WeaponPickup = null

var _player: Player
var _camera: Camera3D
var _view: Node3D = null
var _cooldown_until_usec: int = 0
var _recoil: float = 0.0
var _recoil_pitch: float = 0.0
var _equip_t: float = 1.0
var _bob_phase: float = 0.0
var _sway: Vector2 = Vector2.ZERO
var _last_yaw: float = 0.0
var _last_pitch: float = 0.0
var _last_usec: int = 0
var _prompt: String = ""
var _flash: OmniLight3D
var _flash_mesh: MeshInstance3D
var _flash_until_usec: int = 0
var _fist: MeshInstance3D
var _punch_t: float = 1.0
var _aim_query := PhysicsRayQueryParameters3D.new()


func _ready() -> void:
	_camera = get_parent() as Camera3D
	_player = owner as Player
	if _player == null:
		_player = _camera.get_parent().get_parent() as Player
	position = REST_OFFSET
	_flash = OmniLight3D.new()
	_flash.light_color = Color(1.0, 0.72, 0.38)
	_flash.omni_range = 6.0
	_flash.light_energy = 0.0
	_flash.shadow_enabled = false
	add_child(_flash)
	_flash_mesh = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.16, 0.16)
	_flash_mesh.mesh = quad
	var flash_mat := StandardMaterial3D.new()
	flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	flash_mat.albedo_color = Color(4.0, 2.6, 1.2, 1.0)
	flash_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_flash_mesh.material_override = flash_mat
	_flash_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash_mesh.visible = false
	add_child(_flash_mesh)
	_fist = MeshInstance3D.new()
	var fist_box := BoxMesh.new()
	fist_box.size = Vector3(0.09, 0.09, 0.12)
	_fist.mesh = fist_box
	var glove := StandardMaterial3D.new()
	glove.albedo_color = Color(0.09, 0.08, 0.08)
	glove.roughness = 0.5
	_fist.material_override = glove
	_fist.visible = false
	add_child(_fist)
	_last_usec = Time.get_ticks_usec()
	_emit_weapon()


## Équipe une arme (null = mains vides). [param ammo_left] -1 = pleine.
func equip(data: WeaponData, ammo_left: int = -1) -> void:
	weapon = data
	ammo = 0 if data == null else (data.max_ammo if ammo_left < 0 else ammo_left)
	if _view != null:
		_view.queue_free()
		_view = null
	if data != null:
		_view = WeaponModel.build(data.model)
		_view.scale = Vector3.ONE * VIEW_SCALE
		_view.rotation = Vector3(VIEW_PITCH, VIEW_YAW, 0.0)
		add_child(_view)
		_equip_t = 0.0
	_emit_weapon()


func has_weapon() -> bool:
	return weapon != null


func _physics_process(_delta: float) -> void:
	if _player == null or not _player.input_enabled or _player.is_dead:
		_set_candidate(null)
		return
	_set_candidate(_find_candidate())
	if Input.is_action_just_pressed(&"interact") and candidate != null:
		pick_up(candidate)
	elif Input.is_action_just_pressed(&"fire"):
		if weapon == null:
			if candidate != null:
				pick_up(candidate)
			else:
				punch()
		elif weapon.is_firearm():
			fire()
		else:
			throw_weapon()
	elif Input.is_action_just_pressed(&"throw") and weapon != null:
		throw_weapon()
	_update_prompt()


## Tire si l'arme a des munitions et n'est pas en cadence. Vrai si un tir est parti.
func fire() -> bool:
	if weapon == null or not weapon.is_firearm() or ammo <= 0:
		return false
	var now: int = Time.get_ticks_usec()
	if now < _cooldown_until_usec:
		return false
	var pool: ProjectilePool = ProjectilePool.find_in(get_tree())
	if pool == null:
		push_warning("WeaponHolder : aucun ProjectilePool dans le niveau.")
		return false
	_cooldown_until_usec = now + int(weapon.player_cooldown * 1_000_000.0)
	ammo -= 1
	var origin: Vector3 = _safe_muzzle()
	var target: Vector3 = _aim_point()
	var forward: Vector3 = (target - origin).normalized() if origin.distance_to(target) > 0.6 else -_camera.global_basis.z
	var exclude: Array[RID] = [_player.get_rid()]
	for i: int in weapon.pellets:
		var dir: Vector3 = _spread(forward, weapon.spread_degrees, i)
		pool.acquire().launch(origin, dir, weapon.bullet_speed, BULLET_MASK, exclude, _player)
	TimeManager.burst(weapon.fire_burst_time, weapon.fire_burst_scale)
	_recoil = weapon.recoil_kick
	_recoil_pitch = weapon.recoil_kick * 2.2
	_flash_until_usec = now + int(FLASH_TIME * 1_000_000.0)
	_alert_enemies(origin)
	fired.emit(origin, forward)
	_emit_weapon()
	return true


## Lance l'arme en main (vide ou non) droit devant.
func throw_weapon() -> WeaponPickup:
	if weapon == null:
		return null
	var data: WeaponData = weapon
	var ammo_left: int = ammo
	equip(null)
	var pickup := WeaponPickup.create(data, ammo_left)
	_level_root().add_child(pickup)
	var dir: Vector3 = -_camera.global_basis.z
	pickup.throw_from(_safe_point(_camera.global_position + dir * 0.55), dir, data.throw_speed)
	TimeManager.burst(THROW_BURST, THROW_BURST_SCALE)
	return pickup


func pick_up(pickup: WeaponPickup) -> void:
	if pickup == null or not pickup.can_be_picked():
		return
	if weapon != null:
		# On lâche l'arme actuelle à ses pieds plutôt que de la perdre.
		var dropped := WeaponPickup.create(weapon, ammo)
		_level_root().add_child(dropped)
		dropped.global_position = _player.global_position + Vector3.UP * 0.6 + _player.global_basis.x * 0.4
	var data: WeaponData = pickup.weapon
	var ammo_left: int = pickup.ammo
	pickup.queue_free()
	_set_candidate(null)
	equip(data, ammo_left)


## Coup de poing (mains vides) : étourdit et désarme, achève un ennemi étourdi.
func punch() -> Node:
	var now: int = Time.get_ticks_usec()
	if now < _cooldown_until_usec:
		return null
	_cooldown_until_usec = now + int(PUNCH_COOLDOWN * 1_000_000.0)
	_punch_t = 0.0
	TimeManager.burst(PUNCH_BURST, 0.6)
	var from: Vector3 = _camera.global_position
	var hit: Dictionary = _ray(from, from - _camera.global_basis.z * PUNCH_RANGE, AIM_MASK)
	if hit.is_empty():
		return null
	var target: Object = hit["collider"]
	if target != null and target.has_method(&"take_punch"):
		target.call(&"take_punch", _player)
		punched.emit(target as Node)
		return target as Node
	return null


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	var dt: float = clampf(float(now - _last_usec) / 1_000_000.0, 0.0, 0.1)
	_last_usec = now
	if _player == null:
		return
	_animate(dt, now)


func _animate(dt: float, now: int) -> void:
	# Balancement de marche, à partir de la vitesse RÉELLE du joueur.
	var speed: float = Vector2(_player.real_velocity.x, _player.real_velocity.z).length()
	var walk: float = clampf(speed / maxf(_player.walk_speed, 0.01), 0.0, 1.0)
	if _player.is_on_floor():
		_bob_phase += dt * BOB_FREQ * TAU * walk
	var bob := Vector3(sin(_bob_phase) * BOB_AMP.x, -absf(cos(_bob_phase)) * BOB_AMP.y, 0.0) * walk
	# Inertie de visée : l'arme traîne derrière les mouvements de la caméra.
	var yaw: float = _player.rotation.y
	var pitch: float = _player.head.rotation.x
	var d_yaw: float = wrapf(yaw - _last_yaw, -PI, PI)
	var d_pitch: float = pitch - _last_pitch
	_last_yaw = yaw
	_last_pitch = pitch
	var sway_target := Vector2(clampf(-d_yaw * SWAY_AMOUNT * 60.0, -SWAY_MAX, SWAY_MAX),
		clampf(-d_pitch * SWAY_AMOUNT * 60.0, -SWAY_MAX, SWAY_MAX))
	_sway = _sway.lerp(sway_target, 1.0 - exp(-12.0 * dt))
	# Recul : ressort amorti.
	_recoil = lerpf(_recoil, 0.0, 1.0 - exp(-RECOIL_RETURN * dt))
	_recoil_pitch = lerpf(_recoil_pitch, 0.0, 1.0 - exp(-RECOIL_RETURN * 0.8 * dt))
	_equip_t = minf(_equip_t + dt / EQUIP_TIME, 1.0)
	var equip_ease: float = 1.0 - pow(1.0 - _equip_t, 3.0)
	var base: Vector3 = LOWERED_OFFSET.lerp(REST_OFFSET, equip_ease)
	position = base + bob + Vector3(_sway.x, _sway.y, _recoil)
	rotation = Vector3(_recoil_pitch, -_sway.x * 2.0, _sway.x * 1.5)
	# Éclair de bouche.
	var flashing: bool = now < _flash_until_usec
	_flash.light_energy = FLASH_ENERGY if flashing else 0.0
	_flash_mesh.visible = flashing
	if _view != null:
		var muzzle: Vector3 = _view.get_meta(&"muzzle", Vector3(0, 0, -0.2))
		_flash_mesh.position = muzzle + Vector3(0, 0, -0.04)
		_flash.position = muzzle
	# Poing.
	_punch_t = minf(_punch_t + dt / 0.22, 1.0)
	_fist.visible = weapon == null and _punch_t < 1.0
	_fist.position = Vector3(-0.02, 0.06, -0.1 - sin(_punch_t * PI) * 0.35)


func _emit_weapon() -> void:
	weapon_changed.emit(weapon, ammo)


func _update_prompt() -> void:
	var text: String = ""
	if candidate != null and candidate.weapon != null:
		text = "E : prendre %s" % candidate.weapon.display_name.to_lower()
	elif weapon != null and weapon.is_firearm() and ammo == 0:
		text = "Vide : clic droit pour la lancer"
	if text != _prompt:
		_prompt = text
		prompt_changed.emit(text)


func _set_candidate(pickup: WeaponPickup) -> void:
	if pickup == candidate:
		if candidate != null and is_instance_valid(candidate):
			candidate.set_focus(true)
		return
	if candidate != null and is_instance_valid(candidate):
		candidate.set_focus(false)
	candidate = pickup
	if candidate != null:
		candidate.set_focus(true)


func _find_candidate() -> WeaponPickup:
	var eye: Vector3 = _camera.global_position
	var forward: Vector3 = -_camera.global_basis.z
	var best: WeaponPickup = null
	var best_score: float = -INF
	for node: Node in get_tree().get_nodes_in_group(&"pickups"):
		var pickup := node as WeaponPickup
		if pickup == null or not pickup.can_be_picked():
			continue
		var to: Vector3 = pickup.global_position - eye
		var dist: float = to.length()
		if dist > PICKUP_RANGE:
			continue
		var facing: float = forward.dot(to / maxf(dist, 0.001))
		if dist > PICKUP_NEAR and facing < PICKUP_CONE_COS:
			continue
		var score: float = facing * 2.0 - dist
		if score > best_score:
			best_score = score
			best = pickup
	return best


func _aim_point() -> Vector3:
	var from: Vector3 = _camera.global_position
	var to: Vector3 = from - _camera.global_basis.z * AIM_DISTANCE
	var hit: Dictionary = _ray(from, to, AIM_MASK)
	return to if hit.is_empty() else hit["position"]


## Bouche du canon, sauf si un mur sépare l'œil du canon (joueur collé au mur) : alors l'œil.
func _safe_muzzle() -> Vector3:
	var muzzle: Vector3 = global_position
	if _view != null:
		muzzle = _view.to_global(_view.get_meta(&"muzzle", Vector3.ZERO))
	return _safe_point(muzzle)


func _safe_point(point: Vector3) -> Vector3:
	var eye: Vector3 = _camera.global_position
	var hit: Dictionary = _ray(eye, point, 1)
	return point if hit.is_empty() else eye


func _ray(from: Vector3, to: Vector3, mask: int) -> Dictionary:
	_aim_query.from = from
	_aim_query.to = to
	_aim_query.collision_mask = mask
	_aim_query.exclude = [_player.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(_aim_query)


## Dispersion déterministe en cône : le plomb 0 part droit, les autres en couronne + léger hasard.
static func _spread(forward: Vector3, degrees: float, index: int) -> Vector3:
	if degrees <= 0.0 or index == 0:
		return forward
	var side: Vector3 = forward.cross(Vector3.UP)
	if side.length_squared() < 0.001:
		side = Vector3.RIGHT
	side = side.normalized()
	var up: Vector3 = side.cross(forward).normalized()
	var angle: float = TAU * float(index) / 5.0 + randf_range(-0.3, 0.3)
	var radius: float = deg_to_rad(degrees) * randf_range(0.55, 1.0)
	return (forward + (side * cos(angle) + up * sin(angle)) * tan(radius)).normalized()


func _alert_enemies(origin: Vector3) -> void:
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as Node3D
		if enemy != null and enemy.has_method(&"hear_noise") and enemy.global_position.distance_to(origin) <= NOISE_RADIUS:
			enemy.call(&"hear_noise", origin)


## Les objets lâchés ou lancés vont dans le niveau (pas sous le joueur, qui bouge).
func _level_root() -> Node:
	var scene: Node = get_tree().current_scene
	return scene if scene != null else _player.get_parent()
