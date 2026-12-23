// Shared by sky and ocean so that the horizon and the reflections always agree.
uniform vec3 col_zenith;
uniform vec3 col_horizon;
uniform vec3 col_glow;          // dusk or dawn light at the sun's azimuth, black at night
uniform vec3 sun_side;          // horizontal direction to the sun below the horizon
uniform vec3 moon_dir;
uniform vec3 col_moon;          // already dimmed by clouds and by low altitude
uniform vec3 front_dir;         // where the next wind comes from
uniform float front = 0.0;      // 0..1 dark cloud bank there

vec3 sky_gradient(vec3 d) {
	float y = clamp(d.y, 0.0, 1.0);
	vec3 c = mix(col_horizon, col_zenith, 1.0 - exp(-y * 3.6));
	vec2 a = normalize(d.xz + vec2(1e-5));
	float s = 0.5 + 0.5 * dot(a, sun_side.xz);
	c += col_glow * (s * s * s) * exp(-y * 5.5);
	c += col_glow * vec3(0.18, 0.22, 0.35) * exp(-y * 9.0);
	float m = 0.5 + 0.5 * dot(a, normalize(moon_dir.xz));
	c += col_moon * 0.055 * m * m * m * exp(-y * 3.0);
	return c;
}
