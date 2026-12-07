// The pop-up look's card: a print on thin matte card.
//
// The mesh (card_mesh.gd) carries three kinds of face, marked in COLOR:
//   COLOR.r = 0  the side band (the card's thickness): a darker tone of the print;
//   COLOR.g = 0  the back face: plain card;
//   white        the front face: the print (also a mesh with no colours).
// The silhouette is the mesh's outline, traced from the print's alpha at 0.5
// (card_mesh.gd), a closed solid wound for back-face culling. On the front
// and back, a dark brown cut line runs along it, with a pale highlight just inside
// it on the edges that face the key light. Line widths are in pixels of a
// 1080-pixel-high frame and scale with the frame. Fold lines (the hinge base,
// the crease of a half card) carry no line: samples are clamped into uv_clip,
// so the cut edge is only found where the print itself ends.
//
// Emission: two greyscale masks laid with the print's UVs (white emits, read
// from the red channel), each with its colour and energy, on the front face
// only. Off (energy 0, a black mask) by default, so a card without masks
// renders as a plain card.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

#include "paper_light.gdshaderinc"

uniform sampler2D print_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// Without a print, the card is plain: plain_color.
uniform bool use_print = true;
uniform vec4 plain_color : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform vec4 back_color : source_color = vec4(0.80, 0.72, 0.60, 1.0);
// The side band: the print's colour at the edge, darkened.
uniform float side_dark = 0.45;

// Paper fibre: the Paper005 colour map as a quiet grain, fixed to the card
// (UV2 is the card's own position in metres).
uniform sampler2D fibre_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float fibre_amount = 0.16;
uniform float fibre_scale = 0.9;
uniform float fibre_mean = 0.82;

// The cut edge.
uniform vec4 edge_color : source_color = vec4(0.14, 0.083, 0.044, 1.0);
uniform float edge_px = 2.0;
uniform vec4 highlight_color : source_color = vec4(0.97, 0.91, 0.79, 1.0);
uniform float highlight_px = 1.2;
uniform float highlight_amount = 0.35;
// World direction towards the key light (set by the rig).
uniform vec3 key_dir = vec3(0.0, 1.0, 0.0);

// Per card: the part of the print this card shows (u0, v0, u1, v1); samples
// outside it are clamped, so its fold edges draw no cut line.
instance uniform vec4 uv_clip = vec4(0.0, 0.0, 1.0, 1.0);
// Per card: a hue shift in turns (for a second house from one print).
instance uniform float hue_shift = 0.0;
// Per card: which edges of uv_clip are cut edges (left, top, right, bottom).
// A sample beyond a cut edge reads as transparent, so a cut line runs along
// it: used on the faces of box folds, whose prints have no alpha. Beyond any
// other edge, samples are clamped (a fold edge or a hinge base: no line).
instance uniform vec4 cut_edges = vec4(0.0);

uniform sampler2D emit_mask_a : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform vec4 emit_color_a : source_color = vec4(1.0);
uniform float emit_energy_a = 0.0;
uniform sampler2D emit_mask_b : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform vec4 emit_color_b : source_color = vec4(1.0);
uniform float emit_energy_b = 0.0;

const int DIRS = 10;
const float STEP_PX = 0.6;

varying vec3 v_world;

vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	float e = 1.0e-10;
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}

vec3 hsv2rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * clamp(p - 1.0, 0.0, 1.0);
}

float print_alpha(vec2 uv) {
	if ((uv.x < uv_clip.x && cut_edges.x > 0.5) || (uv.y < uv_clip.y && cut_edges.y > 0.5)
			|| (uv.x > uv_clip.z && cut_edges.z > 0.5) || (uv.y > uv_clip.w && cut_edges.w > 0.5)) {
		return 0.0;
	}
	return textureLod(print_tex, clamp(uv, uv_clip.xy, uv_clip.zw), 0.0).a;
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	bool side = COLOR.r < 0.5;
	bool back = !side && COLOR.g < 0.5;
	vec3 col;
	if (use_print) {
		col = side ? textureLod(print_tex, UV, 2.0).rgb * side_dark : texture(print_tex, UV).rgb;
		if (back) {
			col = back_color.rgb;
		}
	} else {
		col = side ? plain_color.rgb * side_dark : plain_color.rgb;
		// A plain card's back is still plain card, not its front's colour.
		if (back) {
			col = back_color.rgb;
		}
	}
	// The hue shift is the print's: plain backs stay plain card.
	if (hue_shift != 0.0 && use_print && !back) {
		vec3 hsv = rgb2hsv(col);
		hsv.x = fract(hsv.x + hue_shift);
		col = hsv2rgb(hsv);
	}
	float fibre = texture(fibre_tex, UV2 * fibre_scale).r / fibre_mean;
	col *= mix(1.0, fibre, fibre_amount);

	if (use_print && !side) {
		// Distance to the cut, in pixels of a frame whose short side is 1080:
		// rays in screen space, mapped into the print through the UV
		// derivatives.
		float s = min(VIEWPORT_SIZE.x, VIEWPORT_SIZE.y) / 1080.0;
		vec2 dx = dFdx(UV);
		vec2 dy = dFdy(UV);
		float reach = edge_px + highlight_px + 1.0;
		float d = reach + 1.0;
		vec2 outward = vec2(0.0);
		for (int i = 0; i < DIRS; i++) {
			float a = TAU * (float(i) + 0.5) / float(DIRS);
			vec2 dir = vec2(cos(a), sin(a));
			for (float r = STEP_PX; r <= reach; r += STEP_PX) {
				if (print_alpha(UV + (dx * dir.x + dy * dir.y) * r * s) < 0.5) {
					d = min(d, r);
					outward += dir / r;
					break;
				}
			}
		}
		if (d <= reach) {
			vec3 out_world = dFdx(v_world) * outward.x + dFdy(v_world) * outward.y;
			float facing = clamp(dot(normalize(out_world + vec3(1.0e-6)), normalize(key_dir)) * 2.5, 0.0, 1.0);
			float line = 1.0 - smoothstep(edge_px - 0.5, edge_px + 0.5, d);
			float band = smoothstep(edge_px - 0.3, edge_px + 0.3, d)
					* (1.0 - smoothstep(edge_px + highlight_px - 0.3, edge_px + highlight_px + 0.4, d));
			col = mix(col, highlight_color.rgb, band * facing * highlight_amount);
			col = mix(col, edge_color.rgb, line);
		}
	}
	ALBEDO = col;
	ROUGHNESS = 1.0;
	if ((emit_energy_a > 0.0 || emit_energy_b > 0.0) && use_print && !side && !back) {
		EMISSION = emit_color_a.rgb * emit_energy_a * texture(emit_mask_a, UV).r
				+ emit_color_b.rgb * emit_energy_b * texture(emit_mask_b, UV).r;
	}
}
