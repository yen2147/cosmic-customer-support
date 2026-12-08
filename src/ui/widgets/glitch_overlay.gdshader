shader_type canvas_item;
// Screen-space reality distortion. intensity 0..1. Works in the Compatibility (WebGL 2) renderer.
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float burst : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;

float hash(float n) { return fract(sin(n) * 43758.5453); }

void fragment() {
	float k = clamp(intensity * 0.6 + burst, 0.0, 1.2);
	vec2 uv = SCREEN_UV;
	float t = floor(TIME * 18.0);
	float band = floor(uv.y * 48.0);
	float r = hash(band + t * 7.0);
	if (r < k * 0.25) {
		uv.x += (hash(band * 3.1 + t) - 0.5) * 0.06 * k;
	}
	float shift = 0.004 * k;
	vec4 c;
	c.r = texture(screen_tex, uv + vec2(shift, 0.0)).r;
	c.g = texture(screen_tex, uv).g;
	c.b = texture(screen_tex, uv - vec2(shift, 0.0)).b;
	c.a = 1.0;
	float scan = 0.94 + 0.06 * step(0.5, fract(SCREEN_UV.y * 240.0));
	c.rgb *= mix(1.0, scan, clamp(k * 2.0, 0.0, 1.0));
	c.rgb = mix(c.rgb, c.rgb + vec3(0.25, -0.05, 0.25), burst * 0.5);
	COLOR = c;
}
