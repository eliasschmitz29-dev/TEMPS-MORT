extends Node3D
## Sonde de disponibilité des techniques de rendu (phase V0, tâches V0.7 à V0.10).
##
## Pour chaque technique : rendu SANS, rendu AVEC, écart moyen absolu entre les deux images
## (0..1, sur une image réduite). Écart ≈ 0 → la technique n'a aucun effet dans ce renderer.
## Tourne en natif (images enregistrées dans docs/captures/V0_spikes/probes/) et sur le web
## (préréglage d'export « WebSpikes » ; résultats imprimés dans la console, lus par tools/web_probe.cjs).
##
## Les résultats ne sont pas interprétés ici : le verdict « disponible / plan B » est écrit à la main
## dans le DEVLOG, à partir des écarts ET des images.

const ROOM_SCENE := "res://tests/spikes/render/spike_lightmap_baked.tscn"
const OUT_DIR := "res://docs/captures/V0_spikes/probes/"
const PACK_URL := "pack_test.pck"
const PACK_FILE := "user://pack_test.pck"
const PACK_TEXT_PATH := "res://pack_test/hello.txt"
const PACK_SCENE_PATH := "res://pack_test/pack_scene.tscn"
## Seuil indicatif : au-dessus, l'effet est visible.
const VISIBLE_DIFF := 0.002
## Part des pixels (pleine résolution) qui changent d'au moins CHANGED_STEP : capte les effets fins
## (anticrénelage sur les arêtes, particules, decal) que la moyenne sur image réduite écrase.
const VISIBLE_CHANGED := 0.002
const CHANGED_STEP := 12
const SETTLE_FRAMES := 6
const DIFF_SIZE := Vector2i(160, 90)
const THUMB_SIZE := Vector2i(480, 270)

var _env: Environment
var _camera: Camera3D
var _shots: Dictionary = {}
var _results: Array[Dictionary] = []
var _is_web: bool = OS.has_feature("web")
## Objets de test, créés une fois et activés par les sondes.
var _probe_nodes: Dictionary = {}
## Copie de l'environnement d'origine : chaque sonde repart de là (aucune fuite de réglage).
var _env_reference: Environment


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var room := (load(ROOM_SCENE) as PackedScene).instantiate() as Node3D
	add_child(room)
	_env = (room.get_node("WorldEnvironment") as WorldEnvironment).environment
	for marker: Node in room.get_node("Shots").get_children():
		_shots[marker.name] = (marker as Marker3D).global_transform
	_camera = Camera3D.new()
	_camera.fov = 75.0
	_camera.near = 0.05
	add_child(_camera)
	_camera.make_current()
	_build_probe_nodes(room)
	_env_reference = _env.duplicate() as Environment
	await _frames(20)

	for probe: Array in _probe_list():
		await _run_probe(probe[0] as String, probe[1], probe[2] as Callable)
	await _probe_resource_pack()

	_write_results()
	print("PROBE_DONE count=%d platform=%s" % [_results.size(), _platform()])
	if not _is_web:
		get_tree().quit()


