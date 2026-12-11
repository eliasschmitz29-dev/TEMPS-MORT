extends Node
## TimeManager : unique source de vérité de l'échelle de temps du monde (GDD §3).
##
## Principe : le temps du monde n'avance que lorsque le joueur bouge.
## Ce nœud calcule une échelle *cible* à partir de l'état que le joueur lui
## rapporte à chaque tick physique (intensité du déplacement, vitesse angulaire
## de la caméra, en l'air ou non) et des salves déclenchées par les actions.
## L'échelle *courante* rejoint la cible par interpolation exponentielle en
## temps RÉEL, puis est appliquée à `Engine.time_scale`.
##
## Conséquences (vérifiées par tests/spikes/test_time_scale_semantics.gd) :
##  - physique, RigidBody3D, animations et particules du monde ralentissent seuls ;
##  - le joueur compense avec `world_to_real_factor()` pour garder sa vitesse réelle ;
##  - l'UI et les effets du joueur utilisent des tweens/timers `ignore_time_scale`.
##
## Toute la logique est dans `step(real_dt)`, une fonction pure par rapport au
## moteur (elle ne lit pas l'horloge) : les tests la pilotent image par image.

## Émis quand le joueur meurt et que le temps est coupé net.
signal time_cut
## Émis à chaque salve (utile pour l'audio et les effets).
signal burst_started(duration: float, scale: float)

## Plus petite échelle autorisée vers Engine.time_scale (évite les divisions par ~0).
const SCALE_EPSILON: float = 0.001
## Pas réel maximal par image (protège des gels de l'onglet sans fausser le lissage à bas FPS).
const MAX_REAL_STEP: float = 0.25

@export_group("Échelles")
## Échelle à l'arrêt complet. Point de départ GDD : 0,03.
@export_range(0.005, 0.5, 0.005) var min_scale: float = 0.03
## Échelle atteinte en déplacement à pleine intensité.
@export_range(0.1, 1.0, 0.05) var move_max_scale: float = 1.0
## Échelle maximale due à la seule rotation de la caméra (GDD : ~0,15).
@export_range(0.0, 1.0, 0.01) var look_max_scale: float = 0.15
## Vitesse angulaire (rad/s, temps réel) pour laquelle la rotation atteint look_max_scale.
@export_range(0.5, 20.0, 0.5) var look_full_speed: float = 5.0
## Échelle plancher quand le joueur est en l'air (saut, chute) : le temps coule toujours.
@export_range(0.0, 1.0, 0.05) var airborne_scale: float = 0.6
## Échelle appliquée instantanément à la mort (coupure nette, la seule).
@export_range(0.0, 0.2, 0.005) var death_scale: float = 0.01

@export_group("Lissage (par seconde réelle)")
## Vitesse de montée vers une cible plus rapide. Élevée : le monde répond tout de suite.
@export_range(1.0, 60.0, 0.5) var rise_rate: float = 14.0
## Vitesse de descente vers une cible plus lente. Plus douce : le monde « se fige » avec grâce.
@export_range(0.5, 60.0, 0.5) var fall_rate: float = 7.0

@export_group("Courbe")
## Exposant appliqué à l'intensité de déplacement (1 = linéaire, < 1 = réponse plus vive).
@export_range(0.25, 3.0, 0.05) var move_curve: float = 0.8

## Échelle courante (déjà lissée).
var current_scale: float = 0.03
## Échelle cible du dernier pas.
var target_scale: float = 0.03

## Vrai pendant un niveau. Hors niveau (menus, chargement), le temps est normal
## (Engine.time_scale = 1) et rien n'est calculé.
var active: bool = false
## Si faux, cette instance n'écrit jamais dans Engine.time_scale. Sert aux tests
## unitaires, qui créent leur propre instance isolée.
var drives_engine: bool = true

var _move_intensity: float = 0.0
var _look_speed: float = 0.0
var _airborne: bool = false
var _burst_remaining: float = 0.0
var _burst_scale: float = 1.0
var _dead: bool = false
var _last_ticks_usec: int = 0


func _ready() -> void:
	# Le temps doit continuer d'être géré même quand l'arbre est en pause
	# (sinon la reprise ferait un saut).
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_delta: float) -> void:
	if not active:
		return
	# Horloge réelle mesurée : indépendante d'Engine.time_scale, et bornée pour
	# qu'un onglet en arrière-plan ou un gel du navigateur ne provoque pas de saut.
	# Borne à 0,25 s (et non 0,1 s) : en dessous de 10 FPS, une borne trop basse
	# ralentissait le lissage en temps réel (le monde mettait trop longtemps à se figer).
	var now: int = Time.get_ticks_usec()
	var real_dt: float = clampf(float(now - _last_ticks_usec) / 1_000_000.0, 0.0, MAX_REAL_STEP)
	_last_ticks_usec = now
	if get_tree().paused:
		return
	step(real_dt)


