class_name SurfaceLibrary
extends RefCounted
## Bibliothèque des matériaux de décor de la DA V2 (« béton, laiton et heure bleue »).
## Un matériau partagé par surface : les blocs qui l'utilisent se regroupent au rendu.
## Palette chaude à l'intérieur ; le cyan est réservé aux ennemis (lisibilité, GDD §9).

const SHADER: Shader = preload("res://shaders/world_surface.gdshader")

## Paramètres par surface (clés = paramètres de world_surface.gdshader).
const PRESETS: Dictionary = {
	"concrete": {
		"base_color": Color(0.56, 0.54, 0.5), "accent_color": Color(0.36, 0.35, 0.33),
		"pattern": 3, "tile_size": Vector2(2.4, 1.2), "seam_width": 0.012, "variation": 0.32,
		"noise_scale": 0.45, "cell_contrast": 0.12, "roughness": 0.86,
	},
	"plaster": {
		"base_color": Color(0.62, 0.52, 0.42), "accent_color": Color(0.5, 0.42, 0.34),
		"pattern": 0, "variation": 0.12, "noise_scale": 0.35, "roughness": 0.9,
	},
	"wood_dark": {
		"base_color": Color(0.26, 0.14, 0.08), "accent_color": Color(0.1, 0.05, 0.03),
		"pattern": 2, "tile_size": Vector2(1.6, 0.16), "seam_width": 0.006, "variation": 0.2,
		"cell_contrast": 0.25, "roughness": 0.42, "specular_amount": 0.55,
	},
	"wood_panel": {
		"base_color": Color(0.34, 0.19, 0.11), "accent_color": Color(0.14, 0.07, 0.04),
		"pattern": 3, "tile_size": Vector2(0.9, 1.1), "seam_width": 0.03, "variation": 0.15,
		"cell_contrast": 0.15, "roughness": 0.4,
	},
	"brass": {
		"base_color": Color(0.82, 0.6, 0.3), "accent_color": Color(0.5, 0.36, 0.18),
		"pattern": 0, "variation": 0.1, "noise_scale": 1.5, "roughness": 0.3, "metallic": 0.55,
		"specular_amount": 0.9,
	},
	"marble": {
		"base_color": Color(0.78, 0.75, 0.7), "accent_color": Color(0.55, 0.52, 0.48),
		"pattern": 1, "tile_size": Vector2(1.2, 1.2), "seam_width": 0.008, "variation": 0.22,
		"noise_scale": 0.9, "cell_contrast": 0.1, "roughness": 0.12, "specular_amount": 0.7,
	},
	"stone_floor": {
		"base_color": Color(0.22, 0.21, 0.2), "accent_color": Color(0.14, 0.12, 0.1),
		"pattern": 1, "tile_size": Vector2(0.9, 0.9), "seam_width": 0.012, "variation": 0.2,
		"cell_contrast": 0.3, "roughness": 0.22, "specular_amount": 0.7,
	},
	"wet_tile": {
		"base_color": Color(0.2, 0.19, 0.19), "accent_color": Color(0.1, 0.09, 0.09),
		"pattern": 1, "tile_size": Vector2(0.6, 0.6), "seam_width": 0.01, "variation": 0.25,
		"cell_contrast": 0.25, "roughness": 0.35, "wetness": 0.85,
	},
	"carpet": {
		"base_color": Color(0.34, 0.08, 0.07), "accent_color": Color(0.42, 0.26, 0.12),
		"pattern": 4, "tile_size": Vector2(0.55, 0.55), "seam_width": 0.008, "variation": 0.15,
		"cell_contrast": 0.1, "roughness": 1.0, "specular_amount": 0.1,
	},
	"metal_dark": {
		"base_color": Color(0.1, 0.1, 0.11), "accent_color": Color(0.05, 0.05, 0.055),
		"pattern": 3, "tile_size": Vector2(0.6, 2.2), "seam_width": 0.01, "variation": 0.12,
		"roughness": 0.35, "metallic": 0.5,
	},
	"leather": {
		"base_color": Color(0.24, 0.05, 0.05), "accent_color": Color(0.12, 0.02, 0.02),
		"pattern": 3, "tile_size": Vector2(0.45, 0.45), "seam_width": 0.02, "variation": 0.15,
		"roughness": 0.55,
	},
	"lamp": {
		"base_color": Color(1.0, 0.8, 0.55), "pattern": 0, "variation": 0.0, "roughness": 0.6,
		"emission_color": Color(1.0, 0.68, 0.36), "emission_energy": 4.0,
	},
	"bottles": {
		"base_color": Color(0.2, 0.25, 0.15), "accent_color": Color(0.9, 0.55, 0.2),
		"pattern": 3, "tile_size": Vector2(0.11, 0.32), "seam_width": 0.035, "variation": 0.5,
		"noise_scale": 4.0, "cell_contrast": 0.9, "roughness": 0.1,
		"emission_color": Color(1.0, 0.55, 0.2), "emission_energy": 0.55,
	},
	"ceiling": {
		"base_color": Color(0.24, 0.21, 0.18), "accent_color": Color(0.16, 0.14, 0.12),
		"pattern": 3, "tile_size": Vector2(1.2, 1.2), "seam_width": 0.015, "variation": 0.1,
		"roughness": 0.95,
	},
}

static var _cache: Dictionary = {}


static func has_surface(surface: String) -> bool:
	return PRESETS.has(surface)


static func material(surface: String) -> ShaderMaterial:
	if _cache.has(surface):
		return _cache[surface]
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	var preset: Dictionary = PRESETS.get(surface, {})
	for key: String in preset:
		mat.set_shader_parameter(StringName(key), preset[key])
	_cache[surface] = mat
	return mat
