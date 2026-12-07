shader_type spatial;
// Full-screen tilt-shift. Each pixel is blurred by how far its surface lies from a focal plane
// through the focus point, so the scene reads as a small physical model photographed with a very
// shallow depth of field. Drawn on a screen-covering quad after the opaque pass.
render_mode unshaded, fog_disabled, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;

// World-space point the lens is focused on, set by the rig (PopupRig.focus_on). PopupRig.blur_at
// gives the same blur radius on the CPU.
uniform vec3 focus_point = vec3(0.0);
// Distance either side of the focal plane that stays fully sharp, in metres.
uniform float focus_band = 0.03;
// Blur growth. The blur radius, as a fraction of the view height, is
// aperture * (distance from the focal band) / (distance from the camera).
uniform float aperture = 0.08;
// Largest blur radius, in pixels of a 1080-pixel-high view.
uniform float max_radius = 20.0;
// 0 keeps the focal plane facing the camera (ordinary depth of field); 1 lays it on the ground.
uniform float tilt = 0.0;

const int TAPS = 12;
const float GOLDEN_ANGLE = 2.39996323;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	vec3 focus = focus_point;
	float depth = textureLod(depth_texture, SCREEN_UV, 0.0).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	view.xyz /= view.w;

	float radius;
	if (depth <= 0.000001) {
		// Nothing drawn here: the empty background beyond the scene (reverse Z, 0 is infinitely far).
		radius = max_radius;
	} else {
		vec3 world = (INV_VIEW_MATRIX * vec4(view.xyz, 1.0)).xyz;
		vec3 forward = -INV_VIEW_MATRIX[2].xyz;
		vec3 plane_normal = normalize(mix(forward, vec3(0.0, 1.0, 0.0), tilt));
		float defocus = max(abs(dot(world - focus, plane_normal)) - focus_band, 0.0);
		radius = min(aperture * defocus / max(-view.z, 0.0001) * 1080.0, max_radius);
	}
	radius *= VIEWPORT_SIZE.y / 1080.0;

	vec3 color;
	if (radius < 0.75) {
		color = textureLod(screen_texture, SCREEN_UV, 0.0).rgb;
	} else {
		// A golden-angle spiral of taps over a pre-blurred mip level: the mip removes the
		// high frequencies, the spiral gives the blur a round shape. The spiral is turned by a
		// different angle at each pixel (interleaved gradient noise), so that the taps do not draw
		// hard edges again as rings of dots where the blur is widest.
		float lod = max(log2(radius) - 1.0, 0.0);
		float spin = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) * TAU;
		vec2 texel = 1.0 / VIEWPORT_SIZE;
		vec3 sum = vec3(0.0);
		for (int i = 0; i < TAPS; i++) {
			float r = sqrt((float(i) + 0.5) / float(TAPS)) * radius;
			float a = float(i) * GOLDEN_ANGLE + spin;
			sum += textureLod(screen_texture, SCREEN_UV + vec2(cos(a), sin(a)) * r * texel, lod).rgb;
		}
		color = sum / float(TAPS);
	}
	ALBEDO = color;
}
