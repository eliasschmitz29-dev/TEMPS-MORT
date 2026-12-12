class_name LevelController
extends Node3D
## Racine d'un niveau : orchestre la partie (départ, jeu, pause, mort, redémarrage).
##
## États :
##   WAITING_START → (clic) → PLAYING ⇄ PAUSED
##   PLAYING → (balle) → DEAD → (R / clic) → redémarrage
##   PLAYING → (dernier ennemi brisé) → WON → (clic) → niveau suivant
##
## Navigateur (GDD §2.4) :
##  - la capture du pointeur n'est demandée qu'en réponse à un clic ;
##  - Échap dans le navigateur libère le pointeur sans forcément envoyer de
##    touche au jeu : on détecte la perte de capture et on met en pause ;
##  - la perte de focus de la fenêtre / de l'onglet met aussi en pause.
##
## Le redémarrage recharge la scène et mesure sa durée (budget : < 0,5 s).

enum State { WAITING_START, PLAYING, PAUSED, DEAD, WON }

## Ligne repère lue par le test navigateur. Ne pas modifier sans mettre le test à jour.
const READY_MARKER: String = "TEMPS_MORT_LEVEL_READY"
## Budget de redémarrage (GDD §3.1, pilier 3).
const RESTART_BUDGET_MS: float = 500.0
## Délai réel entre le dernier ennemi brisé et l'écran de victoire (on voit le verre retomber).
const WIN_SCREEN_DELAY: float = 1.3

## Titre et sous-titre affichés au début du niveau.
@export var level_title: String = ""
@export var level_subtitle: String = ""
## Arme en main au départ (null : mains vides).
@export var start_weapon: WeaponData

## Survit au rechargement de la scène : instant où le redémarrage a été demandé.
static var _restart_requested_usec: int = 0
## Survit au rechargement : la partie a déjà été lancée par un clic (pas d'écran de départ au redémarrage).
static var _session_started: bool = false

var state: State = State.WAITING_START

## Vrai tant que la capture demandée n'a pas encore été confirmée par le
## navigateur (asynchrone sur le web) : évite une fausse « perte de capture ».
var _awaiting_capture: bool = false
var _enemies_total: int = 0
var _enemies_left: int = 0

@onready var player: Player = $Player
@onready var hud: Hud = $Hud


func _ready() -> void:
	# Le contrôleur doit recevoir les clics pendant la pause, mais pas le monde :
	# les enfants héritent sinon de PROCESS_MODE_ALWAYS et continueraient de tourner.
	process_mode = Node.PROCESS_MODE_ALWAYS
	for child: Node in get_children():
		if child != hud:
			child.process_mode = Node.PROCESS_MODE_PAUSABLE
	TimeManager.begin_level()
	player.died.connect(_on_player_died)
	_setup_world()
	_report_restart_time()
	print("%s level=%s bench=%s" % [READY_MARKER, scene_file_path.get_file(), DebugOverlay.bench_mode])
	if DebugOverlay.bench_mode:
		# Banc d'essai : on joue sans écran de départ ni capture de la souris.
		_enter_playing(false)
	elif _session_started and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_enter_playing(false)
	else:
		_set_state(State.WAITING_START)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"restart"):
		# Marquer l'événement AVANT de recharger : après, ce nœud n'est plus dans l'arbre.
		get_viewport().set_input_as_handled()
		restart()
		return
	var click := event as InputEventMouseButton
	var clicked: bool = click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT
	match state:
		State.WAITING_START, State.PAUSED:
			if clicked:
				_enter_playing(true)
				get_viewport().set_input_as_handled()
		State.PLAYING:
			if event.is_action_pressed(&"pause"):
				pause()
				get_viewport().set_input_as_handled()
		State.DEAD:
			if clicked:
				get_viewport().set_input_as_handled()
				restart()
		State.WON:
			if clicked:
				get_viewport().set_input_as_handled()
				go_to_next_level()


func _process(_delta: float) -> void:
	if state != State.PLAYING or DebugOverlay.bench_mode:
		return
	var captured: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if _awaiting_capture:
		if captured:
			_awaiting_capture = false
		return
	if not captured:
		# Pointeur libéré par le navigateur (Échap, changement d'onglet…).
		pause()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and state == State.PLAYING and not DebugOverlay.bench_mode:
		pause()