## [nom, point de vue, réglage(on: bool)]
func _probe_list() -> Array:
	return [
		["control_noop_a", "Shot_A_Wide", func(_on: bool) -> void: pass],
		["lightmap_gi", "Shot_A_Wide", func(on: bool) -> void: _room_lightmap().visible = on],
		["glow", "Shot_A_Wide", func(on: bool) -> void: _env.glow_enabled = on],
		["tonemap_filmic", "Shot_A_Wide", func(on: bool) -> void: _env.tonemap_mode = Environment.TONE_MAPPER_FILMIC if on else Environment.TONE_MAPPER_LINEAR],
		["tonemap_aces", "Shot_A_Wide", func(on: bool) -> void: _env.tonemap_mode = Environment.TONE_MAPPER_ACES if on else Environment.TONE_MAPPER_LINEAR],
		["tonemap_agx", "Shot_A_Wide", func(on: bool) -> void: _env.tonemap_mode = Environment.TONE_MAPPER_AGX if on else Environment.TONE_MAPPER_LINEAR],
		["fog_depth", "Shot_A_Wide", func(on: bool) -> void: _set_fog(on, 0.0)],
		["fog_height", "Shot_A_Wide", func(on: bool) -> void: _set_fog(true, 3.0 if on else 0.0)],
		["volumetric_fog", "Shot_A_Wide", func(on: bool) -> void: _env.volumetric_fog_enabled = on],
		["ssao", "Shot_A_Wide", func(on: bool) -> void: _env.ssao_enabled = on],
		["ssil", "Shot_A_Wide", func(on: bool) -> void: _env.ssil_enabled = on],
		["ssr", "Shot_A_Wide", func(on: bool) -> void: _env.ssr_enabled = on],
		["sdfgi", "Shot_A_Wide", func(on: bool) -> void: _env.sdfgi_enabled = on],
		["adjustments_bcs", "Shot_A_Wide", func(on: bool) -> void: _set_adjust(on, 0.0 if on else 1.0, null)],
		["color_lut_3d", "Shot_A_Wide", func(on: bool) -> void: _set_adjust(true, 1.0, _make_lut() if on else null)],
		["control_noop_b", "Shot_C_Counter", func(_on: bool) -> void: pass],
		["msaa_4x", "Shot_C_Counter", func(on: bool) -> void: get_viewport().msaa_3d = Viewport.MSAA_4X if on else Viewport.MSAA_DISABLED],
		["fxaa", "Shot_C_Counter", func(on: bool) -> void: get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if on else Viewport.SCREEN_SPACE_AA_DISABLED],
		["smaa", "Shot_C_Counter", func(on: bool) -> void: get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if on else Viewport.SCREEN_SPACE_AA_DISABLED],
		["taa", "Shot_C_Counter", func(on: bool) -> void: get_viewport().use_taa = on],
		["scale_3d_half", "Shot_C_Counter", func(on: bool) -> void: get_viewport().scaling_3d_scale = 0.5 if on else 1.0],
		["screen_texture", "Shot_A_Wide", func(on: bool) -> void: _show_quad("screen", on)],
		["depth_texture", "Shot_A_Wide", func(on: bool) -> void: _show_quad("depth", on)],
		["refraction_material", [Vector3(2.6, 1.4, 1.6), Vector3(1.2, 1.25, 0.5)], func(on: bool) -> void: _show_glass(on)],
		["decal", "Shot_A_Wide", func(on: bool) -> void: (_probe_nodes["decal"] as Decal).visible = on],
		["reflection_probe", [Vector3(0.0, 1.5, 0.6), Vector3(0.0, 1.3, -1.0)], func(on: bool) -> void: (_probe_nodes["probe"] as ReflectionProbe).visible = on],
		["spot_shadow", "Shot_A_Wide", func(on: bool) -> void: (_probe_nodes["spot"] as SpotLight3D).shadow_enabled = on],
		["multimesh_400", "Shot_A_Wide", func(on: bool) -> void: (_probe_nodes["multimesh"] as Node3D).visible = on],
		["cpu_particles", "Shot_A_Wide", func(on: bool) -> void: (_probe_nodes["cpu_particles"] as Node3D).visible = on],
		["gpu_particles", "Shot_A_Wide", func(on: bool) -> void: (_probe_nodes["gpu_particles"] as Node3D).visible = on],
		["panorama_sky", "Shot_B_Window", func(on: bool) -> void: _set_sky(on)],
	]


func _run_probe(probe_name: String, shot: Variant, setter: Callable) -> void:
	if shot is Array:
		var view: Array = shot
		_camera.global_transform = Transform3D(Basis(), view[0] as Vector3).looking_at(view[1] as Vector3)
	else:
		_camera.global_transform = _shots[shot] as Transform3D
	setter.call(false)
	var calls_off := await _settle()
	var img_off := get_viewport().get_texture().get_image()
	setter.call(true)
	var calls_on := await _settle()
	var img_on := get_viewport().get_texture().get_image()
	setter.call(false)
	_reset_environment()
	var diff := _mean_abs_diff(img_off, img_on)
	var changed := _changed_fraction(img_off, img_on)
	var result := {
		"name": probe_name, "diff": snappedf(diff, 0.00001), "changed_px": snappedf(changed, 0.00001),
		"visible": diff > VISIBLE_DIFF or changed > VISIBLE_CHANGED,
		"draw_calls_off": calls_off, "draw_calls_on": calls_on,
	}
	_results.append(result)
	print("PROBE_JSON ", JSON.stringify(result))
	if not _is_web:
		_save_pair(probe_name, img_off, img_on)
		if probe_name in ["msaa_4x", "fxaa", "smaa", "taa", "scale_3d_half"]:
			_save_crop_pair(probe_name, img_off, img_on)


