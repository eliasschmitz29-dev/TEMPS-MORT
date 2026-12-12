// Traînée de balle : ruban « billboard axial ».
// Le maillage est un ruban plat de longueur 1 le long de +Z local (UV.y : 0 tête → 1 queue).
// Dans le vertex shader, chaque bord est écarté perpendiculairement à la fois à
// l'axe de la balle et à la direction de la caméra : le ruban fait toujours face
// au joueur, donc la trajectoire reste lisible sous tous les angles, à l'arrêt.
// La longueur est donnée par l'échelle Z du nœud (= distance parcourue, plafonnée).
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, world_vertex_coords;

// DA V2 : cœur blanc incandescent, halo orange (valeurs > 1 : captées par la brillance).
uniform vec3 head_color = vec3(3.2, 2.5, 1.7);
uniform vec3 tail_color = vec3(2.2, 0.75, 0.18);
uniform float width = 0.05;
uniform float head_alpha : hint_range(0.0, 1.0) = 0.95;

void vertex() {
	// VERTEX est déjà en espace monde (world_vertex_coords). On retrouve le
	// point sur l'axe en retirant le décalage latéral d'origine (±0,5 sur X local).
	float side_sign = UV.x - 0.5;
	vec3 axis_x = MODEL_MATRIX[0].xyz;
	vec3 base = VERTEX - axis_x * side_sign;
	vec3 axis = normalize(MODEL_MATRIX[2].xyz + vec3(1e-6));
	vec3 to_cam = normalize(CAMERA_POSITION_WORLD - base);
	vec3 side = normalize(cross(axis, to_cam) + vec3(1e-6));
	float taper = mix(1.0, 0.35, UV.y);
	VERTEX = base + side * side_sign * 2.0 * width * taper;
}

void fragment() {
	float t = UV.y;
	// Bord du ruban adouci, cœur plus opaque.
	float edge = 1.0 - pow(abs(UV.x - 0.5) * 2.0, 3.0);
	ALBEDO = mix(head_color, tail_color, t);
	ALPHA = head_alpha * pow(1.0 - t, 1.6) * edge;
}