## Début (ou redémarrage) d'un niveau : le temps se fige et le TimeManager prend la main.
func begin_level() -> void:
	active = true
	reset()


## Fin du niveau (menu, replay…) : le temps redevient normal.
func end_level() -> void:
	active = false
	if drives_engine:
		Engine.time_scale = 1.0


## Remet le temps à l'état de départ d'un niveau : figé, sans salve, vivant.
func reset() -> void:
	_move_intensity = 0.0
	_look_speed = 0.0
	_airborne = false
	_burst_remaining = 0.0
	_dead = false
	target_scale = min_scale
	current_scale = min_scale
	_last_ticks_usec = Time.get_ticks_usec()
	_apply()


## Appelé par le joueur à chaque tick physique.
## [param move_intensity] 0..1, intensité de l'input de déplacement.
## [param look_speed] vitesse angulaire de la caméra en rad/s (temps réel).
## [param airborne] vrai si le joueur ne touche pas le sol.
func report_player_state(move_intensity: float, look_speed: float, airborne: bool) -> void:
	_move_intensity = clampf(move_intensity, 0.0, 1.0)
	_look_speed = maxf(look_speed, 0.0)
	_airborne = airborne


## Salve de temps : l'échelle monte à [param scale] pendant [param duration]
## secondes réelles. Les salves ne s'additionnent pas : on garde la plus longue
## durée restante et la plus forte échelle, pour qu'un tir rapide ne
## « capitalise » pas du temps.
func burst(duration: float, scale: float = 1.0) -> void:
	# Hors niveau, rien ne décompterait la salve : elle resterait en suspens
	# jusqu'au niveau suivant. On l'ignore.
	if not active or _dead or duration <= 0.0:
		return
	if _burst_remaining <= 0.0:
		_burst_scale = scale
	else:
		_burst_scale = maxf(_burst_scale, scale)
	_burst_remaining = maxf(_burst_remaining, duration)
	burst_started.emit(duration, scale)


## Mort du joueur : coupure nette (seule exception au lissage, GDD §3).
func cut_on_death() -> void:
	if _dead:
		return
	_dead = true
	_burst_remaining = 0.0
	target_scale = death_scale
	current_scale = death_scale
	_apply()
	time_cut.emit()


func is_dead() -> bool:
	return _dead


## Calcule l'échelle cible à partir de l'état rapporté, sans lissage.
func compute_target() -> float:
	if _dead:
		return death_scale
	var move_scale: float = lerpf(min_scale, move_max_scale, pow(_move_intensity, move_curve))
	var look_ratio: float = clampf(_look_speed / look_full_speed, 0.0, 1.0)
	var look_scale: float = lerpf(min_scale, maxf(look_max_scale, min_scale), look_ratio)
	var target: float = maxf(move_scale, look_scale)
	if _airborne:
		target = maxf(target, airborne_scale)
	if _burst_remaining > 0.0:
		target = maxf(target, _burst_scale)
	return clampf(target, min_scale, 1.0)


## Avance la simulation du temps de [param real_dt] secondes RÉELLES.
## Lissage exponentiel exact : le résultat ne dépend pas du découpage en images.
func step(real_dt: float) -> void:
	if real_dt <= 0.0:
		return
	if _dead:
		current_scale = death_scale
		_apply()
		return
	target_scale = compute_target()
	var rate: float = rise_rate if target_scale > current_scale else fall_rate
	current_scale = target_scale + (current_scale - target_scale) * exp(-rate * real_dt)
	_burst_remaining = maxf(_burst_remaining - real_dt, 0.0)
	_apply()


## Échelle effectivement appliquée au moteur (jamais sous SCALE_EPSILON).
func engine_scale() -> float:
	return maxf(current_scale, SCALE_EPSILON)


## Facteur à appliquer à une vitesse « réelle » pour qu'un objet qui échappe au
## ralenti (le joueur) garde sa vitesse perçue : 1 / Engine.time_scale.
func world_to_real_factor() -> float:
	return 1.0 / maxf(Engine.time_scale, SCALE_EPSILON)


## Convertit un delta du moteur (mis à l'échelle) en secondes réelles.
func real_delta(scaled_delta: float) -> float:
	return scaled_delta * world_to_real_factor()


func _apply() -> void:
	if drives_engine and active:
		Engine.time_scale = engine_scale()
