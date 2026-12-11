// Greybox : couleur papier/béton + quadrillage métrique en espace monde.
// Lignes fines tous les 1 m, lignes marquées tous les `major_every` m.
// Projection selon la normale dominante (triplanaire « dure »), donc la grille
// reste alignée et à l'échelle quelle que soit la taille du bloc.
// Anti-crénelage des lignes par fwidth() : pas de scintillement au loin.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 base_color : source_color = vec3(0.87, 0.84, 0.79);
uniform vec3 line_color : source_color = vec3(0.60, 0.57, 0.53);
uniform float major_every = 5.0;
uniform float minor_strength : hint_range(0.0, 1.0) = 0.35;
uniform float roughness : hint_range(0.0, 1.0) = 0.92;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// 1 sur une ligne de grille, 0 ailleurs, avec un bord lissé d'environ 1 pixel.
float grid_line(vec2 p, float width_px) {
	vec2 d = abs(fract(p - 0.5) - 0.5) / max(fwidth(p), vec2(1e-5));
	return 1.0 - clamp(min(d.x, d.y) / width_px, 0.0, 1.0);
}

void fragment() {
	vec3 n = abs(world_normal);
	vec2 uv = n.y > 0.5 ? world_pos.xz : (n.x > 0.5 ? world_pos.zy : world_pos.xy);
	float minor = grid_line(uv, 1.0) * minor_strength;
	float major = grid_line(uv / major_every, 1.6);
	ALBEDO = mix(base_color, line_color, max(minor, major));
	ROUGHNESS = roughness;
}
