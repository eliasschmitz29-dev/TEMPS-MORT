extends GutTest
## Tests du TimeManager (GDD §3) : bornes, courbes, lissage, salves, mort,
## indépendance au framerate. Chaque test crée une instance ISOLÉE qui
## n'écrit pas dans Engine.time_scale.

const TimeManagerScript: GDScript = preload("res://autoload/time_manager.gd")
const DT_60: float = 1.0 / 60.0

var tm: Node


func before_each() -> void:
	tm = autofree(TimeManagerScript.new())
	tm.drives_engine = false
	tm.begin_level()


## Simule [param seconds] secondes réelles par pas de [param dt].
func _run(seconds: float, dt: float = DT_60) -> void:
	var steps: int = roundi(seconds / dt)
	for i: int in steps:
		tm.step(dt)


# --- État de départ et bornes -------------------------------------------------

func test_level_starts_frozen() -> void:
	assert_almost_eq(tm.current_scale, tm.min_scale, 1e-6)


func test_idle_stays_frozen_forever() -> void:
	tm.report_player_state(0.0, 0.0, false)
	_run(30.0)
	assert_almost_eq(tm.current_scale, tm.min_scale, 1e-6)


func test_scale_always_within_bounds_under_random_inputs() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	for i: int in 2000:
		tm.report_player_state(rng.randf_range(-1.0, 2.0), rng.randf_range(-5.0, 50.0), rng.randf() < 0.2)
		if rng.randf() < 0.05:
			tm.burst(rng.randf_range(0.0, 0.5), rng.randf_range(0.5, 1.0))
		tm.step(rng.randf_range(0.0, 0.1))
		assert_between(tm.current_scale, tm.min_scale - 1e-6, 1.0 + 1e-6)
		if tm.current_scale < tm.min_scale - 1e-6 or tm.current_scale > 1.0 + 1e-6:
			return # inutile d'inonder la sortie


func test_engine_scale_never_below_epsilon() -> void:
	tm.min_scale = 0.0
	tm.begin_level()
	assert_gte(tm.engine_scale(), TimeManagerScript.SCALE_EPSILON)


# --- Déplacement ----------------------------------------------------------------

func test_full_movement_reaches_full_speed_quickly() -> void:
	tm.report_player_state(1.0, 0.0, false)
	_run(0.35)
	assert_gt(tm.current_scale, 0.95, "≥ 95 % de la vitesse en 0,35 s réelle")


func test_rise_is_smooth_and_monotonic_never_jumps() -> void:
	tm.report_player_state(1.0, 0.0, false)
	var previous: float = tm.current_scale
	var max_jump: float = 0.0
	for i: int in 60:
		tm.step(DT_60)
		assert_gte(tm.current_scale, previous - 1e-9, "montée monotone")
		max_jump = maxf(max_jump, tm.current_scale - previous)
		previous = tm.current_scale
	# Aucun saut brutal : moins d'un quart de la plage par image à 60 FPS.
	assert_lt(max_jump, 0.25, "plus grand saut par image : %.3f" % max_jump)


func test_partial_input_gives_intermediate_scale() -> void:
	tm.report_player_state(0.5, 0.0, false)
	_run(3.0)
	assert_between(tm.current_scale, tm.min_scale + 0.1, 0.9)


func test_stopping_freezes_world_again() -> void:
	tm.report_player_state(1.0, 0.0, false)
	_run(1.0)
	tm.report_player_state(0.0, 0.0, false)
	_run(1.5)
	assert_almost_eq(tm.current_scale, tm.min_scale, 0.005)


func test_freeze_is_softer_than_rise() -> void:
	# Montée de 0,03 à ~1 puis descente : à durée égale, la descente a moins avancé.
	tm.report_player_state(1.0, 0.0, false)
	_run(0.1)
	var risen: float = tm.current_scale - tm.min_scale
	_run(2.0)
	tm.report_player_state(0.0, 0.0, false)
	var top: float = tm.current_scale
	_run(0.1)
	var fallen: float = top - tm.current_scale
	assert_lt(fallen, risen, "le monde se fige plus doucement qu'il ne démarre")


# --- Caméra -----------------------------------------------------------------------

func test_looking_around_advances_time_slightly_and_is_capped() -> void:
	tm.report_player_state(0.0, 1000.0, false)
	_run(2.0)
	assert_almost_eq(tm.current_scale, tm.look_max_scale, 0.002)


