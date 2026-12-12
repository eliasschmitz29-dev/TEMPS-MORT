@tool
class_name Lamp
extends Node3D
## Luminaire d'intérieur (DA V2) : un abat-jour lumineux + une lumière ambrée.
## La lumière est une OmniLight3D sans ombre (le renderer Compatibility limite le nombre
## de lumières par objet : voir docs/DEVLOG.md, plan B de l'éclairage précalculé).

@export_enum("ceiling", "sconce", "pendant", "strip", "table") var kind: String = "ceiling":
	set(value):
		kind = value
		_rebuild()
@export var light_color: Color = Color(1.0, 0.7, 0.42):
	set(value):
		light_color = value
		_rebuild()
@export_range(0.0, 8.0, 0.05) var energy: float = 1.6:
	set(value):
		energy = value
		_rebuild()
@export_range(1.0, 30.0, 0.5) var light_range: float = 7.0:
	set(value):
		light_range = value
		_rebuild()

static var _fixture_mat: StandardMaterial3D

var _light: OmniLight3D
var _shade: MeshInstance3D
var _fixture: MeshInstance3D


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _light == null:
		_light = OmniLight3D.new()
		add_child(_light, false, Node.INTERNAL_MODE_FRONT)
		_shade = MeshInstance3D.new()
		_shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_shade, false, Node.INTERNAL_MODE_FRONT)
		_fixture = MeshInstance3D.new()
		_fixture.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_fixture, false, Node.INTERNAL_MODE_FRONT)
	_light.light_color = light_color
	_light.light_energy = energy
	_light.omni_range = light_range
	_light.omni_attenuation = 1.4
	_light.shadow_enabled = false
	_light.light_specular = 0.8
	_shade.material_override = SurfaceLibrary.material("lamp")
	_fixture.material_override = _fixture_material()
	var shade_mesh: Mesh
	var fixture := BoxMesh.new()
	match kind:
		"sconce":
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.09
			cyl.bottom_radius = 0.13
			cyl.height = 0.22
			cyl.radial_segments = 12
			shade_mesh = cyl
			fixture.size = Vector3(0.08, 0.2, 0.06)
			_fixture.position = Vector3(0, 0, 0.08)
			_light.position = Vector3(0, 0, -0.25)
		"pendant":
			var cone := CylinderMesh.new()
			cone.top_radius = 0.06
			cone.bottom_radius = 0.24
			cone.height = 0.2
			cone.radial_segments = 16
			shade_mesh = cone
			fixture.size = Vector3(0.015, 0.9, 0.015)
			_fixture.position = Vector3(0, 0.55, 0)
			_light.position = Vector3(0, -0.25, 0)
		"strip":
			var strip := BoxMesh.new()
			strip.size = Vector3(1.6, 0.04, 0.12)
			shade_mesh = strip
			fixture.size = Vector3(1.7, 0.03, 0.16)
			_fixture.position = Vector3(0, 0.03, 0)
			_light.position = Vector3(0, -0.3, 0)
		"table":
			var tcyl := CylinderMesh.new()
			tcyl.top_radius = 0.1
			tcyl.bottom_radius = 0.17
			tcyl.height = 0.2
			tcyl.radial_segments = 12
			shade_mesh = tcyl
			fixture.size = Vector3(0.03, 0.35, 0.03)
			_fixture.position = Vector3(0, -0.25, 0)
			_light.position = Vector3(0, -0.05, 0)
		_:
			var disc := CylinderMesh.new()
			disc.top_radius = 0.28
			disc.bottom_radius = 0.3
			disc.height = 0.05
			disc.radial_segments = 20
			shade_mesh = disc
			fixture.size = Vector3(0.66, 0.03, 0.66)
			_fixture.position = Vector3(0, 0.035, 0)
			_light.position = Vector3(0, -0.35, 0)
	_shade.mesh = shade_mesh
	_fixture.mesh = fixture


static func _fixture_material() -> StandardMaterial3D:
	if _fixture_mat == null:
		_fixture_mat = StandardMaterial3D.new()
		_fixture_mat.albedo_color = Color(0.7, 0.52, 0.27)
		_fixture_mat.metallic = 1.0
		_fixture_mat.roughness = 0.3
	return _fixture_mat