func pause() -> void:
	if state != State.PLAYING:
		return
	_set_state(State.PAUSED)


func restart() -> void:
	_restart_requested_usec = Time.get_ticks_usec()
	get_tree().paused = false
	get_tree().reload_current_scene()


## Niveau suivant de la campagne ; après le dernier, retour au premier.
func go_to_next_level() -> void:
	var next: String = Campaign.next_of(scene_file_path)
	if next == "":
		next = Campaign.first() if Campaign.index_of(scene_file_path) >= 0 else scene_file_path
	_restart_requested_usec = Time.get_ticks_usec()
	get_tree().paused = false
	get_tree().change_scene_to_file(next)


func enemies_left() -> int:
	return _enemies_left


func is_last_level() -> bool:
	return Campaign.next_of(scene_file_path) == "" and Campaign.index_of(scene_file_path) >= 0


func _setup_world() -> void:
	if get_tree().get_first_node_in_group(&"shard_field") == null:
		var field := ShardField.new()
		field.name = "ShardField"
		add_child(field)
	# Navigation des ennemis : maillage calculé au chargement à partir de la géométrie du niveau.
	for region: Node in find_children("*", "NavigationRegion3D", true, false):
		(region as NavigationRegion3D).bake_navigation_mesh(false)
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as GlassEnemy
		if enemy != null:
			_enemies_total += 1
			enemy.shattered.connect(_on_enemy_shattered)
	_enemies_left = _enemies_total
	if start_weapon != null:
		player.weapon_holder.equip(start_weapon)
	hud.bind_player(player)
	hud.set_level_info(level_title, level_subtitle)
	hud.set_enemies(_enemies_left, _enemies_total)


func _on_enemy_shattered(_enemy: GlassEnemy) -> void:
	_enemies_left = maxi(_enemies_left - 1, 0)
	hud.set_enemies(_enemies_left, _enemies_total)
	if _enemies_left == 0 and _enemies_total > 0 and state == State.PLAYING and not player.is_dead:
		_win()


func _win() -> void:
	player.input_enabled = false
	player.invulnerable = true
	# Le temps reprend son cours normal : le verre retombe à vitesse réelle.
	TimeManager.end_level()
	print("TM_LEVEL_WON level=%s" % scene_file_path.get_file())
	var timer: SceneTreeTimer = get_tree().create_timer(WIN_SCREEN_DELAY, true, false, true)
	timer.timeout.connect(_on_win_timer)


func _on_win_timer() -> void:
	if player.is_dead:
		return
	_set_state(State.WON)


func _enter_playing(request_capture: bool) -> void:
	if request_capture:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_awaiting_capture = true
	_session_started = true
	_set_state(State.PLAYING)


func _set_state(new_state: State) -> void:
	state = new_state
	var playing: bool = new_state == State.PLAYING
	get_tree().paused = new_state == State.PAUSED or new_state == State.WAITING_START
	player.input_enabled = playing
	if new_state == State.PAUSED or new_state == State.WAITING_START:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	match new_state:
		State.WAITING_START:
			hud.show_screen(Hud.Screen.START)
		State.PAUSED:
			hud.show_screen(Hud.Screen.PAUSE)
		State.DEAD:
			hud.show_screen(Hud.Screen.DEAD)
		State.WON:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			hud.show_screen(Hud.Screen.FINISHED if is_last_level() else Hud.Screen.WON)
		State.PLAYING:
			hud.show_screen(Hud.Screen.NONE)


func _on_player_died() -> void:
	_set_state(State.DEAD)


func _report_restart_time() -> void:
	if _restart_requested_usec == 0:
		return
	var ms: float = float(Time.get_ticks_usec() - _restart_requested_usec) / 1000.0
	_restart_requested_usec = 0
	print("TM_RESTART ms=%.1f budget=%.0f" % [ms, RESTART_BUDGET_MS])
	if ms > RESTART_BUDGET_MS:
		push_warning("Redémarrage hors budget : %.1f ms" % ms)
