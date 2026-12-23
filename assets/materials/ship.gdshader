shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;
// One material for hulls, decks, rigging and props. UV2.x picks the material class (see MeshKit).
#include "cutaway.gdshaderinc"
uniform sampler2D grain : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float wetness = 0.0;
varying vec3 world;
varying flat float kind;
varying float sky;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	kind = UV2.x;
	sky = UV2.y;
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

// A dark line at integer v. Fades out with distance instead of shimmering.
float line(float v, float width) {
	float fw = max(fwidth(v), 1e-4);
	float d = abs(fract(v - 0.5) - 0.5);
	return (1.0 - smoothstep(width * 0.5, width * 0.5 + max(fw, width * 0.4), d)) * clamp(width * 2.0 / fw, 0.0, 1.0);
}

void fragment() {
	if (cut_away(world, FRAGCOORD.xy, 1.0)) discard;
	int k = int(kind + 0.5);
	vec3 c = COLOR.rgb;
	float ao = COLOR.a;
	float rough = 0.8;
	float metal = 0.0;
	vec3 glow = vec3(0.0);
	if (k == 0 || k == 6) {                       // planking, bare or painted
		float row = floor(UV.y);
		float h = hash(vec2(row, 3.0));
		float along = UV.x / 5.4 + h * 7.0;
		float plank = hash(vec2(row, floor(along)));
		vec3 g = texture(grain, vec2(UV.x * 0.32 + plank * 3.0, UV.y * 0.22 + h)).rgb;
		float seam = max(line(UV.y, 0.075), line(along, 0.004));
		float nail_u = abs(fract(along + 0.5) - 0.5) * 5.4;
		float nail_v = abs(abs(fract(UV.y) - 0.5) - 0.22);
		float nail = (1.0 - smoothstep(0.006, 0.014, length(vec2(nail_u - 0.06, nail_v * 0.2)))) * (1.0 - smoothstep(0.004, 0.02, fwidth(UV.x)));
		float paint = k == 6 ? 0.45 : 1.0;
		c *= mix(1.0, 0.85 + 0.3 * plank, paint);
		c *= mix(1.0, 0.8 + 0.38 * g.r, paint);
		vec3 far = texture(grain, vec2(UV.x * 0.045, UV.y * 0.021)).rgb;
		c = mix(c, c * vec3(0.74, 0.8, 0.84) + 0.012, clamp((g.g - 0.3) * 0.5 + (far.g - 0.35) * 1.1, 0.0, 1.0));   // weathering
		c *= 1.0 - 0.6 * seam;
		c *= 1.0 - 0.6 * nail;
		rough = (k == 6 ? 0.55 : 0.78) + 0.18 * g.b;
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(0.0, (g.r - 0.5) * 0.12, 0.0, 0.0)).xyz);
	} else if (k == 1) {                          // solid timber
		vec3 g = texture(grain, UV * vec2(0.4, 1.4) + COLOR.rg * 5.0).rgb;
		c *= 0.66 + 0.68 * g.r;
		c = mix(c, c * 0.8, g.g * 0.5);
		rough = 0.7 + 0.2 * g.b;
	} else if (k == 2) {                          // iron
		vec3 g = texture(grain, UV * 1.7).rgb;
		c = mix(c, vec3(0.2, 0.1, 0.055), smoothstep(0.6, 0.95, g.g) * 0.55) * (0.8 + 0.4 * g.b);
		rough = 0.42 + 0.35 * g.g;
		metal = 0.35;
	} else if (k == 3 || k == 10) {               // brass, gilding
		vec3 g = texture(grain, UV * 1.3).rgb;
		c = mix(c, c * vec3(0.55, 0.62, 0.5), smoothstep(0.55, 0.95, g.g) * 0.7);
		rough = 0.3 + 0.3 * g.b;
		metal = 0.4;
	} else if (k == 4) {                          // rope, v runs around it
		float tw = fract(UV.x * 9.0 + UV.y * 2.0);
		float f = clamp(1.0 - fwidth(UV.x) * 9.0, 0.0, 1.0);
		c *= mix(0.85, 0.55 + 0.6 * smoothstep(0.0, 0.35, tw) * smoothstep(1.0, 0.65, tw), f);
		rough = 0.95;
	} else if (k == 5) {                          // cloth
		vec3 g = texture(grain, UV * 0.8).rgb;
		c *= 0.8 + 0.3 * g.g + 0.12 * g.b;
		rough = 0.95;
	} else if (k == 7) {                          // grating
		vec2 q = abs(fract(UV * 9.0) - 0.5);
		float fade = clamp(1.0 - fwidth(UV.x) * 7.0, 0.0, 1.0);
		float hole = (1.0 - smoothstep(0.24, 0.3, max(q.x, q.y)));
		c *= 0.75 + 0.5 * texture(grain, UV * vec2(0.4, 1.4)).r;
		c *= mix(0.55, 1.0 - 0.93 * hole, fade);
	} else if (k == 8) {                          // flame and lit glass
		glow = c * 2.2;
		ao = 1.0;
	} else {
		c *= 0.9 + 0.2 * texture(grain, UV).g;
		rough = 0.6;
	}
	c *= mix(0.32, 1.0, ao);
	if (!FRONT_FACING && cut_on > 0.5) {          // cut edges read as solid timber
		c = vec3(0.012, 0.01, 0.009);
	}
	ALBEDO = c;
	ROUGHNESS = mix(rough, 0.25, wetness);
	METALLIC = metal;
	SPECULAR = 0.35;
	AO = ao * mix(0.55, 1.0, sky);
	AO_LIGHT_AFFECT = 0.25;
	EMISSION = glow;
}
