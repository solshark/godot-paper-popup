// The pop-up look's page: plain warm paper the cards fold up from.
//
// Paper005 fibre, the shared paper light (a warm leak in cast shadows), and a
// contact shadow where each card meets the page, tinted brown, never grey.
// The rig passes each card's base as a segment on the page and how far the
// card has risen; the contact shadow fades in as it stands.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

#include "paper_light.gdshaderinc"

uniform vec4 paper_color : source_color = vec4(0.85, 0.75, 0.61, 1.0);
// A printed page (the street), laid on the world's xz plane: street_origin is
// where its top-left corner lies, street_size its size in metres. Beyond its
// edges it is mirrored, so no edge of the print shows. Two prints can be
// given and mixed by street_pick (0 the first, 1 the second), to compare
// them in the frame. Without one, the page is plain paper_color.
uniform bool use_street = false;
uniform sampler2D street_a : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D street_b : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float street_pick = 0.0;
uniform vec2 street_origin = vec2(0.0);
uniform vec2 street_size = vec2(1.0);
uniform sampler2D fibre_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float fibre_amount = 0.22;
// Repeats per metre of the page.
uniform float fibre_scale = 0.45;
uniform float fibre_mean = 0.82;

const int MAX_CONTACTS = 32;
uniform vec4 contact_tint : source_color = vec4(0.353, 0.196, 0.078, 1.0);
uniform float contact_strength = 0.88;
uniform int contact_count = 0;
// Each base: x0, z0, x1, z1 on the page (metres).
uniform vec4 contact_segs[MAX_CONTACTS];
// Each base: radius (metres), how far the card has risen (0 to 1).
uniform vec2 contact_info[MAX_CONTACTS];

varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 col = paper_color.rgb;
	if (use_street) {
		vec2 uv = (v_world.xz - street_origin) / street_size;
		vec2 m = 1.0 - abs(mod(uv, 2.0) - 1.0);
		vec2 gx = dFdx(uv);
		vec2 gy = dFdy(uv);
		col = mix(textureGrad(street_a, m, gx, gy).rgb, textureGrad(street_b, m, gx, gy).rgb, street_pick);
	}
	float fibre = texture(fibre_tex, v_world.xz * fibre_scale).r / fibre_mean;
	col *= mix(1.0, fibre, fibre_amount);

	float occ = 0.0;
	for (int i = 0; i < contact_count; i++) {
		vec2 a = contact_segs[i].xy;
		vec2 b = contact_segs[i].zw;
		vec2 p = v_world.xz;
		vec2 ab = b - a;
		float h = clamp(dot(p - a, ab) / max(dot(ab, ab), 1.0e-6), 0.0, 1.0);
		float d = length(p - a - ab * h);
		float k = 1.0 - smoothstep(0.0, contact_info[i].x, d);
		occ = max(occ, k * k * clamp(contact_info[i].y, 0.0, 1.0));
	}
	col = mix(col, contact_tint.rgb, occ * contact_strength);
	ALBEDO = col;
	ROUGHNESS = 1.0;
}
