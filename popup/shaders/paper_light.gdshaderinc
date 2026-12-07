// The pop-up look's matte paper light, shared by the cards and the page.
//
// Wrapped Lambert (wrap about 0.3). Where the key is shadowed, the light does
// not fall to black: it falls to a warm leak (#a0602c by default), as light
// bounced inside a paper diorama does. DIFFUSE_LIGHT is written without
// ALBEDO; Godot multiplies by ALBEDO afterwards, so the colour is applied
// once.

// How far the light wraps past the terminator (0 is plain Lambert).
uniform float wrap = 0.3;
// The colour a shadowed surface falls to. Only its hue counts: it is
// normalised to its brightest channel, mixed towards white by
// 1 - leak_saturation, and scaled by leak, so no channel of a shadow is ever
// brighter than the same channel in the light.
uniform vec4 leak_color : source_color = vec4(0.627, 0.376, 0.173, 1.0);
uniform float leak_saturation = 0.6;
// The leak's strength, as a fraction of the light the surface would get unshadowed.
uniform float leak = 0.62;

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float w = clamp((ndl + wrap) / (1.0 + wrap), 0.0, 1.0);
	vec3 hue = mix(vec3(1.0), leak_color.rgb / max(max(leak_color.r, leak_color.g), max(leak_color.b, 0.0001)), leak_saturation);
	// The leak is for the key's shadows only. A spot or omni light's
	// attenuation is below 1 everywhere outside its cone or range, so it takes
	// plain attenuation; otherwise its leak lands in Forward+'s cluster tiles.
	vec3 shade = LIGHT_IS_DIRECTIONAL ? mix(hue * leak, vec3(1.0), ATTENUATION) : vec3(ATTENUATION);
	DIFFUSE_LIGHT += w * shade * LIGHT_COLOR / PI;
}