func test_slow_look_is_proportional() -> void:
	tm.report_player_state(0.0, tm.look_full_speed * 0.5, false)
	_run(2.0)
	var expected: float = lerpf(tm.min_scale, tm.look_max_scale, 0.5)
	assert_almost_eq(tm.current_scale, expected, 0.002)


# --- En l'air ---------------------------------------------------------------------

func test_time_keeps_flowing_while_airborne() -> void:
	tm.report_player_state(0.0, 0.0, true)
	_run(1.0)
	assert_almost_eq(tm.current_scale, tm.airborne_scale, 0.005)


# --- Salves -----------------------------------------------------------------------

func test_burst_raises_time_then_decays() -> void:
	tm.burst(0.2, 1.0)
	_run(0.2)
	assert_gt(tm.current_scale, 0.9, "pendant la salve")
	_run(1.5)
	assert_almost_eq(tm.current_scale, tm.min_scale, 0.005)


func test_bursts_do_not_accumulate() -> void:
	tm.burst(0.25, 1.0)
	tm.burst(0.25, 1.0)
	tm.burst(0.25, 1.0)
	_run(0.25)
	tm.step(DT_60)
	assert_lt(tm.compute_target(), 0.5, "trois salves de 0,25 s ≠ 0,75 s")


func test_burst_keeps_longest_remaining_and_strongest_scale() -> void:
	tm.burst(0.3, 0.6)
	tm.burst(0.1, 1.0)
	assert_almost_eq(tm.compute_target(), 1.0, 1e-6)
	_run(0.2)
	assert_almost_eq(tm.compute_target(), 1.0, 1e-6, "la salve la plus longue continue")


# --- Mort -------------------------------------------------------------------------

func test_death_cuts_time_instantly() -> void:
	tm.report_player_state(1.0, 0.0, false)
	_run(1.0)
	tm.cut_on_death()
	assert_almost_eq(tm.current_scale, tm.death_scale, 1e-6, "coupure sans lissage")
	tm.burst(1.0)
	_run(1.0)
	assert_almost_eq(tm.current_scale, tm.death_scale, 1e-6, "rien ne relance le temps une fois mort")


func test_death_emits_signal_once() -> void:
	watch_signals(tm)
	tm.cut_on_death()
	tm.cut_on_death()
	assert_signal_emit_count(tm, "time_cut", 1)


func test_restart_revives_and_refreezes() -> void:
	tm.cut_on_death()
	tm.begin_level()
	assert_false(tm.is_dead())
	assert_almost_eq(tm.current_scale, tm.min_scale, 1e-6)


# --- Indépendance au framerate ----------------------------------------------------

func _simulate_sequence(dt: float) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	tm.begin_level()
	var phases: Array[Array] = [[1.0, 0.0, false, 0.5], [0.0, 0.0, false, 0.5], [0.0, 3.0, false, 0.5], [0.0, 0.0, true, 0.5]]
	for p: Array in phases:
		tm.report_player_state(p[0], p[1], p[2])
		_run(p[3], dt)
		samples.append(tm.current_scale)
	return samples


func test_smoothing_is_framerate_independent() -> void:
	var at_30: PackedFloat32Array = _simulate_sequence(1.0 / 30.0)
	var at_60: PackedFloat32Array = _simulate_sequence(1.0 / 60.0)
	var at_144: PackedFloat32Array = _simulate_sequence(1.0 / 144.0)
	for i: int in at_60.size():
		assert_almost_eq(at_30[i], at_60[i], 0.01, "30 vs 60 FPS, phase %d" % i)
		assert_almost_eq(at_144[i], at_60[i], 0.01, "144 vs 60 FPS, phase %d" % i)


# --- Conversions et isolation -----------------------------------------------------

func test_real_delta_conversion() -> void:
	var saved: float = Engine.time_scale
	Engine.time_scale = 0.25
	assert_almost_eq(tm.real_delta(0.25 / 60.0), 1.0 / 60.0, 1e-7)
	assert_almost_eq(tm.world_to_real_factor(), 4.0, 1e-6)
	Engine.time_scale = saved


func test_isolated_instance_never_touches_engine() -> void:
	var saved: float = Engine.time_scale
	tm.report_player_state(1.0, 0.0, false)
	_run(1.0)
	tm.cut_on_death()
	assert_eq(Engine.time_scale, saved)


func test_global_autoload_is_inactive_outside_levels() -> void:
	assert_false(TimeManager.active, "aucun niveau chargé : temps normal")
	assert_almost_eq(Engine.time_scale, 1.0, 1e-6)
