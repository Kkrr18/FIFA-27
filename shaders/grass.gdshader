shader_type spatial;
// Grass with mowing stripes.
//
// The stripes are computed from world position rather than baked into a
// texture, so the pitch can be any size the data layer wants and no texture
// streaming or filtering is involved. On mobile this is a handful of ALU ops.

render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 grass_light : source_color = vec3(0.18, 0.44, 0.17);
uniform vec3 grass_dark : source_color = vec3(0.14, 0.37, 0.14);
uniform vec2 pitch_size = vec2(105.0, 68.0);
uniform float stripe_count = 16.0;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.94;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float across = world_position.x / pitch_size.x + 0.5;
	float band = floor(across * stripe_count);
	float odd = mod(band, 2.0);
	ALBEDO = mix(grass_light, grass_dark, odd);
	ROUGHNESS = roughness_value;
	SPECULAR = 0.15;
}