## Pack de ressources chargé à la demande (V0.10) : téléchargement HTTP sur le web, puis
## load_resource_pack() et lecture d'un fichier et d'une scène venus du pack.
func _probe_resource_pack() -> void:
	var result := {"name": "resource_pack_on_demand", "visible": false, "diff": 0.0, "detail": ""}
	var started := Time.get_ticks_msec()
	var path := PACK_FILE
	if _is_web:
		var http := HTTPRequest.new()
		http.download_file = PACK_FILE
		add_child(http)
		var err := http.request(PACK_URL)
		if err != OK:
			result["detail"] = "requête impossible (%d)" % err
		else:
			var response: Array = await http.request_completed
			if int(response[0]) != HTTPRequest.RESULT_SUCCESS or int(response[1]) != 200:
				result["detail"] = "téléchargement échoué (result=%d, http=%d)" % [response[0], response[1]]
				path = ""
		http.queue_free()
	else:
		path = ProjectSettings.globalize_path("res://build/web_spikes/" + PACK_URL)
	if path != "" and str(result["detail"]).is_empty():
		var loaded := ProjectSettings.load_resource_pack(path)
		var text := FileAccess.get_file_as_string(PACK_TEXT_PATH) if loaded else ""
		var scene := load(PACK_SCENE_PATH) as PackedScene if loaded else null
		var ok := loaded and text.strip_edges() == "pack OK" and scene != null and scene.instantiate() != null
		result["visible"] = ok
		result["detail"] = "pack=%s texte=%s scène=%s en %d ms" % [loaded, text.strip_edges(), scene != null, Time.get_ticks_msec() - started]
	_results.append(result)
	print("PROBE_JSON ", JSON.stringify(result))


func _build_probe_nodes(room: Node3D) -> void:
	# Objet émissif (glow), sphère métallique lisse (reflets), bloc à arêtes vives (anticrénelage).
	var emissive := StandardMaterial3D.new()
	emissive.emission_enabled = true
	emissive.emission = Color(1.0, 0.55, 0.2)
	emissive.emission_energy_multiplier = 6.0
	_add_mesh(room, _sphere(0.25), emissive, Vector3(-2.5, 2.3, -2.6))
	var chrome := StandardMaterial3D.new()
	chrome.metallic = 1.0
	chrome.roughness = 0.05
	_add_mesh(room, _sphere(0.5), chrome, Vector3(0.0, 1.3, -1.0))

	var quad_screen := _make_quad("shader_type spatial;\nrender_mode unshaded, cull_disabled;\nuniform sampler2D screen_tex : hint_screen_texture, filter_linear;\nvoid fragment() { ALBEDO = vec3(1.0) - texture(screen_tex, SCREEN_UV).rgb; }\n")
	var quad_depth := _make_quad("shader_type spatial;\nrender_mode unshaded, cull_disabled;\nuniform sampler2D depth_tex : hint_depth_texture;\nvoid fragment() { float d = texture(depth_tex, SCREEN_UV).r; ALBEDO = vec3(fract(d * 50.0)); }\n")
	var quad_black := _make_quad("shader_type spatial;\nrender_mode unshaded, cull_disabled;\nvoid fragment() { ALBEDO = vec3(0.0); }\n")
	for quad: MeshInstance3D in [quad_screen, quad_depth, quad_black]:
		quad.position = Vector3(-1.5, 1.4, 0.6)
		quad.rotation_degrees = Vector3(0, -45, 0)
		quad.visible = false
		room.add_child(quad)
	_probe_nodes["screen"] = quad_screen
	_probe_nodes["depth"] = quad_depth
	_probe_nodes["black"] = quad_black

	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.6, 0.9, 1.0, 0.35)
	glass.roughness = 0.05
	glass.refraction_enabled = false
	glass.refraction_scale = 0.25
	_probe_nodes["glass_mat"] = glass
	_add_mesh(room, _sphere(0.45), glass, Vector3(1.2, 1.25, 0.5))

	var decal := Decal.new()
	decal.size = Vector3(2.0, 1.0, 2.0)
	decal.texture_albedo = _make_gradient_texture(Color(0.9, 0.1, 0.05), Color(0.1, 0.9, 1.0))
	decal.position = Vector3(-0.5, 0.0, 2.0)
	room.add_child(decal)
	_probe_nodes["decal"] = decal

	var probe := ReflectionProbe.new()
	probe.size = Vector3(10, 4.2, 10)
	probe.position = Vector3(0, 2.0, 0)
	probe.interior = true
	probe.update_mode = ReflectionProbe.UPDATE_ALWAYS
	room.add_child(probe)
	_probe_nodes["probe"] = probe

	var spot := SpotLight3D.new()
	spot.light_color = Color(1.0, 0.85, 0.7)
	spot.light_energy = 4.0
	spot.spot_range = 8.0
	spot.spot_angle = 35.0
	spot.position = Vector3(0.0, 3.8, 1.5)
	spot.rotation_degrees = Vector3(-90, 0, 0)
	room.add_child(spot)
	_probe_nodes["spot"] = spot

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var cube := BoxMesh.new()
	cube.size = Vector3(0.12, 0.12, 0.12)
	mm.mesh = cube
	mm.instance_count = 400
	for i: int in mm.instance_count:
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(-4.0 + (i % 20) * 0.4, 0.06, 2.0 + (i / 20) * 0.15)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	room.add_child(mmi)
	_probe_nodes["multimesh"] = mmi

	var cpu := CPUParticles3D.new()
	cpu.amount = 300
	cpu.preprocess = 2.0
	cpu.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	cpu.emission_box_extents = Vector3(2, 1, 2)
	cpu.gravity = Vector3.ZERO
	cpu.mesh = _sphere(0.04)
	cpu.position = Vector3(0, 1.5, 1.0)
	room.add_child(cpu)
	_probe_nodes["cpu_particles"] = cpu

	var gpu := GPUParticles3D.new()
	gpu.amount = 300
	gpu.preprocess = 2.0
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(2, 1, 2)
	pm.gravity = Vector3.ZERO
	gpu.process_material = pm
	gpu.draw_pass_1 = _sphere(0.04)
	gpu.position = Vector3(0, 1.5, 1.0)
	room.add_child(gpu)
	_probe_nodes["gpu_particles"] = gpu

	for key: String in ["decal", "probe", "multimesh", "cpu_particles", "gpu_particles"]:
		(_probe_nodes[key] as Node3D).visible = false


