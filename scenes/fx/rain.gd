@tool
class_name Rain
extends GPUParticles3D
## Pluie derrière les fenêtres (DA V2 : extérieurs froids, pluie). Les particules suivent l'échelle
## de temps du monde : quand le joueur s'arrête, les gouttes restent suspendues. C'est voulu :
## c'est la signature visuelle du jeu, visible dès le premier regard dehors.

@export var area: Vector3 = Vector3(12.0, 8.0, 4.0):
	set(value):
		area = value
		_rebuild()
@export_range(50, 3000) var drops: int = 700:
	set(value):
		drops = value
		_rebuild()


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	amount = drops
	lifetime = maxf(area.y / 15.0, 0.2)
	preprocess = 1.2
	explosiveness = 0.0
	local_coords = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_aabb = AABB(-area * 0.5 - Vector3(0, area.y, 0), area + Vector3(0, area.y * 1.5, 0))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(area.x * 0.5, 0.2, area.z * 0.5)
	pm.direction = Vector3(0.08, -1.0, 0.0)
	pm.spread = 2.0
	pm.initial_velocity_min = 13.0
	pm.initial_velocity_max = 16.0
	pm.gravity = Vector3(0, -6.0, 0)
	pm.scale_min = 0.7
	pm.scale_max = 1.2
	process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.012, 0.55)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(0.55, 0.68, 0.95, 0.45)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	mat.billboard_keep_scale = true
	mat.disable_receive_shadows = true
	quad.material = mat
	draw_pass_1 = quad
	emitting = true
