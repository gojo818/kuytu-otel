shader_type canvas_item;
uniform float noise = 0.06;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 px = floor(UV / TEXTURE_PIXEL_SIZE);
	float f = floor(TIME * 20.0);
	float roll = step(0.992, h(vec2(floor(px.y / 6.0), f))) * 6.0 + step(0.4, noise) * (h(vec2(px.y, f)) - 0.5) * 30.0;
	vec3 c = texture(TEXTURE, (px + vec2(0.5 + floor(roll), 0.5)) * TEXTURE_PIXEL_SIZE).rgb;
	float g = dot(c, vec3(0.3, 0.6, 0.1));
	c = mix(vec3(g), c, 0.72) * vec3(0.92, 1.12, 0.98) * 1.25;
	c = mix(c, vec3(h(px + f)), noise);
	c *= 0.86 + 0.14 * step(0.5, fract(px.y * 0.5));
	vec2 q = UV - 0.5;
	c *= 1.0 - dot(q, q) * 0.9;
	COLOR = vec4(floor(c * 24.0 + h(px)) / 24.0, 1.0);
}