func _reset_environment() -> void:
	for prop: Dictionary in _env_reference.get_property_list():
		if int(prop["usage"]) & PROPERTY_USAGE_STORAGE:
			_env.set(prop["name"], _env_reference.get(prop["name"]))
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	get_viewport().use_taa = false
	get_viewport().scaling_3d_scale = 1.0
	_room_lightmap().visible = true


func _room_lightmap() -> LightmapGI:
	return find_children("*", "LightmapGI", true, false)[0] as LightmapGI


func _set_fog(on: bool, height_density: float) -> void:
	_env.fog_enabled = on
	_env.fog_light_color = Color(0.25, 0.3, 0.45)
	_env.fog_density = 0.08
	_env.fog_height = 0.6
	_env.fog_height_density = height_density


func _set_adjust(on: bool, saturation: float, lut: Texture3D) -> void:
	_env.adjustment_enabled = on
	_env.adjustment_saturation = saturation
	_env.adjustment_color_correction = lut


## LUT 3D de test 16³ qui permute les canaux (rouge → bleu) : effet impossible à confondre.
func _make_lut() -> ImageTexture3D:
	var size := 16
	var layers: Array[Image] = []
	for z: int in size:
		var img := Image.create(size, size, false, Image.FORMAT_RGB8)
		for y: int in size:
			for x: int in size:
				img.set_pixel(x, y, Color(z / 15.0, y / 15.0, x / 15.0))
		layers.append(img)
	var tex := ImageTexture3D.new()
	tex.create(Image.FORMAT_RGB8, size, size, size, false, layers)
	return tex


func _set_sky(on: bool) -> void:
	if on:
		var sky_mat := PanoramaSkyMaterial.new()
		sky_mat.panorama = _make_gradient_texture(Color(0.9, 0.4, 0.1), Color(0.1, 0.2, 0.9))
		var sky := Sky.new()
		sky.sky_material = sky_mat
		_env.sky = sky
		_env.background_mode = Environment.BG_SKY
	else:
		_env.background_mode = Environment.BG_COLOR


func _show_quad(key: String, on: bool) -> void:
	# Référence « sans » : un quad noir au même endroit (sinon on mesurerait l'ajout du quad).
	(_probe_nodes["black"] as Node3D).visible = not on
	(_probe_nodes[key] as Node3D).visible = on
	if not on:
		return


func _show_glass(on: bool) -> void:
	(_probe_nodes["glass_mat"] as StandardMaterial3D).refraction_enabled = on


