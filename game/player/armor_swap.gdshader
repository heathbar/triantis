shader_type canvas_item;
// pixel-art/player-hicolor/shaderport.py is a Python copy used for previews;
// keep the numbers in sync.

uniform vec4 armor_color : source_color = vec4(1.0);
uniform vec4 flash_color : source_color = vec4(1.0, 0.0, 0.0, 1.0);
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform float brightness : hint_range(0.0, 1.0) = 1.0;

const float KEY_G0 = 60.0 / 255.0;
const float KEY_GSTEP = 45.0 / 255.0;
const float BASE_LEVEL = 3.0;
const float SHADOW_HUE = 0.70;
const float LIGHT_HUE = 0.14;
const float HUE_STEP = 0.02;
const float VALUE_STEP = 0.22;
const float SAT_STEP = 0.10;
const float WHITE_TINT = 0.09;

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
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}

float toward(float h, float target, float amount) {
	float d = fract(target - h + 0.5) - 0.5;
	return fract(h + sign(d) * min(abs(d), amount));
}

vec3 ramp_color(vec3 armor, float level) {
	vec3 hsv = rgb2hsv(armor);
	float h = hsv.x;
	float s = hsv.y;
	float v = hsv.z;
	float d = level - BASE_LEVEL;
	if (d < 0.0) {
		float n = -d;
		if (s < 0.15) {
			h = SHADOW_HUE - 0.08;
			s = s + WHITE_TINT * n;
		} else {
			h = toward(h, SHADOW_HUE, HUE_STEP * n);
			s = min(1.0, s + SAT_STEP * n);
		}
		v = v * (1.0 - VALUE_STEP * n);
		return hsv2rgb(vec3(h, s, v));
	}
	float h2 = s >= 0.15 ? toward(h, LIGHT_HUE, HUE_STEP * d) : h;
	float s2 = s * (1.0 - 0.35 * d);
	float v2 = min(1.0, v + 0.25 * d);
	vec3 rgb = hsv2rgb(vec3(h2, s2, v2));
	float w = min(1.0, max(0.0, (v + 0.25 * d) - 1.0) * 1.6);
	return mix(rgb, vec3(1.0, 0.98, 0.88), w);
}

// Taken in vertex(): in fragment() COLOR already has the texture multiplied in,
// so multiplying the texture by it again would square (darken) the art.
varying vec4 node_modulate;

void vertex() {
	node_modulate = COLOR;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	// Only the armour key ramp is strongly green-dominant (its darkest step is
	// 39/255 greener than red/blue; every other colour in the art stays under
	// 25/255, e.g. the minion's yellows and goggle glint).
	float greenness = c.g - max(c.r, c.b);
	float level = clamp((c.g - KEY_G0) / KEY_GSTEP, 0.0, 4.0);
	vec3 armor = ramp_color(armor_color.rgb, level);
	c.rgb = mix(c.rgb, armor, smoothstep(0.10, 0.15, greenness));
	c.rgb = mix(c.rgb, flash_color.rgb, flash_amount);
	c.rgb *= brightness;
	COLOR = c * node_modulate;
}
