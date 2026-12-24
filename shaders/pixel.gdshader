shader_type canvas_item;
// Düşük çözünürlüklü görüntü + renk azaltma + dither + VHS paraziti
uniform float levels = 22.0;
uniform float dread = 0.0;   // canavar yakınlığı
uniform float hurt = 0.0;    // kırmızı
uniform float bright = 1.0;
const float B[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 res = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 px = floor(UV * res);
	float fr = floor(TIME * 18.0);
	float row = floor(px.y / 5.0);
	float tear = step(1.0 - dread * 0.10, h(vec2(row, fr))) * (h(vec2(fr, row)) - 0.5) * 14.0 * dread;
	vec2 uv = (px + vec2(0.5 + floor(tear), 0.5)) * TEXTURE_PIXEL_SIZE;
	vec3 c = texture(TEXTURE, uv).rgb;
	float ca = floor(1.0 + dread * 2.0) * TEXTURE_PIXEL_SIZE.x;
	c.r = mix(c.r, texture(TEXTURE, uv + vec2(ca, 0.0)).r, 0.6 * dread + 0.15);
	c = pow(max(c, vec3(0.0)), vec3(1.0 / (0.75 + 0.35 * bright))) * (0.85 + 0.2 * bright);
	c += (h(px + mod(fr, 64.0)) - 0.5) * (0.035 + 0.12 * dread);
	vec2 q = UV - 0.5;
	c *= 1.0 - dot(q, q) * (0.9 + dread * 0.8);
	c = mix(c, vec3(c.r + 0.28, c.g * 0.25, c.b * 0.25), clamp(hurt * dot(q, q) * 3.2, 0.0, 0.9));
	ivec2 ip = ivec2(px) % 4;
	c = floor(c * levels + (B[ip.y * 4 + ip.x] + 0.5) / 16.0) / levels;
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