func _save_pair(probe_name: String, img_off: Image, img_on: Image) -> void:
	var a := img_off.duplicate() as Image
	var b := img_on.duplicate() as Image
	a.resize(THUMB_SIZE.x, THUMB_SIZE.y, Image.INTERPOLATE_BILINEAR)
	b.resize(THUMB_SIZE.x, THUMB_SIZE.y, Image.INTERPOLATE_BILINEAR)
	a.convert(Image.FORMAT_RGB8)
	b.convert(Image.FORMAT_RGB8)
	var d := _amplified_diff(a, b)
	var pair := Image.create(THUMB_SIZE.x * 3 + 16, THUMB_SIZE.y, false, Image.FORMAT_RGB8)
	pair.fill(Color(0.08, 0.08, 0.1))
	pair.blit_rect(a, Rect2i(Vector2i.ZERO, THUMB_SIZE), Vector2i.ZERO)
	pair.blit_rect(b, Rect2i(Vector2i.ZERO, THUMB_SIZE), Vector2i(THUMB_SIZE.x + 8, 0))
	pair.blit_rect(d, Rect2i(Vector2i.ZERO, THUMB_SIZE), Vector2i(THUMB_SIZE.x * 2 + 16, 0))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	pair.save_png(ProjectSettings.globalize_path(OUT_DIR + probe_name + ".png"))


## Zone centrale 240 × 135 en pleine résolution, agrandie ×2 au plus proche voisin (arêtes visibles).
func _save_crop_pair(probe_name: String, img_off: Image, img_on: Image) -> void:
	var src := Rect2i(img_off.get_width() / 2 - 200, img_off.get_height() / 2 - 120, 240, 135)
	var a := img_off.get_region(src)
	var b := img_on.get_region(src)
	a.resize(THUMB_SIZE.x, THUMB_SIZE.y, Image.INTERPOLATE_NEAREST)
	b.resize(THUMB_SIZE.x, THUMB_SIZE.y, Image.INTERPOLATE_NEAREST)
	_save_pair(probe_name + "_crop", a, b)


## Différence absolue ×8 (noir = identique) : montre où l'effet agit.
func _amplified_diff(a: Image, b: Image) -> Image:
	var da := a.get_data()
	var db := b.get_data()
	var out := PackedByteArray()
	out.resize(da.size())
	for i: int in da.size():
		out[i] = mini(absi(da[i] - db[i]) * 8, 255)
	return Image.create_from_data(a.get_width(), a.get_height(), false, Image.FORMAT_RGB8, out)


func _write_results() -> void:
	var payload := JSON.stringify({
		"platform": _platform(), "adapter": RenderingServer.get_video_adapter_name(),
		"godot": Engine.get_version_info()["string"], "results": _results,
	}, "\t")
	if _is_web:
		return
	var file := FileAccess.open(ProjectSettings.globalize_path(OUT_DIR + "probes_native.json"), FileAccess.WRITE)
	file.store_string(payload)
	file.close()


func _platform() -> String:
	return "web" if _is_web else OS.get_name().to_lower()


func _mean_abs_diff(a: Image, b: Image) -> float:
	var x := a.duplicate() as Image
	var y := b.duplicate() as Image
	x.convert(Image.FORMAT_RGB8)
	y.convert(Image.FORMAT_RGB8)
	x.resize(DIFF_SIZE.x, DIFF_SIZE.y, Image.INTERPOLATE_BILINEAR)
	y.resize(DIFF_SIZE.x, DIFF_SIZE.y, Image.INTERPOLATE_BILINEAR)
	var da := x.get_data()
	var db := y.get_data()
	var total := 0
	for i: int in da.size():
		total += absi(da[i] - db[i])
	return float(total) / (255.0 * da.size())


func _changed_fraction(a: Image, b: Image) -> float:
	var x := a.duplicate() as Image
	var y := b.duplicate() as Image
	x.convert(Image.FORMAT_RGB8)
	y.convert(Image.FORMAT_RGB8)
	var da := x.get_data()
	var db := y.get_data()
	var changed := 0
	var i := 0
	while i < da.size():
		if absi(da[i] - db[i]) + absi(da[i + 1] - db[i + 1]) + absi(da[i + 2] - db[i + 2]) >= CHANGED_STEP:
			changed += 1
		i += 3
	return float(changed) / float(da.size() / 3)


func _settle() -> int:
	await _frames(SETTLE_FRAMES)
	return int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().process_frame


func _sphere(radius: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	return s


func _add_mesh(parent: Node3D, mesh: Mesh, material: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
	parent.add_child(mi)
	return mi


func _make_quad(code: String) -> MeshInstance3D:
	var shader := Shader.new()
	shader.code = code
	var mat := ShaderMaterial.new()
	mat.shader = shader
	var quad := QuadMesh.new()
	quad.size = Vector2(1.6, 1.6)
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.material_override = mat
	return mi


func _make_gradient_texture(from: Color, to: Color) -> ImageTexture:
	var img := Image.create(64, 32, false, Image.FORMAT_RGB8)
	for y: int in 32:
		for x: int in 64:
			img.set_pixel(x, y, from.lerp(to, x / 63.0))
	return ImageTexture.create_from_image(img)
