// Matériau de décor procédural (DA V2 « béton, laiton et heure bleue »), sans texture à télécharger.
// Projection triplanaire « dure » en coordonnées MONDE : aucune couture entre blocs, aucune
// répétition visible (variation macro par bruit fractal), échelle constante quelle que soit la taille.
// Motifs : 0 uni · 1 carreaux · 2 lames de parquet · 3 panneaux (béton banché, boiseries) · 4 moquette.
// `wetness` crée des flaques sur les surfaces horizontales (albédo assombri, rugosité quasi nulle).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 base_color : source_color = vec3(0.6, 0.58, 0.55);
uniform vec3 accent_color : source_color = vec3(0.3, 0.28, 0.26);
uniform int pattern = 0;
uniform vec2 tile_size = vec2(1.0, 1.0);
uniform float seam_width = 0.02;
uniform float variation : hint_range(0.0, 1.0) = 0.15;
uniform float noise_scale = 0.5;
uniform float cell_contrast : hint_range(0.0, 1.0) = 0.1;
uniform float roughness : hint_range(0.0, 1.0) = 0.8;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float specular_amount : hint_range(0.0, 1.0) = 0.5;
uniform float wetness : hint_range(0.0, 1.0) = 0.0;
uniform vec3 emission_color : source_color = vec3(0.0);
uniform float emission_energy = 0.0;

varying vec3 world_pos;
varying vec3 world_normal;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float amp = 0.5;
	float sum = 0.0;
	for (int i = 0; i < 4; i++) {
		sum += amp * vnoise(p);
		p = p * 2.03 + vec2(17.0, 9.0);
		amp *= 0.5;
	}
	return sum;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// Joints d'une grille de cellules : 1 sur le joint, 0 au centre. `id` reçoit l'identifiant de cellule.
float grid_seam(vec2 uv, vec2 cell, float width, out vec2 id) {
	vec2 g = uv / cell;
	id = floor(g);
	vec2 f = fract(g);
	vec2 dist = min(f, 1.0 - f) * cell;
	float d = min(dist.x, dist.y);
	float aa = max(fwidth(d), 1e-4);
	return 1.0 - smoothstep(width * 0.5, width * 0.5 + aa, d);
}

void fragment() {
	vec3 an = abs(world_normal);
	bool up = an.y > 0.5;
	vec2 uv = up ? world_pos.xz : (an.x > 0.5 ? world_pos.zy : world_pos.xy);
	float macro = fbm(uv * noise_scale);
	float micro = vnoise(uv * 13.0);
	vec3 col = base_color * (1.0 + (macro - 0.5) * variation * 2.0 + (micro - 0.5) * 0.07);
	float seam = 0.0;
	float cell_var = 0.0;
	vec2 id = vec2(0.0);
	if (pattern == 1) {
		seam = grid_seam(uv, tile_size, seam_width, id);
		cell_var = hash(id) - 0.5;
	} else if (pattern == 2) {
		// Lames : rangées décalées, veinage étiré le long de la lame.
		vec2 g = uv;
		float row = floor(g.y / tile_size.y);
		g.x += hash(vec2(row, 3.1)) * tile_size.x;
		seam = grid_seam(g, tile_size, seam_width, id);
		cell_var = hash(id) - 0.5;
		float grain = sin(g.x * 9.0 + fbm(vec2(g.x * 0.6, g.y * 22.0) + id) * 7.0);
		col *= 1.0 + grain * 0.06;
	} else if (pattern == 3) {
		seam = grid_seam(uv, tile_size, seam_width, id);
		cell_var = (hash(id) - 0.5) * 0.6;
	} else if (pattern == 4) {
		// Moquette : motif losangé discret.
		vec2 r = vec2(uv.x + uv.y, uv.x - uv.y) * 0.7071;
		seam = grid_seam(r, tile_size, seam_width, id) * 0.6;
		cell_var = (hash(id) - 0.5) * 0.3;
	}
	col *= 1.0 + cell_var * cell_contrast * 2.0;
	col = mix(col, accent_color, seam);
	float rough = roughness + (micro - 0.5) * 0.12 + seam * 0.25 + cell_var * 0.08;
	// Flaques : seulement sur le dessus des surfaces horizontales.
	float puddle = 0.0;
	if (up && world_normal.y > 0.0 && wetness > 0.0) {
		float mask = fbm(uv * 0.32 + vec2(3.0, 7.0));
		puddle = smoothstep(0.47, 0.56, mask) * wetness;
		rough = mix(rough, rough * 0.45, wetness * 0.6);
	}
	col *= mix(1.0, 0.5, puddle);
	rough = mix(rough, 0.02, puddle);
	ALBEDO = col;
	ROUGHNESS = clamp(rough, 0.02, 1.0);
	METALLIC = metallic;
	SPECULAR = mix(specular_amount, 0.9, puddle);
	// Émission modulée par cellule : chaque bouteille, chaque panneau brille un peu différemment.
	EMISSION = emission_color * emission_energy * (0.9 + 0.2 * macro)
		* max(1.0 + cell_var * cell_contrast * 3.0, 0.0) * (1.0 - seam * 0.85);
}
