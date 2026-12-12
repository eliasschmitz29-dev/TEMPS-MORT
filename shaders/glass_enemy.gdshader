// Verre cyan électrique des ennemis (DA V2 §9) : complémentaire des intérieurs chauds, donc lisible.
// Facettes plates calculées à partir des dérivées écran (aspect de verre taillé, sans modèle détaillé).
// Bord (Fresnel) très lumineux pour que la silhouette se lise même dans la pénombre.
// `alert` (0..1) blanchit le verre pendant la télégraphie d'une attaque : le danger se voit.
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, specular_schlick_ggx;

uniform vec3 glass_color : source_color = vec3(0.12, 0.82, 1.0);
uniform float base_alpha : hint_range(0.0, 1.0) = 0.58;
uniform float rim_power = 2.2;
uniform float rim_glow = 2.4;
uniform float core_glow = 0.35;
uniform float alert : hint_range(0.0, 1.0) = 0.0;
uniform float stunned : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(n, VIEW) < 0.0) {
		n = -n;
	}
	NORMAL = n;
	float facing = clamp(dot(n, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - facing, rim_power);
	// Variation par facette : une valeur pseudo-aléatoire stable selon l'orientation de la facette.
	float facet = fract(sin(dot(floor(n * 7.0), vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	vec3 tint = mix(glass_color, vec3(0.55, 0.45, 1.0), stunned * 0.6);
	ALBEDO = tint * 0.25;
	ROUGHNESS = 0.06;
	SPECULAR = 0.9;
	vec3 hot = vec3(1.0, 0.96, 0.9);
	EMISSION = tint * (core_glow * (0.6 + 0.8 * facet) + rim * rim_glow) + hot * alert * (0.4 + rim * 2.5);
	ALPHA = clamp(base_alpha + rim * 0.4 + facet * 0.08 + alert * 0.2, 0.0, 1.0);
}
