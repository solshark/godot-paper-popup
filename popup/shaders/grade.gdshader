// The pop-up look's last pass, on a canvas layer over the 3D frame (after the
// tilt-shift): film grain and a tinted vignette.
// The tonemap (Filmic), exposure and contrast are the Environment's.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float grain = 0.01;
uniform float vignette = 0.03;
// How the vignette tints as it darkens: less on red, more on blue.
uniform vec3 vignette_tint = vec3(0.7, 1.0, 1.3);
// Changes the grain's pattern (a still's index, or the frame). Whole numbers.
uniform float seed = 0.0;

// A 32-bit integer hash: the "lowbias32" mixing function by Chris Wellons,
// released into the public domain. 2146121005 is 0x7feb352d and 2221713035 is
// 0x846ca68b.
uint lowbias32(uint x) {
	x ^= x >> 16u;
	x *= 2146121005u;
	x ^= x >> 15u;
	x *= 2221713035u;
	x ^= x >> 16u;
	return x;
}

// White noise from 0 to 1 for a pixel and the seed.
float grain_noise(vec2 pixel) {
	uint s = lowbias32(uint(max(seed, 0.0)) + 1u);
	uint h = lowbias32(uint(pixel.x) ^ lowbias32(uint(pixel.y) ^ s));
	return float(h) / 4294967295.0;
}

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	vec2 q = (SCREEN_UV - 0.5) * vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	float v = smoothstep(0.3, 0.95, length(q));
	c *= 1.0 - vignette * v * vignette_tint;
	c += (grain_noise(FRAGCOORD.xy) - 0.5) * 2.0 * grain;
	COLOR = vec4(c, 1.0);
}
